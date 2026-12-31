"""The landmark of each city, at its real size:  blender -b --factory-startup -P blender/landmarks.py
Modelled by hand after photographs. One object per landmark in models/landmarks.glb, standing on z = 0 and facing the
road (-y). The Suramadu bridge is part of its route: see city.py."""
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


def tugu_pahlawan():
    """Heroes Monument: 41.15 m, an upturned nail with ten flutes in eleven segments, gold at the tip."""
    marble = mat('Weathered marble', (.60, .59, .56), .5); T = []; P, X = T.append, T.extend; n = 120
    def ring(z, r, deep):
        return [(math.cos(a)*r*(1 - deep*abs(math.sin(a*5))**1.0), math.sin(a)*r*(1 - deep*abs(math.sin(a*5))**1.0), z) for a in [2*math.pi*i/n for i in range(n)]]
    wide = lambda z: 1.72 - .78*(z - 1.6)/36.5
    P(loft([ring(z, wide(z), .17) for z in [1.6 + 36.5*i/22 for i in range(23)]], marble, angle=22))
    for i in range(1, 11): z = 1.6 + 36.5*i/11; P(lathe([(z - .05, wide(z)*.86), (z - .05, wide(z)*1.015), (z + .05, wide(z)*1.015), (z + .05, wide(z)*.86)], stone, 'Z', 60))
    P(lathe([(38.1, .3), (38.1, 1.05), (38.35, 1.22), (38.75, 1.22), (38.95, 1.0), (39.3, .92)], gold, 'Z', 40)); P(lathe([(39.3, .92), (40.0, .74), (40.6, .46), (41.0, .16), (41.15, 0)], bronze, 'Z', 40)); P(lathe([(40.55, .50), (40.68, .52), (40.72, .42)], gold, 'Z', 40))
    P(lathe([(1.3, 0), (1.3, 2.35), (1.75, 2.35), (1.95, 2.0), (2.3, 1.95), (2.3, 1.5)], gold, 'Z', 40)); P(lathe([(2.3, 1.9), (2.9, 1.86), (2.9, 1.5)], blue, 'Z', 40))
    for i, r in enumerate((6.6, 5.4, 4.2, 3.1)): P(disc(r, .33*i, .33*(i + 1), step if i % 2 else marble))
    P(disc(34, -4, .04, lawn)); P(disc(13, 0, .10, step)); P(lathe([(0, 33.2), (0, 34), (1.1, 34), (1.1, 33.2)], marble, 'Z', 64))
    for i in range(24):
        a = 2*math.pi*i/24; P(block((.55, .55, 1.7), (math.cos(a)*33.6, math.sin(a)*33.6, .85), marble))
    # The museum beside it is sunk into the ground; its grey pyramid roofs stick out.
    for x, y, h, w in ((15, 14, 7.5, 8.5), (24, 8, 4.5, 5.2), (22, 20, 4.5, 5.2)):
        for k in range(8): u = k/8; P(block((2*w*(1 - u), 2*w*(1 - u), h/8 - .06), (x, y, h*u + h/16), stone if k % 2 else step, .03))
    P(tube([(-17, -8, 0), (-17, -8, 17)], .11, white)); P(block((.05, 3.4, 1.15), (-17, -6.2, 16.2), mat('Flag red', (.72, .02, .03), .7), 0)); P(block((.05, 3.4, 1.15), (-17, -6.2, 15.05), white, 0))
    join(T, 'TuguPahlawan')


