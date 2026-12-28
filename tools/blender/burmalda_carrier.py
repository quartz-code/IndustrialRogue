"""Burmalda's foundry carrier. Run with Blender 4.3.2 from the project root.

blender -b --factory-startup --python-exit-code 1 -P tools/blender/burmalda_carrier.py -- .local-test/carrier ../Models-FK
Requires KesFoxG/Models-FK f0e9aea. The output is self-contained.
"""
from hashlib import sha256
from pathlib import Path
import math
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix

sys.path.insert(0, str(Path(__file__).parent))
from vehicle import PALETTE, box, cylinder, finish, material, start, xyz

OUT, SOURCES = [Path(arg).resolve() for arg in sys.argv[sys.argv.index("--") + 1:]]
PALETTE.update(
    garnet="892334", scarlet="cf382a", soot="191f2a", gold="f5ac42", copper="995328",
    bone="fbe0ad", ember="ff5014", steel="434956", black="10141c", lava="ffb24c",
)


def extrude(points, offset, paint, bevel=0):
    """Prismatic, bevelled plate. Points are on its visible front face."""
    bm = bmesh.new()
    front = [bm.verts.new(xyz(p)) for p in points]
    back = [bm.verts.new(v.co + xyz(offset)) for v in front]
    bm.faces.new(front)
    bm.faces.new(back)
    for i in range(len(front)):
        bm.faces.new([front[i-1], front[i], back[i], back[i-1]])
    return finish("Plate", bm, paint, bevel, 1)


def crown(center, size, normal):
    x, y, z = center
    outline = [(-.48, .26), (-.21, .025), (0, .43), (.21, .025), (.48, .26), (.34, -.23), (-.34, -.23)]
    bar = [(-.33, -.28), (.33, -.28), (.30, -.36), (-.30, -.36)]
    for contour in (outline, bar):
        extrude([(x+a*size*normal[2], y+b*size, z-a*size*normal[0]) for a, b in contour],
                tuple(-.02*v for v in normal), "gold", .003)


def blade():
    # Separate facets fold around the central shield. The cold lower edge takes the wear.
    for side in (-1, 1):
        def panel(outline, lift, depth, paint, radius=0):
            front = [(side*x, y, -4.43+x*.345+y*.22-lift) for x, y in outline]
            extrude(front, (0, 0, depth), paint, radius)
        panel([(0, .36), (2.14, .36), (2.22, 1.41), (2.03, 1.62), (.57, 1.62), (0, 1.84)], 0, .18, "soot", .034)
        panel([(.1, .45), (2.04, .45), (2.12, 1.36), (1.96, 1.54), (.58, 1.54), (.1, 1.68)], .024, .045, "garnet", .018)
        panel([(.33, .86), (2.075, .86), (2.12, 1.36), (1.96, 1.54), (.58, 1.54), (.33, 1.63)], .046, .045, "scarlet", .016)
        panel([(.04, .31), (2.19, .31), (2.17, .54), (0, .54)], .08, .14, "iron", .015)
        panel([(.5, 1.51), (2.015, 1.51), (2.07, 1.44), (.5, 1.44)], .067, .036, "gold")
        panel([(1.8, .56), (2.16, .56), (2.11, 1.4), (1.74, 1.4)], .08, .09, "soot", .012)
        for k in range(3):
            y = .57+.245*k
            panel([(1.86, y), (2.105, y+.105), (2.10, y+.224), (1.85, y+.118)], .104, .04, "gold")
        for x in (.46, 1.10, 1.59):
            panel([(x-.06, .56), (x+.06, .56), (x+.03, 1.36), (x-.08, 1.36)], .081, .11, "copper", .02)
        for x in (.32, .85, 1.38, 1.91):
            panel([(x-.16, .55), (x+.14, .55), (x+.05, .115), (x-.065, .115)], .155, .24, "steel", .02)
            panel([(x-.143, .365), (x+.1, .365), (x+.045, .115), (x-.065, .115)], .172, .092, "alloy", .008)
            z = -4.53+x*.345
            cylinder((side*x, .46, z), (side*x, .46, z-.062), .043, "soot", 6)
        for x in (.73, 1.49):
            cylinder((side*x, .86, -3.1), (side*x, .85, -4.18+x*.35), .16, "steel", 10)
    # Armour the angled nose between the two headlights.
    box((0, 1.744, -2.61), (.714, .125, 1.443), "soot", .034, -.205, segments=1)
    for i in range(6):
        z = -3.065+.163*i
        y = 1.813+(z+2.61)*.207
        box((0, y, z), (.596, .092, .103), "steel", .015, .15, segments=1)
        box((0, y-.039, z-.063), (.53, .047, .03), "ember", 0)
    for side in (-1, 1):
        box((side*.383, 1.782, -2.611), (.061, .098, 1.38), "gold", .013, -.205, segments=1)
    for radius, z, color in [(.63, -4.384, "steel"), (.556, -4.437, "copper"), (.511, -4.477, "soot")]:
        extrude([(x*radius, 1.235+y*radius, z) for x, y in
                 [(-1., .51), (-.58, .91), (.58, .91), (1., .51), (.8, -.52), (0, -1.13), (-.8, -.52)]],
                (0, 0, .26 if color == "steel" else .09), color, .027)
    crown((0, 1.255, -4.512), .835, (0, 0, -1))


