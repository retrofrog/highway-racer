"""Interior and driver, seen from the driver's seat:  blender -b --factory-startup -P blender/cockpit.py
Right-hand drive, as in Indonesia. The eye is near (.36, -.20, 1.14). Moving parts are separate objects that
scripts/cockpit.gd turns: steering wheel, needles, gear lever, pedals, hands, arms, torso, legs, feet, and the charm under the mirror."""
import os, sys, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.argv = sys.argv[:1] + ['--']
from cars import *
from mathutils.bvhtree import BVHTree
from mathutils import Quaternion
import random

clear(); materials(); random.seed(4)
M = MATS; R = lambda a, ax='X': Matrix.Rotation(a, 3, ax); V = Vector
DX = .36                                                     # Middle of the driver's seat.
dash, soft, face = mat('Dash', (.030, .031, .036), .75), mat('DashSoft', (.050, .050, .056), .7), mat('Dial', (.006, .006, .008), .4)
leather, accent, lining = mat('Leather', (.034, .034, .038), .55), mat('Accent', (.6, .05, .04), .45), mat('Lining', (.20, .195, .185), .95)
carpet, carbon, alu = mat('Carpet', (.022, .022, .025), 1), mat('Carbon', (.020, .021, .024), .25, .3), mat('Alu', (.46, .47, .50), .35, .9)
stitch, tick, needle = mat('Stitch', (.75, .12, .08), .8), mat('Tick', (.95, .95, .9), .5, 0, 1.2), mat('Needle', (1, .16, .05), .4, 0, 3)
glow, button, belt = mat('Glow', (.10, .55, 1), .4, 0, 1.6), mat('Button', (.055, .057, .064), .45), mat('Belt', (.016, .016, .018), .85)
jacket, jeans, skin = mat('Jacket', (.52, .10, .05), .8), mat('Jeans', (.045, .080, .160), .9), mat('Skin', (.40, .235, .145), .6)
cuffs, glove, pad, shoe, sole = mat('Cuff', (.82, .80, .74), .8), mat('Glove', (.30, .31, .33), .7), mat('GlovePad', (.10, .10, .115), .6), mat('Shoe', (.62, .61, .58), .7), mat('Sole', (.80, .79, .74), .8)
T = []; P, X = T.append, T.extend


def loft(rows, m, name='loft', closed=False, angle=40):
    """Surface through rows of points."""
    bm = bmesh.new(); g = [[bm.verts.new(p) for p in r] for r in rows]
    for a, b in zip(g, g[1:]):
        n = len(a)
        for i in range(n if closed else n - 1): bm.faces.new((a[i], a[(i+1) % n], b[(i+1) % n], b[i]))
    if closed:
        bm.faces.new(g[0][::-1]); bm.faces.new(g[-1])
    return finish(bm, name, [m], angle)


def tube(points, radii, m, seg=14, flat=1.0, up=(0, 0, 1)):
    """Round tube along points; `flat` squeezes it along `up`."""
    pts = [V(p) for p in points]; radii = radii if hasattr(radii, '__len__') else [radii]*len(pts); rows = []
    for i, p in enumerate(pts):
        d = (pts[min(i+1, len(pts)-1)] - pts[max(i-1, 0)]).normalized()
        a = d.cross(V(up)); a = a.normalized() if a.length > .05 else d.cross(V((1, 0, 0))).normalized(); b = a.cross(d)
        rows.append([p + a*math.cos(2*math.pi*k/seg)*radii[i] + b*math.sin(2*math.pi*k/seg)*radii[i]*flat for k in range(seg)])
    return loft(rows, m, 'tube', True, 60)


def ball(at, r, m, seg=18):
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=seg//2 + 2, radius=1)
    bmesh.ops.scale(bm, vec=r if hasattr(r, '__len__') else (r, r, r), verts=bm.verts); bmesh.ops.translate(bm, vec=at, verts=bm.verts)
    return finish(bm, 'ball', [m], 60)


def melt(obs, m, voxel, name, soften=6, folds=0.0, keep=1.0):
    """Fuses shapes into one smooth skin, with creases like cloth if `folds` is set."""
    ob = join(obs, name); ob.data.materials.clear(); ob.data.materials.append(m)
    for kind, args in (('REMESH', dict(mode='VOXEL', voxel_size=voxel)), ('SMOOTH', dict(iterations=soften, factor=.5)), ('DECIMATE', dict(ratio=keep))):
        if kind == 'DECIMATE' and keep >= 1: continue
        md = ob.modifiers.new(kind, kind)
        for k, v in args.items(): setattr(md, k, v)
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get())); ob.modifiers.clear(); ob.data = me; me.name = name
    if folds:
        for v in me.vertices:
            p = v.co; w = math.sin(p.x*37 + p.z*61 + 2.1*math.sin(p.y*29)) + .7*math.sin(p.y*83 - p.z*47 + 1.7*math.sin(p.x*41))
            v.co = p + v.normal*w*folds
    me.shade_smooth()
    me.materials.clear(); me.materials.append(m)
    return ob


# ---------------------------------------------------------------- outside, seen through the windscreen
sh = Shell(CARS['gt']); g = []
for i in range(15):
    y = .98 + i*(2.12 - .98)/14; half = [sh.at(y, t) for t in (4.6, 5, 5.5, 6, 6.5, 7)]
    g.append([(s*p.x, p.y, p.z + .035 + .05*max(0, 1 - (p.y - .98)/1.1)) for s, ps in ((-1, half), (1, half[-2::-1])) for p in ps])
hood = loft(g, M['Paint'], 'hood')
if sum(f.normal.z for f in hood.data.polygons) < 0: hood.data.flip_normals()
P(hood); P(rbox((1.52, .16, .03), (0, .97, .865), M['Trim'], .01))
for x in (-.38, .22): P(rbox((.62, .018, .014), (x, .90, .892), M['Trim'], .004, 1, R(.05, 'Y'))); P(tube([(x + .28, .97, .87), (x + .2, .91, .897)], .007, M['Trim'], 8))
SIDE = {1: (V((.985, .575, .985)), .40), -1: (V((-.90, 1.050, .995)), -.46)}         # Middle of the glass, turned towards the eye.
for s, (c, a) in SIDE.items():
    q = R(-a, 'Z'); P(rbox((.236, .085, .146), c + q @ V((0, .050, 0)), M['Paint'], .042, 5, q)); P(rbox((.222, .020, .132), c + q @ V((0, .008, 0)), M['Trim'], .010, 3, q))
    P(tube([c + q @ V((-.05*s, .06, -.05)), c + V((-.085*s, .02, -.085)), c + V((-.13*s, -.02, -.105))], [.020, .017, .020], M['Trim'], 10)); P(rbox((.060, .006, .010), c + q @ V((.060*s, .094, .0)), M['Amber'], .002, 1, q))

# ---------------------------------------------------------------- dashboard
xs = [-.82 + 1.64*i/40 for i in range(41)]
bow = lambda x: .055*(abs(x)/.82)**2.2                        # The dash wraps towards the doors.
TOP = [(.99, .868), (.86, .893), (.70, .905), (.55, .905), (.465, .895), (.425, .873), (.412, .845), (.416, .815)]
def top(x, y, z):                                              # Lower in front of the instruments, so they can be read.
    u = max(0, min(1, (.215 - abs(x - DX))/.03)); u = u*u*(3 - 2*u) if y < .62 else 0
    return (x, y - bow(x)*(1.2 - y), z - .012*(abs(x)/.82)**3 - u*max(0, z - .800))
P(loft([[top(x, y, z) for y, z in TOP] for x in sorted(xs + [DX + s*w for s in (1, -1) for w in (.216, .205, .195, .186)])], soft))
P(loft([[(x, y - bow(x)*.8, z) for y, z in ((.422, .817), (.414, .806), (.414, .775), (.422, .764))] for x in xs], accent))
P(loft([[(x, y - bow(x)*.8, z) for y, z in ((.424, .765), (.420, .74), (.424, .69), (.418, .655), (.40, .63), (.405, .60), (.45, .565), (.62, .55))] for x in xs], dash))
P(loft([[(x, .4185 - bow(x)*.8, z) for z in (.8215, .8180)] for x in xs], glow))                # Thin light line.
X([loft([[(x, .420 - bow(x)*.8 + .006, z) for z in (.857, .853)] for x in part], stitch) for part in ([x for x in xs if x < .14], [x for x in xs if x > .58])])
P(rbox((1.6, .03, .5), (0, .80, .40), carpet, .01)); P(rbox((1.7, 2.75, .03), (0, -.475, .17), carpet, .01))
P(rbox((.40, .008, .004), (-.42, .4155, .742), M['Trim'], .001)); P(rbox((.40, .008, .004), (-.42, .409, .640), M['Trim'], .001)); P(rbox((.07, .010, .014), (-.42, .412, .728), alu, .004))
for x in (-.40, DX):                                           # Defroster vents under the windscreen.
    P(rbox((.30, .050, .004), top(x, .80, .9015), M['Trim'], .002)); X([rbox((.28, .0035, .004), top(x, .782 + .009*i, .9025), button, .001, 1, R(.5)) for i in range(5)])
# Instrument hood and cluster.
arc = lambda rx, rz, y, zc=.862: [(DX + rx*math.cos(a), y, zc + rz*math.sin(a)) for a in [math.pi*(-.06 + 1.12*i/28) for i in range(29)]]
P(loft([arc(.205, .118, .60), arc(.226, .130, .52), arc(.232, .134, .435), arc(.226, .129, .418), arc(.214, .119, .425), arc(.198, .108, .60)], soft, angle=60))
P(loft([arc(.2275, .1305, .4175), arc(.2245, .1280, .4165)], stitch)); P(loft([arc(.201, .111, .597), [(p[0], p[1], .79) for p in arc(.201, .111, .597)]], face))
tilt = R(-.25)
for x, n, minor in ((.27, 11, 4), (.45, 9, 4)):
    c = V((x, .572, .872)); rr = .066
    for prof, m in (([(-.004, rr), (-.010, rr + .002), (-.010, rr + .006), (.010, rr + .007)], alu), ([(.004, 0), (.004, rr)], face), ([(.0025, rr - .0035), (.0025, rr - .0015)], glow)):
        o = lathe(prof, m, 'Y', 48); o.data.transform(Matrix.Translation(c) @ tilt.to_4x4()); P(o)
    for i in range((n - 1)*minor + 1):
        a = math.radians(120 - 240*i/((n - 1)*minor)); d = V((math.sin(-a), 0, math.cos(a))); big = i % minor == 0
        red = n == 9 and i >= 7*minor
        P(rbox((.0030 if big else .0014, .002, .011 if big else .006), c + tilt @ (d*(rr - .011) + V((0, -.001, 0))), needle if red else tick, 0, 1, tilt @ R(-a, 'Y')))
    P(lathe([(-.012, 0), (-.012, .009), (0, .011)], M['Trim'], 'Y', 20, c))
P(rbox((.034, .004, .046), (DX, .575, .868), M['Trim'], .003, 1, tilt)); X([rbox((.006, .003, .004), (DX - .012 + .008*i, .573, .905), [M['Amber'], glow, needle, tick][i], .001) for i in range(4)])
# Column, stalks and shroud.
P(tube([(DX, .322, .830), (DX, .36, .815), (DX, .46, .775), (DX, .60, .72)], [.043, .045, .055, .06], dash, 16)); X([tube([(DX + .04*s, .385, .812), (DX + .13*s, .355, .835), (DX + .165*s, .345, .842)], [.009, .008, .011], M['Trim'], 10) for s in (1, -1)])
# Floating screen; the picture is drawn by the game.
P(rbox((.262, .018, .156), (-.055, .425, .935), M['Trim'], .010, 3, R(-.12))); P(rbox((.05, .05, .10), (-.055, .455, .87), dash, .01))
# Climate knobs, buttons, start button, hazard switch.
for x in (-.135, -.055, .025):
    P(lathe([(0, 0), (0, .018), (.004, .020), (.026, .021), (.028, .026)], alu, 'Y', 28, (x, .388, .620))); P(lathe([(-.001, 0), (-.001, .013)], button, 'Y', 24, (x, .388, .620))); P(rbox((.002, .002, .008), (x, .3865, .631), glow, 0))
for i in range(6): P(rbox((.026, .012, .012), (-.137 + .0325*i, .417, .664), button, .003)); P(rbox((.010, .002, .002), (-.137 + .0325*i, .4105, .665), tick, 0))
P(lathe([(-.012, 0), (-.012, .015), (-.009, .018), (.004, .018)], accent, 'Y', 28, (.135, .412, .715))); P(lathe([(-.010, .019), (-.011, .021), (.004, .023)], alu, 'Y', 28, (.135, .412, .715))); P(rbox((.022, .012, .018), (-.055, .414, .790), M['Lens'], .003))

