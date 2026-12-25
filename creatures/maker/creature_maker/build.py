"""Build one creature from a native Species record: record -> form -> cage -> UV -> maps -> fins -> files.

Writes to OUT:
  cage.npz        V (snapped cage vertices), VN (normals), XT (body chart coords per vertex)
  cage.json       faces, tags, UVs, fins, designed-crease registers, openings, eyes, provenance, stats
  body_*.png/npy  maps (maps.py), fin_*.png (fins.py)
  form_mc.npz     the dense form, the Blender bake source (never shipped)
Then blender/export_glb.py turns OUT into the glTF.
"""
import json, multiprocessing, os, time
import numpy as np
from .record import adapt
from .form import Form
from .chart import Chart
from .cage import build_cage
from .cage.eye import shells
from .uv import unwrap
from .maps import bake_body, HAMP
from .fins import build_fins, ray_json, RAYFIT
from .checks import LOD0_TRIS, EYE_TRIS_MAX
from . import rig as RIG
from .eye_look import maps as eye_maps
from . import ao_style, shape
from .cage import teeth as TEETH


def dense(form, path):
    """the dense form, the bake's source: it hangs on the record's form alone, so it is made beside the maps, not after them"""
    vv, ff, nn = form.dense_mesh(); np.savez(path, V=vv, F=ff, N=nn); print(f'form mesh {len(ff)} tris', flush=True)


def beside(job, *a):
    """job(*a) in a process of its own, with what this one holds -> wait(), which raises if it failed. Where a process cannot be split (Windows) it runs at once."""
    if 'fork' not in multiprocessing.get_all_start_methods(): job(*a); return lambda: None
    p = multiprocessing.get_context('fork').Process(target=job, args=a); p.start()
    def wait():
        p.join()
        if p.exitcode: raise RuntimeError(f'{job.__name__} failed (exit {p.exitcode})')
    return wait


def build(record_path, out, res=2048, dense_form=True, debug=False, log=print, style=None, ao=None, eye_res=None):
    """eye_res: the size the eye's maps are made for (default: res)"""
    T0 = time.time(); os.makedirs(out, exist_ok=True)
    LK = ao_style.profile(ao)           # AO_STYLE candidate coat (ao_style.py: env AO_STYLE or ao); None = today's build, unchanged
    rec = adapt(record_path, ao_style.record_style(LK, style, shape.of(record_path)) if LK else style)   # a style's form knobs (nemo: eye) ride record.stylize
    if LK: ao_style.apply_record(rec, LK); rec['_look'] = LK
    form = Form(rec)
    chart = Chart(form)
    B = build_cage(form, chart, rec, debug_dir=out if debug else None)
    uvr = unwrap(B)
    # fins before the body bake: a grown coat layer with fins true solves body and fin cards together (coat/grown.py), and paints the fin atlas
    # the fin rays get what LOD0's triangle budget leaves after the body and both eyes (fins.fit_rays)
    B.teeth = TEETH.grow(B.V, dict(cavity_rows=B.mouth.CROWS, jr=B.mouth.jr), rec['dentition'], form, rec['dentition']['f'])
    nq0 = sum(len(f) == 4 for f in B.mesh.faces); nt0 = sum(len(f) == 3 for f in B.mesh.faces)
    # a style candidate draws no ray tubes (sub-pixel lines at the game cameras: H2); its rays live in the fin atlas only
    fins = build_fins(form, rec, out, tris_left=0 if LK else LOD0_TRIS - (2 * nq0 + nt0) - B.teeth['stats']['tris'] - len(B.eye['rims']) * EYE_TRIS_MAX)
    dense_done = beside(dense, form, os.path.join(out, 'form_mc.npz')) if dense_form else None
    t_b = time.time()
    map_prov = bake_body(B, uvr, res, out, fins=fins)
    t_bake = time.time() - t_b
    eyes = shells(B, B.V, ((LK or {}).get('eye') or {}).get('dome'))
    write(B, uvr, fins, eyes, rec, form, map_prov, out, dict(build_s=round(time.time() - T0, 1), bake_s=round(t_bake, 1), res=res))
    eye_maps.bake(out, eye_res or res)       # stage 7b: the eye's maps (iris designer, pupil, the cornea's highlight and limbus), from what write() just wrote
    faces = B.mesh.faces; nq = sum(len(f) == 4 for f in faces); nt = sum(len(f) == 3 for f in faces)
    log(f'cage verts {len(B.V)} quads {nq} tris {nt}  -> body tris {2 * nq + nt}; fins {sum(2 * len(v["F"]) for v in fins.values())} tris; rays {RAYFIT.get('tris')} tris (forks {RAYFIT.get('forks')}, budget {RAYFIT.get('budget')}, tubes on {RAYFIT.get('tubes')}); '
        f'build {time.time() - T0:.1f}s bake {t_bake:.1f}s')
    if dense_done: dense_done()
    return B


