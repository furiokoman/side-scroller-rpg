"""Bosses, teachers, villagers and everything else on two legs; same kit as figures.py"""
from figures import *
import figures as FG_
def nofaceskin(c,k=(.1,.08,.14)): face_black(c,c.dele); skin(c,k,keep=lambda q:q[1]<c.b.J['neck02____head'][1])
def rock(ctr,r,seed,n=12,m=8):
    g=np.random.default_rng(seed); P,F=ball((0,0,0),1.,n,m); D=g.normal(size=(7,3)); D/=np.linalg.norm(D,axis=1,keepdims=True); h=g.uniform(.72,.95,7)
    for d,x in zip(D,h): t=P@d; P=P-np.maximum(t-x,0)[:,None]*d      # cut flat faces
    return P*np.broadcast_to(np.array(r,float),3)+np.array(ctr,float),F
def rocks(c,spec,mt):
    """spec: (joint, a, b, radius, n): stones from joint point a to b"""
    J=c.b.J; s=0
    for j,a,b,r,n,*o in spec:
        o=V(*(o[0] if o else (0,0,0))); pa,pb=J[a],J[b]; R=frame(pb-pa,V(0,0,1)); R=np.c_[R[:,2],R[:,0],R[:,1]]
        for i in range(n):
            s+=1; P,F=rock((0,0,0),r if np.isscalar(r) else r,s*7+3); c.rigid(f'rk{s}',j,(P@R.T)+pa+(pb-pa)*((i+.5)/n)+o,F,mt[s%len(mt)],smooth_=False)
def stonebody(c,mt,k=1.):
    L=[('Hips','spine05____head','spine04____head',(.23*k,.13,.17*k),1),('Spine1','spine04____head','spine01____head',(.25*k,.15,.20*k),1),('Spine2','spine02____head','neck01____head',(.36*k,.21,.25*k),1,(0,.02,0))]
    for s,l,sg in(('Left','L',1),('Right','R',-1)):
        L+=[(s+'Arm',f'upperarm01.{l}____head',f'lowerarm01.{l}____head',(.115*k,.12,.115*k),2),(s+'ForeArm',f'lowerarm01.{l}____head',f'wrist.{l}____head',(.135*k,.13,.135*k),2),(s+'Hand',f'wrist.{l}____head',f'finger3-3.{l}____head',(.15*k,.14,.15*k),1),
            (s+'UpLeg',f'upperleg01.{l}____head',f'lowerleg01.{l}____head',(.13*k,.15,.13*k),2),(s+'Leg',f'lowerleg01.{l}____head',f'foot.{l}____head',(.13*k,.14,.13*k),2),(s+'Foot',f'foot.{l}____head',f'toe2-1.{l}____head',(.13*k,.13,.10),1)]
    rocks(c,L,mt)
def cracks(c,mt,seed=2,n=5,j='Spine2',z=.235):
    g=np.random.default_rng(seed); y=c.b.J['spine01____head'][1]
    for i in range(n):
        x=(i-(n-1)/2)*.11; p=[V(x+g.uniform(-.03,.03),y+.14-.085*q,z+.02*math.cos(x*6)) for q in range(4)]; c.rigid(f'cr{i}',j,*tube(p,[.003,.011,.011,.002],5),mt)
def sundisc(c,mt,ray,r=.3,n=12,y=.02,z=-.16,j='Head'):
    f,ctr,top,e,k=headbox(c); o=ctr+V(0,y,z); c.rigid('disc',j,*tube([o+V(math.sin(t)*r,math.cos(t)*r,0) for t in np.linspace(0,2*math.pi,31)],.024,8),mt); c.rigid('disc2',j,*tube([o+V(math.sin(t)*r*.72,math.cos(t)*r*.72,0) for t in np.linspace(0,2*math.pi,31)],.011,6),mt)
    c.rigid('rays',j,*join(*[tube([o+V(math.sin(t),math.cos(t),0)*(r*1.05),o+V(math.sin(t),math.cos(t),0)*(r*(1.45 if i%2 else 1.28))],[.034,.001],4,.4,up=V(0,0,1)) for i,t in enumerate(np.linspace(0,2*math.pi,n+1)[:-1])]),ray)
def crown(c,mt,n=7,h=.16,r=1.,y=.052):
    f,ctr,top,e,k=headbox(c); o=V(0,e[1]+y*k,ctr[2]); c.rigid('crown','Head',*join(tube([o+V(math.sin(t)*.112*k*r,0,math.cos(t)*.130*k*r) for t in np.linspace(0,2*math.pi,29)],.014,6),*[tube([o+V(math.sin(t)*.112*k*r,0,math.cos(t)*.13*k*r),o+V(math.sin(t)*.135*k*r,h*(1.35 if i%2==0 else .85),math.cos(t)*.15*k*r)],[.024,.001],4) for i,t in enumerate(np.linspace(0,2*math.pi,n+1)[:-1])]),mt)
