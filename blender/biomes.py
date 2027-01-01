"""What stands beside the designed highways: trees, rocks, towers and one gate or building per map.
    blender -b --factory-startup -P blender/biomes.py      (writes models/biomes.glb)
Few triangles and clear shapes: hundreds of them are on screen at once. Each stands on z = 0, the front faces -y."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import *
import random

clear(); random.seed(4); V = Vector
bark, pale_bark = mat('Bark', (.10, .06, .05), .9), mat('Birch bark', (.72, .70, .64), .8)


def blob(at, r, m, seed, squash=.8, cuts=2, rough=.22):
    """A lump with flat facets."""
    rnd = random.Random(seed); bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=cuts, radius=1)
    for v in bm.verts: v.co *= 1 + rnd.uniform(-rough, rough)
    bmesh.ops.scale(bm, vec=(r, r, r*squash), verts=bm.verts); bmesh.ops.translate(bm, vec=at, verts=bm.verts); return finish(bm, 'blob', [m], 1)


def stick(a, b, r0, r1, m, seg=5):
    a, b = V(a), V(b); d = (b - a).normalized(); x = d.orthogonal().normalized(); y = d.cross(x); bm = bmesh.new()
    rows = [[bm.verts.new(p + (x*math.cos(2*math.pi*i/seg) + y*math.sin(2*math.pi*i/seg))*r) for i in range(seg)] for p, r in ((a, r0), (b, r1))]
    for i in range(seg): bm.faces.new((rows[0][i], rows[0][(i+1) % seg], rows[1][(i+1) % seg], rows[1][i]))
    bm.faces.new(rows[1]); return finish(bm, 'stick', [m], 30)


def box(size, at, m, turn=0.0, tilt=0.0):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if tilt: bmesh.ops.rotate(bm, verts=bm.verts, matrix=Matrix.Rotation(tilt, 3, 'Y'))
    if turn: bmesh.ops.rotate(bm, verts=bm.verts, matrix=Matrix.Rotation(turn, 3, 'Z'))
    bmesh.ops.translate(bm, vec=at, verts=bm.verts); return finish(bm, 'box', [m], 20)


def cone(z0, z1, r, m, seg=7, seed=0, top=0.0):
    rnd = random.Random(seed); bm = bmesh.new(); ring = [bm.verts.new((math.cos(2*math.pi*i/seg + seed)*r*rnd.uniform(.88, 1.1), math.sin(2*math.pi*i/seg + seed)*r*rnd.uniform(.88, 1.1), z0 + rnd.uniform(-.12, .12)*r*.4)) for i in range(seg)]
    tip = bm.verts.new((0, 0, z1)); [bm.faces.new((ring[i], ring[(i+1) % seg], tip)) for i in range(seg)]; bm.faces.new(ring[::-1]); return finish(bm, 'cone', [m], 1)


def slab(outline, z0, z1, m, shrink=1.0, name='slab'):
    bm = bmesh.new(); a = [bm.verts.new((x, y, z0)) for x, y in outline]; b = [bm.verts.new((x*shrink, y*shrink, z1)) for x, y in outline]; n = len(a)
    for i in range(n): bm.faces.new((a[i], a[(i+1) % n], b[(i+1) % n], b[i]))
    bm.faces.new(b); return finish(bm, name, [m], 1)


def ragged(r, n, seed, amount=.18): rnd = random.Random(seed); return [(math.cos(2*math.pi*i/n)*r*rnd.uniform(1 - amount, 1 + amount), math.sin(2*math.pi*i/n)*r*rnd.uniform(1 - amount, 1 + amount)) for i in range(n)]


# ---- Blossoms
def blossom(name, a, b, seed):
    A, C = mat(name + ' light', a, .9), mat(name + ' deep', b, .9); rnd = random.Random(seed)
    join([stick((0, 0, -.6), (.2, 0, 2.2), .30, .20, bark), stick((.2, 0, 2.1), (1.3, .4, 3.7), .16, .08, bark), stick((.2, 0, 2.1), (-1.1, -.4, 3.8), .16, .08, bark)]
         + [blob((x, y, z), r, m, seed + i, .72, 1) for i, (x, y, z, r, m) in enumerate(((0, 0, 4.9, 2.2, A), (1.7, .5, 4.3, 1.6, C), (-1.6, -.5, 4.4, 1.7, A), (.3, -1.5, 4.2, 1.4, C), (-.2, 1.5, 4.5, 1.5, A)))], name)


blossom('Maple', (.80, .20, .05), (.58, .09, .04), 14); blossom('MapleGold', (.90, .50, .08), (.78, .32, .05), 21); blossom('Sakura', (.95, .42, .52), (.86, .28, .42), 3); blossom('SakuraPale', (.98, .68, .72), (.95, .52, .60), 9)
# ---- Conifers and other trees
def fir(name, colors, seed):
    parts = [stick((0, 0, -.8), (0, 0, 1.6), .26, .2, bark)]
    for i, (z0, z1, r) in enumerate(((1.0, 4.6, 2.05), (2.9, 6.5, 1.65), (4.9, 8.2, 1.2), (6.7, 9.9, .78))): parts.append(cone(z0, z1, r, colors[i % len(colors)], 7, seed + i))
    join(parts, name)


fir('Fir', [mat('Fir dark', (.035, .10, .065), .95), mat('Fir', (.05, .145, .085), .95)], 2); fir('SnowFir', [mat('Frost', (.80, .87, .95), .8), mat('Fir blue', (.10, .22, .25), .95)], 5)
leaf = mat('Birch leaf', (.42, .48, .10), .9); join([stick((0, 0, -.5), (.15, 0, 6), .15, .07, pale_bark)] + [blob((x, y, z), r, leaf, i, 1.25, 1) for i, (x, y, z, r) in enumerate(((.1, 0, 6.2, 1.25), (.6, .3, 4.7, 1.0), (-.5, -.3, 4.9, 1.05)))], 'Birch')
flat = mat('Acacia leaf', (.30, .34, .09), .9); join([stick((0, 0, -.5), (.4, 0, 3.4), .26, .18, bark), stick((.4, 0, 3.3), (2.2, .3, 5.0), .14, .07, bark), stick((.4, 0, 3.3), (-1.6, -.3, 5.1), .14, .07, bark)] + [blob((x, y, z), r, flat, i + 20, .26, 1) for i, (x, y, z, r) in enumerate(((.3, 0, 5.7, 3.0), (2.3, .4, 5.2, 2.0), (-1.9, -.3, 5.3, 2.1)))], 'Acacia')
shrub = mat('Shrub', (.11, .20, .07), .95); join([blob((0, 0, .35), .9, shrub, 1, .7, 1), blob((.8, .3, .25), .6, shrub, 2, .7, 1)], 'Shrub')
dry = mat('Dry grass', (.40, .27, .09), .95); join([cone(-.1, 1.0, .55, dry, 5, 1), blob((.5, .1, .2), .5, dry, 3, .6, 1)], 'DryBush')
hay = mat('Hay', (.72, .50, .16), .95); join([lathe([(-.7, 0), (-.7, .85), (.7, .85), (.7, 0)], hay, 'X', 12, (0, 0, .8))], 'HayBale')
green = mat('Cactus', (.10, .27, .14), .9); join([stick((0, 0, -.3), (0, 0, 4.4), .36, .30, green, 7), stick((0, 0, 1.9), (1.2, 0, 2.1), .22, .22, green, 6), stick((1.15, 0, 2.0), (1.25, 0, 3.5), .22, .18, green, 6), stick((0, 0, 2.5), (-1.0, 0, 2.7), .2, .2, green, 6), stick((-.95, 0, 2.6), (-1.0, 0, 3.7), .2, .16, green, 6)], 'Cactus')
# ---- Rocks
red, red2, band = mat('Red rock', (.52, .17, .09), .95), mat('Red rock light', (.68, .28, .14), .95), mat('Red band', (.38, .11, .07), .95)
join([blob((0, 0, .6), 1.6, red2, 4, .8, 1, .3), blob((1.4, .5, .3), 1.0, red, 6, .8, 1, .3)], 'RedRock')
o = ragged(11, 11, 5); join([slab([(x*1.5, y*1.5) for x, y in o], -3, 5, red2, .74), slab([(x*1.02, y*1.02) for x, y in o], 5, 11, red, .97), slab([(x*1.01, y*1.01) for x, y in o], 11, 13.5, band, .99), slab(o, 13.5, 19, red2, .94)], 'Mesa')
grey, grey2, snow = mat('Grey rock', (.25, .28, .31), .95), mat('Grey rock light', (.38, .41, .43), .95), mat('Snow', (.86, .91, .97), .7)
join([blob((0, 0, .6), 1.7, grey2, 7, .85, 1, .3), blob((-1.3, .6, .3), 1.1, grey, 8, .8, 1, .3)], 'GreyRock'); join([blob((0, 0, .5), 1.6, grey, 12, .8, 1, .3), blob((.05, 0, .95), 1.45, snow, 13, .62, 1, .2)], 'SnowRock')
# ---- Houses and towers
wood, roof, lit = mat('Cabin wood', (.24, .11, .05), .85), mat('Cabin roof', (.30, .06, .05), .8), mat('Warm window', (1, .62, .22), .5, 0, 2.2)
def gable(w, d, z0, z1, m):
    bm = bmesh.new(); p = [bm.verts.new(q) for q in ((-w, -d, z0), (w, -d, z0), (w, d, z0), (-w, d, z0), (0, -d, z1), (0, d, z1))]
    for f in ((0, 1, 4), (2, 3, 5), (1, 2, 5, 4), (3, 0, 4, 5)): bm.faces.new([p[i] for i in f])
    return finish(bm, 'gable', [m], 1)
join([box((8, 7, 4.4), (0, 0, 1.6), wood), gable(4.9, 4.3, 3.7, 7.0, roof), box((1.0, 1.0, 2.6), (2.3, 1.2, 6.2), grey)] + [box((1.1, .1, 1.1), (x, -3.52, 2.3), lit) for x in (-2.2, 2.2)] + [box((.1, 1.1, 1.1), (4.02, y, 2.3), lit) for y in (-1.6, 1.6)], 'Cabin')
night = [mat('Tower %d' % i, c, .5) for i, c in enumerate(((.030, .035, .085), (.045, .035, .10), (.025, .05, .10)))]; panes = [mat('Pane %d' % i, c, .5, 0, e) for i, (c, e) in enumerate((((1, .72, .34), 2.0), ((.45, .78, 1), 1.8), ((1, .35, .62), 2.2)))]


def tower(name, w, d, tall, wall, seed, strip=0):
    rnd = random.Random(seed); parts = [box((w, d, tall + 4), (0, 0, tall/2 - 2), night[wall])]; bm = bmesh.new(); mats = panes
    for side in range(4):                       # Lit rooms, in groups, as people leave them.
        wide = (w, d)[side % 2]; off = ((d, w)[side % 2])/2 + .06; cols = int(wide/2.6); rows = int(tall/3.6); turn = Matrix.Rotation(side*math.pi/2, 3, 'Z')
        for r in range(1, rows):
            c = 0
            while c < cols:
                long = rnd.choice((1, 1, 2, 3)); long = min(long, cols - c)
                if rnd.random() < .42:
                    x0, x1, z = -wide/2 + (c + .18)*wide/cols, -wide/2 + (c + long - .18)*wide/cols, r*3.6; f = bm.faces.new([bm.verts.new(turn @ V(p)) for p in ((x0, -off, z), (x1, -off, z), (x1, -off, z + 1.7), (x0, -off, z + 1.7))]); f.material_index = rnd.choice((0, 0, 0, 0, 1))
                c += long
    parts.append(finish(bm, 'rooms', mats, 1, False)); parts += [stick((0, 0, tall), (0, 0, tall*1.16), .3, .08, night[0], 4)]; join(parts, name)


tower('Block', 18, 15, 40, 0, 3, 0)
frond = mat('Palm leaf', (.10, .30, .09), .85); parts = [stick((0, 0, -.5), (.5, 0, 3.4), .26, .2, bark), stick((.5, 0, 3.3), (1.5, 0, 6.8), .2, .15, bark)]
for i in range(8):
    a = i*math.pi/4 + .2; d = V((math.cos(a), math.sin(a), 0)); s = V((-d.y, d.x, 0))*.42; c = V((1.5, 0, 6.8)); bm = bmesh.new(); rows = [[bm.verts.new(c + d*r + s*w + V((0, 0, z))) for w in (1, 0, -1)] for r, z, w_ in ((.1, .1, 1), (1.5, .75, 1), (2.8, .35, 1), (3.9, -.9, 1))]
    for p, q in zip(rows, rows[1:]): bm.faces.new((p[0], p[1], q[1], q[0])); bm.faces.new((p[1], p[2], q[2], q[1]))
    for r in rows: r[1].co.z += .16
    parts.append(finish(bm, 'frond', [frond], 1, False))
join(parts, 'Palm'); straw = mat('Straw', (.62, .44, .17), .95); join([box((6, 5, 2.8), (0, 0, 1.1), hay), gable(4.0, 3.4, 2.4, 5.6, straw), box((1.2, .1, 2), (0, -2.53, 1.0), bark)], 'Hut')
# ---- One sight for every map. The gates reach over both directions: 41 m between their legs.
verm, black = mat('Vermilion', (.72, .09, .04), .6), mat('Lacquer', (.03, .03, .035), .5); W = 21.5
join([p for s in (1, -1) for p in (stick((s*(W + .8), 0, -4), (s*W, 0, 21), 1.25, 1.05, verm, 14), stick((s*(W + .9), 0, -4), (s*(W + .75), 0, 1.8), 1.55, 1.5, black, 14))] + [box((W*2 + 7, 1.5, 1.7), (0, 0, 15.6), verm), box((2.2, 1.0, 4.2), (0, 0, 18.4), verm), box((W*2 + 9, 2.1, 1.5), (0, 0, 21.2), verm)] + [box((W + 7, 2.9, 1.2), (s*(W/2 + 3.2), 0, 22.9), black, 0, -s*.045) for s in (1, -1)] + [box((1.2, 1.9, 2.2), (s*(W + 1), 0, 15.6), black) for s in (1, -1)], 'Torii')
bm = bmesh.new(); n = 22; rnd = random.Random(2); rows = []                       # A natural arch.
for i in range(n + 1):
    a = math.pi*i/n; c = V((math.cos(a)*29, 0, math.sin(a)*19 - 1)); out = V((math.cos(a), 0, math.sin(a))); thick = 5.5 + 5.5*abs(math.cos(a))**1.5; rows.append([bm.verts.new(c + (out*math.cos(b)*thick + V((0, 1, 0))*math.sin(b)*(5 + 3*abs(math.cos(a))))*rnd.uniform(.82, 1.15)) for b in [2*math.pi*k/9 for k in range(9)]])
for a, b in zip(rows, rows[1:]):
    for k in range(9): f = bm.faces.new((a[k], a[(k+1) % 9], b[(k+1) % 9], b[k])); f.material_index = 1 if rnd.random() < .35 else 0
join([finish(bm, 'arch', [red, red2], 1), blob((33, 3, 0), 9, red, 40, .6, 1, .25), blob((-34, -2, 0), 10, red2, 41, .6, 1, .25)], 'StoneArch')
log = mat('Log', (.33, .17, .07), .9); join([p for s in (1, -1) for y in (-2, 2) for p in (stick((s*W, y, -3), (s*W, y, 15), .75, .65, log, 8), stick((s*W, y, 9), (s*(W - 6), y, 14.4), .4, .4, log, 6))] + [stick((-W - 3, y, z), (W + 3, y, z), .8, .8, log, 8) for y, z in ((-2, 15.2), (2, 15.2), (0, 16.5))] + [box((16, .4, 3.0), (0, -3.0, 18.6), wood)], 'TimberGate')
ice, ice2 = mat('Ice', (.45, .74, .92), .15, 0, .12), mat('Ice light', (.78, .92, 1), .15, 0, .12); join([stick((s*(W + d), y, -3), (s*(W + d - 1), y, t), r, r*.25, m, 6) for s in (1, -1) for d, y, t, r, m in ((1.5, 0, 25, 3.0, ice), (5, 2, 17, 2.4, ice2), (4, -3, 12, 2.0, ice), (0, 3, 13, 1.5, ice2))] + [stick((-W - 1, 0, 17), (0, 0, 23.5), 1.6, 1.3, ice, 6), stick((W + 1, 0, 17), (0, 0, 23.5), 1.6, 1.3, ice, 6)] + [cone(18 - abs(x)*.16, 13.5 - abs(x)*.25 - (i % 3)*1.3, .7, ice2, 5, i) for i, x in enumerate(range(-16, 17, 4))], 'IceGate')
white, lamp = mat('White wall', (.84, .84, .80), .6), mat('Lamp', (1, .85, .45), .4, 0, 8); join([blob((0, 0, -4), 15, grey, 50, .62, 2, .18), blob((8, -5, -5), 9, grey2, 51, .6, 1, .2), lathe([(3, 0), (3, 3.6), (26, 2.3), (26, 0)], white, 'Z', 16), lathe([(9, 3.38), (9, 3.45), (14, 3.2), (14, 3.1)], verm, 'Z', 16), lathe([(19, 2.88), (19, 2.95), (24, 2.6), (24, 2.5)], verm, 'Z', 16), lathe([(26, 0), (26, 3.3), (26.6, 3.3), (26.6, 0)], black, 'Z', 16), lathe([(26.6, 0), (26.6, 1.7), (29.6, 1.7), (29.6, 0)], lamp, 'Z', 12), lathe([(29.6, 0), (29.6, 2.3), (31.8, .1), (31.8, 0)], verm, 'Z', 14), box((9, 7, 5), (-8, 3, 5), white), gable(5.3, 4.2, 7.4, 10.4, roof)], 'Lighthouse')
def mill(x, y, a): return [lathe([(-3, 0), (-3, 1.9), (52, 1.0), (52, 0)], white, 'Z', 10, (x, y, 0)), box((2.4, 5.5, 2.4), (x, y, 53), white)] + [(lambda b: (b.data.transform(Matrix.Translation((x, y - 3.2, 53)) @ Matrix.Rotation(a + k*2*math.pi/3, 4, 'Y')), b)[1])(slab([(-1.1, -.15), (1.0, -.15), (1.0, .15), (-1.1, .15)], 0, 27, white, .25)) for k in range(3)]
join(mill(0, 0, .3) + mill(-42, 46, 1.1) + mill(20, 92, 1.9), 'WindFarm')
stone, slate = mat('Castle stone', (.58, .55, .50), .9), mat('Slate', (.10, .15, .24), .7)
def keep(x, y, r, z, t): return [lathe([(-12, 0), (-12, r), (z, r), (z, r*1.14), (z + 2, r*1.14), (z + 2, 0)], stone, 'Z', 12, (x, y, 0)), lathe([(z + 2, r*1.1), (z + 2 + t, .05)], slate, 'Z', 12, (x, y, 0))] + [(lambda b: (b.data.transform(Matrix.Translation((x, y, z - 5)) @ Matrix.Rotation(k*1.57, 4, 'Z')), b)[1])(box((1.1, .3, 2.2), (0, -r, 0), lit)) for k in range(4)]
join([blob((0, 4, -9), 30, grey, 60, .62, 2, .16), box((30, 22, 26), (0, 4, 15), stone), box((26, 18, 3), (0, 4, 29), slate)] + keep(-15, -7, 4.2, 34, 13) + keep(15, -7, 4.2, 30, 12) + keep(-15, 15, 4, 28, 11) + keep(15, 15, 5, 46, 17) + keep(0, 4, 5.5, 40, 16) + [box((1.5, .3, 3), (x, -7.1, z), lit) for x in (-8, -3, 3, 8) for z in (12, 20)], 'Castle')
old, old2 = mat('Old stone', (.55, .46, .34), .95), mat('Old stone dark', (.40, .33, .25), .95); parts = []
for deck, (z0, tall, pier, wide, step) in enumerate(((-4, 21.5, 3.0, 6.0, 46.2), (18.6, 9.5, 1.4, 4.6, 15.4))):          # Two rows of arches; the road goes through a large one.
    for i in range(-3 if not deck else -8, 4 if not deck else 9):
        x = (i + .5)*step; parts.append(box((pier, wide, tall), (x, 0, z0 + tall/2), old if i % 2 else old2)); n = 10; r = (step - pier)/2; bm = bmesh.new(); c = x + step/2; flat = .36 if not deck else .8; top = z0 + tall; rows = []
        for q in range(n + 1):
            a = math.pi*q/n; px, pz = c - math.cos(a)*r, top - r*flat + math.sin(a)*r*flat; rows.append([bm.verts.new((px, y, z)) for y, z in ((-wide/2, pz), (wide/2, pz), (wide/2, top + 1.2), (-wide/2, top + 1.2))])
        for p, q in zip(rows, rows[1:]):
            for a in range(4): bm.faces.new((p[a], p[(a+1) % 4], q[(a+1) % 4], q[a]))
        if i < (3 if not deck else 8): parts.append(finish(bm, 'span', [old], 1))
    parts.append(box((step*(6.1 if not deck else 16.1), wide + .8, 1.3), (0, 0, z0 + tall + 1.5), old2))
join(parts, 'Aqueduct')
pylon, rope, warm = mat('Pylon', (.62, .62, .66), .7), mat('Cable', (.70, .70, .74), .5, .3), mat('Bridge lamp', (1, .80, .45), .5, 0, 7); parts = []; E = 19.6
for s in (1, -1):
    parts += [stick((s*(E + 2.6), 0, -24), (s*(E - 1.5), 0, 62), 2.2, 1.3, pylon, 8)]
    for way in (1, -1):
        for i in range(1, 10): top = 60 - (9 - i)*3.4; parts.append(stick((s*(E - 1.1 + .05*(60 - top)), 0, top), (s*(E + .5), way*(8 + i*9), -2.5), .10, .10, rope, 4))
parts += [box((E*2 + 2, 2.4, 2.4), (0, 0, 27), pylon), box((E*2 - 3, 2.0, 2.0), (0, 0, 57), pylon)] + [box((E*2, .25, .3), (0, y, 25.6), warm) for y in (-1.2, 1.2)] + [box((1.0, 1.0, 1.2), (s*(E - 1.5), 0, 63.2), mat('Beacon', (1, .05, .03), .4, 0, 9)) for s in (1, -1)]
join(parts, 'CableBridge')
parts = [stick((0, y*5, -14), (0, y*1.2, 34), 1.1, .8, white, 8) for y in (1, -1)]; hub = V((0, 0, 34)); cabins = [mat('Cabin %d' % i, c, .5) for i, c in enumerate(((.85, .12, .10), (.95, .62, .08), (.08, .42, .70), (.92, .92, .88)))]
for side in (-1.6, 1.6):
    ring = [hub + V((math.cos(2*math.pi*i/36)*28, side, math.sin(2*math.pi*i/36)*28)) for i in range(36)]; parts += [stick(a, b, .32, .32, white, 5) for a, b in zip(ring, ring[1:] + ring[:1])] + [stick(hub + V((0, side, 0)), ring[i], .14, .14, rope, 4) for i in range(0, 36, 2)]
parts += [box((2.6, 3.0, 2.8), hub + V((math.cos(2*math.pi*i/18)*28, 0, math.sin(2*math.pi*i/18)*28 - 1.6)), cabins[i % 4]) for i in range(18)] + [lathe([(-2.4, 0), (-2.4, 1.6), (2.4, 1.6), (2.4, 0)], verm, 'Y', 12, hub), box((20, 16, 14), (0, 0, -7), grey2)]
join(parts, 'SkyWheel')
bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, 'models', 'biomes.glb'), export_format='GLB', export_yup=True, export_apply=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, 'blender', 'files', 'biomes.blend'), check_existing=False)
print('SAVED biomes', {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects})
