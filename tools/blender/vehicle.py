"""Generate ZN-07 running gear and cabin in Blender 4.x. Coordinates in metres, Y up, nose along -Z."""
import sys
from math import sin, cos, pi, tau
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector, Matrix

OUT = Path(sys.argv[sys.argv.index("--") + 1])
PALETTE = {
    "rubber": "222632", "tread": "30343e", "iron": "5e6876", "alloy": "a9b5b6",
    "ink": "181d28", "ivory": "f4e7c5", "safety": "efa22c", "amber": "d86624",
    "park": "e64e29", "bronze": "ad6635", "glass": "244050", "sky": "427384",
}
MATERIALS = {}


def srgb(n):
    v = n/255
    return (v/12.92) if v <= .04045 else ((v+.055)/1.055)**2.4


def material(name):
    if name not in MATERIALS:
        color = tuple(srgb(v) for v in bytes.fromhex(PALETTE[name])) + (1.,)
        mat = bpy.data.materials.new(name)
        mat.diffuse_color = color
        mat.use_nodes = True
        mat.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = color
        MATERIALS[name] = mat
    return MATERIALS[name]


def xyz(p):
    return Vector((p[0], -p[2], p[1]))


def start():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATERIALS.clear()


def finish(name, mesh, paint, bevel=0, segments=2):
    bmesh.ops.recalc_face_normals(mesh, faces=list(mesh.faces))
    dest = bpy.data.meshes.new(name)
    mesh.to_mesh(dest)
    mesh.free()
    dest.materials.append(material(paint))
    obj = bpy.data.objects.new(name, dest)
    bpy.context.collection.objects.link(obj)
    if bevel:
        edge = obj.modifiers.new("Edge radius", "BEVEL")
        edge.width, edge.segments = bevel, segments
        edge.limit_method = 'ANGLE'
        edge.angle_limit = .47
        edge.harden_normals = True
        obj.modifiers.new("Face normals", "WEIGHTED_NORMAL")
    return obj


def box(pos, size, tint, bevel=.008, angle=0, axis=(1, 0, 0), **kwargs):
    bm = bmesh.new()
    verts = bmesh.ops.create_cube(bm, size=1)["verts"]
    bmesh.ops.scale(bm, vec=(size[0],size[2],size[1]), verts=verts)
    if angle:
        bmesh.ops.rotate(bm, cent=(0,0,0), matrix=Matrix.Rotation(angle,3,xyz(axis)), verts=verts)
    bmesh.ops.translate(bm, vec=xyz(pos), verts=verts)
    return finish("Panel", bm, tint, bevel, **kwargs)


def cylinder(a, b, r, tint, n=20, taper=None, bevel=0):
    a, b = xyz(a), xyz(b)
    bm = bmesh.new()
    orient = (b-a).to_track_quat("Z", "Y").to_matrix().to_4x4()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=n, radius1=r, radius2=taper or r,
                          depth=(b-a).length, matrix=Matrix.Translation((a+b)*.5) @ orient)
    for f in bm.faces:
        f.smooth = len(f.verts)==4 and n>=16
    return finish("Fitting", bm, tint, bevel)


def lathe(profile, n, tint):
    bm = bmesh.new()
    rings = [[bm.verts.new(xyz((x,cos(tau*i/n)*r,sin(tau*i/n)*r))) for i in range(n)]
             for x,r in profile]
    for k,row in enumerate(rings):
        for j in range(n):
            f = bm.faces.new([row[j-1],row[j],rings[k-1][j],rings[k-1][j-1]])
            f.smooth = True
    return finish("Rim", bm, tint)


def twin(obj):
    mod = obj.modifiers.new("Cab symmetry", "MIRROR")
    mod.use_axis[0] = True
    return obj


def row(obj, n, step):
    mod = obj.modifiers.new("Spacing", "ARRAY")
    mod.use_relative_offset = False
    mod.use_constant_offset = True
    mod.count = n
    mod.constant_offset_displace = xyz(step)


