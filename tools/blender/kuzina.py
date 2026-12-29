"""KV-02: air cushion platform, two impellers and the flywheel behind the pilot.
blender -b --factory-startup --python-exit-code 1 -P tools/blender/kuzina.py -- .local-test/kv
"""
import sys
from math import cos, sin, tau
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from vehicle import PALETTE, OUT, box, cylinder, export, start, tube

PALETTE.update(night="29243f", iris="634aa8", plum="4a3470", silk="fff2d6",
               brass="d19042", sun="ffbf45", flare="bf8aff")


def platform():
    # The nacelles carry through the full width of the seat on two spars.
    for z in (-.81, .81):
        box((0, 1.44, z), (9.5, .61, .67), "ink", .13)
        box((0, 1.57, z), (8.5, .43, .73), "brass", .09)
    box((0, 1.29, .1), (4.72, 1.57, 4.12), "night", .52)
    box((0, 1.55, .1), (4.93, 1.03, 4.28), "iris", .31)
    box((0, 1.99, .28), (4.92, .4, 3.86), "ink", .16)
    box((0, 2.15, -.31), (4.47, .24, 3.66), "brass", .09)
    box((0, 2.29, -1.53), (3.83, .21, 1.23), "night", .08)
    box((0, 2.45, .8), (3.42, 2.67, 1.07), "plum", .38)
    for s in (-1, 1):
        # Split ivory bow, intake louvers and braces.
        box((1.28*s, 1.57, -1.905), (1.69, .97, .68), "silk", .17, -.22*s, (0, 0, 1))
        box((1.46*s, 1.57, -2.226), (1.12, .39, .14), "ink", .06, -.22*s, (0, 0, 1))
        for i in range(4):
            box((s*(1.12+.223*i), 1.65-i*.05, -2.311), (.116, .25, .079),
                "sun", .022, -.36*s, (0, 0, 1), segments=1)
        for z in (-1, 1):
            cylinder((s*1.72, 1.54, z*.74), (s*3.79, 2.36, z*.74), .175, "alloy", 10)
            cylinder((s*1.96, 1.636, z*.74), (s*2.88, 2., z*.74), .252, "ink", 10)
        tube([(s*1.63, 2.05, 1.), (s*2.34, 3.04, 1.), (s*2.6, 4.41, 1.)], .21, "brass")
        x = 4.65*s
        # Vertical lift fan and segmented engine armour.
        for y, h, r, r2, c in ((.49,.33,1.19,1.53,"ink"),(.82,.11,1.53,1.56,"brass"),
                               (.93,.26,1.61,1.73,"plum"),(1.19,.88,1.83,1.98,"night"),
                               (2.07,.2,1.99,1.99,"brass"),(2.27,.13,1.92,1.92,"ink")):
            cylinder((x, y, 0), (x, y+h, 0), r, c, 32, r2)
        for i in range(16):
            a = tau*i/16
            def tile(r, y, size, tint):
                box((x+r*cos(a), y, -r*sin(a)), size, tint, .037, a, (0, 1, 0), segments=1)
            tile(1.91, 1.72, (.24,.65,.685), "silk" if i%4 else "iris")
            tile(1.785, 2.47, (.38,.184,.619), "sun" if i%4==0 else "iron")
            tile(1.567, 1.12, (.25,.32,.38), "iron")
        for i in range(3):
            # Swept stabilisers behind the ducts.
            x_fin = s*(3.92+.59*i)
            box((x_fin, 2.6-.19*i, 1.59), (.525,3.98-.51*i,.69), "night", .11, .43)
            box((x_fin, 3.07-.19*i, 1.48), (.417,2.25-.51*i,.65), "iris", .08, .43)
            box((x_fin, 4.22-.425*i, 2.21-.1*i), (.54,.29,.71), "sun", .068, .43)
    # Centre boss carries the hourglass.
    for z, r, c in ((-2.27,.946,"ink"),(-2.39,.784,"brass"),(-2.52,.679,"night")):
        cylinder((0,1.43,z+.25), (0,1.43,z), r, c, 8, bevel=.036)


def rotor():
    for i in range(12):
        a = i*tau/12
        box((.94*cos(a), 0, -.94*sin(a)), (1.17,.105,.281), "alloy", .038, a+.33, (0,1,0), segments=1)
    cylinder((0,-.12,0),(0,.31,0),.61,"plum",16,.41)
    cylinder((0,.31,0),(0,.38,0),.38,"sun",16,.31)


def wheel():
    # Leave gaps between the twelve enamel sectors for the illuminated ticks.
    for i in range(48):
        a = tau*i/48
        def tile(r, z, size, tint):
            box((r*cos(a), r*sin(a), z), size, tint, .026, a, (0,0,1), segments=1)
        tile(3.43, 0, (.64,.47,.42), "night")
        tile(3.73, -.19, (.14,.474,.19), "brass")
        tile(3.16, -.2, (.135,.405,.22), "sun")
        if i%4:
            tile(3.46, -.24, (.33,.428,.12), "silk" if i%4!=2 else "iris")
        else:
            tile(3.49, -.09, (1.08,.342,.42), "ink")
            tile(3.99, -.14, (.32,.3,.44), "sun")


OUT.mkdir(parents=True, exist_ok=True)
for component in (platform, rotor, wheel):
    start()
    component()
    export("kv_" + component.__name__)
