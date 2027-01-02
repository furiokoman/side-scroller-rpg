"""python3 creatures.py outdir name ... : everything that does not walk on two legs. Each figure is a function
frame(anim, u) -> {part: points}; the mesh of a part keeps its faces, only the points move. +Z is forward, Y up, metres."""
import sys; from bosses import *; import toon,time
W_,H_=4.2,3.0; BASE=.42; YAW=math.radians(62); PI8=math.radians(8); ZOO={}
S_=lambda u,k=1,o=0: math.sin((u*k+o)*2*math.pi)
STD=dict(idle=(1.6,8,True),walk=(.7,10,True),windup=(.5,5,False),attack=(.6,8,False),hurt=(.3,2,False),die=(.6,7,False))
def zoo(**an):
    def d(f): ZOO[f.__name__]=(f,{**{k:v for k,v in STD.items() if k not in an or an[k]},**{k:v for k,v in an.items() if v}}); return f
    return d
def phase(a,u):
    """common numbers: crouch, reach, tilt, fall"""
    w=smooth(u) if a=='windup' else 0; at=(1 if u<.45 else 1-smooth((u-.45)/.55)) if a=='attack' else 0; return w,at,(u if a=='die' else 0),(1-u*.5 if a=='hurt' else 0)
def face_z(R,o): return lambda P: P@R.T+np.array(o,float)
def eyeball(ctr,r,col,dark=True):
    """list of (name suffix, mesh, material)"""
    o=[('w',ball(ctr,r,10,7),col)]; 
    if dark: o.append(('p',ball(np.array(ctr)+V(-.35*r,0,.72*r),(r*.42,r*.6,r*.5),8,5),flat('pup',(.01,.0,.01))))
    return o
def smask(mt,glow,s=1.,style='war'):
    """the bone mask of the warriors as a free object, centre at the eyes, size in head units"""
    c=person('slim',head=1.17); c.parts.clear(); mask(c,mt,glow=glow,style=style,horn=None); e=c.b.J['eye.L____head']; out=[]
    for d in c.parts: out.append((d['name'],((d['P']-V(0,e[1],e[2]))*s,[list(p.vertices) for p in d['o'].data.polygons]),d['o'].data.materials[0])); bpy.data.objects.remove(d['o'])
    return out
@zoo(walk=(.5,8,True),idle=None)
def flyer(a,u):
    w,at,die,hu=phase(a,u); M=flyer.m=getattr(flyer,'m',None) or dict(b=mat('fb',(.26,.20,.34)),w=mat('fw',(.40,.16,.24)),mk=smask(mat('mk',(.95,.94,.88),.92),(1.,.2,.2),1.05)); fl=S_(u,1) if a=='walk' else (-.9 if at>.5 else S_(u,2)); fold=at*.75+die; y=.55-die*.35; o={}
    o['body']=(tube([V(0,y+.02,-.5),V(0,y+.06,-.2),V(0,y+.1,.05),V(0,y+.06,.28)],[.02,.13,.17,.10],12),M['b']); o['tail']=(tube([V(0,y+.02,-.45),V(.03*S_(u),y-.06,-.7),V(.08*S_(u),y-.02,-.95)],[.05,.03,.002],7),M['b'])
    for s in(-1,1):
        sh=V(s*.12,y+.12,.06); el=sh+V(s*.5*(1-.4*fold),.34*fl+.12,-.02-.25*fold); ti=el+V(s*.62*(1-.6*fold),.42*fl-.05,-.18-.4*fold); o[f'arm{s}']=(tube([sh,el,ti],[.045,.032,.006],7),M['b']); P=[];F=[]; n=8
        for i in range(n+1):
            t=i/n; top=sh+(el-sh)*min(1,t*2) if t<.5 else el+(ti-el)*(t*2-1); dp=.48*(1-t)**.6+.03; sc=abs(math.sin(t*math.pi*3))*.09; P+=[top,top+V(0,-.02,-dp*.5+sc*.3),top+V(0,-.06*fl,-dp+sc)]
        for i in range(n):
            for q in(0,1): F.append([i*3+q,i*3+q+1,i*3+q+4,i*3+q+3])
        o[f'wing{s}']=((np.array(P),F),M['w'])
    for n,(P,F),mt in M['mk']: o['mk'+n]=((P@axis([1,0,0],14+30*at).T+V(0,y+.14-.1*at,.36),F),mt)
    for s in(-1,1): o[f'h{s}']=(tube([V(s*.05,y+.26,.3),V(s*.13,y+.42,.22),V(s*.12,y+.55,.10)],[.03,.02,.001],7),M['mk'][0][2])
    return o
