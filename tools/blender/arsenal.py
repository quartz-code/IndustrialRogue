"""Zenit turret heads, common docking plate and optical controller. Metres, -Z forward."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from vehicle import box as panel, cylinder as rod, tube, start, export

def pipe(z, end, radius, finish, x=0, y=.225, n=16):
    rod((x,y,z),(x,y,end),radius,finish,n)

def ring(y, h, r, color):
    rod((0,y,0),(0,y+h,0),r,color,24,bevel=.004)

start()
panel((0,-.038,0),(.49,.076,.51),"iron",.023)
ring(-.008,.026,.214,"ink")
ring(.018,.014,.177,"bronze")
for s in (-1,1):
    panel((s*.208,.004,0),(.052,.052,.44),"safety")
    for z in (-.18,.18):
        rod((s*.21,.025,z),(s*.21,.04,z),.019,"ink",6)
    tube([(s*.11,0,.2),(s*.11,.018,.28),(s*.05,-.04,.285),(s*.05,-.06,.21)],.014,"rubber")
panel((0,.004,.205),(.122,.04,.055),"mint")
export("dock")

start()
ring(.026,.054,.184,"tread")
ring(.08,.02,.169,"alloy")
ring(.10,.033,.15,"ink")
for s in (-1,1):
    panel((s*.147,.19,.012),(.053,.21,.214),"iron",.023,angle=.27)
export("ring")

for name,color in zip(("hornet","hammer","blizzard","hail"),("safety","park","sky","safety")):
    start()
    panel((0,.224,0),(.275,.194,.446),"tread",.038)
    panel((0,.31,.014),(.29,.056,.41),color,.021)
    for s in (-1,1):
        for x,r,c in ((.17,.085,"ink"),(.19,.064,color),(.211,.029,"alloy")):
            rod((s*x,.218,0),(s*(x+.022),.218,0),r,c,12,bevel=.003)
        for i in range(3):
            panel((s*.14,.25,.121+i*.03),(.012,.065,.016),"alloy",.002,angle=-.31)
        tube([(s*.095,.093,.065),(s*.117,.135,.245),(s*.077,.215,.265),(s*.065,.239,.21)],.013,"bronze")
    if name=="hornet":
        pipe(-.17,-.66,.047,"iron")
        for i in range(6):
            pipe(-.23-.057*i,-.268-.057*i,.065,"ink",n=10)
        for s in (-1,1):
            panel((s*.052,.225,-.38),(.013,.025,.38),"alloy",.002)
        pipe(-.59,-.674,.06,"bronze")
        pipe(-.674,-.68,.041,"ink")
        panel((-.203,.23,.123),(.145,.2,.204),"bronze",.019)
        panel((-.203,.327,.123),(.155,.036,.211),"safety")
        panel((.06,.365,-.085),(.111,.081,.156),"ink")
        pipe(-.16,-.17,.032,"mint",.06,.366)
    elif name=="hammer":
        pipe(-.15,-.97,.082,"iron")
        pipe(-.21,-.495,.108,"ink",n=8)
        pipe(-.41,-.47,.112,"safety",n=8)
        for s in (-1,1):
            pipe(-.18,-.56,.032,"alloy",s*.11,.263)
            pipe(-.24,-.39,.043,"park",s*.11,.263)
        panel((0,.225,-.94),(.25,.195,.298),"tread",.036)
        for i in range(3):
            panel((0,.225,-.854-i*.069),(.258,.111,.044),"ink",.006,angle=.25)
        pipe(-1.08,-1.106,.084,"iron")
        pipe(-1.106,-1.11,.062,"ink")
    elif name=="blizzard":
        pipe(-.16,-.453,.133,"iron",n=12)
        pipe(-.31,-.42,.146,"sky",n=12)
        pipe(-.44,-.469,.141,"ivory")
        pipe(-.469,-.474,.116,"ink")
        rod((-.195,.23,.21),(.195,.23,.21),.144,"tread",16)
        for s in (-1,1):
            rod((s*.19,.23,.21),(s*.217,.23,.21),.122,"sky",12)
            rod((s*.217,.23,.21),(s*.224,.23,.21),.074,"safety",8)
    else:
        for s in (-1,1):
            for y in (.215,.445):
                x=s*.133
                panel((x,y,-.048),(.25,.226,.668),"iron",.027)
                pipe(.302,-.4,.109,"ink",x,y,12)
                pipe(-.394,-.41,.086,"bronze",x,y,12)
                pipe(-.41,-.413,.066,"ink",x,y)
            panel((s*.258,.332,-.024),(.04,.41,.526),"safety",.016)
            for i in range(4):
                panel((s*.28,.335,-.15+.084*i),(.008,.23,.045),"ink",.002,angle=.35)
    export(name)
start()
panel((0,0,0),(.19,.096,.156),"ink",.018)
panel((0,.046,.006),(.196,.031,.144),"ivory")
pipe(-.066,-.114,.042,"iron",-.04,.006)
pipe(-.114,-.118,.032,"mint",-.04,.006)
for i in range(3):
    panel((.025+i*.021,.012,-.08),(.012,.027,.008),"mint",.002)
tube([(.065,.013,.043),(.124,.014,.108),(.098,-.055,.128),(0,-.094,.063)],.009,"bronze")
export("mk1")