def monas():
    """National Monument: 132 m of white marble on a cup 45 m wide, with a gilded flame."""
    T = []; P, X = T.append, T.extend
    def fluted(h, z, deep):                      # Square, with hollow sides.
        out = []
        for k in range(4):
            for i in range(8): u = -1 + 2*i/8; p = V((h - deep*(1 - u*u), h*u, z)); out.append(tuple(R(k*math.pi/2) @ p))
        return out
    prof = [(3.0, 11.5, .6), (8, 10.8, .8), (13, 9.6, 1.0), (17, 8.6, 1.1), (21, 6.9, 1.1), (27, 5.7, .95), (36, 4.9, .8), (55, 4.2, .65), (80, 3.55, .5), (100, 3.1, .42), (113.5, 2.9, .4)]
    P(loft([fluted(h, z, d) for z, h, d in prof], marble, angle=28))
    # The cup: a wide square dish, open in the middle, resting on the flared foot.
    P(loft([square(11.5, 5.5, .06), square(14.5, 7.2, .06), square(19, 11.0, .06), square(22.2, 15.4, .06), square(22.5, 17.0, .06), square(22.5, 18.0, .06), square(21.7, 18.0, .06), square(21.5, 17.1, .06)], marble, angle=20))
    for k in range(4):
        for i in range(-4, 5): q = R(k*math.pi/2); P(bar(q @ V((11.9, i*2.3, 5.7)), q @ V((22.1, i*4.6, 15.4)), .22, stone))
    P(block((38, 38, 3.2), (0, 0, 1.6), stone, .1)); P(block((40, 40, .5), (0, 0, 3.35), marble, .05)); P(block((60, 60, .9), (0, 0, .45), step, .05)); P(block((84, 84, .3), (0, 0, .10), step, 0))
    for k in range(4): P(rbox((.3, 7, 2.6), R(k*math.pi/2) @ V((19.05, 0, 1.7)), dark, .02, 1, R(k*math.pi/2)))
    # Viewing platform and the flame of 14 metres.
    P(loft([square(2.9, 113.5, .1), square(5.2, 115.6, .1), square(5.5, 116.2, .1), square(5.5, 118.6, .1), square(5.0, 118.9, .1), square(3.0, 119.2, .1)], marble, angle=20)); X([block((.12, 10.2, 1.2), (5.45*s, 0, 117.4), glass, 0) for s in (1, -1)] + [block((10.2, .12, 1.2), (0, 5.45*s, 117.4), glass, 0) for s in (1, -1)])
    rows = []
    for j in range(19):
        u = j/18; z = 118.6 + 14*u; r = 3.35*math.sin(math.pi*min(1, u*.93 + .15))**.75*(1 - .25*u)*(1 if u < .97 else .3)
        rows.append([(math.cos(a)*r*(1 + .17*math.sin(a*6 + u*5)) + .5*math.sin(u*4)*u, math.sin(a)*r*(1 + .17*math.sin(a*6 + u*5)), z + .9*math.sin(a*3 + 1)*u*(1 - u)*2) for a in [2*math.pi*i/42 for i in range(42)]])
    P(loft(rows, gold, 'flame', 50))
    P(block((150, 150, 4), (0, 0, -2.02), lawn, 0))
    for i in range(30):
        a = random.uniform(0, 6.28); r = random.uniform(52, 73); x, y, h = math.cos(a)*r, math.sin(a)*r, random.uniform(5, 9); P(tube([(x, y, 0), (x, y, h*.6)], .22, mat('Trunk', (.16, .10, .06), .9), 6)); P(ball((x, y, h), (h*.42, h*.42, h*.36), mat('Leaves', (.06, .15, .045), 1), 10))
    join(T, 'Monas')


