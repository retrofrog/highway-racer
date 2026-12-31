"""Shared modelling helpers. Blender +Y is the front of a car; +Z is up."""
import math, os, sys
import bpy, bmesh
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()


MATS = {}


def mat(name, color=(1, 1, 1), rough=0.5, metal=0.0, emit=0.0):
    if name in MATS:
        return MATS[name]
    m = bpy.data.materials.new(name)
    if not m.node_tree:
        m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    rgba = (*color, 1)
    b.inputs['Base Color'].default_value = rgba
    b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = metal
    if emit:
        b.inputs['Emission Color'].default_value = rgba
        b.inputs['Emission Strength'].default_value = emit
    MATS[name] = m
    return m


def finish(bm, name, mats, angle=35, recalc=True):
    """Turn a bmesh into an object with smooth faces and sharp creases."""
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    if recalc:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(0) < math.radians(angle)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def rbox(size, at, m, bevel=0.02, seg=2, rot=None, name='box'):
    """Box with rounded edges."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    b = min(bevel, min(size) * 0.45)
    if b > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=b, offset_type='OFFSET',
                        segments=seg, profile=0.5, affect='EDGES')
    if rot:
        bmesh.ops.rotate(bm, verts=bm.verts, matrix=rot)
    bmesh.ops.translate(bm, vec=at, verts=bm.verts)
    return finish(bm, name, [m])


def lathe(profile, m, axis='X', seg=24, at=(0, 0, 0), name='lathe', angle=35, flip=False):
    """Revolve (offset, radius) pairs around an axis."""
    bm = bmesh.new()
    rings = []
    for off, r in profile:
        ring = []
        for i in range(seg if r > 1e-6 else 1):
            a = 2 * math.pi * i / seg
            c, s = r * math.cos(a), r * math.sin(a)
            o = -off if flip else off
            v = {'X': (o, c, s), 'Y': (c, o, s), 'Z': (c, s, o)}[axis]
            ring.append(bm.verts.new(Vector(v) + Vector(at)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for i in range(seg):
            q = [a[i % len(a)], a[(i + 1) % len(a)], b[(i + 1) % len(b)], b[i % len(b)]]
            q = list(dict.fromkeys(q))
            if len(q) > 2:
                bm.faces.new(q)
    return finish(bm, name, [m], angle)


def join(obs, name):
    """Merge objects into one, keeping materials and sharp edges."""
    obs = [o for o in obs if o]
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1:
        bpy.ops.object.join()
    obs[0].name = name
    obs[0].data.name = name
    return obs[0]


def save(name):
    os.makedirs(os.path.join(ROOT, 'blender', 'files'), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, 'blender', 'files', name + '.blend'), check_existing=False)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, 'models', name + '.glb'),
                              export_format='GLB', export_yup=True, export_apply=True)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects if o.type == 'MESH')
    print('SAVED', name, tris, 'triangles')