def bull(a,u,col,glass=False):
    me=bull; k='g' if glass else 'b'; M=getattr(me,k,None)
    if M is None: M=dict(b=mat('bb',col),d=mat('bd',tuple(x*.55 for x in col)),h=mat('bh',(.95,.90,.80) if not glass else (.95,.99,1.)),e=flat('be',(1.,.3,.1) if not glass else (1.,.6,.2)),c=flat('bc',(1.,.62,.22)),i=IRON(2.)); setattr(me,k,M)
    w,at,die,hu=phase(a,u); g=u if a=='walk' else u*1. if a=='attack' else 0; amp=.22 if a=='walk' else .42 if a=='attack' else 0; run=a=='attack'; bob=.03*S_(g,2) if amp else .012*S_(u); pit=10*w+ (6*S_(g) if run else 0); y=1.02-.06*w-.62*die+bob; o={}; T=axis([1,0,0],pit)@axis([0,0,1],80*die); tr=lambda P:np.asarray(P)@T.T+V(0,y,-.12*w)
    sp=[(-.86,.02,.20,.24),(-.6,.06,.30,.36),(-.2,.05,.32,.38),(.25,.14,.37,.44),(.55,.20,.33,.42),(.8,.12,.22,.27)]
    o['body']=((lambda P,F:(tr(P),F))(*loft([np.array([V(math.cos(t)*rx,yy+math.sin(t)*ry,z) for t in np.linspace(0,2*math.pi,10 if glass else 17)[:-1]]) for z,yy,rx,ry in sp])),M['b']); hy=-.12*w-.16*(run)-.1*hu; hc=V(0,.10+hy,1.02)
    o['head']=((lambda P,F:(tr(P),F))(*tube([V(0,.16+hy,.72),V(0,.14+hy,.95),V(0,-.02+hy,1.2),V(0,-.10+hy,1.32)],[.20,.20,.145,.11],8 if glass else 13)),M['b']); o['nose']=((lambda P,F:(tr(P),F))(*ball(V(0,-.11+hy,1.33),(.10,.075,.05),10,6)),M['d'])
    for s in(-1,1):
        o[f'horn{s}']=((lambda P,F:(tr(P),F))(*tube([V(s*.14,.27+hy,.92),V(s*.36,.33+hy,.96),V(s*.46,.46+hy,1.14),V(s*.40,.60+hy,1.34)],[.065,.055,.038,.001],9)),M['h']); o[f'eye{s}']=((lambda P,F:(tr(P),F))(*ball(V(s*.155,.12+hy,1.08),(.03,.022,.035),8,5)),M['e']); o[f'ear{s}']=((lambda P,F:(tr(P),F))(*tube([V(s*.17,.2+hy,.86),V(s*.32,.14+hy,.80)],[.05,.005],6,.4)),M['d'])
        for q,(z,ph) in enumerate(((.5,0),(-.58,.5))):
            f=(ph+(.25 if s>0 else 0) if run else ph+(.5 if s>0 else 0)); sw=S_(g,1,f)*amp; lift=max(0,S_(g,1,f+.25))*amp*.55; hp=tr(V(s*.2,-.18,z)); ft=V(s*.21,.06+lift+(.35*die),z+sw-(.3*w if q==1 else 0)) if not die else tr(V(s*.25,-.8,z+.1)); kn=(hp+ft)/2+V(0,.03,(.10 if q==0 else -.12)+.3*lift)
            o[f'leg{s}{q}']=(tube([hp+V(0,.12,0),hp,kn,ft+V(0,.12,0),ft],[.17,.16,.09,.065,.075],9),M['b' if q==0 else 'd']); o[f'hoof{s}{q}']=(tube([ft+V(0,.05,0),ft+V(0,-.05,.02)],[.085,.10],9),M['i'] if not glass else M['h'])
    o['tail']=(tube([tr(V(0,.16,-.86)),tr(V(.05*S_(u),.1,-1.12)),tr(V(.12*S_(u),-.24,-1.2))],[.035,.025,.04],7),M['d'])
    if glass:
        g_=np.random.default_rng(4); L=[]
        for i in range(13): p=V(g_.uniform(-.26,.26),.30+g_.uniform(0,.16),g_.uniform(-.7,.55)); L.append(tube([p,p+V(p[0]*.5,g_.uniform(.14,.34),-.10)],[.07,.001],5))
        o['shard']=((lambda P,F:(tr(P),F))(*join(*L)),M['h']); o['heat']=((lambda P,F:(tr(P),F))(*join(*[tube([V(s*(.34+.02*i),.25-.12*i,.42-.2*i-.1*j) for i in range(4)],[.002,.016,.016,.002],5) for s in(-1,1) for j in range(3)])),M['c'])
    else:
        o['mane']=((lambda P,F:(tr(P),F))(*merge([lock(V(x,.52-.05*abs(x*4),z),nz(V(x*2,.4,-.9)),.28,.07,(0,-1,-.4),1.5) for z in(.3,.5,.7) for x in(-.2,-.07,.07,.2)])),M['d']); o['ring']=((lambda P,F:(tr(P),F))(*tube([V(math.sin(t)*.05,-.18+hy+math.cos(t)*.05,1.36) for t in np.linspace(0,2*math.pi,13)],.012,5)),M['i']); o['plate']=((lambda P,F:(tr(P),F))(*ball(V(0,.16+hy,1.06),(.17,.15,.12),14,6,10)),M['i'])
    return o
@zoo(attack=(.42,8,True),windup=(.9,5,False))
def charger(a,u): return bull(a,u,(.46,.30,.22))
@zoo(attack=(.42,8,True),windup=(.85,5,False))
def glassbull(a,u): return bull(a,u,(.55,.76,.90),True)
@zoo(attack=(.9,6,False),walk=(.5,10,True))
def leaper(a,u):
    f=leaper; M=f.m=getattr(f,'m',None) or dict(b=mat('lb',(.24,.18,.36)),d=mat('ld',(.15,.11,.24)),g=flat('lg',(.72,.3,1.)),mk=smask(mat('mk',(.95,.93,.98),.92),(.75,.3,1.),1.1))
    w=smooth(u) if a=='windup' else 0; air=1 if a=='attack' else 0; die=u if a=='die' else 0; hu=1-u*.5 if a=='hurt' else 0; g=u if a=='walk' else 0; amp=.34 if a=='walk' else 0; y=.66-.24*w-.42*die+.05*S_(g,2)*(amp>0)+.06*air+.01*S_(u); T=axis([1,0,0],12*w-18*air*(1-1.6*u)+14*hu)@axis([0,0,1],75*die); tr=lambda P:np.asarray(P)@T.T+V(0,y,-.1*w); A=lambda m:(tr(m[0]),m[1]); o={}
    o['body']=(A(tube([V(0,0,-.55),V(0,.06,-.3),V(0,.04,0),V(0,.10,.3),V(0,.16,.5)],[.11,.17,.155,.20,.12],13)),M['b']); o['tail']=(A(tube([V(0,.02,-.5),V(.05*S_(u),.12,-.8),V(.12*S_(u,1,.1),.30,-1.05),V(.16*S_(u,1,.2),.34,-1.3)],[.07,.05,.032,.001],8)),M['b'])
    o['sp']=(A(join(*[tube([V(0,.18+.04*(i>2),z),V(0,.34+.05*(i>2),z-.10)],[.045,.001],6) for i,z in enumerate((-.38,-.2,0,.2,.36))])),M['g'])
    for n,(P,F),mt in M['mk']: o['mk'+n]=((tr(P@axis([1,0,0],8).T+V(0,.22,.60)),F),mt)
    o['neck']=(A(tube([V(0,.12,.4),V(0,.2,.56)],[.12,.11],10)),M['d'])
    for s in(-1,1):
        o[f'h{s}']=(A(tube([V(s*.05,.33,.55),V(s*.12,.52,.42),V(s*.13,.66,.2),V(s*.10,.72,.0)],[.032,.026,.016,.001],7)),M['mk'][0][2])
        for q,(z,ph) in enumerate(((.34,0),(-.42,.5))):
            fz=ph+.12*(s>0); sw=S_(g,1,fz)*amp; lift=max(0,S_(g,1,fz+.25))*amp*.6; hp=tr(V(s*.14,-.02,z)); ft=V(s*.17,.03+lift,z+sw+(.05 if q==0 else 0)) if not(air or die) else tr(V(s*.2,-.28-.15*(q==0),z+(.42 if q==0 else -.45)*(1-die))); kn=(hp+ft)/2+V(s*.03,.07,(-.12 if q==0 else .16)*(1-.6*air)); o[f'l{s}{q}']=(tube([hp,(hp+kn)/2,kn,ft+V(0,.03,0),ft+V(0,-.0,.12)],[.11,.09,.05,.038,.03],8),M['b' if s<0 else 'd']); o[f'c{s}{q}']=(join(*[tube([ft+V(x,0,.08),ft+V(x*1.4,-.01,.2)],[.018,.001],5) for x in(-.03,0,.03)]),M['mk'][0][2])
    return o
