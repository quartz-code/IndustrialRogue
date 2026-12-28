"""Blender 4.3.2 • литейная королева Бурмалда. Запуск из корня игры, результат в .local-test."""
import math
from math import cos, sin, pi
from pathlib import Path
from collections import defaultdict

import bpy
import bmesh
from mathutils import Vector, Matrix

bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path('.local-test/burmalda')
out.mkdir(parents=True, exist_ok=True)
# In the modelling space +Y faces the viewer. The glTF exporter maps this to -Z.
ink, iron, steel = '141522', '2A2B38', '596073'
ruby, red, flash = '721C35', 'BE2C31', 'EA4A31'
copper, gold, light, bone, fire = '925032', 'EFA540', 'FFDB86', 'FFE7B7', 'FF4812'
batches = defaultdict(lambda: ([], [], []))
part = 'Throne'


def solid(vertices, faces, color, bevel):
    verts, indices, colors = batches[part, bevel]
    i = len(verts)
    verts.extend(vertices)
    indices.extend([i + k for k in face] for face in faces)
    colors.extend([color] * len(faces))


def loft(rows, color, bevel=.012):
    n = len(rows[0])
    faces = [list(range(n)), list(range((len(rows)-1)*n, len(rows)*n))]
    for j in range(len(rows)-1):
        for i in range(n):
            a, b = j*n+i, j*n+(i+1) % n
            faces.append([a, b, b+n, a+n])
    solid(sum(rows, []), faces, color, bevel)


def plate(points, front, depth, color, bevel=.009):
    loft([[(x, y, z) for x, z in points] for y in (front-depth, front)], color, bevel)


def shell(levels, color, sides=12, bevel=.012):
    rows = []
    for z, w, d, x, y in levels:
        rows.append([(x+w*sin(2*pi*i/sides), y+d*cos(2*pi*i/sides), z) for i in range(sides)])
    loft(rows, color, bevel)


def tube(a, b, r, color, n=10, bevel=.006, top=None):
    a, b = Vector(a), Vector(b)
    rot = (b-a).to_track_quat('Z', 'Y')
    loft([[p+rot@Vector((width*cos(2*pi*i/n), width*sin(2*pi*i/n), 0)) for i in range(n)]
          for p, width in ((a, r), (b, top or r))], color, bevel)


def bar(a, b, w, d, color, bevel=.009):
    a, b = Vector(a), Vector(b)
    rot = (b-a).to_track_quat('Z', 'Y')
    loft([[p+rot@Vector((w*u*.5, d*v*.5, 0)) for u, v in [(-1,-1),(1,-1),(1,1),(-1,1)]]
          for p in (a, b)], color, bevel)


def disc(x, y, z, r, d, color, n=16, bevel=.008):
    tube((x,y-d,z), (x,y,z), r, color, n, bevel)


def disk(z, r, h, color):
    tube((0,0,z), (0,0,z+h), r, color, 24, .01)


def joint(x, y, z, r):
    for k, col in enumerate([iron, copper, gold, ink, fire]):
        disc(x, y + k*.022, z, r*(1-k*.19), .135 if k == 0 else .03, col, 10, .004)


# Recessed turntable, gilded bands, crenellated front shield and two control yokes.
for base, radius, height, paint in [(0,1.005,.09,ink),(.09,.95,.08,copper),(.17,.91,.08,iron),
                                    (.23,.93,.045,gold),(.275,.89,.14,ruby),(.415,.91,.05,ink)]:
    disk(base, radius, height, paint)
for i in range(20):
    a = 2*pi*i/20
    tube((.965*sin(a),.965*cos(a),.075),(.965*sin(a),.965*cos(a),.11),.027,steel,6,.003)

for s in (-1, 1):
    def panel(points, front, depth, color, bevel=.009):
        plate([(s*x,z) for x,z in points],front,depth,color,bevel)

    panel([(.02,.12),(.59,.22),(.94,.61),(.89,.81),(.27,.58),(.02,.62)],.851,.32,ink,.02)
    panel([(.02,.19),(.59,.27),(.9,.62),(.86,.74),(.27,.54),(.02,.60)],.91,.10,ruby)
    panel([(.15,.43),(.91,.83),(.78,.57),(.14,.28)],.967,.078,gold)
    panel([(.18,.435),(.78,.72),(.71,.61),(.18,.355)],.99,.04,red)
    for i in range(3):
        x=.32+i*.136
        disc(s*x,.95,.246+i*.038,.024,.05,gold,6,.003)
    bar((s*.58,.32,.32),(s*.82,.71,.99),.16,.19,iron)
    tube((s*.79,.58,.67),(s*.93,.76,.98),.06,copper)
    tube((s*.93,.76,.98),(s*.83,.81,1.27),.056,ink)
    joint(s*.9,.84,.83,.135)
    # Back pennants drape over the engine, bordered in brass.
    for j in range(3):
        x=.24+j*.32
        a,b,c=(s*x,-.285,1.91),(s*(x+.17),-.77,1.04),(s*(x+.3),-1.11,.10+.13*j)
        bar(a,b,.352,.075,red if j==1 else ruby)
        bar(b,c,.375,.075,red if j==1 else ruby)
        if j==2:
            for u,v in [(a,b),(b,c)]:
                tube(Vector(u)+Vector((.135*s,0,0)),Vector(v)+Vector((.135*s,0,0)),.038,gold)