# ---------------------------------------------------------------- console
prof = [(-.125, .20), (-.125, .50), (-.112, .53), (-.085, .54), (.085, .54), (.112, .53), (.125, .50), (.125, .20)]
P(loft([[(x*(1 if y < .30 else .92), y, z + max(0, y - .05)*.16) for x, z in prof] for y in (-.62, -.40, -.18, -.05, .08, .25, .36, .43)], dash, angle=30))
P(rbox((.165, .30, .008), (0, .13, .562), carbon, .003, 1, R(.15))); X([rbox((.004, .56, .010), (.088*s, .02, .553), accent, .002, 1, R(.10)) for s in (1, -1)])
P(lathe([(0, .050), (.010, .046), (.012, .036)], alu, 'Z', 28, (0, .15, .562)))
rows = []                                                      # Leather boot around the lever.
for k in range(7):
    u = k/6; rows.append([(math.cos(a)*(.040*(1 - u)**.8 + .010)*(1 + .10*(k % 2)), .15 + math.sin(a)*(.040*(1 - u)**.8 + .010)*(1 + .10*(k % 2)), .568 + .070*u) for a in [2*math.pi*i/20 for i in range(20)]])
P(loft(rows, leather, closed=True, angle=80))
X([rbox((.022, .012, .006), (-.045 + .03*i, .015, .553), button, .002) for i in range(4)])
for x in (-.045, .045):
    P(lathe([(-.06, .032), (0, .034), (.004, .038), (.004, .042), (-.002, .043)], alu, 'Z', 28, (x, -.075, .543))); P(lathe([(-.058, 0), (-.058, .033)], M['Trim'], 'Z', 20, (x, -.075, .543)))
P(lathe([(-.05, .024), (.055, .031), (.057, .033), (.062, .033), (.064, .029), (.066, .010), (.066, 0)], mat('Cup', (.82, .80, .74), .7), 'Z', 28, (-.045, -.075, .543))); P(lathe([(-.01, .0285), (.030, .0305)], mat('CupBand', (.30, .16, .07), .9), 'Z', 28, (-.045, -.075, .543)))
P(rbox((.20, .34, .075), (0, -.40, .575), leather, .028, 4)); X([rbox((.003, .30, .002), (.075*s, -.40, .6125), stitch, 0) for s in (1, -1)])
P(tube([(-.095, -.20, .55), (-.095, -.05, .585), (-.095, .0, .60)], [.013, .014, .016], leather, 12)); P(ball((-.095, .006, .602), .010, alu, 12))

# ---------------------------------------------------------------- doors
for s in (1, -1):
    ys = [-.95 + 1.85*i/20 for i in range(21)]
    wall = lambda y, z: s*(.815 - .03*max(0, (z - .75)/.2) + .02*math.sin(max(0, min(1, (z - .3)/.4))*math.pi))
    P(loft([[(wall(y, z), y, z) for z in (.18, .30, .42, .52, .60)] for y in ys], dash)); P(loft([[(wall(y, z) - .010*s*math.sin((z - .60)/.18*math.pi), y, z) for z in (.60, .64, .69, .74, .78)] for y in ys], leather))
    P(loft([[(wall(y, z) - o*s, y, z) for z, o in ((.78, 0), (.80, .012), (.86, .022), (.90, .016), (.915, 0))] for y in ys], soft)); P(loft([[(wall(y, .78) - .004*s, y, z) for z in (.777, .785)] for y in ys], accent))
    P(rbox((.085, .52, .055), (.765*s, -.02, .60), leather, .022, 4)); P(rbox((.055, .17, .012), (.758*s, .16, .632), carbon, .004)); X([rbox((.020, .030, .010), ((.745 + .026*j)*s, .13 + .045*i, .640), button, .003) for i in range(2) for j in range(2)])
    P(tube([(.79*s, .24, .72), (.752*s, .27, .725), (.752*s, .36, .73), (.79*s, .39, .73)], .009, alu, 12)); P(lathe([(-.006, 0), (-.006, .070), (-.002, .078), (.004, .080)], M['Trim'], 'X', 32, (.80*s, .50, .42), flip=s < 0)); P(lathe([(-.008, .072), (-.010, .076), (-.004, .082)], alu, 'X', 32, (.80*s, .50, .42), flip=s < 0))
    X([rbox((.004, .003, .003), (.792*s, .50 + .012*i, .42 + .012*j), button, 0) for i in range(-4, 5) for j in range(-4, 5) if i*i + j*j < 22])
    P(rbox((.05, .50, .10), (.78*s, .05, .33), dash, .02, 3))                  # Door pocket with a bottle.
    # Pillars and roof rail.
    a, b = V((.775*s, .93, .885)), V((.60*s, .10, 1.335)); d = b - a
    P(tube([a, a.lerp(b, .5) + V((.012*s, 0, .018)), b], [.034, .030, .030], lining, 12, 1.25)); P(tube([b, (.588*s, -.30, 1.355), (.585*s, -.60, 1.345)], [.030, .030, .030], lining, 12))
    P(tube([(.585*s, -.42, 1.36), (.70*s, -.44, 1.12), (.79*s, -.45, .90)], [.034, .040, .052], lining, 12)); P(tube([(.59*s, .02, 1.325), (.565*s, -.02, 1.295), (.565*s, -.16, 1.295), (.59*s, -.20, 1.33)], .009, M['Trim'], 10))
P(rbox((.045, .045, .17), (-.775, .12, .40), mat('Bottle', (.25, .50, .62), .15), .02, 3))
# Roof, visors, light, header.
P(tube([(-.60, .115, 1.325), (0, .135, 1.338), (.60, .115, 1.325)], .022, lining, 12)); X([rbox((.40, .13, .016), (.33*s, .045, 1.333), lining, .007, 3, R(.22)) for s in (1, -1)]); P(rbox((.16, .09, .02), (0, -.06, 1.372), M['Trim'], .008)); X([rbox((.05, .05, .006), (.035*s, -.06, 1.360), tick, .003) for s in (1, -1)])
P(tube([(0, .115, 1.32), (.035, .20, 1.285), (.06, .265, 1.262)], .008, M['Trim'], 10)); P(rbox((.285, .030, .086), (.07, .29, 1.225), M['Trim'], .016, 4))

# ---------------------------------------------------------------- seats
def seat(x, wide=.27, y=0.0):
    c = lambda q: (q[0] + x, q[1] + y, q[2])
    P(rbox((wide*1.5, .50, .13), c((0, -.12, .37)), leather, .05, 4, R(.10))); X([rbox((.09, .50, .13), c((wide*.86*s, -.12, .405)), leather, .040, 4, R(.10) @ R(.35*s, 'Y')) for s in (1, -1)])
    P(rbox((wide*1.45, .13, .58), c((0, -.47, .68)), leather, .05, 4, R(.20))); X([rbox((.085, .17, .50), c((wide*.88*s, -.42, .69)), leather, .038, 4, R(.20) @ R(-.45*s, 'Z')) for s in (1, -1)])
    P(rbox((.25, .10, .17), c((0, -.565, 1.075)), leather, .045, 4, R(.12))); X([tube([c((.05*s, -.54, .93)), c((.05*s, -.56, 1.02))], .007, alu, 8) for s in (1, -1)])
    P(rbox((wide*.62, .132, .44), c((0, -.468, .69)), accent, .045, 4, R(.20))); X([rbox((wide*1.0, .006, .004), c((0, -.398 - .0185*i, .52 + .09*i)), stitch, 0, 1, R(.20)) for i in range(5)])
    X([rbox((wide*.62, .10, .012), c((0, -.24 + .13*i, .432 + .013*i)), accent, .005, 2, R(.10)) for i in range(4)]); P(rbox((.44, .46, .10), c((0, -.14, .25)), M['Trim'], .02))
# Seat belt: from the pillar over the right shoulder to the buckle on the left hip.
def strap(pts, w=.024):
    rows = []; pts = [V(p) for p in pts]
    for i, p in enumerate(pts):
        d = (pts[min(i+1, len(pts)-1)] - pts[max(i-1, 0)]).normalized(); n = V((p.x - DX, p.y + .52, 0)).normalized() if i else V((0, 1, 0)); a = d.cross(n).normalized()
        rows.append([p - a*w, p + a*w, p + a*w + n*.003, p - a*w + n*.003])
    return loft(rows, belt, 'belt', True, 30)
P(rbox((.05, .05, .10), (.225, -.34, .47), M['Trim'], .01)); P(rbox((.03, .012, .02), (.225, -.312, .505), M['Lens'], .003)); P(strap([(.735, -.45, 1.08), (.64, -.40, 1.04), (.565, -.335, .985)]))
strap_ = lambda pts: strap([(x, y, z) for x, y, z in pts], .022)
# Pedals.
PEDALS = {}                                                  # Joined later: each one swings from its hinge, under the dashboard.
for nm, x, w, z in (('PedalGas', .475, .055, .33), ('PedalBrake', .375, .075, .36), ('PedalClutch', .275, .065, .36)):
    PEDALS[nm] = (V((x, .76, z + .16)), [rbox((w, .014, .11), (x, .665, z), alu, .006, 2, R(-.55))] + [rbox((w*.8, .006, .006), (x, .652 + .011*i, z - .024 + .019*i), M['Trim'], .002, 1, R(-.55)) for i in range(4)] + [tube([(x, .68, z + .03), (x, .76, z + .16)], .010, M['Trim'], 8)])
    P(rbox((w + .03, .05, .03), (x, .775, z + .17), dash, .008, 2))
P(rbox((.09, .02, .22), (.175, .68, .32), M['Trim'], .008, 2, R(-.6)))
# ---------------------------------------------------------------- what makes every car its own: Kit_<car>, one is shown at a time
CARS_ = ('sedan', 'angkot', 'hachi', 'suv', 'sport', 'gt', 'hyper')
wood, cloth, paper, red, white_, yellow, lit, green, steel, chrome = mat('Wood', (.16, .065, .022), .30), mat('Cloth', (.34, .025, .03), .95), mat('Paper', (.80, .77, .68), .9), mat('Red', (.62, .03, .02), .4), mat('White', (.82, .82, .80), .45), mat('Yellow', (.85, .52, .03), .5), mat('Lit', (.55, .80, 1), .4, 0, .9), mat('Green', (.05, .26, .08), .8), mat('Steel', (.30, .31, .33), .35, .8), mat('Chrome', (.72, .73, .76), .12, 1)
front = lambda x: .4155 - bow(x)*.8                          # Face of the dashboard.
deck = lambda x: .905 - .012*(abs(x)/.82)**3                 # Top of it.
VENTS = (-.70, -.155, .045, .70)


def vents_flat(w=.10, h=.050, rim=alu, slats=5):
    for x in VENTS:
        y = front(x) - .0035; P(rbox((w + .014, .02, h + .014), (x, y + .004, .712), rim, .010, 3)); P(rbox((w, .024, h), (x, y + .001, .712), M['Trim'], .008, 3))
        X([rbox((w - .008, .010, .003), (x, y - .012, .712 - h*.34 + h*.68*i/(slats - 1)), button, .001, 1, R(.35)) for i in range(slats)]); P(rbox((.010, .012, .016), (x, y - .016, .712), rim, .003))


def vents_round(rim=alu, r=.036, blades=9, core=None):
    for x in VENTS:
        c = (x, front(x) - .002, .712); P(lathe([(.012, 0), (.012, r)], M['Trim'], 'Y', 30, c)); P(lathe([(.010, r), (-.012, r + .001), (-.015, r + .005), (-.008, r + .009), (.010, r + .009)], rim, 'Y', 36, c))
        X([rbox((r*.80, .010, .0026), (x + math.cos(a)*r*.56, c[1] - .004, .712 + math.sin(a)*r*.56), button, .0008, 1, R(-a, 'Y') @ R(.55)) for a in [2*math.pi*i/blades for i in range(blades)]])
        P(lathe([(-.014, 0), (-.013, .007), (.006, .009)], core or rim, 'Y', 18, c))


def gauge(c, r, m=alu, turn=.6, ang=0.0):                    # Small extra dial, looking at the driver.
    c = V(c); q = R(ang, 'Z') @ R(-.20); O = []
    for prof, mm in (([(.040, r*.7), (.010, r + .005), (-.008, r + .005), (-.010, r + .002), (-.004, r)], m), ([(0, 0), (0, r)], face), ([(-.001, r*.90), (-.001, r*.95)], glow)):
        o = lathe(prof, mm, 'Y', 30); o.data.transform(Matrix.Translation(c) @ q.to_4x4()); O.append(o)
    for i in range(11):
        a = math.radians(120 - 24*i); d = V((math.sin(-a), 0, math.cos(a))); O.append(rbox((.0016, .0016, .006), c + q @ (d*r*.78 + V((0, -.002, 0))), needle if i > 8 else tick, 0, 1, q @ R(-a, 'Y')))
    a = math.radians(120 - 240*turn); d = V((math.sin(-a), 0, math.cos(a))); O.append(rbox((.0022, .002, r*.72), c + q @ (d*r*.34 + V((0, -.004, 0))), needle, 0, 1, q @ R(-a, 'Y'))); return O


