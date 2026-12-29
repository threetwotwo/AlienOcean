"""gear.py: what is bolted to the observer and what turns on it (27 Dec 2026). Each part names its job; the jet, the lamp insides, the tanks and the grips come from the second body and from Atlas.
x forward, y left, z up, metres. Rotor: Atlas's own jet (tools/atlas/parts.py), so that ship and scout share it."""
from kit import *
import kit, chassis as ch
def out_of(d): return Vector((1,0,0)).rotation_difference(Vector(d).normalized()).to_matrix().to_4x4()      # turns a part made along x to look along d
def at(p,d): return Matrix.Translation(Vector(p))@out_of(d)
def bolt(p,d,m,r=.011):
    """a flat hex head on its washer: seen under a metre and a half"""
    lathe('bolt',[(-.002,r*1.5),(.0035,r*1.45),(.0045,r),(.0115,r*.92),(.0115,.0001)],m,at(p,d),n=6,smooth=False)
def on_arch(t,u,r,s=1):      # a point of the arch: degrees from its top, across it, out from the ball's middle
    a=math.radians(t); w=r*math.cos(a); return Vector((u*ch.C_-w*ch.S_,r*math.sin(a)*s,u*ch.S_+w*ch.C_))
def grip(a,b,m,r=.0165):
    """a bar in its pocket: 33 mm of ribbed rubber for a wet or gloved hand, metal ends let into the walls"""
    a,b=Vector(a),Vector(b); n=17; tube('hold',[a,a.lerp(b,.5),b],r*.80,m['ti'],n=10,k=5); tube('grip_out',[a.lerp(b,t) for t in np.linspace(.10,.90,n)],[r*(1.08 if i%2 else .96) for i in range(n)],m['graph'],n=12,k=n)
def holds(m):
    for s in (-1,1):
        for t in ch.HOLDS: grip(on_arch(t,-.127,1.372,s),on_arch(t,.067,1.391,s),m)      # flush with the cover, 48 mm behind it for a gloved hand
def lid_bar(m):
    z=ch.onto('cover_top',[(-1.535,.32,.1)],(0,0,-1),0.)[0][2]-.004; grip((-1.535,-.120,z),(-1.535,.120,z),m)
def tanks(m):
    """what she stands on: two long pressure tubes, half let into the belly: water in to sink, air in to rise. Clamps carry them, a rubber sole takes the sand"""
    y,z,r,a,b=ch.TANK
    for s in (-1,1):
        J=T(0,y*s,z); e=np.radians(np.linspace(0,90,12)); spun('tank',[(a+r-r*math.cos(q),max(r*math.sin(q),.001)) for q in e]+[(b-r+r*math.cos(q),max(r*math.sin(q),.001)) for q in e[::-1]],m['under'],J,n=28,smooth=False)
        for x in (a+r,b-r): spun('tank_seam',[(-.012,r-.004),(-.009,r+.006),(.009,r+.006),(.012,r-.004)],m['graph'],J@T(x,0,0),n=28,smooth=False)
        for x in (a+.42,b-.42): spun('clamp',[(-.050,r-.006),(-.048,r+.014),(-.038,r+.020),(.038,r+.020),(.048,r+.014),(.050,r-.006)],m['slate'],J@T(x,0,0),n=28,smooth=False)
        ball('sole',((b-a)/2-.17,.062,.030),m['graph'],J@T((a+b)/2,0,-r-.004),e=5,n=20)
        for k in (-1,1):      # water comes in low on both flanks, as in a real boat's tanks; on the tank's end it was the pupil of an eye, and no ship has eyes
            d=(0,.80*k,-.60); lathe('valve',[(-.02,.044),(.006,.044),(.011,.039),(.011,.027),(.004,.025),(.004,.001)],m['graph'],at((a+.245,y*s+(r-.004)*d[1],z+(r-.004)*d[2]),d),n=20,k=8)
def axle(m,s):
    """one shaft through the arch's hub carries both: the lamp follows her eyes, the engine her hands. A bearing in the arch, a drive collar for each, a cap outside"""
    A=lambda y: at((ch.AX[0],y*s,ch.AX[2]),(0,s,0))
    lathe('shaft',[(1.38,.060),(2.02,.060)],m['ti'],A(0),n=28,smooth=False); spun('bearing',[(0,.176),(.006,.176),(.012,.168),(.012,.120),(.006,.112),(.006,.092),(.022,.088),(.024,.060)],m['ti'],A(ch.HUB+.030),n=40,smooth=False)
    for k in range(8): a=math.radians(22.5+45*k); bolt((ch.AX[0]+.146*math.cos(a),(ch.HUB+.041)*s,ch.AX[2]+.146*math.sin(a)),(0,s,0),m['ti'],.012)