def armor(side):
    # A scalloped, layered apron leaves the lower half of the tracks exposed.
    for i in range(5):
        z = -2.43+i*1.218
        def applique(points, depth, thickness, color, bevel=0):
            extrude([(side*depth, y, z+t) for t, y in points], (-side*thickness, 0, 0), color, bevel)
        foot = .855 if i in (0, 4) else .75
        applique([(-.61, 1.66), (.59, 1.66), (.52, foot+.105), (-.45, foot), (-.6, foot+.175)],
                 1.792, .13, "soot", .028)
        applique([(-.56, 1.575), (.55, 1.575), (.47, foot+.185), (-.41, foot+.082), (-.54, foot+.217)],
                 1.845, .083, "scarlet" if i%2 == 0 else "garnet", .027)
        applique([(-.395, foot+.12), (.447, foot+.204), (.445, foot+.266), (-.405, foot+.19)],
                 1.865, .038, "gold")
        for k in (-1, 1):
            box((side*1.818, 1.58, z+k*.36), (.142, .245, .15), "steel", .014, segments=1)
            cylinder((side*1.86, 1.55, z+k*.36), (side*1.913, 1.55, z+k*.36), .053, "bone", 6)
        if i == 2:
            crown((side*1.877, 1.234, z), .554, (side, 0, 0))
        else:
            for j in range(3):
                t = -.285+j*.177
                applique([(t, 1.12), (t+.115, 1.12), (t+.225, 1.389), (t+.11, 1.389)], 1.86, .037, "soot")
    box((side*1.657, 1.718, .012), (.378, .122, 6.24), "black", .034, segments=1)
    box((side*1.694, 1.793, .018), (.273, .065, 6.072), "copper", .025, segments=1)
    # Shoulder for the swivelling E-40. Two knees carry its mass into the hull.
    x = side*1.537
    box((x, 1.87, -1.65), (1.046, .294, 1.373), "steel", .072, segments=1)
    for z in (-2.03, -1.27):
        extrude([(side*xx, yy, z) for xx, yy in [(1.52, 1.87), (2.035, 1.87), (1.79, 1.357), (1.48, 1.357)]],
                (0, 0, .124), "garnet", .022)
    for base, radius, height, paint in [(1.978, .54, .123, "soot"), (2.082, .515, .053, "gold"), (2.13, .442, .11, "steel")]:
        cylinder((x, base, -1.65), (x, base+height, -1.65), radius, paint, 16)


def flues(side):
    # Twin slanted stacks sit inside an armoured plenum at the rear.
    box((side*1.174, 2.184, 2.401), (.942, .637, 1.54), "soot", .115, segments=1)
    box((side*1.18, 2.203, 2.401), (.985, .346, 1.564), "garnet", .072, segments=1)
    for j in range(6):
        box((side*1.678, 2.199, 1.912+j*.19), (.03, .216, .088), "steel", .009, .28, segments=1)
    for j, height in enumerate((3.472, 4.005)):
        z = 2.029+j*.702
        def ring(bottom, top, r, paint, tip=None):
            def p(y):
                return (side*(1.189+(y-2.452)*.227), y, z+(y-2.45)*.097)
            cylinder(p(bottom), p(top), r, paint, 12, tip)
        ring(2.416, height, .215, "black")
        ring(2.394, height-.532, .337, "steel", .263)
        ring(2.489, 2.565, .344, "copper")
        ring(height-.598, height-.473, .302, "garnet")
        ring(height-.495, height-.452, .305, "gold")
        for k in range(3):
            y = height-.415+k*.075
            ring(y, y+.029, .218, "ember")
        ring(height-.227, height-.01, .246, "steel", .314)
        ring(height-.08, height, .32, "copper")
        ring(height-.009, height+.008, .254, "black")
        ring(height+.01, height+.017, .187, "ember")
        ring(height+.018, height+.024, .129, "black")
    box((side*.497, 2.095, 2.491), (.447, .292, 1.38), "steel", .052, segments=1)
    for k in range(7):
        box((side*.497, 2.239, 2.0+k*.16), (.366, .095, .086), "soot", .009, .21, segments=1)