def radio(x, z, cassette=True):
    y = front(x) - .004; P(rbox((.185, .022, .052), (x, y, z), M['Trim'], .004, 2)); P(rbox((.090, .004, .016), (x, y - .011, z + .013), lit if not cassette else glow, .001)); X([lathe([(-.022, 0), (-.022, .009), (-.008, .011)], steel, 'Y', 20, (x + .079*s, y, z)) for s in (1, -1)])
    if cassette: P(rbox((.096, .004, .014), (x, y - .011, z - .010), face, .001)); P(rbox((.080, .004, .002), (x, y - .013, z - .010), steel, 0))
    X([rbox((.012, .006, .006), (x - .040 + .016*i, y - .012, z + .0005), button, .001) for i in range(6)])


def panel(m, z0=.645, z1=.755, x0=-.60, x1=-.225, out=.006):
    P(loft([[(x, front(x) - out - .004*math.sin(math.pi*q/6), z0 + (z1 - z0)*q/6) for q in range(7)] for x in [x0 + (x1 - x0)*i/16 for i in range(17)]], m))
    X([tube([(x0 + (x1 - x0)*i/8, front(x0 + (x1 - x0)*i/8) - out - .001, z) for i in range(9)], .0022, chrome, 6) for z in (z0, z1)])


def roll(points, r=.019, m=steel): P(tube(points, r, m, 12))


def spoke(a, w=(.022, .016, .014), m=alu, flat=.30, y=.0):
    return tube([ringpos(a, .040, y - .004), ringpos(a, .10, y + .002), ringpos(a, rim - .008, .002)], list(w), m, 14, flat, (0, 1, 0))


ringpos = lambda a, r, y: V((math.cos(a)*r, y, math.sin(a)*r)); rim = .178
# Two thumb buttons, as on a sports wheel: nitro on the right spoke and the horn on the left one, where a thumb reaches
# them with the fingers still round the rim. The middle of each button's face, seen from the wheel: x to the right,
# y away from the driver.
NITRO = V((.137, -.0190, .0080)); HORN = V((-NITRO.x, NITRO.y, NITRO.z))
PRESS_LIFT, PRESS_TRAVEL, PRESS_GAP = .010, .0020, .0008     # The thumb waits this far over the button, pushes it in this far, and the glove stays this far off it.
# Shift paddles: slim dark blades behind the spokes. Keys: small dark buttons with a mark each.
paddles = lambda m: [o for s in (1, -1) for o in (rbox((.030, .004, .066), (s*.112, .030, .040), m, .003, 2, R(-.22*s, 'Y')), rbox((.012, .0012, .003), (s*.112, .0272, .058), tick, 0, 1, R(-.22*s, 'Y')))]
keys = lambda m, n=2: [o for s in (1, -1) for i in range(n) for j in range(2) for o in (rbox((.013, .006, .013), (s*(.072 + .018*i), -.012, .013 - .019*j), m, .003), rbox((.0060, .0010, .0016), (s*(.072 + .018*i), -.0153, .013 - .019*j), [tick, M['Amber'], tick][(i + j) % 3], 0))]
knob = lambda prof, m: lathe(prof, m, 'Z', 24, (0, 0, .140))
# ---------------------------------------------------------------- the cabin round you: doors, seats, roof and what is behind you
def wallx(s, y, z): return s*(.815 - .03*max(0, (z - .75)/.2) + .02*math.sin(max(0, min(1, (z - .3)/.4))*math.pi) - .020)
sheet = mat('Sheet', (.20, .205, .215), .45, .6); glass_ = mat('RearGlass', (.10, .13, .16), .08, .4); seal = mat('Seal', (.012, .012, .014), .8); plaid = mat('Plaid', (.20, .19, .18), .95)


def card(m, z0=.625, z1=.765, y0=-.80, y1=.40, out=.010, edge=None):      # A panel on both doors.
    for s in (1, -1):
        ys = [y0 + (y1 - y0)*i/14 for i in range(15)]; zs = [z0 + (z1 - z0)*i/5 for i in range(6)]
        P(loft([[(wallx(s, y, z) - s*(out + .006*math.sin(math.pi*i/5)), y, z) for i, z in enumerate(zs)] for y in ys], m))
        if edge: X([tube([(wallx(s, y, z) - s*(out + .001), y, z) for y in ys], .0028, edge, 6) for z in (z0, z1)])


def sill(m, knob=True):                                      # Top of the door, rubber along the glass, and the lock.
    for s in (1, -1):
        P(rbox((.060, 1.34, .020), (.792*s, .10, .917), m, .008, 3)); P(rbox((.012, 1.34, .012), (.822*s, .10, .930), seal, .003))
        if knob: P(lathe([(0, .0045), (.030, .0045), (.034, .0065), (.042, .005), (.043, 0)], M['Trim'], 'Z', 10, (.792*s, -.36, .924)))


def crank():                                                 # Windows are wound by hand.
    for s in (1, -1):
        x = wallx(s, .20, .56); P(lathe([(-.010, 0), (-.010, .020), (.010, .024)], chrome, 'X', 18, (x - .012*s, .20, .56), flip=s < 0)); P(tube([(x - .026*s, .20, .56), (x - .034*s, .145, .590)], .006, chrome, 8)); P(ball((x - .048*s, .140, .593), .015, M['Trim'], 12))


def frames(m, r=.017):                                       # Window frames, so the roof rests on something.
    for s in (1, -1):
        P(tube([(.775*s, .90, .915), (.735*s, .70, 1.030), (.672*s, .40, 1.195), (.612*s, .12, 1.315), (.596*s, -.15, 1.345), (.596*s, -.42, 1.345)], r, m, 10))
        P(tube([(.792*s, .62, .925), (.735*s, .60, 1.075)], .009, m, 8))                        # Small triangle window in front.


def roof(m, back, low, drop=.10, bows=0):
    ys = [.12, .04, -.1, -.35, -.6, -.85, back]; zr = lambda x, y: 1.385 - .055*(abs(x)/.6)**2.5 - .06*max(0, (y + .02)/.14) - drop*max(0, (-.60 - y)/max(.1, -.60 - back))
    P(loft([[(x, y, zr(x, y)) for x in [-.60 + .1*i for i in range(13)]] for y in ys], m))
    X([tube([(x, y, zr(x, y) - .006) for x in [-.58 + .116*i for i in range(11)]], .009, sheet, 6) for y in [-.25 - .35*i for i in range(bows)]]); return zr


def tail(m, back, y1, z1=.955, pillar=None, pane=True):      # Side walls, thick rear pillars, shelf and rear window, closed all the way.
    zr = 1.385 - .055 - .10; pillar = pillar or lining
    for s in (1, -1):
        ys = [-.95 + (y1 + .95)*i/8 for i in range(9)]; w = lambda y: .815 - .085*((-.95 - y)/(-.95 - y1))
        P(loft([[(s*(w(y) + (.0 if z < .80 else -.02)), y, z) for z in (.17, .45, .62, .80, .93, z1)] for y in ys], m))
        P(loft([[(s*(.590 - .020*u), -.95 + (back + .95)*u, 1.315 - .085*u) for u in (0, .33, .66, 1)], [(s*(.640 - .010*u), -.98 + (back + .84 + .0)*u - .10*u, 1.16 - .03*u) for u in (0, .33, .66, 1)], [(s*(.735 - .02*u), -1.06 + (y1 + 1.06)*u, z1 + .005) for u in (0, .33, .66, 1)]], pillar))
        P(rbox((.05, -.95 - y1, .022), (.765*s, (-.95 + y1)/2, z1), M['Trim'], .008, 2))
    P(tube([(-.57, back, zr - .004), (0, back - .01, zr + .050), (.57, back, zr - .004)], .024, pillar, 10)); P(rbox((1.44, .05, .05), (0, y1 + .01, z1 - .005), M['Trim'], .014, 3))
    if pane: X([tube([(-.60 + .012*i, back - .004 + (y1 - back)*t, zr + .03 + (z1 - zr)*t) for i in range(0, 101, 10)], .0011, mat('Heater', (.35, .16, .08), .6), 4) for t in (.25, .42, .59, .76)])


def shelf(m, y0, y1, z=.935): P(rbox((1.46, y0 - y1, .025), (0, (y0 + y1)/2, z), m, .008, 2)); X([lathe([(0, .052), (.006, .060), (.010, .052), (.006, 0)], M['Trim'], 'Z', 24, (.46*s, (y0 + y1)/2, z + .012)) for s in (1, -1)])


def rear_bench(m, insert, heads=(1, -1)):
    P(rbox((1.30, .46, .16), (0, -1.05, .40), m, .06, 4)); P(rbox((1.34, .16, .56), (0, -1.30, .70), m, .06, 4, R(.22))); X([rbox((.24, .09, .15), (.36*s, -1.385, 1.045), m, .04, 4) for s in heads]); X([rbox((.42, .166, .40), (.34*s, -1.298, .70), insert, .05, 4, R(.22)) for s in (1, -1)]); X([rbox((.42, .36, .012), (.34*s, -1.04, .480), insert, .005, 2) for s in (1, -1)])
    X([rbox((.030, .020, .050), (x, -1.20, .485), M['Lens'] if i % 2 else M['Trim'], .005) for i, x in enumerate((-.12, -.06, .06, .12))]); P(rbox((1.50, .60, .10), (0, -1.08, .27), M['Trim'], .02))


def bucket(x, shell_, pad_, line, slots=True):               # One-piece racing seat with wings and harness.
    c = lambda q: (q[0] + x, q[1], q[2])
    P(rbox((.44, .50, .10), c((0, -.12, .335)), shell_, .04, 4, R(.10))); P(rbox((.34, .46, .07), c((0, -.11, .405)), pad_, .030, 4, R(.10))); X([rbox((.055, .46, .17), c((.215*s, -.12, .42)), shell_, .025, 4, R(.10) @ R(.22*s, 'Y')) for s in (1, -1)])
    P(rbox((.42, .07, .78), c((0, -.525, .78)), shell_, .034, 4, R(.17))); P(rbox((.31, .07, .46), c((0, -.478, .66)), pad_, .030, 4, R(.17))); P(rbox((.25, .06, .14), c((0, -.545, 1.06)), pad_, .028, 4, R(.17)))
    X([rbox((.05, .18, .40), c((.215*s, -.445, .72)), shell_, .022, 4, R(.17) @ R(-.30*s, 'Z')) for s in (1, -1)]); X([rbox((.045, .14, .17), c((.165*s, -.500, 1.06)), shell_, .020, 4, R(.17) @ R(-.25*s, 'Z')) for s in (1, -1)])
    if slots: X([rbox((.060, .085, .024), c((.075*s, -.530, .935)), seal, .008, 2, R(.17)) for s in (1, -1)])
    X([tube([c((.155*s, -.10, .445)), c((.150*s, -.40, .50)), c((.130*s, -.478, .86))], .004, line, 6) for s in (1, -1)]); P(rbox((.40, .50, .06), c((0, -.12, .245)), steel, .01))


def plain(x, m, stripe):                                     # The simplest seat there is.
    c = lambda q: (q[0] + x, q[1], q[2]); P(rbox((.44, .48, .14), c((0, -.12, .37)), m, .055, 4, R(.08))); P(rbox((.43, .12, .60), c((0, -.47, .70)), m, .055, 4, R(.18))); P(rbox((.26, .08, .13), c((0, -.565, 1.065)), m, .04, 4, R(.12)))
    X([rbox((.050, .124, .50), c((.10*k, -.468, .70)), stripe, .020, 3, R(.18)) for k in (-1, 0, 1)]); X([rbox((.050, .40, .012), c((.10*k, -.12, .440)), stripe, .005, 2, R(.08)) for k in (-1, 0, 1)]); P(rbox((.40, .44, .12), c((0, -.14, .25)), steel, .01))


