"""All figures of the game, built from one kit: body, clothes, armour, hair, weapons."""
from anime import *
import functools
from char import solve
BUILD={}
def fig(f): BUILD[f.__name__]=f; return f
def dyed(name,col,tex='outfit_mindfront_kimono_dye.jpg',dirt=None): return cloth_tex('uv'+name,tex,col,dirt=dirt or tuple(x*.45 for x in col))
SLIM={'macrodetails/universal-male-young-averagemuscle-averageweight':.75,'macrodetails/universal-male-young-maxmuscle-averageweight':.25}
ATH={'macrodetails/universal-male-young-averagemuscle-averageweight':.35,'macrodetails/universal-male-young-maxmuscle-averageweight':.65}
def hold_hips(c,co):
    """skirt of a robe hangs from the hips; returns free weights for the cloth"""
    b=c.b; P=co['P']; arms=sum(c.jw(co['W'],s+k) for s in('Left','Right') for k in('Arm','ForeArm','Hand')); W=co['W'].copy(); hip=b.bn.index('root'); y=b.J['spine04____head'][1]
    k=np.clip((y+.0-P[:,1])/.1,0,1)*(arms<.3); W=W*(1-k[:,None]); W[:,hip]+=k; co['W']=W; side=np.clip((y-.06-P[:,1])/.12,0,1); side[arms>.3]=0; side[np.abs(P[:,0])>.36]=0; return smooth(side)
def coat(c,mat,hem,rag=.03,f=30,name='outfit_mindfront_kimono',stiff=.15,sleeve=None):
    def keep(q):
        if q[1]<=hem+rag*math.sin(q[0]*f+q[2]*9): return False
        return sleeve is None or abs(q[0])<sleeve
    co,p=c.proxy(name,mat,keep=keep,solid=.006); Cloth(co,hold_hips(c,co),colliders(c),stiff=stiff); return co,set(p['dele'].tolist())
def ringcloth(c,name,mat,r,rad,y=-.005,turns=2,seed=0,z=.012,j='Spine2'):
    nk=c.b.J['neck01____head']+V(0,y,0); n=40; Pn=[];F=[]; m=10
    for i in range(n*turns+1):
        a=i/n*2*math.pi+seed; rr=r+.018*math.sin(a+seed)+.012*math.sin(3*a+i*.05)+.012*(i/n-1); ctr=nk+V(math.sin(a)*rr*1.02,-.022+.034*(i/n-.9)+.014*math.sin(2*a+1)-.03*max(0,math.cos(a)),math.cos(a)*rr+z); ra=rad+.2*rad*math.sin(5*a+i*.3); out=nz(V(math.sin(a),0,math.cos(a)))
        for q in range(m): t=q/m*2*math.pi; Pn.append(ctr+out*math.cos(t)*ra*.75+V(0,1,0)*math.sin(t)*ra*(1+.15*math.sin(7*a)))
    for i in range(n*turns):
        for q in range(m): F.append([i*m+q,i*m+(q+1)%m,(i+1)*m+(q+1)%m,(i+1)*m+q])
    c.rigid(name,j,np.array(Pn),F,mat,subdiv=1); return nk
def tails(c,mat,specs,wind=5):
    nk=c.b.J['neck01____head']
    for i,(x,L,w) in enumerate(specs):
        d,fr=strip(c,f'tail{i}','Spine2',nk+V(x,.0,-.115),nz(V(x,-.9,-.45)),V(1,0,0),w,L,16,3,mat); k=Cloth(d,fr,[((lambda T:T['Spine2'][1]),(lambda T:T['Hips'][1]),.15,.15)],wind=wind,damp=.96); k.t=i*1.7
def belt(c,mat,src,buckle=None,y=(1.0,1.09)):
    k=c.b.P[:13380,1].max()/1.8; c.shell('belt','Hips',-.5,1.8,.022,mat,.008,src=src,cond=lambda P:(P[:,1]>y[0]*k)&(P[:,1]<y[1]*k)&(np.abs(P[:,0])<.28),wmin=-1)
    if buckle:
        yb=(y[0]+y[1])/2*k; z=max(q[2] for q in src['P'] if abs(q[0])<.05 and y[0]*k<q[1]<y[1]*k)+.035
        c.rigid('buckle','Hips',np.array([[x*.038,yb+t*.033,z+dz] for dz in(-.01,.008) for x,t in((-1,-1),(1,-1),(1,1),(-1,1))]),[[0,3,2,1],[4,5,6,7],[0,1,5,4],[1,2,6,5],[2,3,7,6],[3,0,4,7]],buckle)
def boots(c,mat,cuff=None,t0=.3):
    for s in('Left','Right'):
        c.shell('boot'+s,s+'Leg',t0,1.02,.026,mat,.006)
        if cuff: c.shell('bootcuff'+s,s+'Leg',t0-.03,t0+.1,.034,cuff,.008)
def bracers(c,mat,t0=.45): 
    for s in('Left','Right'): c.shell('bracer'+s,s+'ForeArm',t0,.97,.013,mat,.006)
def hero_hair(c,mat,seed=2):
    """swept back, loose strands over the forehead, a short tail"""
    f,ctr,top=skull(c.b); r=np.random.default_rng(seed); L=[]; cap(c,mat,hairline)
    for el,n,ln,w in((36,8,.15,.030),(54,9,.16,.032),(74,8,.16,.032)):    # from the hairline back over the head
        for i in range(n):
            az=(i-(n-1)/2)*(150/n)+r.normal(0,4); p=f(sph(az,el))+sph(az,el)*.008; d=nz(sph(az,el)*.42+V(.15*np.sign(az)*r.random(),.28,-.75)); L.append(lock(p,d,ln*r.uniform(.85,1.2),w,(0,-.75,-.8),1.9,side=nz(np.cross(sph(az,el),V(0,0,-1)+V(.01,0,0)))))
    for i in range(16):        # sides and back, lying down
        az=(75+ (i%8)*15)*(1 if i<8 else -1); el=18+r.uniform(-8,22); p=f(sph(az,el))+sph(az,el)*.006; L.append(lock(p,nz(sph(az,el)*.3+V(0,-.15,-.9)),.15*r.uniform(.8,1.1),.032,(-.25*np.sign(az),-.5,-.7),1.2,side=nz(np.cross(sph(az,el),V(0,-.5,-1)))))
    for az,ln,x in((-36,.125,-.5),(-18,.15,-.4),(4,.10,.25),(24,.13,.5),(-58,.16,-.25),(56,.15,.25)):  # fringe
        p=f(sph(az,40))+sph(az,40)*.006; L.append(lock(p,nz(sph(az,40)*.28+V(x*.62,-.95,.0)),ln*.82,.022,(x*.2,-1,-1.1),1.5,side=V(1,0,0)))
    for i in range(9):         # tail
        a=i*2.4; p=f(sph(180,28))+V(0,0,-.012)+V(math.cos(a),math.sin(a),0)*.014; L.append(lock(p,nz(V(math.cos(a)*.2,.1+math.sin(a)*.2,-1)),.22*r.uniform(.85,1.1),.024,(0,-1,-.1),2.1))
    P,F=merge(L); c.rigid('hair','Head',P,F,mat)
    k=f(sph(180,28)); c.rigid('tie','Head',*loft([np.array([k+V(.026*math.cos(a)*s,.026*math.sin(a)*s+.006*(-z/.03),z) for a in np.linspace(0,2*math.pi,12)[:-1]]) for z,s in((.0,.8),(-.012,1.15),(-.03,1.1),(-.036,.7))]),plain('gold2',(.55,.36,.12)))
