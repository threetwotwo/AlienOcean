"""The board: every native record through record -> form -> cage -> UV at low map res, then the cage checks. This is how a
rule is proven universal (several body plans, not one hero). Writes OUTROOT/board.json: per species the error (stage +
message) or the check results.
"""
import glob, json, os, signal, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

KEEP = ('GP0_rest_crossings', 'GP1_pass', 'GP1_opening_share', 'GP2_pass', 'GP2_throat_rise_pctSL', 'GP3_pass', 'GP3_notch_pctSL', 'UJ1_pass', 'UJ1_share', 'UJ2_pass', 'UJ2_lip_skin_stretch', 'P7_bones', 'GF1_pass', 'SR1_pass', 'SR1_safe', 'SR1_short', 'P2_worst_corner_p1_deg', 'P5_pass', 'P5_stretch_ok_area', 'P5_uv_folded_faces', 'P5_uv_overlap_texels', 'OP1_pass', 'OP2_pass', 'OP3_folds', 'OP3_folds_by_region', 'OP4_pass', 'OP5_pass', 'OP5_floor_min_deg', 'JW1_pass', 'JW1_worst_share', 'JW2_pass', 'JW2_excess_deg', 'MO1_pass', 'MO1_overhang_pctSL', 'PL1_pass', 'PL1_rows', 'PL1_faults', 'PL2_pass', 'PL2_plates', 'LP1_pass', 'LP1_lip_rows', 'LP1_lip_sag', 'LP1_lip_space', 'LP1_lip_gap_pctSL', 'LP1_rictal_depth_pctSL', 'LP2_pass', 'LP2_cut_pctSL',
        'MX1_applicable', 'MX1_pass', 'MX1_new_crossings', 'MX1_flipped', 'MO2_pass', 'MO2_over_pctSL', 'TL1_pass', 'TL1_rim_half_width_pctSL', 'NO1_pass', 'NO1_laid', 'NO1_left_out',
        'FM1_pass', 'FM1_crease_deg', 'FM1_orbit_crease_deg', 'FM1_ripple_deg', 'FM2_pass', 'FM2_plate_slope_max', 'FM3_pass', 'FM4_pass', 'FM4_groove_deg', 'FM3_front_height_pctSL', 'FM3_nose_radius_pctSL', 'FM3_nose_radius_wanted_pctSL', 'FM3_jaw_end_share',
        'IC1_input_faults', 'IC1_missing', 'P3_pass', 'EY1_pass',
        'EY2_pass', 'EY2_cornea_sag_R', 'EY3_pass', 'EY3_cover', 'EY3_centre_off_R', 'EY3_rim_flat_R', 'EY3_rim_vertices', 'EY4_pass', 'EY4_fibre', 'EY4_tick_share', 'EY4_sat_gain', 'EY4_paint', 'EY5_pass', 'EY5_glows', 'EY5_limbus_width', 'EY6_pass', 'EY6_wet_dome_deg', 'EY7_pass', 'EY7_roll_R', 'EY7_roll_x_cornea', 'EY7_sunk_vertices', 'EY7_sharp_edges', 'EA1_pass', 'EA1_skin_up_deg', 'EA1_target_deg', 'EA1_dev_deg', 'EA1_under_band', 'EA1_bare_skin_up_deg', 'EA1_flat_by_record', 'EA1_filled_by_builder', 'EA2_pass', 'EA2_aim_up_deg', 'EA2_aim_fwd_deg', 'EA2_seat_deg', 'EA2_below_skin_deg',
        'PF1_pass', 'PF1_own_side_min_pctSL', 'PF2_pass', 'PF2_reach_over_trace', 'PF3_pass', 'PF3_turned_area_share', 'PF3_blade_bend_deg', 'PF4_pass', 'PF4_root_to_skin_deg',
        'PF5_pass', 'PF5_last_ray_share', 'PF6_pass', 'PF6_tip_stand_pctSL', 'PF7_pass', 'PF7_under_root_bend_deg', 'PF8_pass', 'PF8_flank_stand_pctSL',
        'FN1_pass', 'FN1_folded_area_share', 'FN1_worst_fin', 'FN2_pass', 'FN2_outer_ray_share',
        'SIL1_pass', 'SIL1_iou', 'SIL1_head_iou', 'SIL1_body_iou', 'SIL1_note',
        'SIL2_pass', 'SIL2_front_iou', 'SIL2_top_iou', 'SIL2_note',
        'RG_pass', 'RG1_pass', 'RG1_head_end_SL', 'RG1_head_bend_pctBL', 'RG2_pass', 'RG2_paired', 'RG3_pass', 'RG3_caudal', 'RG4_pass', 'RG4_median', 'JC1_pass', 'JC1_join_dE', 'TH1_pass', 'TH1_built', 'TH1_record', 'TG1_pass', 'ML1_pass', 'RG_bones', 'RG_note')