def wheel():
    # Wheel centre is the pivot. Positive X is the exposed face.
    lathe([(-.257,.328),(-.28,.39),(-.272,.466),(-.246,.51),(-.213,.525),(.213,.525),
           (.246,.51),(.272,.466),(.28,.39),(.257,.328)],36,"rubber")
    for face in [-1,1]:
        lathe([(x*face,r) for x,r in [(.265,.327),(.296,.348),(.288,.369),(.252,.369)]],36,"tread")
        lathe([(x*face,r) for x,r in [(.265,.42),(.286,.425),(.289,.432),(.268,.438)]],36,"tread")
        for i in range(24):
            a = tau*(i+.22*face)/24
            rot = Matrix.Rotation(a,3,"X")
            # Tapered chevrons continue around the tyre shoulder.
            block = bmesh.new()
            for sign in (-1,1):
                for x,r,offset in [(.008,.504,0),(.008,.572,0),(.224,.558,.073),(.28,.495,.094),(.253,.46,.081)]:
                    block.verts.new(xyz(rot @ Vector((x*face,r,offset+.048*sign))))
            block.verts.ensure_lookup_table()
            for j in range(5):
                block.faces.new([block.verts[k] for k in (j,(j+1)%5,(j+1)%5+5,j+5)])
            for j in (0,5):
                block.faces.new([block.verts[j+k] for k in range(5)])
            finish("Tread",block,"tread",.008,1)
    cylinder((-.268,0,0),(.198,0,0),.335,"iron",36)
    lathe([(.188,.291),(.295,.296),(.303,.305),(.303,.331),(.254,.338),(.192,.332)],40,"safety")
    cylinder((.199,0,0),(.218,0,0),.299,"ink",36)
    for i in range(8):
        a = i*tau/8
        box((.235,.219*cos(a),.219*sin(a)),(.06,.172,.078),"iron",.012,a)
        cylinder((.286,.157*cos(a),.157*sin(a)),(.32,.157*cos(a),.157*sin(a)),.021,"alloy",6,bevel=.004)
    cylinder((.209,0,0),(.291,0,0),.206,"iron",24,bevel=.015)
    cylinder((.285,0,0),(.304,0,0),.128,"ink",18)
    cylinder((.296,0,0),(.345,0,0),.116,"safety",16,.089,.009)
    cylinder((.344,0,0),(.35,0,0),.057,"amber",6)
    for j in range(5):
        a = j*.106-.212
        box((.289,.46*cos(a),.46*sin(a)),(.012,.036,.027),"ivory",.002,a,segments=1)