# ---------------------------------------------------------------- small shapes
def C(*c): return tuple((x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4) for x in c)
def mat(n,c,d=.78): return plain(n,tuple(x*d for x in C(*c)),C(*c),4)
def ball(ctr,r,n=14,m=9,cut=None,R=None):
    P=[];F=[]; r=np.broadcast_to(np.array(r,float),3); lo=0 if cut is None else cut
    for i in range(m+1):
        e=math.pi/2-(math.pi/2-math.radians(lo) if cut is not None else math.pi)*i/m
        for k in range(n): a=k/n*2*math.pi; P.append(V(math.cos(a)*math.cos(e),math.sin(e),math.sin(a)*math.cos(e))*r)
    for i in range(m):
        for k in range(n): F.append([i*n+k,i*n+(k+1)%n,(i+1)*n+(k+1)%n,(i+1)*n+k])
    P=np.array(P); P=P if R is None else P@R.T; return P+np.array(ctr,float),F
def tube(pts,rad,n=10,flat_=1.,up=None):
    pts=np.array(pts,float); S=[]
    if 3<=len(pts)<=8 and flat_==1. and n>=7:      # round off the corners
        m=len(pts); rr=np.array(rad if hasattr(rad,'__len__') else [rad]*m,float); Q=[];R_=[]
        for i in range(m-1):
            a,b,c,d=pts[max(i-1,0)],pts[i],pts[i+1],pts[min(i+2,m-1)]
            for t in(0,1/3,2/3): Q.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3)); R_.append(rr[i]+(rr[i+1]-rr[i])*t)
        pts=np.array(Q+[pts[-1]]); rad=R_+[rr[-1]]
    for i,p in enumerate(pts):
        d=nz(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]); u=up if up is not None else (V(0,1,0) if abs(d[1])<.9 else V(1,0,0)); a=nz(np.cross(d,u)); q=np.cross(a,d); r=rad[i] if hasattr(rad,'__len__') else rad
        S.append(np.array([p+(a*math.cos(t)+q*math.sin(t)*flat_)*r for t in np.linspace(0,2*math.pi,n+1)[:-1]]))
    return loft(S)
def lathe(prof,ctr=(0,0,0),n=20,R=None,sq=(1,1)):
    S=[np.array([[math.cos(t)*r*sq[0],y,math.sin(t)*r*sq[1]] for t in np.linspace(0,2*math.pi,n+1)[:-1]]) for r,y in prof]; P,F=loft(S); P=P if R is None else P@R.T; return P+np.array(ctr,float),F
def box(a,b,ctr=(0,0,0),R=None):
    P=np.array([[x,y,z] for z in(a[2],b[2]) for x,y in((a[0],a[1]),(b[0],a[1]),(b[0],b[1]),(a[0],b[1]))],float); P=P if R is None else P@R.T; return P+np.array(ctr,float),[[0,3,2,1],[4,5,6,7],[0,1,5,4],[1,2,6,5],[2,3,7,6],[3,0,4,7]]
def join(*L):
    P=[];F=[];o=0
    for p,f in L: P.append(p); F+=[[i+o for i in q] for q in f]; o+=len(p)
    return np.concatenate(P),F
def spikes(seed,ctr,r,n,L,w,dirf=None):
    g=np.random.default_rng(seed); out=[]
    for i in range(n):
        d=nz(g.normal(size=3)) if dirf is None else nz(dirf(g)); out.append(tube([ctr+d*r*.7,ctr+d*(r+L*.5),ctr+d*(r+L*g.uniform(.7,1.2))],[w,w*.6,.001],6))
    return join(*out)
# ---------------------------------------------------------------- weapons (along +Y from the fist)
def W(c,parts,mats,hand='R'): place_sword(c,parts,mats,hand)
def shaft(a,b,r=.014): return tube([[0,y,0] for y in np.linspace(a,b,8)],r,8)
def spear(a=-.9,b=1.15): return dict(grip=shaft(a,b),blade=tube([[0,b-.03,0],[0,b+.03,0],[0,b+.1,0],[0,b+.34,0]],[.016,.03,.05,.001],4,.35),guard=tube([[0,b-.06,0],[0,b-.02,0]],.024,8))
def hammer(L=.95,s=1.): return dict(grip=shaft(-.3,L,.02*s),blade=join(box((-.2*s,-.11*s,-.11*s),(.2*s,.11*s,.11*s),(0,L,0)),box((-.23*s,-.085*s,-.085*s),(.23*s,.085*s,.085*s),(0,L,0))),guard=tube([[0,-.33,0],[0,-.28,0]],.03,8))
def dagger(L=.34): d=sword(L,.045,.012); return d
def staff(L=1.05,head='ring'):
    o=dict(grip=shaft(-.75,L,.016)); a=[[math.sin(t)*.13,L+.13-math.cos(t)*.13,0] for t in np.linspace(.25,2*math.pi-.25,16)]; o['guard']=tube(a,.017,8); o['blade']=ball((0,L+.13,0),.055); return o
def anchor(L=1.25,s=1.):
    arm=[[math.sin(t)*.42*s,L-math.cos(t)*.42*s+.30*s,0] for t in np.linspace(-1.35,1.35,15)]; fl=[tube([[sg*.44*s,L+.12*s,0],[sg*.36*s,L+.19*s,0],[sg*.35*s,L-.10*s,0]],[.001,.10*s,.001],6,.3) for sg in(-1,1)]
    return dict(grip=shaft(-.15,L,.032*s),blade=join(tube(arm,[.03*s+.02*s*math.cos(t) for t in np.linspace(-1.35,1.35,15)],8),*fl),guard=join(tube([[-.24*s,.12,0],[.24*s,.12,0]],.026*s,8),tube([[math.cos(t)*.08,-.22+math.sin(t)*.08,0] for t in np.linspace(0,2*math.pi,14)],.018,6)))
def katana(L=1.02):
    S=[]
    for y,w in((0,1),(.3,1),(.6,.95),(.85,.9),(.95,.75),(1,.05)):
        b=-.05*math.sin(y*1.5)*L*.9; h=.021*w; S.append(np.array([[b+h,y*L,0],[b-h*.3,y*L,.005],[b-h,y*L,.004],[b-h,y*L,-.004],[b-h*.3,y*L,-.005]]))
    return dict(blade=loft(S),grip=tube([[0,y,0] for y in np.linspace(-.3,0,8)],.014,8),guard=lathe([(.045,-.004),(.05,0),(.045,.006)]))
def chainhook():
    L=[tube([[math.cos(t)*.022+(0),-.0-k*.055+math.sin(t)*.032,0] if k%2 else [0,-k*.055+math.sin(t)*.032,math.cos(t)*.022] for t in np.linspace(0,2*math.pi,9)],.007,5) for k in range(9)]
    h=[[math.sin(t)*.09+.0,-.62+math.cos(t)*.09,0] for t in np.linspace(0,4.3,12)]; return dict(grip=join(*L),blade=tube(h,[.018]*9+[.016,.011,.002],8),guard=shaft(-.52,-.48,.03))
def claws(c,m,L=.2):
    for s_,l,sg in(('Left','L',1),('Right','R',-1)):
        J=c.b.J; w=J[f'wrist.{l}____head']; out=[]
        for f in range(2,6): a=J[f'finger{f}-1.{l}____head']; d=nz(J[f'finger{f}-3.{l}____head']-a); out.append(tube([a+d*.02,a+d*(.02+L*.5)+V(0,.02,.01),a+d*(.02+L)+V(0,-.02,.03)],[.013,.011,.001],6))
        c.rigid('claw'+l,s_+'Hand',*join(*out),m)
