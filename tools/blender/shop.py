"""Static shop equipment. Front is +Z. One shared draw surface per kit."""
import sys
from pathlib import Path
from math import sin, cos, tau
sys.path.insert(0, str(Path(__file__).parent))
from vehicle import box, cylinder, tube, start, export, row


def trolley():
    for x in (-.58,.58):
        for z in (-.24,.24):
            cylinder((x,.093,z-.045),(x,.093,z+.045),.092,"rubber",12)
            box((x,.17,z),(.11,.14,.12),"iron")
        box((x,1.49,-.29),(.08,1.44,.08),"ink")
    box((0,.605,0),(1.41,.84,.69),"amber",.042)
    box((0,.615,.351),(1.29,.733,.025),"ink")
    for j in range(5):
        y=.336+.142*j
        box((0,y,.38),(1.235,.133,.035),"park" if j<4 else "safety",.009,segments=1)
        box((0,y+.034,.407),(.65,.036,.035),"iron",.006,segments=1)
        box((-.493,y,.4),(.145,.055,.01),"ivory",0)
    box((0,1.044,0),(1.49,.082,.78),"ink",.016)
    box((0,1.62,-.303),(1.24,1.14,.043),"iron")
    for j in range(10):
        row(box((-.54,1.19+j*.095,-.276),(.027,.027,.009),"ink",0),13,(.09,0,0))
    for j in range(5):
        x=-.49+j*.118
        y=1.94-.046*j
        box((x,y,-.235),(.039,.25+j*.06,.035),"alloy",.008,segments=1)
        for t in (1,-1):
            box((x+.036*t,y+.137+j*.03,-.235),(.023,.079,.041),"alloy",.006,-.4*t,(0,0,1),segments=1)
        cylinder((x,y-.125-j*.03,-.25),(x,y-.125-j*.03,-.21),.044,"alloy",8)
    for j in range(3):
        x=.17+j*.128
        cylinder((x,1.48,-.205),(x,1.98,-.205),.014,"alloy",8)
        cylinder((x,1.79,-.205),(x,2,-.205),.042,"safety",8)
    box((.3,1.78,-.18),(.51,.058,.157),"ink")
    for j in range(3):
        x=-.44+j*.352
        box((x,1.19,-.053),(.325,.209,.31),"sky" if j else "safety",.024,segments=1)
        box((x,1.297,-.053),(.267,.014,.245),"ink",0)
        box((x,1.199,.105),(.155,.047,.009),"ivory",0)
    box((0,2.185,-.195),(1.45,.12,.34),"amber",.026)
    box((0,2.122,-.145),(1.17,.032,.18),"ivory")


def compressor():
    for x in (-.42,.42):
        for z in (-.237,.237):
            cylinder((x,.14,z-.05),(x,.14,z+.05),.14,"rubber",14)
        box((x,.24,0),(.1,.12,.54),"iron")
    cylinder((-.54,.505,0),(.54,.505,0),.264,"sky",20,bevel=.05)
    for s in (-1,1):
        cylinder((s*.53,.505,0),(s*.634,.505,0),.229,"sky",16,.099)
        cylinder((s*.37,.505,0),(s*.42,.505,0),.278,"ink",16)
        tube([(.42,.51,s*.146),(.55,.89,s*.146),(.69,1.07,s*.146),(.69,1.07,0)],.034,"alloy")
    box((0,.795,0),(.79,.108,.41),"ink")
    box((.16,.986,0),(.411,.32,.396),"amber",.054)
    row(box((.04,1.01,.196),(.026,.191,.02),"ink",0),6,(.05,0,0))
    for j in range(5):
        box((-.21,.862+j*.061,0),(.246,.047,.31),"iron",.009,segments=1)
    cylinder((-.21,1.11,0),(-.21,1.262,0),.053,"bronze",8)
    for r,z,c in [(.125,.061,"ink"),(.099,.073,"ivory")]:
        cylinder((-.21,1.276,0),(-.21,1.276,z),r,c,16)
    box((-.23,1.3,.078),(.014,.093,.012),"park",0,.59,(0,0,1))
    tube([(-.22,1.122,0),(-.43,1.083,0),(-.6,.845,0),(-.54,.6,0)],.031,"bronze")
    tube([(.23,1.05,-.161),(.43,.88,.11),(.45,.66,.307)]+
         [(.29+.151*cos(i*tau/15),.53+.151*sin(i*tau/15),.31+.001*i) for i in range(61)],.021,"rubber",6)
    box((-.145,.505,.261),(.35,.113,.019),"ivory")


for model in (trolley, compressor):
    start()
    model()
    export(model.__name__)
