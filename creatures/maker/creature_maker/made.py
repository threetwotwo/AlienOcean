"""What made a fish: the maker's own code and the species record, each as one short number, written into the build (made.json) and from there into
every GLB (extras alien_ocean.swim.made). A pack is stable when both steps were run by the same maker on the same record, that record lies in
creatures/maker/records, and the maker is the one in the repo: then anybody can make the same fish again (Gary, 28 Dec 2026: "Let the bony fish maker be
stable first"). `python -m creature_maker stable CREATURES_DIR` reads it off the packs in the game and says what is missing."""
import glob, hashlib, json, os, struct

HERE = os.path.dirname(os.path.abspath(__file__)); RECORDS = os.path.join(os.path.dirname(HERE), 'records'); CODE = ('.py', '.js', '.json')
CLIPS = ('breathe_loop', 'feed', 'yawn', 'startle', 'threat', 'curious')                         # what eating and faces play
HEAD = ('reach_deg', 'drives', 'track', 'ease', 'throat_rule', 'neck', 'cheek', 'water')         # ... and read (extras head_motion)


def maker():
    """the maker's code as one number: every source file's path and text, so a frozen copy of it gives the same one."""
    h = hashlib.sha256()
    for d, ds, fs in sorted(os.walk(HERE)):
        ds[:] = [q for q in ds if q != '__pycache__']
        for f in sorted(fs):
            if f.endswith(CODE): p = os.path.join(d, f); h.update(os.path.relpath(p, HERE).encode() + b'\0' + open(p, 'rb').read() + b'\0')
    return h.hexdigest()[:12]


def record(path):
    """a record as one number: its values, however the file is laid out."""
    return hashlib.sha256(json.dumps(json.load(open(path)), sort_keys=True, separators=(',', ':')).encode()).hexdigest()[:12]


def note(path): return dict(maker=maker(), record=record(path))


def write(out, now):
    """the build step's note (taken when it began: the code on disk may change while it runs)."""
    json.dump(dict(build=now), open(os.path.join(out, 'made.json'), 'w'))


def read(out, path):
    """both steps' notes, for the export; a build without one says so."""
    p = os.path.join(out, 'made.json'); return dict(build=json.load(open(p))['build'] if os.path.exists(p) else None, export=note(path))


def extras(glb):
    """the swim extras of a pack's GLB (its JSON part alone is read)."""
    with open(glb, 'rb') as f: f.read(12); n, _ = struct.unpack('<II', f.read(8)); js = json.loads(f.read(n))
    return next((q['extras']['alien_ocean']['swim'] for q in js['nodes'] if 'swim' in (q.get('extras') or {}).get('alien_ocean', {})), {}), [a.get('name') for a in js.get('animations', [])]


def faults(folder, now=None, known=None):
    """what keeps one pack from being stable, as plain lines; none = stable as far as a machine can say."""
    now = now or maker(); known = {record(p) for p in glob.glob(os.path.join(RECORDS, '*.json'))} if known is None else known
    sw, clips = extras(os.path.join(folder, 'fish_near.glb')); m, out = sw.get('made'), []
    if not m: out.append('does not say what made it')
    else:
        b, e = m.get('build') or {}, m['export']
        if b != e: out.append('built and exported by two makers or from two records')
        if e['maker'] != now or b.get('maker') != now: out.append('made by another maker than the repo\'s')
        if e['record'] not in known: out.append('its record is not in the repo')
    head = sw.get('head_motion') or {}; lost = [k for k in HEAD if k not in head] + [c for c in CLIPS if c not in clips]
    if lost: out.append('lacks ' + ', '.join(lost))
    return out


def stable(root):
    """{fish: faults} of every pack in the engine's creatures folder that this maker made."""
    now = maker(); known = {record(p) for p in glob.glob(os.path.join(RECORDS, '*.json'))}
    return {os.path.basename(d): faults(d, now, known) for d in sorted(glob.glob(os.path.join(root, '*_nemo'))) if os.path.exists(os.path.join(d, 'fish_near.glb'))}