@zoo(walk=None,windup=(.6,4,False),attack=(.5,4,True),hurt=(.3,1,False),die=None)
def wisp(a,u):
    f=wisp; M=f.m=getattr(f,'m',None) or dict(a=flat('wa',(.38,.16,.75)),b=flat('wb',(.66,.42,1.)),c=flat('wc',(.88,.76,1.)),mk=smask(mat('mk',(.97,.95,1.),.94),(.3,.1,.6),.95,'round')); k=1+.15*(a=='windup')*u+.04*S_(u); o={}; y=.42
    for i,(n,r,L) in enumerate((('a',.30,.62),('b',.235,.46),('c',.17,.30))): o[n]=(merge([lock(V(math.sin(t)*r*.35,y+math.cos(t)*r*.3,-.06),nz(V(math.sin(t)*.9,math.cos(t)*.9+.25,-.5)),(L+.07*S_(u,1,j*.37))*k,r*.62,(0,1.,-.5),1.6) for j,t in enumerate(np.linspace(0,2*math.pi,8)[:-1])]+[lock(V(0,y-r,0),V(0,1,0),2*r,r*1.05,(0,1,0),.1)]),M[n])
    for n,(P,F),mt in M['mk']: o['mk'+n]=((P*V(1,.86,1)+V(0,y+.02,.2),F),mt)
    return o
@zoo(walk=(.6,10,True))
def brood(a,u,k=1.):
    f=brood; M=f.m=getattr(f,'m',None) or dict(b=mat('rb',(.42,.16,.50)),d=mat('rd',(.30,.10,.38)),p=mat('rp',(.92,.38,.68)),t=mat('rt',(.95,.88,.95)),m=flat('rm',(.03,0,.03)),e=flat('re',(1.,.85,.95)),g=flat('rg',(1.,.3,.7)),pp=flat('rpp',(.05,.0,.05)))
    w,at,die,hu=phase(a,u); sq=1+.05*S_(u,1 if a!='walk' else 2)-.22*w+.14*at-.6*die; wd=1/math.sqrt(max(sq,.3)); o={}; B=lambda c,r,n=16,m=11:(ball(V(c[0]*wd,c[1]*sq,c[2]*wd+.12*at),(r*wd,r*sq,r*wd),n,m))
    o['b1']=(B((0,.56,0),.50),M['b']); o['b2']=(B((.05,.42,-.34),.36),M['d']); o['b3']=(B((0,.84,.16),.34),M['b'])
    o['bub']=(join(*[B((x,yy,z),r,9,6) for x,yy,z,r in((-.34,.7,-.2,.14),(-.42,.44,.05,.11),(-.28,.92,-.1,.10),(.3,.8,-.2,.13),(-.3,.3,-.35,.10))]),M['p'])
    op=.10+.12*max(w,at); mc=V(0,.60*sq,.46*wd+.12*at); o['mouth']=(ball(mc,(.25,op,.08),16,8),M['m']); o['teeth']=(join(*[tube([mc+V(x,s*op*math.sqrt(1-(x/.27)**2)*1.03,.05),mc+V(x,s*op*.25,.10)],[.034,.001],5) for s in(-1,1) for x in np.linspace(-.2,.2,6)]),M['t'])
    for i,(x,yy,z,r) in enumerate(((-.13,.97,.43,.095),(.10,1.02,.42,.075),(-.02,1.14,.30,.055),(-.31,.82,.30,.055))): c=V(x*wd,yy*sq,z*wd+.12*at); o[f'ew{i}']=(ball(c,r,10,7),M['e']); o[f'ei{i}']=(ball(c+V(-.25*r,0,.62*r),(r*.62,r*.66,r*.5),9,5),M['g']); o[f'ep{i}']=(ball(c+V(-.34*r,0,.95*r),(r*.25,r*.42,r*.3),7,5),M['pp'])
    for i,(x,z) in enumerate(((-.3,.3),(.3,.3),(-.38,-.1),(.38,-.1),(-.25,-.5),(.25,-.5))): sw=.12*S_(u,1,i*.37)*(a=='walk'); li=.08*max(0,S_(u,1,i*.37+.25))*(a=='walk'); o[f'l{i}']=(tube([V(x*.8,.3*sq,z*.8),V(x*1.25,.2+li,z+sw*.5),V(x*1.2,li+.02,z+sw+.05)],[.12,.085,.05],8),M['d'])
    return o
@zoo(walk=(.4,8,True))
def broodling(a,u): return brood(a,u)
@zoo(walk=None,windup=(.7,4,False),attack=(.8,6,True))
def grabber(a,u):
    f=grabber; M=f.m=getattr(f,'m',None) or dict(b=mat('gb',(.14,.34,.44)),d=mat('gd',(.09,.22,.31)),s=mat('gs',(.45,.85,.88)),e=mat('ge',(.90,.97,.90),.95),i=flat('gi',(.1,.62,.7)),p=flat('gp',(.0,.03,.05)),w=mat('gw',(.05,.12,.18))); w,at,die,hu=phase(a,u if a!='attack' else 0); k=1-.75*die; o={}; o['pud']=(lathe([(1.02,.0),(1.05+.03*S_(u),.015),(.8,.04),(0.,.06)],(0,0,0),30),M['w'])
    o['body']=(lathe([(.72,.02),(.60,.22*k),(.50,.5*k),(.52,.72*k),(.44,.92*k),(.22,1.05*k),(.0,1.08*k)],(0,0,0),22),M['b'])
    for i in range(9):
        t=i/9*2*math.pi+.2; r0=.36; b=V(math.sin(t)*r0,.9*k,math.cos(t)*r0); L=.62+.1*(i%3); q=[b+V(math.sin(t)*(.34*x+.14*x*S_(u,1,i*.21+x*.3)),k*L*math.sin(x*1.9)*(1+.35*w),math.cos(t)*.34*x+.1*x*S_(u,1,i*.17)) for x in np.linspace(0,1,7)]; o[f't{i}']=(tube(q,[.085,.078,.068,.056,.045,.036,.05],8),M['b' if i%2 else 'd']); o[f'tp{i}']=(ball(q[-1],.06,8,6),M['s'])
    c=V(-.12,.60*k,.44); o['ew']=(ball(c,(.22,.22*max(k,.2),.16),16,10),M['e']); o['ei']=(ball(c+V(-.03,0,.09),(.13,.135*max(k,.2),.10),14,8),M['i']); o['ep']=(ball(c+V(-.045,0,.155),(.045,.10*max(k,.2),.05),10,6),M['p'])
    o['suck']=(join(*[ball(V(math.sin(t)*r,y*k,math.cos(t)*r),.05,8,5) for y,r,t0 in((.16,.64,0),(.33,.58,.25)) for t in np.linspace(t0,t0+2*math.pi,11)[:-1]]),M['s']); return o
