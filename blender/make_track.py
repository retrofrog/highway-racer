"""Designs the highways of data/maps.json: made to race on, not copied from a map.
    blender -b --factory-startup -P blender/make_track.py            (all of them, a few seconds)
Bends tighten and open gradually, the road rolls over hills, and now and then something is really hard. What a track is
like stands under "track": km, tight (radius of its ordinary bends in metres), hard (radius and number of the corners that
most cars have to brake for), hills (steepest slope), lanes, viaducts and tunnels (how many), and seed.
Output: data/<map>/, read by scripts/route.gd, and models/city_<map>.glb with what is built."""
import bpy, json, math, os, sys
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); NODE, CHUNK = 10.0, 40.0
LANE, THEIRS, OTHER, GAP, SIDE = 4.15, 3.75, 3, 5.0, 2.6     # Our lanes are wide, so there is room between two cars.


def bumps(rnd, n, step, low, high):
    """A smooth random line through points about `step` nodes apart."""
    k = np.arange(0, n + 2*step, step); v = rnd.uniform(low, high, len(k)); x = np.arange(n)/step; i = x.astype(int); f = x - i; f = f*f*(3 - 2*f); return v[i]*(1 - f) + v[i + 1]*f


def design(info):
    """Tries seeds until the road stays clear of itself."""
    for more in range(60):
        made = attempt(info["track"], info["track"]["seed"] + more*1000, "on_viaduct" in info["landmark"]); k = made[0]; way = np.cumsum(k*NODE); p = np.c_[np.cumsum(np.sin(way)), np.cumsum(np.cos(way))][::6]*NODE; d = np.hypot(*(p[:, None] - p[None]).transpose(2, 0, 1))
        if (d + 1e6*(np.abs(np.subtract.outer(np.arange(len(p)), np.arange(len(p)))) < 12)).min() > 330: return made
    raise SystemExit("no clear road for " + info["id"])


