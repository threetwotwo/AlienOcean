"""Command line: python -m creature_maker <command> ...

  build RECORD.json OUT [--res 2048] [--eye-res 1024] [--no-form] [--debug] [--style eye=1.4,mouth=1.2,girth=0.8] [--ao-style nemo|abzu]
                                                              (--ao-style defaults from env AO_STYLE; unset = today's coat; the glb follows the build)
                                                              record -> cage, UVs, maps, fins (numpy, no Blender)
  check OUT RECORD.json [--planted] [--quick]                 cage + export checks -> OUT/checks.json (--quick: no SR1 sweep)
  board OUTROOT RECORD_DIR_OR_FILE... [--only a,b] [--style eye=1.4] [--quick]   every record through build + cage checks -> board.json (--quick: no SR1 sweep)
  deviate OUTROOT RECORD_DIR_OR_FILE... [--only a,b]         bigger/smaller eyes, mouth, girth on every record -> deviate.json
  silboard OUTROOT RECORD_DIR_OR_FILE... [--only a,b]        SIL1 silhouettes only, fast: overlays + sheet.png worst first
  sheet OUT RECORD.json                                       turnarounds: 8 angles x rest, real size, stylized (needs bpy)
  glb OUT --record RECORD.json [--views]                      OUT -> fish.glb + LOD1/LOD2 (Blender's Python: bpy): interior slot, rig with
                                                              jaw + gill covers, clips swim_loop/breathe_loop/gape/flare, swim extras, collision
  blockout OUT --record RECORD.json [--no-glb]                 OUT -> blockout.json + fish_blockout.glb: ellipsoid chain + fin plates,
                                                              the full export's rig, swim clips and collision (motion tests before detail)
  blockoutboard OUT RECORD_DIR... [--no-glb]                  a blockout of every record + board_blockout.json + side/top sheet
  front RECORD...                                               how wide its head and how far apart its eyes stand from straight ahead, beside a living one's (front.py)
  stable CREATURES_DIR                                        what keeps each finished pack from being stable (made.py): one line a fish
  ship OUT ENGINE_SPECIES_DIR [--lock ASSETS_LOCK]            copy fish*.glb to the engine folder and list them in assets.lock.json
"""
import sys, os, subprocess


def main(argv):
    if not argv or argv[0] in ('-h', '--help'):
        print(__doc__); return 0
    cmd, args = argv[0], argv[1:]
    if cmd == 'build':
        from .build import build
        res = int(args[args.index('--res') + 1]) if '--res' in args else 2048
        from .record import parse_style
        style = parse_style(args[args.index('--style') + 1]) if '--style' in args else None
        ao = args[args.index('--ao-style') + 1] if '--ao-style' in args else None     # default: env AO_STYLE (ao_style.py)
        build(args[0], args[1], res=res, eye_res=int(args[args.index('--eye-res') + 1]) if '--eye-res' in args else None, dense_form='--no-form' not in args, debug='--debug' in args, style=style, ao=ao)
        return 0
    if cmd == 'check':
        import json
        from .checks import check
        R = check(args[0], args[1], '--planted' in args, sweep='--quick' not in args)
        print(json.dumps({k: v for k, v in R.items() if k.endswith('_pass') or k in ('OP3_folds_by_region', 'PLANTED_caught', 'OP1_topology')}, indent=1, default=str))
        return 0
    if cmd == 'board':
        from .board import run
        only = args[args.index('--only') + 1].split(',') if '--only' in args else ()
        style = args[args.index('--style') + 1] if '--style' in args else ''
        srcs = [a for i, a in enumerate(args[1:], 1) if not a.startswith('--') and args[i - 1] not in ('--only', '--style')]
        res = run(args[0], srcs, only, style, quick='--quick' in args)
        for n, v in sorted(res.items()): print(n, v)
        return 0
    if cmd == 'deviate':
        from .deviate import run
        only = args[args.index('--only') + 1].split(',') if '--only' in args else ()
        srcs = [a for i, a in enumerate(args[1:], 1) if not a.startswith('--') and args[i - 1] != '--only']
        for n, v in sorted(run(args[0], srcs, only).items()): print(n, v)
        return 0
    if cmd == 'silboard':
        from .silhouette import board
        only = args[args.index('--only') + 1].split(',') if '--only' in args else ()
        srcs = [a for i, a in enumerate(args[1:], 1) if not a.startswith('--') and args[i - 1] != '--only']
        for n, v in sorted(board(args[0], srcs, only).items()): print(n, {k: v[k] for k in v if k != 'png'})
        return 0
    if cmd == 'sheet':
        from .sheet import sheet
        sheet(args[0], args[1]); return 0
    if cmd == 'ship':
        from .ship import ship
        lock = args[args.index('--lock') + 1] if '--lock' in args else None
        for r in ship(args[0], args[1], lock): print(r)
        return 0
    if cmd == 'front':
        import json
        from .form import Form
        from .front import check
        from .record import adapt
        bad = 0
        for p in args:
            R = check(Form(adapt(p)), json.load(open(p))); bad += sum(ok is False for _, ok, _, _ in R)
            print(f'{p.split("/")[-1][:-5]:30s}', '; '.join(f'{k} {v}' + (' not looked at' if ok is None else f' living {w} ' + ('ok' if ok else 'OFF')) for k, ok, v, w in R))
        return int(bad > 0)
    if cmd == 'stable':
        from .made import stable
        res = stable(args[0]); [print(f'{n:34s}', '; '.join(v) or 'stable') for n, v in res.items()]; print(f'{sum(not v for v in res.values())} of {len(res)} stable'); return 0
    if cmd == 'blockout':
        from .blockout import blockout
        rp = args[args.index('--record') + 1]; blockout(rp, args[0])
        if '--no-glb' in args: return 0
        script = os.path.join(os.path.dirname(__file__), 'blender', 'export_blockout.py')
        return subprocess.call([sys.executable, script, args[0], '--record', rp])
    if cmd == 'blockoutboard':
        from .blockout import board
        board(args[0], args[1:], glb='--no-glb' not in args); return 0
    if cmd == 'glb':
        script = os.path.join(os.path.dirname(__file__), 'blender', 'export_glb.py')
        return subprocess.call([sys.executable, script] + args)
    print(f'unknown command {cmd}\n{__doc__}'); return 2


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
