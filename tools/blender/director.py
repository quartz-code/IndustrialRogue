"""Moving BM-09 hardware, derived from IndustrialRogue e9955fd (exhaust and E-40).
Blender 4.3: blender -b --factory-startup --python-exit-code 1 -P tools/blender/director.py -- .local-test/bm09 ../Models-FK
The private source library is required only when rebuilding the geometry.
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
from vehicle import PALETTE, box, cylinder, material, start, xyz

OUT, SOURCES = [Path(arg).resolve() for arg in sys.argv[sys.argv.index("--") + 1:]]
PALETTE.update(
    garnet="923417", scarlet="f39e21", soot="191f2a", gold="ffca5b", copper="bd6226",
    bone="fbe0ad", ember="ff3983", steel="434956", black="10141c", lava="ffc0cb",
)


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
    # Convert the E-40 atlas into a single palette for the game's flat finish.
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
    image = bpy.data.images["mantle"]
    pixels = np.empty(len(image.pixels), dtype="float32")
    image.pixels.foreach_get(pixels)
    red = (pixels.reshape(image.size[1], image.size[0], 4)[:, :, 0]**(1/2.2)*255).astype('uint8')
    parts = {}
    basis = Matrix.Rotation(-math.pi/2, 4, "Z") @ Matrix.Scale(factor, 4)
    for obj in list(bpy.context.selected_objects):
        # The new skirts and armour cover the factory identification plaques.
        if obj.type != "MESH" or obj.name.startswith(("Identity", "Nameplate_")):
            bpy.data.objects.remove(obj, do_unlink=True)
            continue
        mesh = bmesh.new()
        mesh.from_mesh(obj.data)
        mesh.transform(basis @ obj.matrix_world)
        bmesh.ops.remove_doubles(mesh, verts=list(mesh.verts), dist=.00008)
        remove_small_parts(mesh)
        mesh.normal_update()
        limit = .815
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
                shader.inputs["Emission Color"].default_value = (1, .032, .18, 1)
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
    gun = source_model("E40", "86cc39481c2d90318a9551711bb4a03b6227ead3f7016c33437ce9bc975adcca", 1.15)
    for z, tip, radius, paint in [(-1.55,-1.571,.163,"copper"), (-1.57,-1.579,.144,"soot"), (-1.578,-1.589,.118,"lava")]:
        gun.append(cylinder((0,.628,z), (0,.628,tip), radius, paint, 6))
    emitter = bake("Quartz", gun)
    for side in (-1, 1):
        flues(side)
    bake("Stacks", [o for o in bpy.context.scene.objects if o != emitter])
    bpy.context.view_layer.update()
    for obj in bpy.context.scene.objects:
        print(obj.name, obj.dimensions[:])
    bpy.ops.export_scene.gltf(filepath=str(OUT/"bm09.glb"), export_format="GLB", export_texcoords=False,
                              export_vertex_color="MATERIAL", export_all_vertex_colors=False, export_animations=False,
                              export_cameras=False, export_lights=False)


build()
