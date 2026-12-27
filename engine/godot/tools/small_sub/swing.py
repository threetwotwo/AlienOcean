"""swing.py: can the floor lid swing open inside the hull? For a hinge at the front and at the back edge of the way in: how near the lid comes to the frame, covers and tanks at each angle (all forms as fields), and how far the way is free for her."""
import numpy as np, chassis as ch
c=np.array(ch.PORT,float); e=np.array([c[2],0,-c[0]]); e=e if e[0]>0 else -e; side=np.array([0,1.,0]); R=ch.R; r=ch.PORT_R
F=lambda P: np.minimum.reduce([ch.FORMS[k](*P.T) for k in ('chassis','cover_top','cover_low','cover_rib')]+[ch.tank(P[:,0],np.abs(P[:,1]),P[:,2])])
q=[]
for rr in np.linspace(0,r-.012,12):
    for a in np.linspace(0,2*np.pi,48,endpoint=False):
        for h in (np.sqrt(R*R-rr*rr)+.002,R-.115 if rr<.2 else np.sqrt(R*R-rr*rr)-.07): q.append(c*h+(e*np.cos(a)+side*np.sin(a))*rr)
q=np.array(q); print('axis',c.round(3),'front edge of the way in',(c*np.sqrt(R*R-r*r)+e*r).round(3),'back edge',(c*np.sqrt(R*R-r*r)-e*r).round(3))
for name,s in (('front',1),('back',-1)):
    for out in (.01,.03):
        H=c*(np.sqrt(R*R-r*r)+out)+e*s*(r+.02); row=[]
        for d in range(0,131,10):
            t=np.radians(-d); k=side*s; v=q-H; w=v*np.cos(t)+np.cross(k,v)*np.sin(t)+k*(v@k)[:,None]*(1-np.cos(t)); a=w+H; row.append((d,round(float(F(a).min())*1000),round(float((np.linalg.norm(a,axis=1)-R).min())*1000) if d else 0))
        print(name,out,'deg, mm to the hull, mm to the ball:',row)
t=np.linspace(-.35,1.4,36); 
for rad in (.30,.35,.38):
    ring=np.array([e*np.cos(a)*rad+side*np.sin(a)*rad for a in np.linspace(0,2*np.pi,24,endpoint=False)]); print('free way of',rad,[ (round(float(k),2),round(float(F(ring+c*(R+k)).min())*1000)) for k in np.arange(-.1,1.3,.15)])
