from char import *
def bd(ang,x=-.15): a=math.radians(ang); return [x,-math.sin(a),math.cos(a)]
GUARD=dict(hip=[0,.9,0],hyaw=-28,hpitch=3,lean=8,twist=-6,footL=[.14,.075,.3,0,-4],footR=[-.17,.075,-.3,0,-48],handR=[-.2,-.28,.33],handL=[.2,-.33,.2],elbR=[-.7,-1,-.3],elbL=[.8,-.9,-.5],blade=bd(35,-.25),headyaw=6,headpitch=4)
def P(base=GUARD,**k): d=dict(base); d.update(k); return d
BREATH=P(hip=[0,.888,0],lean=10,handR=[-.2,-.29,.335],handL=[.2,-.34,.2],blade=bd(38,-.25))
A1a=P(hip=[0,.9,-.04],hyaw=-35,twist=-30,lean=-4,handR=[-.2,.33,.02],handL=[.22,-.05,.35],elbR=[-1,.2,-.2],blade=bd(-112,-.2),footL=[.14,.075,.26,0,0])
A1m=P(hip=[0,.88,.06],hyaw=-10,twist=10,lean=12,handR=[-.08,.12,.5],handL=[.3,-.2,.1],elbR=[-1,-.2,0],blade=bd(-30,-.1),footL=[.14,.075,.4,0,0])
A1e=P(hip=[0,.85,.1],hyaw=5,twist=28,lean=24,handR=[.06,-.22,.48],handL=[.34,-.25,-.1],elbR=[-.9,-.6,0],blade=bd(44,.12),footL=[.14,.075,.44,0,0],footR=[-.17,.1,-.32,25,-30])
A2a=P(hip=[0,.84,.08],hyaw=5,twist=36,lean=24,handR=[.14,-.34,.36],handL=[.32,-.25,-.05],elbR=[-.8,-.7,.2],blade=bd(50,.3),footL=[.14,.075,.44,0,0],footR=[-.17,.1,-.32,25,-30])
A2m=P(hip=[0,.9,.1],hyaw=-10,twist=6,lean=8,handR=[-.05,-.02,.52],handL=[.3,-.2,-.1],elbR=[-.9,-.5,0],blade=bd(-12,.1),footL=[.14,.075,.42,0,0],footR=[-.17,.09,-.32,15,-35])
A2e=P(hip=[0,.94,.06],hyaw=-32,twist=-26,lean=-6,handR=[-.28,.34,.2],handL=[.25,-.25,.1],elbR=[-1,0,-.3],blade=bd(-102,-.25),footL=[.14,.075,.38,0,0])
A3a=P(hip=[0,.92,-.08],hyaw=-32,twist=-22,lean=-14,handR=[-.08,.44,-.02],handL=[-.0,.42,.02],elbR=[-1,.4,.3],elbL=[1,.4,.5],blade=bd(-150,-.05),footL=[.13,.16,.2,-15,0],headpitch=-4)
A3m=P(hip=[0,.86,.16],hyaw=-5,twist=8,lean=22,handR=[-.05,.16,.5],handL=[-.0,.1,.44],elbR=[-1,-.2,.2],elbL=[1,-.3,.3],blade=bd(-25,0),footL=[.13,.075,.58,0,0],footR=[-.17,.12,-.36,30,-25])
A3e=P(hip=[0,.7,.22],hyaw=4,twist=16,lean=46,handR=[.0,-.3,.44],handL=[.05,-.34,.34],elbR=[-.9,-.5,.1],elbL=[1,-.5,.2],blade=bd(22,.05),footL=[.13,.075,.64,0,0],footR=[-.17,.16,-.42,45,-20],headpitch=12)
JUP=P(hip=[0,1.0,0],hyaw=-20,lean=12,footL=[.12,.52,.3,15,0],footR=[-.13,.2,-.25,50,-10],handR=[-.34,-.22,.12],handL=[.36,.02,.28],blade=bd(28,-.3),headpitch=-6)
JMID=P(hip=[0,1.0,0],hyaw=-20,lean=16,footL=[.13,.5,.26,10,0],footR=[-.14,.42,-.2,45,-10],handR=[-.36,-.1,.16],handL=[.4,.02,.18],blade=bd(8,-.3))
JDN=P(hip=[0,1.0,0],hyaw=-18,lean=8,footL=[.13,.2,.2,15,0],footR=[-.14,.3,-.16,40,-10],handR=[-.42,.1,.12],handL=[.42,.16,.1],blade=bd(-28,-.35),headpitch=12)
DASH=P(hip=[0,.72,.05],hyaw=-15,hpitch=18,lean=34,footL=[.12,.1,.5,0,0],footR=[-.14,.16,-.66,55,-10],handR=[-.3,-.24,-.28],handL=[.24,-.1,.3],elbR=[-.7,.2,-1],blade=bd(152,-.3),headpitch=4)
HURT=P(hip=[0,.88,-.1],hyaw=-10,lean=-22,twist=18,handR=[-.42,-.05,.2],handL=[.4,.02,.2],blade=bd(-20,-.5),footL=[.14,.11,.3,-20,0],headpitch=-22)
DIE1=P(hip=[0,.5,-.2],hpitch=-10,hyaw=-10,lean=18,handR=[-.38,-.3,.15],handL=[.3,-.35,.2],blade=bd(28,-.5),footL=[.15,.075,.15,0,0],footR=[-.17,.14,-.5,60,-20],headpitch=25)
DIE2=P(hip=[0,.2,-.25],hpitch=-62,hyaw=-10,lean=8,handR=[-.5,.0,.05],handL=[.48,-.1,.1],blade=bd(0,-.9),footL=[.17,.075,.45,0,0],footR=[-.2,.075,.3,0,-10],headpitch=-35)
DIE3=P(hip=[0,.12,-.25],hpitch=-88,hyaw=-10,lean=0,handR=[-.52,.1,-.1],handL=[.5,-.1,-.08],blade=bd(-4,-.9),footL=[.17,.075,.58,-20,10],footR=[-.22,.075,.5,-10,-30],headpitch=-80)
CH=P(hip=[0,.82,-.08],hyaw=-48,twist=-26,lean=8,handR=[-.26,-.06,-.12],handL=[.08,.02,.46],elbR=[-.8,.3,-1],blade=bd(160,-.15),footL=[.15,.075,.38,0,0],footR=[-.18,.075,-.38,0,-60],headyaw=8)
CH2=P(CH,hip=[0,.805,-.09],handR=[-.27,-.07,-.13],blade=bd(163,-.16))
BL=P(hip=[0,.84,-.04],hyaw=-30,lean=4,handR=[-.1,.06,.38],handL=[.12,.14,.36],blade=bd(-70,.75),elbR=[-1,-.6,0],elbL=[1,-.6,0])
# masked warrior: hunched, heavy
FG=P(hip=[0,.86,0],hyaw=-24,hpitch=8,lean=22,handR=[-.34,-.4,.18],handL=[.32,-.38,.2],blade=bd(48,-.3),headpitch=6,footL=[.17,.075,.26,0,6],footR=[-.2,.075,-.26,0,-40])
FB=P(FG,hip=[0,.845,0],lean=25,handR=[-.34,-.42,.18],blade=bd(51,-.3))
FW=P(FG,hip=[0,.88,-.14],hyaw=-42,twist=-34,lean=-6,handR=[-.3,.36,-.08],handL=[.2,.0,.42],elbR=[-1,.3,-.3],blade=bd(-140,-.2),footL=[.17,.1,.22,-8,0],headpitch=2)
FW2=P(FW,hip=[0,.86,-.18],lean=-10,handR=[-.3,.38,-.12],blade=bd(-150,-.2))
FM=P(FG,hip=[0,.82,.16],hyaw=-2,twist=12,lean=26,handR=[-.08,.1,.5],handL=[.36,-.2,-.05],elbR=[-1,-.2,0],blade=bd(-20,-.05),footL=[.17,.075,.52,0,0],footR=[-.2,.12,-.34,30,-20])
FE=P(FG,hip=[0,.7,.2],hyaw=8,twist=26,lean=46,handR=[.04,-.32,.44],handL=[.38,-.22,-.2],elbR=[-.9,-.5,0],blade=bd(20,.1),footL=[.17,.075,.58,0,0],footR=[-.2,.15,-.4,42,-20],headpitch=16)
FH=P(HURT,lean=-16,hip=[0,.84,-.1],handR=[-.46,-.1,.15],headpitch=-15,blade=bd(0,-.6))
FFALL=P(DIE2,hip=[0,.5,-.3],hpitch=-35,handR=[-.52,.1,.1],handL=[.46,.1,.25],footL=[.17,.16,.35,-30,0],footR=[-.2,.1,.1,0,-20],headpitch=-20,blade=bd(-20,-.8))
# name: (seconds, frames, loop, [(t, pose)...]) or mocap
HERO={'idle':(1.8,12,True,[(0,GUARD),(.5,BREATH),(1,GUARD)]),
 'run':(.733,16,True,'run'),
 'atk1':(.28,9,False,[(0,GUARD),(.12,A1a),(.3,A1m),(.44,A1e),(.75,P(A1e,lean=22)),(1,P(A1e,lean=18,hip=[0,.86,.08]))]),
 'atk2':(.30,9,False,[(0,P(A1e,hip=[0,.86,.08])),(.12,A2a),(.27,A2m),(.42,A2e),(.75,P(A2e,lean=-4)),(1,P(A2e,lean=0,blade=bd(-95,-.25)))]),
 'atk3':(.50,14,False,[(0,A2e),(.15,A3a),(.27,A3m),(.37,A3e),(.7,P(A3e,lean=44)),(1,P(GUARD,lean=18,hip=[0,.84,.1]))]),
 'jump':(1.0,8,False,[(0,JUP),(.5,JMID),(1,JDN)]),
 'dash':(.16,2,False,[(0,DASH),(1,P(DASH,hip=[0,.7,.08]))]),
 'hurt':(.28,4,False,[(0,GUARD),(.3,HURT),(1,P(HURT,lean=-12))]),
 'die':(.9,12,False,[(0,HURT),(.35,DIE1),(.7,DIE2),(1,DIE3)]),
 'charge':(.9,6,True,[(0,CH),(.5,CH2),(1,CH)]),
 'block':(.4,2,True,[(0,BL),(.5,BL),(1,BL)])}