def attempt(T, seed, bridge):
    rnd = np.random.default_rng(seed); n = int(T["km"]*1000/CHUNK)*4; k = np.zeros(n); at, way, last = 44, 0.0, 1; hard_r, hard_n = T["hard"]; spots = [(i + .75)/(hard_n + .5)*n for i in range(hard_n)]; corners = []
    def bend(radius, degrees, sign):
        nonlocal at, way, last
        if abs(way + sign*math.radians(degrees)) > math.radians(128): sign = -sign                 # Never back to where it came from.
        ease = int(np.clip(radius/22, 6, 30)); hold = max(3, int(math.radians(degrees)*radius/NODE) - ease); long = hold + 2*ease
        if at + long > n - 44: at = n; return
        u = np.arange(long); shape = np.clip(np.minimum(u/ease, (long - u)/ease), 0, 1); shape = shape*shape*(3 - 2*shape); k[at:at + long] = sign/radius*shape; way += sign*shape.sum()*NODE/radius; last = sign; at += long
    while at < n - 60:
        if spots and at > spots[0]:             # A hard corner: seen from far off, at the end of a straight.
            spots.pop(0); at += int(rnd.uniform(16, 24)); corners.append(at); bend(hard_r*rnd.uniform(1, 1.25), rnd.uniform(58, 96), -last if rnd.random() < .7 else last); at += int(rnd.uniform(6, 14)); continue
        kind = rnd.choice(["sweeper", "bend", "esses", "straight"], p=[.30, .38, .22, .10]); turn = -last if rnd.random() < .72 else last
        if kind == "sweeper": bend(T["tight"]*rnd.uniform(1.7, 2.8), rnd.uniform(26, 62), turn)
        elif kind == "bend": bend(T["tight"]*rnd.uniform(1.0, 1.45), rnd.uniform(34, 82), turn)
        elif kind == "esses":
            for _ in range(int(rnd.integers(3, 6))): bend(T["tight"]*rnd.uniform(1.0, 1.35), rnd.uniform(20, 36), -last)
        else: at += int(rnd.uniform(18, 40))
        at += int(rnd.uniform(2, 14))
    # Real hills: a climb of 300 to 900 m, over the top, down the other side. Now and then a short one that lifts you out of the seat.
    c = n//4; grade = np.zeros(c); q = 0; up = 1 if rnd.random() < .6 else -1
    while q < c:
        w = int(rnd.integers(8, 11) if rnd.random() < .30 else rnd.integers(12, 23)); grade[q:q + w] = up*T["hills"]*rnd.uniform(.72, 1.0); up = -up; q += w
    grade += T["hills"]*.10*bumps(rnd, c, 7, -1, 1); grade -= grade.mean()*.5
    # Crests stay round enough to see over in time and to keep the wheels on the road, and dips to sit through. In a tight bend they are rounder still: a light car slides.
    bent = np.array([np.abs(k[max(0, i*4 - 8):i*4 + 12]).max() for i in range(c)]); over = np.where(bent > 1/330, .0070, .022)
    for _ in range(60):
        for i in range(1, c): grade[i] = np.clip(grade[i], grade[i-1] - over[i], grade[i-1] + .030)
        for i in range(c - 2, -1, -1): grade[i] = np.clip(grade[i], grade[i+1] - .030, grade[i+1] + over[i])
    for _ in range(2): grade = np.convolve(np.r_[grade[0], grade, grade[-1]], [.2, .6, .2], "valid")
    grade -= grade.mean()*.92; grade *= T["hills"]/np.abs(grade).max()*min(1, np.abs(grade).max()/T["hills"])      # What goes up comes down again.
    far = np.arange(c)*CHUNK; grade *= np.clip((far - 160)/320, 0, 1)*np.clip((c*CHUNK - 200 - far)/320, 0, 1)
    lift, tunnel = np.zeros(c), np.zeros(c, bool); calm = np.array([all(abs(i*4 - q) > 30 for q in corners) for i in range(c)])
    for i in range(T.get("viaducts", 0)):
        m = int(c*(i + .55)/(T["viaducts"] + .2)); m = min(range(c), key=lambda q: abs(q - m) + 99*(not calm[q])); w = int(rnd.integers(7, 12)); u = np.arange(c) - m; lift = np.maximum(lift, 17*np.clip(1.35*np.cos(np.clip(u/w, -1, 1)*math.pi/2), 0, 1))
        if bridge and i == 0: k *= np.clip((np.abs(np.arange(n) - m*4 - 2) - 14)/22, 0, 1); k = np.convolve(np.r_[np.zeros(4), k, np.zeros(4)], np.ones(9)/9, "valid")
    lift[lift < .05] = 0
    for i in range(T.get("tunnels", 0)):
        m = int(c*(i + .95)/(T["tunnels"] + .8)); longest = int(rnd.integers(5, 9))
        for w in range(longest, 2, -1):
            free = [q for q in range(w + 6, c - w - 6) if lift[q - w - 2:q + w + 3].max() == 0 and not tunnel[q - w - 8:q + w + 9].any() and np.abs(k[(q - w)*4:(q + w + 1)*4]).max() < 1/620]      # Straight enough to see through.
            if free: m = min(free, key=lambda q: abs(q - m)); tunnel[m - w:m + w] = True; break
    return k, grade, lift, tunnel


def middle(info, k, lift, tunnel, one, at, c):
    """Metres between both directions at the start of every chunk: now close together, now far apart with open land in between."""
    rnd = np.random.default_rng(info["track"]["seed"] + 4242); far = info["track"].get("apart", 46); wish = np.zeros(c); q = 0; wide = rnd.random() < .5
    while q < c:
        w = int(rnd.integers(9, 20)); wish[q:q + w] = rnd.uniform(.55, 1)*far if wide else rnd.uniform(3.6, 9); q += w; wide = not wide if rnd.random() < .8 else wide
    fixed = np.array([lift[max(0, i - 4):i + 5].max() > 0 or tunnel[max(0, i - 4):i + 5].any() or abs(i*CHUNK - at) < 360 or i > c - 9 for i in range(c)])      # Bridges, tunnels, gates and the finish are built for one width.
    rest = one[5] - one[3]; most = np.full(c, 1e3)
    for i in range(c):                           # On the inside of a bend there is less land the further out you go.
        right = np.clip(k[max(0, i*4 - 14):i*4 + 18], 0, None).max(); most[i] = max(GAP, .46/right - one[2] - rest) if right > 1e-5 else 1e3
    gap = np.where(fixed, GAP, np.minimum(wish, most))
    for _ in range(3):
        soft = np.convolve(np.r_[[gap[0]]*3, gap, [gap[-1]]*3], np.array([1, 3, 6, 8, 6, 3, 1])/28, "valid"); gap = np.where(fixed, GAP, np.minimum(soft, most))
    for _ in range(4):                           # They drift apart and come together gently.
        for i in range(1, c): gap[i] = min(gap[i], gap[i-1] + 4.6)
        for i in range(c - 2, -1, -1): gap[i] = min(gap[i], gap[i+1] + 4.6)
    return np.maximum(gap, 3.6)