@zoo(idle=(.9,6,True),windup=None,attack=(.3,5,False),hurt=(.3,1,False),die=(.5,5,False),walk=None,dig=(.4,6,True))
def burrower(a,u):
    f=burrower; M=f.m=getattr(f,'m',None) or dict(b=mat('ub',(.74,.54,.29)),d=mat('ud',(.50,.35,.18)),g=mat('ug',(1.,.78,.40)),c=mat('uc',(.95,.90,.76)),e=flat('ue',(1.,.35,.12)),s=mat('us',(.80,.63,.38)),s2=mat('us2',(.70,.53,.31)),mk=smask(mat('mk',(.92,.84,.66),.92),(1.,.35,.1),1.15)); o={}
    if a=='dig':
        g=np.random.default_rng(3)
        for i in range(9): z=-.75+i*.18; h=.34*math.exp(-((z-.15)/.45)**2)+.06; P,F=rock((0,0,0),(.25,h,.2),i*3+1); o[f'r{i}']=((P+V(g.uniform(-.08,.08),.02*S_(u,1,i*.3),z),F),M['s' if i%2 else 's2'])
        for i in range(6): t=(u+i/6)%1; o[f'd{i}']=(ball(V(.3*math.sin(i*2.4),.3+.55*math.sin(t*math.pi),-.1-.7*t),.055*(1-t)+.01,7,5),M['s'])
        return o
    at=a=='attack'; die=u if a=='die' else 0; y=.50+(.0 if not at else .9*math.sin(u*math.pi))-.32*die; rear=(-50*(1-u) if at else 4*S_(u))-10*(a=='hurt'); T=axis([1,0,0],rear)@axis([0,0,1],150*die); tr=lambda P:np.asarray(P)@T.T+V(0,y,0); A=lambda m:(tr(m[0]),m[1])
    o['belly']=(A(tube([V(0,-.05,-.7),V(0,-.02,-.3),V(0,0,.15),V(0,.05,.5)],[.12,.27,.30,.20],13)),M['d'])
    for i in range(6): z=-.66+i*.22; r=[.20,.29,.35,.37,.34,.27][i]; P,F=ball((0,0,0),(r,r*1.0,.20),18,6,-8); o[f'pl{i}']=(A((P@axis([1,0,0],-24).T+V(0,.02,z),F)),M['b' if i%2 else 'g'] if i%2 else M['b']); o[f'sp{i}']=(A(tube([V(0,r-.02,z-.02),V(0,r+.14,z-.16)],[.05,.001],6)),M['c'])
    for n,(P,F),mt in M['mk']: o['mk'+n]=((tr(P@axis([1,0,0],10).T+V(0,.10,.72)),F),mt)
    o['hd']=(A(ball(V(0,.08,.58),(.19,.21,.17),14,9)),M['b'])
    for s in(-1,1):
        h=V(s*.34,-.18+.1*S_(u,1,.5*(s>0)),.72); o[f'a{s}']=(A(tube([V(s*.24,-.0,.3),V(s*.42,-.02,.5),h],[.10,.09,.10],9)),M['b']); o[f'cl{s}']=(A(join(*[tube([h+V(x,0,.04),h+V(x*1.6,.04,.2),h+V(x*1.8,-.08,.36)],[.036,.03,.001],6) for x in(-.07,0,.07)])),M['c'])
        for q,z in enumerate((-.1,-.45)): o[f'l{s}{q}']=(A(tube([V(s*.22,-.1,z),V(s*.38,-.22,z-.04),V(s*.38,-.47,z+.02)],[.09,.07,.05],8)),M['d'])
    return o
@zoo(idle=(2.,6,True),walk=None,windup=(1.2,4,False),attack=(.25,2,False),hurt=(.3,1,False),die=(.6,5,False))
def turret(a,u):
    """stand and ring; the glass turns in the game"""
    f=turret; M=f.m=getattr(f,'m',None) or dict(b=mat('tb',(.66,.48,.22)),g=mat('tg',(1.,.84,.38)),m=mat('tm',(.70,.90,.98)),h=flat('th',(.95,1.,1.)),d=mat('td',(.40,.28,.16)),s=flat('ts',(1.,.72,.2))); w,at,die,hu=phase(a,u); y=1.5; R=axis([0,0,1],12*hu+95*die*die)@axis([0,1,0],-28); B=V(0,0,0); tr=lambda P:(np.asarray(P)-V(0,.0,0))@axis([0,0,1],85*die*die).T; A=lambda m:(tr(m[0]),m[1]); o={}
    for i in range(3): t=i/3*2*math.pi+.5; o[f'leg{i}']=(A(tube([V(0,.95,0),V(math.sin(t)*.26,.5,math.cos(t)*.26),V(math.sin(t)*.52,.02,math.cos(t)*.52)],[.055,.045,.06],8)),M['d'])
    o['col']=(A(lathe([(.10,.85),(.13,.92),(.06,1.0),(.05,1.06),(.09,1.10)],(0,0,0),14)),M['g']); q=lambda P:np.asarray(P)@axis([0,1,0],-28).T+V(0,y,0); ar=u*30 if a=='idle' else 0
    o['fr']=(A((lambda P,F:(q(P),F))(*tube([V(math.sin(t)*.44,math.cos(t)*.44,0) for t in np.linspace(0,2*math.pi,37)],.055,9))),M['b']); o['teeth']=(A((lambda P,F:(q(P),F))(*join(*[tube([V(math.sin(t)*.47,math.cos(t)*.47,0),V(math.sin(t)*.70,math.cos(t)*.70,0)],[.085,.001],5,.5,up=V(0,0,1)) for t in np.radians(np.arange(0,360,36)+ar)]))),M['g']); o['glass']=(A((lambda P,F:(q(P),F))(*ball((0,0,0),(.41,.41,.07),26,8))),M['m'])
    o['hl']=(A((lambda P,F:(q(P),F))(*join(*[tube([V(-.26+d,.06,.085),V(-.06+d,.27,.085)],[.03-.01*i,.02],5,.3,up=V(0,0,1)) for i,d in enumerate((0,.1))]))),M['h']); k=.07+.10*w+.2*at; o['core']=(A((lambda P,F:(q(P),F))(*ball((0,0,.06),(k,k,.05),14,7))),M['s']); return o
@zoo(idle=(1.6,6,True),walk=None,windup=None,attack=None,hurt=None,die=None)
def sunorb(a,u):
    f=sunorb; M=f.m=getattr(f,'m',None) or dict(a=mat('oa',(1.,.70,.20)),b=flat('ob',(1.,.90,.5)),r=flat('or',(1.,.62,.15)),g=mat('og',(.95,.78,.35))); y=.47; o={}; o['c']=(ball((0,y,0),.25,20,12),M['a']); o['ray']=(join(*[tube([V(math.sin(t)*.27,y+math.cos(t)*.27,0),V(math.sin(t)*(.46+.05*S_(u,1,i*.3)),y+math.cos(t)*(.46+.05*S_(u,1,i*.3)),0)],[.06,.001],4,.5,up=V(0,0,1)) for i,t in enumerate(np.linspace(0,2*math.pi,13)[:-1]+u*.5)]),M['r'])
    o['core']=(ball((-.13,y+.03,.18),(.10,.11,.06),12,7),M['b']); o['ring']=(tube([V(math.sin(t)*.33,y+.10*math.sin(t+u*6.28),math.cos(t)*.33) for t in np.linspace(0,2*math.pi,33)],.016,6),M['g']); return o