# ---------------------------------------------------------------- heads
def headbox(c):
    b=c.b; f,ctr,top=skull(b); e=b.J['eye.L____head']; k=(top-e[1])/.115; return f,ctr,top,e,k
def face_black(c,dele,neck=None):
    y=c.b.J['neck02____head'][1] if neck is None else neck; return c.bodymesh(flat('void',(.006,.004,.012)),dele,keep=lambda q:q[1]>=y),y
def mask(c,m,ink=None,glow=(1.,.25,.05),style='war',eye=1.,horn=None,size=1.,at=(0,0,0),eyes2=True):
    """smooth shell in front of the face with painted lines; returns its surface function"""
    f,ctr,top,e,k=headbox(c); a,bb,d=.092*k*size,.142*k*size,.125*k*size; cy=e[1]-.022*k; cz=ctr[2]+.012*k; A=V(*at)
    def S(x,y,l=0.):
        t=min(.97,(x/a/1.12)**2+(y/bb/1.12)**2); nose=.016*k*math.exp(-(x/(.014*k))**2-((y+.01*k)/(.032*k))**2); return V(x,cy+y,cz+d*math.sqrt(1-t)+nose+l)+A
    P=[];F=[]; n=26;mm=26
    def edge(y):        # half width of the mask at height y (-1..1)
        return a*(1-max(0,-y-.15)**1.7*1.15)*(1-max(0,y-.55)**2*1.2)
    for i in range(mm+1):
        y=-1+2*i/mm; w=edge(y)
        for j in range(n+1): P.append(S((j/n*2-1)*w,y*bb))
    for i in range(mm):
        for j in range(n): q=i*(n+1)+j; F.append([q,q+1,q+n+2,q+n+1])
    c.rigid('mask','Head',np.array(P),F,m)
    def paint(name,pts,mt,l=.0045):
        Q=[S(x*k*size,y*k*size,l*k) for x,y in pts]; Q.append(S(np.mean([p[0] for p in pts])*k*size,np.mean([p[1] for p in pts])*k*size,l*k)); N=len(pts); ar=sum(pts[i][0]*pts[(i+1)%N][1]-pts[(i+1)%N][0]*pts[i][1] for i in range(N)); c.rigid(name,'Head',np.array(Q),[[i,(i+1)%N,N] if ar>0 else [(i+1)%N,i,N] for i in range(N)],mt)
    ik=ink or flat('mink',(.03,.012,.016)); dk=flat('mhole',(.008,.004,.008)); gl=flat('mglow',glow)
    if eyes2:
        for sg in(-1,1):
            sl=lambda pts:[(sg*x,y) for x,y in pts]
            h=dict(war=[(.012,.016),(.028,.030),(.060,.046),(.058,.030),(.040,.014),(.022,.008)],calm=[(.016,.020),(.036,.028),(.058,.022),(.056,.016),(.036,.012),(.018,.014)],sad=[(.016,.034),(.034,.032),(.060,.014),(.056,.008),(.036,.014),(.018,.022)],round=[(.036+.018*math.cos(t),.022+.020*math.sin(t)) for t in np.linspace(0,2*math.pi,12)[:-1]])[style]
            paint(f'mh{sg}',sl(h),dk,.004); ctr2=np.mean(h,0); paint(f'mg{sg}',sl([(ctr2[0]+(x-ctr2[0])*.68*eye,ctr2[1]+(y-ctr2[1])*.55*eye) for x,y in h]),gl,.006)
            if style=='war': paint(f'mb{sg}',sl([(.008,.030),(.030,.048),(.066,.068),(.064,.058),(.032,.038)]),ik); paint(f'mc{sg}',sl([(.058,-.006),(.066,-.010),(.046,-.070),(.040,-.066)]),ik)
            if style=='sad': paint(f'mc{sg}',sl([(.034,.002),(.040,.002),(.038,-.055),(.033,-.055)]),gl if glow[2]>.5 else ik)
    if style=='war': paint('mmouth',[(-.034,-.062),(-.020,-.056),(0,-.060),(.020,-.056),(.034,-.062),(.022,-.072),(0,-.070),(-.022,-.072)],ik)
    else: paint('mmouth',[(-.018,-.064),(0,-.060),(.018,-.064),(0,-.069)],ik)
    if horn:
        for sg in(-1,1): c.rigid(f'horn{sg}','Head',*tube([S(sg*.05*k,.105*k)+V(sg*.055*t*k*horn,.15*t**1.25*k*horn,(-.03*t-.09*t*t)*k*horn-.015) for t in np.linspace(0,1,8)],[.019*k*(1-t)**.8+.001 for t in np.linspace(0,1,8)],9),m)
    return S,paint,k
def hood(c,m,off=.032,open_=74,tip=.0,low=-62,name='hood',point=.0):
    """cloth around the head, open at the face; tip: length of the hanging end"""
    f,ctr,top,e,k=headbox(c); P=[];F=[]; n=40;mm=22; cc=ctr+V(0,-.01,-.005)
    for i in range(mm+1):
        t=i/mm; el=88+(low-88)*t; o=open_*min(1,max(0.,(70-el)/38))**.6*(1 if el>-20 else max(.35,1-(-20-el)/70))
        for j in range(n+1):
            az=o+(360-2*o)*j/n; d=sph(az,el); R_=V(.128,.150,.142)*k+off; rim=1+.10*math.exp(-(min(j,n-j)/2.2)**2); p=cc+d*R_*rim*V(1,1,1); back=max(0,-math.cos(math.radians(az)))
            p=p+V(0,0,-1)*point*back*max(0,math.sin(math.radians(max(el,0))))*k; p[2]+=.03*k*math.exp(-(min(j,n-j)/3)**2)*(el>-30); p=p+V(.006*math.sin(az*.09+el*.05),.004*math.sin(az*.13),.0); P.append(p)
    for i in range(mm):
        for j in range(n): q=i*(n+1)+j; F.append([q,q+n+1,q+n+2,q+1])
    c.rigid(name,'Head',np.array(P),F,m,solid=.012)
    if tip: 
        b=cc+sph(180,40)*V(.15,.17,.16)*k; d=c.rigid(name+'tip','Head',*tube([b+V(0,-.5*tip*t*t,-tip*t*.8) for t in np.linspace(-.1,1,9)],[.07*k*(1-t)**.8+.003 for t in np.linspace(0,1,9)],9),m)
