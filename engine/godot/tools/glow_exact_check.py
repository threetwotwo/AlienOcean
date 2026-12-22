"""Glow exact check (look thread 21 Dec): the water glow's in-scatter J against an exact single-scatter integral.

Scene: a point h m over lit sand (radiance 1, seen through exp(-c h / mu)), sky radiance 0.3 above, optional dark
wall (radiance 0.12) a few metres ahead, HG phase g = 0.9 (look/water_physics W_G), b and c of the nemo lagoon.
'current' = the glow's own half-space formula b (L_sky (1 - Wd) + L_sand Wd) (look/water_physics w_glow).
'dE' = delta-Eddington: forward peak f = g^2 kept on the ray (returns the target), broad lobe b (1 - f), g' = (g - f) / (1 - f).
Result 21 Dec: current is ~1.7x exact on a level open ray and 3-4x next to a dark wall 1-6 m away; dE tracks exact.
Run: python3 glow_exact_check.py
"""
import numpy as np
g=0.9; c=0.085; b=0.022
def hg(mu,g): return (1-g*g)/(4*np.pi*(1+g*g-2*g*mu)**1.5)
# directions grid
n=800; th=np.linspace(0,np.pi,n); ph=np.linspace(0,2*np.pi,2*n,endpoint=False)
T,P=np.meshgrid(th,ph,indexing='ij'); dO=np.sin(T)*(np.pi/n)*(np.pi/n)
w=np.stack([np.sin(T)*np.cos(P),np.cos(T),np.sin(T)*np.sin(P)],-1)  # y up; theta from +y
def J(h,dy,Ldist,Ls=1.0,Lsky=0.3,Lw=0.12,wall=True):
    d=np.array([np.sqrt(1-dy*dy),dy,0.0])
    mu=w@d
    p=hg(mu,g)
    L=np.where(w[...,1]<0, Ls*np.exp(-c*h/np.maximum(-w[...,1],1e-3)), Lsky)
    if wall:
        # vertical wall plane x=Ldist ahead (point at x=0), blocks directions with w_x>0 hitting it before floor/sky
        tx=np.where(w[...,0]>1e-4, Ldist/np.maximum(w[...,0],1e-4), np.inf)
        tf=np.where(w[...,1]<0, h/np.maximum(-w[...,1],1e-4), np.inf)
        hit=(tx<tf)&(tx<50)
        L=np.where(hit, Lw*np.exp(-c*tx), L)
    return b*(p*L*dO).sum()
def model(dy,Ls=1.0,Lsky=0.3):
    Wd=np.clip(0.5+0.548*(-dy)/(abs(dy)+0.118),0,1)
    return b*(Lsky*(1-Wd)+Ls*Wd)   # the glow: b x (E / pi) x lobe share, E = pi L
for h in [0.8,1.5]:
  for dy in [0.0,-0.1]:
    for Ld in [1,3,6]:
        print(f'h {h} dy {dy} wall {Ld} m: exact {J(h,dy,Ld):.5f}  no-wall {J(h,dy,Ld,wall=False):.5f}  current {model(dy):.5f}')
print('--- delta-Eddington check')
f=g*g; gp=(g-f)/(1-f)
def Jbroad(h,dy,Ls=1.0,Lsky=0.3,att=True):
    d=np.array([np.sqrt(1-dy*dy),dy,0.0]); p=hg(w@d,gp)
    L=np.where(w[...,1]<0, Ls*(np.exp(-c*h/np.maximum(-w[...,1],1e-3)) if att else 1.0), Lsky)
    return b*(1-f)*(p*L*dO).sum()
for h in [0.8,1.5]:
  for dy in [0.0,-0.1,-0.3]:
    for Ld,Lt in [(3,0.12),(6,0.12),(1e9,None)]:
        wall=Ld<1e8; ex=J(h,dy,Ld if wall else 1,wall=wall)
        # target radiance along ray: wall, else floor hit / horizon
        if not wall: Lt = np.exp(-c*h/max(-dy,1e-3)) if dy<0 else 0.0
        dE=Jbroad(h,dy)+b*f*Lt*np.exp(-c*(Ld if wall else 0))
        dE0=Jbroad(h,dy,att=False)+b*f*Lt
        Wd=np.clip(0.5+0.548*(-dy)/(abs(dy)+0.118),0,1)
        print(f'h {h} dy {dy} wall {Ld if wall else "none"}: exact {ex:.4f} dE(att) {dE:.4f} dE(no att) {dE0:.4f} current {b*(0.3*(1-Wd)+Wd):.4f}')
