"""Walls, fences and posts beside the road, another kind for every map:  blender -b --factory-startup -P blender/walls.py
Each is one piece of 40 m along y, from -20 to 20. x = 0 is the edge of the asphalt and +x points away from the road.
Everything is cut every 2 m, because scripts/highway.gd bends it along the road."""
import os, sys, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Matrix, Vector as V
from common import *

clear(); rnd = random.Random(12); ROT = Matrix.Rotation


def beam(x, z, w, h, m, y0=-20, y1=20, step=2.0, bevel=0):
    """A long bar: one box for every step."""
    n = round((y1 - y0)/step); return [rbox((w, step, h), (x, y0 + step*(i + .5), z), m, bevel, 1) for i in range(n)]


def post(x, y, h, r, m, top=None, seg=8, base=-.5):
    out = [lathe([(base, 0), (base, r), (h, r*.92), (h, 0)], m, 'Z', seg, (x, y, 0))]
    if top: out.append(lathe([(h - .02, r*1.25), (h + .12, r*1.25), (h + .18, 0)], top, 'Z', seg, (x, y, 0)))
    return out


def rope(x, z, sag, r, m, every):
    out = []
    for k in range(round(40/every)):
        y0 = -20 + k*every
        for i in range(4):
            a, b = i/4, (i + 1)/4; za, zb = z - sag*4*a*(1 - a), z - sag*4*b*(1 - b); out.append(rbox((r, every/4*1.02, r), (x, y0 + every*(a + b)/2, (za + zb)/2), m, 0, 1, ROT(math.atan2(zb - za, every/4), 3, 'X')))
    return out


def stone(x, y, z, size, m, turn=.5):
    """A rough block with chipped corners."""
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts: v.co = V((v.co.x*size[0], v.co.y*size[1], v.co.z*size[2])) + V([rnd.uniform(-.09, .09)*min(size) for _ in range(3)])
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(size)*.16, segments=1, affect='EDGES'); bm.transform(Matrix.Translation((x, y, z)) @ ROT(rnd.uniform(-turn, turn)*.2, 4, 'Z')); return finish(bm, 'stone', [m], 20)


def save_wall(name, parts): join(parts, 'Wall_' + name)


white, red, black = mat('White', (.84, .83, .80), .6), mat('Red', (.70, .035, .025), .5), mat('Black', (.02, .02, .022), .5)
steel, lamp, reflect = mat('Steel', (.40, .42, .45), .4, .7), mat('Lamp', (1, .72, .36), .4, 0, 6), mat('Reflector', (1, .25, .05), .4, 0, 2)
# Sakura: a vermilion shrine fence on a white stone foot.
verm, stone_w = mat('Vermilion', (.70, .085, .035), .55), mat('WhiteStone', (.72, .70, .66), .9)
P = beam(.30, .10, .44, .42, stone_w); [P.extend(post(.30, -19 + 2*i, 1.22 if i % 2 == 0 else 1.0, .085 if i % 2 == 0 else .055, verm, black if i % 2 == 0 else None)) for i in range(20)]; P += beam(.30, .92, .11, .13, verm) + beam(.30, .55, .07, .09, verm); save_wall('sakura', P)
# Golden Plains: a ranch fence of crooked posts and three rough planks.
old, old2 = mat('OldWood', (.30, .20, .11), .95), mat('OldWood2', (.38, .27, .16), .95); P = []
for i in range(16): P += [rbox((.16, .17, 1.9), (.32, -18.75 + 2.5*i, .45), old, .02, 1, ROT(rnd.uniform(-.06, .06), 3, 'X') @ ROT(rnd.uniform(-.05, .05), 3, 'Y'))]
for z in (.35, .75, 1.15): P += [rbox((.05, 2.04, .16), (.22, -19 + 2*i, z + rnd.uniform(-.02, .02)), old2 if (i + int(z*10)) % 2 else old, .008, 1, ROT(rnd.uniform(-.012, .012), 3, 'X')) for i in range(20)]
save_wall('savanna', P)
# Lavender Fields: a low dry stone wall with flat stones on top.
pale, pale2 = mat('PaleStone', (.56, .50, .44), .95), mat('PaleStone2', (.46, .40, .38), .95); P = []
for row in range(3): P += [stone(.42, -19.5 + 1.0*i + .5*(row % 2), .06 + .25*row, (.56 - .05*row, .98, .27), pale if (i*7 + row*3) % 5 < 3 else pale2) for i in range(40)]
P += [stone(.42, -19.4 + 1.25*i, .80, (.66, 1.2, .11), pale2 if i % 3 else pale) for i in range(32)]; save_wall('lavender', P)
# Salt Flats: striped poles with a rope between them.
sand_rope = mat('Rope', (.50, .40, .24), .95); P = []
for i in range(10):
    for k in range(5): P.append(lathe([(k*.34 - .1, 0), (k*.34 - .1, .075), (k*.34 + .24, .075), (k*.34 + .24, 0)], red if k % 2 else white, 'Z', 10, (.30, -18 + 4*i, 0)))
    P.append(lathe([(1.60, .0), (1.60, .12), (1.78, .12), (1.84, 0)], red, 'Z', 10, (.30, -18 + 4*i, 0)))
