"""Roadside models:  blender -b --factory-startup -P blender/props.py"""
import os, sys, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import *
from mathutils import noise as mnoise

clear()
random.seed(4)
concrete = mat('Concrete', (.42, .41, .40), .75)
steel = mat('Steel', (.38, .39, .42), .35, .85)
dark = mat('DarkSteel', (.05, .055, .065), .45, .6)
lampglow = mat('LampGlow', (1, .74, .40), .3, 0, 9)
red = mat('ReflectorRed', (1, .10, .04), .3, 0, 1.6)
amber = mat('ReflectorAmber', (1, .50, .06), .3, 0, 1.6)
bark = mat('Bark', (.10, .062, .038), .9)
leaf = mat('Leaf', (.050, .115, .035), .75)
pine = mat('Pine', (.026, .078, .045), .8)
palm = mat('Palm', (.055, .125, .035), .6)
sign = mat('SignGreen', (.012, .16, .085), .45, 0, .35)
white = mat('SignWhite', (.95, .95, .92), .5, 0, .9)
roof = mat('Roof', (.13, .13, .14), .85)
facade = mat('Facade', (.6, .6, .6), .45)      # Textured in Godot.


def extrude(profile, y0, y1, m):
    bm = bmesh.new()
    a = [bm.verts.new((x, y0, z)) for x, z in profile]
    b = [bm.verts.new((x, y1, z)) for x, z in profile]
    n = len(a)
    for i in range(n): bm.faces.new((a[i], a[(i+1) % n], b[(i+1) % n], b[i]))
    bm.faces.new(a); bm.faces.new(b[::-1])
    return finish(bm, 'ex', [m], 25)


def tube(points, radii, m, seg=10):
    bm = bmesh.new(); rings = []
    for i, p in enumerate(points):
        p = Vector(p)
        d = (Vector(points[min(i+1, len(points)-1)]) - Vector(points[max(i-1, 0)])).normalized()
        u = d.cross(Vector((0, 1, 0)));  u = u.normalized() if u.length > .01 else Vector((1, 0, 0))
        v = d.cross(u)
        rings.append([bm.verts.new(p + (u*math.cos(a) + v*math.sin(a))*radii[i]) for a in [2*math.pi*k/seg for k in range(seg)]])
    for a, b in zip(rings, rings[1:]):
        for i in range(seg): bm.faces.new((a[i], a[(i+1) % seg], b[(i+1) % seg], b[i]))
    bm.faces.new(rings[0]); bm.faces.new(rings[-1])
    return finish(bm, 'tube', [m], 50)


# Roadside strips, 40 m long. They are bent to the curve in the game, so everything is cut every few metres.
black, paint = mat('KerbBlack', (.03, .03, .03), .8), mat('KerbWhite', (.80, .79, .74), .7)
pavement, hedge = mat('Pavement', (.36, .34, .31), .85), mat('Hedge', (.045, .12, .035), .85)


def kerb(x, w, h):
    return [rbox((w, .995, h), (x, -19.5 + i, h/2 - .02), black if i % 2 else paint, .02, 1) for i in range(40)]


# Right-hand side, x = 0 is the road edge: painted kerb, pavement, power poles and sagging cables.
parts = kerb(.13, .26, .24)
for i in range(20): parts.append(rbox((2.35, 1.985, .2), (1.44, -19 + 2*i, .06), pavement, .015, 1))
parts.append(tube([(2.25, -20, 0), (2.25, -20, 9.2)], [.17, .11], concrete, 10))
for z, w in ((8.9, 1.9), (8.1, 1.5)): parts.append(rbox((w, .10, .12), (2.25, -20, z), steel, .01))
# A second, lower pole and a sapling halfway, so something passes twice as often.
parts.append(tube([(2.3, 0, 0), (2.3, 0, 6.2)], [.10, .07], steel, 8)); parts.append(rbox((.9, .25, .10), (1.9, 0, 6.2), dark, .03))
parts.append(rbox((.5, .45, .7), (2.6, -20, 6.4), steel, .05))
for x, z, sag in ((1.4, 9.0, .8), (2.25, 9.35, .8), (3.1, 9.0, .8), (1.6, 8.2, .9), (2.9, 8.2, .95), (2.05, 6.9, 1.15), (2.2, 6.7, 1.3), (2.4, 6.75, 1.0)):
    parts.append(tube([(x, -20 + 4*i, z - sag*(1 - ((i - 5)/5)**2)) for i in range(11)], [.018 if z > 7 else .03]*11, dark, 4))
join(parts, 'Side')

# Median: two painted kerbs, hedges and a lamp post with two arms.
parts = kerb(-.87, .26, .28) + kerb(.87, .26, .28)
for i in range(20): parts.append(rbox((1.5, 2.0, .2), (0, -19 + 2*i, .08), leaf, .01, 1))
for i in range(16):
    if i not in (7, 8): parts.append(rbox((.75, 2.1, random.uniform(.55, .72)), (0, -18.75 + 2.5*i, .42), hedge, .12, 2))