@zoo(idle=None,walk=(.8,6,True),windup=(.4,3,False),attack=(.5,4,True),hurt=(.3,1,False),die=None)
def shard(a,u):
    f=shard; M=f.m=getattr(f,'m',None) or dict(mk=smask(mat('mk',(.95,.94,.90),.92),(.95,.12,.28),2.0),b=mat('sb',(.90,.89,.84)),d=mat('sd',(.28,.10,.28)))
    R=axis([0,0,1],{'walk':9*S_(u),'windup':-25*u,'attack':360*u,'hurt':20}[a])@axis([0,1,0],-20); o={}; c=V(0,.42,0)
    for n,(P,F),mt in M['mk']:
        P=P.copy(); cut=-.02+.35*P[:,1]; P[:,0]=np.where(P[:,0]>cut+.10,cut+.10+.1*np.sin(P[:,1]*40)*.3,P[:,0]); o['mk'+n]=(((P+V(.05,.05,-.1))@R.T+c,F),mt)
    for i in range(4): t=u*6.28+i*1.57; p=c+V(.1,.34*math.sin(t),.38*math.cos(t)); P,F=rock((0,0,0),(.05,.09,.03),i+5,6,4); o[f's{i}']=((P@axis([1,1,0],t*57).T+p,F),M['b'])
    return o
# ------------------------------------------------------------------ bosses; drawn at 1.9 m, the game scales them
def bigmask(M,o,c,s,gl,parts,R=np.eye(3)):
    for n,(P,F),mt in parts: o['mk'+n]=((P*s@R.T+c,F),mt)
@zoo(walk=None,idle=(2.,8,True),windup=(.5,4,False),attack=(.6,6,False),hurt=None)
def boss_mask(a,u):
    f=boss_mask; M=f.m=getattr(f,'m',None) or dict(mk=smask(mat('mk',(.95,.94,.90),.92),(.95,.12,.28),4.6),b=mat('bb',(.92,.91,.86)),c=flat('bc',(.10,.02,.2)),h=flat('bh',(.55,.3,1.)),l=flat('bl',(.86,.78,1.)),hr=mat('hr',(.30,.14,.40))); w,at,die,hu=phase(a,u); o={}; c=V(0,1.05+.05*S_(u)*(a=='idle')-.5*die,-.25); R=axis([1,0,0],-14*w+18*at+50*die)@axis([0,1,0],-16)
    for n,(P,F),mt in M['mk']: o['mk'+n]=(((P+V(0,.08,0))@R.T+c,F),mt)
    for s in(-1,1): o[f'horn{s}']=(((lambda P,F:(P@R.T+c,F))(*tube([V(s*.25,.52,.0),V(s*.45,.80,-.1),V(s*.48,1.06,-.28),V(s*.36,1.25,-.5)],[.10,.075,.045,.001],10))),M['b'])
    o['mane']=(((lambda P,F:(P@R.T+c,F))(*merge([lock(V(math.sin(t)*.36,math.cos(t)*.52+.08,-.22),nz(V(math.sin(t),math.cos(t)*.6+.2,-.7)),.75+.1*S_(u,1,i*.3),.10,(0,.5*S_(u,1,i*.2),-1),1.2,n=7) for i,t in enumerate(np.linspace(0,2*math.pi,15)[:-1])]))),M['hr'])
    o['crack']=(((lambda P,F:(P@R.T+c,F))(*tube([V(.02,.60,.02),V(-.05,.36,.13),V(.05,.16,.19),V(-.03,-.1,.16),V(.04,-.42,.0)],[.012,.016,.018,.014,.004],5))),M['c'])
    for s in(-1,1):
        h=c+V(s*(.72+.1*at),-.25+.06*S_(u,1,.3*s)+.45*w*(s<0)-.1*at,.35+.35*at); o[f'hand{s}']=(join(ball(h,(.11,.12,.10),10,7),*[tube([h+V(x,.06,.04),h+V(x*1.3,.14,.14),h+V(x*1.2,.06,.22)],[.032,.028,.012],6) for x in(-.07,-.02,.03,.08)]),M['h'])
    h=c+V(-.72-.1*at,-.25+.06*S_(u,1,-.3)+.45*w-.1*at,.35+.35*at); d=nz(V(-.15,1-.9*at-.1*w,.35+.9*at-.9*w)); o['blade']=(tube([h-d*.15,h,h+d*.1,h+d*.9,h+d*1.1],[.02,.03,.06,.045,.001],4,.3),M['l']); return o
@zoo(walk=None,idle=(2.,8,True),windup=(.5,4,False),attack=(.7,6,False),hurt=None)
def boss_throne(a,u):
    """the throne itself and the four masks (numbers 0..3 glow in the game)"""
    f=boss_throne; M=f.m=getattr(f,'m',None) or dict(s=mat('ts',(.27,.24,.36)),d=mat('td',(.19,.16,.27)),g=mat('tg',(.64,.45,1.)),r=flat('tr',(.6,.3,1.)),cols=[(.9,.2,.35),(.35,.7,1.),(1.,.78,.3),(.35,.9,.5)]); w,at,die,hu=phase(a,u); o={}; y=.16+.03*S_(u)*(a=='idle')+.10*w-.1*die; sh=.02*S_(u,4)*at; Y=V(sh,y,0)
    if 'mk' not in M: M['mk']=[smask(mat(f'mk{i}',(.95,.94,.92),.92),c,1.55,['war','sad','calm','round'][i]) for i,c in enumerate(M['cols'])]
    B=lambda n,lo,hi,mt: o.__setitem__(n,((lambda P,F:(P+Y,F))(*box(lo,hi)),M[mt])); B('seat',(-.48,.45,-.3),(.48,.62,.42),'s'); B('base',(-.55,.0,-.38),(.55,.14,.5),'d'); B('foot',(-.42,.14,-.28),(.42,.45,.34),'d'); B('back',(-.5,.62,-.36),(.5,1.75,-.20),'s')
    for s in(-1,1): B(f'arm{s}',(s*.52-.09,.62,-.22),(s*.52+.09,.92,.45),'d'); o[f'pil{s}']=((lambda P,F:(P+Y,F))(*tube([V(s*.52,.6,-.28),V(s*.53,1.6,-.28),V(s*.56,1.95,-.30),V(s*.50,2.3,-.34)],[.085,.08,.06,.001],6)),M['g'])
    o['spk']=((lambda P,F:(P+Y,F))(*join(*[tube([V(x,1.7,-.28),V(x*1.15,2.0+.22*(1-abs(x)*2),-.30)],[.08,.001],5) for x in(-.3,-.1,.1,.3)])),M['g']); o['rift']=((lambda P,F:(P+Y,F))(*tube([V(0,1.72,-.18),V(-.05,1.45,-.18),V(.05,1.15,-.18),V(-.02,.7,-.18)],[.01,.03,.03,.01],5)),M['r'])
    for i,(x,yy) in enumerate(((-.27,1.5),(.27,1.5),(-.27,1.02),(.27,1.02))):
        for n,(P,F),mt in M['mk'][i]: o[f'm{i}{n}']=((P+V(x,yy+.03*S_(u,1,i*.25)+die*-.6,-.02+.10*w)+Y,F),mt)
    for s in(-1,1): h=V(s*(.85+.1*at),1.0+.5*w+.05*S_(u,1,s*.2),.35+.45*at); o[f'hand{s}']=((join(ball(h,(.10,.11,.09),9,6),*[tube([h+V(q,.05,.04),h+V(q*1.3,.14,.14),h+V(q*1.2,.05,.24)],[.03,.027,.006],6) for q in(-.06,0,.06)])[0]+Y,join(ball(h,(.10,.11,.09),9,6),*[tube([h+V(q,.05,.04),h+V(q*1.3,.14,.14),h+V(q*1.2,.05,.24)],[.03,.027,.006],6) for q in(-.06,0,.06)])[1]),M['d'])
    return o