def paint_for(name, red, pos):
    # Convert the two atlases into a single palette for the game's flat finish.
    if name.startswith(("Headlights", "Indicators", "PhaseBand", "TailLights", "Status")):
        return "ember"
    if name == "WhiteCore":
        return "lava"
    if name == "CutCrystal":
        return "scarlet" if pos.x < 0 else "gold"
    if name in ("PrismMantle", "SplitVanes", "AftCarapace"):
        if red < 104:
            return "soot"
        if red < 158:
            return "steel"
        return "bone" if name != "AftCarapace" else "garnet"
    if name == "Iris":
        return "gold" if red > 109 else "soot"
    if name.startswith(("Interface", "EncapsulatedCore", "TitaniumDetails")):
        return "steel" if red > 91 else "soot"
    if name.startswith(("Track", "Carriers", "Return")):
        return "steel" if red > 65 else "soot"
    if name.startswith(("Road", "Drive", "Idler")):
        if abs(pos.x) > 1.555:
            return "copper"
        return "steel" if abs(pos.x) > 1.49 else "black"
    if name in ("Glacis", "Bow", "ClosedHatches", "Stern"):
        return "garnet" if red > 93 else "soot"
    if name.startswith("LampCages"):
        return "iron"
    return "steel" if red > 110 else "soot"


def remove_small_parts(mesh):
    # Subpixel screw heads are expensive after normal splits. Keep full, connected islands.
    tiny = []
    for first in mesh.verts:
        if first.tag:
            continue
        first.tag = True
        island = [first]
        for v in island:
            for edge in v.link_edges:
                other = edge.other_vert(v)
                if not other.tag:
                    other.tag = True
                    island.append(other)
        if all((v.co-first.co).length < .038 for v in island):
            tiny.extend(island)
    bmesh.ops.delete(mesh, geom=tiny, context="VERTS")


def source_model(name, digest, factor):
    file = SOURCES/name/(name+".glb")
    if sha256(file.read_bytes()).hexdigest() != digest:
        raise ValueError(f"Expected Models-FK@f0e9aea {file.name}")
    bpy.ops.import_scene.gltf(filepath=str(file))
    image = bpy.data.images["olive" if name == "Volk_GK06" else "mantle"]
    pixels = np.empty(len(image.pixels), dtype="float32")
    image.pixels.foreach_get(pixels)
    red = (pixels.reshape(image.size[1], image.size[0], 4)[:, :, 0]**(1/2.2)*255).astype('uint8')
    parts = {}
    basis = Matrix.Rotation(-math.pi/2, 4, "Z") @ Matrix.Scale(factor, 4)
    for obj in list(bpy.context.selected_objects):
        # The new skirts and armour cover the factory identification plaques.
        if obj.type != "MESH" or obj.name.startswith(("Identity", "Wolf_", "Nameplate_")):
            bpy.data.objects.remove(obj, do_unlink=True)
            continue
        mesh = bmesh.new()
        mesh.from_mesh(obj.data)
        mesh.transform(basis @ obj.matrix_world)
        bmesh.ops.remove_doubles(mesh, verts=list(mesh.verts), dist=.00008)
        remove_small_parts(mesh)
        mesh.normal_update()
        limit = .36 if obj.name.startswith(("Road", "Drive", "Idler")) else .815
        bmesh.ops.dissolve_limit(mesh, angle_limit=limit, verts=list(mesh.verts), edges=list(mesh.edges))
        uv = mesh.loops.layers.uv.active
        for face in mesh.faces:
            loop = face.loops[0]
            u, v = loop[uv].uv
            value = red[round(v*(image.size[1]-1)), round(u*(image.size[0]-1))]
            key = paint_for(obj.name, value, face.calc_center_median())
            face.material_index = parts.setdefault(key, len(parts))
        obj.data.materials.clear()
        for key in parts:
            obj.data.materials.append(material(key))
        mesh.to_mesh(obj.data)
        mesh.free()
        obj.parent = None
        obj.matrix_world = Matrix.Identity(4)
    return list(bpy.context.selected_objects)