parts.append(tube([(0, 0, 0), (0, 0, 4.5), (0, 0, 9.0)], [.13, .10, .07], steel, 10))
for s in (1, -1):
    parts.append(tube([(0, 0, 8.8), (.6*s, 0, 9.25), (1.5*s, 0, 9.45), (2.2*s, 0, 9.5)], [.05, .05, .045, .04], steel, 8))
    parts += [rbox((.8, .28, .10), (2.5*s, 0, 9.48), dark, .04, 3), rbox((.62, .2, .03), (2.5*s, 0, 9.42), lampglow, .01)]
join(parts, 'Median')

# Sharp bend sign, pointing to the right, seen from -Y.
yellow = mat('SignYellow', (.95, .62, .03), .5, 0, .5)
for name, way in (('ChevronRight', 1), ('ChevronLeft', -1)):
    parts = [tube([(0, .04, 0), (0, .04, 1.9)], [.035, .035], steel, 8), rbox((.95, .04, 1.05), (0, 0, 1.45), black, .02), rbox((.88, .03, .98), (0, -.012, 1.45), yellow, .02)]
    for s in (1, -1): parts.append(rbox((.60, .02, .20), (.02*way, -.03, 1.45 + .18*s), black, 0, 1, Matrix.Rotation(.80*s*way, 3, 'Y')))
    join(parts, name)

# Flexible marker posts beside the asphalt, every 8 m. Close things rushing past are what speed feels like.
parts = []
for i in range(5):
    y = -16 + 8*i
    parts += [rbox((.10, .05, .95), (0, y, .47), paint, .02, 2), rbox((.104, .054, .20), (0, y, .74), black, .01, 1), rbox((.07, .01, .10), (0, y - .03, .74), amber if i % 2 else red, .003, 1)]
join(parts, 'Posts')

# Advertising board and a small street-name sign; the game adds the text.
parts = [tube([(x, .1, 0), (x, .1, 6)], [.16, .16], steel, 10) for x in (-2.6, 2.6)]
parts += [rbox((9, .25, 4.4), (0, 0, 7.6), dark, .04), rbox((8.7, .06, 4.1), (0, -.13, 7.6), white, .02)]
join(parts, 'Billboard')
join([tube([(0, .03, 0), (0, .03, 2.6)], [.03, .03], steel, 8), rbox((1.9, .04, .42), (0, 0, 2.5), sign, .015)], 'StreetSign')
join([rbox((3.4, .12, .95), (0, 0, 0), dark, .03), rbox((3.3, .04, .85), (0, -.06, 0), white, .01)], 'ShopSign')

# Street lamp with a curved arm reaching towards -X.
arm = [(0, 0, z) for z in (0, 2, 4, 6, 7.4)] + [(-.12, 0, 8.1), (-.5, 0, 8.65), (-1.1, 0, 8.95), (-1.9, 0, 9.05)]
join([tube(arm, [.13, .12, .105, .09, .08, .075, .07, .06, .055], dark, 12),
      lathe([(0, 0), (0, .24), (.10, .24), (.5, .15), (.55, 0)], dark, 'Z', 14),
      rbox((1.0, .30, .11), (-2.3, 0, 9.03), dark, .04, 3),
      rbox((.80, .22, .04), (-2.32, 0, 8.965), lampglow, .015)], 'Lamp')


def blob(at, r, m, seed, squash=.85, rough=.32):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1)
    for v in bm.verts:
        d = v.co.normalized()
        v.co = d * (1 + rough*mnoise.noise(d*2.1 + Vector((seed*7.3, 0, 0))) + .12*mnoise.noise(d*6 + Vector((0, seed, 0))))
        v.co.z *= squash
        v.co = v.co*r + Vector(at)
    return finish(bm, 'blob', [m], 24)


# Trees: broadleaf, pine and palm.
join([tube([(0, 0, 0), (.05, 0, 1.2), (-.05, 0, 2.6), (.1, 0, 3.8)], [.24, .17, .15, .10], bark, 8),
      tube([(0, 0, 2.0), (.8, .2, 3.1)], [.09, .05], bark, 6), tube([(0, 0, 1.8), (-.8, -.3, 3.0)], [.09, .05], bark, 6),
      blob((0, 0, 4.5), 1.65, leaf, 1), blob((1.15, .3, 3.7), 1.15, leaf, 2), blob((-1.15, -.3, 3.6), 1.2, leaf, 3),
      blob((.2, -1.0, 3.7), 1.1, leaf, 4), blob((-.2, 1.05, 3.9), 1.15, leaf, 5)], 'TreeRound')

