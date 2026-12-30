"""KV-02 Kasatka. Run in Blender 4.3 with -- <scratch directory> <Models-FK>."""
import sys
from hashlib import sha256
from math import cos, sin, tau, pi
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix

sys.path.insert(0, str(Path(__file__).parent))
from vehicle import PALETTE, OUT, box, cylinder, export, start, tube, material, xyz, finish, lathe

PALETTE.update(night="272831", edge="3a4250", silk="c9b698", sand="ae9b81", lamp="ffdc74", scope="234566", sun="ffbd45",
               flame="ff791a", dark="12141a", tread="21222b", blue="80d7ee", nickel="838b98")
SIDES = (-1, 1)
AXLES = (-3.22, 0, 3.22)


def slab(loop, delta, color, bevel=.025):
    """Extruded convex armour panel, coordinates in the vehicle frame."""
    mesh = bmesh.new()
    rings = [[mesh.verts.new(xyz(tuple(a+side*b for a,b in zip(p,delta)))) for p in loop] for side in (0,1)]
    a,b = rings
    mesh.faces.new(a)
    mesh.faces.new(b)
    for i in range(len(a)):
        mesh.faces.new((a[i-1],a[i],b[i],b[i-1]))
    finish("Armour",mesh,color,bevel,1)


def platform():
    # Narrow keel leaves the inside faces of the tyres free. The raised sides
    # carry the engines and the deck, independently of the cockpit fairing.
    box((0,1.91,.1),(5.09,2.52,9.43),"ink",.54,segments=1)
    box((0,2.31,.1),(5.23,1.68,9.97),"night",.39,segments=1)
    box((0,3.54,.18),(6.1,1.11,9.19),"edge",.34,segments=1)
    box((0,4.12,1.88),(5.27,1.52,5.84),"night",.53,segments=1)
    box((0,4.85,2.07),(3.1,.39,4.33),"ink",.16)
    for k in range(10):
        box((0,5.1,.99+k*.305),(2.57,.087,.19),"edge",.018,.27,segments=1)
    # The long wedge under the windscreen narrows around the gun's optical sight.
    box((0,3.47,-3.66),(3.77,1.28,1.67),"ink",.23,segments=1)
    box((0,3.23,-4.26),(3.12,.86,1.94),"sand",.17,segments=1)
    box((0,3.81,-4.48),(2.81,.16,1.5),"silk",.065,-.34,segments=1)
    box((0,2.93,-5.27),(1.63,.93,.56),"ink",.18,segments=1)
    box((0,2.93,-5.51),(1.37,.68,.17),"edge",.062,segments=1)
    for x,r in ((-.28,.24),(.321,.161)):
        for j,c in enumerate(["dark","scope","blue"]):
            cylinder((x,2.93,-5.56-.048*j),(x,2.93,-5.62-.048*j),r*(1.-.33*j),c,16)
    for s in SIDES:
        def cheek(outline,z,depth,tint,b=.025):
            slab([(s*x,y,z) for x,y in outline],(0,0,depth),tint,b)
        def sideplate(outline,x,depth,tint,b=.025):
            slab([(s*x,y,z) for z,y in outline],(s*depth,0,0),tint,b)
        # Chamfered eyebrow and inset headlamp. An uninterrupted V reads at distance.
        cheek([(.65,3.64),(2.15,4.29),(2.87,3.67),(2.39,2.79),(1.21,2.45)],-5.06,2.08,"sand",.084)
        cheek([(.94,3.64),(2.19,4.19),(2.73,3.64),(2.35,3.11),(1.21,2.76)],-5.15,.22,"silk",.042)
        cheek([(1.02,3.42),(2.31,3.86),(2.58,3.57),(2.38,3.26),(1.19,2.91)],-5.22,.21,"dark",.036)
        cheek([(1.29,3.35),(2.25,3.68),(2.37,3.56),(2.27,3.4),(1.39,3.12)],-5.255,.08,"flame",.012)
        cheek([(1.39,3.33),(2.19,3.61),(2.24,3.52),(1.46,3.24)],-5.286,.052,"lamp",.008)
        cheek([(.86,2.74),(2.4,3.14),(2.27,2.81),(1.58,2.34),(.96,2.32)],-5.19,.47,"sand",.035)
        cheek([(.67,3.63),(2.18,4.29),(2.41,4.14),(1.08,3.44)],-5.19,1.66,"silk",.023)
        cheek([(.16,3.34),(.49,3.34),(.04,3.04),(.01,3.04)],-5.575,.045,"flame",.006)
        for x,y in [(2.18,3.97),(1.42,2.72),(2.45,3.17)]:
            cylinder((x*s,y,-5.17),(x*s,y,-5.23),.044,"iron",6)
        # Removable chin plates, tow loops and marker lights.
        cheek([(1.23,2.33),(2.29,2.64),(2.54,2.02),(2.11,1.17),(1.25,1.07)],-5.04,1.2,"edge",.08)
        box((1.87*s,1.94,-5.063),(.72,.19,.16),"dark",.033)
        box((1.87*s,1.94,-5.164),(.54,.075,.05),"lamp",.014)
        tube([(s*1.67,1.34,-5.02),(s*1.67,.99,-5.11),(s*1.83,.88,-5.12),
              (s*1.99,.99,-5.11),(s*1.99,1.34,-5.02)],.061,"nickel")
        # Six individual wheel arches, dark inner lips under the ivory faces.
        box((s*3.35,3.68,.22),(1.99,.87,8.85),"ink",.24,segments=1)
        for z in AXLES:
            cylinder((s*2.15,1.49,z),(s*3.35,1.49,z),.39,"iron",12)
            for x,width,y,height,c in [(2.48,1.88,3.05,.51,"dark"),(2.56,1.86,3.17,.46,"sand")]:
                sideplate([(z-1.6,y-.74),(z-.98,y+.16),(z+.98,y+.16),(z+1.6,y-.74),
                           (z+1.6,y-.27),(z+1.13,y+height),(z-1.13,y+height),(z-1.6,y-.27)],x,width,c,.035)
            for t in (-1,1):
                cylinder((s*4.4,3.417,z+t*.95),(s*4.455,3.417,z+t*.95),.05,"iron",6)
        sideplate([(-4.75,3.43),(-3.42,4.64),(-1.85,4.97),(3.02,4.91),(4.97,3.73),(4.52,3.54)],2.48,1.73,"night",.07)
        sideplate([(-3.95,3.68),(-3.08,4.59),(-1.14,4.78),(-.47,3.68)],4.19,.12,"edge",.038)
        for j in range(3):
            z=-3.96+.244*j
            sideplate([(z,3.57),(z+.151,3.57),(z+.44,3.88),(z+.29,3.88)],4.32,.052,"flame",.009)
        for j in range(7):
            z=1.04+j*.39
            sideplate([(z,3.75),(z-.24,4.45),(z+.025,4.45),(z+.26,3.75)],4.16,.11,"ink")
        # Turbine intake with recessed fan, cowling and spine.
        x=s*2.65
        for z,l,r,c in [(-1.65,5.83,.75,"ink"),(-1.91,.39,.79,"edge"),
                        (-1.98,.12,.713,"sand"),(-2.01,.128,.624,"dark")]:
            cylinder((x,4.77,z),(x,4.77,z+l),r,c,24,bevel=.024)
        for j in range(12):
            a=tau*j/12
            box((x+.379*cos(a),4.77+.379*sin(a),-2.026),(.38,.056,.108),"edge",.015,a+.47,(0,0,1),segments=1)
        cylinder((x,4.77,-2.06),(x,4.77,-2.19),.19,"iron",16,.077)
        # Rear heat exchangers and brake lamps.
        box((s*1.59,2.66,4.85),(2.47,1.67,.62),"dark",.16,segments=1)
        for j in range(5):
            box((s*1.56,2.13+j*.24,5.21),(2.1,.119,.23),"edge",.021,.17)
        box((s*3.41,3.56,4.83),(1.63,.63,.36),"edge",.1)
        box((s*3.41,3.56,5.02),(1.27,.22,.11),"park",.035)
        box((s*3.36,2.98,-4.92),(1.83,.42,1.63),"night",.12,segments=1)
        for j in range(3):
            box((s*(3.+j*.3),2.95,-5.76),(.16,.18,.061),"flame",.015,s*.28,(0,0,1))
        # Anchors for the hydraulic scissors.
        box((s*3.64,4.72,-.06),(.98,.95,1.44),"edge",.15)
        cylinder((s*3.64,4.86,-.91),(s*3.64,4.86,.79),.394,"ink",16)
        cylinder((s*3.64,4.86,-.95),(s*3.64,4.86,-.87),.255,"flame",12)
        # In flight these become two banks of flush gear doors.
        for z in AXLES:
            box((s*1.47,.65,z),(1.61,.3,2.93),"night",.14,segments=1)
            box((s*1.47,.483,z),(.78,.08,.28),"ink",.03)
            box((s*1.47,.433,z),(.49,.04,.11),"lamp",.01)
    # Canopy sill follows the section at y = 4.0. Two rear hoops
    # and a central spine support the opening hood.
    for y,rx,rz,r,c in [(3.94,1.857,2.225,.17,"ink"),(4.079,1.823,2.214,.073,"iron")]:
        tube([(rx*cos(tau*i/48),y,-1.99+rz*sin(tau*i/48)) for i in range(49)],r,c)
    for z,b in [(-1.25,1.),(-.97,.94)]:
        tube([(1.76*b*cos(pi*i/24),4.01+2.35*b*sin(pi*i/24),z) for i in range(25)],.108,"edge")
    box((0,6.26,-1.),(.7,.161,.63),"night",.048)
    box((0,6.29,-1.346),(.35,.082,.062),"lamp",.015)
    box((0,4.11,-3.59),(1.98,.27,.54),"dark",.095)
    for k in range(-4,5):
        box((.15*k,4.22,-3.84),(.09,.053,.08),"flame" if k%2 else "iron",.008)