def helm(c,m,trim=None,glow=(1,.35,.3),slit='T',plume=None,horns=0,crest=False,low=-58,hr=1.):
    f,ctr,top,e,k=headbox(c); cc=ctr+V(0,-.0,.004); P=[];F=[]; n=44;mm=24; R0=V(.108,.140,.130)*k*hr
    def S(az,el,l=0.): d=sph(az,max(el,-5)); q=cc+d*(R0+.014+l); q[1]-= (max(0,-5-el)/90)*.25*k; z=max(0,math.cos(math.radians(az))); q[2]+=z**3*.018*k; return q
    for i in range(mm+1):
        for j in range(n): P.append(S(j*360/n,90+(low-90)*i/mm))
    for i in range(mm):
        for j in range(n): q=i*n+j; F.append([q,q+n,(i+1)*n+(j+1)%n,i*n+(j+1)%n])
    c.rigid('helm','Head',np.array(P),F,m)
    def strip_(name,pts,mt,l,w): # polyline of (az,el) with width in degrees
        Q=[];G=[]
        for i,(a_,e_) in enumerate(pts): d=np.array(pts[min(i+1,len(pts)-1)],float)-np.array(pts[max(i-1,0)],float); d/=np.linalg.norm(d); nn=np.array([-d[1],d[0]])*w/2; Q+=[S(a_+nn[0],e_+nn[1],l),S(a_-nn[0],e_-nn[1],l)]
        for i in range(len(pts)-1): G.append([2*i,2*i+1,2*i+3,2*i+2])
        c.rigid(name,'Head',np.array(Q),G,mt)
    dk=flat('slit',(.006,.003,.008)); gl=flat('sglow',glow); ey=math.degrees(math.asin(np.clip((e[1]-cc[1])/(R0[1]+.014),-1,1)))+2
    strip_('slit',[(a_,ey) for a_ in np.linspace(-56,56,15)],dk,.004,11)
    if slit=='T': strip_('slit2',[(0,e_) for e_ in np.linspace(ey,low+6,9)],dk,.004,7)
    for sg in(-1,1): strip_(f'sg{sg}',[(sg*a_,ey-.5+a_*.07) for a_ in np.linspace(12,34,5)],gl,.006,5.0)
    if trim: strip_('hrim',[(a_,ey+14) for a_ in np.linspace(-180,180,41)],trim,.007,7); strip_('hmid',[(0,e_) for e_ in np.linspace(ey+14,88,7)]+[(180,e_) for e_ in np.linspace(88,low,12)],trim,.007,6)
    if plume:
        r=np.random.default_rng(4); c.rigid('plume','Head',*merge([lock(S(180,60,.01)+V(r.normal(0,.012),.01,r.normal(0,.03)),nz(V(r.normal(0,.12),.8+r.normal(0,.15),-.75)),.42*r.uniform(.7,1.1)*k,.032*k,(0,-.9,-.5),2.3) for _ in range(11)]),plume)
    for sg in(-1,1):
        if horns: c.rigid(f'hhorn{sg}','Head',*tube([S(sg*78,32)+V(sg*(.10*t+.02*math.sin(t*3)),.24*t*t+.02*t,-.05*t)*k*horns for t in np.linspace(0,1,9)],[.030*k*(1-t)**.75+.001 for t in np.linspace(0,1,9)],9),trim or m)
    return S,strip_,k
def brimhat(c,m,band=None,r=.2,h=.11,tilt=8,back=1.35,cone=False):
    f,ctr,top,e,k=headbox(c); y=e[1]+.050*k; R=axis([1,0,0],-tilt); a=.118*k
    prof=[(a*1.02,-.004),(r*k*.75,-.006),(r*k,-.018),(r*k,-.010),(r*k*.72,.006),(a*1.06,.012),(a*1.0,h*k*.55),(a*.72,h*k*.95),(.004,h*k)] if not cone else [(.1*k,-.05),(r*k,-.07),(r*k+.004,-.062),(r*k*.6,h*k*.42),(r*k*.28,h*k*.78),(.004,h*k)]
    P,F=lathe(prof,(0,0,0),30); P[:,2]*=np.where(P[:,2]<0,back,1.05); c.rigid('hat','Head',P@R.T+V(0,y+(.035*k if cone else 0),ctr[2]),F,m)
    if band: P,F=lathe([(a*1.075,.008),(a*1.07,.034*k)],(0,0,0),30); c.rigid('hatband','Head',P@R.T+V(0,y,ctr[2]),F,band)
def bandana(c,m,knot=True):
    cap(c,m,lambda az,el: el>(30 if abs(az)<60 else 30-(abs(az)-60)*.55),.012,'bandana'); f,ctr,top,e,k=headbox(c)
    if knot:
        q=f(sph(180,2))+V(0,0,-.015); c.rigid('bknot','Head',*ball(q,(.03,.024,.022)),m)
        for i,x in enumerate((-.5,.4)): d,fr=strip(c,f'bt{i}','Head',q,nz(V(x,-.8,-.6)),V(1,0,0),.05,.26,8,2,m); Cloth(d,fr,[((lambda T:T['Spine2'][1]),(lambda T:T['Hips'][1]),.15,.15)],wind=5,damp=.95)
def simplehair(c,m,style='short',seed=1,ln=.11,w=.03):
    """short: lying tufts, long: hanging down the back, wild: standing"""
    f,ctr,top=skull(c.b); r=np.random.default_rng(seed); L=[]; cap(c,m,hairline,.008)
    for el in(28,44,60,76) if style!='long' else (36,54,72):
        n=int(18*math.cos(math.radians(el)))+4
        for i in range(n):
            az=i*360/n+r.uniform(-8,8)+el; az=(az+180)%360-180
            if not hairline(az,el+4): continue
            d=sph(az,el); p=f(d)+d*.006; g=dict(short=V(0,-.35,-.25),long=V(0,-.7,-.5),wild=V(0,.5,-.35))[style]; L.append(lock(p,nz(d*.5+g+r.normal(0,.12,3)),ln*r.uniform(.8,1.25),w,(0,-1 if style!='wild' else .3,-.1),1.2))
    for el in(8,-8,-22):
        for i in range(13):
            az=72+i*18+r.uniform(-6,6); az=(az+180)%360-180; 
            if not hairline(az,el+3): continue
            d=sph(az,el); L.append(lock(f(d)+d*.006,nz(d*.35+V(0,-.8,-.1)),(ln if style!='long' else ln*3.2)*r.uniform(.8,1.15),w*1.1,(0,-1,-.1),1.))
    for az in(-46,-30,-12,8,26,44): d=sph(az,38); L.append(lock(f(d)+d*.006,nz(d*.7+V(az*.01,-.5,.1)),.085*r.uniform(.8,1.2),.022,(az*.004,-1,-.3),1.5,side=V(1,0,0)))
    c.rigid('hair','Head',*merge(L),m)
def beard(c,m,ln=.14,n=16,w=.026,seed=3):
    r=np.random.default_rng(seed); J=c.b.J; f,ctr,top,e,k=headbox(c); H=c.b.P[:13380]; L=[]
    for i in range(n):
        x=(i/(n-1)*2-1); yy=e[1]-(.088-.035*x*x)*k; q=H[(np.abs(H[:,0]-x*.062*k)<.012)&(np.abs(H[:,1]-yy)<.014)]; z=q[:,2].max() if len(q) else ctr[2]; L.append(lock(V(x*.062*k,yy,z-.004),nz(V(x*.3,-.9,.45)),ln*k*r.uniform(.8,1.15)*(1-.35*abs(x)),w*k,(0,-.6,-.35),.9,side=V(1,0,0)))
    c.rigid('beard','Head',*merge(L),m)
def moustache(c,m,ln=.12):
    f,ctr,top,e,k=headbox(c); H=c.b.P[:13380]; y=e[1]-.056*k; z=H[(np.abs(H[:,0])<.01)&(np.abs(H[:,1]-y)<.01)][:,2].max(); c.rigid('mous','Head',*merge([lock(V(sg*.004,y,z+.002),nz(V(sg,-.15,.15)),ln*k,.016*k,(sg*.1,-1,-.3),1.1,side=V(0,1,0)) for sg in(-1,1)]),m)
