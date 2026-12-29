"""reach.py: how her finger comes to each control of the dashboard. Run it after a control has moved (cabin.py KEYS, ROW) or changed its height (sub_b.py key): it writes way, axis, palm, at and travel into
core/m09_vessel/small_sub.json. Rules and record: plans/companions/GRIPS.md in the project files; check: tests/test_sub_play.gd -- --only hands (and "the quiet watch").
  python reach.py          (any python with numpy, scipy)"""
import json,os,re,sys
import numpy as np
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE); import cabin as cb
RECORD=os.path.join(HERE,'../../core/m09_vessel/small_sub.json')
FACE=dict(call=.0046,sonar=.0217,watch=.0122,lamps=.0043)      # m: how far its face stands over the board (his: the middle of the hollow); the lever: over the place it is held at (record: reach)
TRAVEL=dict(call=.0045,sonar=.0110,watch=0.,lamps=0.)
ASIDE=dict(watch=-.0155)      # the slider stands at the dark end of its slot while it is off (sub_b.py SLIDE): so far to her right of the middle
FINGER=.0066; ROLL=20.; SHOULDER=(.133,.067,-.234)      # what of her fingertip lies before the place it aims at; degrees toward the thumb's side; hers as she sits
unit=lambda v: np.array(v,float)/np.linalg.norm(v); game=lambda q: np.array([-q[1],q[2],-q[0]])
def reach(k):
    at,out=map(game,cb.face(*cb.KEYS[k])); out=unit(out); s=-1 if at[0]<0 else 1; up=np.array([0,1.,0]); y=unit(at+out*FACE[k]-np.array(SHOULDER)*[s,1,1]); z=unit(up-y*(up@y)); r=np.radians(ROLL)*s; z=z*np.cos(r)+np.cross(y,z)*np.sin(r)
    return dict(way=out,axis=np.cross(y,z)*-s,palm=.8*y-.6*z,at=out*(FACE[k]+FINGER)+unit(np.cross(up,out))*ASIDE.get(k,0.)),float(np.degrees(np.arccos(y@-out)))
if __name__=='__main__':
    L=open(RECORD).read().split('\n')
    for i,l in enumerate(L):
        m=re.search(r'"node": "key_(\w+)"',l)
        if not m: continue
        g,slant=reach(m[1])
        for q,v in g.items(): l=re.sub(r'"%s": \[[^\]]*\]'%q,'"%s": [%s]'%(q,', '.join(('%.4f' if q=='at' else '%.3f')%u for u in v)),l)
        L[i]=re.sub(r'"travel": [\d.]+','"travel": %.4f'%TRAVEL[m[1]],l); print(f'{m[1]}: her finger meets it at {slant:.0f} degrees')
    s='\n'.join(L); json.loads(s); open(RECORD,'w').write(s)
