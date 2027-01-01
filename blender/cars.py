"""Builds the vehicles:  blender -b --factory-startup -P blender/cars.py -- sport sedan ..."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import *

# st: stations from rear to front -> (y, half width, shoulder height, centre height)
CARS = {
    'hachi': dict(l=4.2, zb=.17, wheel=.30, wheelw=.20, axles=(1.22, -1.18), front_r=.09, rear_r=.08,
        st=[(-2.1, .775, .84, .87), (-1.75, .80, .86, .89), (-1.2, .812, .85, .89), (0, .815, .83, .88), (.8, .812, .815, .87), (1.5, .80, .755, .80), (1.95, .785, .69, .725), (2.1, .77, .65, .69)],
        cab=dict(z0=.83, z1=1.325, f0=.86, f1=.14, r0=-1.90, r1=-.78, w0=.715, w1=.555, pillars=(.47,), panel=.80)),
    'sport': dict(l=4.4, zb=.15, wheel=.345, wheelw=.27, axles=(1.36, -1.30), front_r=.16, rear_r=.09,
        st=[(-2.2, .90, .83, .90), (-1.3, .95, .86, .92), (-.2, .905, .76, .84), (.6, .90, .74, .84), (1.35, .935, .74, .77), (1.9, .89, .60, .66), (2.2, .82, .48, .54)],
        cab=dict(z0=.80, z1=1.165, f0=.92, f1=-.02, r0=-1.65, r1=-.72, w0=.77, w1=.56, pillars=(.62,))),
    'gt': dict(l=4.5, zb=.13, wheel=.36, wheelw=.31, axles=(1.42, -1.36), front_r=.20, rear_r=.08,
        st=[(-2.25, .90, .80, .87), (-1.8, .95, .86, .93), (-1.35, .985, .885, .925), (-.6, .925, .775, .86), (.25, .90, .715, .83), (.95, .94, .75, .79), (1.42, .965, .755, .755), (1.9, .915, .60, .62), (2.25, .82, .43, .47)],
        cab=dict(z0=.80, z1=1.18, f0=1.08, f1=.05, r0=-1.92, r1=-.74, w0=.755, w1=.54, pillars=(.68,))),
    'hyper': dict(l=4.5, zb=.11, wheel=.365, wheelw=.33, axles=(1.45, -1.32), front_r=.22, rear_r=.07,
        st=[(-2.25, .93, .78, .82), (-1.8, .97, .84, .87), (-1.32, .99, .87, .885), (-.6, .93, .74, .83), (.25, .89, .68, .80), (1.0, .945, .73, .74), (1.45, .975, .745, .70), (1.9, .92, .56, .55), (2.25, .80, .38, .41)],
        cab=dict(z0=.755, z1=1.13, f0=1.36, f1=.36, r0=-1.75, r1=-.42, w0=.73, w1=.48, pillars=(.60,))),
    'sedan': dict(l=4.5, zb=.2, wheel=.33, wheelw=.22, axles=(1.38, -1.36), front_r=.12, rear_r=.1,
        st=[(-2.25, .85, .95, 1.0), (-1.4, .895, .95, 1.0), (0, .90, .92, .97), (.9, .895, .89, .96), (1.7, .88, .80, .88), (2.25, .80, .64, .72)],
        cab=dict(z0=.92, z1=1.43, f0=1.02, f1=.2, r0=-1.72, r1=-.92, w0=.79, w1=.60, pillars=(.5,))),
    'suv': dict(l=4.6, zb=.27, wheel=.38, wheelw=.25, axles=(1.42, -1.38), front_r=.12, rear_r=.1,
        st=[(-2.3, .90, 1.04, 1.08), (-1.4, .945, 1.06, 1.1), (0, .945, 1.03, 1.08), (.95, .945, 1.02, 1.09), (1.7, .93, .97, 1.04), (2.3, .86, .82, .92)],
        cab=dict(z0=1.03, z1=1.67, f0=1.12, f1=.42, r0=-2.2, r1=-1.92, w0=.84, w1=.68, pillars=(.42, .76)), cladding=True),
    'angkot': dict(l=4.0, zb=.22, wheel=.29, wheelw=.18, axles=(1.30, -1.20), front_r=.10, rear_r=.05,
        st=[(-2.0, .78, .98, 1.0), (-1.0, .80, 1.0, 1.02), (1.0, .80, .98, 1.0), (1.55, .79, .92, .97), (1.85, .76, .80, .88), (2.0, .72, .70, .78)],
        cab=dict(z0=.98, z1=1.86, f0=1.72, f1=1.12, r0=-1.97, r1=-1.90, w0=.77, w1=.68, pillars=(.28, .55, .8))),
    'van': dict(l=5.2, zb=.27, wheel=.35, wheelw=.23, axles=(1.72, -1.55), front_r=.12, rear_r=.06,
        st=[(-2.6, .97, 1.12, 1.14), (-1.5, .995, 1.14, 1.16), (1.2, .995, 1.12, 1.16), (1.95, .98, 1.04, 1.12), (2.35, .94, .88, .98), (2.6, .88, .76, .84)],
        cab=dict(z0=1.12, z1=2.17, f0=2.12, f1=1.22, r0=-2.56, r1=-2.5, w0=.955, w1=.83, pillars=(.20,), panel=.24)),
    'hatch': dict(l=3.8, zb=.19, wheel=.30, wheelw=.19, axles=(1.20, -1.20), front_r=.13, rear_r=.10,
        st=[(-1.9, .81, .95, 1.0), (-1.2, .855, .97, 1.02), (0, .86, .94, 1.0), (.8, .855, .91, 1.0), (1.4, .84, .82, .92), (1.9, .76, .62, .72)],
        cab=dict(z0=.95, z1=1.50, f0=1.10, f1=.38, r0=-1.72, r1=-1.38, w0=.755, w1=.60, pillars=(.52,))),
    'mpv': dict(l=4.4, zb=.20, wheel=.31, wheelw=.20, axles=(1.38, -1.34), front_r=.14, rear_r=.08,
        st=[(-2.2, .83, 1.0, 1.04), (-1.3, .875, 1.01, 1.06), (0, .88, .98, 1.04), (1.0, .875, .95, 1.04), (1.7, .86, .84, .95), (2.2, .78, .62, .72)],
        cab=dict(z0=.99, z1=1.67, f0=1.42, f1=.62, r0=-2.10, r1=-1.86, w0=.775, w1=.63, pillars=(.36, .70))),
    'dcab': dict(l=5.2, zb=.30, wheel=.38, wheelw=.25, axles=(1.62, -1.48), front_r=.12, rear_r=.05,
        st=[(-2.6, .90, 1.08, 1.10), (-1.0, .925, 1.09, 1.11), (.2, .93, 1.06, 1.10), (1.2, .93, 1.04, 1.11), (2.0, .915, .98, 1.05), (2.6, .85, .80, .90)],
        cab=dict(z0=1.06, z1=1.76, f0=1.30, f1=.62, r0=-.95, r1=-.72, w0=.825, w1=.68, pillars=(.50,)), cladding=True),
}


def materials():
    mat('Paint', (.7, .05, .05), .25, .4)
    mat('Glass', (.012, .016, .022), .04, .3)
    mat('Window', (.03, .04, .05), .04)          # See-through in the game.
    mat('Trim', (.012, .012, .014), .5)
    mat('Lining', (.055, .055, .060), .9); mat('Seat', (.035, .035, .040), .75); mat('Skin', (.42, .26, .17), .7); mat('Hair', (.015, .012, .010), .6)
    mat('Shirt', (.22, .27, .36), .85); mat('Helmet', (.012, .012, .014), .18, .1); mat('Suit', (.30, .03, .03), .7)
    mat('Tyre', (.012, .012, .013), .85)
    mat('Rim', (.55, .56, .6), .25, .9)
    mat('Chrome', (.75, .76, .8), .12, 1)
    mat('Plate', (.75, .75, .7), .5)
    mat('Lens', (.28, .008, .008), .12, 0, .7)
    mat('Headlight', (1, .93, .78), .1, 0, 4)
    mat('Brake', (1, .035, .02), .3, 0, 7)
    mat('Amber', (1, .32, .02), .3, 0, 7)
    mat('Amber lens', (.55, .16, .01), .15, 0, .3)
    mat('Reverse lens', (.7, .7, .68), .15)
    mat('Cargo', (.72, .73, .76), .4, .1)
    mat('Stripe', (.8, .78, .72), .4)


def monotone(points, x):
    """Smooth curve through (x, y) points without overshoot."""
    n = len(points)
    if x <= points[0][0]: return points[0][1]
    if x >= points[-1][0]: return points[-1][1]
    d = [(points[i+1][1] - points[i][1]) / (points[i+1][0] - points[i][0]) for i in range(n - 1)]
    m = [d[0]] + [0 if d[i-1] * d[i] <= 0 else 2 * d[i-1] * d[i] / (d[i-1] + d[i]) for i in range(1, n - 1)] + [d[-1]]
    i = next(i for i in range(n - 1) if x <= points[i+1][0])
    h = points[i+1][0] - points[i][0]
    t = (x - points[i][0]) / h
    return ((2*t**3 - 3*t*t + 1) * points[i][1] + (t**3 - 2*t*t + t) * h * m[i]
            + (-2*t**3 + 3*t*t) * points[i+1][1] + (t**3 - t*t) * h * m[i+1])


class Shell:
    """Car body as a surface: y runs along the car, t from the sill (0) to the centre line (7)."""
    def __init__(self, c):
        self.c, self.h = c, c['l'] / 2

    def section(self, y):
        c, st = self.c, self.c['st']
        w, zs, zt = (monotone([(s[0], s[k]) for s in st], y) for k in (1, 2, 3))
        zb = c['zb']
        # Round off bumpers.
        r = c['front_r'] if y > 0 else c['rear_r']
        s = max(0, (abs(y) - (self.h - r)) / r)
        inset = r * (1 - math.sqrt(max(0, 1 - min(1, s) ** 2)))
        w -= inset; zt -= inset * .55; zs -= inset * .55; zb += inset * .5
        H = zs - zb
        return [(w*.80, zb), (w*.95, zb + .035), (w*.985, zb + .33*H), (w, zb + .66*H), (w*.972, zs - .05),
                (w*.90, zs + .25*(zt - zs)), (w*.55, zs + .8*(zt - zs)), (0, zt)]

    def at(self, y, t):
        p = self.section(y)
        i = min(6, int(t)); f = t - i
        g = lambda k: p[k] if 0 <= k <= 7 else ((-p[6][0], p[6][1]) if k > 7 else (2*p[0][0]-p[1][0], 2*p[0][1]-p[1][1]))
        a, b, c, d = g(i-1), g(i), g(i+1), g(i+2)
        cr = lambda q: .5*(2*b[q] + (c[q]-a[q])*f + (2*a[q]-5*b[q]+4*c[q]-d[q])*f*f + (3*b[q]-a[q]-3*c[q]+d[q])*f**3)
        return Vector((max(0, cr(0)), y, cr(1)))

    def normal(self, y, t):
        e = .01
        y = max(-self.h + .02, min(self.h - .02, y))
        a = self.at(y + e, t) - self.at(y - e, t)
        b = self.at(y, min(7, t + e)) - self.at(y, max(0, t - e))
        n = a.cross(b)
        n = n.normalized() if n.length > 1e-9 else Vector((1, 0, 0))
        return n if n.x > 0 or n.z > .5 else -n

    def body(self):
        h, bm = self.h, bmesh.new()
        ys = sorted({round(v, 4) for r, s in ((self.c['rear_r'], -1), (self.c['front_r'], 1))
                     for v in [s*(h - r*(1 - math.sin(k*math.pi/12))) for k in range(7)]}
                    | {round(-h + .2 + i*(2*h - .4)/34, 4) for i in range(35)})
        ts = [i / 3 for i in range(22)]
        rows = []
        for y in ys:
            half = [self.at(y, t) for t in ts]
            row = [bm.verts.new(p) for p in half] + [bm.verts.new((-p.x, p.y, p.z)) for p in reversed(half[:-1])]
            rows.append(row)
        n = len(rows[0])
        for a, b in zip(rows, rows[1:]):
            for i in range(n):
                bm.faces.new((a[i], a[(i+1) % n], b[(i+1) % n], b[i]))
        # Close the ends with strips, so shading stays flat and clean.
        for row in (rows[0], rows[-1]):
            for i in range(len(ts) - 1):
                q = list(dict.fromkeys([row[i], row[i+1], row[n-2-i] if i < len(ts)-2 else row[i+1], row[n-1-i]]))
                if len(q) > 2: bm.faces.new(q)
        return finish(bm, 'Shell', [MATS['Paint']], 40)

    def patch(self, y0, y1, t0, t1, m, off=.006, ny=8, nt=6, mirror=True):
        """A panel that follows the body: lights, door gaps, stripes."""
        out = []
        for side in ((1, -1) if mirror else (1,)):
            bm = bmesh.new()
            g = []
            for i in range(ny + 1):
                y = y0 + (y1 - y0) * i / ny
                g.append([])
                for j in range(nt + 1):
                    t = t0 + (t1 - t0) * j / nt
                    p = self.at(y, t) + self.normal(y, t) * off
                    g[-1].append(bm.verts.new((p.x * side, p.y, p.z)))
            for i in range(ny):
                for j in range(nt):
                    q = [g[i][j], g[i+1][j], g[i+1][j+1], g[i][j+1]]
                    f = bm.faces.new(q if side > 0 else q[::-1])
            bm.normal_update()
            f = bm.faces[:][len(bm.faces)//2]
            if f.normal.x * side < -.05 or (abs(f.normal.x) < .05 and f.normal.z < 0):
                bmesh.ops.reverse_faces(bm, faces=bm.faces)
            out.append(finish(bm, 'patch', [MATS[m]], 40, recalc=False))
        return out


def cut_arches(shell, c):
    cutters = []
    for y in c['axles']:
        for s in (1, -1):
            x0 = (.95 if c['wheel'] > .3 else .80) - c['wheelw'] - .14
            cutters.append(lathe([(x0, 0), (x0, c['wheel'] + .055), (1.3, c['wheel'] + .055), (1.3, 0)], MATS['Trim'],
                                 seg=40, at=(0, y, c['wheel'] + .01), flip=s < 0))
    cutter = join(cutters, 'cutter')
    shell.data.materials.append(MATS['Trim'])
    mod = shell.modifiers.new('arches', 'BOOLEAN')
    mod.object, mod.operation, mod.solver = cutter, 'DIFFERENCE', 'EXACT'
    mod.material_mode = 'TRANSFER'
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(shell.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bm = bmesh.new(); bm.from_mesh(me)
    names = [m.name if m else '' for m in me.materials]
    # Slot order can change in the boolean, so rebuild it.
    remap = {i: (1 if n == 'Trim' else 0) for i, n in enumerate(names)}
    for f in bm.faces: f.material_index = remap.get(f.material_index, 0)
    out = finish(bm, 'Body', [MATS['Paint'], MATS['Trim']], 38, recalc=False)
    bpy.data.objects.remove(shell); bpy.data.objects.remove(cutter)
    return out


def cabin(k):
    """Glasshouse: rounded rings from the waistline to the roof. Corners become pillars."""
    fr, gap = [0], .022
    for p in k['pillars']:
        fr += [p - gap, p + gap]
    if 'panel' in k: fr += [.45, .7]
    fr += [1]
    fr = sorted(fr)
    F, C = 6, 4
    kinds = []
    def ring(v, shrink=1.0, z=None, record=False):
        yf, yr = k['f0'] + (k['f1'] - k['f0'])*v, k['r0'] + (k['r1'] - k['r0'])*v
        w = k['w0'] + (k['w1'] - k['w0'])*v + .03*math.sin(math.pi*v)
        mid = (yf + yr)/2
        yf, yr, w = mid + (yf - mid)*shrink, mid + (yr - mid)*shrink, w*shrink
        r = .15*shrink
        bow = lambda x: .09*shrink*(1 - (x/w)**2)
        z = k['z0'] + (k['z1'] - .035 - k['z0'])*v if z is None else z
        pts = []
        def add(x, y, kind):
            pts.append((x, y, z))
            if record: kinds.append(kind)
        for i in range(F):
            x = -(w - r) + 2*(w - r)*i/F
            add(x, yf + bow(x), 'glass')
        for i in range(C):
            a = math.pi/2*(1 - i/C)
            add(w - r + r*math.cos(a), yf - r + r*math.sin(a) + bow(w - r)*(1 - i/C), 'paint')
        for i in range(len(fr) - 1):
            pillar = any(abs((fr[i] + fr[i+1])/2 - p) < .001 for p in k['pillars'])
            panel = fr[i] >= k.get('panel', 9) or (pillar and 'panel' in k)
            add(w, yf - r + (yr - yf + 2*r)*fr[i], 'paint' if panel else 'trim' if pillar else 'glass')
        for i in range(C):
            a = -math.pi/2*i/C
            add(w - r + r*math.cos(a), yr + r + r*math.sin(a) - .3*bow(w - r)*(i/C), 'paint')
        for i in range(F):
            x = (w - r) - 2*(w - r)*i/F
            add(x, yr - .3*bow(x), 'glass')
        for i in range(C):
            a = -math.pi/2 - math.pi/2*i/C
            add(-(w - r) + r*math.cos(a), yr + r + r*math.sin(a) - .3*bow(w - r)*(1 - i/C), 'paint')
        for i in range(len(fr) - 1):
            j = len(fr) - 2 - i
            pillar = any(abs((fr[j] + fr[j+1])/2 - p) < .001 for p in k['pillars'])
            panel = fr[j] >= k.get('panel', 9) or (pillar and 'panel' in k)
            add(-w, yf - r + (yr - yf + 2*r)*fr[j+1], 'paint' if panel else 'trim' if pillar else 'glass')
        for i in range(C):
            a = math.pi - math.pi/2*i/C
            add(-(w - r) + r*math.cos(a), yf - r + r*math.sin(a) + bow(w - r)*(i/C), 'paint')
        return pts
    bm = bmesh.new()
    top = k['z1']
    levels = [ring(-.12, record=True), ring(.05), ring(.28), ring(.5), ring(.72), ring(.9), ring(1),
              ring(1, .95, top - .018), ring(1, .8, top - .006), ring(1, .5, top)]
    V = [[bm.verts.new(p) for p in l] for l in levels]
    n = len(V[0])
    slot = {'paint': 0, 'glass': 1, 'trim': 2}
    for li, (a, b) in enumerate(zip(V, V[1:])):
        for i in range(n):
            f = bm.faces.new((a[i], a[(i+1) % n], b[(i+1) % n], b[i]))
            f.material_index = slot[kinds[i]] if 1 <= li <= 4 else 0
    bm.faces.new(V[-1]); floor = bm.faces.new(V[0][::-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.faces.remove(floor)
    # Roof and pillars as seen from inside: the same faces, turned round, a little further in.
    solid = [f for f in bm.faces if f.material_index != 1 and f.calc_center_median().z > k['z0'] + .03]
    inner = [f for f in bmesh.ops.duplicate(bm, geom=solid)['geom'] if isinstance(f, bmesh.types.BMFace)]
    mid = Vector((0, (k['f1'] + k['r1'])/2, k['z0']))
    for v in {v for f in inner for v in f.verts}: d = mid - v.co; d.z = -abs(d.z)*.35; v.co += d.normalized()*.016
    bmesh.ops.reverse_faces(bm, faces=inner)
    for f in inner: f.material_index = 3
    shell = finish(bm, 'Cabin', [MATS['Paint'], MATS['Window'], MATS['Trim'], MATS['Lining']], 45, recalc=False)
    return shell


def ball(at, r, m, squash=1.0, seg=14):
    return lathe([(-math.cos(a)*r*squash, math.sin(a)*r) for a in [math.pi*i/8 for i in range(9)]], MATS[m], 'Z', seg, at)


def inside(sh, k, race=False, rows=1):
    """What you see through the windows: seats, dashboard, wheel and a driver on the right. The driver and the wheel are
    the object 'Driver': in the player's car a moving one takes this place (blender/driver.py), at the empties 'Seat' and 'Hub'."""
    H = k['z1'] - .035 - k['z0']; lerp = lambda a, b, v: a + (b - a)*v
    ys = [k['r0'] + (k['f0'] - k['r0'])*i/20 for i in range(21)]
    deck = max([sh.at(y, 7).z for y in ys if k['r1'] - .2 < y < k['f1'] + .35] + [k['z0'] + .01]) + .012; v = max(0, (deck - k['z0'])/H)
    yf, yr, w = lerp(k['f0'], k['f1'], v) - .09, lerp(k['r0'], k['r1'], v) + .09, lerp(k['w0'], k['w1'], v) - .035
    out = [rbox((2*w, yf - yr, .02), (0, (yf + yr)/2, deck), MATS['Lining'], .004, 1)]
    head = (.36 if w > .62 else .30, max(k['f1'] - .42, (k['f1'] + k['r1'])/2 - .06) if k['f1'] - k['r1'] > 1.1 else (k['f1'] + k['r1'])/2 + .04, k['z1'] - .165)
    x, y, z = head; top = z - .02
    for i in range(rows + 1):                     # Front seats, then a bench for every other row.
        back = y - .20 - i*.82
        if back < yr + .10: break
        under = k["z0"] + H*min(1, max(0, (back - .12 - k["r0"])/(k["r1"] - k["r0"]))) - .05      # Below the sloping rear window.
        top_ = min(top, under - .02); rest = min(top + .07, k["z1"] - .11)
        for s in ((1, -1) if i == 0 else (1, 0, -1)):
            px = (x if i == 0 else .42)*s; lean = Matrix.Rotation(.16, 3, 'X')
            out.append(rbox((.46 if i == 0 else .40, .13, max(.06, top_ - deck + .02)), (px, back, (top_ + deck)/2 - .02), MATS['Suit'] if race and i == 0 else MATS['Seat'], .05, 2, lean)); (rest + .08 < under) and out.append(rbox((.25, .09, .15), (px, back - .02, rest), MATS['Seat'], .035, 2))
    out.append(rbox((2*w - .04, .34, .10), (0, yf - .20, deck + .035), MATS['Trim'], .04, 2))                          # Dashboard, hooded in front of the driver.
    out.append(rbox((.34, .16, .07), (x, yf - .34, deck + .095), MATS['Trim'], .03, 2)); wy, wz = min(y + .44, yf - .40), deck + .10
    ring = lathe([(-.012, .165), (-.012, .185), (.012, .185), (.012, .165), (-.012, .165)], MATS['Trim'], 'Y', 20); ring.data.transform(Matrix.Translation((x, wy, wz)) @ Matrix.Rotation(-.35, 4, 'X')); who = [ring, rbox((.33, .02, .03), (x, wy, wz), MATS['Trim'], .006, 1)]
    who.append(ball((x, y, z), .105, 'Helmet' if race else 'Skin', 1.18))
    if race: who.append(rbox((.16, .05, .065), (x, y + .085, z + .015), MATS['Glass'], .02, 2))
    else: who.append(ball((x, y - .016, z + .028), .108, 'Hair', 1.08))
    cloth = MATS['Suit' if race else 'Shirt']
    if z - .13 > deck: who.append(rbox((.42, .21, max(.08, z - .14 - deck)), (x, y - .03, (z - .14 + deck)/2), cloth, .07, 3))
    for s in (1, -1): who.append(rbox((.085, max(.12, wy - y), .085), (x + .17*s, (wy + y)/2, wz + .02), cloth, .035, 2))
    join(who, 'Driver')
    for name_, at in (('Seat', (x, y, z)), ('Hub', (x, wy, wz))): e_ = bpy.data.objects.new(name_, None); bpy.context.scene.collection.objects.link(e_); e_.location = at
    out.append(rbox((.20, .03, .055), (0, lerp(k['f0'], k['f1'], .86) - .10, k['z1'] - .085), MATS['Trim'], .012, 2))          # Mirror.
    return out