def rack():
    box((0,0,0),(1.78,1.09,1.52),"edge",.17,segments=1)
    box((0,0,-.8),(1.72,1.06,.27),"ink",.11,segments=1)
    for x in (-.494,0,.494):
        for y in (-.228,.228):
            for d,r,c in [(.94,.209,"iron"),(.977,.18,"dark"),(1.,.12,"flame"),(1.05,.071,"sun")]:
                cylinder((x,y,-d+.062),(x,y,-d),r,c,12)


def rotor():
    # Tapered spar, swept back tip. Four blades stack into a narrow pack.
    box((0,0,.6),(.27,.115,1.15),"iron",.025)
    slab([(-.27,-.052,.83),(.25,-.052,.83),(.195,-.052,4.93),(-.24,-.052,5.03)],(0,.104,0),"ink")
    slab([(-.24,-.053,5.03),(.195,-.053,4.93),(.099,-.053,5.48),(-.24,-.053,5.56)],(0,.106,0),"flame")
    box((0,0,1.07),(.59,.133,.53),"edge",.02)
    cylinder((0,-.1,1.),(0,.1,1.),.097,"alloy",10)


def hub():
    for y,h,r,t,c in [(-.98,.34,.45,.79,"ink"),(-.64,.98,.84,.84,"night"),(.34,.18,.86,.75,"edge"),
                      (.52,.15,.65,.52,"flame"),(.67,.84,.277,.277,"iron"),(1.51,.19,.555,.443,"ink"),
                      (1.7,.1,.414,.311,"edge")]:
        cylinder((0,y,0),(0,y+h,0),r,c,16,t,bevel=.027)
    for i in range(8):
        a=tau*i/8
        rot=(0,1,0)
        box((.787*cos(a),-.143,-.787*sin(a)),(.21,.89,.53),"sand" if i%2==0 else "edge",.05,a,rot,segments=1)
        if i%2==0:
            for y in (-.41,.148):
                cylinder((.83*cos(a),y,-.83*sin(a)),(.924*cos(a),y,-.924*sin(a)),.067,"iron",6)