def bulkhead(m, quilt, y=-.86):                              # Two seats and the engine right behind them.
    P(rbox((1.56, .05, .86), (0, y, .58), m, .02, 3))
    for s in (1, -1): P(loft([[(s*.80, -.90, z), (s*.78, y + .02, z)] for z in (.17, 1.0)], m)); P(loft([[(s*.590, -.60, 1.335), (s*.585, y, 1.300)], [(s*.700, -.62, 1.13), (s*.655, y, 1.13)], [(s*.785, -.64, .93), (s*.740, y, .99)]], lining))
    P(tube([(-.585, y, 1.300), (0, y - .01, 1.345), (.585, y, 1.300)], .028, lining, 10)); P(rbox((1.48, .09, .07), (0, y, 1.005), M['Trim'], .02, 3))
    if quilt: X([rbox((1.38, .004, .003), (0, y + .027, .40 + .115*i), quilt, 0) for i in range(5)]); X([rbox((.003, .004, .50), (-.66 + .165*i, y + .027, .63), quilt, 0) for i in range(9)])
    # Seen through the small window: the engine cover with its slats, and the edge of the tail.
    P(rbox((1.20, .80, .04), (0, y - .46, .93), M['Paint'], .02, 3)); X([rbox((.74, .050, .018), (0, y - .20 - .095*i, .962), M['Trim'], .004, 1, R(.35)) for i in range(6)]); X([rbox((.16, .95, .10), (.68*s, y - .48, .95), M['Paint'], .045, 4) for s in (1, -1)])


def room(car_):
    if car_ == 'sedan':
        sill(soft); frames(M['Trim']); card(mat('Felt', (.17, .165, .155), .95), edge=None); [seat(x) for x in (DX, -DX)]; rear_bench(leather, accent); zr = roof(lining, -1.18, 0); tail(dash, -1.18, -1.66); shelf(carpet, -1.36, -1.66)
        X([rbox((.10, .09, .06), (.30, -1.52, .975), mat('Cushion', (.55, .20, .16), .95), .025, 4, R(.3, 'Z')), rbox((.07, .05, .045), (-.05, -1.50, .968), paper, .01, 2)])
    if car_ == 'hachi':
        sill(dash); frames(M['Trim']); crank(); card(plaid, edge=accent); [seat(x) for x in (DX, -DX)]; rear_bench(leather, accent, ()); roof(lining, -1.10, 0, .11); tail(dash, -1.10, -1.72, pillar=lining); shelf(carpet, -1.36, -1.72, .925)
        P(rbox((.34, .22, .10), (-.18, -1.55, .985), white_, .012, 2)); P(rbox((.345, .225, .016), (-.18, -1.55, 1.038), mat('CrateLid', (.10, .22, .50), .6), .006)); P(rbox((.20, .002, .030), (-.18, -1.438, .985), mat('CupBlue', (.08, .20, .52), .6), 0))       # The crate of the tofu shop.
    if car_ == 'suv':
        sill(wood, True); frames(M['Trim'], .020); card(leather, edge=chrome); [seat(x, .29) for x in (DX, -DX)]; rear_bench(leather, accent, (1, 0, -1)); roof(lining, -1.30, 0, .03)
        tail(dash, -1.30, -1.74, .965); P(rbox((1.44, .46, .03), (0, -1.54, .80), carpet, .01)); X([rbox((.34, .28, .17), (-.36, -1.54, .895), green, .04, 3), rbox((.26, .26, .15), (.10, -1.55, .885), mat('Canvas', (.34, .27, .15), .95), .05, 4)]); X([tube([(-.36 + .09*k, -1.69, .84), (-.36 + .09*k, -1.54, .990), (-.36 + .09*k, -1.39, .84)], .008, belt, 6) for k in (-1, 1)])
    if car_ == 'angkot':                                     # Two benches along the sides, and room for whoever waves.
        sill(M['Paint']); frames(sheet, .020); crank(); card(M['Paint'], edge=chrome); vinyl = mat('Vinyl', (.42, .10, .08), .5); [plain(x, vinyl, yellow) for x in (DX, -DX)]
        roof(mat('Tin', (.36, .37, .36), .6), -2.70, 0, .03, 6)
        for s in (1, -1):
            P(loft([[(s*.815, y, z) for z in (.17, .50, .80, .93)] for y in (-.95, -1.5, -2.1, -2.72)], M['Paint'])); P(rbox((.05, 1.78, .022), (.800*s, -1.84, .935), seal, .008, 2)); X([tube([(.800*s, y, .935), (.715*s, y, 1.14), (.600*s, y, 1.335)], .026, sheet, 10) for y in (-1.30, -2.00, -2.70)]); P(tube([(.600*s, -.42, 1.345), (.600*s, -2.70, 1.325)], .018, sheet, 10))
            P(rbox((.36, 1.64, .10), (.600*s, -1.80, .50), vinyl, .035, 4)); P(rbox((.34, 1.62, .28), (.600*s, -1.80, .31), sheet, .01)); P(rbox((.07, 1.64, .30), (.770*s, -1.80, .76), vinyl, .030, 4)); X([rbox((.012, 1.62, .030), (.732*s, -1.80, .70 + .11*k), yellow, .004) for k in (0, 1)])
            P(tube([(.42*s, -.75, 1.345), (.42*s, -2.60, 1.325)], .011, chrome, 8)); [X([tube([(.42*s, y, 1.335), (.42*s, y, 1.235)], .005, belt, 6), tube([(.42*s + .030*math.cos(a), y, 1.205 + .030*math.sin(a)) for a in [2*math.pi*i/12 for i in range(13)]], .005, white_, 6)]) for y in (-1.15, -1.60, -2.05)]
        P(rbox((1.62, 1.85, .03), (0, -1.90, .17), mat('Rubbermat', (.05, .05, .05), .9), .01)); P(rbox((1.56, .05, .76), (0, -2.72, .55), M['Paint'], .02, 3)); P(rbox((1.50, .05, .05), (0, -2.72, .945), seal, .012)); P(tube([(-.60, -2.70, 1.325), (0, -2.71, 1.36), (.60, -2.70, 1.325)], .024, sheet, 10)); P(tube([(0, -2.72, .95), (0, -2.72, 1.345)], .016, sheet, 8))
        P(rbox((.26, .004, .07), (-.20, -2.692, .80), paper, .001)); P(tube([(-.66, -.66, .95), (.15, -.66, .95)], .013, chrome, 8)); X([rbox((.05, .05, .065), (.02, -1.70 - .30*i, 1.345), lit, .010, 2) for i in range(2)])
    if car_ == 'sport':
        sill(sheet, False); frames(seal); card(sheet, .60, .775, edge=None); [bucket(x, carbon, mat('Alcantara', (.045, .045, .050), .98), red) for x in (DX, -DX)]; roof(sheet, -1.16, 0, .09, 3); tail(sheet, -1.16, -1.66, pillar=sheet)
        for s in (1, -1):
            P(tube([(wallx(s, .10, .69) - .016*s, .10, .69), (wallx(s, 0, .69) - .050*s, .0, .69), (wallx(s, -.10, .69) - .016*s, -.10, .69)], .009, red, 8, .4)); X([lathe([(-.003, 0), (-.003, .005), (0, .006)], chrome, 'X', 8, (wallx(s, y, z) - .018*s, y, z), flip=s < 0) for y in (-.74, -.34, .06, .36) for z in (.615, .760)])
        P(rbox((1.50, .76, .03), (0, -1.30, .30), sheet, .01)); roll([(-.60, -1.60, .32), (.545, -.54, 1.32)], .018); roll([(.60, -1.60, .32), (-.545, -.54, 1.32)], .018); roll([(-.56, -.56, .92), (.56, -.56, .92)], .018)
        P(tube([(.40, -1.30, .40), (.40, -1.30, .78)], .13, mat('Fuelcell', (.05, .05, .055), .7), 20)); P(rbox((.34, .24, .26), (-.30, -1.28, .44), red, .03, 3)); P(rbox((.20, .010, .08), (-.30, -1.155, .46), white_, .002)); X([tube([(.40 - .1*k, -1.18, .70), (.1, -1.0, .36 + .03*k), (-.14, -1.14, .42)], .012, chrome if k else seal, 8) for k in (0, 1)])
        for x in (DX, -DX): X([strap_([(x + .075*s, -.56, .95), (x + .080*s, -.90, .93), (x + .10*s, -1.24, .60)]) for s in (1, -1)])
    if car_ == 'gt':
        sill(leather, False); frames(chrome, .010); card(leather, .625, .770, edge=stitch); [bucket(x, leather, accent, stitch, False) for x in (DX, -DX)]; roof(lining, -.86, 0, .03); bulkhead(leather, stitch)
        for s in (1, -1): P(rbox((.006, .30, .012), (wallx(s, .06, .70) - .020*s, .06, .700), chrome, .002)); X([rbox((.003, .09, .0018), (wallx(s, -.45 + .17*i, .70) - .0175*s, -.45 + .17*i, .70), stitch, 0, 1, R(q)) for i in range(4) for q in (.75, -.75)]); P(rbox((.05, .30, .20), (.735*s, -.80, .55), M['Trim'], .02, 3))
        X([rbox((.34, .16, .10), (-.36, -.77, 1.075), mat('Bag', (.30, .15, .06), .6), .035, 4), tube([(-.43, -.77, 1.12), (-.36, -.77, 1.165), (-.29, -.77, 1.12)], .007, mat('Bag', (.30, .15, .06), .6), 8)])
    if car_ == 'hyper':
        sill(carbon, False); frames(carbon); card(carbon, .615, .770, edge=accent); [bucket(x, carbon, mat('Alcantara', (.045, .045, .050), .98), accent) for x in (DX, -DX)]; roof(mat('Alcantara', (.045, .045, .050), .98), -.86, 0, .03); bulkhead(carbon, None)
        for s in (1, -1): P(tube([(wallx(s, y, .695 + .05*y) - .020*s, y, .695 + .05*y) for y in [-.76 + .11*i for i in range(11)]], .0035, glow, 6)); P(tube([(.66*s, -.82, .98), (.52*s, -.70, .70), (.50*s, -.66, .30)], [.035, .045, .05], carbon, 12)); P(tube([(.630*s, -.795, .98), (.500*s, -.665, .70)], .0035, accent, 6))
        X([rbox((.16, .006, .010), (.0, -.832, .80 - .06*i), [glow, accent, glow][i], .001) for i in range(3)]); X([tube([(.16*s, .03, 1.350), (.16*s, -.78, 1.345)], .0035, glow, 6) for s in (1, -1)])


