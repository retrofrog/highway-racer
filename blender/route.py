"""Turns a real driving route into game road: its exact line, its lanes, its width and its heights. Used by city.py; settings per map are in data/maps.json.
Source: blender/osm/<map>_route.json, an OSRM route over OpenStreetMap data (ODbL, (c) OpenStreetMap contributors).
What the road is like comes from blender/osm/<map>_lanes.json (fetch_lanes.py).
Output: data/<map>/route.json. Bends: sharpness every 10 m in degrees per 10 m, positive = right. Lines: see below."""
import collections, json, math, os, sys
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MAP = sys.argv[-1]
INFO = next(m for m in json.load(open(os.path.join(ROOT, "data", "maps.json"), encoding="utf8")) if m["id"] == MAP)
CHUNK, NODE = 40.0, 10.0
TIGHTEST = 13.0                               # Metres. Nothing on wheels turns tighter on a street corner.
TIGHTEST_RIGHT = 21.0                     # To the right the oncoming lanes lie on the inside and need room, too.

route = json.load(open(os.path.join(ROOT, 'blender', 'osm', MAP + '_route.json'), encoding='utf8'))['routes'][0]
lonlat = np.array(route['geometry']['coordinates'])
if INFO.get("cut"):                             # Start this many metres further along, so a run takes five to six minutes.
    gone = np.r_[0, np.cumsum(np.hypot(np.diff(lonlat[:, 0])*111320*math.cos(math.radians(lonlat[0, 1])), np.diff(lonlat[:, 1])*110574))]
    lonlat = lonlat[int(np.searchsorted(gone, INFO["cut"])):]
if INFO.get("take"):                            # And stop after this many.
    gone = np.r_[0, np.cumsum(np.hypot(np.diff(lonlat[:, 0])*111320*math.cos(math.radians(lonlat[0, 1])), np.diff(lonlat[:, 1])*110574))]
    lonlat = lonlat[:int(np.searchsorted(gone, INFO["take"])) + 1]
lat0, lon0 = lonlat[0, 1], lonlat[0, 0]
to_m = lambda lat, lon: np.array([(lon - lon0)*111320*math.cos(math.radians(lat0)), (lat - lat0)*110574])
xy = np.array([to_m(b, a) for a, b in lonlat])
keep = np.r_[True, np.hypot(*np.diff(xy, axis=0).T) > .5]; xy = xy[keep]
s = np.r_[0, np.cumsum(np.hypot(*np.diff(xy, axis=0).T))]
print('ROUTE raw %.0f m, OSRM %.0f m' % (s[-1], route['distance']))
at = -route.get("skipped", 0)
for st in route['legs'][0]['steps']:
    print('ROUTE step %6.0f m  %-32s %s %s' % (at, st['name'] or '-', st['maneuver']['type'], st['maneuver'].get('modifier', '')))
    at += st['distance']

# The line of the street, every metre. Maps draw corners as angles; cars round them off over some metres.
def smooth(a, sigma):
    r = int(4*sigma); w = np.exp(-.5*(np.arange(-r, r + 1)/sigma)**2); w /= w.sum()
    return np.convolve(np.r_[2*a[0] - a[r:0:-1], a, 2*a[-1] - a[-2:-r-2:-1]], w, "valid")


