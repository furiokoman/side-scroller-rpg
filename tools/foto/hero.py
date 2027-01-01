from char import *
def ring(n,rx,rz): return [(rx*math.cos(t),rz*math.sin(t)) for t in np.linspace(0,2*math.pi,n,endpoint=False)]
def loft(secs):
    """list of closed sections (arrays n×3) -> verts, faces"""
    n=len(secs[0]); P=np.concatenate(secs); F=[]
    for k in range(len(secs)-1):
        for i in range(n): F.append([k*n+i,k*n+(i+1)%n,(k+1)*n+(i+1)%n,(k+1)*n+i])
    F.append(list(range(n))[::-1]); F.append([(len(secs)-1)*n+i for i in range(n)]); return P,F
def sword(length=1.0,width=.05,thick=.011,cleaver=False):
    """along +Y from the guard, edge along X; grip below 0"""
    out={}
    secs=[]
    for y,w in ([(0,1),(.05,1),(.5,.94),(.85,.8),(.95,.45),(1,.03)] if not cleaver else [(0,.7),(.06,.9),(.3,1.05),(.34,.9),(.38,1.1),(.7,1.35),(.74,1.15),(.78,1.3),(.9,1.1),(1,.1)]):
        W=w*width/2; off=(1-w)*width*.35 if not cleaver else (w-.9)*width*.3; t=thick/2*min(1,w+.1)
        secs.append(np.array([[W+off,y*length,0],[W*.35+off,y*length,t],[-W*.35+off,y*length,t],[-W+off,y*length,0],[-W*.35+off,y*length,-t],[W*.35+off,y*length,-t]]))
    out['blade']=loft(secs)
    out['grip']=loft([np.array([[x,y,z] for x,z in ring(10,.014*s,.012*s)]) for y,s in zip(np.linspace(-.24,0,13),[1.05,.95]*6+[1.1])])
    g=[]
    for x,r in zip(np.linspace(-.1,.1,9),[.4,.75,.7,.85,1.3,.85,.7,.75,.4]): g.append(np.array([[x,-.008+b*1.2+abs(x)*.25,a] for a,b in ring(8,.014*r,.011*r)]))
    out['guard']=loft(g); out['pommel']=loft([np.array([[x,y,z] for x,z in ring(10,.022*s,.022*s)]) for y,s in((-.285,.3),(-.278,.8),(-.262,1),(-.245,.8),(-.238,.5))])
    return out
def place_sword(c,sw,mats,hand='R'):
    b=c.b; J=b.J; s_='Right' if hand=='R' else 'Left'
    G=nz(J[f'finger2-1.{hand}____head']-J[f'finger5-1.{hand}____head']); along=nz(J[f'finger3-1.{hand}____head']-J[f'wrist.{hand}____head']); pn=np.cross(along,G)*(1 if hand=='R' else -1)
    # palm side: towards where the finger tips curl (towards the body mid plane / down)
    tip=J[f'finger3-3.{hand}____head']-J[f'finger3-1.{hand}____head']; 
    if pn@tip<0: pn=-pn
    G=nz(G-along*(G@along)*.6); pos=J[f'wrist.{hand}____head']*.28+J[f'finger3-1.{hand}____head']*.72+pn*.032+G*.05
    X=nz(along-G*(along@G)); R=np.c_[X,G,np.cross(X,G)]
    if hand=='R': b.grip=G
    for k,(P,F) in sw.items(): c.rigid('sw_'+k,s_+'Hand',pos+P@R.T,F,mats[k],smooth_=k!='blade')
def strip(c,name,j,a,down,width_dir,w,L,n,m,mat,solid=.003,taper=.75):
    """hanging strip of cloth n×m starting at a"""
    P=[];F=[]
    for i in range(n+1):
        for k in range(m+1):
            t=i/n; ww=w*(1-(1-taper)*t); P.append(a+down*L*t+width_dir*(k/m-.5)*ww)
    for i in range(n):
        for k in range(m): q=i*(m+1)+k; F.append([q,q+1,q+m+2,q+m+1])
    P=np.array(P); d=c.rigid(name,j,P,F,mat,solid=solid,subdiv=1); free=np.clip(np.repeat(np.arange(n+1),m+1)-.5,0,1); return d,free