def collar(c,m1,m2,r=.17,n=13,y=-.06,s=.033):
    nk=c.b.J['neck01____head']
    for q,mt in((0,m1),(1,m2)): c.rigid(f'col{q}','Spine2',*join(*[ball(nk+V(math.sin(t)*r*1.15,y-.045*math.cos(t)*(math.cos(t)>0)+(.02 if abs(math.sin(t))>.7 else 0),math.cos(t)*r+.01),s,8,6) for i,t in enumerate(np.linspace(0,2*math.pi,n*2+1)[:-1]) if i%2==q]),mt)
def leaves(c,mts,rows=4,n=14,seed=3,y=-.02,L=.2):
    g=np.random.default_rng(seed); nk=c.b.J['neck01____head']; A=[[],[]]
    for r in range(rows):
        for i in range(n):
            t=(i+.5*(r%2))/n*2*math.pi; R_=.10+.055*r; p=nk+V(math.sin(t)*R_*1.35,y-.055*r+.0,math.cos(t)*R_); A[(i+r)%2].append(lock(p,nz(V(math.sin(t)*.9,-.45-.1*r,math.cos(t)*.9)),L*g.uniform(.85,1.15),.05,(0,-1,0),1.2,n=6,thick=.18,side=V(math.cos(t),0,-math.sin(t))))
    for q in(0,1): c.rigid(f'leaf{q}','Spine2',*merge(A[q]),mts[q])
def halfmask(c,mt,glow):
    S,p,k=mask(c,mt,style='calm',glow=glow); d=[d for d in c.parts if d['name'] in('mask','mg1','mh1','mmouth')]
    for x in d:
        if x['name']=='mask': me=x['o'].data; import bmesh; bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.calc_center_median().x>.004],context='FACES_ONLY'); bm.to_mesh(me); bm.free()
        else: bpy.data.objects.remove(x['o']); c.parts.remove(x)
# ------------------------------------------------------------------ act I
@fig
def vael():
    c=person('fit'); co_=dyed('r',C(.34,.38,.48)); cm=mat('cm',(.30,.34,.44)); li=mat('li',(.52,.28,.70)); gl=flat('gl',(.62,.3,1.)); pants(c,mat('tr',(.2,.21,.27))); shoes(c,LEA()); co=robe(c,co_,.24,.12,21); eyes(c,iris=(.16,.05,.3),angry=.6); skin(c); halfmask(c,mat('mk',(.9,.9,.94),.92),(.6,.25,1.)); hood(c,cm,point=.08); ringcloth(c,'cw',li,.115,.036); belt(c,LEA(),co,STEEL()); pad(c,'Left',STEEL(),trim=li); pad(c,'Right',STEEL(),trim=li); bracers(c,LEA()); boots(c,LEA(),li); cape(c,li,1.05,.4)
    s=sword(.3,.07,.012,True); bits=[]
    for i,y in enumerate((.40,.58,.76,.93)): bits.append(box((-.032+.005*i,-.07,-.006),(.032-.005*i,.07,.006),(.006*(-1)**i,y,0),axis([0,0,1],(-1)**i*9)))
    s['pommel']=join(*[tube([[0,y-.05,0],[0,y+.05,0]],.009,5) for y in(.49,.67,.845)]); s['guard2']=join(*bits); W(c,s,dict(blade=STEEL(),guard2=STEEL(),grip=LEA(),guard=li,pommel=gl)); c.curl={'Left':35,'Right':72}; c.set='slash'; return c
def _korrag(fists=False,clean_=False):
    c=person('huge',head=.98,**{'torso/torso-scale-depth-incr':.9}); te=dyed('r',C(.13,.46,.50) if not clean_ else C(.9,.9,.86)); dk=mat('dk',(.13,.25,.29)); br=mat('br',(.86,.63,.30)); ke=mat('ke',(.28,.55,.34)); co=robe(c,te,.38,.03); pants(c,dk); shoes(c,LEA()); eyes(c,glow=(.6,1.,.95) if not clean_ else None,white=(.05,.1,.1) if not clean_ else (.86,.86,.88),angry=.7,size=.9); skin(c,'tan'); beard(c,ke,.24,20,.03)
    f,ctr,top,e,k=headbox(c); y=e[1]+.05*k
    P=[];F=[]; N=24      # bicorne: a tall fan across the head
    for i in range(N+1):
        t=i/N*2-1; hh=(.19*(1-abs(t)**1.8)+.012)*k
        for zz,hz in((-.10,0),(-.055,1),(.055,1),(.10,0)): P.append(V(t*.27*k,y+hh*hz+.05*k*t*t,ctr[2]+zz*k*(1-.75*abs(t))+.0))
    for i in range(N):
        for q in range(4): F.append([i*4+q,i*4+(q+1)%4,(i+1)*4+(q+1)%4,(i+1)*4+q])
    c.rigid('bic','Head',np.array(P),F,dk); c.rigid('bict','Head',*tube([P[i*4+2]+V(0,.005,0) for i in range(N+1)],.012,6),br); c.rigid('pearl','Head',*ball(V(0,y+.085*k,ctr[2]+.085*k),.028),flat('pe',(.5,.95,1.)))
    cap(c,mat('h2',(.16,.3,.22)),hairline,.006); belt(c,br,co,br); boots(c,LEA(),br); gloves(c,LEA(),.55)
    for s in('Left','Right'): pad(c,s,br,(.13,.1,.13),trim=ke)
    collar(c,br,br,.16); plate(c,dk,None,1.05,1.42,.02)
    if not fists: ir=IRON(2.); W(c,anchor(1.1,1.),dict(grip=ir,blade=ir,guard=br))
    c.curl={'Left':68,'Right':72}; c.set='fists' if fists else 'slam'; return c
