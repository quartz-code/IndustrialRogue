"""Generate ZN-07 running gear and cabin in Blender 4.x. Coordinates in metres, Y up, nose along -Z."""
import sys
from math import sin, cos, pi, tau
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector, Matrix

OUT = Path(sys.argv[sys.argv.index("--") + 1])
PALETTE = {
    "mint":"4cd7d0", "rubber": "222632", "tread": "30343e", "iron": "5e6876", "alloy": "a9b5b6",
    "ink": "181d28", "ivory": "f4e7c5", "safety": "efa22c", "amber": "d86624",
    "park": "e64e29", "bronze": "ad6635", "glass": "244050", "sky": "427384",
}
PALETTE.update(body="efa22c", wing="d86624", trim="f4e7c5", rim="efa22c")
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


def wheel(offroad=False):
    # Wheel centre is the pivot. Positive X is the exposed face.
    lathe([(-.257,.328),(-.28,.39),(-.272,.466),(-.246,.51),(-.213,.525),(.213,.525),
           (.246,.51),(.272,.466),(.28,.39),(.257,.328)],36,"rubber")
    for face in [-1,1]:
        lathe([(x*face,r) for x,r in [(.265,.327),(.296,.348),(.288,.369),(.252,.369)]],36,"tread")
        lathe([(x*face,r) for x,r in [(.265,.42),(.286,.425),(.289,.432),(.268,.438)]],36,"tread")
        for i in range(15 if offroad else 24):
            a = tau*(i+.32*face)/(15 if offroad else 24)
            rot = Matrix.Rotation(a,3,"X")
            # Tapered chevrons continue around the tyre shoulder.
            block = bmesh.new()
            for sign in (-1,1):
                for x,r,offset in [(.008,.504,0),(.008,.572,0),(.224,.558,.073),(.28,.495,.094),(.253,.46,.081)]:
                    block.verts.new(xyz(rot @ Vector((x*face,r,offset+(.078 if offroad else .048)*sign))))
            block.verts.ensure_lookup_table()
            for j in range(5):
                block.faces.new([block.verts[k] for k in (j,(j+1)%5,(j+1)%5+5,j+5)])
            for j in (0,5):
                block.faces.new([block.verts[j+k] for k in range(5)])
            finish("Tread",block,"tread",.008,1)
    cylinder((-.268,0,0),(.198,0,0),.335,"iron",36)
    lathe([(.188,.291),(.295,.296),(.303,.305),(.303,.331),(.254,.338),(.192,.332)],40,"rim")
    cylinder((.199,0,0),(.218,0,0),.299,"ink",36)
    for i in range(8):
        a = i*tau/8
        box((.235,.219*cos(a),.219*sin(a)),(.06,.172,.078),"rim",.012,a)
        cylinder((.286,.157*cos(a),.157*sin(a)),(.32,.157*cos(a),.157*sin(a)),.021,"alloy",6,bevel=.004)
    cylinder((.209,0,0),(.291,0,0),.206,"iron",24,bevel=.015)
    cylinder((.285,0,0),(.304,0,0),.128,"ink",18)
    cylinder((.296,0,0),(.345,0,0),.116,"rim",16,.089,.009)
    cylinder((.344,0,0),(.35,0,0),.057,"amber",6)
    if offroad:
        lathe([(.291,.389),(.3,.388),(.302,.411),(.29,.41)],36,"amber")
    for j in range(5):
        a = j*.106-.212
        box((.289,.46*cos(a),.46*sin(a)),(.012,.036,.027),"ivory",.002,a,segments=1)


def cab():
    box((0,1.261,-.5),(1.834,.517,1.594),"body",.093)
    box((0,1.317,-.5),(1.86,.084,1.598),"trim",.016)
    box((0,1.78,-.52),(1.806,.66,1.548),"ink",.105)
    box((0,1.785,-.52),(1.828,.511,1.574),"glass",.087)
    box((0,2.079,-.52),(1.948,.104,1.711),"ink",.045)
    box((0,2.147,-.52),(1.994,.123,1.773),"body",.047)
    box((0,2.208,-.52),(1.37,.062,1.27),"body",.024)
    row(box((-.558,2.238,-.52),(.072,.035,.97),"wing",.014),5,(.279,0,0))
    for z in [.27,-1.318]:
        box((0,1.787,z),(.054,.549,.059),"rubber",.016)
        twin(box((.756,1.783,z),(.048,.57,.055),"body"))
    twin(box((.913,1.786,-.154),(.056,.612,.07),"ink"))
    twin(box((.916,1.382,-.982),(.062,.178,.076),"iron"))
    twin(box((.946,1.434,-.276),(.055,.078,.208),"ink"))
    twin(box((.967,1.44,-.276),(.061,.039,.151),"alloy"))
    twin(box((.922,1.109,-.155),(.023,.663,.028),"ink"))
    twin(box((.923,1.365,-.52),(.023,.061,.612),"trim"))
    twin(box((.925,1.133,-.527),(.029,.244,.589),"ink"))
    twin(box((.929,1.793,-1.162),(.069,.561,.073),"body",.009,-.15))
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