def lamp(m,s):
    """a headlight: what one sees of it from the front, and the drive that turns it"""
    front(m,s); x,y,z=ch.AX; e_=kit.ERR; kit.ERR=.0012 if e_<.005 else e_
    for q in (-1,1): lathe('collar',[(.166,.150),(.178,.150),(.184,.142),(.184,.066)],m['slate'],at((x,y*s,z),(0,q,0)),n=32,smooth=False)      # the lamp's own drive
    kit.ERR=e_
FRONT=dict(x=.22,r=.216)      # everything bolted on before x, inside r of the lamp's axis, is its front: build.py BALL=... puts a new one on a hull that stays
def front(m,s):
    """a broad dark ring clamps a thick domed glass; a thin bright ring holds the glass in it. What lies behind the glass (seven cups, each with its light) is drawn by looking through it: look/ship_lamp.gdshader, which knows these sizes"""
    x,y,z=ch.AX; J=T(x+.345,y*s,z)
    e_=kit.ERR; kit.ERR=.0012 if e_<.005 else e_      # what the player sees from near is round
    spun('nose_rim',[(-.020,.2090),(-.004,.2125),(.010,.2120),(.020,.2070),(.0245,.1990),(.0240,.1900),(.0190,.1820),(.0110,.1765),(.0030,.1745)],m['graph'],J,n=72,err=.0005)
    spun('nose_ring',[(.0010,.1765),(.0085,.1755),(.0110,.1725),(.0095,.1690),(.0040,.1670),(-.0040,.1665)],m['ti'],J,n=72,err=.0004)
    g=np.linspace(0,1,9); spun('nose_lamp',[(-.004+.020*(1-v*v),max(.1672*v,.00001)) for v in g[::-1]],m['lamp'],J,n=48,err=.0004)
    kit.ERR=e_
def engine(m,s,parts,ap):
    """a jet in a cowl: water comes in round the lamp, five broad blades, four fins straighten it"""
    e_=kit.ERR; kit.ERR=.0016 if e_<.005 else e_; x,y,z=ch.AX; J=T(x,y*s,z); lathe('duct',[(-1.150,.258),(-1.150,.247),(-1.10,.243),(-.34,.243),(-.31,.258)],m['graph'],J,n=48,smooth=False)
    lathe('band',[(-.985,.290),(-.985,.318),(-.975,.326),(-.925,.326),(-.915,.318),(-.915,.290)],m['slate'],J,n=52,smooth=False); lathe('band_line',[(-.957,.324),(-.957,.3295),(-.943,.3295),(-.943,.324)],m['ochre'],J,n=52,smooth=False)
    kit.ERR=e_
    k0=len(OUT); parts(lambda: ap.thruster(None,(x-.99,y*s,z),(1,0,0),.226)); gone=[o for o in OUT[k0:] if o.name.split('.')[0] in ('duct','duct_in','duct_band')]; [OUT.remove(o) for o in gone]; [bpy.data.objects.remove(o) for o in gone]      # the cowl is its duct
    kit.ERR=.0016 if e_<.005 else e_
    for q in (-1,1):
        lathe('cap',[(.262,.120),(.274,.120),(.282,.108),(.282,.064),(.292,.058),(.292,.001)],m['slate'],at((x,y*s,z),(0,q,0)),n=32,smooth=False)
        for k in range(6): a=math.radians(60*k); q>0 and bolt((x+.090*math.cos(a),(y+.280)*s,z+.090*math.sin(a)),(0,s,0),m['ti'],.010)
    kit.ERR=e_
def ram(m,s,node):
    """a ram pulls the tail to its side: the cylinder hangs on the body, the bright rod on the tail"""
    a=Vector(ch.RAM[0]); b=Vector(ch.TJ)+Vector(ch.RAM[1]); a.y*=s; b.y*=s; L=(b-a).length; n='l' if s>0 else 'r'
    def cyl(): J=at(a,b-a); ball('ram_eye',(.036,.036,.036),m['ti'],J,n=16); lathe('ram_body',[(.02,.022),(.03,.032),(.05,.036),(L*.56,.036),(L*.56+.012,.032),(L*.56+.012,.020)],m['graph'],J,n=20,smooth=False); lathe('ram_ring',[(L*.50,.036),(L*.50,.041),(L*.54,.041),(L*.54,.036)],m['ti'],J,n=20,smooth=False)
    def rod(): J=at(b,a-b); ball('ram_eye',(.034,.034,.034),m['slate'],J,n=16); lathe('ram_rod',[(.02,.0165),(L*.72,.0165)],m['ti'],J,n=14,smooth=False)
    node('ram_'+n,cyl); node('rod_'+n,rod)
def details(m):
    tanks(m); holds(m)
    for s in (-1,1): axle(m,s)
    e1=Vector((-ch.PORT[2],0,ch.PORT[0])); e2=Vector((0,1,0)); c=Vector(ch.PORT)
    for k in range(12): a=math.radians(15+30*k); q=c*1.30+(e1*math.cos(a)+e2*math.sin(a))*.528; p=ch.onto('chassis',[q+c*.16],-c,0.)[0]; bolt(p,c,m['ti'],.012)      # round the way in
