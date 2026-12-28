"""fit.py DIR [act ...]: her body (written by tools/ship_fit.gd) against the forms of the cabin (cabin.py): how deep skin and clothes go into each of them, where, and what comes nearest where nothing should touch.
Gary, 28 Dec 2026: "everything that can interact or be touch with her feels safe, ergonomic". mm; + = room, - = that deep inside.
--check: exit 1 if she sits over her cushion or deep in it, or goes into anything hard. --lift M puts her M higher (a planted fault: as she sat until 28 Dec, .035)."""
import sys,json,numpy as np,cabin as cb
CHECK='--check' in sys.argv; LIFT=float(sys.argv[sys.argv.index('--lift')+1]) if '--lift' in sys.argv else 0.; A_=[a for i,a in enumerate(sys.argv[1:]) if not a.startswith('--') and sys.argv[i]!='--lift']; D=A_[0]; ACTS=A_[1:] or ['rest','ahead','back','left','right','climb','dive','lamps','sonar','call','watch']
FORMS={k:cb.FORMS[k] for k in ('pilot','pilot_shell','pilot_foot','dash')}
_REST=[]
def load(a):      # her pelvis is held where it is at rest: between two ticks the ship has moved on by up to 8 cm
    P,B,j=_load(a); r=_REST[0] if _REST else _load('rest')[1]['pelvis']; _REST[:]=[r]; k=r-B['pelvis']; return {n:v+k for n,v in P.items()},{n:v+k for n,v in B.items()},j
def _load(a):      # name -> points in the builder's axes; the bones
    j=json.load(open(f'{D}/{a}.json')); P={}; f=lambda v: np.stack([-v[:,2],-v[:,0],v[:,1]],1).astype(float)
    for id_,M in j['stand'].items():
        p=np.fromfile(f'{D}/{id_}.p','<f4').reshape(-1,3); M=np.array(M).reshape(-1,3,4); h=np.c_[p,np.ones(len(p))]
        if len(M)==1 and not len(np.fromfile(f'{D}/{id_}.b','<i4')): v=h@M[0].T
        else: ix=np.fromfile(f'{D}/{id_}.b','<i4').reshape(len(p),-1); w=np.fromfile(f'{D}/{id_}.w','<f4').reshape(len(p),-1); v=sum(np.einsum('nij,nj->ni',M[ix[:,k]],h)*w[:,k,None] for k in range(ix.shape[1]))
        P.setdefault(id_.rsplit('_',1)[0],[]).append(f(v))
    return {n:np.concatenate(v) for n,v in P.items()},{n:f(np.array([v]))[0] for n,v in j['bones'].items()},j
def check():
    bad=0; soft=('pilot',)
    for a in ACTS:
        P,B,j=load(a); v=np.concatenate([q for n,q in P.items() if n.split('_LOD')[-1] in ('0',n)])+[0,0,LIFT]; v=v[np.linalg.norm(v[:,:2]-[cb.DRIVER[0]+.15,0],axis=1)<.75]; r=[]
        for f,g in FORMS.items():
            d=g(*v.T); m=d.min()*1000; ok=-22<m<-2 if f=='pilot' and a=='rest' else m>-26 if f=='pilot' else m>-6; r.append(f"{f} {m:.0f}{'' if ok else ' FAIL'}"); bad+=not ok
        u=v-[cb.DRIVER[0],0,cb.Z0]; u=v[(abs(u[:,1])<.15)&(u[:,0]>-.05)&(u[:,0]<.20)&(u[:,2]<.12)]; m=FORMS['pilot'](*u.T).min()*1000; r.append(f"under her {m:.0f}{'' if -22<m<-2 else ' FAIL'}"); bad+=not -22<m<-2
        h=np.linalg.norm(P['girl_skin_LOD0'],axis=1).max(); r.append(f'glass {(1.16-h)*1000:.0f}'+('' if h<1.10 else ' FAIL')); bad+=h>=1.10; print(f"{'FAIL' if any('FAIL' in q for q in r) else 'PASS'} {a}: mm of room (- = in it): "+', '.join(r))
    print(f'{bad} FAILED' if bad else 'ALL PASS'); sys.exit(bool(bad))
if __name__=='__main__':
    if CHECK: check()
    for a in ACTS:
        P,B,j=load(a); print(f'== {a}   lever {j.get("lever")} stick {j.get("stick")}')
        if a==ACTS[0]: print('   parts',{n:len(v) for n,v in P.items()})
        for s in 'lr':
            b=[B[k+'_'+s]-np.array([cb.DRIVER[0],0,cb.Z0]) for k in ('upperarm','lowerarm','hand')]; print(f'   {s}: '+'  '.join(f'{n} {c[0]*1000:.0f} {c[1]*1000:.0f} {c[2]*1000:.0f}' for n,c in zip(('shoulder','elbow','wrist'),b)),f'  elbow bent {180-np.degrees(np.arccos(np.dot(b[1]-b[0],b[2]-b[1])/np.linalg.norm(b[1]-b[0])/np.linalg.norm(b[2]-b[1]))):.0f} deg')
        for f,g in FORMS.items():
            for n,v in P.items():
                v=v[np.random.default_rng(1).permutation(len(v))[:12000]]; d=g(*v.T); i=int(d.argmin())
                if d[i]<.02: k=v[d<-.004]; print(f'   {f:12s} {n:18s} nearest {d[i]*1000:6.0f} mm at x {v[i][0]:.2f} y {v[i][1]:.2f} z {v[i][2]:.2f}'+(f'   {len(k)*100/len(v):.1f}% of it deeper than 4 mm, x {k[:,0].min():.2f}..{k[:,0].max():.2f} y {k[:,1].min():.2f}..{k[:,1].max():.2f} z {k[:,2].min():.2f}..{k[:,2].max():.2f}' if len(k) else ''))
        r=np.concatenate(list(P.values())); q=np.linalg.norm(r,axis=1); i=int(q.argmax()); print(f'   glass: {(1.16-q[i])*1000:.0f} mm at {np.round(r[i],2)}')
