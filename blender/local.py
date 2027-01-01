"""What stands beside the road in one city and not in another:  blender -b --factory-startup -P blender/local.py
Every model stands on z = 0 with its front to -Y. data/maps.json ("street", "trees") says where they are used."""
import os, sys, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import *

clear()
random.seed(21)
bamboo = mat('Bamboo', (.52, .40, .16), .7); dry = mat('DryLeaf', (.72, .60, .28), .85); wood = mat('Wood', (.17, .095, .05), .75)
steel = mat('Steel', (.38, .39, .42), .35, .85); black = mat('Black', (.02, .02, .022), .6); white = mat('White', (.80, .80, .76), .6)
stone = mat('Stone', (.20, .19, .18), .9); gold = mat('Gold', (.80, .50, .10), .35, .7); green = mat('LampGreen', (.015, .10, .055), .45)
red = mat('Red', (.62, .03, .02), .5); yellow = mat('Yellow', (.90, .58, .04), .5); blue = mat('Blue', (.03, .14, .48), .5); leafy = mat('LeafGreen', (.06, .25, .05), .6)
glow = mat('LampGlow', (1, .80, .48), .3, 0, 7); lantern = mat('LanternGlow', (1, .10, .03), .4, 0, 2.2); skin_red = mat('MaskRed', (.55, .05, .03), .45)
apple, appleg, coco = mat('Apple', (.60, .05, .03), .35), mat('AppleGreen', (.35, .52, .08), .35), mat('Coconut', (.16, .38, .06), .5)
tarp = mat('Tarp', (.02, .20, .55), .55); tarp2 = mat('TarpOrange', (.85, .25, .03), .55); rubber = mat('Rubber', (.015, .015, .015), .9)


def pipe(points, radii, m, seg=8):
    bm = bmesh.new(); rings = []
    if not isinstance(radii, (list, tuple)): radii = [radii]*len(points)
    for i, p in enumerate(points):
        d = (Vector(points[min(i + 1, len(points) - 1)]) - Vector(points[max(i - 1, 0)])).normalized()
        u = d.cross(Vector((0, 1, 0))); u = u.normalized() if u.length > .01 else Vector((1, 0, 0)); v = d.cross(u)
        rings.append([bm.verts.new(Vector(p) + (u*math.cos(a) + v*math.sin(a))*radii[i]) for a in [2*math.pi*k/seg for k in range(seg)]])
    for a, b in zip(rings, rings[1:]):
        for i in range(seg): bm.faces.new((a[i], a[(i + 1) % seg], b[(i + 1) % seg], b[i]))
    bm.faces.new(rings[0]); bm.faces.new(rings[-1]); return finish(bm, 'pipe', [m], 50)