def wheel(r, w, right, spokes=5, name='Wheel', rim='Rim', thin=1.0):
    """Wheel centred on its hub. The visible face points outwards."""
    f, rr, hw = not right, r*.70, w/2
    parts = [
        lathe([(-hw*.8, rr), (-hw, rr + .03), (-hw, r - .035), (-hw*.75, r), (hw*.75, r), (hw, r - .035), (hw, rr + .025), (hw*.86, rr)], MATS['Tyre'], seg=32, flip=f),
        lathe([(hw*.86, rr), (hw*.92, rr*.97), (hw*.8, rr*.90), (-hw*.3, rr*.86), (-hw*.35, 0)], MATS[rim], seg=32, flip=f),
        lathe([(-hw*.1, 0), (-hw*.1, rr*.72), (-hw*.25, rr*.72)], MATS['Chrome'], seg=24, flip=f),
        lathe([(hw*.72, 0), (hw*.7, rr*.17), (hw*.3, rr*.22), (-hw*.2, rr*.22)], MATS['Trim'], seg=16, flip=f),
    ]
    for i in range(spokes):
        a = 2*math.pi*i/spokes
        for d in (-.13*thin, .13*thin):
            rot = Matrix.Rotation(a + d, 3, 'X')
            x = hw*.62*(1 if right else -1)
            parts.append(rbox((hw*.28, rr*.13*thin, rr*.82), rot @ Vector((x, 0, rr*.52)), MATS[rim], .008, 1, rot))
    return join(parts, name)