@fig
def korrag(): return _korrag()
@fig
def korrag_f(): return _korrag(True)
def _sarukh(gm=False):
    c=person('slim'); ro=dyed('r',C(.90,.55,.20) if not gm else C(.94,.92,.86)); cl=mat('cl',(.94,.88,.72)); go=mat('go',(.98,.78,.30)); tq=mat('tq',(.2,.62,.64)); ray=flat('ray',(1.,.72,.25)); pants(c,cl); co=robe(c,ro,.12,.03); eyes(c,glow=(1.,.85,.35),white=(.25,.12,.03),angry=.5,brow=(.9,.85,.7)); skin(c,'dark'); beard(c,mat('bd',(.95,.93,.88)),.30,9,.02); collar(c,go,tq,.18); belt(c,go,co,go); bracers(c,go,.6); sundisc(c,go,ray,.3)
    f,ctr,top,e,k=headbox(c); c.rigid('sign','Head',*ball(f(sph(0,38)),.014,8,6),ray); d,fr=strip(c,'stole','Spine2',c.b.J['neck01____head']+V(0,-.02,.16),V(0,-1,.05),V(1,0,0),.1,.75,14,3,cl); Cloth(d,fr,colliders(c)+[((lambda T:T['Spine2'][1]),(lambda T:T['Hips'][1]),.19,.19)],wind=.5); c.curl={'Left':20,'Right':20}; c.set='float' if gm else 'castfist'; return c
@fig
def sarukh(): return _sarukh()
@fig
def gm_sarukh(): return _sarukh(True)
@fig
def ren():
    c=person('slim'); ba=dyed('r',C(.44,.32,.25)); l1=mat('l1',(.25,.45,.28)); l2=mat('l2',(.35,.58,.34)); st=mat('st',(.82,.68,.40)); rd=mat('rd',(.86,.22,.2)); pants(c,mat('tr',(.3,.23,.19))); shoes(c,LEA()); co=robe(c,ba,.5,.05); eyes(c,glow=(1.,.72,.2),white=(.05,.03,.02),angry=.6); nofaceskin(c,(.5,.33,.22)); leaves(c,(l1,l2)); brimhat(c,st,None,.27,.17,tilt=4,back=1.,cone=True); belt(c,rd,co); bracers(c,LEA()); boots(c,LEA(),l1); f,ctr,top,e,k=headbox(c)
    for i,x in enumerate((-.12,.10)): d,fr=strip(c,f'rib{i}','Head',V(x,e[1]+.02,ctr[2]-.17),V(0,-1,-.1),V(1,0,0),.035,.42,12,1,rd); Cloth(d,fr,[((lambda T:T['Spine2'][1]),(lambda T:T['Hips'][1]),.2,.2)],wind=4,damp=.96)
    d=dagger(.46); W(c,d,dict(blade=STEEL(),grip=LEA(),guard=l1,pommel=l1)); c.curl={'Left':30,'Right':72}; c.set='twin'; return c
def _nihil(lihin=False):
    c=person('slim'); ro=dyed('r',C(.20,.13,.32)); rm=mat('rm',(.15,.09,.26)); tr=mat('tr_',(.66,.46,1.)); core=flat('core',(.55,.2,1.) if not lihin else (1.,.88,.5)); pants(c,rm); co=robe(c,ro,.03,.1,17); nofaceskin(c,(.25,.15,.45)); S,pt,k=mask(c,mat('mk',(.97,.96,1.),.93),style='sad',glow=(.1,.02,.2) if not lihin else (1.,.85,.5)); hood(c,rm,off=.02); crown(c,tr,9,.22); ringcloth(c,'cw',rm,.14,.05); collar(c,tr,tr,.19,9); belt(c,tr,co,tr); cape(c,rm,1.3,.5,taper=1.9)
    for s in('Left','Right'): pad(c,s,tr,(.15,.07,.13),spike=tr,trim=rm)
    c.rigid('core','Spine2',*ball(c.b.J['spine01____head']+V(0,.05,.17),.055),core)
    if lihin:
        pt('crack',[(-.004,.125),(.006,.07),(-.010,.03),(.003,-.02),(-.006,-.09),(-.013,-.02),(-.022,.03),(-.004,.07),(-.014,.125)],core); simplehair(c,mat('hr',(.95,.93,.86)),'long',ln=.12)
    c.curl={'Left':15,'Right':15}; c.set='float'; return c