KITS, WHEELS, KNOBS, CHARMS = {}, {}, {}, {}
for car_ in CARS_:
    before = len(T); room(car_)
    if car_ == 'sedan':                                      # Somebody drives this to the office every day.
        vents_flat(); panel(mat('Felt', (.17, .165, .155), .95)); radio(-.055, .795 - .005, False)
        P(rbox((.058, .012, .016), (.045, .395, .742), M['Trim'], .003)); P(rbox((.076, .010, .150), (.150, .372, .770), M['Trim'], .008, 3, R(-.15))); P(rbox((.068, .003, .138), (.150, .3655, .769), lit, .004, 2, R(-.15))); X([rbox((.046, .003, .010), (.150, .3635 - .002*i, .735 + .020*i), [white_, green, white_, yellow][i], .002, 1, R(-.15)) for i in range(4)])
        P(rbox((.215, .115, .060), (-.47, .62, deck(.47) + .028), mat('TissueBox', (.10, .30, .42), .8), .006, 2)); P(rbox((.10, .030, .002), (-.47, .62, deck(.47) + .059), face, 0)); P(loft([[(-.47 - .045 + .03*i, .62 + .016*math.sin(i*2.1 + j*1.3), deck(.47) + .050 + .011*j + .006*math.sin(i*1.7)*j) for i in range(4)] for j in range(4)], paper))
        P(rbox((.060, .004, .090), (-.235, .60, .940), paper, .001, 1, R(-.9))); P(rbox((.085, .060, .012), (-.26, .47, .897), face, .004, 2, R(-.1)))
        WHEELS[car_] = [rbox((.118, .030, .088), (0, -.012, .006), leather, .020, 4), rbox((.030, .003, .020), (0, -.0285, .008), chrome, .004, 2)] + [spoke(a, (.030, .024, .018), dash, .42) for a in (.06, math.pi - .06, -math.pi/2)] + keys(button, 3)
        KNOBS[car_] = [knob([(0, .012), (.014, .020), (.050, .022), (.060, .014), (.061, 0)], leather), knob([(.052, .0222), (.055, .0215)], chrome)]
        CHARMS[car_] = [loft([[(x*w, y, z) for x in (-1, 1)] for z, w in ((-.040, .002), (-.058, .019), (-.058, .010), (-.076, .025), (-.076, .013), (-.096, .031), (-.096, .005), (-.108, .005))], green) for y in (-.001, .001)]
    if car_ == 'angkot':                                     # Twelve hours a day on the route, and it shows.
        vents_flat(.094, .060, M['Trim'], 4); radio(-.055, .795 - .005); panel(yellow, .655, .745)
        xs_ = [-.76 + .052*i for i in range(18)]; P(loft([[(x, y - bow(x)*(1.2 - y), deck(x) + dz + .0015*math.sin(x*60 + y*20)) for y, dz in ((.84, -.006), (.70, .006), (.56, .007), (.47, -.001), (.432, -.018))] for x in xs_], cloth))
        for i in range(74): x = -.755 + .0115*i; yy = .424 - bow(x)*.77; P(tube([(x, yy, deck(x) - .020), (x + .001*math.sin(i*2.), yy - .006, deck(x) - .047)], [.0030, .0022], yellow, 5))
        for i in range(9): x = -.71 + .095*i; P(rbox((.022, .010, .002), (x, .60, deck(x) + .0085), yellow, 0, 1, R(math.pi/4, 'Z')))
        c = V((-.50, .60, .950)); P(tube([(-.50, .60, .915), (-.50, .62, .940)], [.030, .010], white_, 16)); X([lathe([(-.022 + .044*k, .060), (-.018 + .044*k, .063), (-.014 + .044*k, .060)], chrome, 'Y', 30, c) for k in (0, 1)]); X([tube([c + V((0, -.022, 0)), c + V((math.cos(a)*.060, -.014, math.sin(a)*.060))], .0011, chrome, 4) for a in [math.pi*i/8 for i in range(16)]])
        X([rbox((.050, .004, .030), c + V((math.cos(a)*.028, 0, math.sin(a)*.028)), mat('Blade', (.10, .32, .55), .4), .006, 2, R(-a, 'Y') @ R(.5)) for a in (0, 2.094, 4.189)]); P(lathe([(-.020, 0), (-.016, .012), (.03, .018), (.04, 0)], white_, 'Y', 18, c))
        P(rbox((.16, .060, .026), (-.215, .470, .910), M['Trim'], .006, 2)); X([lathe([(0, .0115), (.004 + .0024*n, .0115), (.004 + .0024*n, 0)], chrome if i % 2 else mat('Brass', (.62, .42, .12), .3, .9), 'Z', 18, (-.272 + .028*i, .470, .921)) for i, n in enumerate((6, 9, 4, 7, 2))])
        X([tube([(-.64, .60, .90), (-.64 + .030*math.cos(a), .60 + .030*math.sin(a), .945 + .010*(i % 3))], .0018, green, 5) for i, a in enumerate([2*math.pi*i/7 for i in range(7)])]); X([ball((-.64 + .030*math.cos(a), .60 + .030*math.sin(a), .950 + .010*(i % 3)), .013, [red, white_, yellow][i % 3], 8) for i, a in enumerate([2*math.pi*i/7 for i in range(7)])]); P(lathe([(-.03, .018), (.025, .026), (.026, 0)], white_, 'Z', 16, (-.64, .60, .905)))
        WHEELS[car_] = [lathe([(-.030, 0), (-.028, .030), (-.016, .044), (.012, .050)], dash, 'Y', 32), lathe([(-.0315, 0), (-.0305, .016)], yellow, 'Y', 24)] + [spoke(a, (.013, .010, .010), steel, .6) for a in (.02, math.pi - .02, -math.pi/2 - .28, -math.pi/2 + .28)] + [tube([ringpos(2*math.pi*i/60, rim + .003*(i % 2), 0) for i in range(k*15 + 9, k*15 + 15)], .0185, cloth, 12) for k in range(4)]
        KNOBS[car_] = [knob([(0, .010), (.012, .024), (.030, .030), (.050, .024), (.060, 0)], mat('Amber2', (.75, .30, .04), .12)), knob([(-.004, .012), (.004, .013)], chrome)]
        CHARMS[car_] = [rbox((.024, .024, .024), (-.013, 0, -.056), white_, .005, 3, R(.5, 'Z') @ R(.3)), rbox((.024, .024, .024), (.014, .004, -.078), red, .005, 3, R(-.4, 'Z') @ R(-.35))] + [ball((-.013 + dx, -.0135, -.056 + dz), .0022, face, 6) for dx, dz in ((-.006, .006), (0, 0), (.006, -.006))] + [ball((.014 + dx, -.010, -.078 + dz), .0022, white_, 6) for dx, dz in ((-.006, .006), (.006, -.006), (.006, .006), (-.006, -.006))]
    if car_ == 'hachi':                                      # Tofu by night. The water in the cup may not spill.
        vents_flat(.088, .044, M['Trim'], 4); radio(-.055, .795 - .005); panel(dash, .655, .745)
        P(rbox((.300, .070, .030), (-.410, .500, .905), M['Trim'], .008, 2)); [X(gauge((-.505 + .095*i, .470, .945), .036, M['Trim'], (.35, .62, .48)[i], .30)) for i in range(3)]
        P(tube([(.150, .410, .745), (.150, .355, .745)], .005, alu, 8)); P(lathe([(-.004, .034), (.004, .034)], alu, 'Z', 26, (.150, .330, .760))); P(lathe([(-.050, .024), (.045, .033), (.047, .0345), (.045, .031), (.030, .030)], white_, 'Z', 26, (.150, .330, .760))); P(lathe([(.030, .030), (.031, 0)], mat('Water', (.32, .52, .62), .04, .2), 'Z', 26, (.150, .330, .760))); P(lathe([(-.020, .0278), (.016, .0312)], mat('CupBlue', (.08, .20, .52), .6), 'Z', 26, (.150, .330, .760)))
        P(rbox((.060, .005, .034), (-.66, front(.66) - .004, .790), paper, .001)); X([rbox((.10, .002, .010), (-.42, front(.42) - .012, .712 + .016*i), [white_, accent][i], 0) for i in range(2)])
        WHEELS[car_] = [lathe([(.004, .050), (-.004, .050), (-.006, .030)], alu, 'Y', 32), lathe([(-.006, .030), (-.024, .026), (-.030, .018), (-.031, 0)], face, 'Y', 30), lathe([(-.032, 0), (-.0318, .010)], yellow, 'Y', 22)] + [spoke(a, (.020, .017, .017), alu, .16, .012) for a in (.0, math.pi, -math.pi/2)] + [lathe([(-.0035, .0055), (-.0035, 0)], face, 'Y', 12, ringpos(a, r, .006)) for a in (0, math.pi, -math.pi/2) for r in (.082, .104)]
        KNOBS[car_] = [knob([(.004, .008), (.012, .020), (.030, .026), (.048, .020), (.056, 0)], white_), knob([(.0555, .006), (.0572, 0)], accent)]
        CHARMS[car_] = [ball((.010*math.cos(a), 0, -.047 + .012*math.sin(a)), .0044, mat('Bead', (.33, .15, .05), .4), 10) for a in [2*math.pi*i/9 for i in range(9)]] + [ball((0, 0, -.064), .006, accent, 10), tube([(0, 0, -.066), (0, 0, -.095)], [.0045, .0065], accent, 10)]
    if car_ == 'suv':                                        # Ready for the forest.
        vents_flat(.074, .078, chrome, 7); radio(-.055, .795 - .005, False); panel(wood, .640, .758); P(loft([[(x, front(x) - .006, z) for z in (.768, .790, .812)] for x in [-.82 + .03*i for i in range(21)]], wood))
        roll([(-.575, .405 - .03, .700), (-.575, .345, .705), (-.55, .330, .706), (-.30, .345, .706), (-.265, .355, .705), (-.265, .41, .700)], .014, leather)
        c = V((-.36, .56, .935)); P(tube([(-.36, .56, .90), (-.36, .56, .925)], [.040, .030], M['Trim'], 20)); P(ball(c + V((0, 0, .016)), .034, mat('Globe', (.05, .09, .12), .05, .3), 20)); P(lathe([(.014, .0345), (.018, .0345)], tick, 'Z', 28, c)); X([rbox((.0016, .0016, .007), c + V((.0345*math.cos(a), .0345*math.sin(a), .024)), needle if i == 9 else tick, 0) for i, a in enumerate([2*math.pi*i/12 for i in range(12)])])
        P(rbox((.056, .030, .110), (.150, .385, .775), M['Trim'], .007, 3)); P(tube([(.168, .385, .825), (.168, .385, .900)], .005, M['Trim'], 8)); P(rbox((.036, .003, .020), (.150, .369, .800), yellow, .002)); X([rbox((.034, .003, .003), (.150, .369, .770 - .007*i), face, 0) for i in range(4)]); P(tube([(.140 + .010*math.cos(i*.9), .375 + .010*math.sin(i*.9), .72 - .0026*i) for i in range(50)], .0026, M['Trim'], 6))
        P(rbox((.24, .15, .004), (-.60, .62, deck(.6) + .006), paper, .001, 1, R(.18, 'Z'))); X([rbox((.16, .0035, .0012), (-.60, .575 + .03*i, deck(.6) + .0088), [green, red, glow][i], 0, 1, R(.18 + .3*(i - 1), 'Z')) for i in range(3)])
        WHEELS[car_] = [rbox((.125, .034, .098), (0, -.012, .004), leather, .026, 4), lathe([(-.031, 0), (-.0305, .015), (-.027, .017)], chrome, 'Y', 24)] + [spoke(a, (.030, .025, .020), wood if k < 2 else dash, .46) for k, a in enumerate((.10, math.pi - .10, -math.pi/2 - .42, -math.pi/2 + .42))] + keys(button)
        KNOBS[car_] = [knob([(0, .013), (.010, .022), (.040, .030), (.058, .026), (.066, 0)], wood), knob([(-.005, .015), (.004, .016)], chrome)]
        CHARMS[car_] = [tube([(0, 0, -.034), (0, 0, -.046)], .003, chrome, 8), lathe([(-.006, .020), (-.007, .022), (.007, .022), (.006, .020)], chrome, 'Y', 28, (0, 0, -.066)), lathe([(0, 0), (0, .020)], paper, 'Y', 28, (0, 0, -.066)), rbox((.004, .003, .030), (0, -.003, -.066), red, .001, 1, R(.6, 'Y'))]
    if car_ == 'sport':                                      # Everything that weighs something has been thrown out.
        vents_round(M['Trim'], .031, 7, red); panel(steel, .635, .760)
        for i in range(6):
            x = -.55 + .062*i; y = front(x) - .012; P(rbox((.040, .006, .060), (x, y, .700), M['Trim'], .004)); P(tube([(x, y - .004, .700), (x, y - .026, .708 if i % 2 else .690)], [.0035, .0050], chrome, 8)); P(lathe([(-.004, .0046), (-.004, 0)], [needle, glow][i % 2], 'Y', 10, (x, y, .745))); P(rbox((.026, .002, .008), (x, y - .0035, .675), paper, 0))
            if i in (0, 5): X([rbox((.004, .030, .042), (x + .019*s, y - .016, .700), red, .001) for s in (1, -1)])
        X([lathe([(-.005, .0052), (-.006, 0)], [green, green, green, yellow, yellow, needle, needle][i], 'Y', 12, (DX - .060 + .020*i, .414, 1.003 - .0009*(i - 3)**2)) for i in range(7)]); P(rbox((.158, .026, .020), (DX, .428, 1.001), M['Trim'], .005, 2))
        for s in (1, -1):
            roll([(.735*s, .80, .20), (.735*s, .84, .84), (.700*s, .72, .99), (.560*s, .06, 1.290), (.545*s, -.50, 1.335)]); roll([(.735*s, .80, .48), (.715*s, .10, .60), (.715*s, -.52, .80)]); roll([(.715*s, -.52, .25), (.715*s, -.52, .95), (.550*s, -.52, 1.335)], .021); X([rbox((.05, .05, .05), (x, y, z), red, .006) for x, y, z in ((.735*s, .815, .47),)])
        roll([(-.545, .06, 1.292), (.545, .06, 1.292)], .016); roll([(-.545, -.52, 1.335), (.545, -.52, 1.335)], .021); roll([(-.60, -.54, 1.20), (.66, -.54, .46)], .018)
        P(tube([(-.17, .30, .30), (-.17, .30, .50), (-.17, .30, .53)], [.052, .052, .030], red, 20)); P(tube([(-.17, .30, .53), (-.17, .30, .57)], .012, M['Trim'], 10)); P(rbox((.060, .004, .06), (-.17, .246, .42), white_, .002))
        X(gauge((-.245, .470, .950), .042, alu, .7, .30))
        WHEELS[car_] = [lathe([(.004, .046), (-.004, .046), (-.005, .030)], M['Trim'], 'Y', 32), lathe([(-.005, .030), (-.020, .028), (-.024, .022), (-.024, 0)], alu, 'Y', 30)] + [spoke(a, (.024, .020, .018), M['Trim'], .15, .010) for a in (.0, math.pi, -math.pi/2)] + [lathe([(-.0105, 0), (-.0105, .0052), (-.0085, .0064), (-.002, .0070)], [red, yellow][k], 'Y', 18, (s*.088, .004, .0 + .026*(k*2 - 1)*.55)) for s in (1, -1) for k in (0, 1)] + paddles(carbon)
        KNOBS[car_] = [knob([(.0, .010), (.006, .0135), (.066, .0135), (.072, .009), (.072, 0)], alu), knob([(.040, .0142), (.046, .0142)], red)]
        CHARMS[car_] = [ball((0, 0, -.060), (.020, .024, .022), face, 18), rbox((.032, .010, .012), (0, -.019, -.060), chrome, .004, 3), rbox((.010, .050, .003), (0, 0, -.0375), red, .001), tube([(0, 0, -.030), (0, 0, -.042)], .002, chrome, 6)]
    if car_ == 'gt':                                         # A living room that does three hundred.
        vents_round(chrome, .038, 12); panel(carbon, .640, .758)
        P(rbox((.100, .004, .016), (-.42, front(.42) - .012, .700), chrome, .002)); q = [-.80 + .04*i for i in range(25)]
        P(loft([[(x, y - bow(x)*(1.2 - y), deck(x) + dz) for y, dz in ((.80, -.004), (.70, .0035), (.56, .0035), (.475, -.004))] for x in q], leather)); X([rbox((.0022, .006, .0015), (x + .012*i, yy - bow(x + .012*i)*(1.2 - yy), deck(x + .012*i) + .0045), stitch, 0) for x in (-.78,) for i in range(76) for yy in (.72, .56)])
        P(tube([(-.285, .52, .90), (-.285, .50, .935)], [.050, .046], leather, 24)); X(gauge((-.285, .470, .955), .044, chrome, .15, .32)); X([rbox((.062, .010, .020), (-.285 + 0*i, .452 + .004*i, .905), chrome, .003) for i in (0,)])
        X([tube([(x, front(x) - .002, .588), (x, .30, .565), (x, .20, .566)], [.010, .010, .007], chrome, 10) for x in (-.112, .112)]); X([rbox((.130, .012, .006), (-.055, .385, .598 - .010*i), chrome, .002) for i in range(2)])
        WHEELS[car_] = [lathe([(-.030, 0), (-.029, .028), (-.020, .044), (.012, .050)], leather, 'Y', 36), lathe([(-.0315, .012), (-.033, .015), (-.0305, .018)], chrome, 'Y', 28), rbox((.014, .003, .014), (0, -.0315, 0), accent, .003, 2, R(math.pi/4, 'Y'))] + [spoke(a, (.026, .019, .016), carbon, .32) for a in (.10, math.pi - .10)] + [tube([(x*.8, -.002, -.045), (x*1.2, .002, -.11), (x*1.7, .002, -rim*.94)], [.010, .008, .009], alu, 12, .5, (0, 1, 0)) for x in (-.020, .020)] + keys(button) + paddles(M['Trim']) + [lathe([(-.016, .0), (-.016, .012), (0, .014)], chrome, 'Y', 20, (.062, .0, -.058)), lathe([(-.0165, 0), (-.0165, .008)], accent, 'Y', 16, (.062, .0, -.058))]
        KNOBS[car_] = [knob([(0, .012), (.012, .017), (.030, .025), (.046, .025), (.058, .017), (.062, 0)], leather), lathe([(.001, .014), (.001, 0)], accent, 'Z', 20, (0, 0, .2025)), lathe([(-.004, .013), (0, .0165), (.004, .013)], chrome, 'Z', 20, (0, 0, .143))]
        CHARMS[car_] = [lathe([(-.0015, .0), (-.002, .016), (.002, .016), (.0015, 0)], chrome, 'Y', 28, (0, 0, -.058)), rbox((.011, .005, .011), (0, 0, -.058), accent, .002, 2, R(math.pi/4, 'Y')), tube([(0, 0, -.030), (0, 0, -.042)], .002, chrome, 6)]
    if car_ == 'hyper':                                      # Closer to a jet than to a car.
        for x in VENTS:
            y = front(x) - .004; w = .062; P(loft([[(x + sx*w, y - .006, .712 + z), (x + sx*w*.72, y - .006, .712 + z*2.6)] for sx, z in ((-1, 0), (-1, .010), (1, .010), (1, 0), (1, -.010), (-1, -.010), (-1, 0))], alu)); X([rbox((w*1.55, .008, .0030), (x, y - .008, .712 + .012*(i - 1)), button if i != 1 else accent, .001, 1, R(.3)) for i in range(3)])
        panel(carbon, .640, .758); P(rbox((.300, .010, .052), (-.415, front(.42) - .014, .708), face, .006, 3)); X([rbox((.004, .003, .006 + .026*abs(math.sin(i*.55))), (-.545 + .0105*i, front(.42) - .021, .708), glow if i < 19 else needle, 0) for i in range(26)])
        X([loft([[(x - .010, .78, deck(x) - .004), (x, .70, deck(x) + .020), (x, .52, deck(x) + .028), (x, .455, deck(x) + .002)], [(x + .010, .78, deck(x) - .004), (x + .004, .70, deck(x) + .020), (x + .004, .52, deck(x) + .028), (x + .010, .455, deck(x) + .002)]], carbon) for x in (-.72, -.60, -.48, -.36, -.24)])
        for s in (1, -1): P(tube([(.118*s - .02*(s < 0), .405, .640), (.120*s, .300, .600), (.112*s, .12, .590), (.100*s, -.10, .575)], [.016, .018, .014, .010], carbon, 12)); P(tube([(.118*s - .02*(s < 0), .392, .652), (.120*s, .295, .617), (.112*s, .12, .604)], .0026, glow, 6))
        X([rbox((.052, .030, .020), (-.10 + .0667*i, .060, 1.352), carbon, .004, 2) for i in range(4)]); X([tube([(-.10 + .0667*i, .058, 1.342), (-.10 + .0667*i, .040, 1.326)], [.0035, .005], chrome if i else red, 8) for i in range(4)])
        WHEELS[car_] = [rbox((.150, .022, .076), (0, -.008, .004), carbon, .012, 3), rbox((.074, .003, .034), (0, -.0205, .016), face, .003, 2)] + [rbox((.0055, .003, .005), (-.030 + .010*i, -.0225, .025), [green, green, green, yellow, yellow, needle, needle][i], .001) for i in range(7)] + [rbox((.030, .003, .010), (0, -.0225, .010), lit, .001)] + [spoke(a, (.030, .024, .018), carbon, .34) for a in (.16, math.pi - .16, -.34, math.pi + .34)] + [lathe([(-.022, 0), (-.022, .0068), (-.010, .008)], m_, 'Y', 16, (x, -.004, z)) for x, z, m_ in ((-.060, .024, red), (.060, .024, green), (-.060, -.018, yellow), (.060, -.018, white_), (-.022, -.020, white_), (.022, -.020, accent))] + paddles(carbon)
        KNOBS[car_] = [knob([(0, .012), (.008, .018), (.052, .014), (.064, .020), (.066, 0)], carbon), knob([(.0665, .010), (.0665, 0)], red), rbox((.005, .003, .040), (0, -.0175, .170), glow, .001)]
        CHARMS[car_] = [rbox((.022, .003, .046), (0, 0, -.064), carbon, .004, 2), rbox((.014, .0036, .004), (0, -.0005, -.050), red, .001), rbox((.014, .0036, .002), (0, -.0005, -.074), white_, 0), tube([(0, 0, -.030), (0, 0, -.044)], .002, chrome, 6)]
    KITS[car_] = T[before:]; del T[before:]