joint(0,1.01,.385,.24)

# Mechanical waist and a cuirass of overlapping red enamel bands.
part = 'Cuirass'
shell([(.34,.58,.44,0,0),(.86,.43,.315,0,0),(1.54,.74,.40,0,-.055),(1.84,.7,.335,0,-.065),
       (2.02,.29,.26,0,0)],ink)
for j in range(4):
    z=.47+.174*j
    r=.53-.049*j+.023*j*j
    shell([(z,r,.36,0,0),(z+.18,r+.042,.415,0,0)],copper if j==0 else iron)
    for s in (-1,1):
        panel([(.0,z-.045),(r*.86,z+.14),(r*.84,z+.235),(0,z+.1)],.44-.012*j,.235,ruby if j%2 else red)
        panel([(.0,z-.04),(r*.86,z+.145),(r*.86,z+.174),(.0,z+.005)],.455-.012*j,.03,gold)
shell([(1.1,.52,.414,0,0),(1.51,.815,.51,0,0),(1.75,.71,.449,0,-.03),(1.88,.5,.38,0,0)],red)
for s in (-1,1):
    panel([(0,1.13),(.44,1.3),(.77,1.72),(.65,1.8),(.09,1.47)],.49,.22,ruby)
    panel([(.02,1.19),(.5,1.44),(.8,1.81),(.56,1.64),(.07,1.38)],.525,.08,copper)
    panel([(.02,1.25),(.48,1.49),(.74,1.77),(.54,1.67),(.02,1.39)],.549,.034,gold)
    panel([(.09,1.51),(.77,1.86),(.64,1.95),(.12,1.715)],.48,.2,ink)
    panel([(.08,1.59),(.58,1.82),(.61,1.91),(.11,1.704)],.506,.04,light)
    # Broad upper arms, overlapping epaulettes and piston bracers.
    a,b,c=Vector((s*.81,-.02,1.73)),Vector((s*1.096,.15,1.06)),Vector((s*.89,.72,1.109))
    tube(a,b,.212,iron,12,.013)
    tube(a.lerp(b,.55),a.lerp(b,.78),.232,copper)
    for i in range(3):
        z=1.36+i*.174
        x=s*(1.015-.066*i)
        shell([(z,.355,.375,x,0),(z+.18,.29,.326,x,0),(z+.286,.11,.24,x-s*.042,0)],ruby if i==0 else red,10)
        shell([(z-.015,.366,.385,x,0),(z+.05,.35,.37,x,0)],gold if i!=1 else copper,10,.006)
    panel([(.62,1.84),(1.29,1.71),(1.396,2.1),(1.05,1.932),(.76,2.0)],.174,.4,iron)
    panel([(.72,1.873),(1.30,1.805),(1.375,2.061),(1.269,1.952)],.192,.065,gold)
    joint(s*.902,.408,1.816,.143)
    tube(b,c,.168,iron)
    tube(b.lerp(c,.13),b.lerp(c,.72),.251,red,10,.012,.191)
    for t,col,r in [(.09,gold,.247),(.53,copper,.23),(.716,gold,.212),(.801,ink,.173)]:
        tube(b.lerp(c,t),b.lerp(c,t+.078),r,col)
    for dx in (-.11,.11):
        tube(b.lerp(c,.135)+Vector((dx,0,.207)),b.lerp(c,.65)+Vector((dx,0,.16)),.041,steel)
    bar((s*.893,.668,1.12),(s*.873,.876,1.118),.26,.253,iron,.025)
    for j in range(4):
        z=1.005+j*.067
        bar((s*.985,.808,z),(s*.94,.924,z),.075,.061,steel)
        bar((s*.94,.922,z),(s*.818,.932,z-.012),.054,.058,iron)
    bar((s*.786,.69,1.185),(s*.76,.855,1.143),.106,.102,copper)