@fig
def nihil(): return _nihil()
@fig
def kaisermaske(): return _nihil(True)
@fig
def namenlos():
    c=person('slim',head=1.05); bk=mat('bk',(.07,.04,.14)); ri=flat('ri',(.85,.65,1.)); co=robe(c,dyed('r',C(.09,.05,.18)),.0,.16,23); c.bodymesh(bk,c.dele,keep=lambda q:q[1]<c.b.J['neck02____head'][1]-.01); f,ctr,top,e,k=headbox(c); c.rigid('ring','Head',*tube([ctr+V(math.sin(t)*.15,math.cos(t)*.17,.03) for t in np.linspace(0,2*math.pi,31)],.017,8),ri); c.rigid('hole','Head',*ball(ctr+V(0,0,.0),(.13,.15,.05),20,10),flat('ho',(.004,.0,.01)))
    g=np.random.default_rng(4); c.rigid('stars','Head',*join(*[ball(ctr+V(g.uniform(-.08,.08),g.uniform(-.09,.09),.06),.006,6,4) for _ in range(7)]),flat('sr',(1,1,1)))
    for s,sg in(('L',1),('R',-1)):      # a second pair of arms
        p=c.b.J['spine01____head']+V(sg*.13,-.02,-.03); c.rigid('arm2'+s,'Spine1',*tube([p,p+V(sg*.28,-.05,.05),p+V(sg*.36,.14,.30),p+V(sg*.34,.18,.38)],[.05,.045,.032,.04],9),bk); c.rigid('arm2c'+s,'Spine1',*join(*[tube([p+V(sg*.34+q*.02,.18,.38),p+V(sg*.34+q*.035,.22,.46),p+V(sg*.34+q*.05,.17,.54)],[.014,.011,.001],5) for q in(-1.5,-.5,.5,1.5)]),ri)
    for i in range(3): c.rigid(f'vein{i}','Spine2',*tube([V((i-1)*.08+.02*math.sin(q*2+i),1.42-q*.1,.165-.01*q) for q in range(4)],[.002,.008,.007,.001],5),ri)
    cape(c,bk,1.35,.55,taper=2.); claws(c,ri,.16); c.curl={'Left':20,'Right':20}; c.set='float'; return c
# ------------------------------------------------------------------ act II
def _gloeckner(f=False):
    c=person('huge',head=1.); ve=plain('ve',C(.38,.48,.42),C(.55,.52,.34)); gd=mat('gd',(.72,.62,.34)); wr=mat('wr',(.24,.40,.40)); co=robe(c,dyed('r',C(.20,.34,.37)),.2,.12,19); pants(c,wr); shoes(c,LEA()); nofaceskin(c,(.18,.32,.3)); helm(c,ve,gd,(.4,1.,.9),hr=1.12); plate(c,ve,None,1.02,1.47,.04); gloves(c,ve); greaves(c,ve); pad(c,'Left',ve,(.15,.13,.15),trim=gd); pad(c,'Right',ve,(.15,.13,.15),trim=gd); belt(c,LEA(),co,gd)
    g=np.random.default_rng(3); ke=mat('ke',(.2,.42,.3)); c.rigid('weed','Spine2',*merge([lock(c.b.J['neck01____head']+V(math.sin(t)*.24,.02,math.cos(t)*.18),nz(V(math.sin(t),-.3,math.cos(t))),g.uniform(.3,.6),.028,(0,-1,0),3.,thick=.2) for t in np.linspace(0,6.1,13)]),ke)
    if not f: pr=[(.005,.0),(.07,.0),(.10,.05),(.12,.16),(.15,.30),(.21,.40),(.215,.43),(.17,.43),(.0,.36)]; W(c,dict(grip=shaft(-.35,.34,.022),blade=lathe([(r*1.25,y*1.2+.32) for r,y in pr]),guard=ball((0,.86,0),.055),pommel=tube([[math.cos(t)*.222,.70,math.sin(t)*.222] for t in np.linspace(0,2*math.pi,25)],.014,6)),dict(grip=LEA(),blade=ve,guard=IRON(2),pommel=gd))
    c.curl={'Left':65,'Right':72}; c.set='fists' if f else 'slam'; return c