def wheel():
    lathe([(-.77,.68),(-.8,1.14),(-.669,1.35),(.66,1.35),(.816,1.17),(.824,.68)],32,"dark")
    lathe([(.784,.96),(.85,.98),(.85,1.03),(.8,1.056)],32,"tread")
    lathe([(.778,.72),(.884,.757),(.88,.866),(.818,.873)],32,"edge")
    cylinder((-.74,0,0),(.779,0,0),.764,"ink",32)
    for i in range(24):
        a=tau*i/24
        for s in SIDES:
            box((s*.371,1.389*cos(a),1.389*sin(a)),(.747,.192,.301),"tread",.042,a+s*.043,segments=1)
        if i%3==0:
            box((.788,.528*cos(a),.528*sin(a)),(.103,.391,.181),"night",.021,a,segments=1)
            cylinder((.836,.64*cos(a),.64*sin(a)),(.896,.64*cos(a),.64*sin(a)),.055,"nickel",6)
    cylinder((.798,0,0),(.917,0,0),.369,"iron",12,.328,.017)
    cylinder((.918,0,0),(.962,0,0),.285,"ink",12)
    cylinder((.96,0,0),(.993,0,0),.158,"flame",8)


def cannon(name, digest):
    # Keep elevation and traverse separate, bake the paint atlas into the game palette.
    path = Path(sys.argv[sys.argv.index("--")+2])/name/(name+".glb")
    if sha256(path.read_bytes()).hexdigest() != digest:
        raise ValueError(f"Expected Models-FK@f0e9aea {name}")
    for moving in (False, True):
        start()
        bpy.ops.import_scene.gltf(filepath=str(path))
        image = bpy.data.images["paint"]
        pixels = np.empty(len(image.pixels), dtype="float32")
        image.pixels.foreach_get(pixels)
        rgb = pixels.reshape(image.size[1],image.size[0],4)[:,:,:3]**(1/2.2)
        pivot = bpy.data.objects["Elevation"]
        pivot.rotation_euler = (0,0,0)
        pivot.rotation_quaternion = (1,0,0,0)
        bpy.context.view_layer.update()
        frame = Matrix.Rotation(-pi/2,4,"Z")
        if moving:
            frame = frame @ pivot.matrix_world.inverted()
        objs = list(bpy.context.scene.objects)
        selected = [(o,frame @ o.matrix_world) for o in objs if o.type=="MESH" and
                    (o.parent==pivot)==moving and not o.name.startswith("Serial")]
        for o, transform in selected:
            mesh = bmesh.new()
            mesh.from_mesh(o.data)
            mesh.transform(transform)
            mesh.normal_update()
            bmesh.ops.remove_doubles(mesh,verts=list(mesh.verts),dist=.00006)
            bmesh.ops.dissolve_limit(mesh,angle_limit=.32,verts=list(mesh.verts),edges=list(mesh.edges))
            uv = mesh.loops.layers.uv.active
            keys = {}
            for f in mesh.faces:
                u,v = f.loops[0][uv].uv
                r,g,b = rgb[round((v%1)*(image.size[1]-1)),round((u%1)*(image.size[0]-1))]
                color = ("blue" if o.name=="OpticalGlass" else "sun" if r>.55 and r>b*1.35 else
                         "nickel" if r>.47 else "iron" if r>.34 else "edge" if r>.24 else
                         "night" if r>.14 else "dark")
                f.material_index = keys.setdefault(color,len(keys))
            o.data.materials.clear()
            for key in keys:
                o.data.materials.append(material(key))
            mesh.normal_update()
            mesh.to_mesh(o.data)
            mesh.free()
            o.parent = None
            o.matrix_world = Matrix.Identity(4)
        for obj in objs:
            if all(obj != item[0] for item in selected):
                bpy.data.objects.remove(obj,do_unlink=True)
        export("kv_"+name.lower()+("_barrel" if moving else ""))


OUT.mkdir(parents=True,exist_ok=True)
for component in (platform, wheel, rotor, hub, rack):
    start()
    component()
    export("kv_"+component.__name__)
cannon("ZM223","b7ede630bede2e6beacebe1f18bf94b00a9dcf7cc677df9a96265cb3d7104255")
cannon("RM127","bb30e17440c86c009a01e03d036b92b27c99dae0edf5de2c31b5c9a980879fe1")