joint(0,.596,1.525,.236)
plate([(-.09,1.55),(0,1.721),(.09,1.55),(0,1.369)],.618,.031,fire)
plate([(-.035,1.55),(0,1.642),(.035,1.55),(0,1.45)],.635,.023,light)
shell([(1.79,.396,.32,0,-.03),(2.01,.472,.365,0,-.05)],copper)
disk(1.945,.389,.15,ink)

# Turbine diadem, raised centre tooth and articulated temple cables.
part = 'Diadem'
disc(0,-.153,2.4,.639,.17,ink,28)
# A secondary hot ring keeps the crest legible as the vehicle passes the player.
for y, radius, paint in [(-.385,.515,copper),(-.425,.433,iron),(-.457,.308,red),(-.48,.239,gold),(-.51,.17,ink),(-.545,.112,fire)]:
    disc(0,y+.075,2.4,radius,.085,paint,14)
disc(0,-.12,2.4,.597,.05,gold,28)
disc(0,-.09,2.4,.55,.04,ruby,28)
for i in range(-7,8):
    a=math.radians(i*13.8)
    h=.92 + (.11 if i%2==0 else -.022) + (.16 if i==0 else 0)
    def ray(poly, front, depth, col):
        plate([(sin(a)*z+cos(a)*x, 2.4+cos(a)*z-sin(a)*x) for x,z in poly],front,depth,col,.007)
    ray([(-.066,.53),(-.088,h-.145),(0,h),(.088,h-.145),(.066,.53)],-.135,.13,copper)
    ray([(-.049,.56),(0,h-.065),(.049,.56)],-.257,.023,gold)
    ray([(-.059,.55),(-.074,h-.145),(0,h-.021),(.074,h-.145),(.059,.55)],-.101,.054,gold)
    ray([(-.038,.534),(-.044,h-.183),(0,h-.078),(.044,h-.183),(.038,.534)],-.082,.025,red if i%2==0 else ink)
    ray([(-.017,.552),(0,h-.155),(.017,.552)],-.068,.02,light)
    disc(.592*sin(a),-.048,2.4+.592*cos(a),.024,.044,ink,8,.003)
for s in (-1,1):
    for j in range(3):
        curve=[(s*(.33+.075*j),.015,2.57),(s*(.413+.094*j),.029,2.244),
               (s*(.40+.085*j),.265,2.028),(s*(.29+.091*j),.474,1.851-.049*j)]
        for k,(a,b) in enumerate(zip(curve,curve[1:])):
            tube(a,b,.055,iron if j==1 else ink)
            tube(Vector(a).lerp(Vector(b),.735),Vector(a).lerp(Vector(b),.943),.063,gold if k!=1 else copper,10,.003)

# Carved ivory faceplate, gold brow, black enamel inset and two glowing eye slits.
part = 'Mask'
shell([(1.998,.134,.129,0,.187),(2.106,.266,.256,0,.122),(2.39,.423,.399,0,.033),
       (2.68,.407,.355,0,.016),(2.875,.304,.23,0,0),(2.945,.113,.113,0,0)],ink,16)
shell([(2.004,.088,.108,0,.303),(2.09,.194,.211,0,.243),(2.303,.325,.247,0,.216),
       (2.464,.309,.159,0,.23)],bone,12,.006)
for s in (-1,1):
    joint(.388*s,.28,2.368,.122)
    panel([(.04,2.041),(.206,2.105),(.346,2.333),(.386,2.535),(.26,2.426),(.172,2.182)],.374,.204,copper)
    panel([(.097,2.063),(.186,2.105),(.306,2.338),(.274,2.405),(.133,2.232)],.399,.14,light)
    panel([(.183,2.295),(.34,2.377),(.285,2.244),(.204,2.164)],.427,.118,red,.004)
    panel([(0,2.403),(.332,2.55),(.324,2.374),(.123,2.296),(0,2.338)],.475,.211,ink)
    panel([(.039,2.364),(.287,2.441),(.226,2.367),(.103,2.34)],.488,.029,fire,.003)
    panel([(.087,2.365),(.243,2.416),(.197,2.38)],.494,.011,light,.001)
    panel([(.007,2.417),(.378,2.614),(.313,2.491),(.036,2.382)],.492,.14,gold,.004)
    panel([(.004,2.496),(.415,2.777),(.367,2.634),(.006,2.421)],.462,.172,red)
    panel([(.0,2.557),(.137,2.673),(.389,2.86),(.315,2.684),(.0,2.454)],.416,.216,ruby)
    panel([(.048,2.622),(.358,2.849),(.23,2.827),(.047,2.709)],.393,.206,gold)
    panel([(.0,2.197),(.134,2.186),(.045,2.218),(.0,2.207)],.471,.053,ruby,.002)
    panel([(.0,2.173),(.074,2.191),(.0,2.188)],.468,.05,copper,.001)
    disc(s*.339,.379,2.154,.056,.073,gold,8,.004)
    panel([(.34,2.13),(.392,2.034),(.34,1.913),(.288,2.034)],.374,.053,fire)