@fig
def gloeckner(): return _gloeckner()
@fig
def gloeckner_f(): return _gloeckner(True)
def _stone(k,cols,glow,plates=0,headf='mask',mc=(.9,.85,.7)):
    c=person('huge',head=1.); mt=[mat(f's{i}',x,.8) for i,x in enumerate(cols)]; gl=flat('gl',glow); stonebody(c,mt,k); f,ctr,top,e,hk=headbox(c)
    if headf=='mask': c.rigid('hd','Head',*rock(ctr+V(0,0,-.03),(.13,.16,.13),99),mt[0],smooth_=False); mask(c,mat('mk',mc),glow=glow,style='war')
    elif headf=='block': c.rigid('hd','Head',*rock(ctr+V(0,-.02,0),(.17,.19,.17),98),mt[0],smooth_=False); [c.rigid(f'e{s}','Head',*ball(V(s*.055,e[1],ctr[2]+.165),(.03,.013,.02),8,6),gl) for s in(-1,1)]
    cracks(c,gl,z=.27*k)
    if plates:
        go=mat('go',(.95,.72,.32)); ik=flat('ik',C(.25,.16,.08)); y=c.b.J['spine01____head'][1]
        for i,(x,yy,j) in enumerate(((-.17,.14,'Spine2'),(.17,.14,'Spine2'),(0,-.12,'Spine1'),(-.15,-.36,'Hips'),(.15,-.36,'Hips'))): c.rigid(f'tab{i}',j,*box((-.13,-.11,-.02),(.13,.11,.02),V(x,y+yy,.29*k)),go,smooth_=False); c.rigid(f'tx{i}',j,*join(*[box((-.10+.02*(q%2),-.006,0),(.10-.03*((q+i)%3),.006,.004),V(x,y+yy+.07-q*.035,.29*k+.021)) for q in range(5)]),ik,smooth_=False)
        for s in('Left','Right'): pad(c,s,go,(.19,.13,.18))
    c.curl={'Left':50,'Right':50}; c.set='fistslam'; return c
@fig
def golem(): return _stone(1.,((.62,.50,.35),(.54,.43,.30),(.70,.58,.42)),(1.,.6,.2))
@fig
def koloss(): return _stone(1.05,((.58,.47,.32),(.50,.40,.27),(.66,.54,.38)),(1.,.85,.4),1,'block')
@fig
def truemmerkaiser():
    c=_stone(1.,((.42,.38,.52),(.35,.32,.45),(.50,.45,.60)),(.6,.35,1.),0,'mask',(.8,.78,.9)); crown(c,mat('cr',(.6,.42,.95)),7,.2,1.25); cape(c,mat('cp',(.2,.12,.34)),1.2,.5,y=.05); return c
@fig
def schatten():
    c=person('slim',head=1.05,long=1.); bk=mat('bk',(.07,.04,.13)); ri=mat('ri',(.55,.3,.9)); wh=flat('wh',(1,1,1)); pants(c,bk); co=robe(c,dyed('r',C(.08,.05,.16)),.36,.2,29); c.bodymesh(bk,c.dele); eyes(c,glow=(1,1,1),white=(.02,.0,.05),brow=(.0,.0,.0),angry=.9); hood(c,bk,open_=60,point=.12); tails(c,ri,((.0,1.1,.14),)); claws(c,ri,.34); c.curl={'Left':15,'Right':15}; c.set='twin'; return c
@fig
def vielschatten():
    c=person('slim',head=1.05,long=1.); bk=mat('bk',(.10,.07,.18)); ri=mat('ri',(.66,.40,1.)); pants(c,bk); co=robe(c,dyed('r',C(.11,.07,.2)),.6,.14,31); c.bodymesh(bk,c.dele); mask(c,mat('mk',(.16,.11,.26)),eyes2=False,ink=flat('x',C(.1,.06,.2))); hood(c,bk,point=.14); ringcloth(c,'sc',ri,.11,.035); tails(c,ri,((.03,1.,.1),(-.03,.85,.1),(0,.7,.08))); claws(c,ri,.26); belt(c,ri,co); c.curl={'Left':20,'Right':20}; c.set='twin'; return c
# ------------------------------------------------------------------ act III and later
@fig
def gm_vael():
    c=person('fit'); wh=dyed('r',C(.94,.92,.88)); cr=mat('cr',(.86,.20,.30)); pants(c,mat('tr',(.33,.33,.40))); shoes(c,LEA()); co=robe(c,wh,.34,.01); eyes(c,iris=(.16,.06,.3),angry=.45,brow=C(.6,.6,.65)); skin(c); simplehair(c,mat('hr',(.84,.84,.90)),'long',ln=.11); beard(c,mat('hr2',(.84,.84,.9)),.05,11); belt(c,cr,co,mat('gd',(.9,.7,.3))); bracers(c,LEA()); boots(c,LEA()); tails(c,cr,((.05,.75,.1),)); ringcloth(c,'sc',cr,.1,.028,turns=1); W(c,katana(),dict(blade=STEEL(),grip=LEA(),guard=mat('gd2',(.9,.7,.3)))); c.curl={'Left':30,'Right':72}; c.set='slash'; return c
