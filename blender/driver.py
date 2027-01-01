"""The driver as others see him, in parts that scripts/driver_figure.gd moves:  blender -b --factory-startup -P blender/driver.py
Torso (turns at the hips), Head (at the neck), arms and gloves, and a steering wheel. The colour of the suit follows the car."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.argv = sys.argv[:1] + ['--']
from cars import *

clear(); materials(); V = Vector
suit, band, glove, shell, visor, dark, belt = mat('Suit2', (.60, .12, .05), .75), mat('Band', (.86, .84, .78), .7), mat('Glove2', (.30, .31, .33), .7), mat('Shell', (.010, .010, .012), .18, .1), mat('Visor', (.16, .19, .24), .04, .8), mat('Rubber', (.03, .03, .035), .7), mat('Strap', (.05, .05, .06), .8)


def tube(points, radii, m, seg=12, flat=1.0):
    pts = [V(p) for p in points]; rows = []; bm = bmesh.new()
    for i, p in enumerate(pts):
        d = (pts[min(i+1, len(pts)-1)] - pts[max(i-1, 0)]).normalized(); a = d.cross(V((0, 0, 1))); a = a.normalized() if a.length > .05 else V((1, 0, 0)); b = a.cross(d)
        rows.append([bm.verts.new(p + a*math.cos(2*math.pi*k/seg)*radii[i] + b*math.sin(2*math.pi*k/seg)*radii[i]*flat) for k in range(seg)])
    for p, q in zip(rows, rows[1:]):
        for k in range(seg): bm.faces.new((p[k], p[(k+1) % seg], q[(k+1) % seg], q[k]))
    bm.faces.new(rows[0][::-1]); bm.faces.new(rows[-1]); return finish(bm, 'tube', [m], 60)


def egg(at, r, m, seg=18):
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=seg//2 + 1, radius=1); bmesh.ops.scale(bm, vec=r, verts=bm.verts); bmesh.ops.translate(bm, vec=at, verts=bm.verts); return finish(bm, 'egg', [m], 60)


# Torso: origin at the hips, the neck .46 above it. Shoulders slope, the chest is deeper than the belly.
join([tube([(0, 0, -.06), (0, .005, .06), (0, .012, .18), (0, .012, .30), (0, .0, .39), (0, -.005, .445), (0, -.005, .485)], [.155, .150, .168, .190, .172, .095, .058], suit, 18, .66)] + [egg((s*.172, -.002, .372), (.074, .070, .068), suit, 14) for s in (1, -1)]
     + [tube([(s*.085, .128 - .02*(z > .3), z) for z in (.05, .18, .30, .38, .43)], [.021]*5, belt, 6, .35) for s in (1, -1)] + [rbox((.11, .02, .05), (.07, .130, .30), band, .006, 1)], 'Torso')
# Head: origin at the neck joint. A full face helmet with a dark visor, a chin bar and a stripe over the top.
H = [egg((0, .012, .135), (.121, .146, .132), shell, 24), egg((0, .060, .070), (.088, .100, .062), shell, 16), tube([(0, -.005, -.03), (0, 0, .03)], [.052, .056], dark)]
bm = bmesh.new(); g = [[bm.verts.new((math.sin(a)*.1225*c, .012 + math.cos(a)*.149*c, .135 + z)) for a in [-1.25 + 2.5*i/12 for i in range(13)]] for z, c in ((-.022, .992), (.018, 1.004), (.056, .925))]
for p, q in zip(g, g[1:]): [bm.faces.new((p[i], p[i+1], q[i+1], q[i])) for i in range(12)]
H.append(finish(bm, 'visor', [visor], 60)); H += [tube([(x, .012 + math.cos(a)*.150, .135 + math.sin(a)*.1355) for a in [.55 + 2.3*i/12 for i in range(13)]], [w]*13, m, 6, .35) for x, w, m in ((0, .026, suit), (.040, .006, suit), (-.040, .006, suit))]
H.append(rbox((.10, .012, .020), (0, .160, .066), dark, .004, 1)); join(H, 'Head')
for side in 'RL':
    join([tube([(0, 0, 0), (0, .10, 0), (0, .20, 0), (0, .285, 0)], [.062, .056, .050, .048], suit), egg((0, 0, 0), (.063, .063, .064), suit, 12)], 'UpperArm' + side)
    join([tube([(0, 0, 0), (0, .07, 0), (0, .17, 0), (0, .245, 0)], [.047, .047, .037, .031], suit), egg((0, 0, 0), (.048, .048, .049), suit, 12), tube([(0, .215, 0), (0, .262, 0)], [.0345, .0325], band), tube([(0, .02, .047), (0, .12, .044), (0, .21, .035)], [.009, .009, .008], band, 6, .5)], 'Forearm' + side)
    s = 1 if side == 'R' else -1; join([egg((.018*s, -.030, 0), (.024, .046, .044), glove, 12), tube([(.022*s, -.060, 0), (.024*s, -.105, -.004)], [.028, .029], glove)] + [tube([(.030*s, .0, z), (.022*s, .026, z), (-.004*s, .032, z), (-.024*s, .016, z)], [.0115, .0115, .011, .009], glove, 8) for z in (-.030, -.010, .010, .030)] + [tube([(.014*s, -.040, .030), (-.008*s, -.030, .050)], [.014, .010], glove, 8)], 'Hand' + side)
W = [lathe([(-.013 + .013*math.cos(a)*0 + .0135*math.sin(a), .172 + .0135*math.cos(a)) for a in [2*math.pi*i/8 for i in range(9)]], dark, 'Y', 28), lathe([(-.02, 0), (-.02, .045), (.01, .05)], dark, 'Y', 16)] + [rbox((.26, .012, .026), (0, 0, 0), dark, .006, 1), rbox((.026, .012, .15), (0, 0, -.085), dark, .006, 1), rbox((.03, .032, .030), (0, 0, .172), suit, .008, 1)]
join(W, 'Steering')
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, 'blender', 'files', 'driver.blend'), check_existing=False)
bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, 'models', 'driver.glb'), export_format='GLB', export_yup=True, export_apply=True)
print('SAVED driver', {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects if o.type == 'MESH'})