def ball(at, r, m, seg=12, squash=1.0):
    return lathe([(r*squash*math.sin(a), r*math.cos(a)) for a in [-math.pi/2 + math.pi*k/(seg//2) for k in range(seg//2 + 1)]], m, 'Z', seg, at)


def sheet(rows, m):
    """A thin cloth seen from both sides."""
    bm = bmesh.new(); g = [[bm.verts.new(p) for p in r] for r in rows]
    for a, b in zip(g, g[1:]):
        for i in range(len(a) - 1): bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    got = bmesh.ops.duplicate(bm, geom=list(bm.faces)); dup = [f for f in got['geom'] if isinstance(f, bmesh.types.BMFace)]
    bmesh.ops.translate(bm, vec=(0, .012, -.012), verts=list({v for f in dup for v in f.verts})); bmesh.ops.reverse_faces(bm, faces=dup)
    return finish(bm, 'sheet', [m], 60, recalc=False)


def wheel(at, r, m=rubber, axis='X'):
    x, y, z = at; parts = [lathe([(-.03, r - .05), (-.03, r), (.03, r), (.03, r - .05)], m, axis, 20, at), lathe([(-.05, 0), (-.05, .05), (.05, .05), (.05, 0)], steel, axis, 8, at)]
    for k in range(8):
        a = math.pi*k/4; parts.append(pipe([(x, y, z), (x, y + math.cos(a)*(r - .04), z + math.sin(a)*(r - .04))] if axis == 'X' else [(x, y, z), (x + math.cos(a)*(r - .04), y, z + math.sin(a)*(r - .04))], .008, steel, 4))
    return parts


# Bali: penjor, the bamboo arch put up for Galungan. It bows over the road, with a hanging end-piece and woven leaves.
arch = [(0, 0, 0), (0, 0, 2.5), (0, -.10, 4.6), (0, -.45, 6.3), (0, -1.15, 7.5), (0, -2.05, 8.1), (0, -2.9, 8.0), (0, -3.5, 7.45)]
parts = [pipe(arch, [.11, .105, .095, .08, .065, .052, .040, .028], bamboo, 8)]
for i in range(44):
    u = i/43*(len(arch) - 2) + .9; k = min(int(u), len(arch) - 2); p = Vector(arch[k]).lerp(Vector(arch[k + 1]), u - k)
    if p.z < 1.6: continue
    L = random.uniform(.6, 1.05); s = 1 if i % 2 else -1
    parts.append(sheet([[(p.x, p.y, p.z), (p.x + s*.10, p.y, p.z)], [(p.x + s*.20, p.y - .05, p.z - L*.35), (p.x + s*.48, p.y - .05, p.z - L*.28)], [(p.x + s*.30, p.y - .06, p.z - L), (p.x + s*.46, p.y - .06, p.z - L*.95)]], dry if i % 5 else yellow))
e = arch[-1]; parts.append(pipe([e, (e[0], e[1] - .02, e[2] - 1.5)], .012, bamboo, 5))
for k, (r, m) in enumerate(((.24, yellow), (.30, white), (.36, yellow), (.26, dry))): parts.append(lathe([(0, .02), (.10, r), (.14, r*.9), (.24, .03)], m, 'Z', 12, (e[0], e[1] - .02, e[2] - .55 - k*.28)))
for k in range(7): parts.append(sheet([[(-.12 + .04*k, e[1] - .02, e[2] - 1.45), (-.10 + .04*k, e[1] - .02, e[2] - 1.45)], [(-.20 + .065*k, e[1] - .02, e[2] - 2.15), (-.17 + .065*k, e[1] - .02, e[2] - 2.15)]], dry))
parts += [rbox((.55, .45, .06), (0, -.30, 1.25), bamboo, .01), rbox((.46, .36, .30), (0, -.30, 1.45), dry, .02), sheet([[(-.32, -.54, 1.75), (.32, -.54, 1.75)], [(0, -.28, 2.15), (.001, -.28, 2.15)]], dry)]
join(parts, 'Penjor')

# Bali: a stone shrine with the black and white poleng cloth and a yellow parasol.
parts = [rbox((1.05, 1.05, .35), (0, 0, .17), stone, .03), rbox((.80, .80, .30), (0, 0, .48), stone, .03), rbox((.50, .50, .95), (0, 0, 1.1), stone, .03), rbox((.86, .86, .16), (0, 0, 1.64), stone, .03)]
for s in (1, -1): parts.append(rbox((.10, .55, .75), (.33*s, .08, 2.05), stone, .03))
parts += [rbox((.66, .12, .85), (0, .32, 2.1), stone, .03), rbox((.86, .86, .12), (0, .04, 2.50), stone, .03)]
for i in range(4): parts.append(lathe([(0, .44 - i*.10), (.11, .26 - i*.06), (.13, 0)], stone, 'Z', 4, (0, .04, 2.56 + i*.13)))
for i in range(6):
    for j in range(3):
        for s, axis in ((1, 0), (-1, 0), (1, 1), (-1, 1)):
            at = (s*.262, -.215 + .086*i, .86 + .105*j) if axis else (-.215 + .086*i, s*.262, .86 + .105*j)
            parts.append(rbox((.012, .086, .105) if axis else (.086, .012, .105), at, black if (i + j) % 2 else white, 0))
parts += [pipe([(.62, .1, 0), (.62, .1, 3.0)], .022, gold, 6), lathe([(0, .62), (.03, .62), (.30, .05), (.42, .02)], yellow, 'Z', 16, (.62, .1, 2.72)), lathe([(-.16, .60), (.02, .62)], white, 'Z', 16, (.62, .1, 2.72))]
join(parts, 'Shrine')

# Surabaya, Semarang, Yogyakarta: becak, the pedal tricycle with the passengers in front.
parts = wheel((.58, -.55, .33), .33) + wheel((-.58, -.55, .33), .33) + wheel((0, 1.10, .33), .33)
parts += [rbox((.98, .62, .10), (0, -.52, .55), red, .03), rbox((.98, .10, .60), (0, -.18, .85), red, .03), rbox((.90, .50, .12), (0, -.54, .66), black, .04)]
for s in (1, -1): parts += [rbox((.06, .78, .42), (.50*s, -.52, .78), blue, .03), rbox((.065, .50, .10), (.505*s, -.52, .80), yellow, .01), rbox((.14, .74, .05), (.58*s, -.55, .70), yellow, .02)]
parts.append(sheet([[(x*.52, -.16 + .02*abs(x), 1.05), (x*.54, -.18, 1.50), (x*.54, -.42, 1.80), (x*.54, -.85, 1.80), (x*.54, -1.05, 1.62)] for x in (-1, -.5, 0, .5, 1)], blue))
for s in (1, -1): parts.append(sheet([[(.53*s, -.18, 1.48), (.53*s, -.42, 1.79)], [(.53*s, -.60, 1.45), (.53*s, -.85, 1.79)]], yellow))
parts += [pipe([(0, -.15, .55), (0, .55, .50), (0, 1.10, .33)], .028, blue, 6), pipe([(0, .55, .50), (0, .62, .98)], .024, blue, 6), pipe([(0, .62, .95), (0, 1.10, .33)], .02, blue, 6), rbox((.20, .30, .09), (0, .64, 1.02), black, .04), pipe([(-.45, -.10, 1.02), (.45, -.10, 1.02)], .018, steel, 6), rbox((1.0, .30, .05), (0, -.98, .36), wood, .02)]
join(parts, 'Becak')

# Semarang: red lanterns, as in its old Chinese quarter.
parts = [pipe([(0, 0, 0), (0, 0, 4.6)], [.07, .05], red, 10), lathe([(0, .16), (.20, .13), (.30, .07)], gold, 'Z', 12), ball((0, 0, 4.68), .10, gold), pipe([(0, 0, 4.35), (0, -.9, 4.62), (0, -1.9, 4.30)], .028, gold, 6), pipe([(0, 0, 4.35), (0, .55, 4.50), (0, .95, 4.30)], .028, gold, 6)]
for y, z, r in ((-.75, 4.52, .25), (-1.85, 4.28, .29), (.92, 4.28, .22)):
    parts += [pipe([(0, y, z), (0, y, z - .22)], .008, black, 4), lathe([(-r*.82, r*.35), (-r*.55, r*.82), (0, r), (r*.55, r*.82), (r*.82, r*.35)], lantern, 'Z', 16, (0, y, z - .22 - r*.82)), lathe([(0, r*.38), (.05, r*.38)], gold, 'Z', 12, (0, y, z - .24)), lathe([(0, r*.38), (.05, r*.38)], gold, 'Z', 12, (0, y, z - .24 - r*1.64)), pipe([(0, y, z - .24 - r*1.64), (0, y, z - .55 - r*1.64)], [.03, .045], yellow, 6)]
join(parts, 'Lanterns')

# Yogyakarta: the dark green and gold lamps of Malioboro.
parts = [lathe([(0, .30), (.12, .30), (.16, .20), (.55, .17), (.62, .22), (.70, .12), (1.3, .07)], green, 'Z', 12), pipe([(0, 0, 1.2), (0, 0, 4.0)], [.065, .05], green, 10), lathe([(0, .08), (.05, .12), (.10, .08)], gold, 'Z', 12, (0, 0, 2.3)), lathe([(0, .06), (.06, .11), (.12, .06)], gold, 'Z', 12, (0, 0, 3.3))]
def lamp(x, y, z, s=1.0):
    return [lathe([(0, .05*s), (.06*s, .11*s)], gold, 'Z', 6, (x, y, z)), lathe([(.06*s, .11*s), (.42*s, .19*s)], glow, 'Z', 6, (x, y, z)), lathe([(.42*s, .23*s), (.47*s, .22*s), (.60*s, .06*s), (.70*s, .015*s)], green, 'Z', 6, (x, y, z))]
parts += lamp(0, 0, 4.0, 1.15)
for k in range(4):
    a = math.pi/2*k + math.pi/4; c, s = math.cos(a), math.sin(a); parts.append(pipe([(0, 0, 3.15), (c*.35, s*.35, 2.98), (c*.68, s*.68, 3.10), (c*.72, s*.72, 3.32)], .024, green, 6)); parts.append(ball((c*.35, s*.35, 2.96), .045, gold, 8)); parts += lamp(c*.72, s*.72, 3.32, .85)
join(parts, 'JogjaLamp')

# Jakarta: a pair of ondel-ondel, the giant Betawi puppets, he red and she white.
parts = []
for x, face, dress, sash in ((-.72, skin_red, blue, yellow), (.72, white, yellow, red)):
    parts += [lathe([(0, .58), (.10, .60), (1.25, .46), (1.72, .40), (1.86, .20)], dress, 'Z', 18, (x, 0, 0)), lathe([(.62, .565), (.86, .535)], sash, 'Z', 18, (x, 0, 0)), rbox((.17, .04, 1.25), (x - .05, -.50, 1.15), sash, .01, 1, Matrix.Rotation(.42, 3, 'Y'))]
    for s in (1, -1): parts.append(pipe([(x + .36*s, 0, 1.68), (x + .56*s, -.06, 1.35), (x + .60*s, -.12, 1.0)], [.10, .09, .06], dress, 8))
    parts += [ball((x, 0, 2.14), .30, face, 14, 1.15), ball((x, -.31, 2.12), .05, face, 8), lathe([(0, .315), (.10, .33), (.16, .30)], gold, 'Z', 16, (x, 0, 2.32)), rbox((.20, .03, .035), (x, -.285, 2.00), red if face is white else black, .01)]
    for s in (1, -1): parts += [ball((x + .11*s, -.265, 2.20), .045, white if face is skin_red else black, 8), rbox((.13, .03, .025), (x + .11*s, -.275, 2.28), black, .005)]
    for k in range(20):
        a = 2*math.pi*k/20; tilt = .30 + .42*(k % 2); top = (x + math.cos(a)*tilt*.9, math.sin(a)*tilt*.9, 2.98 + .12*(1 - k % 2)); parts += [pipe([(x + math.cos(a)*.16, math.sin(a)*.16, 2.42), top], .010, [red, yellow, leafy, blue][k % 4], 4), ball(top, .038, [red, yellow, leafy, blue][k % 4], 6)]
join(parts, 'OndelOndel')


def stall(cover, goods, back=True):
    """Four bamboo posts under a tarpaulin, and a table with something for sale."""
    p = []
    for x in (-1.1, 1.1): p += [pipe([(x, -.55, 0), (x, -.55, 2.05)], .035, bamboo, 6), pipe([(x, .65, 0), (x, .65, 2.45)], .035, bamboo, 6)]
    p.append(sheet([[(x, -1.0, 1.95 + .05*math.sin(x*5)), (x, -.2, 2.20 + .03*math.sin(x*4)), (x, .8, 2.52)] for x in (-1.3, -.87, -.43, 0, .43, .87, 1.3)], cover)); p.append(sheet([[(x, -1.0, 1.95 + .05*math.sin(x*5)), (x, -1.01, 1.76 + .05*math.sin(x*5))] for x in (-1.3, -.87, -.43, 0, .43, .87, 1.3)], cover))
    if back: p.append(sheet([[(-1.1, .66, .5), (1.1, .66, .5)], [(-1.1, .66, 2.4), (1.1, .66, 2.4)]], cover))
    p += [rbox((2.1, .75, .07), (0, -.25, .82), wood, .01), rbox((2.05, .70, .70), (0, -.24, .42), wood, .02)]; return p + goods


fruit = []
for k, m in enumerate((apple, appleg, apple, yellow)):
    cx = -.78 + .52*k; fruit.append(rbox((.46, .60, .14), (cx, -.25, .92), bamboo, .02))
    for i in range(4):
        for j in range(5): fruit.append(ball((cx - .15 + .10*i, -.45 + .10*j, 1.02 + random.uniform(0, .05)), .058, m, 8))
join(stall(tarp2, fruit), 'FruitStall')                                        # Apples of Batu, and roadside fruit elsewhere.
nuts = [ball((-.8 + .27*(i % 7) + .1*(i//7 % 2), -.45 + .22*(i//7), .99 + .16*(i//14)), .135, coco, 8, 1.15) for i in range(21)] + [ball((1.35 + .2*(i % 3), -.5 + .24*(i//3), .14 + .2*(i//6)), .14, coco, 8, 1.15) for i in range(9)]
join(stall(leafy, nuts, False), 'CoconutStall')
tea = [lathe([(0, .15), (.18, .17), (.26, .10), (.30, .03)], steel, 'Z', 12, (-.55, -.25, .86)), pipe([(-.72, -.25, .95), (-.88, -.25, 1.10)], .02, steel, 6), ball((.75, -.9, 1.72), .07, glow, 8)]
tea += [lathe([(0, .035), (.10, .045)], white, 'Z', 8, (-.2 + .13*i, -.38 + .2*(i % 2), .86)) for i in range(7)] + [rbox((.28, .20, .22), (.75, -.15, .97), red, .02), rbox((1.9, .28, .05), (0, -1.15, .45), wood, .01)] + [pipe([(x, -1.15, 0), (x, -1.15, .43)], .03, wood, 6) for x in (-.8, .8)]
join(stall(tarp, tea), 'TeaStall')

# Everywhere on holidays, and all over Madura: umbul-umbul, tall feather flags.
parts = []
for i, m in enumerate((red, yellow, leafy)):
    x = (i - 1)*.85; top = 5.6 - .5*(i % 2); pole = [(x, 0, 0), (x, 0, top*.7), (x + .12, 0, top*.92), (x + .48, 0, top), (x + .78, 0, top*.95)]; parts.append(pipe(pole, [.03, .025, .018, .012, .008], bamboo, 6))
    parts.append(sheet([[(x + .02 + (.10 if k > 6 else 0) + (.25 if k > 8 else 0), .0, 1.1 + (top - 1.2)*k/9.6), (x + .34 + .07*math.sin(k*1.1) + (.16 if k > 7 else 0), .07*math.sin(k*1.3 + i), 1.1 + (top - 1.2)*k/9.6), (x + .62 + .10*math.sin(k*1.1 + .5), .12*math.sin(k*1.3 + i + .7), 1.1 + (top - 1.25)*k/9.8)] for k in range(10)], m))
join(parts, 'Flags')

# Puncak and Malang: clipped tea bushes in a row along the road.
parts = []
for i in range(9):
    for r in range(3): parts.append(ball((-4 + 1.0*i + random.uniform(-.08, .08), .95*r, .28), .56, mat('Tea', (.045, .20, .035), .8), 10, .78))
join(parts, 'TeaRow')
save('local')
