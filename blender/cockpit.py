"""Interior and driver, seen from the driver's seat:  blender -b --factory-startup -P blender/cockpit.py
Right-hand drive, as in Indonesia. The eye is near (.36, -.20, 1.14). Moving parts are separate objects that
scripts/cockpit.gd turns: steering wheel, needles, gear lever, hands, arms, feet, and the charm under the mirror."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.argv = sys.argv[:1] + ['--']
from cars import *
from mathutils.bvhtree import BVHTree
import random

clear(); materials(); random.seed(4)
M = MATS; R = lambda a, ax='X': Matrix.Rotation(a, 3, ax); V = Vector
DX = .36                                                     # Middle of the driver's seat.
dash, soft, face = mat('Dash', (.030, .031, .036), .75), mat('DashSoft', (.050, .050, .056), .7), mat('Dial', (.006, .006, .008), .4)
leather, accent, lining = mat('Leather', (.034, .034, .038), .55), mat('Accent', (.6, .05, .04), .45), mat('Lining', (.20, .195, .185), .95)
carpet, carbon, alu = mat('Carpet', (.022, .022, .025), 1), mat('Carbon', (.020, .021, .024), .25, .3), mat('Alu', (.46, .47, .50), .35, .9)
stitch, tick, needle = mat('Stitch', (.75, .12, .08), .8), mat('Tick', (.95, .95, .9), .5, 0, 1.2), mat('Needle', (1, .16, .05), .4, 0, 3)
glow, button, belt = mat('Glow', (.10, .55, 1), .4, 0, 1.6), mat('Button', (.055, .057, .064), .45), mat('Belt', (.016, .016, .018), .85)
jacket, jeans, skin = mat('Jacket', (.030, .036, .052), .85), mat('Jeans', (.045, .080, .160), .9), mat('Skin', (.40, .235, .145), .6)
glove, pad, shoe, sole = mat('Glove', (.030, .030, .034), .7), mat('GlovePad', (.60, .05, .04), .6), mat('Shoe', (.62, .61, .58), .7), mat('Sole', (.80, .79, .74), .8)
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
for s in (1, -1):
    P(rbox((.20, .10, .13), (1.0*s, .60, .97), M['Paint'], .045, 4)); P(rbox((.155, .012, .088), (1.0*s, .549, .97), mat('SideMirror', (.16, .19, .23), .10, 1), .02, 2)); P(rbox((.12, .04, .03), (.87*s, .62, .92), M['Trim'], .01))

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
P(rbox((1.6, .03, .5), (0, .80, .40), carpet, .01)); P(rbox((1.7, 2.2, .03), (0, -.2, .17), carpet, .01))
P(rbox((.40, .008, .004), (-.42, .4155, .742), M['Trim'], .001)); P(rbox((.40, .008, .004), (-.42, .409, .640), M['Trim'], .001)); P(rbox((.07, .010, .014), (-.42, .412, .728), alu, .004))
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
P(tube([(DX, .36, .815), (DX, .46, .775), (DX, .60, .72)], [.045, .055, .06], dash, 16)); X([tube([(DX + .04*s, .385, .812), (DX + .13*s, .355, .835), (DX + .165*s, .345, .842)], [.009, .008, .011], M['Trim'], 10) for s in (1, -1)])
# Vents: a ring with slats, four across.
for x, w in ((-.70, .11), (-.155, .10), (.045, .10), (.70, .11)):
    y = .412 - bow(x)*.8; P(rbox((w + .014, .02, .064), (x, y + .004, .712), alu, .012, 3)); P(rbox((w, .024, .050), (x, y + .001, .712), M['Trim'], .010, 3))
    X([rbox((w - .008, .010, .003), (x, y - .012, .695 + .0085*i), button, .001, 1, R(.35)) for i in range(5)]); P(rbox((.010, .012, .016), (x, y - .016, .712), alu, .003))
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
    P(tube([a, a.lerp(b, .5) + V((.012*s, 0, .018)), b], [.034, .030, .030], lining, 12, 1.25)); P(tube([b, (.585*s, -.35, 1.37), (.57*s, -1.0, 1.32), (.66*s, -1.55, 1.05)], [.030, .032, .036, .05], lining, 12))
    P(tube([(.585*s, -.42, 1.36), (.70*s, -.44, 1.12), (.79*s, -.45, .90)], [.034, .040, .052], lining, 12)); P(tube([(.59*s, .02, 1.325), (.565*s, -.02, 1.295), (.565*s, -.16, 1.295), (.59*s, -.20, 1.33)], .009, M['Trim'], 10))
P(rbox((.045, .045, .17), (-.775, .12, .40), mat('Bottle', (.25, .50, .62), .15), .02, 3))
# Roof, visors, light, header.
P(loft([[(x, y, 1.385 - .055*(abs(x)/.6)**2.5 - .06*max(0, (y + .02)/.14) - .10*max(0, (-.75 - y)/.5)) for x in [-.60 + .1*i for i in range(13)]] for y in (.12, .04, -.1, -.35, -.6, -.85, -1.1, -1.25)], lining))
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
seat(DX); seat(-DX)
P(rbox((1.30, .46, .16), (0, -1.05, .40), leather, .06, 4)); P(rbox((1.30, .16, .52), (0, -1.32, .70), leather, .06, 4, R(.30))); X([rbox((.24, .09, .15), (.36*s, -1.42, 1.02), leather, .04, 4) for s in (1, -1)]); P(rbox((1.34, .40, .03), (0, -1.62, .93), carpet, .01)); X([rbox((.40, .166, .40), (.36*s, -1.318, .70), accent, .05, 4, R(.30)) for s in (1, -1)])
# Seat belt: from the pillar over the right shoulder to the buckle on the left hip.
def strap(pts, w=.024):
    rows = []; pts = [V(p) for p in pts]
    for i, p in enumerate(pts):
        d = (pts[min(i+1, len(pts)-1)] - pts[max(i-1, 0)]).normalized(); n = V((p.x - DX, p.y + .52, 0)).normalized() if i else V((0, 1, 0)); a = d.cross(n).normalized()
        rows.append([p - a*w, p + a*w, p + a*w + n*.003, p - a*w + n*.003])
    return loft(rows, belt, 'belt', True, 30)
P(rbox((.05, .05, .10), (.225, -.34, .47), M['Trim'], .01)); P(rbox((.03, .012, .02), (.225, -.312, .505), M['Lens'], .003)); P(strap([(.735, -.45, 1.08), (.64, -.40, 1.04), (.565, -.335, .985)]))
# Pedals.
for x, w, z in ((.475, .055, .33), (.375, .075, .36), (.275, .065, .36)):
    P(rbox((w, .014, .11), (x, .665, z), alu, .006, 2, R(-.55))); X([rbox((w*.8, .006, .006), (x, .652 + .011*i, z - .024 + .019*i), M['Trim'], .002, 1, R(-.55)) for i in range(4)]); P(tube([(x, .68, z + .03), (x, .76, z + .16)], .010, M['Trim'], 8))
P(rbox((.09, .02, .22), (.175, .68, .32), M['Trim'], .008, 2, R(-.6)))
join(T, 'Interior')


def quad(name, corners, m):
    bm = bmesh.new(); uv = bm.loops.layers.uv.new('UVMap'); f = bm.faces.new([bm.verts.new(c) for c, _ in corners])
    for lp, (_, t) in zip(f.loops, corners): lp[uv].uv = t
    return finish(bm, name, [m], 30, recalc=False)


quad('Mirror', [((x, .2735, z), t) for (x, z), t in zip(((-.062, 1.189), (.202, 1.189), (.202, 1.261), (-.062, 1.261)), ((1, 0), (0, 0), (0, 1), (1, 1)))], mat('MirrorGlass', (.5, .5, .5)))
t = R(-.12); quad('Screen', [(V((-.055, .425, .935)) + t @ V((x, -.0095, z)), uv) for x, z, uv in ((-.122, -.069, (0, 0)), (.122, -.069, (1, 0)), (.122, .069, (1, 1)), (-.122, .069, (0, 1)))], mat('ScreenGlass', (.02, .03, .04)))

# A wooden bead string with a tassel under the mirror; it swings.
C = [tube([(0, 0, 0), (0, 0, -.035)], .0012, belt, 6)] + [ball((.010*math.cos(a), 0, -.047 + .012*math.sin(a)), .0044, mat('Bead', (.33, .15, .05), .4), 10) for a in [2*math.pi*i/9 for i in range(9)]]
C += [ball((0, 0, -.064), .006, accent, 10), tube([(0, 0, -.066), (0, 0, -.095)], [.0045, .0065], accent, 10)]
join(C, 'Charm').location = (.07, .262, 1.183)
L = [tube([(0, 0, 0), (0, 0, .15)], [.007, .006], alu, 12), lathe([(0, .012), (.012, .017), (.030, .025), (.046, .025), (.058, .017), (.062, 0)], leather, 'Z', 24, (0, 0, .140)), lathe([(.001, .014), (.001, 0)], accent, 'Z', 20, (0, 0, .2025)), lathe([(-.004, .013), (0, .0165), (.004, .013)], alu, 'Z', 20, (0, 0, .143))]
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
W.append(lathe([(-.026, 0), (-.026, .034), (-.020, .050), (.012, .056), (.03, .04)], leather, 'Y', 36)); W.append(lathe([(-.0275, .016), (-.029, .018), (-.0275, .020)], alu, 'Y', 28)); W.append(rbox((.016, .003, .016), (0, -.0275, 0), accent, .003, 2, R(math.pi/4, 'Y')))
for a in (.10, math.pi - .10):
    W.append(tube([ringpos(a, .045, -.004), ringpos(a, .10, .002), ringpos(a, rim - .008, .002)], [.024, .017, .015], carbon, 14, .32, (0, 1, 0)))
    s = 1 if math.cos(a) > 0 else -1; W += [rbox((.013, .006, .013), (s*(.072 + .018*i), -.010, .013 - .019*j), button, .003) for i in range(2) for j in range(2)]
    W.append(rbox((.045, .005, .075), (s*.105, .032, .045), M['Trim'], .003, 2, R(-.25*s, 'Y')))                       # Shift paddles.
for x in (-.020, .020): W.append(tube([(x*.8, -.002, -.045), (x*1.2, .002, -.11), (x*1.7, .002, -rim*.94)], [.010, .008, .009], alu, 12, .5, (0, 1, 0)))
wheel_ = join(W, 'SteeringWheel'); wheel_.location = (DX, .335, .83); wheel_.rotation_euler = (-.38, 0, 0)

# ---------------------------------------------------------------- driver
def hand(s, name):
    """Racing glove closed round the rim. The rim runs through the origin along z; the palm is outside, the wrist behind."""
    arcp = lambda r, a, z: (r*math.cos(a)*s, r*math.sin(a), z); H = []
    for i, z in enumerate((-.034, -.0115, .0115, .034)):
        reach = (3.75, 4.0, 3.95, 3.6)[3 - i]; r = (.0098, .0106, .0108, .0100)[i]
        H.append(tube([(.040*s, -.022, z*.92), (.040*s, -.004, z*.98)] + [arcp(.0295 - .001*k*.3, .25 + (reach - .25)*k/8, z) for k in range(9)], [r*1.22, r*1.2] + [r*(1.12 - .024*k) for k in range(9)], glove, 10))
        H.append(ball(arcp(.0325, .42, z), r*1.25, glove, 12))
    H.append(rbox((.030, .064, .088), (.036*s, -.036, 0), glove, .014, 4)); H.append(ball((.034*s, -.040, .026), (.020, .026, .024), glove, 14))
    H.append(tube([(.034*s, -.046, .022), (.020*s, -.042, .044), (.004*s, -.033, .056), (-.008*s, -.027, .064)], [.0165, .0140, .0120, .0095], glove, 12))
    H.append(tube([(.037*s, -.060, 0), (.040*s, -.085, -.004), (.044*s, -.112, -.010)], [.030, .0265, .029], glove, 16, 1.18, (0, 0, 1)))
    h = melt(H, glove, .0028, name, 5, 0, .45); D = [h]
    D += [rbox((.007, .017, .015), (V(arcp(.0415, .30, z)) + V((.0005*s, 0, 0))), pad, .0033, 3, R(.30*s, 'Z')) for z in (-.034, -.0115, .0115, .034)]
    D.append(rbox((.007, .030, .050), (.0525*s, -.040, 0), pad, .003, 3)); D.append(tube([(.0415*s, -.088, -.005), (.0425*s, -.102, -.008)], [.0325, .0335], M['Trim'], 18, 1.18)); D.append(rbox((.006, .016, .030), (.0745*s, -.095, -.006), pad, .002, 2))
    h = join(D, name); a = .21; local = Matrix.Translation(ringpos(a if s > 0 else math.pi - a, rim, 0)) @ R(-a*s, 'Y').to_4x4()
    h.matrix_world = wheel_.matrix_basis @ local; return h
bpy.context.view_layer.update()
HR, HL = hand(1, 'HandR'), hand(-1, 'HandL')
# Where the left hand holds the gear knob: palm on top, wrist back.
e = bpy.data.objects.new('ShiftGrip', None); bpy.context.scene.collection.objects.link(e); e.location = (-.002, .150, .742); e.rotation_euler = (R(-.12) @ R(math.pi/2 - .15, 'Y')).to_euler()


def limb(name, length, r0, r1, m, cuff=False):
    """Sleeve along +y, with folds that bunch up at the elbow."""
    rows = []; n = 26
    for i in range(n + 1):
        u = i/n; bunch = math.exp(-((u - (0 if cuff else 1))/.22)**2); r = r0 + (r1 - r0)*u + .006*math.sin(math.pi*u)
        rows.append([(math.cos(a)*(r + f), length*u, math.sin(a)*(r*1.04 + f)) for a in [2*math.pi*k/22 for k in range(22)] for f in [(.0016 + .0040*bunch)*math.sin(u*46 + 1.6*math.sin(a*2 + 1) + a)]])
    O = [loft(rows, m, name, True, 70), ball((0, 0, 0), (r0*1.02, r0*1.02, r0*1.04), m)]
    if cuff: O += [tube([(0, length - .030, 0), (0, length + .012, 0)], [r1 + .004, r1 + .002], accent, 22), tube([(0, .05 + i*.012, r0*1.04 + .0045 - i*.0004) for i in range(12)], .0035, accent, 6)]
    return join(O, name)
for s in 'RL':
    limb('UpperArm' + s, .285, .064, .050, jacket); limb('Forearm' + s, .262, .049, .036, jacket, True)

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
for s in (1, -1):
    hip, knee, ankle = V((DX + .088*s, -.24, .465)), V((DX + .135*s, .215, .555)), V((DX + (.115 if s > 0 else .165)*s, .555, .275))
    leg = [tube([hip, hip.lerp(knee, .5) + V((0, 0, .018)), knee], [.093, .083, .066], jeans, 20), ball(knee, (.068, .070, .066), jeans), tube([knee, knee.lerp(ankle, .4) + V((0, -.012, 0)), ankle], [.064, .060, .050], jeans, 20)]
    B_.append(melt(leg, jeans, .010, 'leg', 6, .0020, .6)); B_.append(tube([hip + V((.080*s, .05, .02)), hip.lerp(knee, .55) + V((.080*s, 0, .012)), knee + V((.064*s, 0, 0))], .0022, stitch, 6))
join(B_, 'Driver')
for s, nm in ((1, 'ShoeR'), (-1, 'ShoeL')):                       # The heel is the origin, so the foot can press.
    up = [ball((0, .03, .045), (.040, .050, .042), shoe), tube([(0, .02, .05), (0, .12, .042), (0, .20, .030), (0, .245, .028)], [.040, .041, .042, .032], shoe, 16, .82), tube([(0, .01, .06), (0, -.012, .11)], [.041, .044], shoe, 16)]
    o = [melt(up, shoe, .006, 'up', 5, 0, .6), tube([(0, -.012, .010), (0, .08, .009), (0, .17, .009), (0, .258, .014)], [.040, .043, .047, .034], sole, 16, .30)] + [rbox((.052, .006, .005), (0, .085 + .024*i, .083 - .008*i), accent, .002, 1, R(-.3)) for i in range(4)] + [rbox((.003, .09, .012), (.043*k, .09, .045), accent, .001) for k in (1, -1)]
    shoe_ = join(o, nm); shoe_.location = (DX + (.115 if s > 0 else -.185), .535, .195); shoe_.rotation_euler = (.62, 0, 0)
for x, nm in ((.27, 'NeedleSpeed'), (.45, 'NeedleRpm')):
    o = rbox((.0032, .003, .058), (0, 0, .022), needle, .001, 1, name=nm); o.name = nm; o.location = (x, .564, .872); o.rotation_euler = (-.25, 0, 0)


# ---------------------------------------------------------------- soft contact shadows, stored per corner
bpy.context.view_layer.update()
still = [bpy.data.objects[n] for n in ('Interior', 'Driver', 'SteeringWheel', 'GearLever')]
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
    if o.type == 'MESH' and o not in still and o.name not in ('Mirror', 'Screen'): shade(o, world_tree([o]), .06, .35)
os.makedirs(os.path.join(ROOT, 'blender', 'files'), exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, 'blender', 'files', 'cockpit.blend'), check_existing=False)
bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, 'models', 'cockpit.glb'), export_format='GLB', export_yup=True, export_apply=True, export_vertex_color='ACTIVE')
print('SAVED cockpit', sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects if o.type == 'MESH'), 'triangles', {o.name: len(o.data.polygons) for o in bpy.data.objects if o.type == 'MESH'})