def _gmk(f=False):
    c=person('huge',head=.98); wh=dyed('r',C(.93,.92,.88)); bl_=mat('bl',(.30,.55,.90)); gy=mat('gy',(.55,.57,.6)); pants(c,mat('tr',(.24,.32,.45))); shoes(c,LEA()); co=robe(c,wh,.5,.01,sleeve=None if not f else .36); eyes(c,angry=.5,size=.9); skin(c,'tan'); moustache(c,mat('ms',(.9,.9,.92)),.22); beard(c,mat('ms2',(.9,.9,.92)),.10,9); belt(c,bl_,co,mat('gd',(.9,.7,.3)),(.98,1.1)); boots(c,LEA(),bl_); gloves(c,bl_,.6)
    if not f: W(c,dict(grip=shaft(-.1,.1,.02),blade=rock((0,.34,0),(.33,.30,.28),5),guard=tube([[math.cos(t)*.30,.34,math.sin(t)*.26] for t in np.linspace(0,2*math.pi,21)],.022,6)),dict(grip=LEA(),blade=gy,guard=bl_))
    c.curl={'Left':68,'Right':72}; c.set='fists' if f else 'fistslam'; return c
@fig
def gm_korrag(): return _gmk()
@fig
def gm_korrag_f(): return _gmk(True)
@fig
def gm_ren():
    c=person('slim'); wh=dyed('r',C(.92,.92,.86)); gr=mat('gr',(.30,.74,.42)); pants(c,mat('tr',(.18,.28,.22))); shoes(c,LEA()); co=robe(c,wh,.6,.01); eyes(c,iris=(.05,.22,.08),angry=.5); skin(c); simplehair(c,mat('hr',(.15,.15,.19)),'short',ln=.09); c.rigid('knot','Head',*ball(skull(c.b)[0](sph(180,60))+V(0,.02,-.02),.05),mat('hr3',(.15,.15,.19))); ringcloth(c,'sc',gr,.105,.036); tails(c,gr,((.03,1.,.11),(-.03,.8,.11))); belt(c,gr,co); bracers(c,gr); boots(c,LEA(),gr); m=dict(blade=STEEL(),grip=LEA(),guard=gr,pommel=gr); W(c,dagger(.36),m); W(c,dagger(.36),m,'L'); c.curl={'Left':72,'Right':72}; c.set='twin'; return c
@fig
def glutecho():
    c=person('fit'); em=dyed('r',C(.38,.13,.07)); hot=flat('hot',(1.,.5,.08)); ht2=flat('hot2',(1.,.8,.3)); coal=mat('coal',(.22,.10,.08)); pants(c,coal); shoes(c,coal); co=robe(c,em,.34,.12,23); eyes(c,glow=(1,.95,.6),white=(.9,.35,.05),angry=.8); skin(c,C(.95,.55,.18)); f,ctr,top=skull(c.b); g=np.random.default_rng(6); L=[lock(f(sph(a,e))-sph(a,e)*.01,nz(sph(a,e)*.45+V(0,.05,-1)),g.uniform(.16,.30),.036,(0,.55,-.8),1.) for e in(20,45,70) for a in np.linspace(-170,170,9) if hairline(a,e)]; c.rigid('hair','Head',*merge(L),hot); c.rigid('hair2','Head',*merge([lock(f(sph(a,e)),nz(sph(a,e)*.55+V(0,.05,-1)),g.uniform(.1,.2),.026,(0,.55,-.8),1.) for e in(35,62) for a in np.linspace(-150,150,8) if hairline(a,e)]),ht2)
    for i in range(5): c.rigid(f'v{i}','Spine2' if i<3 else 'Hips',*tube([V((i-1)*.09 if i<3 else (i-3.5)*.16,(1.44 if i<3 else .95)-q*.09,.17+.01*(q%2)) for q in range(4)],[.002,.010,.009,.001],5),hot)
    belt(c,coal,co,ht2); bracers(c,coal); boots(c,coal,hot,.2); cape(c,coal,.9,.36); W(c,katana(1.1),dict(blade=ht2,grip=coal,guard=hot)); c.curl={'Left':35,'Right':72}; c.set='slash'; return c
@fig
def spiegel():
    c=person('fit'); gs=dyed('r',C(.68,.84,.95),dirt=C(.45,.6,.8)); gm=mat('gm',(.62,.78,.92)); wh=mat('wh',(.95,.99,1.),.92); pants(c,mat('tr',(.5,.64,.8))); shoes(c,gm); co=robe(c,gs,.47); eyes(c,glow=(.9,1,1),white=(.35,.55,.75),brow=C(.6,.75,.9)); skin(c,C(.80,.92,1.)); hero_hair(c,wh); bracers(c,wh); boots(c,gm,wh); belt(c,wh,co,wh); ringcloth(c,'scarf',wh,.098,.034); tails(c,wh,((.03,.7,.11),(-.035,.55,.11))); W(c,sword(1.05,.06,.012),dict(blade=flat('gb',(.85,1.,1.)),grip=gm,guard=wh,pommel=wh)); c.curl={'Left':35,'Right':72}; c.set='slash'; return c