def write(info):
    k, grade, lift, tunnel = design(info); LANES = info["track"].get("lanes", 4); n, c = len(k), len(grade); k1 = np.roll(k, -1); way = np.r_[0, np.cumsum((k + k1)/2*NODE)]; pos = [np.zeros(2)]
    for i in range(n):
        u = np.arange(10) + .5; b = way[i] + k[i]*u + (k1[i] - k[i])*u*u/20; pos.append(pos[-1] + np.array([np.sin(b).sum(), np.cos(b).sum()]))
    pos = np.array(pos); half = LANES*LANE/2; one = [-half - SIDE, -half, half, half + GAP, half + GAP + OTHER*THEIRS, half + GAP + OTHER*THEIRS + SIDE]; climb = np.clip(CHUNK*(grade + np.roll(grade, -1))/2, 0, None).sum()
    end = (c - 1)*CHUNK; parts = max(3, round(end/3000)); marks = [{"at": 0.0, "name": "START"}] + [{"at": round(c*i/parts)*CHUNK, "name": "KM %d" % round(c*i/parts*CHUNK/1000)} for i in range(1, parts)] + [{"at": float(end), "name": info["to"]}]
    peaks = []                                   # Mountains all round: beside the road, and where it leads.
    for name, along, beside, ahead, tall, wide, kind in info.get("peaks", []):
        i = int(along*(n - 1)); w = way[i]; p = pos[i] + ahead*1000*np.array([math.sin(w), math.cos(w)]) + beside*1000*np.array([math.cos(w), -math.sin(w)])
        near = np.hypot(*(pos - p).T).min(); peaks.append([name, round(float(p[0])), round(float(-p[1])), tall, round(float(min(wide, near*.85))), kind])
    mark = info["landmark"]; want = mark.get("part", .5); fits = [q for q in range(20, c - 20) if not tunnel[max(0, q - 6):q + 7].any() and (lift[q - 3:q + 4].max() == 0)]
    at = int(lift.argmax() if "on_viaduct" in mark else min(fits, key=lambda q: abs(q - want*c)))*CHUNK + (20 if "on_viaduct" in mark else 0)
    land = {"at": at, "x": mark["beside"] if "beside" in mark else round((one[0] + one[5])/2, 2), "ahead": 0, "up": 0}
    gap = middle(info, k, lift, tunnel, one, at, c); across = [one[:3] + [v + g - GAP for v in one[3:]] for g in gap]; edges = np.array(across)
    d = os.path.join(ROOT, "data", info["id"]); os.makedirs(d, exist_ok=True)
    json.dump({"start_bearing": 0.0, "chunk": CHUNK, "node": NODE, "bends": [round(math.degrees(v)*NODE, 4) for v in k], "lines": [[round(float(v), 3) for v in row] for row in across], "lanes": [[2, LANES, OTHER, (2 if lift[i] > 4 else 0) + (4 if tunnel[i] else 0)] for i in range(c)], 
               "lift": [round(float(v), 2) for v in lift], "peaks": peaks, "room": room_beside(pos, way, edges), "map": [[round(float(a), 1), round(float(-b), 1)] for a, b in pos[::4]], "checkpoints": marks, "grades": [round(float(v), 5) for v in grade],
               "climb": round(float(climb)), "level": 0, "landmark": land}, open(os.path.join(d, "route.json"), "w"))
    json.dump(([at - 140, at - 70, at] if "beside" not in mark else []) + [int(i*CHUNK + 20) for i in np.flatnonzero(tunnel | np.roll(tunnel, 1) | np.roll(tunnel, -1))], open(os.path.join(d, "overhead.json"), "w"))
    # How far you see a car (1.3 m) from the driver's seat (1.15 m) over the crests, and along the walls of a tunnel.
    z = np.r_[0, np.cumsum(CHUNK*(grade + np.roll(grade, -1))/2)]; zz = np.interp(np.arange(n), np.arange(c + 1)*4, z); see = []
    for i in range(0, n - 60, 2):
        u = np.arange(1, 50); rise_ = (zz[i + u] - zz[i] - 1.15)/u; hidden = (zz[i + u] + 1.3 - zz[i] - 1.15)/u < np.maximum.accumulate(rise_) - 1e-9; see.append(u[hidden.argmax()]*NODE if hidden.any() else 490)
    if min(see) < 125: print("TRACK %s: only %d m in sight at %d m" % (info["id"], min(see), int(np.argmin(see))*20))
    tight = 1/np.abs(k).max(); print("TRACK %-9s %.1f km, sharpest bend %.0f m, bending %d%%, steepest %.1f%%, climbs %.0f m, viaducts %.1f km, tunnels %.1f km, under 300 m: %d%%, least sight %d m, middle %.0f to %.0f m, over 20 m: %d%%" % (info["id"], end/1000, tight, 100*(np.abs(k) > 1/4000).mean(), 100*np.abs(grade).max(), climb, (lift > 4).sum()*.04, tunnel.sum()*.04, 100*(np.abs(k) > 1/300).mean(), min(see), gap.min(), gap.max(), 100*(gap > 20).mean()))
    build(info, k, k1, way, pos, grade, lift, tunnel, one)


