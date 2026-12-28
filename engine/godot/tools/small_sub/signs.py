"""The signs on her four controls (28 Dec 2026, Gary: "make them more descriptive visually for the function"): each says what happens, as a picture that reads at the size of a fingernail. Flat forms, m, y to the right, z up; sub_b.py lays them on the
controls and look/sub_line.gdshader lights them. A sign = [(form, what it is drawn in)], a form = its outline, or (outline, hole).
  lamps  a headlamp with its rays, as on every car      call   Atlas himself: his two long ears, his body, his eye (outline taken from his model, seen from the front)
  sonar  the round picture of a sonar: a ring, the beam that goes round in it, and what it met      watch  the moon and a fish: the lights go out, the fish come near"""
import math
import numpy as np
def arc(cx,cz,r,a,b,n=24): t=np.radians(np.linspace(a,b,n)); return [(cx+r*math.cos(i),cz+r*math.sin(i)) for i in t]
def band(cx,cz,r,w,a,b,n=28): return arc(cx,cz,r+w/2,a,b,n)+arc(cx,cz,r-w/2,b,a,n)
def smooth(P,n=8):      # a closed soft line through the points
    P=np.array(P,float); o=[]
    for i in range(len(P)):
        a,b,c,d=(P[(i+k)%len(P)] for k in (-1,0,1,2))
        for t in np.arange(n)/n: o.append(tuple(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3)))
    return o
def bar(a,b,w):      # a short stroke with round ends
    a,b=np.array(a),np.array(b); g=math.degrees(math.atan2(*(b-a)[::-1])); return arc(*b,w/2,g-90,g+90,9)+arc(*a,w/2,g+90,g+270,9)
flip=lambda P: [(-y,z) for y,z in P][::-1]
def smooth_open(P,n=8):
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
    # the round picture of a sonar (three arcs over a dot are a phone's sign for a network): a ring, the beam that goes round, and what it met
    s=[band(0,0,.0160,.0024,a,a+180,33) for a in (0,180)]+[band(0,0,.0080,.0015,a,a+180,25) for a in (0,180)]+[[(0,0)]+arc(0,0,.0150,34,86,16),arc(-.0098,-.0066,.0026,0,360,19)[:-1]]
    # the moon, and a fish that comes to it
    t=np.radians(60); m=arc(-.0165,0,.0104,48,312,34)+arc(-.0165+.0062,0,.0079,257,103,26)
    f=smooth([(-.0010,0),(.0030,.0040),(.0085,.0058),(.0140,.0040),(.0186,.0010),(.0232,.0054),(.0246,.0046),(.0228,0),(.0246,-.0046),(.0232,-.0054),(.0186,-.0010),(.0140,-.0040),(.0085,-.0058),(.0030,-.0040)])
    return {'lamps':[(D,'lit')]+[(r,'lit') for r in rays],'call':[(ear,'ink'),(flip(ear),'ink'),(body,'ink'),(arc(0,-.0012,.0066,0,360,37)[:-1],'pale'),(arc(0,-.0012,.0040,0,360,29)[:-1],'ink'),(arc(.0015,.0004,.0012,0,360,13)[:-1],'pale')],
        'sonar':[(q,'ink') for q in s],'watch':[(m,'lit'),(f,'lit'),(arc(.0034,.0012,.0009,0,360,11)[:-1],'hole')]}
if __name__=='__main__':      # a look at them, large and as small as from her seat
    import sys
    from PIL import Image,ImageDraw
    S=signs(); W=Image.new('RGB',(1600,560),(14,16,20)); d=ImageDraw.Draw(W,'RGBA')
    for i,(k,bg) in enumerate((('lamps',(8,9,11)),('call',(236,234,226)),('sonar',(240,178,40)),('watch',(16,17,20)))):
        for x,y,q in ((200+400*i,220,7000.),(200+400*i,490,1050.)):
            if k=='watch': d.rounded_rectangle((x-.039*q,y-.017*q,x+.039*q,y+.017*q),.017*q,fill=bg,outline=(60,64,70))
            else: r={'call':.0238,'sonar':.0225,'lamps':.018}[k]*q; d.ellipse((x-r,y-r,x+r,y+r),fill=bg)
            for P,c in S[k]: d.polygon([(x+a*q,y-b*q) for a,b in P],fill={'lit':(255,190,90),'ink':(26,30,36),'pale':(236,234,226),'hole':bg}[c])
    W.save(sys.argv[1])