# ---------------------------------------------------------------- armour
def pad(c,s,m,r=(.1,.085,.105),spike=None,off=(.01,.02,0),trim=None,rot=35):
    l,sg=('L',1) if s=='Left' else ('R',-1); p=c.b.J[f'upperarm01.{l}____head']+V(sg*off[0],off[1],off[2]); R=axis([0,0,1],-sg*rot); c.rigid('pad'+s,s+'Arm',*ball(p,r,18,8,-18,R),m,solid=.008)
    if trim: c.rigid('padt'+s,s+'Arm',*tube([p+R@(V(math.cos(t),-.28,math.sin(t))*np.array(r)*1.0) for t in np.linspace(0,2*math.pi,25)],.011,6),trim)
    if spike: c.rigid('padsp'+s,s+'Arm',*tube([p+R@V(0,r[1]*.8,0),p+R@V(0,r[1]+.07,0)+V(sg*.02,.02,0),p+R@V(0,r[1]+.15,0)+V(sg*.02,.09,0)],[.032,.02,.001],8),spike)
def plate(c,m,src=None,y0=1.16,y1=1.46,off=.03,name='plate',trim=None):
    k=c.b.P[:13380,1].max()/1.8; src=None; off+=.022; c.shell(name,'Spine2',-9,9,off,m,.01,src=src,cond=lambda P:(P[:,1]>y0*k)&(P[:,1]<y1*k)&(np.abs(P[:,0])<.19*k),wmin=-1)
def tassets(c,m,src,n=6,L=.24,y=1.0,w=.13,r=(.2,.17)):
    k=c.b.P[:13380,1].max()/1.8
    for i in range(n):
        a=(i+.5)/n*2*math.pi; d=V(math.sin(a),0,math.cos(a)); p=V(d[0]*r[0],y,d[2]*r[1])*k; q=np.cross(V(0,1,0),d); P,F=[],[]
        for t in(0,.5,1): P+=[p+d*(.05*t)+V(0,-L*t,0)*k-q*w*k*.5*(1-.15*t),p+d*(.05*t+.012)+V(0,-L*t-(.02 if t==1 else 0),0)*k,p+d*(.05*t)+V(0,-L*t,0)*k+q*w*k*.5*(1-.15*t)]
        F=[[0,1,4,3],[1,2,5,4],[3,4,7,6],[4,5,8,7]]; c.rigid(f'tas{i}','Hips',np.array(P),F,m,solid=.008)
def cape(c,m,L=.95,w=.42,wind=2.2,taper=1.5,x=0,y=-.03):
    nk=c.b.J['neck01____head']; d,fr=strip(c,'cape','Spine2',nk+V(x,y,-.13),nz(V(0,-.95,-.3)),V(1,0,0),w,L,18,8,m,taper=taper); k=Cloth(d,fr,[((lambda T:T['Spine2'][1]),(lambda T:T['Hips'][1]),.18,.17)]+colliders(c),wind=wind,damp=.95)
def gloves(c,m,t0=.4):
    for s in('Left','Right'): c.shell('glove'+s,s+'ForeArm',t0,1.02,.016,m,.006)
def greaves(c,m,t0=.02):
    for s in('Left','Right'):
        c.shell('greave'+s,s+'Leg',t0,1.0,.03,m,.007); l='L' if s=='Left' else 'R'; c.rigid('knee'+s,s+'Leg',*ball(c.b.J[f'lowerleg01.{l}____head']+V(0,.0,.045),(.062,.07,.05)),m)
def shield_(c,m,rim,boss,h=.5,w=.3,tower=False,glow=None):
    """strapped to the left forearm"""
    J=c.b.J; a=J['lowerarm01.L____head']; b_=J['wrist.L____head']; p=a*.25+b_*.75; d=nz(b_-a); out=nz(np.cross(d,V(0,0,1)))*1; n=V(0,0,-1) # outer side of the forearm
    import poses; G=solve(c.b,poses.SG)[0]['LeftForeArm']; n=nz(V(-.62,.06,.78)); up=V(0,1,0); R=G.T@np.c_[nz(np.cross(n,up)),nz(np.cross(nz(np.cross(n,up)),n)),n]; R=R[:,[1,0,2]]; P=[];F=[]; N=24
    for r in(0.,.35,.7,1.):
        for i in range(N):
            t=i/N*2*math.pi; x,y=math.sin(t),math.cos(t)
            if tower: x=np.sign(x)*abs(x)**.45; y=np.sign(y)*abs(y)**.55; 
            P.append(p+R@V(y*h*r,x*w*r,.19-.07*r*r*(1 if not tower else abs(x)**2)))
    for q in range(3):
        for i in range(N): F.append([q*N+i,q*N+(i+1)%N,(q+1)*N+(i+1)%N,(q+1)*N+i])
    c.rigid('shield','LeftForeArm',np.array(P),F,m,solid=.02); c.rigid('shrim','LeftForeArm',*tube([np.array(P[3*N+i%N]) for i in range(N+1)],.016,6),rim); c.rigid('shboss','LeftForeArm',*ball(p+R@V(0,0,.19),.06),boss)
# ---------------------------------------------------------------- bodies
AVG='macrodetails/universal-male-young-averagemuscle-averageweight'; MUS='macrodetails/universal-male-young-maxmuscle-averageweight'; BIG='macrodetails/universal-male-young-maxmuscle-maxweight'
SHAPES=dict(slim={AVG:1},fit={AVG:.5,MUS:.5,'torso/torso-vshape-incr':.35},strong={MUS:.9,BIG:.25,'torso/torso-vshape-incr':.6},huge={BIG:1.25,MUS:.35,'torso/torso-vshape-incr':1.3,'torso/torso-scale-horiz-incr':1.1,'torso/torso-scale-depth-incr':.8,'armslegs/l-upperarm-scale-horiz-incr':.9,'armslegs/r-upperarm-scale-horiz-incr':.9,'armslegs/l-lowerarm-scale-horiz-incr':1.,'armslegs/r-lowerarm-scale-horiz-incr':1.,'armslegs/l-hand-scale-incr':.9,'armslegs/r-hand-scale-incr':.9})
def person(shape='fit',head=1.17,long=.35,**t): b=mh.Body(have({**FACE,**SHAPES[shape],'armslegs/upperlegs-height-incr':long,'armslegs/lowerlegs-height-incr':long,**t}),height=1.84,head=head); c=Char(b); c.dele=set(); return c
def pants(c,m,top=.99):
    d,p=c.proxy('outfit_male_casualsuit01',m,keep=lambda q:q[1]<top); c.dele|=set(p['dele'].tolist()); return d