def batu():
    """Ferris wheel of the town square in Batu, with the apple of the city. The wheel turns in the game."""
    T = []; P, X = T.append, T.extend; hub = V((0, 0, 17.5)); r = 14.0; n = 16
    white = mat('Paint wheel', (.62, .64, .66), .4)
    for s in (1, -1):
        y = 2.5*s
        for x in (-9.5, 9.5):
            P(bar((x, y*1.7, 0), hub + V((0, y*.8, 0)), .34, white)); P(bar((x*.55, y*1.75, 0), hub + V((x*.06, y*.8, -2)), .20, white))
            for k in range(1, 6): u, w = k/6, (k + .7)/6; P(bar(V((x, y*1.7, 0)).lerp(hub, u), V((x*.55, y*1.75, 0)).lerp(hub, min(w, .95)), .10, white))
        P(bar((-6.2, y*1.35, 6), (6.2, y*1.35, 6), .18, white)); P(bar((-3.9, y*1.2, 10.3), (3.9, y*1.2, 10.3), .14, white))
    P(disc(17, -4, .15, step)); P(lathe([(.1, 16), (.1, 16.4), (1.2, 16.4), (1.2, 16)], white, 'Z', 48)); P(block((9, 5.5, 1.1), (0, 0, .6), mat('Paint green', (.05, .32, .12), .5))); P(block((4, 3, 2.9), (7.5, -5, 1.6), mat('Paint yellow', (.85, .60, .05), .5))); P(block((4.6, 3.6, .25), (7.5, -5, 3.15), mat('Paint red', (.70, .05, .05), .4)))
    red = MATS['Paint red']                       # A walk-in apple, as in the square.
    rows = [(0, 0), (.0, 2.2), (1.2, 3.7), (3.0, 4.35), (4.8, 4.1), (6.0, 3.0), (6.35, 1.6), (5.9, .5), (5.6, 0)]; P(lathe(rows, red, 'Z', 40, (-14, -7, 0))); P(tube([(-14, -7, 5.6), (-13.8, -7, 7.0), (-13.2, -7, 8.0)], [.22, .18, .24], MATS.get('Trunk') or mat('Trunk', (.16, .10, .06), .9))); P(ball((-11.9, -7, 7.7), (1.7, .7, .18), MATS['Paint green'], 14, R(.35, 'Y'))); P(block((1.5, .4, 2.3), (-14, -11.0, 1.15), dark, .2))
    P(disc(30, -4, .05, lawn)); join(T, 'BatuWheel')
    W = [lathe([(-2.4, 0), (-2.4, .9), (2.4, .9), (2.4, 0)], red, 'Y', 20)]
    for s in (1, -1):
        y = 1.55*s
        for q, w in ((r, .26), (r*.86, .17), (r*.45, .13)): W.append(lathe([(y - w, q - w), (y - w, q + w), (y + w, q + w), (y + w, q - w), (y - w, q - w)], white, 'Y', 64))
        for i in range(n):
            a, b = 2*math.pi*i/n, 2*math.pi*(i + .5)/n; e = V((math.cos(a), 0, math.sin(a))); f = V((math.cos(b), 0, math.sin(b)))
            W.append(bar(V((0, y*1.3, 0)), e*r + V((0, y, 0)), .13, white)); W.append(bar(e*r + V((0, y, 0)), f*r*.86 + V((0, y, 0)), .06, white)); W.append(bar(f*r*.86 + V((0, y, 0)), V((math.cos(b*2 - a), 0, math.sin(b*2 - a)))*r + V((0, y, 0)), .06, white))
    for i in range(n): a = 2*math.pi*i/n; e = V((math.cos(a), 0, math.sin(a)))*r; W.append(bar(e + V((0, -1.55, 0)), e + V((0, 1.55, 0)), .08, white))
    join(W, 'BatuRotor').location = hub
    for name, m in (('Red', red), ('Yellow', MATS['Paint yellow']), ('Green', MATS['Paint green'])):
        G = [lathe([(-3.3, 0), (-3.3, .7), (-2.8, 1.35), (-2.0, 1.6), (-1.7, 1.6), (-1.65, 1.35), (-2.5, 1.0), (-2.5, 0)], m, 'Z', 20), lathe([(-.85, 1.5), (-.5, 1.32), (-.12, .75), (0, 0)], m, 'Z', 20)] + [bar((math.cos(a)*1.45, math.sin(a)*1.45, -1.7), (math.cos(a)*1.38, math.sin(a)*1.38, -.8), .07, white) for a in [i*math.pi/3 for i in range(6)]]
        join(G, 'BatuGondola' + name)


def melt(obs, m, voxel, name, soften=2, keep=.5):
    ob = join(obs, name)
    for kind, args in (('REMESH', dict(mode='VOXEL', voxel_size=voxel)), ('SMOOTH', dict(iterations=soften, factor=.5)), ('DECIMATE', dict(ratio=keep))):
        md = ob.modifiers.new(kind, kind)
        for k, v in args.items(): setattr(md, k, v)
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get())); ob.modifiers.clear(); ob.data = me; me.shade_smooth(); me.materials.clear(); me.materials.append(m); return ob