FOE={'idle':(2.0,10,True,[(0,FG),(.5,FB),(1,FG)]),
 'walk':(1.1167,18,True,'walk_slouch'),
 'run':(.733,14,True,'run'),
 'windup':(.45,7,False,[(0,FG),(.55,FW),(1,FW2)]),
 'attack':(.67,12,False,[(0,FW2),(.1,FM),(.19,FE),(.6,P(FE,lean=44)),(1,FG)]),
 'hurt':(.3,4,False,[(0,FG),(.3,FH),(1,P(FH,lean=-8))]),
 'die':(.6,12,False,[(0,FH),(.4,FFALL),(.75,DIE2),(1,P(DIE3,footL=[.2,.075,.6,-20,15]))])}

# ---------------------------------------------------------------- enemies and bosses: one set of moves per way of fighting
LOOK=-26      # everyone turns the face a little towards us
def E(p,**k): d=dict(p); d.setdefault('headyaw',LOOK); d.update(k); return d
def swing(g,w,m,e,idle=(2.0,8),wind=(.5,5),att=(.6,9),two=None,walk='walk_slouch',hurt=None):
    """guard, wind-up, middle and end of the blow -> full set"""
    o=dict(two=two) if two is not None else {}
    g,w,m,e=[E(dict(p,**o)) for p in(g,w,m,e)]; b=E(g,hip=[g['hip'][0],g['hip'][1]-.014,g['hip'][2]],lean=g.get('lean',0)+2.5)
    h=E(dict(hurt or FH,**o)); w0=lerp(g,w,.9); ho=[w['hip'][0],w['hip'][1]-.02,w['hip'][2]-.035]; w2=E(w,hip=ho,lean=w.get('lean',0)-3)
    fall=E(dict(FFALL),headyaw=0); d2=E(dict(DIE2),headyaw=0); d3=E(P(DIE3,footL=[.2,.075,.6,-20,15]),headyaw=0)
    return {'idle':(idle[0],idle[1],True,[(0,g),(.5,b),(1,g)]),'walk':(1.1167,12,True,walk),'run':(.733,12,True,'run'),
     'windup':(wind[0],wind[1],False,[(0,g),(.6,w),(1,w2)]),'attack':(att[0],att[1],False,[(0,w2),(.13,m),(.25,e),(.6,E(e,lean=e.get('lean',0)-3)),(1,g)]),
     'hurt':(.3,3,False,[(0,g),(.35,h),(1,E(h,lean=h.get('lean',0)+8))]),'die':(.6,9,False,[(0,h),(.4,fall),(.75,d2),(1,d3)])}