def shoes(c,m): d,p=c.proxy('shoes_shoes03',m); c.dele|=set(p['dele'].tolist()); return d
def robe(c,m,hem,rag=.03,f=30,stiff=.15,sleeve=None): co,x=coat(c,m,hem,rag,f,stiff=stiff,sleeve=sleeve); c.dele|=x; return co
SKIN=dict(pale=((.80,.52,.37),(.84,.57,.42)),tan=((.58,.33,.20),(.64,.38,.24)),dark=((.20,.095,.055),(.24,.12,.07)),grey=((.30,.30,.34),(.36,.36,.40)))
def skin(c,k='pale',keep=None): return c.bodymesh(plain('skin',*(SKIN[k] if isinstance(k,str) else (k,tuple(x*1.1 for x in k)))),c.dele,keep=keep)
# ---------------------------------------------------------------- the figures
def hero_(fist=False):
    c=person('fit'); lea=plain('leather',(.12,.06,.03)); dark=plain('dleather',(.045,.033,.03)); gold=plain('gold',(.62,.42,.14)); red=plain('scarf',(.62,.035,.045),(.72,.06,.06))
    d,p=c.proxy('outfit_male_casualsuit01',dyed('tr',(.16,.14,.15),'outfit_male_casualsuit01_dye.jpg'),keep=lambda q:q[1]<.99 or (q[1]>1.3 and abs(q[0])<.075 and q[2]>.0)); c.dele|=set(p['dele'].tolist()); shoes(c,dark)
    co=robe(c,dyed('coat',(.085,.15,.225)),.47); eyes(c); skin(c); hero_hair(c,plain('hair',(.16,.075,.032),(.25,.12,.05),9))
    bracers(c,lea); boots(c,dark,lea); c.shell('pauld','LeftArm',-.12,.5,.018,dark,.008,src=co); c.shell('pauld2','LeftArm',-.2,.24,.032,lea,.01,src=co); belt(c,lea,co,gold)
    sc=sword(.98,.066,.03); pts,f=sc['blade']
    if not fist: R=frame(nz(V(.25,-.55,-.8)),V(0,1,.3)); R=np.c_[R[:,1],R[:,0],R[:,2]]; c.rigid('scabbard','Hips',V(.2,1.06,.05)+pts@R.T,f,dark)
    else:
        R=frame(nz(V(.55,-.83,.0)),V(0,0,-1)); R=np.c_[R[:,1],R[:,0],R[:,2]]; o=V(-.20,1.50,-.20); c.rigid('scabbard','Spine2',o+pts@R.T,f,dark); sw=sword(1.05,.06,.012)
        for k,m in(('grip',lea),('guard',gold),('pommel',gold)): P,F=sw[k]; c.rigid('bk'+k,'Spine2',o+P@R.T,F,m)
        wr=plain('wr',(.66,.62,.56))
        for s in('Left','Right'): c.shell('wrap'+s,s+'Hand',-.3,1.0,.008,wr,.004,wmin=.35)
    ringcloth(c,'scarf',red,.098,.034); tails(c,red,((.03,.7,.11),(-.035,.55,.11)))
    if not fist: W(c,sword(1.05,.06,.012),dict(blade=plain('steel',(.62,.66,.74),(.78,.81,.86)),grip=dark,guard=gold,pommel=gold))
    c.curl={'Left':35,'Right':72} if not fist else {'Left':68,'Right':68}; c.set='herof' if fist else 'hero'; return c
@fig
def hero(): return hero_()
@fig
def hero_f(): return hero_(True)
def STEEL(): return plain('steel',(.52,.55,.62),(.70,.73,.78))
def IRON(d=1.): return plain('iron',(.13*d,.125*d,.14*d),(.21*d,.20*d,.21*d))
def LEA(): return plain('lea',(.10,.05,.028))
@fig
def grunt():
    c=person('strong'); rag=mat('rag',(.34,.12,.13)); bone=mat('bone',(.93,.90,.80),.9); wr=mat('wrap',(.55,.47,.38)); ir=IRON(); pants(c,dyed('tr',C(.22,.19,.22),'outfit_male_casualsuit01_dye.jpg')); shoes(c,LEA())
    co=robe(c,dyed('r',C(.50,.17,.17)),.42,.07,23); face_black(c,c.dele); skin(c,keep=lambda q:q[1]<c.b.J['neck02____head'][1]); mask(c,bone,horn=.9); hood(c,rag); ringcloth(c,'cowl',rag,.12,.045)
    for s in('Left','Right'): c.shell('wrap'+s,s+'ForeArm',.35,1.,.012,wr,.006); c.shell('boot'+s,s+'Leg',.25,1.02,.026,wr,.008)
    pad(c,'Left',ir,spike=ir,trim=LEA()); belt(c,LEA(),co); cape(c,rag,.7,.3); W(c,sword(.86,.095,.014,True),dict(blade=IRON(2.2),grip=wr,guard=ir,pommel=ir)); c.curl={'Left':45,'Right':72}; c.set='slash'; return c
@fig
def archer():
    c=person('slim'); cl=dyed('r',C(.36,.32,.52)); cm=mat('hood',(.34,.30,.50)); ac=mat('ac',(.62,.32,.92)); pants(c,mat('tr',(.2,.18,.26))); shoes(c,LEA()); co=robe(c,cl,.38,.02); face_black(c,c.dele); skin(c,keep=lambda q:q[1]<c.b.J['neck02____head'][1]); mask(c,mat('mk',(.85,.85,.92)),style='calm',glow=(.75,.3,1)); hood(c,cm,tip=.2)
    ringcloth(c,'scarf',ac,.11,.036); tails(c,ac,((.0,.75,.10),)); bracers(c,LEA()); boots(c,LEA()); belt(c,LEA(),co,ac); cape(c,cm,.8,.36)
    c.rigid('quiver','Spine2',*tube([V(-.12,1.15,-.17),V(.04,1.5,-.2)],.055,10),LEA()); W(c,dagger(.3),dict(blade=ac,grip=LEA(),guard=ac,pommel=ac)); c.curl={'Left':35,'Right':70}; c.set='throw'; return c
@fig
def brute():
    c=person('huge',head=.98); ir=IRON(1.5); wh=mat('wh',(.86,.86,.9)); co=robe(c,dyed('r',C(.27,.36,.58)),.55,.04); pants(c,mat('tr',(.2,.2,.24))); shoes(c,LEA()); eyes(c,angry=.7,size=.9); skin(c,'tan'); beard(c,mat('bd',(.28,.19,.13)),.12); simplehair(c,mat('hr',(.28,.19,.13)),'short',ln=.08); brimhat(c,mat('cap',(.2,.27,.45)),wh,.16,.1)
    for s in('Left','Right'): pad(c,s,ir,(.14,.12,.14),spike=wh,trim=wh)
    plate(c,ir,co,1.14,1.45,.03); belt(c,LEA(),co,wh); gloves(c,LEA()); boots(c,LEA(),wh); W(c,hammer(.9,1.25),dict(blade=ir,grip=LEA(),guard=wh)); c.curl={'Left':60,'Right':72}; c.set='slam'; return c
@fig
def shield():
    c=person('strong'); ir=IRON(2.2); gd=mat('gd',(.88,.70,.30)); pants(c,mat('tr',(.25,.24,.3))); shoes(c,IRON()); co=robe(c,dyed('r',C(.40,.36,.44)),.6,.02); face_black(c,c.dele); skin(c,keep=lambda q:q[1]<c.b.J['neck02____head'][1]); helm(c,ir,gd,(1,.75,.3))
    plate(c,ir,co); gloves(c,ir); greaves(c,ir); tassets(c,ir,co); belt(c,LEA(),co,gd)
    for s in('Left','Right'): pad(c,s,ir,(.115,.1,.115),trim=gd)
    shield_(c,mat('sh',(.42,.42,.5)),gd,gd,.48,.34,True); W(c,hammer(.5,.62),dict(blade=ir,grip=LEA(),guard=gd)); c.curl={'Left':70,'Right':72}; c.set='guard'; return c
@fig
def bomber():
    c=person('fit'); br=dyed('r',C(.48,.27,.17)); rd=mat('rd',(.80,.25,.12)); pants(c,mat('tr',(.62,.52,.40))); shoes(c,LEA()); co=robe(c,br,.72,.02,sleeve=.33); eyes(c,angry=.6); skin(c,'tan'); bandana(c,rd); beard(c,mat('bd',(.2,.12,.08)),.09)
    belt(c,rd,co,mat('gd',(.9,.7,.3))); boots(c,LEA(),LEA()); bracers(c,LEA())
    for i,a in enumerate((-.9,-.3,2.3)): c.rigid(f'bomb{i}','Hips',*ball(V(math.sin(a)*.21,.93,math.cos(a)*.19),.055),IRON())
    W(c,dict(blade=ball((0,.085,0),.085),guard=shaft(.15,.19,.022),grip=shaft(.19,.25,.006)),dict(blade=IRON(),guard=LEA(),grip=flat('fuse',(1,.6,.15)))); c.curl={'Left':35,'Right':50}; c.set='throw'; return c