JO=lambda j,dy=0,b=None: None
def colliders(c):
    b=c.b
    def at(j,p): return lambda T: T[j][1]+T[j][0]@(p-b.J[SEG[j][0]])
    J=lambda k:b.J[k]; out=[]
    for s_,l in(('Left','L'),('Right','R')):
        out.append((at(s_+'UpLeg',J(f'upperleg01.{l}____head')+V(0,-.02,0)),at(s_+'UpLeg',J(f'lowerleg01.{l}____head')),.142,.108))
        out.append((at(s_+'Leg',J(f'lowerleg01.{l}____head')),at(s_+'Leg',J(f'foot.{l}____head')+V(0,.05,0)),.105,.08))
    out.append((at('Hips',V(-.07,1.0,.0)),at('Hips',V(.07,1.0,.0)),.15,.15)); return out
def build_hero():
    b=mh.Body({'macrodetails/caucasian-male-young':1,'macrodetails/universal-male-young-averagemuscle-averageweight':.3,'macrodetails/universal-male-young-maxmuscle-averageweight':.7,'chin/chin-width-incr':.3,'head/head-rectangular':.35,'head/head-fat-decr':.3})
    c=Char(b); dele=set()
    leather=proc('leather',(.035,.018,.01),(.11,.055,.028),.5,70,.5,0,7); dark=proc('dleather',(.012,.01,.009),(.045,.032,.024),.45,60,.5,0,7)
    gold=proc('gold',(.35,.2,.06),(.62,.42,.16),.3,30,.15,1,12); coatm=cloth_tex('uvcoat','outfit_mindfront_kimono_dye.jpg',(.085,.115,.145),nrm='outfit_mindfront_kimono_normal.jpg')
    trous=cloth_tex('uvtr','outfit_male_casualsuit01_dye.jpg',(.075,.065,.055),nrm='outfit_male_casualsuit01_normal.jpg'); red=proc('scarf',(.2,.012,.012),(.42,.035,.03),.85,150,.5,0,8,.4)
    d,p=c.proxy('outfit_male_casualsuit01',trous,keep=lambda q:q[1]<.99 or (q[1]>1.3 and abs(q[0])<.075 and q[2]>.0)); dele|=set(p['dele'].tolist())
    d,p=c.proxy('shoes_shoes03',bl.texmat('sh','outfit_shoes03.jpg',rough=.5)); dele|=set(p['dele'].tolist())
    # coat: kimono cut at the knee, open in front below the belt
    hem=.43
    co,p=c.proxy('outfit_mindfront_kimono',coatm,keep=lambda q:q[1]>hem+.03*math.sin(q[0]*30),solid=.006); dele|=set(p['dele'].tolist()); c.coat=co
    P=co['P']; side=np.clip((1.0-P[:,1])/.12,0,1); arms=c.jw(co['W'],'LeftForeArm')+c.jw(co['W'],'RightForeArm')+c.jw(co['W'],'LeftHand')+c.jw(co['W'],'RightHand')+c.jw(co['W'],'LeftArm')+c.jw(co['W'],'RightArm'); side[arms>.3]=0; side[np.abs(P[:,0])>.33]=0
    # skirt verts follow the hips, not the thighs
    W=co['W'].copy(); hip=[i for i,n in enumerate(b.bn) if n=='root'][0]; k=np.clip((1.06-P[:,1])/.1,0,1)*(arms<.3); W=W*(1-k[:,None]); W[:,hip]+=k; co['W']=W
    Cloth(co,smooth(side),colliders(c),stiff=.15)
    c.bodymesh(bl.texmat('skin','skin_young_caucasian_male.jpg',sss=.12,rough=.48),dele)
    hair=bl.texmat('hair','hair_ponytail01.png',alpha=True,rough=.45,tint=(.75,.5,.36)); c.proxy('hair_ponytail01',hair)
    c.proxy('eyes_low-poly',bl.texmat('eye','eyes_brown.png',alpha=True,rough=.1)); c.proxy('eyebrows_eyebrow008',bl.texmat('brow','eyebrows_eyebrow008.png',alpha=True))
    for s_ in('Left','Right'):
        c.shell('bracer'+s_,s_+'ForeArm',.45,.97,.012,leather,.006,src=co if False else None); c.shell('boot'+s_,s_+'Leg',.3,1.02,.028,dark,.006); c.shell('bootcuff'+s_,s_+'Leg',.27,.4,.036,leather,.008)
    c.shell('pauld','LeftArm',-.12,.5,.018,dark,.008,src=co); c.shell('pauld2','LeftArm',-.2,.24,.032,leather,.01,src=co); 
    c.shell('belt','Hips',-.35,1.5,.022,leather,.008,src=co,cond=lambda P:(P[:,1]>1.0)&(P[:,1]<1.09)&(np.abs(P[:,0])<.25),wmin=-1)
    bp=V(0,1.045,.0); z=max(q[2] for q in co['P'] if abs(q[0])<.05 and 1.0<q[1]<1.1)+.035
    c.rigid('buckle','Hips',*[ (np.array([[x*.035,1.045+y*.03,z+dz] for dz in(-.01,.008) for x,y in((-1,-1),(1,-1),(1,1),(-1,1))])) ,[[0,3,2,1],[4,5,6,7],[0,1,5,4],[1,2,6,5],[2,3,7,6],[3,0,4,7]]],gold)
    # strap across the chest and scabbard on the back hip
    sc=sword(.98,.066,.03); pts,f=sc['blade']; R=frame(nz(V(.25,-.55,-.8)),V(0,1,.3)); R=np.c_[R[:,1],R[:,0],R[:,2]]; c.rigid('scabbard','Hips',V(.2,1.06,.05)+pts@R.T,f,dark)
    # scarf: loose loops round the neck + two tails
    rng=np.random.default_rng(3); secs=[]
    nk=b.J['neck01____head']+V(0,-.005,.0); n=40; Pn=[];F=[]; m=10
    for i in range(n*2+1):
        a=i/n*2*math.pi; rr=.098+.02*math.sin(a*1.0)+.012*math.sin(3*a+i*.05)+.012*(i/n-1); ctr=nk+V(math.sin(a)*rr*1.02,-.022+.034*(i/n-.9)+.014*math.sin(2*a+1)-.03*max(0,math.cos(a)),math.cos(a)*rr*1.0+.012)
        ra=.034+.007*math.sin(5*a+i*.3); out=nz(V(math.sin(a),0,math.cos(a)))
        for q in range(m): t=q/m*2*math.pi; Pn.append(ctr+out*math.cos(t)*ra*.75+V(0,1,0)*math.sin(t)*ra*(1+.15*math.sin(7*a)))
    for i in range(n*2):
        for q in range(m): F.append([i*m+q,i*m+(q+1)%m,(i+1)*m+(q+1)%m,(i+1)*m+q])
    c.rigid('scarf','Spine2',np.array(Pn),F,red,subdiv=1)
    for i,(x,L) in enumerate(((.03,.62),(-.035,.5))):
        d,fr=strip(c,f'tail{i}','Spine2',nk+V(x,.0,-.115),nz(V(x,-.9,-.45)),V(1,0,0),.11,L,16,3,red); k=Cloth(d,fr,[((lambda T:T['Spine2'][1]),(lambda T:T['Hips'][1]),.15,.15)],wind=5,damp=.96); k.t=i
    place_sword(c,sword(1.02,.055,.012),dict(blade=steel(),grip=dark,guard=gold,pommel=gold))
    c.curl={'Left':35,'Right':72}; return c