@fig
def decoy(): return vael()
# ------------------------------------------------------------------ straw and wood
@fig
def puppet():
    c=person('slim'); st=mat('st',(.86,.70,.40)); ro=mat('ro',(.55,.38,.22)); wd=mat('wd',(.42,.29,.19)); J=c.b.J
    c.rigid('post','Hips',*tube([V(0,-.02,0),V(0,1.75,0)],.045,9),wd); c.rigid('foot','Hips',*box((-.3,0,-.05),(.3,.06,.05)),wd,smooth_=False); c.rigid('cross','Hips',*tube([V(-.55,1.32,0),V(.55,1.32,0)],.04,9),wd)
    g=np.random.default_rng(1)
    for n,a,b,r in(('tor',V(0,.72,0),V(0,1.46,0),.2),('al',V(.2,1.33,0),V(.52,1.31,0),.085),('ar',V(-.2,1.33,0),V(-.52,1.31,0),.085)):
        d=nz(b-a); u=nz(np.cross(d,V(0,0,1))); w=np.cross(d,u); L=[lock(a+(u*math.cos(t)+w*math.sin(t))*r*.55,nz(d+(u*math.cos(t)+w*math.sin(t))*.25),np.linalg.norm(b-a)*g.uniform(.98,1.18),.05,-(u*math.cos(t)+w*math.sin(t)),.45) for t in np.linspace(0,2*math.pi,15)[:-1]]; c.rigid(n,'Hips',*merge(L),st); c.rigid(n+'i','Hips',*tube([a,(a+b)/2,b],[r*.75,r,r*.8],12),st)
        for q in(.25,.75): p=a+(b-a)*q; c.rigid(f'{n}r{q}','Hips',*tube([p+(u*math.cos(t)+w*math.sin(t))*r*1.12 for t in np.linspace(0,2*math.pi,19)],.016,6),ro)
    f,ctr,top,e,k=headbox(c); c.rigid('sack','Head',*ball(ctr+V(0,-.02,.0),(.13,.155,.135)),mat('sk',(.80,.68,.48))); mask(c,mat('sk2',(.80,.68,.48)),style='round',glow=(.02,.01,.01),eye=.3); brimhat(c,mat('ht',(.70,.54,.28)),ro,.22,.1); c.curl={'Left':10,'Right':10}; c.set='stand'; return c
@fig
def spinner():
    c=person('slim'); wd=mat('wd',(.64,.44,.28)); dk=mat('dk',(.36,.24,.16)); st=STEEL(); rd=flat('rd',(.9,.12,.1)); H=lambda n,pf,mt,**k: c.rigid(n,'Hips',*pf,mt,**k); tr=lambda pr: lathe(pr,(0,0,0),22)
    H('disc',tr([(.0,.0),(.30,.0),(.33,.035),(.28,.07),(.0,.08)]),dk); H('leg',tr([(.06,.06),(.045,.3),(.075,.5),(.05,.62),(.1,.72)]),wd); H('body',tr([(.06,.70),(.19,.76),(.225,.95),(.20,1.18),(.235,1.36),(.17,1.47),(.06,1.50)]),wd)
    for i,y in enumerate((.86,1.08,1.28)): H(f'band{i}',tube([V(math.sin(t)*.232,y,math.cos(t)*.232) for t in np.linspace(0,2*math.pi,25)],.017,6),dk)
    for i in range(4):
        a=i*math.pi/2+.35; d=V(math.sin(a),0,math.cos(a)); y=1.32 if i%2 else 1.04; H(f'arm{i}',tube([d*.2+V(0,y,0),d*.5+V(0,y-.02,0)],.04,9),dk); q=np.cross(V(0,1,0),d); H(f'bl{i}',([d*.48+V(0,y+.05,0),d*.48+V(0,y-.09,0),d*.8+V(0,y-.11,0),d*1.12+V(0,y+.02,0),d*.8+V(0,y+.035,0)],[[0,1,2,3,4]]) if False else tube([d*.46+V(0,y-.02,0),d*.6+V(0,y-.02,0),d*.95+V(0,y-.02,0),d*1.15+V(0,y,0)],[.03,.085,.06,.001],6,.18,up=V(0,0,1) if abs(d[2])<.7 else V(1,0,0)),st)
    H('head',tr([(.05,1.48),(.13,1.55),(.155,1.68),(.12,1.80),(.0,1.84)]),mat('hd',(.96,.90,.80))); H('hat',tr([(.158,1.70),(.15,1.78),(.08,1.86),(.0,1.88)]),dk)
    for s in(-1,1): H(f'ey{s}',ball(V(s*.05,1.66,.148),(.026,.010,.012),8,5),rd)
    c.curl={'Left':10,'Right':10}; c.set='spin'; return c
