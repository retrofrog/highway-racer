"""The landmark of each city, at its real size:  blender -b --factory-startup -P blender/landmarks.py
Modelled by hand after photographs. One object per landmark in models/landmarks.glb, standing on z = 0 and facing the
road (-y)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import *
import random

clear(); random.seed(8); V = Vector
R = lambda a, ax='Z': Matrix.Rotation(a, 3, ax)
marble, stone, step = mat('Marble', (.86, .84, .79), .45), mat('Stone', (.62, .60, .56), .85), mat('Step', (.74, .72, .67), .8)
gold, bronze = mat('Gold', (1.0, .62, .14), .22, .95), mat('Bronze', (.10, .165, .135), .55, .55)
cream, tile, silver = mat('Cream', (.86, .79, .66), .75), mat('Tile', (.42, .12, .075), .7), mat('Silver', (.60, .63, .65), .32, .7)
dark, glass, lawn = mat('Dark', (.035, .035, .04), .6), mat('Window', (.03, .05, .07), .12, .3), mat('Lawn', (.10, .22, .06), 1)
white, blue = mat('Paint white', (.84, .84, .82), .45), mat('Paint blue', (.05, .16, .42), .5)


def loft(rows, m, name='loft', angle=35, caps=True):
    bm = bmesh.new(); g = [[bm.verts.new(p) for p in r] for r in rows]
    for a, b in zip(g, g[1:]):
        for i in range(len(a)): bm.faces.new((a[i], a[(i+1) % len(a)], b[(i+1) % len(a)], b[i]))
    if caps: bm.faces.new(g[0][::-1]); bm.faces.new(g[-1])
    return finish(bm, name, [m], angle)


def tube(pts, r, m, seg=10):
    pts = [V(p) for p in pts]; rad = r if hasattr(r, '__len__') else [r]*len(pts); rows = []
    for i, p in enumerate(pts):
        d = (pts[min(i+1, len(pts)-1)] - pts[max(i-1, 0)]).normalized(); a = d.cross(V((0, 0, 1))); a = a.normalized() if a.length > .05 else V((1, 0, 0)); b = a.cross(d)
        rows.append([p + (a*math.cos(2*math.pi*k/seg) + b*math.sin(2*math.pi*k/seg))*rad[i] for k in range(seg)])
    return loft(rows, m, 'tube', 60)


def bar(a, b, w, m): return tube([a, b], w, m, 4)


def ball(at, r, m, seg=20, rot=None):
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=seg//2 + 1, radius=1); bmesh.ops.scale(bm, vec=r if hasattr(r, '__len__') else (r, r, r), verts=bm.verts)
    if rot: bmesh.ops.rotate(bm, verts=bm.verts, matrix=rot)
    bmesh.ops.translate(bm, vec=at, verts=bm.verts); return finish(bm, 'ball', [m], 60)


def block(size, at, m, bevel=.05): return rbox(size, at, m, bevel, 1)
def disc(r, z0, z1, m, at=(0, 0), seg=48): return lathe([(z0, 0), (z0, r), (z1, r), (z1, 0)], m, 'Z', seg, (at[0], at[1], 0))
def square(half, z, cut=.0):
    c = half*cut
    return [(half, -half + c, z), (half, half - c, z), (half - c, half, z), (-half + c, half, z), (-half, half - c, z), (-half, -half + c, z), (-half + c, -half, z), (half - c, -half, z)]


def melt(obs, m, voxel, name, soften=2, keep=.5):
    ob = join(obs, name)
    for kind, args in (('REMESH', dict(mode='VOXEL', voxel_size=voxel)), ('SMOOTH', dict(iterations=soften, factor=.5)), ('DECIMATE', dict(ratio=keep))):
        md = ob.modifiers.new(kind, kind)
        for k, v in args.items(): setattr(md, k, v)
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get())); ob.modifiers.clear(); ob.data = me; me.shade_smooth(); me.materials.clear(); me.materials.append(m); return ob


def onion(r, z, tall, bulge=1.06, n=22):
    """Outline of a mosque dome: (height, radius), a little wider than its foot and pointed at the top."""
    out = []
    for i in range(n + 1):
        u = i/n; out.append((z + tall*u, r*(1 + (bulge - 1)*math.sin(min(1, u*3.2)*math.pi))*max(0, 1 - u**2.3)**.62*(1 - .10*math.sin(u*math.pi)*u)))
    return out


def minaret(x, y, tall, r, m, cap):
    T = [lathe([(0, 0), (0, r*1.7), (5, r*1.6), (5.5, r*1.15), (tall*.62, r), (tall*.62, r*1.9), (tall*.62 + 1.2, r*2.0), (tall*.62 + 1.4, r*.9), (tall*.84, r*.8), (tall*.84, r*1.5), (tall*.84 + 1, r*1.6), (tall*.84 + 1.2, r*.7), (tall*.90, r*.62)], m, 'Z', 16, (x, y, 0))]
    return T + [lathe(onion(r*.95, tall*.90, tall*.07, 1.1, 10) + [(tall, .03)], cap, 'Z', 14, (x, y, 0))]


def al_akbar():
    """Masjid Al-Akbar, Surabaya: a dome of 54 m across and 65 m high with four small ones round it, and one minaret of 99 m."""
    T = []; P, X = T.append, T.extend; teal, deep, wall = mat('Dome teal', (.03, .30, .34), .28, .25), mat('Dome blue', (.02, .12, .30), .3, .25), mat('Mosque wall', (.80, .82, .78), .6)
    P(block((140, 118, 3), (0, 0, 1.5), step, .2)); P(block((112, 96, 16), (0, 0, 10), wall, .4)); P(block((116, 100, 1.4), (0, 0, 18.6), white, .2)); P(block((74, 74, 9), (0, 0, 23), wall, .3)); P(block((77, 77, 1.2), (0, 0, 27.8), white, .2))
    for s in (1, -1):
        X([block((3.6, .6, 11), (x, 48.3*s, 9), glass, .1) for x in range(-50, 51, 10)]); X([block((.6, 3.6, 11), (56.3*s, y, 9), glass, .1) for y in range(-40, 41, 10)]); X([block((1.0, 1.3, 15), (x, 48.5*s, 10), white, .1) for x in range(-55, 56, 10)])
    P(block((34, 14, 21), (0, -53, 12), wall, .4)); P(block((24, 1, 16), (0, -60.2, 10), glass, .1)); P(block((36, 15, 1.4), (0, -53, 23), teal, .2)); X([block((1.4, 1.6, 20), (x, -60.2, 11), white, .1) for x in (-16, -8, 0, 8, 16)])
    P(lathe([(28, 0), (28, 29), (36, 28), (36, 29.5), (37.2, 29.5), (37.2, 27)], white, 'Z', 64)); X([block((2.4, .5, 5.5), (0, 0, 0), glass, 0) for _ in range(0)])
    for k in range(32): a = 2*math.pi*k/32; o = block((2.6, .5, 5), (0, -28.6, 32), glass, 0); o.data.transform(R(a).to_4x4()); P(o)
    d = lathe(onion(27, 37.2, 30, 1.03, 30), teal, 'Z', 64); d.data.materials.append(deep)            # Leaves of two blues, like on the real dome.
    for p in d.data.polygons:
        c = p.center; a = math.atan2(c.y, c.x)/(2*math.pi)*32; p.material_index = int((a + c.z*.28) % 2 < 1) ^ int((a - c.z*.28) % 2 < 1)
    P(d); P(lathe([(66, .5), (68, .35), (70, .9), (71, .1), (74, .05)], gold, 'Z', 12))
    for x, y in ((-44, -36), (44, -36), (-44, 36), (44, 36)): P(lathe([(19, 0), (19, 8.5), (23, 8.3), (23, 8.9), (23.8, 8.9), (23.8, 8)], white, 'Z', 28, (x, y, 0))); P(lathe(onion(8, 23.8, 10), teal, 'Z', 28, (x, y, 0))); P(lathe([(33.5, .25), (36, .05)], gold, 'Z', 8, (x, y, 0)))
    X(minaret(-68, -52, 99, 3.3, wall, teal)); join(T, 'AlAkbar')


def dirgantara():
    """Patung Dirgantara, Pancoran: a bronze man of 11 m who takes off from a curved concrete pillar of 27 m."""
    T = []; P = T.append; grey = mat('Concrete', (.50, .49, .46), .85); S = []; e = lambda x, y, z, rx, ry, rz, rot=None: S.append(ball((x, y, z), (rx, ry, rz), bronze, 16, rot))
    rows = []
    for i in range(23):                             # The pillar leans back, then sweeps forward like a seven.
        u = i/22; y = 4.6*math.sin(u*math.pi*.9) - 7.5*max(0, u - .55)**1.25*2.2; z = 26.5*math.sin(u*math.pi/2)**.92 if u < 1 else 26.5; w, d = 2.5 - .75*u, 2.1 - .95*u
        rows.append([(-w, y - d, z), (w, y - d, z), (w*.8, y + d, z), (-w*.8, y + d, z)])
    P(loft(rows, grey, angle=25)); P(block((11, 11, 1.2), (0, 0, .6), step, .1)); P(disc(15, 0, .5, lawn)); top = V((0, rows[-1][0][1] + .6, 26.6)); b = lambda p: top + V(p)
    for s in (1, -1): S.append(tube([b((.8*s, 1.4 if s > 0 else -.3, .1)), b((.85*s, .9 if s > 0 else -.9, 2.4)), b((.55*s, -.4, 4.6))], [.45, .62, .85], bronze, 10)); e(*b((.8*s, 1.0 if s > 0 else -.8, .2)), .5, 1.0, .35)
    S.append(tube([b((0, -.4, 4.4)), b((0, -1.1, 6.2)), b((0, -1.9, 7.9))], [1.0, 1.15, 1.35], bronze, 12)); e(*b((0, -2.5, 9.5)), .72, .8, .95)
    S.append(tube([b((1.1, -1.9, 8.1)), b((1.9, -3.6, 9.2)), b((2.0, -5.6, 10.6))], [.55, .45, .28], bronze, 10)); S.append(tube([b((-1.1, -1.7, 8.0)), b((-2.3, -.1, 7.2)), b((-2.9, 1.9, 6.6))], [.55, .45, .28], bronze, 10))
    for k in range(5): S.append(tube([b(((k - 2)*.45, -.9, 8.0)), b(((k - 2)*.7, 1.4, 6.0)), b(((k - 2)*.8, 3.2, 5.4 + .3*(k % 2)))], [.45, .42, .12], bronze, 8))
    P(melt(S, bronze, .17, 'man', 2, .5)); join(T, 'Dirgantara')


def al_jabbar():
    """Masjid Al-Jabbar, Bandung: 27 rows of blue and green glass scales that shrink towards the top, on a lake, with four minarets of 99 m."""
    T = []; P, X = T.append, T.extend; shades = [mat('Scale %d' % i, c, .18, .35) for i, c in enumerate(((.03, .22, .34), (.05, .34, .36), (.10, .44, .40), (.30, .50, .46)))]; lake = mat('Lake', (.05, .12, .14), .05, .2)
    P(disc(108, -.3, .05, lake, seg=72)); P(disc(62, 0, 1.6, step, seg=64)); P(block((120, 26, 1.5), (0, -60, .8), step, .1)); n = 27
    def size(u): return 48*(1 - u**2.1)**.72*(1 - .06*math.sin(math.pi*u)) + .4
    bm = bmesh.new()
    for i in range(n):
        u, v = i/n, (i + 1.55)/n; z0, z1 = 2 + 44*u**.94, 2 + 44*min(1, v)**.94; r0, r1 = size(u), size(min(1, v)); m = max(10, int(44*(1 - .62*u)))
        for k in range(m):
            a = 2*math.pi*(k + .5*(i % 2))/m; w = 2*math.pi/m*.5; p = lambda r, q, z: bm.verts.new((math.cos(q)*r, math.sin(q)*r, z)); f = bm.faces.new((p(r0 + .5, a - w, z0), p(r0 + .5, a + w, z0), p(r1, a, z1))); f.material_index = (i + k*(1 + i % 3)) % 4
    P(finish(bm, 'scales', shades, 1)); P(lathe([(2 + 44*(i/n)**.94, size(i/n) - .8) for i in range(n)] + [(46, 0)], shades[0], 'Z', 48)); P(lathe([(45, 1.0), (48, .7), (50, 1.1), (51, .1), (54, .05)], gold, 'Z', 12))
    for x, y in ((-62, -62), (62, -62), (-62, 62), (62, 62)):
        P(loft([square(4.2, 0), square(3.4, 12), square(2.7, 60), square(2.1, 82)], white, angle=20) if False else lathe([(0, 0), (0, 4.4), (12, 3.5), (60, 2.6), (82, 2.0), (82, 3.0), (84, 3.0), (84, 1.9)], white, 'Z', 4, (x, y, 0))); P(lathe([(84, 1.9), (92, 1.3), (99, .05)], shades[1], 'Z', 4, (x, y, 0))); X([disc(3.3 - i*.3, 20 + i*18, 21 + i*18, shades[2], (x, y), 8) for i in range(4)])
    join(T, 'AlJabbar')


def phinisi():
    """Menara Phinisi, Makassar: a tower of 17 floors whose long sides are curved like the sails of a phinisi ship."""
    T = []; P, X = T.append, T.extend; sail = mat('Sail', (.78, .80, .80), .4, .2); pane = mat('Pane', (.05, .13, .20), .1, .5); tall = 92.0
    P(block((62, 46, 11), (0, 0, 5.5), white, .3)); X([block((60, 46.6, 1.9), (0, 0, 2.6 + i*3.6), pane, .05) for i in range(3)]); P(block((64, 48, 1), (0, 0, 11.3), step, .1))
    def at(u, v, side):                            # u along, v up. The side swings from one corner to the other on its way up.
        w = 19 - 2.5*v; twist = (v - .5)*1.5; x = (u - .5)*2*w; return V((x, side*(7.5 + 3.2*math.sin(u*math.pi)*(1 - .4*v)) + (u - .5)*2*twist*3.4, 11 + tall*v*(1 - .13*(1 - u))))
    for side in (1, -1):
        for m, off, part in ((pane, 0, 1), (sail, .55, 0)):
            bm = bmesh.new(); nu, nv = 24, 51
            g = [[bm.verts.new(at(i/nu, j/nv, side) + V((0, side*off, 0))) for i in range(nu + 1)] for j in range(nv + 1)]
            for j in range(nv):
                for i in range(nu):
                    if part or j % 3 == 0 or (i + j//3) % 8 == 0 or i in (0, nu - 1) or j > nv - 3: q = (g[j][i], g[j][i+1], g[j+1][i+1], g[j+1][i]); bm.faces.new(q if side < 0 else q[::-1])
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); P(finish(bm, 'side', [m], 40))
    for u in (0, 1):
        bm = bmesh.new(); g = [[bm.verts.new(at(u, j/20, s)) for s in (-1, 1)] for j in range(21)]
        for a, b in zip(g, g[1:]): q = (a[0], a[1], b[1], b[0]); bm.faces.new(q if u else q[::-1])
        P(finish(bm, 'end', [sail], 40))
    bm = bmesh.new(); g = [[bm.verts.new(at(i/12, 1, s)) for s in (-1, 1)] for i in range(13)]
    for a, b in zip(g, g[1:]): bm.faces.new((a[0], b[0], b[1], a[1]))
    P(finish(bm, 'roof', [step], 40)); join(T, 'Phinisi')


for build in (al_akbar, dirgantara, al_jabbar, phinisi): build()
os.makedirs(os.path.join(ROOT, 'blender', 'files'), exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, 'blender', 'files', 'landmarks.blend'), check_existing=False)
bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, 'models', 'landmarks.glb'), export_format='GLB', export_yup=True, export_apply=True)
print('SAVED landmarks', {o.name: (sum(len(p.vertices) - 2 for p in o.data.polygons), [round(v, 1) for v in o.dimensions]) for o in bpy.data.objects})