@fig
def assassin():
    c=person('slim'); dk=dyed('r',C(.17,.17,.22)); dm=mat('dm',(.17,.17,.21)); sv=mat('sv',(.75,.76,.86)); pants(c,dm); shoes(c,dm); co=robe(c,dk,.66,.05); face_black(c,c.dele); skin(c,keep=lambda q:q[1]<c.b.J['neck02____head'][1]); mask(c,mat('mk',(.93,.93,.97)),style='war',glow=(.9,.1,.12)); hood(c,dm,point=.05); ringcloth(c,'sc',mat('rd',(.5,.08,.14)),.108,.036); tails(c,mat('rd2',(.5,.08,.14)),((.02,.85,.09),(-.03,.7,.09)))
    bracers(c,sv); boots(c,dm,sv,.1); belt(c,LEA(),co); d=dagger(.42); m=dict(blade=STEEL(),grip=LEA(),guard=sv,pommel=sv); W(c,d,m); W(c,dagger(.42),m,'L'); c.curl={'Left':72,'Right':72}; c.set='twin'; return c
@fig
def shaman():
    c=person('slim'); gr=dyed('r',C(.24,.40,.28)); gm=mat('gm',(.22,.36,.25)); gl=flat('glow',(.35,1.,.5)); bone=mat('bn',(.90,.89,.78),.9); pants(c,gm); co=robe(c,gr,.1,.04); face_black(c,c.dele); skin(c,'grey',keep=lambda q:q[1]<c.b.J['neck02____head'][1]); mask(c,bone,style='sad',glow=(.35,1.,.5),horn=1.5); hood(c,gm); ringcloth(c,'cw',mat('fur',(.40,.34,.24)),.14,.05); belt(c,LEA(),co,bone)
    c.rigid('beads','Spine2',*join(*[ball(c.b.J['neck01____head']+V(math.sin(a)*.15,-.10-.09*math.cos(a)*(math.cos(a)>0),math.cos(a)*.15+.03),.019,8,6) for a in np.linspace(-1.5,1.5,13)]),bone)
    W(c,staff(1.,),dict(grip=LEA(),guard=bone,blade=gl)); c.curl={'Left':25,'Right':72}; c.set='cast'; return c
@fig
def lancer():
    c=person('fit'); ir=IRON(2.4); bl_=dyed('r',C(.28,.34,.48)); rd=mat('rd',(.86,.22,.22)); sv=mat('sv',(.78,.82,.95)); pants(c,mat('tr',(.22,.25,.33))); shoes(c,IRON()); co=robe(c,bl_,.56,.02); face_black(c,c.dele); skin(c,keep=lambda q:q[1]<c.b.J['neck02____head'][1]); helm(c,sv,None,(1,.32,.28),slit='I',plume=rd); plate(c,ir,co); gloves(c,ir); greaves(c,ir); pad(c,'Left',sv,(.12,.1,.12),trim=rd); pad(c,'Right',ir); belt(c,LEA(),co,sv); tassets(c,ir,co,5,.2); ringcloth(c,'sc',rd,.1,.03)
    W(c,spear(),dict(grip=LEA(),blade=STEEL(),guard=rd)); c.curl={'Left':68,'Right':72}; c.set='thrust'; return c
@fig
def duelist():
    c=person('fit'); cr=dyed('r',C(.60,.15,.20)); cm=mat('cm',(.36,.08,.12)); gd=mat('gd',(.95,.74,.34)); iv=mat('iv',(.96,.92,.82),.9); pants(c,mat('tr',(.24,.2,.24))); shoes(c,LEA()); co=robe(c,cr,.5,.01); face_black(c,c.dele); skin(c,keep=lambda q:q[1]<c.b.J['neck02____head'][1]); helm(c,iv,gd,(1,.75,.3),slit='I',plume=mat('pl',(.88,.14,.2))); plate(c,iv,co,1.18,1.45)
    for s in('Left','Right'): pad(c,s,gd,(.105,.085,.105),trim=iv)
    gloves(c,iv,.55); greaves(c,iv); belt(c,gd,co,iv); cape(c,cm,.95,.3,x=.08); s=sword(1.12,.036,.01); W(c,s,dict(blade=STEEL(),grip=LEA(),guard=gd,pommel=gd)); c.curl={'Left':30,'Right':72}; c.set='fence'; return c
@fig
def banner():
    c=person('fit'); bu=dyed('r',C(.24,.38,.60)); bm=mat('bm',(.22,.34,.55)); gd=mat('gd',(1.,.80,.32)); pants(c,mat('tr',(.2,.22,.3))); shoes(c,LEA()); co=robe(c,bu,.42,.01); face_black(c,c.dele); skin(c,keep=lambda q:q[1]<c.b.J['neck02____head'][1]); mask(c,mat('mk',(.94,.92,.86)),style='calm',glow=(1,.8,.3)); hood(c,bm); brimhat(c,bm,gd,.17,.09); belt(c,gd,co,gd); bracers(c,gd); boots(c,LEA(),gd); pad(c,'Left',gd); pad(c,'Right',gd)
    W(c,dict(grip=shaft(-.75,1.2,.018),guard=join(ball((0,1.23,0),.045),tube([[0,1.13,-.02],[0,1.13,.02]],.01,6))),dict(grip=LEA(),guard=gd))
    J=c.b.J; G=c.b.grip; p=c.parts[-2]['P'].mean(0); top=c.parts[-1]['P'].mean(0); X=nz(np.cross(G,V(0,0,1))); d,fr=strip(c,'flag','RightHand',top-G*.36,nz(np.cross(G,X)*1.),-G,.55,.72,12,7,bm,taper=.9); k=np.repeat(np.arange(13),8); Cloth(d,np.clip(k/12*1.2-.05,0,1),[],wind=9,damp=.95); c.curl={'Left':30,'Right':72}; c.set='staffbig'; return c
@fig
def hooker():
    c=person('strong'); oi=dyed('r',C(.26,.46,.50)); om=mat('om',(.32,.50,.53)); sv=IRON(2.6); pants(c,mat('tr',(.24,.27,.3))); shoes(c,LEA()); co=robe(c,oi,.36,.02); eyes(c,angry=.8,glow=(1,.55,.2),white=(.05,.03,.03)); skin(c,'grey'); simplehair(c,mat('hr',(.45,.47,.45)),'short',ln=.1); brimhat(c,om,mat('bd2',(.8,.62,.2)),.19,.11,back=1.7); beard(c,mat('bd',(.5,.52,.5)),.12); boots(c,LEA(),LEA()); belt(c,LEA(),co,sv)
    L=[]
    for i in range(22): t=i/21*2*math.pi; L.append(tube([V(math.sin(t)*.2,1.30+.13*math.sin(t+.3),math.cos(t)*.165+.0)+.026*V(math.cos(u)*(1 if i%2 else .3),math.sin(u),math.cos(u)*(.3 if i%2 else 1)) for u in np.linspace(0,2*math.pi,8)],.008,5))
    c.rigid('chain','Spine1',*join(*L),sv); W(c,chainhook(),dict(grip=sv,blade=sv,guard=LEA())); c.curl={'Left':40,'Right':72}; c.set='throw'; return c
