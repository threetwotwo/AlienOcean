# key_hair.py OUT.npz OUT.raw : the game's locks (locks.py) as they stand in the calm garden's key picture (25 Dec 2026)
# There the camera looks up at her from the front, close by: the curl is the tallest line of her outline and one sees its foot, which the player never does from behind. Same locks, same combing;
# only the big shape is set by hand to the outline picked for that picture (redesign_dec22/garden_girl, measured in her made pose): a curl half as thick again and a little higher above the band, with a broad foot; a rounder bob; ends that hold together.
# Then, with a folder of its own so that the game's hair stays: girl_hair_build.gd -- OUT.raw DIR and HAIR_DIR=DIR girl_hair_pose.gd -- PLACE.json OUT.res
import sys,numpy as np, locks as L
a=np.array; ss=L.ss
WIDE=1.08; DEEP=1.02; UP=.008                      # the soft form against the game's: half width, depth, height of the crown
LOW_X=a([.168,.190,.216,.224,.218]); LOW_B=a([.165,.180,.196,.202,.205])      # ... and its lowest five heights: there the game runs in towards her neck, so that one sees it from behind; here the bob stands off
CURL=a([[-.003,.058,1.592],[-.005,.047,1.626],[-.003,.037,1.655],[.005,.03,1.681],[.02,.025,1.703],[.041,.022,1.716],[.068,.022,1.722],[.094,.027,1.717],[.115,.038,1.703],[.124,.054,1.683],[.118,.072,1.663]])
CURLS=[(0,.0085,.031,1.0),(2.1,.0095,.029,.95),(4.2,.0085,.028,.91),(1.05,.0165,.014,.93),(3.15,.0170,.012,.98),(5.25,.0165,.013,.88),(.2,.0185,.0085,.97),(2.3,.0188,.0095,.90),(4.3,.0180,.0085,.95)]      # nearer to the eye than ever in the game: more, finer strands
CK=2.40                                              # the curl's thickness (1.65 in the game)
BROW=.022; FLICK=.20; WAVE=.45; LIFT=.018; STIFF=3.0             # ends that turn out, that wind, how much higher the lowest end lies, how much better a lock keeps its shape than in a swim
def shape():
    ex,ef,ez=L.EX.copy(),L.EF.copy(),L.EZ.copy(); L.front=lambda x,z,d=0.: L.Y0-(np.interp(z,ez,ef)-d)*np.sqrt(np.clip(1-(x/(np.interp(z,ez,ex)-d))**2,.0,1))      # the fringe stays the game's, both brows free
    L.EX=L.EX*WIDE; L.EB=L.EB*DEEP; L.EF=L.EF*DEEP; L.EX[:5]=LOW_X; L.EB[:5]=LOW_B; L.EZ=L.EZ+UP*ss(1.50,1.63,L.EZ); L.CURL=CURL; L.CK=CK; L.RUN=.64; L.FINE=2.0; L.CURLS=CURLS; L.FOOT=1.6; L.DENT=.17; L.DENTW=.22; L.STIFF={k:v*(STIFF if k not in(7,8) else 1.) for k,v in L.STIFF.items()}; was=L.path; env=L.env
    def round_cup(az,z,d=0.):      # what hangs in front of the ear cups' lower half stays inside them, the cups stay whole and red
        P=env(az,z,d); P[...,0]*=1-.24*ss(.24,-.06,np.cos(az))*ss(1.45,1.38,z); return P
    L.env=round_cup
    def path(az,zr,ze,d,g,whorl=False,sweep=0.,flick=0.,wave=0.,n=9,sink=0.): return was(az,zr,ze+LIFT*ss(1.40,1.26,ze),d,g,whorl,sweep,flick*FLICK,wave*WAVE,n,sink)
    L.path=path
    fr=L.fringe; L.fringe=lambda x0,z0,x1,z1,d=.004,bow=.0,n=8: fr(x0,z0,x1,z1+(BROW*L.ss(.0,.05,x1) if z1>1.43 else 0),d,bow,n)      # her new brows stand higher (26 Dec), and from below the locks swept to her left lay across that brow
if __name__=='__main__':
    shape(); LK,g=L.grow(); L.pack(LK,g,sys.argv[1]); L.export(LK,g,sys.argv[2])