d = np.arange(0, s[-1], 1.0); p = np.c_[smooth(np.interp(d, s, xy[:, 0]), 5), smooth(np.interp(d, s, xy[:, 1]), 5)]
sd = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]; n = int(sd[-1]//CHUNK)
g = np.arange(n + 1)*CHUNK; q = np.c_[np.interp(g, sd, p[:, 0]), np.interp(g, sd, p[:, 1])]
gone = np.arange(0, n*CHUNK + 1, 1.0); line = np.c_[np.interp(gone, sd, p[:, 0]), np.interp(gone, sd, p[:, 1])]
way = np.degrees(np.unwrap(np.arctan2(*np.gradient(line, axis=0).T))); way = smooth(way, 2.5); start = float(way[0])      # Compass bearing at every metre.
# Sharpness at every 10 m, changing evenly in between, so that the road turns in each piece just as far as the real one.
m = n*4; T10 = np.diff(way[::10]); A = np.zeros((m, m + 1)); A[np.arange(m), np.arange(m)] = .5; A[np.arange(m), np.arange(m) + 1] = .5
soft = np.zeros((m - 1, m + 1)); i_ = np.arange(m - 1); soft[i_, i_], soft[i_, i_ + 1], soft[i_, i_ + 2] = .05, -.10, .05
bend_at = np.linalg.solve(A.T@A + soft.T@soft + 1e-6*np.eye(m + 1), A.T@T10); most = math.degrees(NODE/TIGHTEST); most_r = math.degrees(NODE/TIGHTEST_RIGHT); 
# A street corner is sharper than any car can turn: it takes a few metres more, but turns just as far in the end.
for _ in range(600):
    over = bend_at - np.clip(bend_at, -most, most_r)
    if np.abs(over).max() < 1e-6: break
    bend_at = bend_at - over
    for k_ in np.flatnonzero(over): bend_at[max(k_ - 1, 1)] += over[k_]/2; bend_at[min(k_ + 1, m - 1)] += over[k_]/2
bend_at[0] = 0; bend_at = bend_at[:-1]; ends = np.r_[bend_at[1:], 0]; turned = (bend_at + ends)/2; turns = turned.reshape(n, 4).sum(1)
# Where that road really runs, compared with the map.
walk = [np.zeros(2)]; a_ = math.radians(start); driven, headed = [np.zeros((1, 2))], []        # Every node, and the road as the game draws it, every metre.
for k0, k1 in zip(np.radians(bend_at)/NODE, np.radians(ends)/NODE):
    u = np.arange(.5, NODE); b_ = a_ + k0*u + (k1 - k0)*u*u/(2*NODE); driven.append(walk[-1] + np.cumsum(np.c_[np.sin(b_), np.cos(b_)], 0)); u_ = u - .5; headed.append(a_ + k0*u_ + (k1 - k0)*u_*u_/(2*NODE)); walk.append(walk[-1] + np.array([np.sin(b_).sum(), np.cos(b_).sum()])); a_ += (k0 + k1)/2*NODE
walk = np.array(walk); driven = np.concatenate(driven); headed = np.r_[np.concatenate(headed), a_]; real = line[::10][:len(walk)]; off = []
for a in range(0, m - 50, 20):                       # Every half kilometre laid on the real one.
    g1, q1 = walk[a:a + 51], real[a:a + 51]; z0, z1 = (g1 - g1.mean(0))@[1, 1j], (q1 - q1.mean(0))@[1, 1j]; off += list(abs(z0 - z1))         # Not turned to fit: a wrong direction must show.
radius = math.radians(1)*NODE
print("ROUTE %d chunks, %.2f km. True to the map: %.1f m off on average over every 500 m, 95%% within %.1f m. Sharpest bend: radius %.0f m; under 60 m: %d" % (n, n*CHUNK/1000, np.mean(off), np.percentile(off, 95), NODE/math.radians(np.abs(bend_at).max()), (np.abs(bend_at) > math.degrees(NODE/60)).sum()))

# ---- What the road is like: matched with the streets of OpenStreetMap every 10 m, in the direction you drive.
ways = json.load(open(os.path.join(ROOT, "blender", "osm", MAP + "_lanes.json"), encoding="utf8"))["ways"]
seg = np.array([(*a, *b, i) for i, w in enumerate(ways) for pts in [[to_m(*v) for v in w["p"]]] for a, b in zip(pts, pts[1:]) if np.hypot(*(b - a)) > .2])
A_, D_, W_ = seg[:, :2], seg[:, 2:4] - seg[:, :2], seg[:, 4].astype(int); L_ = np.hypot(*D_.T); U_ = D_/L_[:, None]; tag = [w["t"] for w in ways]
one = np.array([t.get("oneway") in ("yes", "1", "true") or t.get("junction") == "roundabout" for t in tag]); back_ = np.array([t.get("oneway") == "-1" for t in tag])
minor = np.array([t["highway"] in ("service", "residential", "living_street", "unclassified") for t in tag])
found = []; LANES, LANE = 3, 3.6
for v in np.arange(5, n*CHUNK, 10.0):
    i = min(int(v), len(line) - 3); raw = np.array([np.interp(v, sd, np.interp(d, s, xy[:, 0])), np.interp(v, sd, np.interp(d, s, xy[:, 1]))]); t_ = line[i + 2] - line[i]; t_ /= np.hypot(*t_)
    e = raw - A_; along = np.clip((e*U_).sum(1), 0, L_); near = A_ + U_*along[:, None] - raw; dist = np.hypot(*near.T); same = U_@t_
    ok = (np.abs(same) > .75) & ~(one[W_] & (same < 0)); c = np.where(ok, dist, 1e9); i = int(c.argmin()); w = W_[i] if c[i] < 7 else -1
    right = near[:, 0]*t_[1] - near[:, 1]*t_[0]; other = one[W_] & (same < -.85) & (right > 3.5) & (right < 42) & ~minor[W_]; o = np.where(other, right, 1e9); oi = int(o.argmin())
    found.append((w, same[i] > 0, (right[oi], W_[oi]) if other.any() else None))


def number(text, low=1, high=8):
    try: v = float(str(text).split(";")[0].replace("m", "").replace(",", ".")); return v if low <= v <= high else None
    except ValueError: return None


WIDE = {"motorway": 3.6, "trunk": 3.5, "primary": 3.5, "secondary": 3.25, "tertiary": 3.0}; kinds = []
known = collections.defaultdict(list)
for w, fwd, o in found:
    if w >= 0 and number(tag[w].get("lanes")): known[(tag[w].get("name"), bool(one[w]))].append(int(number(tag[w]["lanes"])))
guess = 0
for w, fwd, o in found:
    if w < 0: kinds.append(None); continue
    t = tag[w]; cls = t["highway"].replace("_link", ""); all_ = number(t.get("lanes")); same_name = known.get((t.get("name"), bool(one[w])))
    if not all_: guess += 1; all_ = collections.Counter(same_name).most_common(1)[0][0] if same_name else 2 if not one[w] or cls in ("trunk", "primary", "secondary") else 1
    all_ = int(all_); wide = WIDE.get(cls, 2.9); told = number(t.get("width"), 2.5, 40)
    if told and 2.6 <= told/all_ <= 4.2: wide = told/all_
    if one[w]:
        nf, nb, kind, gap = all_, 0, 0, 0.0
        if o: kind, gap = 2, o[0]; nb = int(number(tag[o[1]].get("lanes")) or nf)
    else:
        f_, b_ = number(t.get("lanes:forward")), number(t.get("lanes:backward"))
        if not fwd: f_, b_ = b_, f_
        nf = int(f_ or (all_ - b_ if b_ and all_ > b_ else (all_ + 1)//2)); nb = int(b_ or max(1, all_ - nf)); kind, gap = 1, 0.0
        if all_ == 1: nf = nb = 1; wide = 2.4
    # A road to race on: at least three wide lanes each way. Where there are more in reality, they stay.
    nf, nb, wide = max(nf, LANES), max(nb, LANES) if nb else 0, max(wide, LANE)
    kinds.append((kind, nf, nb, round(wide, 2), gap, t.get("bridge") not in (None, "no"), t.get("tunnel") not in (None, "no")))
for i in range(len(kinds)):
    if kinds[i] is None: kinds[i] = next((kinds[j_] for r in range(1, len(kinds)) for j_ in (i - r, i + r) if 0 <= j_ < len(kinds) and kinds[j_]), (1, LANES, LANES, LANE, 0.0, False, False))
# One answer for every 40 m: what most of it is like. Something that lasts only 40 m is a slip in the drawing.
rows = []
for c in range(n):
    four = kinds[c*4:c*4 + 4]; key = collections.Counter(k_[:3] for k_ in four).most_common(1)[0][0]; like = [k_ for k_ in four if k_[:3] == key]
    rows.append([*key, float(np.median([k_[3] for k_ in like])), float(np.median([k_[4] for k_ in like])), sum(k_[5] for k_ in four) >= 2, sum(k_[6] for k_ in four) >= 2])
for c in range(1, n - 1):
    if rows[c][:3] != rows[c-1][:3] and rows[c-1][:3] == rows[c+1][:3]: rows[c][:5] = rows[c-1][:5]
gaps_ = np.array([r[4] for r in rows])
for c in range(n):
    if rows[c][0] == 2: near_ = [gaps_[k_] for k_ in range(max(0, c - 2), min(n, c + 3)) if rows[k_][0] == 2]; rows[c][4] = float(np.median(near_))
osm = json.load(open(os.path.join(ROOT, "blender", "osm", MAP + "_city.json"), encoding="utf8"))
town = np.zeros(n)
for b in osm["buildings"]:
    v = np.hypot(*(q - to_m(*np.mean(b["p"][:-1], 0))).T); c = int(v.argmin()); town[min(c, n - 1)] += v[c] < 75
town = np.array([town[max(0, c - 1):c + 2].sum() >= 4 for c in range(n)])
# Six lines across the road, in metres from the line of the map: outer edge on the left, our lanes from and to, the
# oncoming lanes from and to, outer edge on the right. Outside the outer edges stand kerbs, rails or walls.
across = []
for c, (kind, nf, nb, wide, gap, bridge, tunnel) in enumerate(rows):
    side = .8 if bridge or tunnel else 1.4 if town[c] else 2.4
    # Our side always lies on the line of the map, so it never jumps sideways where a median begins or ends.
    if kind == 1: L, R_ = -nf*wide/2, nf*wide/2; Lo, Ro = R_, R_ + nb*wide
    else:
        L, R_ = -nf*wide/2, nf*wide/2; Lo = Ro = R_
        if kind == 2: Lo = R_ + max(.6, min(30, gap - nf*wide/2 - nb*wide/2)); Ro = Lo + nb*wide
    across.append([L - side, L, R_, Lo, Ro, Ro + side])
across = np.array(across); at_line = np.r_[across[:1], (across[:-1] + across[1:])/2]           # At the start of each piece; they change evenly.
c_ = collections.Counter((["one way", "two-way", "divided"][r[0]], r[1], r[2]) for r in rows); print("ROUTE lanes (ours, oncoming):", ", ".join("%s %d+%d: %.1f km" % (*k_, v*.04) for k_, v in c_.most_common(8)), "| lanes guessed for %d%%" % (100*guess/len(found)))
print("ROUTE width %.1f to %.1f m, bridges %.1f km, town %d%%" % ((across[:, 4] - across[:, 1]).min(), (across[:, 2] - across[:, 1] + across[:, 4] - across[:, 3]).max(), sum(r[5] for r in rows)*.04, 100*town.mean()))
# Where side streets come in: no kerb and no fence there. One opening on each side per 40 m, as [metres into it, half width].
openings = [[0, 0, 0, 0] for _ in range(n)]
SIDE = {"service": 4, "living_street": 4, "residential": 5.5, "unclassified": 6, "tertiary": 7, "secondary": 9, "primary": 11, "trunk": 12}
for r in osm["roads"]:
    if r["k"] not in SIDE or r["b"]: continue
    v = np.array([to_m(*a) for a in r["p"]])
    for end_, inner in ((v[0], v[1]), (v[-1], v[-2])):
        e = np.hypot(*(line - end_).T); i = int(e.argmin()); c = min(i//40, n - 1)
        if e[i] > max(-across[c][0], across[c][5]) + 4 or not 3 < i < len(line) - 3: continue
        t_ = line[i + 2] - line[i - 2]; t_ /= np.hypot(*t_); far = inner - line[i]; x_ = far[0]*t_[1] - far[1]*t_[0]; straight = abs(far@t_)/max(.1, np.hypot(*far))
        if abs(x_) < 3 or straight > .93: continue
        k_ = 0 if x_ < 0 else 2
        if SIDE[r["k"]]/2 + 1.2 > openings[c][k_ + 1]: openings[c][k_:k_ + 2] = [round(i - c*40.0, 1), SIDE[r["k"]]/2 + 1.2]
print("ROUTE openings for side streets:", sum(o[1] > 0 for o in openings), "left,", sum(o[3] > 0 for o in openings), "right")
# Checkpoints: real places, put where the route passes them.
CHOSEN = {"surabaya": [("TUNJUNGAN", (-7.2585, 112.7385)), ("KEDUNGDORO", (-7.2655, 112.7320)), ("DIPONEGORO", (-7.2850, 112.7315)), ("WONOKROMO", (-7.3010, 112.7385)), ("ROYAL PLAZA", (-7.3093, 112.7348)), ("JEMURSARI", (-7.3302, 112.7325))]}
CHECKPOINTS = [(0, INFO["from"])]
if MAP in CHOSEN:
    for name, ll in CHOSEN[MAP]:
        CHECKPOINTS.append((int(np.hypot(*(q - to_m(*ll)).T).argmin())*CHUNK, name))
else:
    # Every 2.3 km or so, named after the nearest village, or else the nearest street.
    marks = [(name, to_m(la, lo), 0) for name, la, lo in osm.get("villages", [])]
    marks += [(r["n"].replace("Jalan ", ""), to_m(*r["p"][len(r["p"])//2]), 500) for r in osm["roads"] if r["n"] and not r["n"].startswith("Gang") and r["k"] in ("primary", "secondary", "tertiary", "trunk")]
    parts = max(3, round(n*CHUNK/2300)); taken = {INFO["from"], INFO["to"]}
    for i in range(1, parts):
        at = round(n*i/parts); fits = sorted((np.hypot(*(xy_ - q[at])) + extra, name) for name, xy_, extra in marks if name.upper() not in taken and len(name) < 17)
        name = fits[0][1].upper() if fits and fits[0][0] < 1900 else "KM %d" % round(at*CHUNK/1000)
        taken.add(name); CHECKPOINTS.append((at*CHUNK, name))
CHECKPOINTS.append((n*CHUNK - 40, INFO["to"]))
print("ROUTE checkpoints", CHECKPOINTS)
# A long bridge over the sea, if this route has one.
sea = [0, 0]
if INFO.get("bridge"):
    pts = np.array([to_m(*a) for r in osm["roads"] if r["b"] and INFO["bridge"] in r["n"] for a in r["p"]])
    near = [int(np.hypot(*(q - a).T).argmin()) for a in pts if np.hypot(*(q - a).T).min() < 60]
    sea = [min(near)*CHUNK, max(near)*CHUNK]; print("ROUTE bridge", sea)
# ---- Up and down: the real height of the ground, and the flyovers and bridges that are really there.
STEEPEST, CREST = .12, .042                   # Slope, and how much it may change in 40 m (a radius of 950 m).
along = np.arange(n*8 + 1)*5.0
high = np.zeros(len(along)); path = os.path.join(ROOT, "blender", "osm", MAP + "_height.json")
if os.path.exists(path):
    real = json.load(open(path)); high = np.interp(along, np.arange(len(real["metres"]))*real["every"], real["metres"])
    w = np.exp(-.5*(np.arange(-120, 121)*5/200.0)**2); w /= w.sum()          # The grid is coarse and sees roofs and trees.
    high = np.convolve(np.r_[np.full(120, high[0]), high, np.full(120, high[-1])], w, "valid")
if sea[1] > sea[0]:                          # Over water the grid holds nonsense; the bridge gets its own shape below.
    out_ = (along < sea[0]) | (along > sea[1] + 200); high = np.interp(along, along[out_], high[out_]) if sea[0] > 0 else np.where(out_, high, np.interp(along, [0, sea[1] + 200], [6, high[out_][0]]))
ground = high.copy(); level = float(high[0]); high = high - high[0]
def hump(middle, long, tall):
    u = np.clip(np.abs(along - middle)/(long/2), 0, 1); return tall*(.5 + .5*np.cos(np.pi*u))
flyovers = []
for r in osm["roads"]:                         # Where the real road is on a bridge, ours climbs too.
    if r["b"]:
        d = np.array([np.hypot(*(q - to_m(*a)).T).min() for a in r["p"]]); near = [int(np.hypot(*(q - to_m(*a)).T).argmin())*CHUNK for a, v in zip(r["p"], d) if v < 14]
        if len(near) > 1 and max(near) - min(near) >= 80 and not any(abs(np.mean(near) - f) < 450 for f in flyovers) and not sea[0] <= np.mean(near) <= sea[1]: flyovers.append(float(np.mean(near))); high += hump(np.mean(near), 560, 12)
if sea[1] > sea[0]: high += 30*np.clip(np.sin(np.pi*np.clip((along - sea[0])/(sea[1] - sea[0]), 0, 1)), 0, 1)**1.3
grade = np.gradient(high, 5.0)[::8]; grade = grade[:n]
for _ in range(3): grade = np.convolve(np.r_[grade[0], grade, grade[-1]], [.25, .5, .25], "valid")
grade *= np.clip((np.arange(n)*CHUNK - 160)/240, 0, 1)*np.clip((n*CHUNK - 160 - np.arange(n)*CHUNK)/240, 0, 1)     # Level at the start and the finish.
grade = np.clip(grade, -STEEPEST, STEEPEST)
# Over the top of a hill the tyres carry less, so sharp bends get gentler crests.
room = CREST*np.interp(np.abs(turns), [6, 30], [1, .30])
for _ in range(40):
    for i in range(1, n): grade[i] = np.clip(grade[i], grade[i-1] - room[i], grade[i-1] + room[i])
    for i in range(n - 2, -1, -1): grade[i] = np.clip(grade[i], grade[i+1] - room[i], grade[i+1] + room[i])
grade = np.round(grade, 5); heights = np.r_[0, np.cumsum(CHUNK*(grade + np.roll(grade, -1))/2)]


def height(s):
    """Height of the game road at s, measured from its start. scripts/route.gd does the same."""
    c = int(s//CHUNK); u = s - c*CHUNK; a, b = grade[c % n], grade[(c + 1) % n]
    return heights[c % n] + (c//n)*heights[n] + a*u + (b - a)*u*u/(2*CHUNK)


climb = float(np.clip(np.diff(heights), 0, None).sum())
print("ROUTE hills: climbs %.0f m in all, from %.0f to %.0f m, steepest %.1f%%, flyovers at %s" % (climb, heights.min(), heights.max(), 100*np.abs(grade).max(), [round(f) for f in flyovers]))
# ---- The landmark, where it really stands: how far along, how far to the right, how far past that point, how much higher.
MARK = INFO["landmark"]; LAND = None
if MARK.get("place"):
    w = to_m(*MARK["place"]); i = int(np.hypot(*(p - w).T).argmin()); t_ = p[min(i + 3, len(p) - 1)] - p[max(i - 3, 0)]; t_ /= np.linalg.norm(t_); d_ = w - p[i]
    ahead, right = float(d_ @ t_), float(d_[0]*t_[1] - d_[1]*t_[0]); s_ = min(float(sd[i]), n*CHUNK - 60); least = MARK["room"] + 26
    beside = right if ahead > least else math.copysign(max(abs(right), MARK.get("clear", 0)), right)
    up = json.load(open(path)).get("landmark", float(np.interp(s_, along, ground))) - float(np.interp(s_, along, ground)) if os.path.exists(path) else 0
    LAND = {"at": round(s_, 1), "x": round(beside, 1), "ahead": round(max(0, ahead), 1), "up": round(up, 1)}
    print("ROUTE landmark %s: %.0f m along, really %.0f m to the right, %.0f m further on, %.0f m higher; in the game %.0f m to the right" % (MARK["name"], s_, right, ahead, up, beside))
# How far the land beside each node may reach before it comes to another stretch of the same road (behind a street
# corner, between hairpins): halfway, so that no hillside covers the road below it.
Q_, h_ = line[::10][:m + 1], np.radians(way[::10][:m + 1]); F_ = np.c_[np.sin(h_), np.cos(h_)]; S_ = np.c_[np.cos(h_), -np.sin(h_)]
el, er = [np.interp(np.arange(m + 1)/4, np.arange(n + 1), np.r_[at_line[:, k_], at_line[0, k_]]) for k_ in (0, 5)]; ts = np.arange(0, 113, 1.0); room = []
for i in range(m + 1):
    lo, hi = max(0, i - 80), min(m + 1, i + 81); pair = []
    for sgn, own in ((-1, -el[i]), (1, er[i])):
        e = (Q_[i] + sgn*ts[:, None]*S_[i])[:, None] - Q_[lo:hi][None]; lat, lon = (e*S_[lo:hi]).sum(2), (e*F_[lo:hi]).sum(2)
        hit = ts[((np.abs(lon) <= 7) & (lat > el[lo:hi] - .5) & (lat < er[lo:hi] + .5)).any(1) & (ts > own + 1.5)]
        E_ = Q_[lo:hi] - Q_[i]; c_ = sgn*(E_@S_[i]); ok = c_ > .02; most_ = ((E_[ok]**2).sum(1)/(2*c_[ok])).min() if ok.any() else 112
        pair.append(round(float(np.clip(min(most_, (own + hit[0])/2 if len(hit) else 112), own + .3, 112)), 1))
    room.append(pair)
print("ROUTE room beside the road: under 20 m for %d%% of it" % (100*np.mean(np.min(room, 1) < 20)))
os.makedirs(os.path.join(ROOT, "data", MAP), exist_ok=True)
json.dump({'start_bearing': float(start), 'chunk': CHUNK, 'node': NODE, 'bends': [round(float(b), 3) for b in bend_at], 'lines': [[round(float(v), 2) for v in l] for l in at_line], 'lanes': [[r[0], r[1], r[2], int(town[c]) + 2*int(r[5]) + 4*int(r[6])] for c, r in enumerate(rows)], 'openings': openings, 'room': room, 'map': [[round(float(a), 1), round(float(-b), 1)] for a, b in q - q[0]],
           'checkpoints': [{'at': float(a), 'name': b} for a, b in CHECKPOINTS], 'sea': sea, 'grades': [float(g) for g in grade], 'climb': round(climb), 'level': round(level), 'landmark': LAND or {}}, open(os.path.join(ROOT, 'data', MAP, 'route.json'), 'w'))
