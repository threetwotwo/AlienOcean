"""The signs on her four controls (28 Dec 2026, Gary: "make them more descriptive visually for the function"): each says what happens, as a picture that reads at the size of a fingernail. Flat forms, m, y to the right, z up; sub_b.py lays them on the
leather to the left of each control (29 Dec: "Maybe the sign can be separated") and look/sub_line.gdshader lights them. A sign = [(outline, lit or hole)].
  lamps  a headlamp with its rays, as on every car      call   Atlas himself: his two long ears, his body, his eye (outline taken from his model, seen from the front)
  sonar  the round picture of a sonar: a ring, the beam that goes round in it, and what it met      watch  a fish asleep in the moon: the lights go out, the fish stay near"""
import math
import numpy as np
def arc(cx,cz,r,a,b,n=24): n=max(5,int(n*.62)); t=np.radians(np.linspace(a,b,n)); return [(cx+r*math.cos(i),cz+r*math.sin(i)) for i in t]
def band(cx,cz,r,w,a,b,n=28): return arc(cx,cz,r+w/2,a,b,n)+arc(cx,cz,r-w/2,b,a,n)
def smooth(P,n=5):      # a closed soft line through the points
    P=np.array(P,float); o=[]
    for i in range(len(P)):
        a,b,c,d=(P[(i+k)%len(P)] for k in (-1,0,1,2))
        for t in np.arange(n)/n: o.append(tuple(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3)))
    return o
def bar(a,b,w):      # a short stroke with round ends
    a,b=np.array(a),np.array(b); g=math.degrees(math.atan2(*(b-a)[::-1])); return arc(*b,w/2,g-90,g+90,9)+arc(*a,w/2,g+90,g+270,9)
flip=lambda P: [(-y,z) for y,z in P][::-1]
def smooth_open(P,n=5):
    P=[P[0]]+list(P)+[P[-1]]; Q=np.array(P,float); o=[]
    for i in range(1,len(Q)-2):
        a,b,c,d=Q[i-1],Q[i],Q[i+1],Q[i+2]
        for t in np.arange(n)/n: o.append(tuple(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3)))
    return o+[tuple(Q[-1])]
def signs():
    # the headlamp: a D whose flat side is its glass, and four rays that fall forward and down, to the left as on a car's lever
    D=smooth_open([(.0008,.0092),(.0062,.0082),(.0100,.0040),(.0108,0),(.0100,-.0040),(.0062,-.0082),(.0008,-.0092)]); rays=[bar((-.0030,z),(-.0112,z-.0024),.0022) for z in (.0078,.0030,-.0018,-.0066)]
    # Atlas: half of him, then the other half
    ear=smooth([(-.0060,.0078),(-.0096,.0112),(-.0136,.0108),(-.0166,.0072),(-.0182,.0020),(-.0184,-.0040),(-.0172,-.0094),(-.0152,-.0124),(-.0138,-.0112),(-.0136,-.0060),(-.0132,-.0008),(-.0120,.0038),(-.0100,.0062),(-.0078,.0060)])
    body=arc(0,-.0012,.0098,0,360,49)[:-1]
    # the round picture of a sonar (three arcs over a dot are a phone's sign for a network): a ring, the beam that goes round in it, and what it met
    s=[band(0,0,.0158,.0030,a,a+180,33) for a in (0,180)]+[band(0,0,.0078,.0024,a,a+180,25) for a in (0,180)]+[[(0,0)]+arc(0,0,.0148,44,82,14),arc(-.0113,-.0040,.0024,0,360,17)[:-1]]
    # one sign (Gary, 29 Dec: "unify the crescent moon and fish into one symbol"): a fish that sleeps in the hollow of the moon
    turn=lambda P,k,x,z,a: [(x+k*(u*math.cos(a)-v*math.sin(a)),z+k*(u*math.sin(a)+v*math.cos(a))) for u,v in P]; R,off,r=.0185,.0056,.0156; x=(off*off+R*R-r*r)/(2*off); y=math.sqrt(R*R-x*x); a,b=math.degrees(math.atan2(y,x)),math.degrees(math.atan2(y,x-off)); m=turn(arc(0,0,R,a,360-a,60)+arc(off,0,r,360-b,b,50),1,0,0,.31)
    f=turn(smooth([(-.0010,0),(.0030,.0046),(.0085,.0066),(.0140,.0046),(.0182,.0012),(.0232,.0058),(.0246,.0050),(.0226,0),(.0246,-.0050),(.0232,-.0058),(.0182,-.0012),(.0140,-.0046),(.0085,-.0066),(.0030,-.0046)]),.88,-.0042,-.0034,.25); e=turn(arc(.0036,.0013,.0012,0,360,13)[:-1],.88,-.0042,-.0034,.25)
    disc=lambda x,z,r,n: arc(x,z,r,0,360,n)[:-1]; big=lambda P,k: [(k*a,k*b) for a,b in P]
    return {'lamps':[(big(q,1.30),'lit') for q in [D]+rays],'call':[(big(q,1.12),w) for q,w in [(ear,'lit'),(flip(ear),'lit')]+[(band(0,-.0012,.0082,.0032,a,a+180,25),'lit') for a in (0,180)]+[(disc(0,-.0012,.0043,29),'lit'),(disc(.0014,.0003,.0012,13),'hole')]],
        'sonar':[(big(q,1.13),'lit') for q in s],'watch':[(m,'lit'),(f,'lit'),(e,'hole')]}
if __name__=='__main__':      # a look at them, large and as small as from her seat
    import sys
    from PIL import Image,ImageDraw
    S=signs(); W=Image.new('RGB',(1600,560),(14,16,20)); d=ImageDraw.Draw(W)
    for i,k in enumerate(S):
        for x,y,q in ((200+400*i,220,7000.),(200+400*i,490,1050.)):
            for P,c in S[k]: d.polygon([(x+a*q,y-b*q) for a,b in P],fill=(255,190,90) if c=='lit' else (14,16,20))
    W.save(sys.argv[1])
