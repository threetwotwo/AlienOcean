import json,sys,numpy as np
from PIL import Image,ImageDraw
skin,grow,out,title=sys.argv[1:5]
S=json.load(open(skin));G=json.load(open(grow))
P=np.array(S['pos']).reshape(-1,3);I=np.array(S['idx']).reshape(-1,3)[S['rock_from']:]
cols=[c for k in G['cells'] for c in G['cells'][k]]
c=P[I].mean(1); c=c[c[:,2]>-2.35]
x0,x1,y0,y1=c[:,0].min()-3,c[:,0].max()+3,c[:,1].min()-3,c[:,1].max()+3; sc=24
W,H=int((x1-x0)*sc),int((y1-y0)*sc); im=Image.new('RGB',(W,H+150),(235,225,200)); d=ImageDraw.Draw(im)
tx=lambda x,y:((x-x0)*sc,(y1-y)*sc)
for p in c: X,Y=tx(p[0],p[1]); g=int(120+40*max(-1,min(1,p[2]))); d.point((X,Y),fill=(g,g,g))
pal={'brain':(60,150,120),'table':(220,190,120),'boulder':(150,110,170),'wall_whip':(30,30,30),'sponge':(90,90,200),'cup_coral':(240,120,30),'plate':(170,80,170),'crust':(210,140,160),'fan':(110,40,120),'staghorn':(250,250,230),'cathedral_spire':(170,180,230),'wall_plates':(120,60,200),'finger':(150,220,210),'leather':(190,140,160),'halimeda':(60,170,60),'turtle_grass':(120,150,110)}
cnt={}
for x in sorted(cols,key=lambda x:-x[7]):
  X,Y=tx(x[1],x[2]); R=x[7]*1.17*sc; d.ellipse((X-R,Y-R,X+R,Y+R),fill=pal.get(x[0],(255,0,0)),outline=(0,0,0)); cnt[x[0]]=cnt.get(x[0],0)+1
yy=H+8
for k,v in sorted(cnt.items(),key=lambda a:-a[1]): d.rectangle((8,yy,20,yy+10),fill=pal.get(k,(255,0,0))); d.text((26,yy-1),f'{k} {v}',fill=(0,0,0)); yy+=13
d.text((W//2-100,H+8),title+'\ntop view, 1 m = %d px'%sc,fill=(0,0,0))
im.save(out)
r=np.array([x[7] for x in cols]); D=2*1.17*r
print(len(cols),'D p10/50/90',np.percentile(D,[10,50,90]).round(2),'max',D.max().round(2),'big>1.5',(D>1.5).sum(),'med',((D>=.5)&(D<=1.5)).sum(),'small',(D<.5).sum())