def room_beside(pos, way, one):
    """How far the land beside each node may reach before it comes to another stretch of road, or to the centre of a bend."""
    F, S, out, ts = np.c_[np.sin(way), np.cos(way)], np.c_[np.cos(way), -np.sin(way)], [], np.arange(0, 113, 1.0)
    wide = np.array([[np.interp(i/4, np.arange(len(one)), one[:, j]) for j in (0, 5)] for i in range(len(pos))])
    for i in range(len(pos)):
        lo, hi = max(0, i - 70), min(len(pos), i + 71); pair = []
        for sgn, own in ((-1, -wide[i, 0]), (1, wide[i, 1])):
            e = (pos[i] + sgn*ts[:, None]*S[i])[:, None] - pos[lo:hi][None]; lat, lon = (e*S[lo:hi]).sum(2), (e*F[lo:hi]).sum(2)
            hit = ts[((np.abs(lon) <= 7) & (lat > wide[lo:hi, 0] - .5) & (lat < wide[lo:hi, 1] + .5)).any(1) & (ts > own + 1.5)]; E = pos[lo:hi] - pos[i]; c = sgn*(E@S[i]); ok = c > .02
            pair.append(round(float(np.clip(min(((E[ok]**2).sum(1)/(2*c[ok])).min() if ok.any() else 112, (own + hit[0])/2 if len(hit) else 112), own + .3, 112)), 1))
        out.append(pair)
    return out


