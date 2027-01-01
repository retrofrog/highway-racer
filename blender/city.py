"""Builds the real surroundings of the route:  blender -b --factory-startup -P blender/city.py -- <map id>
Input: blender/osm/<map>_city.json (OpenStreetMap, ODbL). Output: models/city_<map>.glb with one mesh per 40 m of road
(C000, C001, ...), measured from the start of that piece, and data/<map>/places.json with signs to show.
Footprints, streets, rivers and rails are real. Heights, roofs and colours are not in the map, so they are guessed
from the size of each building."""
import os, sys, json, math, collections
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import *
import numpy as np
import route as R

clear()
rnd = np.random.default_rng(5)
osm = json.load(open(os.path.join(ROOT, "blender", "osm", R.MAP + "_city.json"), encoding="utf8"))
REACH, WALK = 120.0, 2.3                      # How far to look, and the width of a pavement.
MALLS = ("Royal Plaza", "City of Tomorrow", "Darmo Trade Center", "Trans Icon Mall", "DBL Arena") + tuple(p["n"] for p in osm["places"] if p["k"] == "mall")
MATS_USED = ['Shop', 'Upper', 'House', 'MetalWall', 'GlassWall', 'RoofTile', 'RoofMetal', 'RoofFlat', 'Street', 'Paving',
             'Water', 'Steel', 'Concrete', 'White', 'Red', 'Dark', 'Dome', 'Glow']
for m in MATS_USED: mat(m, (.8, .8, .8))
SLOT = {m: i for i, m in enumerate(MATS_USED)}

# ---- Real position -> (distance along the route, metres to the right of it)
P, S = R.line, np.arange(len(R.line))*1.0
T = np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True); WAY = np.radians(R.way)


def to_road(ll, metres=False):
    q = np.asarray(ll) if metres else np.array([R.to_m(a, b) for a, b in ll]); s, x = np.empty(len(q)), np.empty(len(q))
    for i in range(0, len(q), 200):
        d = q[i:i+200, None] - P[None]
        j = (d**2).sum(2).argmin(1); v = d[np.arange(len(j)), j]
        s[i:i+200] = S[j] + (v*T[j]).sum(1); x[i:i+200] = v[:, 0]*T[j][:, 1] - v[:, 1]*T[j][:, 0]
    return s, x


# The road is the real one, so everything keeps its own place. Each piece of 40 m is stored as seen from its start:
# x to the right, y ahead.
def local(c, pts):
    i = min(c*40, len(P) - 1); a = WAY[i]; return (np.asarray(pts) - P[i])@np.array([[math.cos(a), math.sin(a)], [-math.sin(a), math.cos(a)]])


DRIVEN, HEADED = R.driven, R.headed                         # The road as the game draws it. In sharp corners it cuts a little less.


def turned(a): return np.array([[math.cos(a), math.sin(a)], [-math.sin(a), math.cos(a)]])


def frame(c, s):
    """Position and direction of the road at s, seen from the start of piece c. (right, forward)"""
    s = min(max(s, 0), len(DRIVEN) - 1.001); i = int(s); f = s - i; c0 = min(c*40, len(DRIVEN) - 1); a0 = HEADED[c0]
    return (DRIVEN[i] + (DRIVEN[i + 1] - DRIVEN[i])*f - DRIVEN[c0])@turned(a0), HEADED[i] + (HEADED[i + 1] - HEADED[i])*f - a0