def place_wheels(r, w, track, axles, spokes=5, rim='Rim', thin=1.0):
    for right in (True, False):
        first = None
        for i, y in enumerate(axles):
            name = 'Wheel_%s%d' % ('R' if right else 'L', i)
            ob = wheel(r, w, right, spokes, name, rim, thin) if first is None else bpy.data.objects.new(name, first.data)
            if first is None: first = ob
            else: bpy.context.scene.collection.objects.link(ob)
            ob.location = ((track - w/2)*(1 if right else -1), y, r)


def both(size, x, y, z, m, bevel=.015, rot=None):
    out = []
    for s in (1, -1):
        R = Matrix.Rotation(rot*s, 3, 'Z') if rot else None
        out.append(rbox(size, (x*s, y, z), MATS[m], bevel, 2, R))
    return out


def lights(l, x, z, size, blink_x, blink_size, front_z, front_x, bar=False, centre=None):
    """Brake lights and indicators are separate objects, so the game can switch them."""
    back = -l/2 - .012
    brake = both((size[0]*.86, .03, size[1]*.62), x, back - .012, z, 'Brake', .01)
    if bar: brake.append(rbox((x*2, .03, .022), (0, back - .012, z), MATS['Brake'], .008))
    if centre: brake.append(rbox((.34, .03, .025), centre, MATS['Brake'], .008))
    join(brake, 'BrakeLight')
    for s, n in ((1, 'Blinker_R'), (-1, 'Blinker_L')):
        join([rbox(blink_size, (blink_x*s, back - .012, z), MATS['Amber'], .01),
              rbox((.13, .05, .05), (front_x*s, l/2 - .05, front_z), MATS['Amber'], .01)], n)