@zoo(walk=(.5,8,True),hurt=None)
def boss_blades(a,u):
    f=boss_blades; M=f.m=getattr(f,'m',None) or dict(s=STEEL(),d=plain('bd',(.28,.30,.38),(.40,.42,.5)),v=mat('bv',(.14,.08,.24)),e=flat('be',(1,1,1)),r=flat('br',(.6,.35,1.)),g=mat('bg',(.5,.36,.2))); w,at,die,hu=phase(a,u); o={}; c=V(0,1.0+.03*S_(u,2)-.55*die,0)
    o['core']=(ball(c,.25,18,11),M['v']); o['eye']=(ball(c+V(-.1,.03,.2),(.085,.05,.05),10,6),M['e']); o['ring']=(tube([c+V(math.sin(t)*.30,math.cos(t)*.30,.0) for t in np.linspace(0,2*math.pi,29)],.018,6),M['r'])
    def sw(b,d,L,wd): d=nz(d); return tube([b,b+d*.12,b+d*.16,b+d*L*.9,b+d*L],[.022,.022,wd,wd*.8,.001],4,.28)
    g=np.random.default_rng(6)
    for i in range(15):
        t=i/15*2*math.pi+ (u*2*math.pi/1 if a=='attack' else .12*S_(u,1,i*.13)); d=V(.5*math.sin(i*2.4),math.cos(t)+.25,math.sin(t)*(.9+.3*at)); d=d-V(0,0,.9*w); L=(.62+.25*(i%3)*.6)*(1+.15*at); o[f's{i}']=(sw(c+nz(d)*.2+V(0,-.6*die*(i%2),0),d,L,.055),M['s' if i%2 else 'd'])
    for i in range(6):
        x=(-.26 if i%2 else .26); z=(i//2-1)*.34; li=max(0,S_(u,1,i*.37))*.16*(a=='walk'); o[f'l{i}']=(sw(c+V(x*.6,-.1,z*.5),V(x*.9,-1.0+li-(c[1]-1.0),z*1.3),1.06-li,.05),M['d' if i%2 else 's'])
    return o
@zoo(walk=None,idle=(1.6,8,True),hurt=None)
def boss_flood(a,u):
    f=boss_flood; M=f.m=getattr(f,'m',None) or dict(b=mat('fb',(.12,.13,.30)),d=mat('fd',(.07,.07,.20)),f=mat('ff',(.62,.55,.98)),e=flat('fe',(1,1,1)),p=flat('fp',(.02,.0,.05)),t=mat('ft',(.9,.88,1.))); w,at,die,hu=phase(a,u); k=1+.18*w-.8*die; o={}; lean=.55+.5*at-.35*w; n=16; m=13; P=[];F=[]
    for i in range(m+1):
        t=i/m; yy=1.72*k*t; r=.62*(1-t*.55)*(1+.07*math.sin(t*9-u*6.28)); z=lean*t**2.2; 
        for q in range(n): x=q/n*2*math.pi; P.append(V(math.cos(x)*r*(1+.05*math.sin(3*x+u*6.28)),yy,z+math.sin(x)*r*.8))
    for i in range(m):
        for q in range(n): F.append([i*n+q,i*n+(q+1)%n,(i+1)*n+(q+1)%n,(i+1)*n+q][::-1])
    F.append([m*n+q for q in range(n)][::-1]); P=np.array(P); o['body']=((P,F),M['b']); top=V(0,1.68*k,lean)
    o['crest']=(merge([lock(top+V(x,.0,-.15),nz(V(x*.6,.75,.45)),.52*(1+.2*S_(u,1,i*.2)),.13,(0,-.9,1.2),2.6) for i,x in enumerate(np.linspace(-.26,.26,6))]),M['f']); o['foam']=(join(*[ball(V(math.sin(t)*.7,.07,math.cos(t)*.56),.13+.03*S_(u,1,i*.3),9,6) for i,t in enumerate(np.linspace(0,2*math.pi,15)[:-1])]),M['f'])
    g=np.random.default_rng(2)
    for i in range(8): t=.25+.085*i; x=-.28+.5*((i*.38)%1); r=.62*(1-t*.55); z=lean*t**2.2+math.sqrt(max(.05,1-(x/r)**2))*r*.8; s=.05+.035*(i%3); c=V(x-.1,1.72*k*t,z+.0); o[f'e{i}']=(ball(c,(s,s*(.3 if (i+int(u*8))%7==0 else 1.),s),9,7),M['e']); o[f'p{i}']=(ball(c+V(-.2*s,0,.72*s),(s*.4,s*.5,s*.4),7,5),M['p'])
    mc=V(-.05,1.05*k,lean*.4+.50); o['mo']=(ball(mc,(.24,.07+.13*max(w,at),.10),14,7),M['p']); o['te']=(join(*[tube([mc+V(x,q*(.06+.12*max(w,at)),.06),mc+V(x,q*.01,.10)],[.035,.001],5) for q in(-1,1) for x in(-.16,-.08,0,.08,.16)]),M['t'])
    for s in(-1,1): o[f'a{s}']=(tube([V(s*.35,1.0*k,.1),V(s*.8,1.15*k+.3*w+.06*S_(u,1,s*.2),.25),V(s*.95,1.2*k+.6*w-.3*at,.6+.4*at),V(s*.85,1.0*k+.6*w-.4*at,.9+.5*at)],[.17,.12,.09,.13],10),M['d'])
    return o
@zoo(walk=None,idle=(2.,8,True),windup=(.5,3,False),attack=None,hurt=None,die=None)
def boss_sun(a,u,core=False):
    f=boss_sun; M=getattr(f,'m'+str(core),None)
    if M is None: M=dict(b=mat('nb',(.11,.05,.13)),r=flat('nr',(1.,.60,.16) if not core else (.55,.34,1.)),c=flat('nc',(1.,.86,.45) if not core else (.82,.7,1.)),s=mat('ns',(.30,.12,.34)),e=flat('ne',(1.,.95,.8)),p=flat('np',(.02,.0,.03)),k=mat('nk',(.66,.46,1.))); setattr(f,'m'+str(core),M)
    w,at,die,hu=phase(a,u); o={}; c=V(0,1.15,0); q=1+.2*w
    for n,N,r0,r1,wd,sp,mt in(('r1',12,.60,1.05,.15,.5,'r'),('r2',12,.58,.86,.10,-.5,'c')): o[n]=(join(*[tube([c+V(math.sin(t)*r0,math.cos(t)*r0,-.1),c+V(math.sin(t+.16)*(r0+r1)*.5*q,math.cos(t+.16)*(r0+r1)*.5*q,-.1),c+V(math.sin(t+.05)*(r1+.07*S_(u,1,i*.3))*q,math.cos(t+.05)*(r1+.07*S_(u,1,i*.3))*q,-.1)],[wd,wd*.7,.001],5,.35,up=V(0,0,1)) for i,t in enumerate(np.linspace(0,2*math.pi,N+1)[:-1]+u*2*math.pi/N*sp*2+(0 if mt=='r' else .26))]),M[mt])
    o['rim']=(ball(c+V(0,0,-.08),(.66,.66,.1),34,8),M['c']); o['b']=(ball(c,.60,30,18),M['b'])
    for i in range(3): o[f'sw{i}']=(tube([c+R_ for R_ in [V(math.cos(t)*.61*math.cos(.5-i*.5),.61*math.sin(.5-i*.5),math.sin(t)*.61*math.cos(.5-i*.5)) for t in np.linspace(-1+u*6.28+i*2,1.3+u*6.28+i*2,13)]],[.004]+[.022]*11+[.004],5),M['s'])
    ec=c+V(-.2,.06,.50); o['ew']=(ball(ec,(.20,.10+.05*w,.13),14,8),M['e']); o['ep']=(ball(ec+V(-.02,0,.10),(.05,.11+.04*w,.06),9,7),M['p'])
    if core: o['crown']=(join(*[tube([c+V(math.sin(t)*.42,.42,math.cos(t)*.42),c+V(math.sin(t)*.5,.85+.14*(i%2),math.cos(t)*.5)],[.085,.001],5) for i,t in enumerate(np.linspace(0,2*math.pi,8)[:-1])]),M['k'])
    return o
@zoo(walk=None,idle=(2.,8,True),windup=(.5,3,False),attack=None,hurt=None,die=None)
def boss_core(a,u): return boss_sun(a,u,True)
@zoo(walk=None,idle=(2.2,10,True),windup=(.7,5,False),attack=(.8,7,False),hurt=None)
def boss_kraken(a,u):
    f=boss_kraken; M=f.m=getattr(f,'m',None) or dict(b=mat('kb',(.30,.40,.58)),d=mat('kd',(.20,.28,.44)),s=mat('ks',(.72,.80,.88)),e=flat('ke',(1.,.80,.3)),p=flat('kp',(.02,.02,.05)),sp=mat('kp2',(.44,.55,.72))); w,at,die,hu=phase(a,u); o={}; y=.10*w-.8*die+.03*S_(u); A=V(0,y,0)
    pr=[(.50,.25),(.44,.45),(.40,.62),(.50,.85),(.60,1.12),(.58,1.4),(.46,1.68),(.26,1.88),(.0,1.97)]; P,F=lathe(pr,(0,0,0),24); t=np.clip((P[:,1]-.6)/1.4,0,1); P=P.copy(); P[:,2]+=-.35*t**2; P*=V(.95,1,1.05); o['head']=((P+A,F),M['b'])
    g=np.random.default_rng(5); o['spots']=(join(*[ball(V(-.50*math.cos(q)*.95,1.0+.75*v,.52*math.sin(q)-.35*(v*.75)**2),(.05,.06,.05),8,5) for q,v in((.2,.1),(.5,.5),(.0,.35),(.9,.6),(-.3,.55),(.6,.8))]),M['sp']); o['spots']=((o['spots'][0][0]+A,o['spots'][0][1]),o['spots'][1])
    for s in(-1,1): c=V(s*.34,.72,.34)+A; o[f'ew{s}']=(ball(c,(.15,.14,.12),14,9),M['e']); o[f'ep{s}']=(ball(c+V(-.03 if s<0 else .03,0,.08),(.11,.035,.07),10,6),M['p']); o[f'el{s}']=(tube([c+V(-s*.17,.02,.07),c+V(0,.14,.08),c+V(s*.16,.13,0)],[.03,.05,.02],7),M['d'])
    for i in range(8):
        s=-1 if i%2 else 1; q=(i//2)/3; a0=s*(.5+q*1.9); d=V(math.sin(a0),0,math.cos(a0)); pts=[];n=11; lift=(1.1*w+.5*at) if q<.4 else .1*w; ex=(.5*at if q<.4 else 0)
        for j in range(n): t=j/(n-1); pts.append(d*(.30+(1.15+.2*(i%3)+ex)*t)+V(.07*t*S_(u,1,t*1.2+i*.3),.42*(1-t)**1.5+.10+lift*math.sin(t*2.3)+.16*t*t*(1+S_(u,1,i*.27)),.06*t*S_(u,1,t+i*.2))+A*(1-t))
        o[f't{i}']=(tube(pts,[.17*(1-j/(n-1))**.8+.018 for j in range(n)],10),M['b' if i%3 else 'd']); o[f's{i}']=(join(*[ball(p+V(-.03,-.02,.03)+(pts[j+1]-pts[j])*.3+V(0,-.10*(1-j/n),.10*(1-j/n)),.045*(1-j/n)+.008,7,5) for j,p in enumerate(pts[1:-1])]),M['s'])
    return o
@zoo(walk=None,idle=(.5,8,True),windup=(.4,4,True),attack=(.4,6,True),hurt=None)
def boss_moth(a,u):
    f=boss_moth; M=f.m=getattr(f,'m',None) or dict(b=mat('mb',(.42,.35,.48)),w=mat('mw',(.34,.27,.40)),w2=mat('mw2',(.56,.44,.48)),d=mat('md',(.86,.74,.56)),g=flat('mg',(1.,.85,.4)),e=flat('me',(1.,.3,.15)),p=flat('mp',(.05,.02,.06))); die=u if a=='die' else 0; fl=S_(u)*(1-die)*(1 if a!='attack' else .5); y=1.05-.7*die; o={}; tl=axis([1,0,0],-52+(25 if a=='attack' else 0)+40*die); tr=lambda P:np.asarray(P)@tl.T+V(0,y,0); A=lambda m:(tr(m[0]),m[1])
    o['th']=(A(ball((0,0,.05),(.17,.17,.20),14,9)),M['b']); o['fur']=(A(merge([lock(V(math.sin(t)*.12,math.cos(t)*.12,.2),nz(V(math.sin(t),math.cos(t),.25)),.17,.05,(0,-.5,-.5),.8) for t in np.linspace(0,2*math.pi,14)[:-1]])),M['d']); o['ab']=(A(tube([V(0,-.02,-.1),V(0,-.05,-.35),V(0,-.10,-.65),V(0,-.16,-.9)],[.14,.17,.13,.02],12)),M['b']); o['gl']=(A(join(*[tube([V(math.cos(t)*r,-.05-.03*i+math.sin(t)*r,-.26-.18*i) for t in np.linspace(0,2*math.pi,17)],.03,6) for i,r in enumerate((.16,.155,.11))])),M['g']); o['hd']=(A(ball((0,.05,.34),(.12,.12,.11),12,8)),M['b'])
    for s in(-1,1):
        o[f'ey{s}']=(A(ball((s*.085,.07,.38),(.055,.065,.06),9,7)),M['e']); o[f'an{s}']=(A(tube([V(s*.05,.14,.40),V(s*.16,.36,.52),V(s*.32,.46,.50)],[.02,.03,.001],6)),M['d'])
        for q,(a0,a1,L,mt) in enumerate(((-.15,.95,1.25,'w'),(-1.15,-.2,.85,'w2'))):
            P=[];F=[]; N=9;K=6; an=math.radians(34*fl+8)
            for i in range(K+1):
                for j in range(N+1):
                    t=a0+(a1-a0)*j/N; r=L*(i/K)*(.80+.20*math.sin(j/N*math.pi)+.03*math.sin(j*3)); x=math.cos(t)*r; z=math.sin(t)*r; P.append(V(s*(.10+x*math.cos(an)),x*math.sin(an)+.03,z*.9))
            for i in range(K):
                for j in range(N): F.append([i*(N+1)+j,i*(N+1)+j+1,(i+1)*(N+1)+j+1,(i+1)*(N+1)+j])
            o[f'w{s}{q}']=(A((np.array(P),F)),M[mt]); pt=lambda r,t,l:tr(V(s*(.10+math.cos(t)*r*math.cos(an)),math.cos(t)*r*math.sin(an)+.03+l,math.sin(t)*r*.9)); tm=(a0+a1)/2
            for z_,(rr,mt2) in enumerate(((.17*L,'d'),(.11*L,'p'),(.05*L,'g'))):
                c=[pt(L*.62+rr*math.cos(x),tm+rr*math.sin(x)/(L*.62),.012*(z_+1)) for x in np.linspace(0,2*math.pi,17)[:-1]]; o[f'sp{s}{q}{z_}']=((np.array(c),[list(range(16))]),M[mt2])
            o[f'vein{s}{q}']=(join(*[tube([pt(.1,a0+(a1-a0)*j/4,.008),pt(L*.5,a0+(a1-a0)*j/4,.01),pt(L*.95,a0+(a1-a0)*j/4,.008)],[.014,.01,.004],5) for j in range(5)]),M['b'])
    return o
@zoo(idle=(3.,8,True),walk=(.4,6,True),windup=None,attack=None,hurt=None,die=None)
def owl(a,u):
    """Mira; idle sits, walk flies"""
    f=owl; M=f.m=getattr(f,'m',None) or dict(b=mat('ob',(.72,.66,.60)),w=mat('ow',(.55,.47,.42)),f=mat('of',(.96,.94,.90)),e=flat('oe',(1.,.72,.18)),p=flat('op',(.03,.02,.02)),k=mat('ok',(.90,.66,.28)),d=mat('od',(.36,.29,.27))); fly=a=='walk'; o={}; bl=u>.85 and not fly; T=axis([1,0,0],55 if fly else 4); tr=lambda P:np.asarray(P)@T.T+V(0,.62,0); A=lambda m:(tr(m[0]),m[1])
    o['body']=(A(lathe([(.0,-.42),(.16,-.36),(.29,-.15),(.31,.05),(.25,.25),(.18,.35),(.0,.4)],(0,0,0),18)),M['b']); o['belly']=(A(ball((0,-.06,.10),(.22,.30,.22),14,9)),M['f']); hr=axis([0,1,0],-34+14*S_(u))@axis([1,0,0],-40 if fly else 0); hc=V(0,.46,.03); H=lambda m:(tr(m[0]@hr.T+hc),m[1]); o['head']=(H(ball((0,0,0),(.25,.22,.22),18,11)),M['b'])
    for s in(-1,1):
        o[f'disc{s}']=(H(ball((s*.095,.01,.155),(.115,.135,.07),16,8)),M['f']); o[f'ew{s}']=(H(ball((s*.09,.02,.205),(.065,.065*(.15 if bl else 1),.045),14,8)),M['e']); o[f'ep{s}']=(H(ball((s*.085,.02,.240),(.033,.036*(.1 if bl else 1),.025),9,6)),M['p']); o[f'tu{s}']=(H(tube([V(s*.12,.15,.08),V(s*.2,.31,.03)],[.06,.001],6)),M['w']); o[f'ft{s}']=(A(join(*[tube([V(s*.1+x,-.38,.06),V(s*.1+x*1.5,-.47,.16)],[.025,.012],6) for x in(-.04,0,.04)])),M['k'])
        an=S_(u)*40 if fly else 0
        if fly: R=axis([0,0,1],s*an); L=[lock(V(s*.18,.1,.0)+R@V(s*.11*i,0,0)*1.,R@nz(V(s*(.25+.09*i),0,-1+.08*i)),.5+.03*i,.085,(0,0,-1),.3,n=6,thick=.15,side=V(1,0,0)) for i in range(9)]
        else: L=[lock(V(s*.27,.16-.06*i,.04-.02*i),nz(V(s*.12,-1,-.3)),.42-.02*i,.085,(-s*.2,-1,-.2),.5,n=6,thick=.25,side=V(0,0,1)) for i in range(5)]
        o[f'wing{s}']=(A(merge(L)),M['w'])
    o['bk']=(H(tube([V(0,-.02,.20),V(0,-.06,.27),V(0,-.13,.25)],[.035,.028,.001],7)),M['k']); o['tail']=(A(merge([lock(V(x,-.3,-.12),nz(V(x*2,-.8,-.7)),.32,.06,(0,-1,-.3),.4,n=5,thick=.2,side=V(1,0,0)) for x in(-.09,-.03,.03,.09)])),M['w']); return o
YAWS=dict(boss_sun=12,boss_core=12,boss_throne=32,boss_mask=46,boss_moth=34,sunorb=20,boss_blades=40)
def make(name,outd,only=None,pxm=120,thin=1):
    sc=bl.reset(6,10,10); view(sc,0,W_,0,(H_/2-BASE)/math.cos(PI8)); f,an=ZOO[name]; ob={}; out=f'{outd}/{name}'; os.makedirs(out,exist_ok=True); t0=time.time(); k=0; toon.setup(sc,int(W_*pxm),int(H_*pxm))
    for a,(dur,N,loop) in an.items():
        if only and a not in only: continue
        for i in range(0,N,thin):
            o=f(a,i/N if loop else i/max(N-1,1)); new=False
            for n,((P,F),mt) in o.items():
                key=f'{n}_{len(P)}_{len(F)}'
                if key not in ob: x=bl.mesh(key,np.asarray(P),F,None,mt); x.rotation_euler[2]=math.radians(YAWS.get(name,62)); ob[key]=x; new=True; x.data.polygons.foreach_set('use_smooth',[name not in('glassbull','boss_throne')]*len(F))
                else: bl.setP(ob[key],np.asarray(P))
            live={f'{n}_{len(P)}_{len(F)}' for n,((P,F),_) in o.items()}
            for q,x in ob.items(): x.hide_render=q not in live
            if new: toon.flatten()
            toon.render(f'{out}/{a}_{i:02d}.png'); k+=1
    print('DONE',name,k,round(time.time()-t0),flush=True)
if __name__=='__main__':
    a=[x for x in sys.argv[1:] if x[0]!='-']; opt=dict(x[2:].split('=') if '=' in x else (x[2:],'1') for x in sys.argv[1:] if x[0]=='-')
    for n in a[1:]:
        try: make(n,a[0],opt['anims'].split(',') if 'anims' in opt else None,int(opt.get('px',120)),int(opt.get('thin',1)))
        except Exception: import traceback; print('FAIL',n); traceback.print_exc(limit=-3)