def trail():
    wheel(True)


def hood():
    # Local origin on the hinge line, above the grille.
    box((0,.016,-.284),(1.54,.07,.566),"body",.028)
    box((0,-.021,-.284),(1.38,.025,.46),"ink",.011)
    for s in [-1,1]:
        box((s*.48,.056,-.28),(.084,.012,.51),"trim",.005)
        box((s*.52,-.04,-.277),(.034,.024,.418),"iron",.006)
        cylinder((s*.55,0,0),(s*.69,0,0),.035,"iron",14)
        for i in range(5):
            box((s*.235,.057,-.122-i*.055),(.26,.021,.027),"ink",.006,-.3)
    box((0,-.061,-.555),(1.49,.157,.052),"body",.017)
    for s in [-1,1]:
        box((s*.48,-.061,-.583),(.084,.153,.008),"trim",.002)
    box((0,.01,-.578),(.268,.072,.036),"ink",.011)
    box((0,.013,-.6),(.18,.034,.014),"alloy",.005)
    box((0,-.041,-.23),(.51,.012,.18),"amber",.005)
    for i in range(5):
        box(((i-2)*.09,-.05,-.23),(.04,.009,.13),"ink",.001,.41,(0,1,0))


def bolt(x,y,z):
    cylinder((x,y,z),(x,y+.018,z),.016,"alloy",6,bevel=.002)