parts = [tube([(0, 0, 0), (0, 0, 2.2)], [.20, .15], bark, 8)]
for i in range(6):
    r, z, h, n = 1.9 - i*.29, 1.1 + i*1.0, 1.7, 22
    bm = bmesh.new(); tip = bm.verts.new((0, 0, z + h)); ring, inner = [], bm.verts.new((0, 0, z + .28))
    for k in range(n):
        a = 2*math.pi*k/n + i*.4
        q = r*(1.0 if k % 2 else .74)*random.uniform(.9, 1.08)
        ring.append(bm.verts.new((q*math.cos(a), q*math.sin(a), z - (.16 if k % 2 else -.05))))
    for k in range(n):
        bm.faces.new((ring[k], ring[(k+1) % n], tip)); bm.faces.new((ring[(k+1) % n], ring[k], inner))
    parts.append(finish(bm, 'tier', [pine], 20))
join(parts, 'TreePine')

trunk = [(.9*(t**2), 0, 7.0*t) for t in [i/9 for i in range(10)]]
parts = [tube(trunk, [.24 - .012*i + (.02 if i % 2 else 0) for i in range(10)], bark, 10)]
for i in range(13):
    a, droop, L = 2*math.pi*i/13 + random.uniform(-.12, .12), random.uniform(.8, 1.5), random.uniform(2.5, 3.1)
    bm = bmesh.new(); rows = []
    for k in range(10):
        t = k/9
        reach, z = L*t*(1 - .12*t), 7.0 + .75*math.sin(t*2.2) - droop*1.5*t*t
        w = .42*math.sin(math.pi*min(1, t*.93 + .06))**.7*(1 if k % 2 else .62)
        c, s = math.cos(a), math.sin(a)
        rows.append([bm.verts.new((.9 + c*reach - s*o*w, s*reach + c*o*w, z - abs(o)*w*.55)) for o in (-1, 0, 1)])
    for p, q in zip(rows, rows[1:]):
        for j in (0, 1): bm.faces.new((p[j], p[j+1], q[j+1], q[j]))
    g = bmesh.ops.duplicate(bm, geom=list(bm.faces))         # Second side, so leaves show from below.
    dup = [f for f in g['geom'] if isinstance(f, bmesh.types.BMFace)]
    bmesh.ops.translate(bm, vec=(0, 0, -.012), verts=list({v for f in dup for v in f.verts}))
    bmesh.ops.reverse_faces(bm, faces=dup)
    parts.append(finish(bm, 'frond', [palm], 60, recalc=False))
join(parts, 'TreePalm')

bush = [blob((x, y, .35), r, leaf, 9 + i, .7) for i, (x, y, r) in enumerate([(0, 0, .75), (.7, .3, .55), (-.6, -.4, .6)])]
join(bush, 'Bush')


# Overhead sign across our lanes and both verges. x = 0 is the middle of our lanes. Drivers see the -Y side.
parts, L, Rr = [], -13.5, 11.6
for x in (L, Rr):
    for d in (.35, -.35): parts.append(tube([(x, d, 0), (x, d, 8.1)], [.14, .14], steel, 10))
for z in (7.0, 8.0):
    for d in (.35, -.35): parts.append(tube([(L, d, z), (Rr, d, z)], [.08, .08], steel, 8))
k = 22
for i in range(k):
    a, b = L + (Rr - L)*i/k, L + (Rr - L)*(i + 1)/k
    parts.append(tube([(a, -.35, 7.0 if i % 2 else 8.0), (b, -.35, 8.0 if i % 2 else 7.0)], [.04, .04], steel, 6))
for x, w in ((-3.5, 6.2), (3.5, 6.2)):
    parts += [rbox((w, .10, 3.0), (x, -.55, 7.5), white, .04), rbox((w - .16, .06, 2.84), (x, -.59, 7.5), sign, .03)]
join(parts, 'Gantry')
# The same over both directions and the dirt on both sides; x = 0 is the middle of the whole road. Its boards are separate.
parts, far = [], 37.5
for x in (-far, far):
    for d in (.5, -.5): parts.append(tube([(x, d, -3), (x, d, 9.0)], [.24, .20], steel, 10))
    parts.append(rbox((1.3, 1.9, .9), (x, 0, .1), white, .06))
for z in (7.5, 9.0):
    for d in (.5, -.5): parts.append(tube([(-far, d, z), (far, d, z)], [.11, .11], steel, 8))
for i in range(50):
    a, b = -far + 2*far*i/50, -far + 2*far*(i + 1)/50; parts.append(tube([(a, -.5, 7.5 if i % 2 else 9.0), (b, -.5, 9.0 if i % 2 else 7.5)], [.05, .05], steel, 6))
join(parts, 'GantryWide')
join([p for x in (-3.5, 3.5) for p in (rbox((6.2, .10, 3.0), (x, -.72, 7.9), white, .04), rbox((6.04, .06, 2.84), (x, -.76, 7.9), sign, .03))], 'GantryBoards')
# A bush that gives way. Its colour is that of the land, so it is plain here.
join([blob((x, y, z), r, mat('Shrub', (.5, .5, .5), 1), 61 + i, .75) for i, (x, y, z, r) in enumerate(((0, 0, .32, .62), (.55, .15, .24, .42), (-.48, -.2, .26, .46), (.1, .5, .2, .38)))], 'Shrub')
save('props')
