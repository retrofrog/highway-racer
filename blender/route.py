"""Turns a real driving route into game road. Used by city.py; settings per map are in data/maps.json.
Source: blender/osm/<map>_route.json, an OSRM route over OpenStreetMap data (ODbL, (c) OpenStreetMap contributors).
Output: data/<map>/route.json with the sharpness every 40 m, in degrees, positive = right."""
import json, math, os, sys
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MAP = sys.argv[-1]
INFO = next(m for m in json.load(open(os.path.join(ROOT, "data", "maps.json"), encoding="utf8")) if m["id"] == MAP)
CHUNK, STEP = 40.0, 1.0
MAX_TURN = float(INFO["bends"]["most"])       # Degrees per 40 m. 12 is a radius of 191 m.
SHARPEN = INFO["bends"]["sharpen"]            # Real bends are gentle at racing speed, so they are made this much stronger.

route = json.load(open(os.path.join(ROOT, 'blender', 'osm', MAP + '_route.json'), encoding='utf8'))['routes'][0]
lonlat = np.array(route['geometry']['coordinates'])
if INFO.get("cut"):                             # Start this many metres further along, so a run takes five to six minutes.
    gone = np.r_[0, np.cumsum(np.hypot(np.diff(lonlat[:, 0])*111320*math.cos(math.radians(lonlat[0, 1])), np.diff(lonlat[:, 1])*110574))]
    lonlat = lonlat[int(np.searchsorted(gone, INFO["cut"])):]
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

# Even spacing, then smooth away junction kinks and lane shifts.
d = np.arange(0, s[-1], 5.0)
p = np.c_[np.interp(d, s, xy[:, 0]), np.interp(d, s, xy[:, 1])]
k = np.exp(-.5*(np.arange(-36, 37)*5/50.0)**2); k /= k.sum()
pad = np.r_[p[0] + (p[0] - p[36:0:-1]), p, p[-1] + (p[-1] - p[-2:-38:-1])]
p = np.c_[np.convolve(pad[:, 0], k, 'valid'), np.convolve(pad[:, 1], k, 'valid')]
sd = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
n = int(sd[-1]//CHUNK)
g = np.arange(n + 1)*CHUNK
q = np.c_[np.interp(g, sd, p[:, 0]), np.interp(g, sd, p[:, 1])]
v = np.diff(q, axis=0)
head = np.degrees(np.unwrap(np.arctan2(v[:, 0], v[:, 1])))      # Compass bearing.
# The real bearing, split into its long trend and its bends. The bends are strengthened.
rng = np.random.default_rng(INFO["bends"]["seed"])
M = n*8; fine = np.linspace(0, sd[-1], M + 1)[:-1]; step = sd[-1]/M
dx, dy = np.gradient(np.interp(fine, sd, p[:, 0])), np.gradient(np.interp(fine, sd, p[:, 1]))
bearing = np.degrees(np.unwrap(np.arctan2(dx, dy)))


def soften(a, sigma):
    r = int(3*sigma/step); w = np.exp(-.5*(np.arange(-r, r + 1)*step/sigma)**2); w /= w.sum()
    return np.convolve(np.r_[np.full(r, a[0]), a, np.full(r, a[-1])], w, "valid")


trend = soften(bearing, 700); bends = 70*np.tanh((bearing - trend)*SHARPEN/70)
# Long straights get S-bends that are not on the map. Each one swings out and comes back to the same line.
at, side, added = 380.0, 1, 0
while at < sd[-1] - 700:
    long, wide = rng.uniform(320, 480), rng.uniform(26, 40)
    here = (fine >= at - 60) & (fine < at + long + 60)
    if np.abs(np.gradient(bends[here], step)).max()*CHUNK < 9:
        u = (fine - at)/long; on = (u >= 0) & (u < 1)
        if rng.random() < .4: bends[on] += side*wide*1.15*np.sin(np.pi*u[on])**2*np.sign(.5 - 0)     # One sweeping bend out and back.
        else: bends[on] += side*wide*np.sin(2*np.pi*u[on])
        side = -side; added += 1; at += long + rng.uniform(180, 430)
    else: at += 120
# Gentler over the first kilometres, so the drive gets harder instead of starting with its worst bends.
bends *= np.interp(fine, [0, 1500, 3000, 5000], [.65, .6, .75, 1.0]) if INFO["bends"]["easy"] else np.interp(fine, [0, 1500, 5000], [.6, .8, 1.0])
game = soften(trend + bends, 26)
start = round(game[0]/STEP)*STEP
turns, now = [], start
for i in range(n):
    most = 10.0 if INFO["bends"]["easy"] and i*CHUNK < 3500 else MAX_TURN
    t = max(-most, min(most, round((game[min((i + 1)*8, M - 1)] - now)/STEP)*STEP)); turns.append(t); now += t
turns = np.array(turns)
print("ROUTE added bends", added)
# Checkpoints: real places, put where the route passes them.
tight = np.abs(turns)
print("ROUTE %d chunks, %.2f km, kinds of turn %d, sharpest %.0f; chunks over 8 deg: %d, over 11 deg: %d" % (n, n*CHUNK/1000, len(set(turns)), tight.max(), (tight > 8).sum(), (tight > 11).sum()))
run = [len(r) for r in "".join("x" if t > 5 else "." for t in tight).split("x") if r]
print("ROUTE bends: %d, longest nearly straight part %d m" % (sum(1 for a, b in zip(np.r_[0, tight[:-1]], tight) if b > 8 and a <= 8), max(run)*40))
# Sharpness where two pieces meet, in degrees per 40 m. The game and city.py blend evenly between these.
bend_at = (np.r_[turns[-1], turns[:-1]] + turns)/2
bend_at = (np.roll(bend_at, 1) + 2*bend_at + np.roll(bend_at, -1))/4
# Checkpoints: real places, put where the route passes them.
osm = json.load(open(os.path.join(ROOT, "blender", "osm", MAP + "_city.json"), encoding="utf8"))
CHOSEN = {"surabaya": [("TUNJUNGAN", (-7.2585, 112.7385)), ("KEDUNGDORO", (-7.2655, 112.7320)), ("DIPONEGORO", (-7.2850, 112.7315)), ("WONOKROMO", (-7.3010, 112.7385)), ("ROYAL PLAZA", (-7.3093, 112.7348)), ("JEMURSARI", (-7.3302, 112.7325))]}
CHECKPOINTS = [(0, INFO["from"])]
if MAP in CHOSEN:
    for name, ll in CHOSEN[MAP]:
        CHECKPOINTS.append((int(np.hypot(*(q - to_m(*ll)).T).argmin())*CHUNK, name))
else:
    # Every 2.3 km or so, named after the nearest village, or else the nearest street.
    marks = [(name, to_m(la, lo), 0) for name, la, lo in osm.get("villages", [])]
    marks += [(r["n"].replace("Jalan ", ""), to_m(*r["p"][len(r["p"])//2]), 500) for r in osm["roads"] if r["n"] and r["k"] in ("primary", "secondary", "tertiary", "trunk")]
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
os.makedirs(os.path.join(ROOT, "data", MAP), exist_ok=True)
json.dump({'start_bearing': float(start), 'chunk': CHUNK, 'bends': [round(float(b), 3) for b in bend_at], 'map': [[round(float(a), 1), round(float(-b), 1)] for a, b in q - q[0]],
           'checkpoints': [{'at': float(a), 'name': b} for a, b in CHECKPOINTS], 'sea': sea}, open(os.path.join(ROOT, 'data', MAP, 'route.json'), 'w'))