def tube(path, radius, tint, sides=8):
    """Sweep a circular section with a transported normal, also used for the spring."""
    pts = [Vector(p) for p in path]
    bm = bmesh.new()
    rings = []
    for i, p in enumerate(pts):
        tangent = (pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized()
        n = tangent.orthogonal().normalized() if i==0 else (n-tangent*n.dot(tangent)).normalized()
        v = tangent.cross(n)
        rings.append([bm.verts.new(xyz(p+radius*(n*cos(tau*j/sides)+v*sin(tau*j/sides)))) for j in range(sides)])
    for a,b in zip(rings,rings[1:]):
        for j in range(sides):
            bm.faces.new([a[j-1],a[j],b[j],b[j-1]]).smooth=True
    for ring in [rings[0],rings[-1]]:
        bm.faces.new(ring)
    finish("Loom",bm,tint,0)


def socket(x,y,z,r,paint):
    cylinder((x,y,z),(x,y+.011,z),r,"ink",16)
    cylinder((x,y+.011,z),(x,y+.022,z),r*.84,paint,12,bevel=.002)
    cylinder((x,y+.022,z),(x,y+.026,z),r*.46,"iron",6)


def engine(boost=False):
    box((0,-.074,0),(.531,.103,.33),"rubber",.019)
    box((0,-.018,0),(.505,.089,.323),"iron",.016)
    for s in [-1,1]:
        for j in range(4):
            z=-.126+j*.084
            box((.219*s,-.011,z),(.096,.117,.075),"ink",.012)
            tube([(.251*s,-.044,z),(.283*s,-.026,z),(.294*s,.025,z),(.275*s,.063,z),(.209*s,.066,z)],.013,"bronze")
            cylinder((.251*s,.064,z),(.267*s,.064,z),.018,"alloy",10)
        for z in [-.145,.145]:
            box((s*.24,-.087,z),(.094,.052,.082),"alloy",.008)
            bolt(s*.269,-.061,z)
        for radius,depth,paint in [(.065,.176,"rubber"),(.047,.19,"alloy"),(.028,.196,"iron"),(.015,.201,"safety")]:
            cylinder((s*.152,-.024,-.152),(s*.152,-.024,-depth),radius,paint,16)
    if boost:
        # Split transverse induction housings and two exposed impellers.
        for s in [-1,1]:
            x=s*.133
            box((x,.04,0),(.207,.118,.322),"park",.03)
            for i in range(5):
                box((x,.102,.069+i*.019),(.148,.013,.009),"iron",.002)
            for r,y,col in [(.114,.112,"ink"),(.106,.13,"alloy"),(.092,.132,"rubber")]:
                cylinder((x,y-.025,-.045),(x,y,-.045),r,col,28,bevel=.003)
            for i in range(10):
                a=tau*i/10
                box((x+.056*cos(a),.138,-.045-.056*sin(a)),(.06,.012,.021),"amber",.004,a+.58,(0,1,0))
            cylinder((x,.132,-.045),(x,.15,-.045),.033,"iron",16)
            tube([(s*.21,.099,.125),(s*.26,.124,.125),(s*.266,.125,.057),(s*.224,.104,.01)],.016,"rubber")
        box((0,.086,.092),(.064,.062,.157),"ink",.009)
        socket(0,.121,.11,.027,"mint")
    else:
        # Longitudinal top manifold, cast orange heads and four feed pipes.
        for s in [-1,1]:
            x=s*.156
            box((x,.063,0),(.163,.112,.328),"safety",.023)
            box((x,.119,-.025),(.125,.009,.175),"amber",.004)
            for i in range(6):
                box((x,.126,-.094+i*.027),(.091,.011,.014),"ink",.003,-.18)
            socket(x,.118,.11,.036,"alloy")
            for z in [-.14,.136]:
                bolt(x-.057*s,.118,z)
            tube([(s*.223,.08,-.13),(s*.241,.128,-.143),(s*.183,.135,-.143),(s*.096,.134,-.143),(s*.056,.071,-.12)],.009,"park" if s>0 else "rubber")
        box((0,.064,0),(.136,.117,.314),"ink",.023)
        for j in range(4):
            z=-.1+.066*j
            tube([(-.082,.071,z),(-.066,.116,z),(-.042,.129,z),(.042,.129,z),(.066,.116,z),(.082,.071,z)],.018,"alloy",10)
    box((0,.038,-.18),(.139,.061,.022),"rubber",.006)
    for s in [-1,1]:
        cylinder((.058*s,.04,-.19),(.058*s,.04,-.198),.006,"alloy",6)


def mk2():
    engine(True)


def battery(plus=False):
    box((0,-.031,0),(.338,.176,.3),"sky" if plus else "rubber",.021)
    for y in [-.096,.036]:
        box((0,y,0),(.356,.023,.321),"iron",.006)
    box((0,.062,0),(.357,.04,.32),"ink",.01)
    for j in range(6):
        x=-.133+.053*j
        box((x,-.027,-.15),(.028,.113,.017),"amber" if plus else "iron",.004)
        box((x,.084,.013),(.043,.008,.102),"sky" if plus else "iron",.002)
    for s in [-1,1]:
        x=s*.123
        box((x,.093,.104),(.081,.028,.08),"park" if s>0 else "sky",.006)
        socket(x,.106,.104,.033,"alloy")
        tube([(x,.124,.104),(s*.159,.13,.067),(s*.161,.126,-.062),(s*.135,.088,-.106)],.009,"park" if s>0 else "alloy")
        box((s*.101,.109,0),(.018,.055,.036),"alloy",.004)
        box((s*.082,.116,.104),(.024,.009,.006),"ivory",.001)
        if s>0: box((s*.082,.116,.104),(.006,.009,.024),"ivory",.001)
    box((0,.131,0),(.221,.032,.039),"safety",.009)
    for i in range(7):
        box(((i-3)*.018,.147,0),(.009,.005,.033),"rubber",.001)
    box((0,.089,-.094),(.222,.018,.062),"iron",.007)
    for j in range(5):
        box((-.08+j*.04,.1,-.094),(.03,.008,.038),"mint" if plus or j<3 else "ink",.002)
    box((0,.089,.111),(.12,.012,.049),"safety",.003)
    for j in range(3):
        box((-.036+j*.035,.097,.111),(.014,.006,.04),"ink",.001,.31,(0,1,0))
    if plus:
        for x in [-.122,.122]:
            box((x,-.026,-.168),(.032,.15,.014),"safety",.004)


def cell():
    battery(True)


def cooler(dual=False):
    box((0,-.051,0),(.345,.11,.362),"rubber",.021)
    for j in range(18):
        box((-.152+j*.018,.014,0),(.008,.025,.338),"alloy",.001)
    for s in [-1,1]:
        box((.164*s,.019,0),(.027,.087,.367),"iron",.006)
        box((0,.027,s*.165),(.31,.048,.024),"sky",.006)
        for z in [-.143,.143]:
            socket(s*.152,.058,z,.02,"safety")
        tube([(s*.106,-.06,-.164),(s*.147,-.053,-.195),(s*.158,.049,-.195),(s*.136,.071,-.16),(s*.1,.046,-.155)],.014,"bronze")
    if dual:
        # Split core with separate end tanks and two small guarded fans.
        for side in (-1,1):
            box((.164*side,.073,0),(.026,.036,.28),"mint",.006)
            x=side*.078
            box((x,.045,0),(.15,.041,.29),"iron",.007)
            for i in range(10):
                box((x,.071,(i-4.5)*.029),(.132,.02,.012),"alloy",.002)
            cylinder((x,.08,0),(x,.091,0),.075,"ink",24)
            for j in range(7):
                a=j*tau/7
                box((x+.039*cos(a),.101,-.039*sin(a)),(.057,.014,.026),"mint",.004,a+.48,(0,1,0))
            tube([(x+.072*cos(i*tau/24),.114,.072*sin(i*tau/24)) for i in range(25)],.006,"alloy")
            socket(x,.112,0,.022,"safety")
            for z in (-.122,.122):
                box((x,.089,z),(.14,.02,.018),"sky",.003)
        box((0,.102,-.14),(.11,.009,.038),"mint",.002)
        for x in (-.02,0,.02):
            box((x,.108,-.14),(.01,.006,.029),"ink",.001,.4,(0,1,0))
        return
    cylinder((0,.028,0),(0,.049,0),.147,"ink",32)
    for i in range(9):
        a=i*tau/9
        box((.08*cos(a),.07,-.08*sin(a)),(.102,.027,.039),"alloy",.008,a+.48,(0,1,0))
    for r in [.144,.103,.058]:
        tube([(r*cos(i*tau/32),.099,r*sin(i*tau/32)) for i in range(33)],.005,"iron")
    for a in [pi/4,-pi/4]:
        box((0,.105,0),(.41,.014,.016),"rubber",.004,a,(0,1,0))
    cylinder((0,.05,0),(0,.122,0),.047,"amber",16,bevel=.005)
    socket(0,.121,0,.027,"alloy")


def dual():
    cooler(True)


def strut():
    # +X faces out, zero is the axle centre.
    for x,r,col in [(.022,.243,"rubber"),(.043,.219,"alloy"),(.052,.185,"iron"),(.069,.125,"ink"),(.088,.094,"safety"),(.113,.063,"iron")]:
        cylinder((-.042,0,0),(x,0,0),r,col,32,bevel=.006)
    for j in range(8):
        a=tau*j/8
        y,z=.151*sin(a),.151*cos(a)
        cylinder((.051,y,z),(.079,y,z),.021,"alloy",6,bevel=.003)
        cylinder((.078,y,z),(.081,y,z),.011,"ink",6)
    for s in [-1,1]:
        tube([(-.094,-.114,s*.41),(.017,-.167,s*.322),(.027,-.148,s*.134)],.031,"iron")
        box((-.055,-.113,s*.393),(.122,.091,.092),"rubber",.013)
    box((.035,.13,.191),(.158,.129,.117),"amber",.024)
    cylinder((.026,.155,.19),(.026,.59,.19),.042,"alloy",16)
    for y in [.216,.526]:
        cylinder((.026,y,.19),(.026,y+.03,.19),.097,"ink",16,bevel=.006)
    tube([(.026+.078*cos(i*tau/16),.24+.29*i/96,.19+.078*sin(i*tau/16)) for i in range(97)],.014,"safety")
    tube([(-.07,.371,-.31),(.013,.401,-.272),(.038,.332,-.155),(.053,.184,-.098)],.015,"rubber")
    box((.048,.163,-.137),(.089,.12,.099),"park",.014)


def armor():
    box((0,0,0),(1.212,.435,.074),"ink",.034)
    for i in [-1,0,1]:
        x=i*.394
        box((x,0,.048),(.374,.389,.072),"safety" if not i else "iron",.035)
        for s in [-1,1]:
            for t in [-1,1]:
                cylinder((x+s*.138,.118*t,.084),(x+s*.138,.118*t,.1),.019,"alloy",6)
        for j in range(3):
            box((x+(j-1)*.063,0,.089),(.033,.185,.012),"ink",.003,-.44,(0,0,1))


if __name__ == "__main__":
    for component in [wheel,cab,trail,hood,engine,mk2,battery,cell,cooler,dual,armor,strut]:
        start()
        component()
        export(component.__name__)