join(T, 'Interior')
for nm, (hinge, parts) in PEDALS.items():
    o = join(parts, nm); o.data.transform(Matrix.Translation(-hinge)); o.location = hinge
for car_, obs in KITS.items(): join(obs, 'Kit_' + car_)


def quad(name, corners, m):
    bm = bmesh.new(); uv = bm.loops.layers.uv.new('UVMap'); f = bm.faces.new([bm.verts.new(c) for c, _ in corners])
    for lp, (_, t) in zip(f.loops, corners): lp[uv].uv = t
    return finish(bm, name, [m], 30, recalc=False)


quad('Mirror', [((x, .2735, z), t) for (x, z), t in zip(((-.062, 1.189), (.202, 1.189), (.202, 1.261), (-.062, 1.261)), ((1, 0), (0, 0), (0, 1), (1, 1)))], mat('MirrorGlass', (.5, .5, .5)))
t = R(-.12); quad('Screen', [(V((-.055, .425, .935)) + t @ V((x, -.0095, z)), uv) for x, z, uv in ((-.122, -.069, (0, 0)), (.122, -.069, (1, 0)), (.122, .069, (1, 1)), (-.122, .069, (0, 1)))], mat('ScreenGlass', (.02, .03, .04)))

for s, nm in ((1, 'MirrorR'), (-1, 'MirrorL')):
    c, a = SIDE[s]; q = R(-a, 'Z'); quad(nm, [(c + q @ V((x, -.0035, z)), uv) for x, z, uv in ((-.102, -.057, (1, 0)), (.102, -.057, (0, 0)), (.102, .057, (0, 1)), (-.102, .057, (1, 1)))], MATS['MirrorGlass'])
# Something hangs under the mirror, and swings.
C = [tube([(0, 0, 0), (0, 0, -.035)], .0012, belt, 6)]
join(C, 'Charm').location = (.07, .262, 1.183)
L = [tube([(0, 0, 0), (0, 0, .15)], [.007, .006], alu, 12)]
join(L, 'GearLever').location = (0, .15, .565)

# ---------------------------------------------------------------- steering wheel
W = []; n, m, rim = 72, 14, .178; bm = bmesh.new(); rings = []
for i in range(n):
    a = 2*math.pi*i/n; grip = 1 + .10*math.exp(-((math.sin(a) - .22)/.20)**2); flat = 1 - .07*max(0, -math.sin(a) - .72)/.28
    c = V((math.cos(a)*rim, 0, math.sin(a)*rim*flat)); d = V((math.cos(a), 0, math.sin(a)))
    rings.append([bm.verts.new(c + d*.0145*grip*math.cos(2*math.pi*j/m) + V((0, .0165*grip*math.sin(2*math.pi*j/m), 0))) for j in range(m)])
for i in range(n):
    for j in range(m): bm.faces.new((rings[i][j], rings[(i+1) % n][j], rings[(i+1) % n][(j+1) % m], rings[i][(j+1) % m]))
W.append(finish(bm, 'rim', [leather], 60)); ringpos = lambda a, r, y: V((math.cos(a)*r, y, math.sin(a)*r))
W += [rbox((.0022, .002, .006), ringpos(2*math.pi*i/90, rim - .0145, -.004), stitch, 0, 1, R(-2*math.pi*i/90, 'Y')) for i in range(90) if math.sin(2*math.pi*i/90) > -.72]
W.append(tube([ringpos(math.pi/2 + d, rim, 0) for d in (-.07, 0, .07)], .0168, accent, 16))
GRIP = .13                                                   # Hands at nine and three, just above the spokes.
grip_at = lambda s: Matrix.Translation(ringpos(GRIP if s > 0 else math.pi - GRIP, rim, 0)) @ R(-GRIP*s, 'Y').to_4x4()
# The housings of both thumb buttons, in every car.
for at in (NITRO, HORN):
    W += [lathe([(at.y + .0046, .0088), (at.y + .0046, .0106), (at.y + .0062, .0112), (.0030, .0112)], button, 'Y', 28, (at.x, 0, at.z)), lathe([(at.y + .0036, .0080), (at.y + .0036, .0093), (at.y + .0054, .0093)], alu, 'Y', 28, (at.x, 0, at.z))]        # The cap stands well clear of its ring, so a thumb can push it in.
wheel_ = join(W, 'SteeringWheel'); wheel_.location = (DX, .300, .844); wheel_.rotation_euler = (-.38, 0, 0)
nb = lathe([(0, 0), (0, .0064), (.0012, .0077), (.0100, .0077)], glow, 'Y', 24, name='NitroButton'); nb.name = 'NitroButton'; nb.parent = wheel_; nb.location = NITRO
hb = join([lathe([(0, 0), (0, .0064), (.0012, .0077), (.0100, .0077)], mat('Horn', (.62, .30, .04), .5), 'Y', 24), rbox((.0070, .0008, .0016), (0, .0002, 0), button, 0), rbox((.0016, .0008, .0050), (-.0027, .0002, 0), button, 0)], 'HornButton'); hb.parent = wheel_; hb.location = HORN
VARIANTS = []                                                # Hung on the part they move with.
for sort, parent, lists in (('Hub', wheel_, WHEELS), ('Knob', bpy.data.objects['GearLever'], KNOBS), ('Hang', bpy.data.objects['Charm'], CHARMS)):
    for car_, obs in lists.items(): o = join(obs, sort + '_' + car_); o.parent = parent; VARIANTS.append(o)