def on_drawn_road(c, q):
    """How a footprint (seen from the start of piece c) must move to be off the road that the game draws."""
    c0 = min(c*40, len(DRIVEN) - 1); lo, hi = max(0, c0 - 240), min(len(DRIVEN), c0 + 280); D = (DRIVEN[lo:hi] - DRIVEN[c0])@turned(HEADED[c0]); h = HEADED[lo:hi] - HEADED[c0]
    e = np.roll(q, -1, 0); pts = np.concatenate([a + (z - a)*np.linspace(0, 1, max(2, int(np.linalg.norm(z - a)/2) + 1))[:, None] for a, z in zip(q, e)])
    v = pts[:, None] - D[None]; j = (v**2).sum(2).argmin(1); v = v[np.arange(len(j)), j]; x = v[:, 0]*np.cos(h[j]) - v[:, 1]*np.sin(h[j]); worst = np.zeros(2); deepest = 0
    for k, x_ in zip(j, x):
        s_ = min(max(lo + k, 0), end - 1); l = lines(s_); walk = WALK if R.town[min(int(s_//40), R.n - 1)] else .5; a, b = l[0] - walk, l[5] + walk
        if a < x_ < b and np.hypot(*v[0]) < 1e9:
            deep = a - x_ if x_ < (a + b)/2 else b - x_
            if abs(deep) > deepest: deepest = abs(deep); worst = np.array([math.cos(h[k]), -math.sin(h[k])])*(deep + .2*np.sign(deep))
    return worst


LINES = np.r_[R.at_line, R.at_line[:1]]                     # Outer edge, our lanes, oncoming lanes, outer edge.


def lines(s):
    u = np.clip(s/40, 0, R.n - 1e-6); i = int(u); return LINES[i] + (LINES[i + 1] - LINES[i])*(u - i)


def rise(chunk, s):
    """Height of the road at s, seen from the start of a chunk."""
    return R.height(s) - R.height(chunk*40.0)


def spot(chunk, s, x):
    p, a = frame(chunk, s)
    return p + x*np.array([math.cos(a), -math.sin(a)])


class Mesh:
    def __init__(self): self.v, self.f, self.m, self.uv, self.c, self.lift, self.deep = [], [], [], [], [], 0.0, False

    def on(self, c, s, deep=True):
        """What follows stands at the height of the road at s. `deep`: walls go into the ground, for slopes."""
        self.lift, self.deep = rise(c, s), deep; return self

    def face(self, pts, m, uv=None, color=(1, 1, 1)):
        i = len(self.v); self.v += [(float(p[0]), float(p[1]), float(p[2]) + self.lift - (5 if self.deep and p[2] <= .01 else 0)) for p in pts]
        self.f.append(tuple(range(i, i + len(pts)))); self.m.append(SLOT[m]); self.c.append(color)
        self.uv.append(uv or [(p[0]/4, p[1]/4) for p in pts])

    def box(self, c, ax, size, z0, z1, m, color=(1, 1, 1)):
        ax = np.array(ax)/np.linalg.norm(ax); ay = np.array([-ax[1], ax[0]]); c = np.array(c)
        q = [c + ax*size[0]/2*i + ay*size[1]/2*j for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        for i in range(4):
            a, b = q[i], q[(i+1) % 4]; w = np.linalg.norm(b - a)
            self.face([(*a, z0), (*b, z0), (*b, z1), (*a, z1)], m, [(0, z0/4), (w/4, z0/4), (w/4, z1/4), (0, z1/4)], color)
        self.face([(*p, z1) for p in q], m, None, color)
        if z0 > 1: self.face([(*p, z0) for p in q[::-1]], m, None, color)

    def cylinder(self, c, r0, r1, z0, z1, m, n=12, color=(1, 1, 1)):
        for i in range(n):
            a, b = 2*math.pi*i/n, 2*math.pi*(i+1)/n
            q = [(c[0] + r*math.cos(t), c[1] + r*math.sin(t), z) for r, t, z in ((r0, a, z0), (r0, b, z0), (r1, b, z1), (r1, a, z1))]
            self.face(q if r1 > .01 else q[:3], m, None, color)


chunks = collections.defaultdict(Mesh)
rt3 = lambda v: np.array([v[0]*.12, v[1]*.12, 0])
WALLS = [(.93, .90, .82), (.90, .86, .76), (.80, .86, .84), (.93, .82, .70), (.86, .78, .78), (.78, .84, .90), (.95, .94, .90), (.88, .90, .74), (.72, .78, .72)]
TILES = [(.62, .30, .20), (.55, .27, .19), (.68, .36, .24), (.45, .30, .26), (.40, .40, .42)]
METALS = [(.70, .74, .78), (.55, .66, .74), (.76, .74, .70), (.50, .62, .56), (.72, .58, .50)]


def rectangle(q):
    """Smallest box around a footprint: centre, long axis, half sizes."""
    best = None
    for i in range(len(q)):
        e = q[(i+1) % len(q)] - q[i]; L = np.linalg.norm(e)
        if L < .3: continue
        u = e/L; w = np.array([-u[1], u[0]]); a, b = q@u, q@w
        area = np.ptp(a)*np.ptp(b)
        if best is None or area < best[0]:
            best = (area, u*(a.max() + a.min())/2 + w*(b.max() + b.min())/2, u, w, np.ptp(a)/2, np.ptp(b)/2)
    area, c, u, w, hu, hw = best
    return (area, c, u, w, hu, hw) if hu >= hw else (area, c, w, -u, hw, hu)


def building(M, q, kind, name, known=0):
    e = np.roll(q, -1, 0); area = .5*(q[:, 0]*e[:, 1] - e[:, 0]*q[:, 1]).sum()
    if area < 0: q = q[::-1]; area = -area
    n = len(q); box = rectangle(q); neat = area/box[0] > .8
    shade = rnd.uniform(.86, 1.06); pick = lambda c: tuple(min(1, v*shade) for v in c[rnd.integers(len(c))])
    if kind == "mall": wall, floors = "GlassWall", known or 6; h = 4.2*floors + 2; color = pick([(.85, .9, .95), (.95, .92, .85), (.75, .85, .95)])
    elif kind == "office": wall, floors = "Upper", known; h = 3.4*floors + .4; color = pick(WALLS)
    elif kind == 'shed': wall, floors, h = 'MetalWall', 1, float(rnd.uniform(6.5, 10)); color = pick(METALS)
    elif kind == 'shop':
        floors = known or int(rnd.choice([1, 2, 3], p=[.25, .5, .25])); wall, h = 'Upper', 3.8 + 3.3*(floors - 1); color = pick(WALLS)
    else: floors = known or int(rnd.choice([1, 2], p=[.72, .28])); wall, h = 'House', 3.1*floors; color = pick(WALLS)
    ground = {'shop': 3.8}.get(kind, 0)
    if kind == 'shed' and area > 5000: h += 3
    for i in range(n):
        a, b = q[i], q[(i+1) % n]; L = float(np.linalg.norm(b - a))
        if L < .05: continue
        if ground:
            k = max(1, round(L/4))
            M.face([(*a, 0), (*b, 0), (*b, ground), (*a, ground)], 'Shop', [(0, 0), (k, 0), (k, 1), (0, 1)], color)
        if h > ground:
            cell, tall = {'Upper': (4, 3.3), 'House': (4.5, 3.1), 'MetalWall': (6, h), 'GlassWall': (6, 4.2)}[wall]
            k, r = max(1, round(L/cell)), max(1, round((h - ground)/tall))
            M.face([(*a, ground), (*b, ground), (*b, h), (*a, h)], wall, [(0, 0), (k, 0), (k, r), (0, r)], color)
    if neat and kind in ('house', 'shed'):
        _, c, u, w, hu, hw = box
        over = .6 if kind == 'house' else .3; hu += over; hw += over
        rise = hw*(.55 if kind == 'house' else .22); r = 'RoofTile' if kind == 'house' else 'RoofMetal'; tint = pick(TILES if kind == 'house' else METALS)
        hip = min(hu*.9, hw*.9) if kind == 'house' and rnd.random() < .6 else 0
        A, B, C, D = [c + u*hu*i + w*hw*j for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        E, F = c - u*(hu - hip), c + u*(hu - hip); z, t = h - .1, h + rise; s = math.hypot(hw, rise)
        uv = lambda L: [(0, 0), (L/2, 0), (L/2 - hip/2, s/2), (hip/2, s/2)]
        M.face([(*A, z), (*B, z), (*F, t), (*E, t)], r, uv(2*hu), tint); M.face([(*C, z), (*D, z), (*E, t), (*F, t)], r, uv(2*hu), tint)
        ends = r if hip else wall
        M.face([(*B, z), (*C, z), (*F, t)], ends, [(0, 0), (hw, 0), (hw/2, s/2)] if hip else [(0, .05), (.2, .05), (.1, .1)], tint if hip else color)
        M.face([(*D, z), (*A, z), (*E, t)], ends, [(0, 0), (hw, 0), (hw/2, s/2)] if hip else [(0, .05), (.2, .05), (.1, .1)], tint if hip else color)
    else:
        for i in range(n):       # Parapet.
            a, b = q[i], q[(i+1) % n]
            M.face([(*a, h), (*b, h), (*b, h + .7), (*a, h + .7)], 'Concrete', None, color)
            M.face([(*b, h), (*a, h), (*a, h + .7), (*b, h + .7)], 'Concrete', None, color)
        M.face([(*p, h + .05) for p in q], 'RoofFlat')
        if kind == 'shop' and rnd.random() < .45:       # The orange or blue water tank on many roofs.
            M.cylinder(box[1], .6, .6, h + .05, h + 1.7, 'Concrete', 8, [(.95, .45, .12), (.15, .35, .75)][rnd.integers(2)])


def inside(pt, poly):
    x, y = pt; c = False
    for i in range(len(poly)):
        (a, b), (d, e) = poly[i], poly[i-1]
        if (b > y) != (e > y) and x < (d - a)*(y - b)/(e - b) + a: c = not c
    return c


end = R.n*40.0
industry = [np.array([R.to_m(a, b) for a, b in e['p']]) for e in osm['industrial']]
def into_road(q):
    """How far a footprint (real metres) reaches into the road and its pavement, and on which side it stands."""
    e = np.roll(q, -1, 0); pts = np.concatenate([a + (z - a)*np.linspace(0, 1, max(2, int(np.linalg.norm(z - a)/2) + 1))[:, None] for a, z in zip(q, e)])
    s, x = to_road(pts, True); deep = 0.0
    for s_, x_ in zip(s, x):
        if not 0 <= s_ <= end: continue
        l = lines(s_); walk = WALK if R.town[min(int(s_//40), R.n - 1)] else .5; lo, hi = l[0] - walk, l[5] + walk
        if lo < x_ < hi: v = lo - x_ if x_ < (lo + hi)/2 else hi - x_; deep = v if abs(v) > abs(deep) else deep
    return deep


MARK = R.INFO.get("landmark", {}); mark = None
if MARK.get("model"):
    i = min(int(R.LAND["at"]), len(P) - 1); mark = P[i] + R.LAND["x"]*np.array([T[i][1], -T[i][0]]) + R.LAND["ahead"]*T[i]
    print("CITY landmark %s: %.0f m from the nearest road" % (MARK["name"], np.hypot(*(P - mark).T).min()))


def at_landmark(c, p, more=0):
    """True if a point, seen from the start of chunk c, lies on the grounds of the landmark."""
    if mark is None: return False
    a = WAY[min(c*40, len(P) - 1)]; p = P[min(c*40, len(P) - 1)] + np.asarray(p)[:2]@np.array([[math.cos(a), -math.sin(a)], [math.sin(a), math.cos(a)]])
    return math.hypot(*(p - mark)) < MARK["room"] + more


count = collections.Counter(); kinds = collections.Counter(); moved = []
for b in osm['buildings']:
    ll = np.array(b['p'][:-1]); s, x = to_road([ll.mean(0)]); s, x = float(s[0]), float(x[0])
    if not 0 <= s < end or abs(x) > REACH + 30: continue
    c = min(int(s//40), R.n - 1); m = np.array([R.to_m(*p) for p in ll]); mid = m.mean(0); k_ = int(np.clip(s, 0, len(T) - 1)); right_ = np.array([T[k_][1], -T[k_][0]])
    if np.abs(m - mid).max() > 130: count['dropped'] += 1; continue
    l = lines(s); side = 1 if x > (l[0] + l[5])/2 else -1; push = 0.0
    for _ in range(4):                     # Drawn a little over the road: one step back. Much too far over it: not built.
        deep = into_road(m)
        if not deep: break
        push += deep; m = m + right_*(deep + .2*np.sign(deep))
    if deep or abs(push) > 18: count['dropped'] += 1; continue
    moved.append(abs(push)); q = local(c, m); rel = m - mid; dist_ = np.abs(to_road(m, True)[1]).min()
    for _ in range(6):
        step = on_drawn_road(c, q)
        if not step.any(): break
        q = q + step
    if step.any(): count['dropped'] += 1; continue
    if at_landmark(c, q.mean(0), 9): count["landmark"] += 1; continue
    e = np.roll(rel, -1, 0); area = abs(.5*(rel[:, 0]*e[:, 1] - e[:, 0]*rel[:, 1]).sum())
    if area < 9: count['tiny'] += 1; continue
    near = dist_ < (l[5] if side > 0 else -l[0]) + 16
    known = int(b["l"]) if (b["l"] or "").isdigit() else 0
    floors = known or {"Royal Plaza": 6, "City of Tomorrow": 9, "DBL Arena": 4, "Jatim Expo": 3}.get(b["n"], 0)
    if b["n"] in MALLS or floors >= 7: kind = "mall"
    elif floors >= 4: kind = "office"
    elif area > 650 or (area > 260 and any(inside(mid, i) for i in industry)): kind = 'shed'
    elif near and area > 35 or area > 330: kind = 'shop'
    else: kind = 'house'
    building(chunks[c].on(c, s), q, kind, b["n"], floors); kinds[kind] += 1; count[c] += 1


def ribbon(ll, width, m, z, cross=False):
    """A flat strip along a real line, where it really is. Leaves out the part under our road."""
    v = np.array([R.to_m(a, b) for a, b in ll]); d = np.r_[0, np.cumsum(np.hypot(*np.diff(v, axis=0).T))]
    if d[-1] < 3: return
    k = np.unique(np.r_[np.arange(0, d[-1], 5), d[-1]]); v = np.c_[np.interp(k, d, v[:, 0]), np.interp(k, d, v[:, 1])]; s, x = to_road(v, True)
    for i in range(len(k) - 1):
        sm, mx = (s[i] + s[i+1])/2, (x[i] + x[i+1])/2
        if not 0 < sm < end or abs(s[i+1] - s[i]) > 30 or abs(mx) > REACH: continue
        l = lines(sm)
        if l[0] + .2 < mx < l[5] - .2: continue
        c = min(int(sm//40), R.n - 1); p, q = local(c, v[i:i+2]); L = np.linalg.norm(q - p)
        if L < .5 or at_landmark(c, (p + q)/2, 3): continue
        e = (q - p)/L; w = np.array([e[1], -e[0]])*width/2; p, q = p - e*.6, q + e*.6
        za, zb = z + rise(c, min(max(s[i], 0), end - 1)), z + rise(c, min(max(s[i+1], 0), end - 1)); chunks[c].lift, chunks[c].deep = 0.0, False
        chunks[c].face([(*(p + w), za), (*(q + w), zb), (*(q - w), zb), (*(p - w), za)][::-1], m, [(1, 0), (1, L/4), (0, L/4), (0, 0)][::-1])


widths = {'service': 3.4, 'living_street': 3.6, 'residential': 5, 'unclassified': 5.5, 'tertiary': 7, 'secondary': 8, 'primary': 9, 'trunk': 9}
for r in osm['roads']:
    if r['k'] in widths and not r['b']: ribbon(r['p'], widths[r['k']], 'Street', -.05 + .002*(hash(r['k']) % 7) if False else -.045)
for w in osm['water']: ribbon(w['p'], {'river': 9, 'canal': 6}.get(w['k'], 3), 'Water', -.075)
for r in osm['rail']:
    ribbon(r['p'], 3.2, 'Concrete', -.03); ribbon(r['p'], .12, 'Steel', .02)


def crossings(ll):
    s, x = to_road(ll)
    for i in range(len(s) - 1):
        if x[i]*x[i+1] < 0 and abs(s[i+1] - s[i]) < 200:
            f = x[i]/(x[i] - x[i+1]); yield s[i] + f*(s[i+1] - s[i]), math.atan2(x[i+1] - x[i], s[i+1] - s[i])


# Bridges over rivers get concrete railings, and toll roads that pass overhead get a deck on piers.
used = []
for w in osm['water']:
    for s, a in crossings(w['p']):
        if any(abs(s - u) < 60 for u in used) or not 30 < s < end - 30: continue
        used.append(s); c = int(s//40); at, h = frame(c, s); ax = (math.sin(h), math.cos(h)); rt = np.array([math.cos(h), -math.sin(h)])
        chunks[c].on(c, s)
        for x in (lines(s)[0] - .5, lines(s)[5] + .5): chunks[c].box(at + rt*x, ax, (18, .3), 0, 1.0, 'Concrete'); chunks[c].box(at + rt*x, ax, (18, .12), 1.0, 1.25, 'White', (.95, .85, .2))
print('CITY river bridges at', [round(u) for u in used])
decks = []
for r in osm['roads']:
    if r['b'] and r['k'] in ('motorway', 'motorway_link', 'trunk', 'primary'):
        for s, a in crossings(r['p']):
            if abs(math.sin(a)) < .45 or any(abs(s - u) < 25 for u, _ in decks) or not 60 < s < end - 60: continue
            decks.append((s, r['n'])); c = int(s//40); at, h = frame(c, s)
            d = np.array([math.sin(h + a), math.cos(h + a)]); M = chunks[c].on(c, s); n = np.array([d[1], -d[0]])
            M.box(at + np.array([math.cos(h), -math.sin(h)])*6, d, (180, 11), 6.6, 7.9, 'Concrete')
            for e in (1, -1): M.box(at + np.array([math.cos(h), -math.sin(h)])*6 + n*5.4*e, d, (180, .3), 7.9, 8.8, 'Concrete')
            rt = np.array([math.cos(h), -math.sin(h)])
            for x in (lines(s)[0] - 3.5, lines(s)[5] + 3.5, lines(s)[5] + 25, lines(s)[0] - 25): M.box(at + rt*x, d, (1.1, 5), 0, 6.6, 'Concrete')
print('CITY overpasses', [(round(s), n) for s, n in decks])

# Suramadu: two concrete portals that lean inwards, 110 m above the road, with fans of red cables and railings over the sea.
if R.sea[1] > R.sea[0]:
    centre = (R.sea[0] + R.sea[1])/2; GREY = (.80, .76, .70)
    MID, HALF = float(lines(centre)[[0, 5]].mean()), float(lines(centre)[5] - lines(centre)[0])/2 + .8
    for t in (centre - 217, centre + 217):
        c = int(t//40); at, h = frame(c, t); fw, rt = np.array([math.sin(h), math.cos(h)]), np.array([math.cos(h), -math.sin(h)]); M = chunks[c].on(c, t); M.deep = False
        leg = lambda z: HALF + 2.2 - (HALF + 2.2)*.30*min(1, max(0, z)/106)                 # Half the distance between the legs.
        def beam(z0, z1, half, thick): M.box(at + rt*MID, rt, (half*2, thick), z0, z1, "Concrete", GREY)
        for s in (1, -1):
            for i in range(20):                      # Each leg in slices, thinner towards the top.
                z0, z1 = -34 + i*7.2, -34 + (i + 1)*7.2; a, b = 5.6 - 2.3*(z0 + 34)/144, 4.6 - 1.4*(z0 + 34)/144
                q0, q1 = at + rt*(MID + s*leg(z0)), at + rt*(MID + s*leg(z1)); P0 = [q0 + fw*a/2*i_ + rt*b/2*j_ for i_, j_ in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; P1 = [q1 + fw*a/2*i_ + rt*b/2*j_ for i_, j_ in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
                for k in range(4): M.face([(*P0[k], z0), (*P0[(k+1) % 4], z0), (*P1[(k+1) % 4], z1), (*P1[k], z1)], "Concrete", None, GREY)
        beam(47, 53, leg(50), 3.6); beam(100, 107, leg(103) + 2, 4.2); beam(-9, -4, leg(0) + 1, 5.0)
        M.box(at + rt*MID, rt, (1.6, 1.6), 107, 111, "Red")
        for s in (1, -1):
            for i in range(1, 13):
                for way in (1, -1):
                    far = t + way*(8 + i*15.6); cc = int(t//40); end_, _ = frame(cc, far) if far >= cc*40 else (at + fw*(far - t), h); end_ = end_ + rt*(MID + s*HALF); z = 56 + i*3.7
                    a, b = np.array([*(at + rt*(MID + s*(leg(z) - .8))), z]), np.array([*end_, .9 + R.height(far) - R.height(t)]); w = np.array([0, 0, .17]); v = rt3(rt)*1.2
                    M.face([a - w, b - w, b + w, a + w], "Red", None, (1, .55, .5)); M.face([a + v, b + v, b - v, a - v], "Red", None, (1, .55, .5))

# Ground beside the road is paved where the town is dense.
for c in range(R.n):
    if count[c] >= 3:
        for side_ in (0, 5):
            for i in range(4):
                a, b = c*40 + i*10, c*40 + i*10 + 10 - 1e-3; sg = -1 if side_ == 0 else 1; xa, xb = lines(a)[side_] + sg*2.0, lines(b)[side_] + sg*2.0
                wide = [min(9, R.room[int(u/10 + .5)][int(side_ > 0)] - .2 - abs(x)) for u, x in ((a, xa), (b, xb))]      # Not onto the road behind a corner.
                if min(wide) < .3: continue
                f = [(*spot(c, u, x), rise(c, u) - .035) for u, x in ((a, xa), (b, xb), (b, xb + sg*wide[1]), (a, xa + sg*wide[0]))]; f = f if side_ == 0 else f[::-1]; chunks[c].lift, chunks[c].deep = 0.0, False
                chunks[c].face(f, 'Paving')


# ---- Real places. Company names and logos are replaced by general words.
def station(M, at, ax, out):
    side = np.array(out); M.box(at, ax, (16, 9), 4.8, 5.6, 'Red'); M.box(at, ax, (16.1, 9.1), 5.0, 5.25, 'White')
    for i in (-5, 5): M.box(at + np.array(ax)*i, ax, (.5, .5), 0, 4.8, 'White')
    for i in (-5, 0, 5):
        M.box(at + np.array(ax)*i + side*1.6, ax, (1.0, .6), .1, 1.7, 'Red'); M.box(at + np.array(ax)*i - side*1.6, ax, (1.0, .6), .1, 1.7, 'White')
    M.box(at, ax, (15, 8), 4.72, 4.8, 'Glow')


def mosque(M, at, ax):
    M.box(at, ax, (14, 14), 0, 5.5, 'White', (.93, .95, .90)); M.box(at, ax, (6.5, 6.5), 5.5, 7, 'White', (.93, .95, .90))
    pr = [(3.1, 7), (3.3, 8), (2.9, 9.3), (1.8, 10.4), (.5, 11.1), (0, 12)]
    for (r0, z0), (r1, z1) in zip(pr, pr[1:]): M.cylinder(at, r0, max(r1, .005), z0, z1, 'Dome', 14)
    m = at + np.array(ax)*9; M.cylinder(m, 1.0, .8, 0, 17, 'White', 10); M.cylinder(m, 1.4, 1.4, 14, 14.6, 'White', 10); M.cylinder(m, .9, .005, 17, 20, 'Dome', 10)


LABEL = {'fuel': 'SPBU', 'convenience': 'MINIMARKET', 'fast_food': 'RESTO', 'restaurant': 'WARUNG MAKAN', 'cafe': 'KOPI', 'hotel': 'HOTEL',
         'hardware': 'TOKO BANGUNAN', 'works': 'PABRIK', 'textile': 'PABRIK TEKSTIL', 'warehouse': 'PERGUDANGAN', 'atm': 'ATM', 'police': 'POS POLISI'}
PUBLIC = ("place_of_worship", "school", "police", "mall", "hospital", "university", "stadium", "park", "conference_centre", "kindergarten")
LABEL.update({"bank": "BANK", "financial": "GADAI", "car": "DEALER MOBIL", "clinic": "KLINIK", "supermarket": "SWALAYAN", "doityourself": "TOKO ALAT", "beverages": "ES DAN MINUMAN"})
places = []
for p in osm['places']:
    s, x = to_road([p['at']]); s, x = float(s[0]), float(x[0])
    if not 40 < s < end - 40: continue
    l = lines(s); side = 1 if x > (l[0] + l[5])/2 else -1
    c = int(s//40); at, h = frame(c, s); fw, rt = np.array([math.sin(h), math.cos(h)]), np.array([math.cos(h), -math.sin(h)])
    if p['k'] == 'fuel' and not at_landmark(c, at + rt*(l[5] + 12), 25): station(chunks[c].on(c, s), at + rt*(l[0] - 9 if side < 0 else l[5] + 9), fw, rt)
    if p['k'] == 'place_of_worship' and not at_landmark(c, at + rt*x, 25): mosque(chunks[c].on(c, s), at + rt*(min(x, l[0] - 11) if side < 0 else max(x, l[5] + 11)), fw)
    # Public places and landmarks keep their names. Shop, fuel, food, bank and car brands become general words.
    text = p["n"].upper() if p["k"] in PUBLIC else LABEL.get(p["k"], "")
    if len(text) > 26: text = text[:26].rsplit(" ", 1)[0]
    if text and not any(abs(q['at'] - s) < 25 and q['side'] == side for q in places): places.append({'at': round(s, 1), 'side': side, 'text': text})
# Street names where side roads meet ours.
seen = set()
for r in osm['roads']:
    if r['n'] and r['k'] in ('residential', 'tertiary', 'secondary', 'living_street', 'unclassified') and r['n'] not in seen:
        s, x = to_road(r['p']); i = int(np.abs(x + 6*0).argmin())
        if abs(x[i]) < 16 and 60 < s[i] < end - 60 and not any(abs(q['at'] - s[i]) < 45 and q['side'] < 0 for q in places) and x.mean() < 0:
            seen.add(r['n']); places.append({'at': round(float(s[i]), 1), 'side': -1, 'text': r['n'].replace('Jalan', 'Jl.').replace('Gang', 'Gg.'), 'street': True})
json.dump(places, open(os.path.join(ROOT, 'data', R.MAP, 'places.json'), 'w', encoding='utf8'), ensure_ascii=False, indent=0)
json.dump([count[c] for c in range(R.n)], open(os.path.join(ROOT, "data", R.MAP, "density.json"), "w"))

for c, M in sorted(chunks.items()):
    if c >= R.n or not M.f: continue
    me = bpy.data.meshes.new('C%03d' % c); me.from_pydata(M.v, [], M.f); me.uv_layers.new(name='UVMap'); me.color_attributes.new('Col', 'BYTE_COLOR', 'CORNER')
    for m in MATS_USED: me.materials.append(MATS[m])
    me.polygons.foreach_set('material_index', M.m)
    me.uv_layers[0].data.foreach_set('uv', np.array([v for f in M.uv for p in f for v in p], np.float32))
    me.color_attributes[0].data.foreach_set('color_srgb', np.array([v for f, col in zip(M.f, M.c) for _ in f for v in (*col, 1)], np.float32))
    me.update(); me.validate()
    bpy.context.scene.collection.objects.link(bpy.data.objects.new('C%03d' % c, me))
print('CITY buildings', sum(kinds.values()), dict(kinds), 'dropped', count['dropped'], 'tiny', count['tiny'], 'in the way of bends', count['in the way'], '| moved: median %.1f m, >10 m: %d' % (np.median(moved), sum(v > 10 for v in moved)))
print('CITY signs', len(places), sum('street' in p for p in places), 'streets; chunks with content', len(bpy.data.objects))
bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, 'models', 'city_%s.glb' % R.MAP), export_format='GLB', export_yup=True, export_vertex_color='ACTIVE')
print('CITY triangles', sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects))
