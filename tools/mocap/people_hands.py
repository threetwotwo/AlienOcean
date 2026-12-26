"""How people's hands open and close on their way to a thing and back (26 Dec 2026; Gary: "See if you can use ready made motion too").
python people_hands.py KIN_MUS_UJI.mat OUT.json      (numpy, scipy; 5 s)
Source: KIN-MUS UJI, 22 people, 26 everyday jobs, a glove with 18 joint angles at 100 pictures a second, each job cut into reaching, using, letting go.
Jarque-Bou, Vergara, Sancho-Bru, Gracia-Ibanez, Roda-Sales, zenodo.org/records/3469380, CC BY 4.0 (named in assets/girl/walk/CREDITS.md).
Kept: for four kinds of hold the middle person's (median) angles over the way there and the way back, 25 steps each, and how long it took."""
import sys,json,numpy as np,scipy.io
N=25; COL=dict(index=(5,6),middle=(7,8),ring=(10,11),pinky=(14,15)); KIND=dict(bar=5,pull=9,stick=25,button=19)      # an iron's handle, a door handle, a spray bottle with a trigger, a keypad
def smooth(x): k=np.array([1,2,3,2,1])/9.; return np.convolve(np.pad(x,2,mode='edge'),k,'valid')
def curve(M,job,phase):
    r=[np.asarray(e.Kinematic_data,float) for e in M if e.ADL==job and e.Phase==phase and np.ndim(e.Kinematic_data)==2 and len(e.Kinematic_data)>20]
    t=np.linspace(0,1,N); X=np.array([[np.interp(t,np.linspace(0,1,len(q)),q[:,j]) for j in range(18)] for q in r]); m=np.nanmedian(X,0)
    c=lambda j:smooth(m[j]).round(1).tolist(); d={f:[c(a),c(b)] for f,(a,b) in COL.items()}; d['thumb']=[c(0),c(1),c(2),c(3)]; d['wrist']=[c(16),c(17)]
    d['s']=round(float(np.median([len(q) for q in r]))/100,2); return d
if __name__=='__main__':
    f=scipy.io.loadmat(sys.argv[1],squeeze_me=True,struct_as_record=False); M=next(v for k,v in f.items() if not k.startswith('__'))
    out=dict(about='recorded hands: degrees at 25 steps of the way; [knuckle, middle joint] of each finger, thumb [apart, across, middle, last], wrist; tools/mocap/people_hands.py')
    for k,j in KIND.items(): out[k]=dict(there=curve(M,j,1),back=curve(M,j,3)); print(k,out[k]['there']['s'],out[k]['back']['s'],'widest at',int(np.argmin(np.sum([out[k]['there'][g][0] for g in COL],0))/(N-1)*100),'%')
    json.dump(out,open(sys.argv[2],'w'),separators=(',',':'))