def view(sc,px,scale,cx=0,cy=.95,pitch=8,yaw=62):
    """everything is rotated by yaw so the figure walks to the right; camera looks slightly down"""
    p=math.radians(pitch); return bl.ortho(scale,(cx,-20*math.cos(p),cy+20*math.sin(p)),(math.pi/2-p,0,0))
def lights(sc):
    w=sc.world; w.use_nodes=True; n=w.node_tree; bg=n.nodes['Background']; tc=n.nodes.new('ShaderNodeTexCoord'); s=n.nodes.new('ShaderNodeSeparateXYZ'); r=n.nodes.new('ShaderNodeValToRGB'); mr=n.nodes.new('ShaderNodeMapRange'); mr.inputs[1].default_value=-.3; mr.inputs[2].default_value=1
    n.links.new(tc.outputs['Generated'],s.inputs[0]); n.links.new(s.outputs[2],mr.inputs[0]); n.links.new(mr.outputs[0],r.inputs[0]); e=r.color_ramp.elements; e[0].position=.1; e[0].color=(.055,.04,.033,1); e[1].position=1; e[1].color=(.33,.37,.44,1); k=e.new(.28); k.color=(.62,.4,.24,1); k=e.new(.45); k.color=(.42,.37,.35,1); n.links.new(r.outputs[0],bg.inputs[0]); bg.inputs[1].default_value=.42
    # low warm sun from behind (rim on both sides when mirrored), soft key from the front above
    bl.sun(24,(math.radians(-62),math.radians(0),math.radians(-18)),.03,(1,.62,.34)); bl.sun(3.0,(math.radians(48),0,math.radians(38)),.2,(1,.9,.8))