def gwk():
    """Garuda Wisnu Kencana: 75 m of copper on a building of 46 m. Vishnu sits on the shoulders of the bird Garuda."""
    T = []; P, X = T.append, T.extend
    # The building: white, with a dark gate, then grey steps that narrow towards the statue.
    P(block((72, 58, 22), (0, 4, 11), white, .3)); P(block((76, 62, 1.6), (0, 4, 22.6), step, .1)); P(block((46, 20, 17), (0, -32, 8.5), white, .3)); P(block((48, 21, 1.2), (0, -32, 17.3), step, .1))
    P(block((20, 1.2, 11), (0, -42.2, 5.5), dark, .1)); X([block((1.6, 1.8, 13), (x, -42.4, 6.5), stone, .1) for x in (-11.5, -5.8, 0, 5.8, 11.5)]); P(block((27, 2.2, 1.8), (0, -42.4, 12.6), stone, .1))
    for i in range(7):
        w = 50 - i*3.0; z = 23.4 + i*3.2; P(block((w, w*.84, 2.3), (0, 4, z + 1.15), white if i % 2 else step, .15)); P(block((w - 2, w*.84 - 2, .9), (0, 4, z + 2.75), stone, .05))
        if i < 6: X([block((.9, .3, 1.5), (-w/2 + 2 + k*3.1, 4 - w*.42 - .05, z + 1.2), dark, 0) for k in range(int((w - 4)/3.1) + 1)])
    base = 46.0; S = []; A = S.append
    e = lambda x, y, z, rx, ry, rz, rot=None: A(ball((x, y, base + z), (rx, ry, rz), bronze, 18, rot))
    # Rock and tail feathers, then Garuda: crouching, chest forward, arms spread, beak and round eyes.
    e(0, 3, 4, 15, 12, 6); e(0, 5, 9, 12, 10, 7); e(0, 0, 18, 9.5, 8.5, 10); e(0, -4, 22, 8, 6.5, 7)
    for s in (1, -1):
        e(8.5*s, -4, 11, 5.0, 7.5, 5.5, R(.5*s)); e(9.5*s, -8, 6, 3.4, 4.0, 5.5); e(9.5*s, -12, 2.6, 3.6, 5.0, 1.8); e(10*s, -2, 24, 4.6, 4.6, 5.2)
        S.append(tube([(10*s, -2, base + 25), (17*s, -5, base + 21), (21*s, -9, base + 27)], [3.4, 2.9, 2.2], bronze, 12)); e(21.5*s, -9.5, 29.5, 2.4, 2.2, 3.0)
    e(0, -8, 31, 5.4, 5.6, 5.6); e(0, -13.5, 30.2, 2.7, 3.6, 1.9); e(0, -16.3, 28.4, 1.4, 1.5, 2.1); e(0, -12.2, 27.3, 2.8, 3.2, 1.2)
    for s in (1, -1): e(2.7*s, -12.4, 32.8, 1.5, 1.2, 1.5); e(5.6*s, -7, 32, 1.3, 2.2, 3.2)
    for i in range(7): a = (i - 3)*.33; S.append(tube([(math.sin(a)*4, -6, base + 34), (math.sin(a)*7.5, -4, base + 38.5)], [1.7, .5], bronze, 8))
    # Wings: three rows of feathers in a fan on each side, 65 m from tip to tip.
    for s in (1, -1):
        for row, (long, first, last, count, y) in enumerate(((27, -.18, 1.28, 13, 7.5), (20, -.10, 1.22, 11, 5.6), (13, -.02, 1.15, 8, 4.0))):
            for i in range(count):
                a = first + (last - first)*i/(count - 1); d = V((math.cos(a)*s, .10, math.sin(a))); o = V((7.5*s, y, base + 23)); L = long*(.80 + .24*math.sin(math.pi*(i + 1)/(count + 1)))
                S.append(tube([o, o + d*L*.5, o + d*L*.86, o + d*L], [1.5, 1.75, 1.45, .35], bronze, 8))
    # Vishnu: seated, upright, four arms, tall crown.
    e(0, 1, 38, 8.0, 7, 4.5); e(0, 1, 46, 5.8, 4.6, 8.0); e(0, -.5, 51, 6.6, 4.6, 4.6)
    for s in (1, -1):
        S.append(tube([(4*s, 0, base + 39), (9.5*s, -6, base + 39.5), (6.0*s, -9.5, base + 35.5)], [3.6, 3.0, 2.2], bronze, 12)); e(7.0*s, 0, 53, 2.7, 2.7, 2.7)
        S.append(tube([(7*s, 0, base + 53), (10.5*s, -3, base + 46), (7.0*s, -8.5, base + 47)], [2.2, 1.9, 1.4], bronze, 12)); e(6.5*s, -9.4, 48.6, 1.3, 1.2, 2.2)
        S.append(tube([(6.5*s, 1.5, base + 53), (12*s, 1, base + 52), (13.5*s, -1, base + 59)], [2.0, 1.7, 1.2], bronze, 12)); e(13.6*s, -1.3, 61.2, 2.2, .8, 2.2)
    e(0, -.6, 56, 2.4, 2.4, 2.6); e(0, -1.2, 60.4, 3.3, 3.5, 4.0); e(0, -4.5, 60.0, .6, .9, .9)
    for s in (1, -1): e(3.3*s, -.5, 60, .7, 1.1, 1.8)
    S.append(lathe([(z + base, r) for z, r in ((62.2, 3.6), (63.4, 4.1), (64.2, 3.4), (65.4, 3.5), (66.2, 2.8), (67.6, 2.7), (68.4, 2.0), (70, 1.7), (72, .9), (75, .05))], bronze, 'Z', 24, (0, -.4, 0)))
    P(melt(S, bronze, .55, 'statue', 1, .42))
    P(lathe([(z + base, r) for z, r in ((63.2, 4.0), (63.5, 4.45), (63.9, 4.0))], gold, 'Z', 32, (0, -.4, 0))); P(lathe([(z + base, r) for z, r in ((65.6, 3.4), (65.8, 3.75), (66.1, 3.3))], gold, 'Z', 32, (0, -.4, 0))); P(lathe([(z + base, r) for z, r in ((51.4, 4.6), (51.0, 5.4), (50.4, 5.2))], gold, 'Z', 32, (0, -1.6, 0)))
    # The limestone hill it stands on.
    rows = []
    for z, r in ((-6, 96), (.02, 84)): rows.append([(math.cos(a)*r*(1 + .06*math.sin(a*5)), math.sin(a)*r*.8*(1 + .06*math.sin(a*7)), z) for a in [2*math.pi*i/40 for i in range(40)]])
    P(loft(rows, lawn)); join(T, 'GWK')