def car(kind):
    c = CARS[kind]
    sh, l, k = Shell(c), c['l'], c['cab']
    back, front = -l/2, l/2
    parts = [cut_arches(sh.body(), c), cabin(k)] + inside(sh, k, kind == 'sport', {'van': 3, 'angkot': 3, 'suv': 2, 'mpv': 2}.get(kind, 1))
    P = parts.append
    X = parts.extend
    zr = sh.at(-l/2 + .15, 7).z                     # Height of the tail.
    zf = sh.at(l/2 - .02, 7).z
    # Panel gaps follow the bodywork.
    doors = {'sport': (.62, -.62), 'sedan': (.92, -.12, -1.0), 'suv': (.98, -.02, -.98), 'van': (1.45, .42), 'angkot': (1.10, .25), 'hatch': (.88, -.18, -1.05), 'mpv': (1.12, .10, -.95), 'dcab': (1.12, .18, -.72)}[kind]
    for y in doors: X(sh.patch(y - .006, y + .006, .9, 4.9, 'Trim', .003, 1, 14))
    hood = {'sport': 1.0, 'sedan': 1.1, 'suv': 1.2, 'van': 2.12, 'angkot': 1.72, 'hatch': 1.18, 'mpv': 1.50, 'dcab': 1.38}[kind]
    X(sh.patch(hood, front - .3, 5.35, 5.40, 'Trim', .003, 10, 1))
    for y in doors[:-1]:
        p = sh.at(y - .72, 4.0); X(both((.03, .17, .028), p.x + .006, p.y, p.z, 'Trim' if kind != 'sedan' else 'Chrome', .01))
    # Mirrors.
    my = k['f0'] - .42
    mx = k['w0'] + .13
    X(both((.17, .10, .11), mx, my, k['z0'] + .11, 'Paint', .035))
    X(both((.14, .02, .08), mx, my - .055, k['z0'] + .11, 'Glass', .008))
    # Headlights and grille.
    X(sh.patch(front - .42, front - .075, 4.45, 5.35, 'Headlight' if kind != 'sport' else 'Trim', .005))
    if kind == 'sport': X(sh.patch(front - .36, front - .1, 4.75, 5.05, 'Headlight', .012))
    gz = c['zb'] + (zf - c['zb'])*.42
    gw = 1.1 if kind != 'angkot' else .8
    P(rbox((1.1, .06, (zf - c['zb'])*.42), (0, front - .012, gz), MATS['Trim'], .02))
    for i in range(3): P(rbox((1.06, .07, .012), (0, front - .008, gz - .06 + .06*i), MATS['Chrome'], .004))
    P(rbox((.44, .02, .11), (0, front + .024, gz - .06), MATS['Plate'], .008))
    # Tail: dark panel, lamps, number plate, lower bumper.
    zt = c['zb'] + (zr - c['zb'])*(.74 if kind != 'van' else .72)
    if kind == 'sport':
        P(rbox((1.62, .04, .17), (0, back - .002, zt), MATS['Trim'], .03))
        P(rbox((1.52, .03, .07), (0, back - .016, zt), MATS['Lens'], .015))
        lights(l, .55, zt, (.42, .09), .70, (.10, .035, .06), .5, .7, bar=True)
        P(rbox((1.5, .2, .20), (0, back + .06, c['zb'] + .12), MATS['Trim'], .04))
        for i in range(5): P(rbox((.018, .26, .15), (-.36 + .18*i, back + .05, c['zb'] + .085), MATS['Trim'], .004))
        for s in (1, -1):
            for d in (0, .12):
                P(lathe([(-.09, .036), (-.10, .046), (.1, .046)], MATS['Chrome'], 'Y', 16, ((.53 + d)*s, back - .0, c['zb'] + .13)))
                P(lathe([(-.06, 0), (-.06, .037), (-.09, .037)], MATS['Trim'], 'Y', 16, ((.53 + d)*s, back - .0, c['zb'] + .13)))
        # Rear wing, engine cover slats, side skirts, front splitter, racing stripes.
        P(rbox((1.66, .30, .028), (0, back + .22, 1.15), MATS['Trim'], .012, 2, Matrix.Rotation(-.10, 3, 'X')))
        X(both((.022, .34, .13), .83, back + .22, 1.13, 'Paint', .01))
        X(both((.03, .16, .28), .52, back + .26, 1.01, 'Trim', .01))
        X(both((.06, 1.9, .07), .885, .02, c['zb'] + .03, 'Trim', .02))
        P(rbox((1.56, .24, .03), (0, front - .06, c['zb'] + .02), MATS['Trim'], .01))
        X(sh.patch(-l/2 + .1, front - .1, 6.62, 6.86, 'Stripe', .004, 40, 1))
        for s in (1, -1):
            P(rbox((.13, abs(k['f1'] - k['r1']) + .12, .012), (.125*s, (k['f1'] + k['r1'])/2, k['z1'] + .001), MATS['Stripe'], .004))
        X(sh.patch(-.98, -.66, 2.9, 3.9, 'Trim', .006))
        plate_z = c['zb'] + .33
    else:
        tall = kind != 'sedan'
        size = (.17, .30) if tall else (.36, .14)
        w = sh.at(back + .1, 3).x
        lx = w - size[0]/2 - .06
        X(both((size[0], .05, size[1]), lx, back - .004, zt, 'Lens', .02))
        lights(l, lx - (0 if tall else .05), zt + (.05 if tall else 0), (size[0]*(1 if tall else .7), size[1]*(.55 if tall else 1)),
               lx + (0 if tall else .135), (.12, .035, .07) if tall else (.07, .035, .10), zf - .16, w - .14,
               centre=(0, k['r1'] + (k['r0'] - k['r1'])*.10 - .055, k['z1'] - .07))
        P(rbox((w*1.94, .14, .16), (0, back + .055, c['zb'] + .12), MATS['Trim'], .04))
        X(both((.12, .02, .035), w - .25, back - .02, c['zb'] + .15, 'Lens', .008))
        plate_z = zt - (.02 if kind != 'van' else .12)
        if kind == 'sedan':
            P(rbox((.9, .02, .018), (0, back - .008, zt + .09), MATS['Chrome'], .006))
            P(rbox((1.3, .10, .022), (0, back + .09, zr + .012), MATS['Paint'], .01))
        if c.get('cladding'):
            X(both((.05, 1.9, .12), .925, .02, c['zb'] + .06, 'Trim', .02))
            X(both((.035, 1.7, .035), .60, -.75, k['z1'] + .012, 'Chrome', .012))
            P(rbox((1.2, .22, .03), (0, k['r1'] - .1, k['z1'] - .03), MATS['Paint'], .012))
        if kind == 'dcab':                                  # The bed: a dark tray with a bar behind the cab.
            P(rbox((1.62, 1.50, .03), (0, -1.78, zr + .012), MATS['Trim'], .01)); X(both((.05, 1.55, .07), .84, -1.78, zr + .035, 'Trim', .015)); P(rbox((1.66, .05, .07), (0, -2.52, zr + .035), MATS['Trim'], .015))
            X(both((.06, .08, .46), .72, -1.10, 1.32, 'Trim', .025)); P(rbox((1.50, .08, .06), (0, -1.10, 1.55), MATS['Trim'], .025))
            P(rbox((.70, .55, .30), (.25, -2.05, zr + .16), mat('Tarp', (.05, .16, .34), .7), .04)); P(rbox((.5, .6, .24), (-.45, -1.75, zr + .13), mat('Crate', (.30, .17, .08), .85), .02))
        if kind == 'van':
            P(rbox((.012, .012, 1.65), (0, back + .015, 1.2), MATS['Trim'], .003))
            X(sh.patch(-2.4, 1.3, 2.75, 2.95, 'Trim', .006, 20, 1))
    P(rbox((.46, .02, .115), (0, back - .02, plate_z), MATS['Plate'], .008))
    P(rbox((1.5 if kind != 'angkot' else 1.3, l*.8, .1), (0, 0, c['zb'] + .03), MATS['Trim'], .02))
    join(parts, 'Body')
    place_wheels(c['wheel'], c['wheelw'], {'sedan': .885, 'angkot': .785, 'hatch': .845, 'mpv': .865, 'dcab': .915}.get(kind, .93), c['axles'], 5 if kind == 'sport' else 7)