BUILD_MAX_S = 1800     # DEFAULT: a species with a slow grown coat (damsel, snapper) takes over 15 min on a busy 4-core machine; one stuck species does not stop the board


def find_records(dirs):
    recs = []
    for d in dirs:
        if d.endswith('.json'): recs.append(d); continue
        for sub in ('', 'stress/', 'cave/'):
            recs += [r for r in glob.glob(os.path.join(d, sub + '*.json'))
                     if '_fb' not in os.path.basename(r) and 'stalk' not in r and 'draft' not in os.path.basename(r)
                     and not r.endswith('.sil.json') and os.path.basename(r) != 'run_report.json']
    return sorted(set(recs))


def one(rp, outroot, style='', quick=False, tag=''):
    n = os.path.basename(rp)[:-5]; d = os.path.join(outroot, n + tag); os.makedirs(d, exist_ok=True)
    cwd = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    cmd = [sys.executable, '-m', 'creature_maker', 'build', rp, d, '--res', '128', '--no-form'] + (['--style', style] if style else [])
    # its own process group: a coat still growing (node) stops with its build, else every timed-out species kept a core for good
    b = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, cwd=cwd, start_new_session=True)
    try: out_, err_ = b.communicate(timeout=BUILD_MAX_S)
    except subprocess.TimeoutExpired:
        os.killpg(b.pid, signal.SIGKILL); b.wait(); return n, dict(error=f'build: over {BUILD_MAX_S} s')
    p = subprocess.CompletedProcess(cmd, b.returncode, out_, err_)
    if p.returncode:
        tb = [l for l in p.stderr.strip().splitlines() if l.strip()]
        where = next((l.strip()[:160] for l in reversed(tb) if 'creature_maker' in l), '')
        return n, dict(error=tb[-1][:300] if tb else 'unknown', where=where)
    # checks in their own process too: the pose sweeps are numpy-heavy and a thread pool would serialise them
    p = subprocess.run([sys.executable, '-m', 'creature_maker', 'check', d, rp] + (['--quick'] if quick else []), capture_output=True, text=True, timeout=1800, cwd=cwd)
    if p.returncode: return n, dict(error='checks: ' + (p.stderr.strip().splitlines() or ['unknown'])[-1][:200])
    R = json.load(open(os.path.join(d, 'checks.json')))
    return n, {k: R[k] for k in KEEP if k in R}


def run(outroot, record_dirs, names=(), style='', quick=False):
    recs = find_records(record_dirs)
    if names: recs = [r for r in recs if os.path.basename(r)[:-5] in names]
    with ThreadPoolExecutor(4) as ex: res = dict(ex.map(lambda r: one(r, outroot, style, quick), recs))
    path = os.path.join(outroot, 'board.json')
    old = json.load(open(path)) if os.path.exists(path) and names else {}
    old.update(res); json.dump(old, open(path, 'w'), indent=1, default=str)
    return res