def attaawun():
    """Atta'awun mosque on the Puncak pass: silver domes over red tiled roofs, cream walls, a square tower."""
    T = []; P, X = T.append, T.extend
    def hip(x, y, w0, w1, z0, z1, m=tile, over=1.0):
        P(loft([[(x + sx*w, y + sy*w, z) for sx, sy in ((1, -1), (1, 1), (-1, 1), (-1, -1))] for w, z in ((w0 + over, z0), (w0 + over, z0 + .25), (w1, z1))], m, angle=20))
        for k in range(1, 5):                      # Rows of tiles.
            u = k/5; w = (w0 + over)*(1 - u) + w1*u; z = z0 + .27 + (z1 - z0 - .25)*u; P(loft([[(x + sx*q, y + sy*q, h) for sx, sy in ((1, -1), (1, 1), (-1, 1), (-1, -1))] for q, h in ((w + .06, z - .03), (w - .06, z + .08))], m, caps=False))
    def dome(x, y, r, z, tall, ribs=16):
        P(lathe([(z + tall*math.sin(a), r*math.cos(a)) for a in [math.pi/2*i/12 for i in range(13)]], silver, 'Z', 56, (x, y, 0))); P(lathe([(z - .5, r*.98), (z - .5, r + .35), (z + .15, r + .35), (z + .15, r*.95)], cream, 'Z', 56, (x, y, 0)))
        for i in range(ribs): q = 2*math.pi*i/ribs; P(tube([(x + math.cos(q)*r*math.cos(a)*1.003, y + math.sin(q)*r*math.cos(a)*1.003, z + tall*math.sin(a)*1.003) for a in [math.pi/2*k/6 for k in range(7)]], .07, stone, 4))
        P(tube([(x, y, z + tall), (x, y, z + tall + r*.42)], [.14, .05], silver)); P(ball((x, y, z + tall + .35), .32, silver, 10))
    P(block((74, 60, 3.2), (0, 4, .6), stone, .2)); P(block((66, 52, 1.0), (0, 5, 2.6), step, .1)); P(block((9, 14, .5), (0, -31, .9), step, .05)); [P(block((9, 1.2, .36), (0, -25.6 - i*1.2, 2.5 - i*.36), step, .03)) for i in range(6)]
    P(block((36, 30, 8.0), (0, 8, 7.0), cream, .15)); hip(0, 8, 19, 14.6, 10.6, 13.4); P(block((27, 25, 3.0), (0, 8, 14.4), cream, .1)); hip(0, 8, 14.2, 12.6, 15.7, 16.8)
    P(lathe([(16.6, 12.4), (19.6, 12.4)], cream, 'Z', 56, (0, 8, 0))); [P(rbox((2.5, .3, 2.0), V((0, 8, 18.1)) + R(2*math.pi*i/24) @ V((0, -12.42, 0)), glass, .02, 1, R(2*math.pi*i/24))) for i in range(24)]; dome(0, 8, 12.9, 20.0, 6.2, 24)
    for x, y in ((-19, -9), (19, -9), (-19, 25), (19, 25)): P(block((9.5, 9.5, 7), (x, y, 6.5), cream, .1)); hip(x, y, 5.0, 3.7, 9.8, 11.8); P(lathe([(11.6, 3.6), (12.8, 3.6)], cream, 'Z', 32, (x, y, 0))); dome(x, y, 4.1, 13.1, 2.3, 12)
    # Porch with columns, tall windows with arches.
    P(block((42, 8, 1.0), (0, -10.5, 9.0), cream, .1)); hip(0, -9.5, 6.2, 3.8, 9.5, 12.0); P(lathe([(11.8, 3.5), (12.9, 3.5)], cream, 'Z', 32, (0, -9.5, 0))); dome(0, -9.5, 4.0, 13.2, 2.2, 12)
    X([tube([(x, -14, 3), (x, -14, 8.6)], .42, cream, 14) for x in (-13, -8.5, -4, 4, 8.5, 13)]); P(block((34, .3, 4.2), (0, -7.12, 5.6), glass, 0)); X([block((.4, .5, 4.4), (-15 + i*3.0, -7.2, 5.6), mat('Wood', (.22, .10, .05), .6), .03) for i in range(11)]); P(block((5.2, .25, 1.1), (0, -14.6, 9.0), mat('Sign', (.02, .20, .13), .4), .03))
    for s in (1, -1):
        for i in range(5): P(block((.3, 2.6, 5.0), (18.1*s, 0 + i*4.4, 7.2), glass, 0)); P(lathe([(-.12, 0), (-.12, 1.3), (.12, 1.3), (.12, 0)], glass, 'X', 24, (18.12*s, i*4.4, 9.7)))
    # The tower: slats up the sides, three red roofs, a small dome.
    x, y = 30, 14; P(block((7.4, 7.4, 34), (x, y, 17), cream, .1)); X([rbox((.7, .35, 27), V((x, y, 17.5)) + R(k*math.pi/2) @ V((-2.4 + i*1.6, -3.72, 0)), MATS['Wood'] if i % 2 else dark, .02, 1, R(k*math.pi/2)) for k in range(4) for i in range(4)])
    hip(x, y, 4.0, 2.9, 32.6, 34.4, over=1.3); P(block((5.6, 5.6, 3.6), (x, y, 35.8), cream, .1)); X([rbox((3.4, .2, 2.0), V((x, y, 35.9)) + R(k*math.pi/2) @ V((0, -2.85, 0)), dark, .02, 1, R(k*math.pi/2)) for k in range(4)]); hip(x, y, 3.0, 2.0, 37.4, 39.0, over=1.0); P(block((3.6, 3.6, 1.6), (x, y, 39.5), cream, .05)); hip(x, y, 1.9, 1.5, 40.1, 40.9, over=.7); dome(x, y, 1.7, 41.0, 1.5, 8)
    # Tea grows right up to the walls.
    tea = mat('Tea', (.075, .19, .045), 1); P(block((120, 92, 5), (4, 8, -2.6), lawn, 0))
    for i in range(12):
        z = .15; yy = 38 + i*1.7 if i < 8 else -30 - (i - 8)*1.7; P(rbox((92 - (i % 3)*7, 1.15, .95), (2 + (i % 2)*3, yy, z + .35), tea, .35, 2))
    for s in (1, -1):
        for i in range(9): P(rbox((1.15, 46, .95), (s*(39 + i*1.7) + 2, 6, .5), tea, .35, 2))
    join(T, 'Attaawun')


for build in (tugu_pahlawan, monas, batu, gwk, attaawun): build()
os.makedirs(os.path.join(ROOT, 'blender', 'files'), exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, 'blender', 'files', 'landmarks.blend'), check_existing=False)
bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, 'models', 'landmarks.glb'), export_format='GLB', export_yup=True, export_apply=True)
print('SAVED landmarks', {o.name: (sum(len(p.vertices) - 2 for p in o.data.polygons), [round(v, 1) for v in o.dimensions]) for o in bpy.data.objects})
