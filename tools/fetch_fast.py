#!/usr/bin/env python3
"""All of assets.lock.json at once instead of one after the other: 5.6 GB in 85 s from the project files' network folder, where fetch_assets.py took hours (29 Dec 2026).

The same rules (it imports fetch_assets.py for them): what is present with the right md5 stays, every file is md5-checked before it is written. Packs are first copied whole to a scratch folder, then opened there.
Usage: [ONLY=mint_leaves_v319] python3 tools/fetch_fast.py [scratch folder, default a new one in /tmp]      ONLY: just the packs with that in their name, in seconds (all present files are read through otherwise).      Last line: "DONE bad 0" = all there. Afterwards the models must be read in once: godot --headless --import.
"""
import sys,os,json,hashlib,shutil,collections,tempfile
from concurrent.futures import ThreadPoolExecutor
import fetch_assets as F
R=F.REPO; TMP=sys.argv[1] if len(sys.argv)>1 else tempfile.mkdtemp(prefix='packs_')
lock=[f for f in json.load(open(R+'/assets.lock.json'))['files'] if os.environ.get('ONLY','') in f['store']]; by=collections.defaultdict(list)
for f in lock:
    d=os.path.join(R,f['path'])
    if os.path.exists(d) and os.path.getsize(d)==f['bytes'] and F.md5(d)==f['md5']: continue
    s=f['store']; s=s[len('project files '):] if s.startswith('project files ') else s; by[s if s.endswith('.tar') else 'loose'].append((s,f))
print('to get',{k.split('/')[-1]:len(v) for k,v in list(by.items())[:60]},flush=True); bad=[]
def put(f,raw):
    d=os.path.join(R,f['path']); os.makedirs(os.path.dirname(d),exist_ok=True); open(d,'wb').write(raw)
def loose(q):
    s,f=q; p=os.path.join('/mnt/project-files',s,os.path.basename(f['path']))
    try: raw=open(p,'rb').read()
    except OSError as e: bad.append((f['path'],str(e))); return
    if hashlib.md5(raw).hexdigest()!=f['md5']:
        raw=F.png_without_provenance(p)
        if raw is None or hashlib.md5(raw).hexdigest()!=f['md5']: bad.append((f['path'],'md5')); return
    put(f,raw)
def pack(k):
    dd=TMP+'/'+k.replace('/','_')+'.d'; os.makedirs(dd,exist_ok=True); loc=dd+'/'+os.path.basename(k); shutil.copyfile('/mnt/project-files/'+k,loc); packs={}
    for s,f in by[k]:
        raw=F.from_pack(packs,loc,f)
        if raw is None or hashlib.md5(raw).hexdigest()!=f['md5']: bad.append((f['path'],'pack '+k))
        else: put(f,raw)
    os.remove(loc); print('pack',k,len(by[k]),flush=True)
with ThreadPoolExecutor(6) as P, ThreadPoolExecutor(24) as L:
    a=[P.submit(pack,k) for k in sorted((k for k in by if k!='loose'),key=lambda k:-len(by[k]))]; b=[L.submit(loose,q) for q in by['loose']]
    for q in a: q.result()
    print('packs done',flush=True)
    for q in b: q.result()
print('DONE bad',len(bad),bad[:20],flush=True); sys.exit(bool(bad))