def cab():
    box((0,1.261,-.5),(1.834,.517,1.594),"safety",.093)
    box((0,1.317,-.5),(1.86,.084,1.598),"amber",.016)
    box((0,1.78,-.52),(1.806,.66,1.548),"ink",.105)
    box((0,1.785,-.52),(1.828,.511,1.574),"glass",.087)
    box((0,2.079,-.52),(1.948,.104,1.711),"ink",.045)
    box((0,2.147,-.52),(1.994,.123,1.773),"safety",.047)
    box((0,2.208,-.52),(1.37,.062,1.27),"amber",.024)
    row(box((-.558,2.238,-.52),(.072,.035,.97),"safety",.014),5,(.279,0,0))
    for z in [.27,-1.318]:
        box((0,1.787,z),(.054,.549,.059),"rubber",.016)
        twin(box((.756,1.783,z),(.048,.57,.055),"safety"))
    twin(box((.913,1.786,-.154),(.056,.612,.07),"ink"))
    twin(box((.916,1.382,-.982),(.062,.178,.076),"iron"))
    twin(box((.946,1.434,-.276),(.055,.078,.208),"ink"))
    twin(box((.967,1.44,-.276),(.061,.039,.151),"alloy"))
    twin(box((.922,1.109,-.155),(.023,.663,.028),"ink"))
    twin(box((.923,1.365,-.52),(.023,.061,.612),"ivory"))
    twin(box((.925,1.133,-.527),(.029,.244,.589),"ink"))
    twin(box((.929,1.793,-1.162),(.069,.561,.073),"safety",.009,-.15))
    # Front protective visor, mirror support and roof work lights.
    twin(cylinder((.9,1.804,-1.08),(1.238,1.765,-1.194),.028,"iron",10))
    twin(cylinder((.908,1.628,-1.086),(1.228,1.739,-1.191),.019,"ink",8))
    twin(box((1.232,1.834,-1.173),(.245,.351,.103),"ink",.047))
    twin(box((1.232,1.834,-1.117),(.205,.307,.029),"sky",.012))
    twin(box((1.232,1.834,-1.227),(.18,.049,.008),"amber",.003))
    box((0,2.046,-1.429),(1.43,.107,.116),"iron",.017)
    for x in [.235,.485]:
        twin(box((x,2.06,-1.503),(.215,.12,.064),"ink",.014))
        twin(box((x,2.059,-1.54),(.184,.082,.022),"ivory",.01))
    # Nose with a recessed radiator and two nested sets of lights.
    box((0,.711,-1.731),(1.839,.757,.216),"ink",.081)
    box((0,1.156,-1.498),(1.836,.208,.539),"safety",.069,.136)
    twin(box((.26,1.262,-1.501),(.125,.013,.434),"ivory",.006,.136))
    frame = box((0,.823,-1.821),(1.135,.542,.12),"iron",0)
    tool = box((0,.823,-1.821),(.962,.416,.281),"ink",0)
    tool.hide_render = True
    cut = frame.modifiers.new("Radiator cut-out","BOOLEAN")
    cut.object = tool
    cut.operation = 'DIFFERENCE'
    cut.solver = 'EXACT'
    edge = frame.modifiers.new("Rolled lip","BEVEL")
    edge.width = .021
    edge.segments = 2
    row(box((0,.66,-1.851),(.948,.028,.049),"iron",.005,.34),7,(0,.053,0))
    box((0,.812,-1.879),(.232,.211,.028),"ink",.009)
    for side in (-1,1):
        box((side*.034,.819,-1.9),(.035,.14,.012),"safety",.003,side*-.498,(0,0,1))
    twin(box((.73,.844,-1.813),(.34,.485,.182),"rubber",.042))
    twin(cylinder((.731,.915,-1.9),(.731,.915,-1.948),.134,"alloy",24,bevel=.012))
    twin(cylinder((.731,.915,-1.949),(.731,.915,-1.96),.11,"ivory",24))
    twin(box((.732,.704,-1.916),(.215,.065,.028),"amber",.012))
    box((0,.394,-1.828),(2.176,.252,.283),"iron",.053)
    box((0,.401,-1.978),(.672,.157,.028),"ink",.01)
    twin(box((.681,.387,-1.917),(.214,.304,.197),"rubber",.038))
    for i in range(2):
        twin(cylinder((.993,.354+i*.088,-1.962),(.993,.354+i*.088,-1.979),.026,"alloy",6))
    # Wiper arms and access hatches.
    for x in (-.674,.106):
        cylinder((x,1.556,-1.346),(x+.189,1.652,-1.346),.013,"iron",8)
        box((x+.317,1.662,-1.358),(.52,.021,.022),"ink",.005,.126,(0,0,1))


def export(name):
    # Apply factory modifiers once, then merge by finish for compact GLB transfer.
    bpy.context.view_layer.update()
    graph = bpy.context.evaluated_depsgraph_get()
    baked = []
    original = list(bpy.context.scene.objects)
    for item in original:
        if item.hide_render:
            continue
        model = bpy.data.meshes.new_from_object(item.evaluated_get(graph))
        obj = bpy.data.objects.new(item.name,model)
        bpy.context.collection.objects.link(obj)
        baked.append(obj)
    for item in original:
        bpy.data.objects.remove(item, do_unlink=True)
    for obj in baked:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = baked[0]
    bpy.ops.object.join()
    part = baked[0]
    part.name = name
    part.data.calc_loop_triangles()
    print(name,len(part.data.loop_triangles),"triangles")
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+".glb")),export_format="GLB",
                              export_texcoords=False,export_animations=False,export_cameras=False)


for component in [wheel,cab]:
    start()
    component()
    export(component.__name__)