# upright stances
SG=P(FG,hip=[0,.9,0],hyaw=-30,hpitch=3,lean=8,handR=[-.28,-.34,.24],handL=[.22,-.14,.34],elbL=[.9,-.7,-.2],blade=bd(28,-.3),footL=[.15,.075,.24,0,4],footR=[-.18,.075,-.24,0,-45])
FN=P(GUARD,hip=[0,.91,0],hyaw=-50,lean=2,twist=-8,handR=[-.14,-.18,.44],handL=[.3,-.12,-.2],elbL=[1,-.4,-.8],blade=bd(-48,-.05),footL=[.12,.075,.28,0,0],footR=[-.14,.075,-.26,0,-70])
SP=P(GUARD,hip=[0,.87,0],hyaw=-48,lean=12,twist=-10,handR=[-.24,-.3,.02],elbR=[-.8,.1,-1],elbL=[.6,-1,0],blade=bd(8,.05),footL=[.13,.075,.34,0,0],footR=[-.17,.075,-.34,0,-65])
TH=P(GUARD,hip=[0,.89,0],hyaw=-38,lean=7,handR=[-.24,-.2,.28],handL=[.2,-.1,.38],blade=bd(-35,-.3))
ST=P(GUARD,hip=[0,.92,0],hyaw=-30,hpitch=0,lean=5,handR=[-.3,-.16,.32],handL=[.24,-.34,.14],elbR=[-1,-.7,-.2],blade=[-.06,1,.05],footL=[.12,.075,.18,0,4],footR=[-.15,.075,-.18,0,-40])
SL=P(GUARD,hip=[0,.86,0],hyaw=-32,hpitch=5,lean=18,handR=[-.24,-.42,.24],handL=[.2,-.4,.3],blade=bd(18,.35),footL=[.2,.075,.26,0,6],footR=[-.24,.075,-.26,0,-42])
FI=P(GUARD,hip=[0,.86,0],hyaw=-42,hpitch=5,lean=16,handR=[-.14,-.1,.3],handL=[.14,-.02,.42],elbR=[-.7,-1,0],elbL=[.7,-1,0],footL=[.17,.075,.3,0,0],footR=[-.2,.075,-.3,0,-55])
FL=P(GUARD,hip=[0,1.06,0],hyaw=-32,hpitch=2,lean=5,handR=[-.38,-.26,.2],handL=[.38,-.22,.26],elbR=[-1,-.5,-.3],elbL=[1,-.5,-.3],footL=[.09,.3,.06,55,0],footR=[-.09,.36,-.1,60,-10],blade=bd(30,-.3))
TW=P(GUARD,hip=[0,.8,0],hyaw=-35,hpitch=8,lean=24,handR=[-.3,-.3,.24],handL=[.28,-.2,.36],blade=bd(-15,-.5),footL=[.17,.075,.36,0,0],footR=[-.2,.075,-.36,0,-55])
SETS={
 'hero':HERO,
 'slash':swing(FG,FW,FM,FE),
 'guard':swing(SG,P(FW,handL=[.3,-.12,.3]),P(FM,handL=[.34,-.2,.1]),P(FE,lean=34,hip=[0,.76,.16],handL=[.38,-.15,.05]),wind=(.6,5)),
 'fence':swing(FN,P(FN,hip=[0,.86,-.14],hyaw=-62,lean=-4,handR=[-.3,-.06,.06],handL=[.2,.05,.4],blade=bd(-8,.1),elbR=[-1,.3,-.6]),P(FN,hip=[0,.8,.14],lean=14,handR=[-.05,-.02,.5],blade=bd(2,.1),footL=[.12,.075,.6,0,0]),P(FN,hip=[0,.74,.24],hyaw=-42,lean=24,handR=[.0,.0,.56],handL=[.3,.06,-.42],blade=bd(3,.06),footL=[.12,.075,.72,0,0],footR=[-.14,.1,-.44,25,-60]),walk='walk_slouch'),
 'thrust':swing(SP,P(SP,hip=[0,.83,-.18],hyaw=-58,lean=6,handR=[-.3,-.26,-.24],blade=bd(4,.1)),P(SP,hip=[0,.8,.1],hyaw=-30,lean=22,handR=[-.16,-.22,.24],blade=bd(6,.02),footL=[.13,.075,.56,0,0]),P(SP,hip=[0,.74,.22],hyaw=-10,twist=10,lean=30,handR=[-.08,-.18,.46],blade=bd(6,.02),footL=[.13,.075,.7,0,0],footR=[-.17,.11,-.42,30,-50]),two=.5,att=(.7,9)),
 'slam':swing(SL,P(SL,hip=[0,.9,-.12],hyaw=-26,twist=-12,lean=-14,handR=[-.12,.46,.0],elbR=[-1,.3,.2],elbL=[1,.3,.3],blade=bd(-140,.1)),P(SL,hip=[0,.84,.1],hyaw=-10,lean=20,handR=[-.08,.16,.5],blade=bd(-30,.05),footL=[.2,.075,.44,0,0]),P(SL,hip=[0,.66,.16],hyaw=-5,lean=52,handR=[-.05,-.34,.44],blade=bd(20,.05),footL=[.2,.075,.52,0,0],footR=[-.24,.13,-.36,38,-25],headpitch=14),two=-.2,idle=(2.4,8),wind=(.9,6),att=(1.1,10)),
 'throw':swing(TH,P(TH,hip=[0,.88,-.14],hyaw=-55,twist=-28,lean=-10,handR=[-.34,.3,-.14],handL=[.1,.08,.48],elbR=[-1,.2,-.4],blade=bd(-120,-.2)),P(TH,hip=[0,.88,.06],hyaw=-15,twist=8,lean=10,handR=[-.14,.22,.46],handL=[.3,-.14,.1],blade=bd(-25,0),footL=[.14,.075,.44,0,0]),P(TH,hip=[0,.84,.1],hyaw=0,twist=24,lean=26,handR=[.04,-.12,.5],handL=[.32,-.2,-.1],blade=bd(20,.1),footL=[.14,.075,.46,0,0],footR=[-.17,.1,-.34,26,-30]),wind=(.6,5),att=(.6,7)),
 'cast':swing(ST,P(ST,hip=[0,.93,-.04],lean=-8,handR=[-.24,.16,.3],handL=[.34,.2,.24],elbL=[1,-.3,0],blade=[-.05,1,-.12],headpitch=-10),P(ST,hip=[0,.9,.05],hyaw=-14,lean=10,handR=[-.14,.06,.46],handL=[.2,.1,.42],blade=[0,.75,.65]),P(ST,hip=[0,.88,.08],hyaw=-8,lean=14,handR=[-.1,-.02,.48],handL=[.18,.02,.46],blade=[0,.62,.78]),wind=(.8,6),att=(.8,8)),
 'staffbig':swing(P(ST,handR=[-.16,-.14,.38],two=.0),P(ST,hip=[0,.9,-.12],hyaw=-50,twist=-20,lean=-6,handR=[-.3,.14,-.05],handL=[.0,.1,.1],blade=[-.1,.9,-.5]),P(ST,hip=[0,.86,.08],hyaw=-14,lean=14,handR=[-.14,.1,.4],blade=[0,.5,.8],footL=[.12,.075,.4,0,0]),P(ST,hip=[0,.8,.14],hyaw=-4,lean=24,handR=[-.05,-.1,.46],blade=[0,-.02,1],footL=[.12,.075,.52,0,0],footR=[-.15,.1,-.32,28,-35]),two=-.3),
 'twin':swing(TW,P(TW,hip=[0,.76,-.14],hyaw=-45,twist=-25,lean=14,handR=[-.36,-.02,-.1],handL=[.05,.05,.44],blade=bd(160,-.4)),P(TW,hip=[0,.8,.12],hyaw=-10,lean=22,handR=[-.1,.06,.5],handL=[.32,.06,.2],blade=bd(-10,.1),footL=[.15,.075,.5,0,0]),P(TW,hip=[0,.72,.2],hyaw=10,twist=24,lean=36,handR=[.12,-.2,.44],handL=[.4,.02,-.2],blade=bd(20,.4),footL=[.15,.075,.58,0,0],footR=[-.2,.12,-.42,35,-30])),
 'fists':swing(FI,P(FI,hip=[0,.84,-.12],hyaw=-58,twist=-25,lean=8,handR=[-.3,-.08,-.2],elbR=[-.8,0,-1],handL=[.06,.05,.46]),P(FI,hip=[0,.84,.1],hyaw=-10,twist=10,lean=18,handR=[-.05,.02,.5],handL=[.18,-.06,.2],footL=[.17,.075,.5,0,0]),P(FI,hip=[0,.8,.18],hyaw=8,twist=24,lean=26,handR=[.04,.02,.58],handL=[.2,-.12,.1],elbR=[-.8,-.3,0],footL=[.17,.075,.58,0,0],footR=[-.2,.11,-.38,30,-35])),
 'float':swing(FL,P(FL,hip=[0,1.08,-.06],lean=-10,handR=[-.34,.3,.14],handL=[.36,.34,.18],elbR=[-1,-.2,0],elbL=[1,-.2,0],headpitch=-8),P(FL,hip=[0,1.06,.04],lean=8,handR=[-.16,.14,.44],handL=[.18,.16,.44]),P(FL,hip=[0,1.05,.08],lean=14,handR=[-.14,-.0,.52],handL=[.16,.02,.52]),wind=(.8,5),att=(.8,8),hurt=P(FL,lean=-20,hip=[0,1.06,-.1],handR=[-.46,-.05,.2],handL=[.46,0,.2],headpitch=-15)),
}
for k in('float',):    # no steps while hovering: leaning forward instead
    s=SETS[k]; f=E(FL,hip=[0,1.06,0],hpitch=14,lean=16,footL=[.09,.36,-.22,60,0],footR=[-.09,.44,-.34,65,-10],handR=[-.34,-.3,-.05],handL=[.34,-.26,.0]); s['walk']=(1.2,6,True,[(0,f),(.5,E(f,hip=[0,1.045,0])),(1,f)]); s['run']=s['walk']