def write(B, uvr, fins, eyes, rec, form, map_prov, out, stats):
    M, G, mesh = B.mouth, B.gill, B.mesh
    np.savez(os.path.join(out, 'cage.npz'), V=B.V, VN=B.VN, XT=uvr['XT'])
    openings = dict(jr=M.jr, iK=M.iK, lip_rows=bool(M.lip_rows), lip_gap=float(B.lip_gap), rictal=getattr(M, 'rictal', None), lip_sag=round(float(getattr(M, 'lip_sag', 0.0)), 3), lip_space=round(float(getattr(M, 'lip_space', 0.0)), 3), gill=G.info, xk=M.XK.round(5).tolist(), eye_margin_short_cols=sorted(set(M.XK_EYE_SHORT)),
                    mouth_rows=[list(map(int, r)) for r in M.MROWS], eye_rings=B.eye['rings'], eye_tissue=sorted(B.eye.get('tissue', [])),
                    cavity_rows=[list(map(int, r)) for r in M.CROWS + M.DOME] + [[int(M.gut)]], mouth_lining_rows=M.NF, tongue_furrow=M.FURROW,
                    gill_flaps=[list(map(int, s['A'])) for s in G.slits], gill_rows=[[list(map(int, r)) for r in s['rows']] for s in G.slits], jaw_joint=rec['jaw_joint'], opercle_hinge=rec['opercle_hinge'],
                    gill_v=dict(edge=[[float(x), float(form.vedge_z(x))] for x in np.linspace(form.vedge['xa'], form.vedge['xc'], 16)], under=form.vunder, apex=G.apex) if G.apex else None)   # the built gill V: pose.cover_weights, pose.flare
    json.dump(dict(faces=[list(map(int, f)) for f in mesh.faces], ftag=mesh.ftag, uv=[u.tolist() for u in uvr['face_uv']],
                   fins={k: dict(V=v['V'].tolist(), F=v['F'], UV=v['UV'].tolist(), T=v['T'], rays=int(v['rays']), R=ray_json(v), **({'fan': v['fan_grid']} if v.get('fan_grid') else {}),
                                **({'median': dict(cols=len(v['lens']), rows=len(v['V']) // len(v['lens']), rays=int(v['rays']), spines=int(v['spines']), **({'foot': float(v['foot'])} if v.get('foot') else {}))} if 'spines' in v else {})) for k, v in fins.items()},
                   s_uv=float(uvr['s_uv']), rolls=B.rolls(), junctions=B.junctions(), commissures=B.commissures, openings=openings,
                   sharp=[[int(a), int(b)] for a, b in B.sharp], tail_edge=[int(v) for v in B.tail_ring], sink=sorted(int(v) for v in B.sink), walls=sorted(int(v) for v in getattr(B, 'walls', ())), plate_rows=B.plates.rows, nostrils=B.nostrils,
                   eyes=[dict(c=e['c'].tolist(), n=e['n'].tolist(), r=e['r'], r_side=e['r_side'], side=e['side'], optics=e['optics'], shells=e['shells'], uv=e['uv']) for e in eyes],
                   teeth=B.teeth, mouth_paint={k: [round(float(c), 5) for c in v] for k, v in rec['mouth_paint'].items()}, eye=form.EY, SL_mm=rec['SL_mm'], xend=form.XEND, bones=rec['bones'], head_end=RIG.head_end(rec), species=rec['species'], style=rec.get('style', {}), hamp=HAMP,
                   input_faults=rec['input_faults'], inputs=rec['provenance'], defaults_used=rec['defaults_used'],
                   parts=dict(eyes=len(B.eye['rims']), fins=sorted(fins.keys())), form_rules=dict(paired_fins=getattr(form, 'PAIRED', {}), orbit_lift_pctSL=round(form.ORBIT_LIFT * 100, 2), jaw_lift_pctSL=round(form.JAW_LIFT * 100, 2), orbit=form.ORBIT),
                   uv_relax={str(k): v for k, v in uvr['uv_relax'].items()},
                   provenance=form.provenance() + map_prov,
                   stats=stats, **{k: rec[k] for k in ('ao_style', 'ao_coat', 'ao_fins') if rec.get(k)}),
              open(os.path.join(out, 'cage.json'), 'w'))
