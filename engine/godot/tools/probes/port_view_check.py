"""Offline check of look/port_view.gdshaderinc (port_sin_air + placement) against a brute-force Snell trace.
For random eye/point pairs: the air ray found must, traced through pane and water by Snell, pass within 1 mm of P."""
import math, random
NW=1.333
def sin_air(a,t,z,R,ng):
    if R<1e-5: return 0.0
    s=min(max(R/math.sqrt(R*R+a*a),0),0.9995)
    for _ in range(8):
        s2=s*s; qa=max(1-s2,1e-6); qg=max(ng*ng-s2,1e-6); qw=max(NW*NW-s2,1e-6)
        f=a*s/math.sqrt(qa)+t*s/math.sqrt(qg)+z*s/math.sqrt(qw)-R
        df=a/qa**1.5+t*ng*ng/qg**1.5+z*NW*NW/qw**1.5
        s=min(max(s-f/max(df,1e-6),0),0.9995)
    return s
worst=0; bad=0
random.seed(1)
for i in range(20000):
    a=random.uniform(0.3,8); t=random.choice([0.0,0.15,0.3]); z=random.uniform(0,25); R=random.uniform(0,20); ng=1.49
    s=sin_air(a,t,z,R,ng)
    # trace: lateral run = a tan(th_a) + t tan(th_g) + z tan(th_w)
    sg=s/ng; sw=s/NW
    run=a*s/math.sqrt(1-s*s)+t*sg/math.sqrt(1-sg*sg)+z*sw/math.sqrt(1-sw*sw)
    err=abs(run-R)
    if s>=0.9995-1e-9: continue   # grazing beyond reach (point not visible at all)
    worst=max(worst,err); bad+=err>1e-3
print('cases',i+1,'worst lateral miss m %.2e'%worst,'misses>1mm',bad)