# ------------------------------------------------------------------ village
VILL=dict(
 v_hanna=dict(coat=(.45,.32,.42),hair=(.88,.88,.92),style='bun',bent=1,item='stick'),v_kid=dict(coat=(.3,.5,.55),hair=(.72,.42,.2),item='wood',head=1.45),v_herb=dict(coat=(.42,.62,.45),hair=(.3,.18,.14),style='braid',apron=1,item='bottle'),
 v_tink=dict(coat=(.62,.5,.34),hair=(.85,.66,.35),apron=1,item='wrench'),v_appr=dict(coat=(.55,.38,.3),hair=(.9,.72,.42),apron=1,item='hammer',head=1.25),v_smith=dict(coat=(.36,.28,.26),hair=(.2,.15,.14),style='bald',beard=1,apron=1,item='hammer',shape='strong'),
 v_scribe=dict(coat=(.52,.25,.28),hair=(.1,.1,.14),style='tail',item='scroll'),v_light=dict(coat=(.9,.9,.98),hair=(.95,.95,1.),style='long',sash=(.6,.5,.9)))
def villager(k):
    o=VILL[k]; col=o['coat']; c=person(o.get('shape','slim'),head=o.get('head',1.2)); co=robe(c,dyed('r',C(*col)),.36 if 'apron' not in o else .5,.0); pants(c,mat('tr',tuple(x*.55 for x in col))); shoes(c,LEA()); hm=mat('hr',o['hair']); fem=k in('v_hanna','v_herb','v_light','v_scribe'); eyes(c,angry=-.1,iris=(.06,.09,.05) if k!='v_light' else (.25,.2,.5),size=1.1 if fem else 1.,brow=tuple(x*.4 for x in C(*o['hair']))); skin(c)
    st=o.get('style','short'); ln=dict(short=.09,bun=.06,braid=.08,tail=.07,long=.12,bald=0)[st]
    if st!='bald': simplehair(c,hm,'long' if st=='long' else 'short',ln=ln)
    f,ctr,top=skull(c.b)
    if st=='bun': c.rigid('bun','Head',*ball(f(sph(180,55))+V(0,.02,-.03),.065),hm)
    if st in('braid','tail'): c.rigid('braid','Head',*merge([lock(f(sph(180,20))+V(0,-.07*i,-.02-.02*i),V(0,-.8,-.5),.13,.042-.003*i,(0,-1,.2),1.) for i in range(6 if st=='braid' else 3)]),hm)
    if o.get('beard'): beard(c,hm,.15)
    belt(c,mat('sash',o.get('sash',tuple(x*.55 for x in col))),co)
    if o.get('apron'): k_=c.b.P[:13380,1].max()/1.8; c.shell('apr','Spine2',-9,9,.05,mat('ap',(.80,.72,.58)),.006,src=co,cond=lambda P:(P[:,1]>.55*k_)&(P[:,1]<1.34*k_)&(np.abs(P[:,0])<.13)&(P[:,2]>.03),wmin=-1)
    it=o.get('item'); wd=mat('wd',(.5,.35,.22)); parts=dict(stick=dict(grip=shaft(-.85,.25,.016),blade=ball((0,.27,0),.035)),wood=dict(grip=shaft(-.1,.12,.02),blade=join(*[tube([[x,-.15,z],[x,.28,z]],.028,7) for x,z in((0,0),(.05,.02),(-.04,.03),(.01,-.05))])),bottle=dict(grip=shaft(-.02,.08,.02),blade=lathe([(.02,.06),(.05,.10),(.052,.2),(.02,.24),(.02,.30),(.0,.3)])),wrench=dict(grip=shaft(-.1,.2,.014),blade=tube([[math.sin(t)*.05,.26-math.cos(t)*.05,0] for t in np.linspace(.7,5.6,12)],.016,6)),hammer=hammer(.34,.42),scroll=dict(grip=shaft(-.16,.16,.03),blade=join(ball((0,.17,0),.022),ball((0,-.17,0),.022)))).get(it)
    if parts: W(c,parts,{a:(wd if a=='grip' and it!='scroll' else mat('it',(.9,.84,.68)) if it=='scroll' else flat('bo',(.35,.85,.55)) if it=='bottle' else wd if it in('stick','wood') else IRON(2.2)) for a in parts})
    c.curl={'Left':18,'Right':72 if parts else 18}; c.set='calmbent' if o.get('bent') else 'calm'; return c
for k_ in VILL: BUILD[k_]=functools.partial(villager,k_)