def truck(load='box'):
    l, back, front = 10.0, -5.0, 5.0
    T, M = [], MATS
    P, X = T.append, T.extend
    # Cab.
    P(rbox((2.30, 1.95, 1.35), (0, 3.95, 1.32), M['Paint'], .14, 4))
    P(rbox((2.24, 1.75, 1.25), (0, 3.86, 2.40), M['Paint'], .20, 4))
    P(rbox((2.02, .07, .80), (0, 4.735, 2.36), M['Glass'], .03, 2, Matrix.Rotation(.05, 3, 'X')))
    X(both((.05, .85, .68), 1.10, 4.10, 2.38, 'Glass', .02))
    P(rbox((2.0, 1.25, .42), (0, 3.55, 3.18), M['Paint'], .16, 4, Matrix.Rotation(-.10, 3, 'X')))
    P(rbox((1.7, .06, .62), (0, 4.93, 1.35), M['Trim'], .03))
    for i in range(5): P(rbox((1.62, .05, .025), (0, 4.96, 1.12 + .11*i), M['Chrome'], .008))
    P(rbox((2.32, .34, .36), (0, 4.82, .62), M['Trim'], .08, 3))
    X(both((.36, .06, .20), .88, 4.95, .98, 'Headlight', .03))
    X(both((.10, .16, .52), 1.10, 4.72, 2.42, 'Trim', .03))
    # Chassis, skirts and mud flaps.
    P(rbox((.95, 9.3, .26), (0, -.2, .78), M['Trim'], .03))
    X(both((.05, 3.6, .55), 1.13, .75, .75, 'Paint', .02))
    X(both((.50, .03, .52), .88, -4.42, .52, 'Trim', .005))
    if load == 'box':
        # Cargo box with frame, ribs and rear doors.
        P(rbox((2.36, 7.65, 2.48), (0, -1.12, 2.22), M['Cargo'], .03))
        for z in (1.01, 3.44): X(both((.05, 7.7, .11), 1.17, -1.12, z, 'Chrome', .015))
        for i in range(9): X(both((.02, .05, 2.3), 1.185, -4.6 + .87*i, 2.22, 'Cargo', .005))
        X(both((.10, .06, 2.5), 1.13, -4.95, 2.22, 'Chrome', .015))
        P(rbox((2.36, .06, .12), (0, -4.95, 3.42), M['Chrome'], .015))
        P(rbox((2.36, .08, .16), (0, -4.95, .98), M['Trim'], .02))
        P(rbox((.025, .03, 2.25), (0, -4.955, 2.2), M['Trim'], .004))
        for x in (.22, .72): X(both((.035, .04, 2.2), x, -4.965, 2.2, 'Chrome', .012))
        for z in (1.35, 2.2, 3.05): X(both((.20, .03, .06), 1.0, -4.965, z, 'Trim', .01))
        X(both((.16, .045, .05), .46, -4.97, 1.75, 'Trim', .01))
        for i in range(8): P(rbox((.26, .02, .06), (-1.015 + .29*i, -4.992, .98), M['Lens' if i % 2 else 'Plate'], .004))
    elif load == 'dump':                                         # An open steel tray full of sand.
        sand, steel_ = mat('Sand', (.46, .35, .20), .95), mat('Tray', (.62, .42, .05), .55, .2)
        P(rbox((2.30, 6.6, .14), (0, -1.50, 1.10), steel_, .02)); X(both((.07, 6.6, 1.05), 1.13, -1.50, 1.62, 'Trim', .02)); [P(rbox((.03, 6.5, .95), (1.175*s, -1.50, 1.62), steel_, .01)) for s in (1, -1)]
        for i in range(8): [P(rbox((.05, .10, 1.05), (1.19*s, -4.6 + .88*i, 1.62), steel_, .015)) for s in (1, -1)]
        P(rbox((2.30, .08, 1.15), (0, -4.80, 1.66), steel_, .02)); P(rbox((2.30, .10, 1.60), (0, 1.84, 1.85), steel_, .02)); P(rbox((2.30, .85, .08), (0, 2.25, 2.66), steel_, .02, 1, Matrix.Rotation(.10, 3, 'X')))
        bm = bmesh.new(); g = [[bm.verts.new((-1.08 + .27*a, -4.72 + .59*b, 1.95 + .42*math.sin(math.pi*a/8)*math.sin(math.pi*b/11) + .05*math.sin(a*2.3 + b*1.7))) for a in range(9)] for b in range(12)]
        for p_, q_ in zip(g, g[1:]):
            for a in range(8): bm.faces.new((p_[a], p_[a+1], q_[a+1], q_[a]))
        P(finish(bm, 'sand', [sand], 60))
    else:                                                        # A tank on saddles, with a ladder and a catwalk.
        tank, band = mat('Tank', (.78, .79, .80), .25, .6), mat('TankBand', (.72, .06, .05), .4)
        ring = lambda y0, y1, r, m, grow=0: [lathe([(y0, 0), (y0, r*.72), (y0 + .16, r), (y1 - .16, r), (y1, r*.72), (y1, 0)], m, 'Y', 28)]
        for o in ring(-4.85, 2.55, 1.02, tank): o.data.transform(Matrix.Translation((0, 0, 2.02)) @ Matrix.Diagonal((1.10, 1, .92, 1))); P(o)
        o = lathe([(-4.70, 1.025), (2.40, 1.025)], band, 'Y', 28); o.data.transform(Matrix.Translation((0, 0, 2.02)) @ Matrix.Diagonal((1.10, 1, .30, 1))); P(o)
        for y in (-4.0, -1.2, 1.6): P(rbox((1.9, .22, .55), (0, y, 1.10), M['Trim'], .03))
        P(rbox((.42, 6.2, .04), (0, -1.2, 2.99), M['Trim'], .01)); [P(lathe([(2.96, .24), (3.10, .24), (3.12, 0)], M['Chrome'], 'Z', 16, (0, y, 0))) for y in (-3.2, -1.2, .8)]
        X(both((.03, .03, 1.7), .22, -4.90, 2.05, 'Chrome', .008)); [P(rbox((.44, .03, .03), (0, -4.90, 1.35 + .28*a), M['Chrome'], .006)) for a in range(6)]
    # Underride bar with lamps.
    P(rbox((2.2, .10, .16), (0, -4.90, .62), M['Trim'], .02))
    X(both((.42, .06, .15), .86, -4.955, .78, 'Lens', .02))
    P(rbox((.46, .02, .115), (0, -4.96, .62), M['Plate'], .008))
    brake = both((.24, .03, .11), .80, -4.99, .78, 'Brake', .01) + both((.10, .03, .05), 1.05, -4.985, 3.42, 'Brake', .01)
    join(brake, 'BrakeLight')
    for s, n in ((1, 'Blinker_R'), (-1, 'Blinker_L')):
        join([rbox((.12, .03, .11), (1.0*s, -4.99, .78), M['Amber'], .01), rbox((.12, .05, .14), (1.08*s, 4.96, 1.0), M['Amber'], .01)], n)
    join(T, 'Body')
    place_wheels(.47, .30, 1.15, (3.75, -2.75, -3.80), 8)



