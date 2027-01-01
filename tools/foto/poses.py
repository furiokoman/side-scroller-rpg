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