@fig
def student():
    c=person('slim',head=1.22); gr=dyed('r',C(.26,.54,.42)); dk=mat('dk',(.12,.26,.20)); mi=mat('mi',(.75,1.,.85)); pants(c,dk); shoes(c,LEA()); co=robe(c,gr,.68,.02); eyes(c,iris=(.05,.25,.15),angry=.35); skin(c); simplehair(c,mat('hr',(.16,.13,.14)),'short',ln=.09); hood(c,dk,tip=.34,off=.034); cap(c,mi,lambda az,el:18<el<34,.016,'band'); bracers(c,mi); boots(c,dk,mi,.15); belt(c,mi,co); tails(c,mi,((.0,.6,.08),)); W(c,dagger(.24),dict(blade=STEEL(),grip=LEA(),guard=mi,pommel=mi)); c.curl={'Left':35,'Right':70}; c.set='throw'; return c
@fig
def warlock():
    c=person('slim'); pu=dyed('r',C(.32,.17,.55)); pm=mat('pm',(.26,.13,.46)); gl=(.8,.45,1.); gd=mat('gd',(.72,.5,.9)); pants(c,pm); co=robe(c,pu,.06,.09,19); face_black(c,c.dele); skin(c,'grey',keep=lambda q:q[1]<c.b.J['neck02____head'][1]); eyes(c,glow=gl,white=(.03,.0,.05),brow=(.0,.0,.0),lash=(.02,0,.03),angry=.8); hood(c,pm,point=.12,off=.034,open_=72); ringcloth(c,'cw',gd,.13,.03,turns=1); belt(c,gd,co,gd); cape(c,pm,1.05,.4); c.curl={'Left':18,'Right':18}; c.set='float'; return c
@fig
def juggernaut():
    c=person('huge',head=.98); ir=IRON(2.2); rp=mat('rp',(.72,.60,.40)); nv=mat('nv',(.24,.33,.45)); pants(c,nv,1.02); shoes(c,LEA()); eyes(c,angry=.9,size=.9); skin(c,'tan'); beard(c,mat('bd',(.42,.35,.3)),.17); bandana(c,nv); body=c.parts[0]; b0=[d for d in c.parts if d['name']=='body'][0]
    c.shell('vest','Spine2',-9,9,.022,nv,.01,cond=lambda P:(P[:,1]>1.05)&(P[:,1]<1.55)&((np.abs(P[:,0])>.085)|(P[:,2]<0))&(np.abs(P[:,0])<.27),wmin=-1); belt(c,rp,b0,ir,(.98,1.1)); gloves(c,rp,.5); boots(c,LEA(),rp)
    c.rigid('rope','Spine1',*tube([V(math.sin(t)*.27,1.30+.19*math.sin(t+.2),math.cos(t)*.22+.0) for t in np.linspace(0,2*math.pi,30)],.024,8),rp); W(c,anchor(1.15,1.),dict(grip=ir,blade=ir,guard=ir)); c.curl={'Left':65,'Right':72}; c.set='slam'; return c
@fig
def ghost():
    c=person('fit'); w1=dyed('r',C(.56,.70,.92),dirt=(.3,.45,.8)); wm=mat('wm',(.55,.70,.95)); lt=mat('lt',(.80,.96,1.)); pants(c,wm); co=robe(c,w1,.2,.14,17); face_black(c,c.dele); skin(c,(.45,.6,.85),keep=lambda q:q[1]<c.b.J['neck02____head'][1]); S,pt,k=mask(c,mat('mk',(.96,.98,1.),.92),style='sad',glow=(.6,.95,1.)); pt('crack',[(-.004,.125),(.006,.07),(-.008,.03),(.002,-.01),(-.004,-.012),(-.014,.03),(-.001,.07),(-.012,.125)],flat('ck',(.05,.08,.2))); hood(c,wm); pad(c,'Left',lt); belt(c,lt,co); cape(c,wm,1.,.34); W(c,sword(.95,.05,.01),dict(blade=flat('gb',(.7,.95,1.)),grip=wm,guard=lt,pommel=lt)); c.curl={'Left':25,'Right':72}; c.set='slash'; return c
@fig
def glitch():
    c=person('slim'); dk=dyed('r',C(.20,.23,.34)); dm=mat('dm',(.17,.20,.30)); cy=flat('cy',(.2,.95,.85)); mg=flat('mg',(.95,.12,.45)); pants(c,dm); shoes(c,dm); co=robe(c,dk,.55,.09,41); face_black(c,c.dele); skin(c,(.1,.12,.18),keep=lambda q:q[1]<c.b.J['neck02____head'][1]); mask(c,mat('mk',(.95,.95,1.),.92),style='round',glow=(.2,1.,.9)); g=np.random.default_rng(8)
    for i in range(16): p=V(g.uniform(-.25,.25),g.uniform(.5,1.75),g.uniform(-.2,.16)); s=g.uniform(.03,.075,3)*V(1.3,.35,1); c.rigid(f'bit{i}','Spine2' if p[1]>1.1 else 'Hips',*box(-s,s,p+V(.12*np.sign(p[0]),0,0)),[cy,mg,dm][i%3],smooth_=False)
    W(c,sword(.7,.07,.02,True),dict(blade=cy,grip=dm,guard=mg,pommel=mg)); c.curl={'Left':30,'Right':72}; c.set='slash'; return c
@fig
def thief():
    c=person('slim',head=1.2); ol=dyed('r',C(.34,.37,.30)); om=mat('om',(.30,.33,.27)); ye=mat('ye',(.95,.78,.30)); pants(c,om); shoes(c,LEA()); co=robe(c,ol,.74,.03); face_black(c,c.dele); skin(c,keep=lambda q:q[1]<c.b.J['neck02____head'][1]); mask(c,mat('mk',(.94,.94,.88),.92),style='round',glow=(.02,.02,.02),eye=.6); hood(c,om,point=.18); ringcloth(c,'sc',ye,.105,.032); tails(c,ye,((.0,.7,.085),)); belt(c,LEA(),co,ye); bracers(c,LEA()); boots(c,LEA()); W(c,dagger(.36),dict(blade=STEEL(),grip=LEA(),guard=ye,pommel=ye)); c.curl={'Left':35,'Right':72}; c.set='slash'; return c
@fig
def knight():
    c=person('strong',head=1.05); pl=plain('pl',C(.17,.14,.26),C(.27,.23,.38)); lt=mat('lt',(.60,.58,.72)); gl=flat('gl',(.68,.25,1.)); gm=mat('cp',(.26,.10,.42)); pants(c,pl); shoes(c,pl); co=robe(c,dyed('r',C(.2,.13,.3)),.5,.08,19); face_black(c,c.dele); skin(c,(.1,.08,.14),keep=lambda q:q[1]<c.b.J['neck02____head'][1]); helm(c,pl,lt,(.75,.3,1.),horns=1.); plate(c,pl,co,1.1,1.48,.045); gloves(c,pl); greaves(c,pl); tassets(c,pl,co,7,.3,w=.14)
    for s in('Left','Right'): pad(c,s,pl,(.155,.13,.15),spike=lt,trim=lt)
    c.rigid('rift','Spine1',*tube([V(-.06,1.45,.19),V(.02,1.36,.215),V(-.04,1.27,.205),V(.03,1.15,.19)],[.004,.011,.011,.003],6),gl); cape(c,gm,1.15,.5); shield_(c,pl,lt,gl,.52,.3,True); W(c,sword(1.3,.095,.02),dict(blade=plain('gs',C(.34,.3,.48),C(.48,.42,.62)),grip=LEA(),guard=lt,pommel=gl)); c.curl={'Left':70,'Right':72}; c.set='guard'; return c