def bus():
    l, M, T = 11.0, MATS, []; P, X = T.append, T.extend
    P(rbox((2.48, 10.9, 2.75), (0, 0, 1.75), M['Paint'], .16, 4))
    X(both((.03, 9.3, .95), 1.235, -.35, 2.25, 'Glass', .01))
    for i in range(7): X(both((.035, .09, .97), 1.236, -4.9 + 1.5*i, 2.25, 'Paint', .005))
    P(rbox((2.2, .06, 1.35), (0, 5.44, 2.05), M['Glass'], .03)); P(rbox((2.0, .06, .85), (0, -5.44, 2.35), M['Glass'], .03))
    X(both((.03, 10.4, .22), 1.236, 0, 1.25, 'Stripe', .005)); P(rbox((1.6, .05, .25), (0, 5.46, 2.92), M['Trim'], .01))
    P(rbox((2.46, .16, .35), (0, 5.42, .52), M['Trim'], .05)); P(rbox((2.46, .16, .35), (0, -5.42, .52), M['Trim'], .05))
    X(both((.4, .06, .18), .92, 5.45, .95, 'Headlight', .03)); X(both((.2, .05, .5), 1.05, -5.45, 1.15, 'Lens', .02))
    P(rbox((1.9, 2.2, .22), (0, -1, 3.2), M['Cargo'], .05)); P(rbox((.46, .02, .12), (0, -5.51, .6), M['Plate'], .006))
    P(rbox((1.3, .03, .5), (0, -5.46, 1.2), M['Trim'], .01)); X(both((.1, .2, .42), 1.3, 5.35, 2.3, 'Trim', .03))
    join(both((.15, .03, .2), 1.05, -5.485, 1.25, 'Brake', .01), 'BrakeLight')
    for s, n in ((1, 'Blinker_R'), (-1, 'Blinker_L')):
        join([rbox((.15, .03, .12), (1.05*s, -5.485, 1.0), M['Amber'], .01), rbox((.14, .05, .12), (1.12*s, 5.46, 1.12), M['Amber'], .01)], n)
    join(T, 'Body'); place_wheels(.48, .28, 1.2, (3.6, -3.0), 8)


def pickup(closed=False):
    """Small cab-over pickup, loaded with sacks and crates under a net."""
    M, T = MATS, []; P, X = T.append, T.extend; R = lambda a: Matrix.Rotation(a, 3, 'X'); front, back = 2.25, -2.25
    sack, wood, tarp = mat('Sack', (.52, .44, .30), .9), mat('Crate', (.30, .17, .08), .85), mat('Tarp', (.05, .16, .34), .7)
    P(rbox((1.62, 1.45, .72), (0, 1.50, .74), M['Paint'], .12, 4)); P(rbox((1.52, 1.18, .82), (0, 1.36, 1.44), M['Paint'], .17, 4))
    P(rbox((1.36, .06, .56), (0, 1.925, 1.42), M['Glass'], .03, 2, R(.14))); X(both((.04, .66, .46), .752, 1.50, 1.45, 'Glass', .02))
    P(rbox((1.05, .05, .16), (0, front - .01, .72), M['Trim'], .02)); X(both((.26, .06, .17), .62, front - .02, .74, 'Headlight', .03))
    P(rbox((1.66, .20, .22), (0, front - .06, .43), M['Trim'], .05, 3)); P(rbox((.42, .02, .11), (0, front + .05, .44), M['Plate'], .006))
    X(both((.13, .06, .20), .86, 1.98, 1.32, 'Trim', .02)); X(both((.02, .012, .66), .815, .80, .80, 'Trim', .002)); X(both((.02, .16, .03), .815, 1.0, .92, 'Trim', .008))
    P(rbox((1.68, 2.95, .09), (0, -.76, .72), M['Paint'], .02)); X(both((.05, 2.95, .36), .815, -.76, .92, 'Paint', .015)); P(rbox((1.68, .05, .36), (0, back + .03, .92), M['Paint'], .015)); P(rbox((1.6, .05, .55), (0, .68, 1.02), M['Trim'], .01))
    X([o for i in range(5) for o in both((.02, .05, .32), .845, -2.0 + .62*i, .92, 'Trim', .006)]); P(rbox((1.0, 4.1, .16), (0, -.1, .48), M['Trim'], .03))
    if not closed:
        X([rbox((.46, .72, .24), (-.52 + .52*i, -.05 - .74*j, .90 + .22*k + .012*((i*7 + j*3 + k) % 3)), sack, .10, 3, Matrix.Rotation(.10*((i + 2*j + k) % 3 - 1), 3, 'Z')) for i in range(3) for j in range(2) for k in range(2 if j == 0 else 3)])
        X([rbox((.66, .56, .42), (-.38 + .76*i, -1.86, .98), wood, .012) for i in range(2)]); P(rbox((.70, .60, .40), (-.36, -1.85, 1.39), wood, .012)); P(rbox((1.50, .80, .05), (0, .0, 1.27), tarp, .02, 2, R(.05)))
    else:
        P(rbox((1.84, 3.05, 1.72), (0, -.74, 1.66), M['Cargo'], .03)); X(both((.03, 3.07, .08), .925, -.74, .84, 'Chrome', .01)); X(both((.03, 3.07, .08), .925, -.74, 2.49, 'Chrome', .01))
        P(rbox((.02, .03, 1.6), (0, back - .012, 1.66), M['Trim'], .004)); X(both((.03, .035, 1.6), .25, back - .018, 1.66, 'Chrome', .01)); X(both((.14, .03, .05), .80, back - .018, 1.2, 'Trim', .008)); X(both((.14, .03, .05), .80, back - .018, 2.1, 'Trim', .008))
        X(sum([both((.012, .8, .8), .928, -.9, 1.75, 'Stripe', .004)], []))
    P(rbox((1.66, .10, .16), (0, back + .02, .52), M['Trim'], .03)); X(both((.14, .04, .26), .72, back - .01, .62, 'Lens', .015)); P(rbox((.42, .02, .11), (0, back - .035, .54), M['Plate'], .006))
    join(T, 'Body'); join(both((.11, .03, .10), .72, back - .035, .67, 'Brake', .008), 'BrakeLight')
    for s, n in ((1, 'Blinker_R'), (-1, 'Blinker_L')): join([rbox((.11, .03, .07), (.72*s, back - .035, .55), M['Amber'], .008), rbox((.10, .04, .08), (.76*s, front, .60), M['Amber'], .01)], n)
    place_wheels(.30, .19, .80, (1.42, -1.25), 6)