P += rope(.30, 1.35, .22, .045, sand_rope, 4) + rope(.30, .75, .20, .045, sand_rope, 4); save_wall('salt', P)
# Red Canyon: heavy blocks, red and white, on the edge of the drop.
rock, rock2 = mat('RedRock', (.48, .15, .055), .95), mat('RedRock2', (.58, .22, .09), .95)
P = [rbox((.62, 1.94, .36), (.42, -19 + 2*i, .10), rock if i % 2 else rock2, .05, 1) for i in range(20)] + [rbox((.36, 1.90, .62), (.40, -19 + 2*i, .56), white if i % 2 else red, .06, 2) for i in range(20)]; save_wall('canyon', P)
# Tropic Bay: a white balustrade by the sea.
aqua = mat('Aqua', (.06, .48, .52), .5); P = beam(.34, .12, .46, .30, white) + beam(.34, 1.02, .42, .13, white, bevel=.02)
for i in range(40): P.append(lathe([(.25, .05), (.36, .10), (.55, .115), (.76, .055), (.90, .09), (.97, .06)], white, 'Z', 8, (.34, -19.5 + i, 0)))
P += [rbox((.50, .46, 1.24), (.34, -15 + 10*i, .55), white, .03, 1) for i in range(4)] + [rbox((.56, .52, .10), (.34, -15 + 10*i, 1.20), aqua, .02, 1) for i in range(4)]; save_wall('tropic', P)
# Frozen Pass: a ploughed bank of snow with tall poles that mark the road.
snow, snow2, orange = mat('SnowBank', (.86, .90, .96), .9), mat('SnowBank2', (.74, .81, .91), .9), mat('Orange', (.95, .30, .02), .5); P = []
bm = bmesh.new(); rows = []
for i in range(41):
    h = .85 + .16*math.sin(i*.9) + .10*math.sin(i*2.3 + 1) if 0 < i < 40 else .85; rows.append([bm.verts.new((x, -20 + i, z*h)) for x, z in ((.02, -.1), (.12, .55), (.42, .96), (.95, 1.0), (1.5, .55), (1.9, -.1))])
for a, b in zip(rows, rows[1:]): [bm.faces.new((a[j], a[j+1], b[j+1], b[j])) for j in range(5)]
P.append(finish(bm, 'bank', [snow], 40)); P += [stone(.25 + rnd.random()*.3, -19 + 2.1*i, .16, (.5, .7, .4), snow2) for i in range(19)]
for i in range(5):
    for k in range(6): P.append(lathe([(k*.5, 0), (k*.5, .05), (k*.5 + .5, .05), (k*.5 + .5, 0)], orange if k % 2 else black, 'Z', 8, (.62, -16 + 8*i, .3)))
save_wall('snow', P)
# Pine Forest: stacked logs held by stakes.
bark, cut = mat('LogBark', (.20, .115, .055), .95), mat('LogCut', (.52, .36, .19), .9); P = []
for z, x, r in ((.20, .28, .24), (.20, .78, .24), (.60, .53, .25)):
    for k in range(5):
        y0 = -20 + 8*k + .06
        for i in range(4): P.append(lathe([(y0 + i*1.97, 0 if i == 0 else r), (y0 + i*1.97, r), (y0 + (i + 1)*1.97, r*.98), (y0 + (i + 1)*1.97, 0 if i == 3 else r)], bark, 'Y', 10, (x, 0, z)))
        for e in (y0 - .012, y0 + 7.89): P.append(lathe([(e, 0), (e, r*.86), (e + .015, r*.86), (e + .015, 0)], cut, 'Y', 10, (x, 0, z)))
for i in range(10): P += post(.0, -18 + 4*i, 1.0, .06, bark, None, 6) + post(1.06, -18 + 4*i, 1.0, .06, bark, None, 6)
save_wall('pines', P)
# Jungle Ruins: fallen temple stones, overgrown, with a carved pillar here and there.
temple, moss, gold = mat('TempleStone', (.34, .33, .26), .95), mat('Moss', (.11, .24, .055), .95), mat('CarvedGlow', (1, .62, .15), .5, 0, 3); P = []
for i in range(28):
    y = -19.3 + 1.43*i; h = rnd.uniform(.45, .95); P.append(stone(.48, y, h/2 - .1, (rnd.uniform(.6, .85), 1.34, h), temple)); rnd.random() < .6 and P.append(stone(.50, y, h - .08, (.66, 1.1, .09), moss))