# ---------------------------------------------------------------- how a glove moves
# The fingers uncurl and the thumb swings from its two joints. Every pose is a shape of the same glove, and the game
# blends from one to the next: a hand opens before it leaves the rim, and closes round what it takes hold of, so it
# never has to pass through anything. All of this is in the coordinates of the right hand.
THUMB = [(.0330, -.068, .002), (.0225, -.055, .008), (.0095, -.0405, .011), (-.0040, -.0305, .012), (-.0160, -.0256, .012), (-.0262, -.0238, .012)]; THUMB_R = [.0165, .0158, .0136, .0120, .0110, .0078]
FINGER_R, FINGER_FROM, FINGER_STEPS = .0302, .10, 5
smooth = lambda a, b, x: (lambda t: t*t*(3 - 2*t))(min(1, max(0, (x - a)/(b - a))))


def uncurl(p, c):
    """A point of a finger when its curl is c: 1 closed round the rim, 0 straight. Its length stays the same."""
    a = math.atan2(p.y, p.x)
    if a <= FINGER_FROM or c >= 1: return p.copy()
    r = math.hypot(p.x, p.y); n = V((math.cos(FINGER_FROM), math.sin(FINGER_FROM), 0)); run = FINGER_R*(a - FINGER_FROM)
    if c < 1e-4: q = n*r + V((-n.y, n.x, 0))*run
    else: big = FINGER_R/c; a2 = FINGER_FROM + (a - FINGER_FROM)*c; q = n*(FINGER_R - big) + V((math.cos(a2), math.sin(a2), 0))*(big + r - FINGER_R)
    return V((q.x, q.y, p.z))


def on_thumb(p):
    """How far along the thumb a point is (0 at its root, 5 at the tip), and how much it belongs to the thumb."""
    if p.y > -.004 or p.x > .045: return 0, 0
    best = (1e9, 0, 0)
    for i in range(5):
        a, b = V(THUMB[i]), V(THUMB[i + 1]); t = min(1, max(0, (p - a).dot(b - a)/(b - a).length_squared)); d = (p - a - (b - a)*t).length
        if d < best[0]: best = (d, i + t, THUMB_R[i] + (THUMB_R[i + 1] - THUMB_R[i])*t)
    return best[1], 1 - smooth(1.15, 1.7, best[0]/best[2])


def thumb_bend(p, qa, qb):
    """A point of the glove when the thumb turns by qa at its knuckle and by qb at its last joint."""
    u, own = on_thumb(p)
    if own <= 0 or u <= .6: return p.copy()
    q = p.copy(); wa = own*smooth(.6, 1.6, u); wb = own*smooth(2.4, 3.6, u)
    if wb > 0: q = V(THUMB[3]) + Quaternion().slerp(qb, wb) @ (q - V(THUMB[3]))
    if wa > 0: q = V(THUMB[1]) + Quaternion().slerp(qa, wa) @ (q - V(THUMB[1]))
    return q


def thumb_to(target):
    """The turns of both joints that put the pad of the thumb over `target`: a thumb pushes with its pad, not with its tip."""
    a1, a3, tip = V(THUMB[1]), V(THUMB[3]), V(THUMB[4]).lerp(V(THUMB[5]), .3); far = (target - a1).length
    bend = min((abs((a3 + Quaternion((0, 0, 1), b) @ (tip - a3) - a1).length - far), b) for b in [-.60 + .005*i for i in range(361)])[1]
    qb = Quaternion((0, 0, 1), bend); now = a3 + qb @ (tip - a3) - a1
    if abs(now.length - far) > .0005: print('THUMB CANNOT REACH', round(now.length, 4), round(far, 4))
    return now.rotation_difference(target - a1), qb


# ---------------------------------------------------------------- driver
def hand(s, name):
    """Racing glove closed round the rim. The rim runs through the origin along z; the palm is outside, the wrist behind."""
    arcp = lambda r, a, z: (r*math.cos(a)*s, r*math.sin(a), z); H = []; seams = []
    for i, z in enumerate((.0335, .0112, -.0118, -.0340)):                                     # Index finger on top, little finger below.
        reach = (2.62, 2.74, 2.70, 2.52)[i]; r = (.0096, .0100, .0096, .0084)[i]; out = (.0300, .0310, .0305, .0290)[i]
        H.append(tube([(.0440*s, -.050, z*.72), (.0450*s, -.030, z*.88), (.0420*s, -.010, z)] + [arcp(out - .0012*k/9, .10 + (reach - .10)*k/9, z) for k in range(10)], [r*1.20, r*1.28, r*1.30] + [r*q for q in (1.24, 1.14, 1.08, 1.12, 1.06, 1.0, 1.02, .95, .86, .66)], glove, 14))
        seams.append(tube([(.0455*s + .0075*s, -.004, z - .006), (.0455*s + .0085*s, -.002, z), (.0455*s + .0075*s, -.004, z + .006)], .0014, pad, 6))
    H += [rbox((.0235, .066, .078), (.0445*s, -.048, -.001), glove, .0115, 4), ball((.0450*s, -.052, 0), (.0150, .040, .040), glove, 18), ball((.0310*s, -.056, .006), (.0190, .030, .027), glove, 18)]      # Back of the hand, and the ball of the thumb on the front of the rim.
    # The thumb lies across the front of the rim and points at the middle of the wheel, over the spoke: the grip of a racing driver.
    TH = [(x*s, y, z) for x, y, z in THUMB]; TR = THUMB_R
    H.append(tube(TH, TR, glove, 16))
    H.append(tube([(.0420*s, -.074, -.001), (.0420*s, -.090, -.003), (.0430*s, -.110, -.009)], [.0285, .0240, .0250], glove, 20, 1.14, (0, 0, 1)))
    h = melt(H, glove, .0022, name, 4, 0, .45); D = [h] + seams
    D.append(rbox((.0045, .034, .050), (.0578*s, -.046, -.002), pad, .0022, 3)); D.append(rbox((.0050, .008, .040), (.0588*s, -.034, -.002), accent, .002, 2)); D.append(rbox((.0050, .008, .034), (.0588*s, -.050, -.002), accent, .002, 2))
    D.append(tube([(.0420*s, -.088, -.004), (.0430*s, -.106, -.008)], [.0272, .0290], pad, 20, 1.14)); D.append(rbox((.006, .013, .026), (.0700*s, -.098, -.006), accent, .002, 2))
    h = join(D, name)
    h.matrix_world = wheel_.matrix_basis @ grip_at(s); return h
bpy.context.view_layer.update()
HR, HL = hand(1, 'HandR'), hand(-1, 'HandL')
HANDS = {1: HR, -1: HL}
BASE = {s: [V((v.co.x*s, v.co.y, v.co.z)) for v in o.data.vertices] for s, o in HANDS.items()}       # Both as a right hand.
FACES = {s: [list(f.vertices) for f in o.data.polygons] for s, o in HANDS.items()}
# To press a button the hand rolls a little way round the rim, towards the middle of the wheel, and the thumb
# stretches out to it. The fingers stay round the rim.
ROLL = .48
press_pose = lambda s, k=1.0: grip_at(s) @ R(-ROLL*s*k, 'Z').to_4x4()
towards = V((0, -1, 0)); away = (Quaternion((0, 0, 1), .50), Quaternion((0, 0, 1), -.15))           # The thumb lifted off the rim.
KEYS = {}
for s in HANDS:                                                 # Each glove is measured by itself: no two are melted quite alike.
    tipr = THUMB_R[-1]; aim = lambda up: thumb_to(press_pose(1).inverted() @ (NITRO + towards*(tipr + up)))
    for again in range(5):                                      # Until the glove itself is as close to the pushed button as it should be.
        # Over the cap the glove stays just clear of the pushed cap; round it, just clear of the ring the cap sits in.
        near = [(q, math.hypot(q.x - NITRO.x, q.z - NITRO.z)) for q in (press_pose(1) @ thumb_bend(p, *aim(PRESS_GAP - PRESS_TRAVEL)) for p in BASE[s])]
        tipr += max(max(q.y for q, r in near if r < .0095) - (NITRO.y + PRESS_TRAVEL - PRESS_GAP), max(q.y for q, r in near if r < .0130) - (NITRO.y + .0036 - PRESS_GAP))
    print('THUMBFIT', s, 'pad %.4f over the aim; over the middle of the cap the glove is %.4f under the face' % (tipr, max(q.y for q, r in near if r < .004) - NITRO.y))
    KEYS[s] = dict([('Open%d' % (i + 1), [uncurl(p, 1 - (i + 1)/FINGER_STEPS) for p in BASE[s]]) for i in range(FINGER_STEPS)]
                   + [(nm, [thumb_bend(p, *q) for p in BASE[s]]) for nm, q in (('ThumbOut', away), ('ThumbOver', aim(PRESS_LIFT)), ('ThumbDown', aim(PRESS_GAP - PRESS_TRAVEL)))])
for s, o in HANDS.items():
    o.shape_key_add(name='Basis')
    for nm, points in KEYS[s].items():
        k = o.shape_key_add(name=nm)
        for i, q in enumerate(points): k.data[i].co = (q.x*s, q.y, q.z)
for s, nm in ((1, 'NitroGrip'), (-1, 'HornGrip')):               # Where each hand is when its thumb is on the button.
    e = bpy.data.objects.new(nm, None); bpy.context.scene.collection.objects.link(e); e.matrix_world = wheel_.matrix_basis @ press_pose(s)


def shaped(s, fingers=0.0, out=0.0, thumb_over=0.0, thumb_down=0.0):
    """The glove as the game shapes it: fingers 0 closed to 1 straight, in steps; the thumb's poses mixed."""
    K = KEYS[s]; at = fingers*FINGER_STEPS; mix = [(K['Open%d' % (i + 1)], max(0, 1 - abs(at - (i + 1)))) for i in range(FINGER_STEPS)] + [(K['ThumbOut'], out), (K['ThumbOver'], thumb_over), (K['ThumbDown'], thumb_down)]
    mix = [(points, w) for points, w in mix if w > 0]; res = []
    for i, p in enumerate(BASE[s]):
        q = p.copy()
        for points, w in mix: q += (points[i] - p)*w
        res.append(V((q.x*s, q.y, q.z)))
    return res


def tree_of(obs):
    vs, fs = [], []
    for o in obs:
        k = len(vs); vs += [o.matrix_local @ v.co if o.parent else v.co.copy() for v in o.data.vertices]; fs += [[k + i for i in f.vertices] for f in o.data.polygons]
    return BVHTree.FromPolygons(vs, fs)
cuts = lambda s, points, pose, tree: len(BVHTree.FromPolygons([pose @ q for q in points], FACES[s]).overlap(tree))
# How far the button is in under the thumb, at eleven steps of the push: measured on the glove itself, so that the
# cap always stays just clear of it. The game reads this table.
PUSH = {}
for s in HANDS:
    rows = [[press_pose(1) @ V((q.x*s, q.y, q.z)) for q in shaped(s, 0, 0, 1 - k/10, k/10)] for k in range(11)]
    under = [i for i in range(len(BASE[s])) if any(math.hypot(row[i].x - NITRO.x, row[i].z - NITRO.z) < .0095 for row in rows[5:])]
    PUSH[s] = [round(min(PRESS_TRAVEL, max(0, max(row[i].y for i in under) - NITRO.y + PRESS_GAP)), 5) for row in rows]