GAIT={'slam':dict(walk='walk_slouch')}
# bosses without weapon, straw puppet, villagers
SF=P(FI,hip=[0,.86,0],lean=14,handR=[-.34,-.42,.2],handL=[.34,-.4,.24],elbR=[-1,-.7,-.2],elbL=[1,-.7,-.2])
SETS['fistslam']=swing(SF,P(SF,hip=[0,.9,-.1],lean=-14,handR=[-.2,.48,.02],handL=[.2,.48,.04],elbR=[-1,.3,.2],elbL=[1,.3,.2]),P(SF,hip=[0,.84,.1],lean=20,handR=[-.16,.15,.5],handL=[.16,.15,.5],footL=[.17,.075,.44,0,0]),P(SF,hip=[0,.68,.16],lean=50,handR=[-.14,-.36,.4],handL=[.14,-.36,.4],footL=[.17,.075,.52,0,0],footR=[-.2,.13,-.36,38,-25],headpitch=14),idle=(2.4,8),wind=(.9,6),att=(1.1,10))
CF=P(ST,handR=[-.3,-.3,.24],handL=[.28,-.2,.32],blade=bd(20))
SETS['castfist']=swing(CF,P(CF,hip=[0,.9,-.08],hyaw=-46,lean=-4,handR=[-.34,-.02,-.1],handL=[.06,.1,.44]),P(CF,hip=[0,.89,.05],hyaw=-12,lean=8,handR=[-.08,.08,.5],handL=[.24,-.1,.1],footL=[.12,.075,.36,0,0]),P(CF,hip=[0,.87,.08],hyaw=-4,lean=14,handR=[-.02,.06,.56],handL=[.28,-.2,-.05],footL=[.12,.075,.4,0,0]),wind=(.6,5),att=(.7,8))
CA=P(GUARD,hip=[0,.93,0],hyaw=-30,hpitch=0,lean=1,twist=0,handR=[-.3,-.42,.16],handL=[.3,-.5,.06],elbR=[-.8,-1,-.4],elbL=[.8,-1,-.4],blade=[-.1,1,.2],footL=[.11,.075,.08,0,8],footR=[-.12,.075,-.06,0,-35],headpitch=2)
def calm(a): a=E(a,headyaw=-34); return {'idle':(2.6,8,True,[(0,a),(.5,E(a,hip=[0,a['hip'][1]-.008,0],lean=a['lean']+1.5,headyaw=-28)),(1,a)]),'walk':(1.1167,12,True,'walk_slouch')}
SETS['calm']=calm(CA); SETS['calmbent']=calm(P(CA,hip=[0,.88,-.03],hpitch=10,lean=26,handR=[-.26,-.28,.36],blade=[-.05,1,.05],headpitch=8))
T_=P(CA,hyaw=-20,hip=[0,1.0,0],handR=[-.5,0,0],handL=[.5,0,0]); SETS['stand']={'idle':(1.,1,True,[(0,T_),(1,T_)])}
def turn_(n,a0=0,a1=360,**k): return [(i/n,P(T_,hyaw=a0+(a1-a0)*i/n,headyaw=a0+(a1-a0)*i/n,**k)) for i in range(n+1)]
SETS['spin']={'idle':(1.6,6,True,[(0,T_),(.5,P(T_,hroll=3)),(1,T_)]),'walk':(.8,6,True,[(0,P(T_,hroll=6)),(.5,P(T_,hroll=-6)),(1,P(T_,hroll=6))]),'windup':(.55,4,False,[(0,T_),(1,P(T_,hyaw=-75,headyaw=-75))]),'attack':(.25,8,True,turn_(8)),'hurt':(.3,2,False,[(0,T_),(1,P(T_,hroll=12))]),'die':(.6,5,False,[(0,T_),(.5,P(T_,hroll=40,hip=[0,.8,0])),(1,P(T_,hroll=86,hip=[0,.3,0]))])}
SETS['spin']['run']=SETS['spin']['walk']
# player: casting, powering up, bare fists
def heroset(G,fist):
    c1=P(G,hip=[0,.84,-.04],hyaw=-34,lean=3,twist=10,handL=[.10,.02,.40],elbL=[.9,-.8,-.2],handR=[-.34,-.28,-.05] if not fist else [-.06,-.04,.38],footL=[.15,.075,.36,0,0],footR=[-.18,.075,-.34,0,-55],headyaw=-10,blade=bd(150,-.3))
    c2=P(c1,hip=[0,.83,.06],lean=12,twist=26,handL=[.04,.04,.56],handR=[-.38,-.28,-.12] if not fist else [-.06,.0,.54]); pw=P(G,hip=[0,.84,0],hyaw=-24,lean=-8,twist=0,handR=[-.42,-.26,.08],handL=[.42,-.26,.10],elbR=[-1,-.1,-.5],elbL=[1,-.1,-.5],footL=[.24,.075,.18,0,10],footR=[-.25,.075,-.18,0,-45],headpitch=-22,headyaw=-22,blade=bd(70,-.7))
    return {'castc':(.5,4,True,[(0,c1),(.5,P(c1,hip=[0,.832,-.045])),(1,c1)]),'cast':(.3,4,False,[(0,c1),(.3,c2),(1,P(c2,lean=9,hip=[0,.84,.02]))]),'power':(.4,4,True,[(0,pw),(.5,P(pw,hip=[0,.83,0],lean=-10)),(1,pw)])}