for i in range(4): P += [rbox((.62, .62, 2.3), (.55, -15 + 10*i, 1.0), temple, .06, 1), rbox((.80, .80, .22), (.55, -15 + 10*i, 2.2), moss, .05, 1), rbox((.03, .22, .22), (.235, -15 + 10*i, 1.55), gold, .01, 1)]
save_wall('jungle', P)
# Autumn Hills: a split rail fence that zigzags.
rail, rail2 = mat('SplitRail', (.36, .22, .12), .95), mat('SplitRail2', (.46, .30, .17), .95); P = []
for i in range(10):
    y = -18 + 4*i; s = 1 if i % 2 else -1
    for z in range(4):
        for k in (-1, 1): P.append(rbox((.12, 2.06, .12), (.55 + s*.19*(-k)*.0 + k*s*.16, y + k*1.0, .15 + .30*z), rail if (z + i) % 2 else rail2, .02, 1, ROT(-s*.155, 3, 'Z')))
    P += [rbox((.10, .10, 1.7), (.55 - s*.34, y - 2, .65), rail, .015, 1, ROT(.16, 3, 'Y')), rbox((.10, .10, 1.7), (.55 - s*.34, y - 2, .65), rail, .015, 1, ROT(-.16, 3, 'Y'))]
save_wall('autumn', P)
# Midnight Run: a smooth concrete wall with small warm lamps and a steel rail on top.
conc, conc2 = mat('Concrete', (.36, .37, .41), .85), mat('Concrete2', (.28, .29, .33), .85)
P = beam(.34, .36, .44, .84, conc) + beam(.30, .03, .58, .30, conc2) + beam(.34, 1.06, .07, .07, steel) + [rbox((.05, .05, .28), (.34, -19 + 2*i, .91), steel, 0, 1) for i in range(20)] + [rbox((.04, .55, .09), (.11, -18 + 4*i, .56), lamp, .01, 1) for i in range(10)]; save_wall('night', P)
# Fjord Coast: Norwegian guard stones, upright and painted white on top.
grey, grey2 = mat('GuardStone', (.33, .35, .36), .9), mat('GuardStone2', (.25, .27, .29), .9); P = []
for i in range(16):
    y = -18.75 + 2.5*i; w, h = rnd.uniform(.42, .58), rnd.uniform(.85, 1.10); P += [stone(.40, y, h*.36 - .1, (w, .74, h*.80), grey if i % 3 else grey2), stone(.40, y, h*.90, (w*.84, .62, h*.34), white)]
save_wall('fjord', P)
# Volcano Isle: columns of basalt with fire in the cracks.
bas, bas2, fire = mat('BasaltWall', (.050, .044, .048), .85), mat('BasaltWall2', (.085, .075, .078), .85), mat('Fire', (1, .22, .02), .5, 0, 7); P = beam(.52, .10, .30, .24, fire)
for i in range(72): h = .55 + .55*abs(math.sin(i*.8)) + rnd.uniform(0, .30); P.append(lathe([(-.4, 0), (-.4, .30), (h, .28), (h, 0)], bas if i % 3 else bas2, 'Z', 6, (.34 + .42*(i % 2), -19.7 + .555*i, 0)))
save_wall('volcano', P)
# Alpine Run: granite posts with two red and white rails.
granite = mat('Granite', (.52, .53, .55), .9); P = []
for i in range(10): P += [stone(.36, -18 + 4*i, .50, (.40, .40, 1.25), granite, .1), rbox((.03, .10, .14), (.15, -18 + 4*i, .88), reflect, .005, 1)]
for z in (.48, .92): P += [rbox((.07, 1.98, .17), (.24, -19 + 2*i, z), red if (i + (z > .6)) % 2 else white, .015, 1) for i in range(20)]
save_wall('alpine', P)
# Light things that grow in the rough land between both roads. Their colour comes from the map.
plain = mat('Plain', (.5, .5, .5), 1)
def tuft():
    bm = bmesh.new()
    for i in range(26):
        a, r = rnd.uniform(0, 6.28), rnd.uniform(0, .42); p = V((math.cos(a)*r, math.sin(a)*r, 0)); d = V((math.cos(a), math.sin(a), 0))*rnd.uniform(.1, .45); s = V((-math.sin(a), math.cos(a), 0))*.035; h = rnd.uniform(.45, 1.05)
        q = [bm.verts.new(p + s), bm.verts.new(p - s), bm.verts.new(p + d*.45 - s*.7 + V((0, 0, h*.65))), bm.verts.new(p + d*.45 + s*.7 + V((0, 0, h*.65))), bm.verts.new(p + d + V((0, 0, h)))]; bm.faces.new(q[:4]); bm.faces.new((q[3], q[2], q[4]))
    return finish(bm, 'tuft', [plain], 60, recalc=False)
join([tuft()], 'Tuft')
os.makedirs(os.path.join(ROOT, 'models'), exist_ok=True); save('walls')
print('SAVED walls', {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects if o.type == 'MESH'})