pushed_in = lambda s, k: (lambda at: PUSH[s][int(at)] + (PUSH[s][min(10, int(at) + 1)] - PUSH[s][int(at)])*(at - int(at)))(min(10, max(0, k*10)))
cap = lambda o, deep: BVHTree.FromPolygons([o.matrix_local @ v.co + V((0, deep, 0)) for v in o.data.vertices], [list(f.vertices) for f in o.data.polygons])
# Where the left hand holds the gear knob: palm on top, wrist back. Every knob is different, so for each car the
# hand comes down until the palm lies on it, and the fingers and the thumb close until they touch.
e = bpy.data.objects.new('ShiftGrip', None); bpy.context.scene.collection.objects.link(e); e.location = (-.002, .150, .742); e.rotation_euler = (R(-.12) @ R(math.pi/2 - .15, 'Y')).to_euler()
OPEN, HOVER = .72, .12                                        # How far the fingers open to let go, and from how far over the knob the hand comes straight down.
lever_ = bpy.data.objects['GearLever']; hold = lambda z: Matrix.Translation((-.002, 0, z - lever_.location.z)) @ (R(-.12) @ R(math.pi/2 - .15, 'Y')).to_4x4()
FIT = {'press': {'travel': PRESS_TRAVEL, 'open': OPEN, 'steps': FINGER_STEPS, 'push': {'R': PUSH[1], 'L': PUSH[-1]}}, 'knobs': {}}
for car_ in WHEELS:
    stick = tree_of([lever_, bpy.data.objects['Knob_' + car_]]); z, f, t = .800, OPEN, 1.0
    while z > .700 and not cuts(-1, shaped(-1, OPEN, 1), hold(z - .001), stick): z -= .001
    z += .0005
    while f > 0 and not cuts(-1, shaped(-1, f - .04, 1), hold(z), stick): f -= .04
    f = max(0, f)
    while t > 0 and not cuts(-1, shaped(-1, f, t - .1), hold(z), stick): t -= .1
    t = max(0, t)
    wheel_tree = tree_of([wheel_, bpy.data.objects['Hub_' + car_], nb, hb]); bare = tree_of([wheel_, bpy.data.objects['Hub_' + car_]])
    # Where a thick spoke meets the rim the fingers cannot close all the way: they lie on the back of the spoke.
    rest = 0.0
    while rest < .5 and any(cuts(s, shaped(s, rest), grip_at(s), wheel_tree) for s in (1, -1)): rest += .04
    FIT['knobs'][car_] = {'height': round(z, 4), 'fingers': round(f, 3), 'thumb': round(t, 3), 'rest': round(rest, 3)}
    report = {'on the rim': [cuts(s, shaped(s, rest), grip_at(s), wheel_tree) for s in (1, -1)],
              'letting go': [cuts(-1, shaped(-1, rest + (OPEN - rest)*k, k), grip_at(-1), wheel_tree) for k in (.25, .5, .75, 1)],
              'to the button': [cuts(s, shaped(s, rest, 0, k), press_pose(s, k), wheel_tree) for s in (1, -1) for k in (.25, .5, .75, 1)],
              'pushing it': [cuts(s, shaped(s, rest, 0, 1 - k, k), press_pose(s), bare) for s in (1, -1) for k in (.25, .5, .7, .8, .9, 1)],
              'the button': [cuts(s, shaped(s, rest, 0, 1 - k, k), press_pose(s), cap(nb if s > 0 else hb, pushed_in(s, k))) for s in (1, -1) for k in (.05, .25, .5, .65, .7, .75, .8, .85, .9, .95, 1)],
              'on the knob': [cuts(-1, shaped(-1, f, t), hold(z), stick)] + [cuts(-1, shaped(-1, OPEN + (f - OPEN)*k, 1 + (t - 1)*k), hold(z), stick) for k in (0, .25, .5, .75)] + [cuts(-1, shaped(-1, OPEN, 1), hold(z + HOVER*k), stick) for k in (.1, .25, .5, 1)]}
    print('FIT', car_, FIT['knobs'][car_], {k: v for k, v in report.items()})
json.dump(FIT, open(os.path.join(ROOT, 'data', 'cockpit.json'), 'w'), indent=1)


def limb(name, length, shape, m, cuff=False):
    """Sleeve along +y. `shape`: radius from the near end to the far one. Cloth bunches up at the elbow and hangs a little below."""
    rows = []; n = 34
    for i in range(n + 1):
        u = i/n; q = u*(len(shape) - 1); k = min(int(q), len(shape) - 2); v = q - k; v = v*v*(3 - 2*v); r = shape[k] + (shape[k+1] - shape[k])*v; bunch = math.exp(-((u - (.04 if cuff else .97))/.16)**2)
        rows.append([(math.cos(a)*(r*.96 + f), length*u, math.sin(a)*(r*1.05 + f) - .003*math.sin(math.pi*u)) for a in [2*math.pi*w/26 for w in range(26)] for f in [(.0006 + .0046*bunch)*math.sin(u*62 + 1.3*math.sin(a + .8) + 2*math.sin(a*2)) + .0016*math.sin(a*3 + u*9)*math.sin(math.pi*u)]])
    O = [loft(rows, m, name, True, 75), ball((0, 0, 0), (shape[0]*.99, shape[0]*.99, shape[0]*1.04), m)]
    if cuff:
        O += [tube([(0, length - .040 + .0065*i, 0), (0, length - .0355 + .0065*i, 0)], [shape[-1] + .0030 - .0003*i, shape[-1] + .0028 - .0003*i], cuffs, 26) for i in range(8)]
        for w, m_ in ((.0085, cuffs), (.0030, pad)): O.append(loft([[(math.sin(d)*(rr + .0028 + (.0006 if m_ == pad else 0)), length*u, math.cos(d)*(rr*1.05 + .0034 + (.0006 if m_ == pad else 0))) for d in (-w/rr, 0, w/rr)] for u in [.10 + .70*q/16 for q in range(17)] for rr in [shape[0] + (shape[-1] - shape[0])*u + .006*math.sin(math.pi*u)]], m_, 'stripe'))
    return join(O, name)
for s in 'RL':
    limb('UpperArm' + s, .300, (.062, .057, .051, .049), jacket); limb('Forearm' + s, .275, (.0475, .0480, .0400, .0315, .0285), jacket, True)

chest = [ball((DX, -.335, .74), (.175, .118, .20), jacket), ball((DX, -.315, .56), (.158, .125, .13), jacket), ball((DX, -.30, .455), (.170, .140, .085), jacket), ball((DX, -.325, .86), (.165, .098, .10), jacket)]
chest += [ball((DX + .165*s, -.315, .895), (.078, .078, .072), jacket) for s in (1, -1)] + [ball((DX + .075*s, -.265, .80), (.082, .060, .070), jacket) for s in (1, -1)] + [tube([(DX, -.34, .93), (DX, -.33, 1.0)], [.085, .064], jacket)]
B_ = [melt(chest, jacket, .010, 'chest', 6, .0022, .6)]
def on_chest(x, z, off=.004):
    hit, at, nrm, _ = B_[0].ray_cast(V((x, .4, z)), V((0, -1, 0))); return (at + V((0, off, 0))) if hit else V((x, -.2, z))
B_.append(tube([on_chest(DX, .93 - .024*i, .002) for i in range(20)], .0035, alu, 8)); B_.append(rbox((.010, .006, .022), on_chest(DX, .915, .006), alu, .002))
for i in range(2): B_.append(tube([on_chest(DX - .150 + .02*k, .815 - .035*i, .001) for k in range(16)], .008 if i == 0 else .004, accent, 8, .35, (0, 1, 0)))
B_.append(rbox((.060, .006, .034), on_chest(DX + .085, .865, .003), tick if False else mat('Patch', (.85, .84, .80), .8), .003))
B_.append(strap([(.565, -.335, .985)] + [on_chest(.545 - .0235*i, .955 - .0345*i, .006) for i in range(13)] + [(.232, -.30, .505)])); B_.append(strap([(.225, -.30, .50)] + [on_chest(.235 + .025*i, .470 - .004*math.sin(math.pi*i/10), .008) for i in range(1, 11)] + [(.545, -.30, .47)]))
B_.append(melt([tube([(DX, -.325, .97), (DX, -.318, 1.035)], [.056, .054], skin, 18), ball((DX, -.32, .975), (.075, .07, .02), skin)], skin, .008, 'neck', 5))
HIPS = V((DX, -.27, .47)); torso = join(B_, 'Torso'); torso.data.transform(Matrix.Translation(-HIPS)); torso.location = HIPS
def aim(o, a, b):
    """Puts a limb that was built along +y at `a`, pointing to `b`."""
    y = (V(b) - V(a)).normalized(); x = y.cross(V((0, 0, 1))).normalized(); z = x.cross(y)
    o.matrix_world = Matrix.Translation(a) @ Matrix((x, y, z)).transposed().to_4x4(); return o
THIGH, SHIN = .466, .418                                     # As in scripts/cockpit.gd.
for s, k in ((1, 'R'), (-1, 'L')):
    hip, knee, ankle = V((DX + .088*s, -.24, .465)), V((DX + .135*s, .215, .555)), V((DX + (.115 if s > 0 else -.185), .532, .285))
    th = melt([tube([(0, 0, 0), (0, THIGH*.5, .018), (0, THIGH, 0)], [.093, .083, .066], jeans, 20), ball((0, THIGH, 0), (.068, .070, .066), jeans)], jeans, .010, 'thigh', 6, .0020, .6)
    aim(join([th, tube([(.080*s, .05, .02), (.079*s, THIGH*.55, .012), (.064*s, THIGH, 0)], .0022, stitch, 6)], 'Thigh' + k), hip, knee)
    aim(melt([ball((0, 0, 0), (.066, .068, .066), jeans), tube([(0, 0, 0), (0, SHIN*.4, -.012), (0, SHIN, 0)], [.064, .060, .050], jeans, 20)], jeans, .010, 'Shin' + k, 6, .0020, .6), knee, ankle)
for s, nm in ((1, 'ShoeR'), (-1, 'ShoeL')):                       # The heel is the origin, so the foot can press.
    up = [ball((0, .03, .045), (.040, .050, .042), shoe), tube([(0, .02, .05), (0, .12, .042), (0, .20, .030), (0, .245, .028)], [.040, .041, .042, .032], shoe, 16, .82), tube([(0, .01, .06), (0, -.012, .11)], [.041, .044], shoe, 16)]
    o = [melt(up, shoe, .006, 'up', 5, 0, .6), tube([(0, -.012, .010), (0, .08, .009), (0, .17, .009), (0, .258, .014)], [.040, .043, .047, .034], sole, 16, .30)] + [rbox((.052, .006, .005), (0, .085 + .024*i, .083 - .008*i), accent, .002, 1, R(-.3)) for i in range(4)] + [rbox((.003, .09, .012), (.043*k, .09, .045), accent, .001) for k in (1, -1)]
    shoe_ = join(o, nm); shoe_.location = (DX + (.115 if s > 0 else -.185), .535, .195); shoe_.rotation_euler = (.62, 0, 0)
for x, nm in ((.27, 'NeedleSpeed'), (.45, 'NeedleRpm')):
    o = rbox((.0032, .003, .058), (0, 0, .022), needle, .001, 1, name=nm); o.name = nm; o.location = (x, .564, .872); o.rotation_euler = (-.25, 0, 0)


# ---------------------------------------------------------------- soft contact shadows, stored per corner
bpy.context.view_layer.update()
still = [bpy.data.objects[n] for n in ('Interior', 'Torso', 'ThighR', 'ThighL', 'SteeringWheel', 'GearLever')]
def world_tree(obs):
    vs, fs = [], []
    for o in obs:
        k = len(vs); vs += [o.matrix_world @ v.co for v in o.data.vertices]; fs += [[k + i for i in p.vertices] for p in o.data.polygons]
    return BVHTree.FromPolygons(vs, fs)
tree = world_tree(still); rays = []
for i in range(40):
    z = 1 - (i + .5)/40; a = i*2.399963; r = math.sqrt(1 - z*z); rays.append((V((r*math.cos(a), r*math.sin(a), z)), z))
def shade(ob, tree, far=.22, least=.22):
    me = ob.data; col = me.color_attributes.new('Shade', 'BYTE_COLOR', 'POINT'); mw = ob.matrix_world; rot = mw.to_3x3().normalized()
    for v in me.vertices:
        n = (rot @ v.normal).normalized(); q = n.to_track_quat('Z', 'Y').to_matrix(); at = mw @ v.co + n*.0025; lost = total = 0
        for d, w in rays:
            total += w; hit = tree.ray_cast(at, q @ d, far)
            if hit[0]: lost += w*(1 - hit[3]/far)**.7
        k = max(least, 1 - 1.15*lost/total); col.data[v.index].color = (k, k, k, 1)
    me.color_attributes.active_color = col
for o in still: shade(o, tree)
for o in bpy.data.objects:
    if o.type == 'MESH' and o not in still and o.name not in ('Mirror', 'MirrorR', 'MirrorL', 'Screen'): shade(o, world_tree([o] + still) if o.name.startswith('Kit_') else world_tree([o]), .12 if o.name.startswith('Kit_') else .06, .35)
os.makedirs(os.path.join(ROOT, 'blender', 'files'), exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, 'blender', 'files', 'cockpit.blend'), check_existing=False)
bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, 'models', 'cockpit.glb'), export_format='GLB', export_yup=True, export_apply=True, export_vertex_color='ACTIVE')
print('SAVED cockpit', sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects if o.type == 'MESH'), 'triangles', {o.name: len(o.data.polygons) for o in bpy.data.objects if o.type == 'MESH'})
