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
from vehicle import PALETTE, OUT, box, cylinder, export, start, tube, material

PALETTE.update(night="30333f", edge="464d5a", silk="fff2da", sun="ffbd45",
               flame="ff791a", dark="11151d", blue="80d7ee", nickel="838b98")
SIDES = (-1, 1)
AXLES = (-3.22, 0, 3.22)


def platform():
    box((0, 1.8, 0), (5.66, 2.45, 9.55), "dark", .56, segments=1)
    box((0, 2.82, .25), (6.2, 2.8, 9.31), "night", .7, segments=1)
    box((0, 3.75, 1.57), (6.78, 1.48, 6.35), "edge", .48, segments=1)
    box((0, 4.49, 1.94), (4.9, 1.25, 4.67), "night", .53, segments=1)
    # Faceted apron around the lift for the central turret.
    box((0, 2.8, -4.23), (4.4, 1.6, 2.01), "silk", .48, segments=1)
    box((0, 2.43, -4.61), (2.43, 1.25, 1.47), "dark", .34, segments=1)
    box((0, 3.43, -4.46), (2.86, .51, 1.53), "ivory", .19, -.22, segments=1)
    box((0, 2.96, -5.26), (1.55, .4, .23), "night", .095)
    for i in range(-4, 5):
        box((i*.148, 2.95, -5.387), (.07, .24, .056), "iron", .012)
    for s in SIDES:
        for j in range(3):
            x = s*(.33+j*.51)
            box((x, .55, 1.8), (.44, .21, 4.2), "edge", .06)
        box((s*3.35, 3.52, .33), (1.87, 1.19, 8.33), "night", .37, segments=1)
        for z in AXLES:
            cylinder((s*2.15, 1.46, z), (s*3.35, 1.46, z), .39, "iron", 10)
            box((s*3.53, 3.19, z), (1.71, .31, 2.42), "silk", .09, segments=1)
            for k in SIDES:
                box((s*3.53, 2.86, z+k*1.345), (1.69, .31, .95), "silk", .09,
                    k*.93, segments=1)
            box((s*4.29, 3.65, z+.15), (.16, .43, 2.24), "edge", .07)
            for t in range(3):
                box((s*4.39, 3.64, z-.15+t*.31), (.06, .36, .18), "flame", .018, -.47)
        # Cheek lamps, carousel and outriggers.
        tilt = (0, 0, 1)
        for z, size, col in [(-4.26,(1.86,1.53,1.61),"silk"),(-5.058,(1.22,.55,.18),"dark"),
                             (-5.165,(.87,.19,.09),"sun")]:
            box((s*1.89, 2.94, z), size, col, .077, s*.24, tilt, segments=1)
        box((s*3.44, 2.66, -4.23), (1.92, 1.58, 1.4), "edge", .26, segments=1)
        box((s*3.35, 3.08, -4.86), (1.4, .23, 1.59), "dark", .08)
        box((s*1.52, 4.28, 1.39), (1.92, 1.84, 3.85), "ink", .37)
        x = s*2.73
        for z, length, r, col in [(-1.83,3.8,.89,"night"),(-1.97,.41,.92,"iron"),
                                  (-2.05,.26,.88,"flame"),(-2.093,.16,.76,"dark")]:
            cylinder((x,4.59,z),(x,4.59,z+length),r,col,16,bevel=.04)
        for j in range(12):
            a = tau*j/12
            box((x+.46*cos(a),4.59+.46*sin(a),-2.125),(.55,.088,.12),"edge",.02,a+.33,tilt,segments=1)
        cylinder((x,4.59,-2.16),(x,4.59,-2.29),.23,"nickel",12,.09)
        for j in range(8):
            box((s*2.12,4.62,2.+j*.3),(1.86,.19,.22),"iron",.04,.31)
        tube([(s*2.,3.55,-3.22),(s*2.28,4.38,-2.55),(s*1.83,6.12,-.33),
              (s*1.21,6.91,.37),(s*.09,7.23,.57)],.14,"edge")
        for j in range(5):
            box((s*1.48,2.2+j*.24,4.91),(1.9,.13,.23),"iron",.021,.17)
        box((s*3.49,3.52,4.47),(1.03,.22,.11),"park",.035)


def rack():
    box((0,0,0),(1.86,1.15,1.66),"night",.24,segments=1)
    box((0,0,-.8),(1.68,1.04,.27),"dark",.18,segments=1)
    for x in (-.49,0,.49):
        for y in (-.234,.234):
            cylinder((x,y,-.92),(x,y,-1.05),.199,"iron",10)
            cylinder((x,y,-1.05),(x,y,-1.19),.161,"flame",10,.07)


def rotor():
    # One blade, four hinged instances fold lengthwise down the vehicle.
    box((0,0,.57),(.25,.23,1.19),"nickel",.05)
    box((0,0,2.91),(.58,.14,4.53),"night",.054)
    box((0,0,4.92),(.6,.15,.57),"flame",.034)
    box((0,0,1.04),(.65,.21,.69),"edge",.059)
    for z in (.9,1.16):
        cylinder((0,-.13,z),(0,.14,z),.087,"alloy",8)


def hub():
    for y,h,r,t,c in [(-1.,.51,.49,.79,"ink"),(-.49,.89,.86,.75,"night"),(.4,.13,.78,.78,"flame"),
                      (.53,.35,.47,.42,"iron"),(.88,.64,.26,.26,"nickel"),(1.48,.21,.53,.42,"ink"),
                      (1.69,.13,.38,.28,"flame")]:
        cylinder((0,y,0),(0,y+h,0),r,c,12,t,bevel=.033)
    for i in range(8):
        a=tau*i/8
        box((.76*cos(a),-.08,-.76*sin(a)),(.22,.69,.49),"edge",.069,a,(0,1,0))


def wheel():
    for x, w, r, c in [(-.704,1.41,1.36,"dark"),(.662,.12,1.15,"rubber"),(.74,.08,.91,"iron"),
                        (.82,.05,.79,"ink"),(.86,.06,.47,"edge"),(.91,.065,.31,"flame")]:
        cylinder((x,0,0),(x+w,0,0),r,c,28,bevel=.041)
    for i in range(28):
        a = tau*i/28
        for s in SIDES:
            box((s*.371,1.389*cos(a),1.389*sin(a)),(.69,.192,.276),"tread",.044,a+s*.04,segments=1)
        if i%2==0:
            cylinder((.83,.62*cos(a),.62*sin(a)),(.91,.62*cos(a),.62*sin(a)),.067,"alloy",6)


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
