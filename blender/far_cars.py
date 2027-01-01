"""Every vehicle as one simple piece, for far away and for shadows:  blender -b --factory-startup -P blender/far_cars.py
Run after cars.py; reads what that saved in blender/files. Colours are in the vertices: alpha 0 marks paint, which the
game colours per car. u holds how much it glows (tenths), v how rough it is."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import *

KINDS = ['gt', 'hyper', 'sport', 'hachi', 'sedan', 'suv', 'van', 'pickup', 'truck', 'angkot', 'bus', 'motorbike', 'hatch', 'mpv', 'dcab', 'taxi', 'boxvan', 'dumptruck', 'tanker']
MOST = {'truck': 1500, 'bus': 1400, 'dumptruck': 1500, 'tanker': 1500}
clear()
plain = mat('FarCar', (1, 1, 1))
for kind in KINDS:
    with bpy.data.libraries.load(os.path.join(ROOT, 'blender', 'files', kind + '.blend')) as (there, here): here.objects = list(there.objects)
    parts = [o for o in here.objects if o and o.type == 'MESH' and not o.name.split('.')[0].startswith(('BrakeLight', 'Blinker'))]
    bm = bmesh.new()
    for o in parts:
        m = bmesh.new(); m.from_mesh(o.data); m.transform(o.matrix_basis); col = m.loops.layers.float_color.new('Col'); uv = m.loops.layers.uv.new('UVMap')
        for f in list(m.faces):
            source = o.data.materials[f.material_index] if o.data.materials else None; name = source.name.split('.')[0] if source else ''
            if name in ('Lining', 'Seat', 'Skin', 'Hair', 'Shirt', 'Suit') and kind != 'motorbike': m.faces.remove(f); continue      # Nobody sees inside from there.
            b = next(n for n in source.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); c = b.inputs['Base Color'].default_value
            glow = b.inputs['Emission Strength'].default_value if max(b.inputs['Emission Color'].default_value[:3]) > 0 else 0; paint = name == 'Paint' or (kind == 'motorbike' and name == 'Jacket' and False)
            if name == 'Window': c = (.03, .04, .05, 1)
            for l in f.loops: l[col] = (1, 1, 1, 0) if paint else (c[0], c[1], c[2], 1); l[uv].uv = (min(.99, glow/10), b.inputs['Roughness'].default_value)
        tmp = bpy.data.meshes.new('t'); m.to_mesh(tmp); m.free(); bm.from_mesh(tmp); bpy.data.meshes.remove(tmp)
    me = bpy.data.meshes.new('Far_' + kind); bm.to_mesh(me); bm.free(); me.materials.clear(); me.materials.append(plain); me.polygons.foreach_set('material_index', [0]*len(me.polygons)); ob = bpy.data.objects.new('Far_' + kind, me); bpy.context.scene.collection.objects.link(ob)
    tris = sum(len(p.vertices) - 2 for p in me.polygons); d = ob.modifiers.new('d', 'DECIMATE'); d.ratio = min(1, MOST.get(kind, 1100)/tris); d.delimit = {'UV'} if False else set()
    bpy.context.view_layer.objects.active = ob; ob.select_set(True); bpy.ops.object.modifier_apply(modifier='d'); ob.select_set(False)
    for p in me.polygons: p.use_smooth = True
    me.color_attributes.active_color_index = 0; me.color_attributes.render_color_index = 0
    for o in here.objects:
        if o: bpy.data.objects.remove(o)
    print('FAR', kind, tris, '->', sum(len(p.vertices) - 2 for p in me.polygons))
os.makedirs(os.path.join(ROOT, 'blender', 'files'), exist_ok=True); bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, 'blender', 'files', 'far_cars.blend'), check_existing=False)
bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, 'models', 'far_cars.glb'), export_format='GLB', export_yup=True, export_vertex_color='ACTIVE')