def build_foe():
    b=mh.Body({'macrodetails/caucasian-male-young':1,'macrodetails/universal-male-young-maxmuscle-averageweight':.75,'macrodetails/universal-male-young-maxmuscle-maxweight':.3,'torso/torso-vshape-incr':.5},height=1.82)
    c=Char(b); dele=set()
    leather=proc('leather',(.02,.014,.011),(.07,.045,.032),.6,70,.6,0,7); iron=proc('iron',(.05,.045,.042),(.19,.15,.12),.5,40,.5,.85,10)
    robe=cloth_tex('uvrobe','outfit_mindfront_kimono_dye.jpg',(.095,.027,.025),dirt=(.03,.026,.024),nrm='outfit_mindfront_kimono_normal.jpg'); trous=cloth_tex('uvtr','outfit_male_casualsuit01_dye.jpg',(.04,.034,.032),nrm='outfit_male_casualsuit01_normal.jpg')
    rag=proc('rag',(.045,.016,.015),(.12,.04,.035),.95,150,.6,0,9,.3); bone_=proc('bone',(.36,.3,.22),(.72,.66,.55),.55,45,.5,0,11); wrap=proc('wrap',(.1,.08,.06),(.25,.21,.16),.95,120,.8,0,9)
    d,p=c.proxy('outfit_male_casualsuit01',trous,keep=lambda q:q[1]<.99); dele|=set(p['dele'].tolist())
    d,p=c.proxy('shoes_shoes03',bl.texmat('sh','outfit_shoes03.jpg',rough=.7,tint=(.6,.5,.4))); dele|=set(p['dele'].tolist())
    rg=np.random.default_rng(5); co,p=c.proxy('outfit_mindfront_kimono',robe,keep=lambda q:q[1]>.36+.07*math.sin(q[0]*23+q[2]*9)+.05*math.sin(q[0]*61),solid=.006); dele|=set(p['dele'].tolist()); P=co['P']
    arms=sum(c.jw(co['W'],s_+k) for s_ in('Left','Right') for k in('Arm','ForeArm','Hand')); side=np.clip((1.0-P[:,1])/.12,0,1); side[arms>.3]=0; side[np.abs(P[:,0])>.36]=0
    W=co['W'].copy(); hip=b.bn.index('root'); k=np.clip((1.06-P[:,1])/.1,0,1)*(arms<.3); W=W*(1-k[:,None]); W[:,hip]+=k; co['W']=W; Cloth(co,smooth(side),colliders(c),stiff=.12)
    black=proc('black',(.004,.004,.004),(.01,.009,.009),.9); skinm=bl.texmat('skin','skin_young_caucasian_male.jpg',sss=.05,rough=.6,tint=(.55,.5,.5))
    c.bodymesh(skinm,dele,keep=lambda q:q[1]<1.5); head=c.bodymesh(black,dele,keep=lambda q:q[1]>=1.5)
    eL,eR=b.J['eye.L____head'],b.J['eye.R____head']; ey=(eL[1]+eR[1])/2; zf=max(eL[2],eR[2])
    def faceok(P):
        m=(P[:,2]>zf-.045)&(P[:,1]>ey-.125)&(P[:,1]<ey+.095)
        for e in(eL,eR): m&=~(((P[:,0]-e[0])/.02)**2+((P[:,1]-e[1]+abs(P[:,0]-e[0])*.0)/.0095)**2<1)
        return m
    c.shell('mask','Head',-9,9,.016,bone_,.006,cond=faceok,wmin=.3)
    # ridge and horns of the mask
    for sg in(-1,1):
        secs=[]
        for i in range(9):
            t=i/8; p=V(sg*(.045+.075*t),ey+.06+.16*t**1.3,zf+.02-.07*t*t-.02); secs.append(np.array([p+V(x*.016*(1-t*.9),0,z*.016*(1-t*.9)) for x,z in ring(8,1,1)]))
        c.rigid(f'horn{sg}','Head',*loft(secs),bone_)
        em=bpy.data.materials.new('eye'); n,bs=nodes(em); bs.inputs['Emission Color'].default_value=(1,.22,.03,1); bs.inputs['Emission Strength'].default_value=14; bs.inputs['Base Color'].default_value=(0,0,0,1)
        e=eL if sg>0 else eR; c.rigid(f'glow{sg}','Head',*loft([np.array([e+V(x,y,.012+z) for x,y in ring(8,.011*s,.006*s)]) for z,s in((-.004,1),(.004,.8))]),em)
    hc=V(0,ey,0)
    c.shell('hood','Head',-9,9,.034,rag,.006,cond=lambda P:((P[:,2]<zf-.035)|(P[:,1]>ey+.085))&(P[:,1]>ey-.16),wmin=.25,subdiv=1)
    for s_ in('Left','Right'):
        c.shell('wrap'+s_,s_+'ForeArm',.35,1.0,.012,wrap,.006); c.shell('boot'+s_,s_+'Leg',.25,1.02,.026,wrap,.008); c.shell('pl'+s_,s_+'Arm',-.25,.35,.03,iron,.008,src=co); c.shell('plb'+s_,s_+'Arm',.1,.55,.018,iron,.006,src=co)
    c.shell('belt','Hips',-.35,1.5,.022,leather,.01,src=co,cond=lambda P:(P[:,1]>.99)&(P[:,1]<1.1)&(np.abs(P[:,0])<.26),wmin=-1)
    nk=b.J['neck01____head']; Pn=[];F=[];n=44;m=10
    for i in range(n*2+1):
        a=i/n*2*math.pi; rr=.125+.02*math.sin(a)+.014*math.sin(3*a+1); ctr=nk+V(math.sin(a)*rr*1.1,-.02+.05*(i/n-.9)+.016*math.sin(2*a+1)-.03*max(0,math.cos(a)),math.cos(a)*rr+.005); ra=.045+.009*math.sin(6*a+i*.3); out=nz(V(math.sin(a),0,math.cos(a)))
        for q in range(m): t=q/m*2*math.pi; Pn.append(ctr+out*math.cos(t)*ra*.8+V(0,1,0)*math.sin(t)*ra)
    for i in range(n*2):
        for q in range(m): F.append([i*m+q,i*m+(q+1)%m,(i+1)*m+(q+1)%m,(i+1)*m+q])
    c.rigid('cowl','Spine2',np.array(Pn),F,rag,subdiv=1)
    d,fr=strip(c,'cape','Spine2',nk+V(0,-.03,-.13),nz(V(0,-.95,-.3)),V(1,0,0),.3,.75,16,8,rag,taper=1.25); k=Cloth(d,fr,[((lambda T:T['Spine2'][1]),(lambda T:T['Hips'][1]),.17,.17)]+colliders(c),wind=1.5,damp=.95)
    place_sword(c,sword(.86,.085,.014,True),dict(blade=iron,grip=wrap,guard=iron,pommel=iron)); c.curl={'Left':45,'Right':72}; return c