def boxvan():
    """The little box lorry that brings everything to every shop."""
    pickup(True)


def taxi():
    car('sedan'); body = bpy.data.objects['Body']; k = CARS['sedan']['cab']; sign = mat('TaxiSign', (.95, .93, .85), .4, 0, 1.2)
    join([body, rbox((.46, .16, .14), (0, -.32, k['z1'] + .065), sign, .03), rbox((.50, .20, .03), (0, -.32, k['z1'] + .005), MATS['Trim'], .01)], 'Body')


def motorbike():
    """Small scooter with a rider."""
    M, T = MATS, []; P, X = T.append, T.extend
    skin, jacket, jeans = mat('Skin', (.42, .26, .17), .7), mat('Jacket', (.10, .13, .20), .8), mat('Jeans', (.08, .11, .19), .85)
    R = lambda a: Matrix.Rotation(a, 3, 'X')
    P(rbox((.30, .95, .26), (0, -.32, .66), M['Paint'], .08, 3)); P(rbox((.27, .72, .11), (0, -.36, .84), M['Trim'], .05, 3))
    P(rbox((.32, .10, .62), (0, .45, .66), M['Paint'], .05, 3, R(.25))); P(rbox((.26, .5, .08), (0, .15, .36), M['Trim'], .03))
    P(rbox((.24, .20, .20), (0, .55, .98), M['Paint'], .06, 3)); P(rbox((.16, .05, .10), (0, .665, .97), M['Headlight'], .02))
    P(rbox((.66, .05, .05), (0, .45, 1.06), M['Trim'], .02)); X(both((.04, .02, .09), .30, .44, 1.17, 'Trim', .01))
    X(both((.04, .04, .5), .08, .62, .52, 'Chrome', .01, None)); P(rbox((.09, .5, .09), (.16, -.62, .38), M['Chrome'], .03))
    P(rbox((.18, .03, .12), (0, -.80, .58), M['Plate'], .005)); P(rbox((.20, .04, .07), (0, -.80, .74), M['Lens'], .01))
    P(rbox((.40, .24, .56), (0, -.28, 1.16), jacket, .09, 3, R(-.12))); P(rbox((.26, .28, .29), (0, -.20, 1.60), M['Paint'], .12, 4)); P(rbox((.20, .06, .12), (0, -.05, 1.60), M['Glass'], .02))
    for s in (1, -1):
        P(rbox((.11, .60, .11), (.25*s, .07, 1.20), jacket, .04, 3, R(-.30))); P(rbox((.08, .10, .08), (.29*s, .40, 1.09), skin, .03))
        P(rbox((.15, .48, .16), (.14*s, -.05, .90), jeans, .06, 3, R(-.10))); P(rbox((.12, .14, .50), (.15*s, .20, .63), jeans, .05, 3)); P(rbox((.10, .25, .08), (.15*s, .25, .40), M['Trim'], .03))
    join(T, 'Body'); join([rbox((.18, .03, .05), (0, -.825, .74), M['Brake'], .008)], 'BrakeLight')
    for s, n in ((1, 'Blinker_R'), (-1, 'Blinker_L')): join([rbox((.05, .04, .05), (.17*s, -.78, .74), M['Amber'], .01), rbox((.05, .04, .05), (.17*s, .62, .92), M['Amber'], .01)], n)
    for y, n in ((.66, 'Wheel_0'), (-.62, 'Wheel_1')): w = wheel(.28, .10, True, 5, n); w.location = (0, y, .28)


def gt(kind='gt'):
    """The player's car: a low, wide coupe with a black roof, light bars and a ducktail."""
    hyper = kind == 'hyper'; c = CARS[kind]; sh, k, M = Shell(c), c['cab'], MATS; back, front = -2.25, 2.25
    R = lambda a, ax='X': Matrix.Rotation(a, 3, ax)
    gloss, rimd, caliper = mat('GlossBlack', (.008, .008, .010), .12, .3), mat('RimDark', (.10, .10, .115), .25, .9), mat('Caliper', (.85, .55, .02), .4)
    drl = mat('DayLight', (.85, .93, 1), .2, 0, 6)
    cab = cabin(k); cab.data.materials[0] = gloss
    parts = [cut_arches(sh.body(), c), cab] + inside(sh, k, True, 0); P, X = parts.append, parts.extend
    side = lambda y, t: sh.at(y, t)
    # Panel gaps, door handles, fuel cap.
    for y in (.70, -.62): X(sh.patch(y - .005, y + .005, .9, 4.9, 'Trim', .003, 1, 14))
    X(sh.patch(1.02, 1.9, 5.45, 5.49, 'Trim', .003, 12, 1)); X(sh.patch(1.015, 1.025, 5.47, 7, 'Trim', .003, 1, 8) if not hyper else [])
    p = side(-.38, 3.9); X(both((.02, .20, .022), p.x + .004, p.y, p.z, 'GlossBlack', .008))
    # Bonnet vents and a dark air outlet behind each front wheel.
    if not hyper: X(sh.patch(1.12, 1.50, 5.85, 6.35, 'Trim', .004, 8, 3)); X([o for i in range(4) for o in sh.patch(1.15 + .09*i, 1.18 + .09*i, 5.87, 6.33, 'GlossBlack', .014, 2, 3)])
    else: X(sh.patch(1.50, 1.86, 5.2, 6.55, 'Trim', .004, 8, 5))
    X(sh.patch(.80, .98, 2.3, 4.2, 'Trim', .005, 4, 6))
    # Deep intake in front of the rear wheels, with a painted blade.
    X(sh.patch(-.96, -.66, 1.7, 3.9, 'Trim', .006, 6, 8)); X(sh.patch(-.84, -.79, 1.8, 3.8, 'Paint', .022, 2, 8))
    # Skirts, splitter, canards.
    X(both((.10, 1.95, .055), .90, .03, .145, 'GlossBlack', .02)); X(both((.03, .22, .09), .955, -.90, .20, 'GlossBlack', .01))
    P(rbox((1.50, .30, .022), (0, front - .17, .118), gloss, .010)); X(both((.018, .20, .05), .74, front - .16, .14, 'GlossBlack', .008))
    # Nose: wide low grille, corner intakes, thin headlights with a daylight line.
    P(rbox((1.02, .10, .155), (0, front - .035, .245), M['Trim'], .03, 3)); X([rbox((.98, .11, .010), (0, front - .032, .20 + .045*i), gloss, .003) for i in range(3)])
    X(both((.27, .14, .17), .665, front - .13, .245, 'Trim', .03, .28)); X(both((.012, .15, .15), .60, front - .10, .245, 'GlossBlack', .004, .28))
    X(sh.patch(front - .55, front - .12, 4.55, 5.30, 'GlossBlack', .004, 12, 6)); X(sh.patch(front - .50, front - .16, 5.02, 5.20, 'DayLight', .010, 12, 2)); X(sh.patch(front - .40, front - .20, 4.68, 4.90, 'Headlight', .010, 6, 3))
    P(rbox((.40, .02, .10), (0, front + .02, .22), M['Plate'], .006))
    # Mirrors on thin arms.
    X(both((.16, .09, .085), .885, .58, .925, 'GlossBlack', .03)); X(both((.12, .03, .012), .80, .58, .895, 'GlossBlack', .004)); X(both((.13, .015, .062), .885, .532, .925, 'Glass', .006))
    # Tail: black panel with a full-width light bar, ducktail, vents, plate, diffuser, twin pipes.
    P(rbox((1.66, .05, .20), (0, back - .002, .70), gloss, .035, 3)); P(rbox((1.56, .03, .030), (0, back - .022, .742), M['Lens'], .010))
    X(both((.30, .03, .055), .62, back - .018, .690, 'Lens', .012))
    bm = bmesh.new(); rows = []
    for i in range(17):
        x = -.86 + 1.72*i/16; e = 1 - (abs(x)/.86)**4; z = .865 + .035*e; y = back + .06*(1 - e)
        rows.append([bm.verts.new(v) for v in ((x, y + .34, z + .015), (x, y + .02, z + .085*e + .02), (x, y - .035, z + .098*e + .02), (x, y - .03, z + .072*e + .005), (x, y + .02, z - .03))])
    for a, b in zip(rows, rows[1:]):
        for i in range(4): bm.faces.new((a[i], a[i+1], b[i+1], b[i]))
        bm.faces.new((a[4], a[0], b[0], b[4]))
    bm.faces.new(rows[0]); bm.faces.new(rows[-1]); P(finish(bm, 'duck', [M['Paint']], 35))
    X(both((.20, .05, .16), .74, back + .012, .47, 'Trim', .02)); X([o for i in range(3) for o in both((.19, .06, .010), .74, back + .004, .43 + .04*i, 'GlossBlack', .003)])
    P(rbox((.46, .02, .115), (0, back - .02, .50), M['Plate'], .008))
    P(rbox((1.50, .24, .22), (0, back + .07, .235), M['Trim'], .05, 3)); X([rbox((.016, .30, .12), (-.45 + .18*i, back + .04, .195), gloss, .004) for i in range(6)])
    for s in (1, -1):
        P(lathe([(-.11, .050), (-.125, .062), (-.11, .068), (.1, .062)], M['Chrome'], 'Y', 22, (.30*s, back - .015, .315))); P(lathe([(-.06, 0), (-.07, .051), (-.10, .051)], M['Trim'], 'Y', 22, (.30*s, back - .015, .315)))
    P(rbox((1.5, 3.4, .1), (0, 0, .17), M['Trim'], .02))
    # Rear window louvres and a shark fin aerial.
    if hyper:
        # Tall wing on swan necks, a fin down the spine, a roof scoop.
        P(rbox((1.84, .34, .030), (0, back + .16, 1.13), gloss, .013, 2, R(-.13))); X(both((.018, .40, .15), .925, back + .16, 1.10, 'Paint', .006))
        X(both((.026, .30, .34), .42, back + .34, 1.02, 'GlossBlack', .008)); P(rbox((.022, 1.15, .20), (0, -1.45, .99), gloss, .008, 1, R(.10)))
        P(rbox((.34, .42, .10), (0, -.30, 1.135), gloss, .035, 3)); P(rbox((.28, .02, .06), (0, -.085, 1.14), M['Trim'], .01))
    else: P(rbox((.03, .12, .045), (0, -.72, 1.185), gloss, .012))
    join(parts, 'Body')
    lights_z = .742
    join([rbox((1.52, .03, .024), (0, back - .034, lights_z), M['Brake'], .008)] + both((.26, .03, .038), .62, back - .032, .690, 'Brake', .010) + [rbox((.30, .03, .016), (0, -1.02, 1.115), M['Brake'], .005)], 'BrakeLight')
    for s, n in ((1, 'Blinker_R'), (-1, 'Blinker_L')): join([rbox((.10, .03, .038), (.74*s, back - .034, .690), M['Amber'], .008), rbox((.08, .04, .03), (.72*s, front - .22, .50), M['Amber'], .008)], n)
    place_wheels(c['wheel'], c['wheelw'], .965, c['axles'], 10, 'RimDark', .5)
    for y in c['axles']:
        join(both((.07, .15, .20), .82, y - .17, .40, 'Caliper', .02), 'Caliper')


