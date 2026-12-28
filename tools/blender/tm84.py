"""Fit KesFoxG/Models-FK TM84/TM84.glb (f0e9aea) to the Zenit hammer socket."""
from bisect import bisect_right
from hashlib import sha256
from pathlib import Path
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).parent))
from vehicle import box, export, finish, start, xyz


# Match the atlas steels to baked comic finishes while keeping the TM-84
# chevrons and Zenit's orange weapon accents visible at driving distance.
def finish_for(name, center, rgb):
    r, _, b = rgb
    if name == "OpticalGlass":
        return "mint"
    if r > 200 and b < 120:
        return "safety"
    if name.startswith("Shield_") and center.x < 0 and r > 135:
        return "park"
    if name == "Barrel" and (-2.43 < center.x < -2.29 or center.x < -3.4 and 110 <= r < 130):
        return "park"
    if name == "Crown_1" and r > 135:
        return "amber"
    if name == "Sensor" and 110 <= r < 130:
        return "safety"
    return ("ink", "tread", "rubber", "iron", "alloy")[bisect_right((80, 111, 135, 155), r)]


def fit(co, name):
    # The game's node pitches as a whole around (0,.225,0), independently
    # of Ring. Preserve the rear sign at +.225 and the flash at -1.11.
    x, y, z = co
    depth = x * .154
    width = .20
    height = .179
    if x < -.78:
        depth = -.78 * .154 + (x+.78) * (1.11-.78*.154)/(3.805-.78)
    if name == "Barrel":
        width = height = .335
    if name in ("Sensor", "OpticalGlass"):
        depth -= .045
    return xyz((y*width, .225+(z-.85)*height, depth))


def islands(mesh):
    for first in mesh.verts:
        if first.tag:
            continue
        first.tag = True
        island = []
        todo = [first]
        while todo:
            point = todo.pop()
            island.append(point)
            for edge in point.link_edges:
                other = edge.other_vert(point)
                if not other.tag:
                    other.tag = True
                    todo.append(other)
        yield island


def simplify(obj, atlas, batches):
    mesh = bmesh.new()
    mesh.from_mesh(obj.data)
    mesh.transform(obj.matrix_world)
    bmesh.ops.remove_doubles(mesh, verts=list(mesh.verts), dist=.0001)
    if obj.name == "Barrel":
        # Welded end caps here otherwise leave an internal patch.
        joint = [f for f in mesh.faces if all(abs(v.co.x + 2.03) < .0001 for v in f.verts)]
        bmesh.ops.delete(mesh, geom=joint, context="FACES")
    uv = mesh.loops.layers.uv.active
    for island in islands(mesh):
        lo = Vector(min(v.co[i] for v in island) for i in range(3))
        hi = Vector(max(v.co[i] for v in island) for i in range(3))
        # Skip subpixel screw heads and washers. Keep the larger handle posts.
        if (hi-lo).length < .068:
            continue
        faces = {f for v in island for f in v.link_faces}
        colors = []
        for face in faces:
            u, v = sum((loop[uv].uv for loop in face.loops), Vector((0, 0))) / len(face.loops)
            colors.append(atlas[int(v*atlas.shape[0]), int(u*atlas.shape[1])])
        color = np.rint(np.median(colors, axis=0)**(1/2.2)*255).astype(int)
        paint = finish_for(obj.name, (lo+hi)*.5, color)
        important = (hi-lo).length > .75 or (obj.name == "Barrel" and hi.x < -3.4)
        if (paint, important) not in batches:
            batches[paint, important] = bmesh.new()
        batch = batches[paint, important]
        mapping = {v: batch.verts.new(fit(v.co, obj.name)) for v in island}
        for f in sorted(faces, key=lambda face: face.index):
            batch.faces.new([mapping[v] for v in f.verts])
    mesh.free()


def convert(path):
    if sha256(path.read_bytes()).hexdigest() != "e8fa7ab466ad6eef1eb6d2a0cda5b98921c6217bf71e614224834f4c9d35d2e2":
        raise ValueError("Expected Models-FK@f0e9aea TM84/TM84.glb")
    start()
    bpy.ops.import_scene.gltf(filepath=str(path))
    bpy.data.objects["Elevation"].rotation_quaternion.identity()
    bpy.context.view_layer.update()
    paint = bpy.data.images["paint"]
    pixels = np.empty(len(paint.pixels), dtype="float32")
    paint.pixels.foreach_get(pixels)
    atlas = pixels.reshape((paint.size[1], paint.size[0], 4))[:, :, :3]
    batches = {}
    for obj in list(bpy.context.scene.objects):
        if obj.type == "MESH" and obj.name != "Mount":
            simplify(obj, atlas, batches)
    start()
    for (tint, important), mesh in batches.items():
        mesh.normal_update()
        bmesh.ops.dissolve_limit(mesh, angle_limit=.39 if important else .81, verts=list(mesh.verts), edges=list(mesh.edges))
        bmesh.ops.triangulate(mesh, faces=list(mesh.faces))
        if any(not v.is_manifold for v in mesh.verts) or any(f.calc_area() <= 1e-10 for f in mesh.faces):
            raise ValueError(f"Invalid geometry in {tint}")
        finish(tint, mesh, tint)
    # Pad below the optional MK-I. Its footprint does not overlap the sight.
    box((0,.318,.09),(.19,.048,.155),"tread",.008)
    box((0,.335,.09),(.17,.013,.141),"alloy",.004)
    # The rear label in Service.component needs a plain face over the grille.
    box((0,.224,.220),(.136,.032,.006),"ink",0)
    # Carry the V-shaped maker's mark over from the flattened atlas.
    for side in (-1, 1):
        for wing in (-1, 1):
            box((.222*side,.187,.066+.006*wing),(.002,.026,.007),"safety",0,angle=.51*wing)
        for y, length in ((.194,.036), (.182,.024)):
            box((.222*side,y,.090+length/2),(.002,.006,length),"ivory",0)
    export("hammer")
    model = bpy.data.objects["hammer"].data
    tip = [v.co for v in model.vertices if v.co.y > 1.109]
    if len(model.loop_triangles) > 6200 or not tip:
        raise ValueError("Exceeded the arsenal budget or missed the muzzle")
    for axis, target in enumerate((0., 1.11, .225)):
        values = [point[axis] for point in tip]
        if abs(.5*(min(values)+max(values))-target) > .001:
            raise ValueError("Misaligned muzzle")


convert(Path(sys.argv[sys.argv.index("--")+2]).resolve())