loft([[(0,.518,2.231),(.06,.471,2.25),(0,.414,2.26),(-.06,.471,2.25)],
      [(0,.524,2.401),(.03,.468,2.409),(0,.421,2.403),(-.03,.468,2.409)]],bone,.004)
plate([(0,2.37),(-.143,2.654),(0,3.012),(.143,2.654)],.471,.265,gold)
plate([(0,2.458),(-.092,2.661),(0,2.894),(.092,2.661)],.481,.054,ruby)
plate([(0,2.529),(-.054,2.672),(0,2.81),(.054,2.672)],.503,.026,fire)
plate([(0,2.625),(-.022,2.682),(0,2.752),(.022,2.682)],.51,.017,light,.003)

def linear(hexcolor):
    values = [int(hexcolor[i:i+2],16)/255 for i in (0,2,4)]
    return [v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4 for v in values] + [1.0]


def finish():
    bronze = bpy.data.materials.new('Kiln enamel')
    bronze.use_nodes=True
    tree=bronze.node_tree
    bsdf=tree.nodes['Principled BSDF']
    bsdf.inputs['Roughness'].default_value=.43
    bsdf.inputs['Metallic'].default_value=.24
    colors=tree.nodes.new('ShaderNodeVertexColor')
    colors.layer_name='Pigment'
    tree.links.new(colors.outputs[0],bsdf.inputs['Base Color'])
    coal=bpy.data.materials.new('Embers')
    coal.use_nodes=True
    coal_bsdf=coal.node_tree.nodes['Principled BSDF']
    coal_bsdf.inputs['Base Color'].default_value=linear(fire)
    coal_bsdf.inputs['Emission Color'].default_value=linear('FF4706')
    coal_bsdf.inputs['Emission Strength'].default_value=2.3
    total=0
    for key in dict.fromkeys(k[0] for k in batches):
        combined=bmesh.new()
        palette=[ink,iron,steel,ruby,red,flash,copper,gold,light,bone,fire]
        for (name,width),(verts,faces,paint) in batches.items():
            if name!=key:
                continue
            mesh=bpy.data.meshes.new('Blank')
            mesh.from_pydata(verts,[],faces)
            for poly,hexcolor in zip(mesh.polygons,paint):
                poly.material_index=palette.index(hexcolor)
            bm=bmesh.new()
            bm.from_mesh(mesh)
            bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
            bmesh.ops.bevel(bm,geom=list(bm.edges),offset=width,segments=1,affect='EDGES',clamp_overlap=True)
            bm.to_mesh(mesh)
            bm.free()
            combined.from_mesh(mesh)
            bpy.data.meshes.remove(mesh)
        bmesh.ops.triangulate(combined,faces=list(combined.faces))
        bmesh.ops.dissolve_degenerate(combined,edges=list(combined.edges),dist=.00001)
        bmesh.ops.recalc_face_normals(combined,faces=list(combined.faces))
        assert not any(e for e in combined.edges if not e.is_manifold),key
        mesh=bpy.data.meshes.new(key)
        combined.to_mesh(mesh)
        combined.free()
        mesh.materials.append(bronze)
        mesh.materials.append(coal)
        attr=mesh.color_attributes.new(name='Pigment',type='BYTE_COLOR',domain='CORNER')
        paints=[linear(c) for c in palette]
        for face in mesh.polygons:
            color=face.material_index
            for k in face.loop_indices:
                attr.data[k].color=paints[color] if palette[color]!=fire else [1,1,1,1]
            face.material_index=int(palette[color]==fire)
        obj=bpy.data.objects.new(key,mesh)
        bpy.context.scene.collection.objects.link(obj)
        if key=='Mask':
            pivot=Vector((0,.03,2.08))
            mesh.transform(Matrix.Translation(-pivot))
            obj.location=pivot
        mesh.update()
        assert all(p.area>1e-11 for p in mesh.polygons),key
        total+=len(mesh.loop_triangles)
        print(key,len(mesh.loop_triangles))
    assert 5000<total<55000,total
    print('Burmalda triangles',total)
    bpy.ops.export_scene.gltf(filepath=str(out/'regent.glb'),export_yup=True,export_format='GLB',export_animations=False,
                              export_vertex_color='ACTIVE',export_cameras=False,export_lights=False)


finish()