def bake(name, objects):
    # Single vertex-coloured mesh per pivot. Only heat and lenses need their own surface.
    dg = bpy.context.evaluated_depsgraph_get()
    merged = bmesh.new()
    colors = merged.loops.layers.color.new("Paint")
    for obj in objects:
        evaluated = obj.evaluated_get(dg)
        mesh = evaluated.data
        verts = [merged.verts.new(evaluated.matrix_world @ v.co) for v in mesh.vertices]
        for poly in mesh.polygons:
            mat = mesh.materials[poly.material_index]
            points = [verts[i] for i in poly.vertices]
            if merged.faces.get(points):
                continue
            face = merged.faces.new(points)
            face.material_index = int(mat.name in ("ember", "lava"))
            for loop in face.loops:
                loop[colors] = tuple(c/255 for c in bytes.fromhex(PALETTE[mat.name]))+(1.,)
    for obj in objects:
        bpy.data.objects.remove(obj, do_unlink=True)
    bmesh.ops.triangulate(merged, faces=list(merged.faces))
    merged.verts.index_update()
    unique = set()
    bad = []
    for f in merged.faces:
        key = tuple(sorted(v.index for v in f.verts))
        if f.calc_area() < 1.e-10 or key in unique:
            bad.append(f)
        unique.add(key)
    if bad:
        bmesh.ops.delete(merged, geom=bad, context="FACES")
    mesh = bpy.data.meshes.new(name)
    merged.to_mesh(mesh)
    merged.free()
    mesh.color_attributes.active_color_index = 0
    mesh.color_attributes.render_color_index = 0
    for key in ("Forged", "Heated"):
        mat = bpy.data.materials.get(key)
        if not mat:
            mat = bpy.data.materials.new(key)
            mat.use_nodes = True
            shader = mat.node_tree.nodes["Principled BSDF"]
            node = mat.node_tree.nodes.new('ShaderNodeVertexColor')
            node.layer_name = 'Paint'
            mat.node_tree.links.new(node.outputs["Color"], shader.inputs["Base Color"])
            shader.inputs["Roughness"].default_value = .51
            shader.inputs["Metallic"].default_value = .28
            if key == "Heated":
                shader.inputs["Emission Color"].default_value = (1, .095, .012, 1)
                shader.inputs["Emission Strength"].default_value = 1.37
        mesh.materials.append(mat)
    if mesh.validate():
        raise ValueError(f"Invalid geometry in {name}")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    print(name, len(mesh.loop_triangles), "triangles")
    return obj


def build():
    start()
    OUT.mkdir(parents=True, exist_ok=True)
    source_model("Volk_GK06", "29bde7480275303edd63c55ff2453180529eef0836a48289e278841e66a1978e", 1)
    blade()
    cylinder((0, 1.832, .38), (0, 1.94, .38), 1.062, "steel", 24)
    cylinder((0, 1.888, .38), (0, 1.919, .38), 1.075, "copper", 24)
    for side in (-1, 1):
        armor(side)
        flues(side)
        for k in range(6):
            z = -2.05+k*.82
            cylinder((side*1.52, .42, z), (side*1.574, .42, z), .223, "soot", 12)
            cylinder((side*1.572, .42, z), (side*1.597, .42, z), .132, "copper", 8)
            cylinder((side*1.596, .42, z), (side*1.611, .42, z), .069, "steel", 6)
        box((side*1.16, 1.335, 3.407), (.727, .841, .168), "garnet", .062, segments=1)
        for k in range(3):
            box((side*1.16, 1.149+k*.167, 3.501), (.537, .074, .07), "soot", .013, segments=1)
        box((side*1.16, 1.644, 3.5), (.544, .069, .059), "ember", .008, segments=1)
    box((0, 1.225, 3.454), (1.339, .984, .15), "steel", .078, segments=1)
    box((0, 1.225, 3.532), (1.226, .872, .064), "soot", .03, segments=1)
    crown((0, 1.225, 3.581), .874, (0, 0, 1))
    body = bake("Carrier", list(bpy.context.scene.objects))
    gun = source_model("E40", "86cc39481c2d90318a9551711bb4a03b6227ead3f7016c33437ce9bc975adcca", 1.15)
    for z, tip, radius, paint in [(-1.55, -1.571, .163, "copper"), (-1.57, -1.579, .144, "soot"), (-1.578, -1.589, .118, "lava")]:
        gun.append(cylinder((0, .628, z), (0, .628, tip), radius, paint, 6))
    left = bake("EmitterL", gun)
    right = left.copy()
    right.name = "EmitterR"
    bpy.context.collection.objects.link(right)
    for emitter, side in ((left, -1), (right, 1)):
        emitter.parent = body
        emitter.location = xyz((side*1.537, 2.24, -1.65))
    bpy.context.view_layer.update()
    total = sum(len(o.data.loop_triangles) for o in bpy.context.scene.objects)
    print("Combined triangle count", total)
    if total > 85000 or abs(body.dimensions.x-4.435) > .01:
        raise ValueError("Check geometry budget and blade width")
    for v in body.data.vertices:
        x, y, z = v.co
        if abs(x) < 1.17 and -1.4 < y < .7 and z > 1.9401:
            raise ValueError("Regent's mounting area obstructed")
    bpy.ops.export_scene.gltf(filepath=str(OUT/"carrier.glb"), export_format='GLB', export_texcoords=False,
                              export_vertex_color='MATERIAL', export_all_vertex_colors=False, export_animations=False, export_cameras=False, export_lights=False)


build()