HERO.update(heroset(GUARD,False)); HERO['castc'],HERO['cast']=HERO['castc'],HERO['cast']
HG=P(FI,headyaw=-10,hip=[0,.87,0],lean=12,handR=[-.13,-.06,.30],handL=[.13,.0,.42])
def punch(a,b,c,dur=.28,n=6,end=None): return (dur,n,False,[(0,HG),(.16,a),(.34,b),(.55,c),(1,end or HG)])
HEROF=dict(HERO); HEROF.update(heroset(HG,True)); K=dict(hip=[0,.86,0],hyaw=-42,lean=12)
HEROF.update({'idle':(1.4,10,True,[(0,HG),(.5,P(HG,hip=[0,.855,0],lean=14,handR=[-.13,-.08,.3],handL=[.13,-.02,.42])),(1,HG)]),
 'atk1':punch(P(HG,hyaw=-58,twist=-20,handR=[-.28,-.06,-.1],elbR=[-.8,0,-1]),P(HG,hip=[0,.85,.1],hyaw=-12,twist=14,lean=16,handR=[-.03,.02,.58],handL=[.16,-.06,.2],footL=[.17,.075,.44,0,0]),P(HG,hip=[0,.84,.12],hyaw=-8,twist=20,lean=18,handR=[.0,.02,.60],handL=[.18,-.08,.16],footL=[.17,.075,.44,0,0],footR=[-.2,.1,-.34,26,-35])),
 'atk2':punch(P(HG,hyaw=-10,twist=20,handL=[.3,-.05,-.05],elbL=[.8,0,-1],handR=[-.1,.0,.36]),P(HG,hip=[0,.85,.1],hyaw=-58,twist=-16,lean=14,handL=[.0,.02,.60],handR=[-.16,-.05,.2],footL=[.17,.075,.44,0,0]),P(HG,hip=[0,.84,.12],hyaw=-62,twist=-22,lean=15,handL=[-.02,.02,.60],handR=[-.18,-.08,.18],footL=[.17,.075,.44,0,0])),
 'atk3':punch(P(HG,hip=[0,.74,.02],hyaw=-50,twist=-20,lean=26,handR=[-.24,-.42,.08]),P(HG,hip=[0,.88,.12],hyaw=-8,twist=14,lean=4,handR=[-.05,.1,.5],footL=[.17,.075,.42,0,0]),P(HG,hip=[0,.95,.12],hyaw=6,twist=26,lean=-10,handR=[.0,.46,.34],handL=[.2,-.2,.1],footL=[.17,.1,.38,10,0],footR=[-.2,.16,-.2,40,-25],headpitch=-16),dur=.32,n=7),
 'atk4':punch(P(HG,hip=[0,.86,-.08],hyaw=-70,twist=-20,lean=-4,handR=[-.3,.2,-.16],handL=[.1,.05,.44]),P(HG,hip=[0,.88,.08],hyaw=10,twist=10,lean=-14,footR=[-.1,.9,.72,-60,10],footL=[.12,.075,.1,0,20],handR=[-.3,-.2,.0],handL=[.3,.1,.2]),P(HG,hip=[0,.88,.1],hyaw=18,twist=14,lean=-20,footR=[-.06,.98,.84,-60,14],footL=[.12,.075,.1,0,30],handR=[-.36,-.24,-.1],handL=[.34,.08,.1]),dur=.4,n=8),
 'charge':HEROF['castc'],'jump':(1.,8,False,[(0,P(JUP,handR=[-.24,-.1,.28],handL=[.24,.05,.34])),(.5,P(JMID,handR=[-.3,.0,.24],handL=[.3,.1,.26])),(1,P(JDN,handR=[-.4,.16,.12],handL=[.4,.18,.1]))]),
 'block':(.4,2,True,[(0,P(HG,lean=14,handR=[-.07,.16,.32],handL=[.09,.20,.34],elbR=[-.5,-1,.2],elbL=[.5,-1,.2])),(1,P(HG,lean=14,handR=[-.07,.16,.32],handL=[.09,.20,.34],elbR=[-.5,-1,.2],elbL=[.5,-1,.2]))])})
for d_ in(HERO,HEROF): d_['idle']=(d_['idle'][0],d_['idle'][1],True,[(t,E(p,headyaw=-16)) for t,p in d_['idle'][3]])
SETS['hero']=HERO; SETS['herof']=HEROF