def build(info, k, k1, way, pos, grade, lift, tunnel, one):
    """What is built: viaducts with pairs of piers, and tunnels under a hill."""
    bpy.ops.wm.read_factory_settings(use_empty=True); concrete, glow = bpy.data.materials.new("Concrete"), bpy.data.materials.new("Glow"); n = len(k); c = len(grade); GREY, LAND = (.74, .72, .70), tuple(int(info["biome"]["land"][0][q:q + 2], 16)/255 for q in (1, 3, 5))
    for i in np.flatnonzero((lift > .1) | (np.roll(lift, -1) > .1) | tunnel):
        V, F, M, C = [], [], [], []; g0, g1 = grade[i], grade[(i + 1) % c]; l0, l1 = lift[i], lift[(i + 1) % c]; a0 = way[i*4]
        def spot(u, x):
            j = i*4 + min(int(u//10), 3); v = u - (j - i*4)*10; s = np.linspace(0, v, 9); s = (s[1:] + s[:-1])/2; b = way[j] + k[j]*s + (k1[j] - k[j])*s*s/20
            p = pos[j] + np.array([np.sin(b).mean(), np.cos(b).mean()])*v; a = way[j] + k[j]*v + (k1[j] - k[j])*v*v/20; p = (p + x*np.array([math.cos(a), -math.sin(a)]) - pos[i*4])
            return np.array([p[0]*math.cos(a0) - p[1]*math.sin(a0), p[0]*math.sin(a0) + p[1]*math.cos(a0)]), g0*u + (g1 - g0)*u*u/80
        def quad(*p, m=0, color=GREY): F.append(tuple(range(len(V), len(V) + 4))); V.extend([tuple(map(float, q)) for q in p]); M.append(m); C.extend([color]*4)
        if tunnel[i]:
            top, l, r = 7.6, one[0] - .5, one[5] + .5; mid = (one[2] + one[3])/2; w = r - l; hill = [(l - 30, -1.2), (l - 20, 5.0), (l - 8, 10.5), (l - .6, 12.6), (mid, 14.6), (r + .6, 12.6), (r + 8, 10.5), (r + 20, 5.0), (r + 30, -1.2)]
            for u in range(0, 40, 10):
                a, b = u, u + 10 - 1e-3; P_ = lambda s, x, z: (lambda q: (*q[0], q[1] + z))(spot(s, x)); shade = GREY if (i*4 + u//10) % 2 else tuple(v*.90 for v in GREY)
                for x in (l, mid, r): quad(P_(a, x, -.3), P_(b, x, -.3), P_(b, x, top), P_(a, x, top), color=shade)
                quad(P_(a, l, top), P_(b, l, top), P_(b, r, top), P_(a, r, top), color=tuple(v*.8 for v in GREY))
                for x in ((one[1] + one[2])/2 - 3, (one[1] + one[2])/2 + 3, (one[3] + one[4])/2): quad(P_(a + 1.5, x - .22, top - .08), P_(b - 2.5, x - .22, top - .08), P_(b - 2.5, x + .22, top - .08), P_(a + 1.5, x + .22, top - .08), m=1, color=(1, .93, .78))
                for (x0, z0), (x1, z1) in zip(hill, hill[1:]): quad(P_(a, x0, z0), P_(b, x0, z0), P_(b, x1, z1), P_(a, x1, z1), color=LAND)
            for end_, there in ((0, tunnel[i - 1]), (40 - 1e-3, tunnel[(i + 1) % c])):
                if there: continue
                for (x0, z0), (x1, z1) in zip(hill, hill[1:]):              # The front of the hill, with a concrete frame round the opening.
                    low = top if x0 >= l - 1 and x1 <= r + 1 else -1.4; e = end_ + (.7 if end_ == 0 else -.7); quad(P_(e, x0, low), P_(e, x1, low), P_(e, x1, z1), P_(e, x0, z0), color=tuple(v*.82 for v in LAND))
                for x0, x1, z0, z1 in ((l - 1.4, r + 1.4, top, top + 1.5), (l - 1.4, l, -1, top), (r, r + 1.4, -1, top)): quad(P_(end_, x0, z0), P_(end_, x1, z0), P_(end_, x1, z1), P_(end_, x0, z1), color=(.86, .84, .80))
        for x, flip in () if l0 + l1 < .1 else ((one[0] - .35, 0), (one[5] + .35, 1), (one[2] + .05, 1), (one[3] - .05, 0)):
            for u in range(0, 40, 10):
                (p, z0), (q, z1) = spot(u, x), spot(u + 10 - 1e-3, x); e0, e1 = (l0 + (l1 - l0)*u/40), (l0 + (l1 - l0)*(u + 10)/40); t = max(e0, e1); d0, d1 = (min(e0 + .5, 2.3), min(e1 + .5, 2.3)) if t > 5 else (e0 + .5, e1 + .5)
                f = [(*p, z0 - d0), (*q, z1 - d1), (*q, z1), (*p, z0)]; quad(*(f[::-1] if flip else f))
        high = (l0 + l1)/2
        if high > 4.5:
            for x0, x1 in ((one[0], one[2]), (one[3], one[5])):
                m, z = spot(20, (x0 + x1)/2); r, _ = spot(20, (x0 + x1)/2 + 1); r = r - m; f_ = np.array([-r[1], r[0]])
                for hw, hl, za, zb in ((1.5, 1.1, -high - 4, -3.2), ((x1 - x0)*.38, 1.3, -3.3, -1.9)):
                    q = [m + r*hw*a + f_*hl*b for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
                    for a in range(4): quad((*q[a], z + za), (*q[(a+1) % 4], z + za), (*q[(a+1) % 4], z + zb), (*q[a], z + zb))
        me = bpy.data.meshes.new("C%03d" % i); me.from_pydata(V, [], F); me.uv_layers.new(name="UVMap"); me.materials.append(concrete); me.materials.append(glow); me.polygons.foreach_set("material_index", M); col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER"); col.data.foreach_set("color_srgb", np.array([(*q, 1) for q in C], np.float32).ravel()); me.validate()
        bpy.context.scene.collection.objects.link(bpy.data.objects.new("C%03d" % i, me))
    if not bpy.data.objects:
        me = bpy.data.meshes.new("C000"); me.from_pydata([(0, 0, -50), (1, 0, -50), (0, 1, -50)], [], [(0, 1, 2)]); me.materials.append(concrete); bpy.context.scene.collection.objects.link(bpy.data.objects.new("C000", me))
    bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, "models", "city_%s.glb" % info["id"]), export_format="GLB", export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=True)


for info in json.load(open(os.path.join(ROOT, "data", "maps.json"), encoding="utf8")):
    if "track" in info: write(info)