def hachi():
    """Mid-eighties hatchback coupe: square nose, pop-up lamps, white over black."""
    M, c = MATS, CARS['hachi']
    mat('Black', (.010, .010, .012), .28, .2); mat('RimDark', (.10, .10, .115), .3, .9)
    sh, k, front, back = Shell(c), c['cab'], 2.1, -2.1
    body = cut_arches(sh.body(), c)
    # The lower half is black: cut the body along one level line and colour what is under it.
    body.data.materials.append(M['Black'])
    bm = bmesh.new(); bm.from_mesh(body.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, .50), plane_no=(0, 0, 1))
    for f in bm.faces:
        if f.material_index == 0 and f.calc_center_median().z < .50: f.material_index = 2
    bm.to_mesh(body.data); bm.free()
    parts = [body, cabin(k)] + inside(sh, k, True, 1)
    P, X = parts.append, parts.extend
    for y in (.70, -.52): X(sh.patch(y - .006, y + .006, .9, 4.9, 'Trim', .003, 1, 14))
    X(sh.patch(.95, 1.98, 5.42, 5.46, 'Trim', .003, 10, 1))
    p = sh.at(-.36, 4.0); X(both((.03, .15, .03), p.x + .004, p.y, p.z - .02, 'Black', .01))
    X(both((.03, 1.96, .035), .815, .02, .515, 'Black', .01))                          # Rubbing strip on the colour line.
    X(both((.05, 1.75, .07), .79, .02, .19, 'Black', .02))
    X(both((.15, .10, .10), .80, .50, .93, 'Black', .03)); X(both((.12, .02, .07), .80, .445, .93, 'Glass', .008))
    # Nose: slim grille, thick black bumper with orange lamps, lip, raised pop-up lamps.
    P(rbox((1.44, .05, .075), (0, front - .012, .575), M['Trim'], .012)); P(rbox((1.36, .06, .010), (0, front - .008, .575), M['Chrome'], .003))
    P(rbox((1.56, .20, .17), (0, front - .03, .425), M['Black'], .045, 3)); P(rbox((.95, .05, .09), (0, front + .03, .285), M['Trim'], .02))
    P(rbox((1.50, .22, .05), (0, front - .06, .195), M['Black'], .02)); X(both((.26, .03, .055), .55, front + .068, .435, 'Amber lens', .012))
    X(both((.13, .03, .07), .60, front + .012, .285, 'Headlight', .02)); P(rbox((.42, .02, .11), (0, front + .078, .405), M['Plate'], .006))
    X(both((.34, .24, .16), .545, front - .33, .825, 'Paint', .025)); X(both((.31, .03, .135), .545, front - .205, .825, 'Trim', .015))
    X(both((.25, .03, .095), .545, front - .192, .825, 'Headlight', .015)); X(both((.38, .30, .012), .545, front - .32, .748, 'Trim', .004))
    # Tail: long lamps with a black panel between, ducktail, black bumper, one fat pipe.
    P(rbox((1.48, .04, .19), (0, back - .004, .66), M['Trim'], .02)); X(both((.42, .035, .135), .50, back - .018, .66, 'Lens', .015))
    X(both((.07, .035, .135), .275, back - .020, .66, 'Reverse lens', .01)); P(rbox((.44, .02, .11), (0, back - .026, .66), M['Plate'], .006))
    P(rbox((1.52, .22, .19), (0, back + .02, .43), M['Black'], .05, 3)); P(rbox((1.30, .20, .035), (0, back + .09, .895), M['Black'], .014, 2, Matrix.Rotation(-.20, 3, 'X')))
    P(lathe([(-.05, .046), (-.062, .056), (.12, .056)], M['Chrome'], 'Y', 20, (.48, back - .04, .27))); P(lathe([(-.02, 0), (-.03, .047), (-.045, .047)], M['Trim'], 'Y', 20, (.48, back - .04, .27)))
    P(rbox((.012, .30, .016), (.04, -1.42, 1.052), M['Trim'], .003, 1, Matrix.Rotation(.45, 3, 'X')))              # Rear wiper.
    P(rbox((1.3, 3.3, .1), (0, 0, .20), M['Trim'], .02))
    join(parts, 'Body')
    join(both((.34, .03, .10), .50, back - .034, .66, 'Brake', .010) + [rbox((.26, .03, .022), (0, -1.02, 1.215), M['Brake'], .006)], 'BrakeLight')
    for s, n in ((1, 'Blinker_R'), (-1, 'Blinker_L')):
        join([rbox((.075, .03, .115), (.685*s, back - .036, .66), M['Amber'], .008), rbox((.24, .03, .045), (.55*s, front + .076, .435), M['Amber'], .008)], n)
    place_wheels(c['wheel'], c['wheelw'], .80, c['axles'], 8, 'RimDark', .85)


BUILDERS = {'hachi': hachi, 'pickup': pickup, 'gt': gt, 'hyper': lambda: gt('hyper'), 'truck': truck, 'dumptruck': lambda: truck('dump'), 'tanker': lambda: truck('tank'), 'boxvan': boxvan, 'taxi': taxi, 'bus': bus, 'motorbike': motorbike}
for kind in sys.argv[sys.argv.index('--') + 1:]:
    clear()
    materials()
    BUILDERS[kind]() if kind in BUILDERS else car(kind)
    save(kind)
