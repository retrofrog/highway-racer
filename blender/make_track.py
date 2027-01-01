"""Designs the highways of the set "highway" in data/maps.json: made to race on, not copied from a map.
    blender -b --factory-startup -P blender/make_track.py            (all of them, a few seconds)
Long bends that tighten and open gradually, rolling hills and a view far ahead. What a track is like stands under "track":
km, tight (radius of the sharpest bends in metres), flow (how much of it bends), hills (steepest slope), seed, and
viaducts (how many). Output: data/<map>/ like blender/route.py, and models/city_<map>.glb with what is built."""
import bpy, json, math, os, sys
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); NODE, CHUNK = 10.0, 40.0
LANES, LANE, OTHER, GAP, SIDE = 4, 3.75, 3, 5.0, 2.6


def bumps(rnd, n, step, low, high):
    """A smooth random line through points about `step` nodes apart."""
    k = np.arange(0, n + 2*step, step); v = rnd.uniform(low, high, len(k)); x = np.arange(n)/step; i = x.astype(int); f = x - i; f = f*f*(3 - 2*f); return v[i]*(1 - f) + v[i + 1]*f


def design(info):
    T = info["track"]; rnd = np.random.default_rng(T["seed"]); n = int(T["km"]*1000/CHUNK)*4; k = np.zeros(n); at, way, last = 42, 0.0, 1
    while at < n - 60:
        radius = T["tight"]*rnd.choice([1.0, 1.25, 1.6, 2.2, 3.0], p=[.26, .26, .22, .16, .10]); turn = math.radians(rnd.uniform(24, 74))
        sign = -last if rnd.random() < .74 else last
        if abs(way + sign*turn) > math.radians(95): sign = -sign                 # Never back to where it came from.
        ease = int(np.clip(radius/26, 12, 34)); hold = max(4, int(turn*radius/NODE) - ease); long = hold + 2*ease
        if at + long > n - 40: break
        u = np.arange(long); shape = np.clip(np.minimum(u/ease, (long - u)/ease), 0, 1); shape = shape*shape*(3 - 2*shape); k[at:at + long] = sign/radius*shape
        way += sign*shape.sum()*NODE/radius; last = sign; at += long + int(rnd.uniform(4, 34)*(1.6 - T["flow"]))
    c = n//4; grade = bumps(rnd, c, 9, -1, 1)*.6 + bumps(rnd, c, 21, -1, 1)*.6
    for _ in range(4): grade = np.convolve(np.r_[grade[0], grade, grade[-1]], [.25, .5, .25], "valid")
    grade *= T["hills"]/np.abs(grade).max(); grade -= grade.mean()*.6
    for _ in range(30):                          # Crests stay round enough to keep the tyres on the road.
        for i in range(1, c): grade[i] = np.clip(grade[i], grade[i-1] - .0105, grade[i-1] + .0105)
        for i in range(c - 2, -1, -1): grade[i] = np.clip(grade[i], grade[i+1] - .0105, grade[i+1] + .0105)
    far = np.arange(c)*CHUNK; grade *= np.clip((far - 160)/320, 0, 1)*np.clip((c*CHUNK - 200 - far)/320, 0, 1)
    lift = np.zeros(c)
    for i in range(T.get("viaducts", 0)):
        m = int(c*(i + .7)/(T["viaducts"] + .4)); w = int(rnd.integers(6, 11)); u = np.arange(c) - m; lift = np.maximum(lift, 16*np.clip(1.35*np.cos(np.clip(u/w, -1, 1)*math.pi/2), 0, 1))
    return k, grade, lift


def write(info):
    k, grade, lift = design(info); n, c = len(k), len(grade); k1 = np.roll(k, -1); way = np.r_[0, np.cumsum((k + k1)/2*NODE)]; pos = [np.zeros(2)]
    for i in range(n):
        u = np.arange(10) + .5; b = way[i] + k[i]*u + (k1[i] - k[i])*u*u/20; pos.append(pos[-1] + np.array([np.sin(b).sum(), np.cos(b).sum()]))
    pos = np.array(pos); half = LANES*LANE/2; one = [-half - SIDE, -half, half, half + GAP, half + GAP + OTHER*LANE, half + GAP + OTHER*LANE + SIDE]; climb = np.clip(CHUNK*(grade + np.roll(grade, -1))/2, 0, None).sum()
    end = (c - 1)*CHUNK; parts = max(3, round(end/3000)); marks = [{"at": 0.0, "name": "START"}] + [{"at": round(c*i/parts)*CHUNK, "name": "KM %d" % round(c*i/parts*CHUNK/1000)} for i in range(1, parts)] + [{"at": float(end), "name": info["to"]}]
    peaks = []                                   # Mountains all round: beside the road, and where it leads.
    for name, along, beside, ahead, tall, wide, kind in info.get("peaks", []):
        i = int(along*(n - 1)); w = way[i]; p = pos[i] + ahead*1000*np.array([math.sin(w), math.cos(w)]) + beside*1000*np.array([math.cos(w), -math.sin(w)])
        near = np.hypot(*(pos - p).T).min(); peaks.append([name, round(float(p[0])), round(float(-p[1])), tall, round(float(min(wide, near*.85))), kind])
    mark = info["landmark"]; at = round(c*mark.get("part", .5))*CHUNK
    land = {"at": at, "x": mark.get("beside", half + GAP/2 - half + (half + GAP + OTHER*LANE)/2 - half/2 - GAP/4) if "beside" in mark else round((one[0] + one[5])/2, 2), "ahead": 0, "up": 0}
    d = os.path.join(ROOT, "data", info["id"]); os.makedirs(d, exist_ok=True); sea = [0, 0]
    json.dump({"start_bearing": 0.0, "chunk": CHUNK, "node": NODE, "bends": [round(math.degrees(v)*NODE, 4) for v in k], "lines": [[round(v, 3) for v in one]]*c, "lanes": [[2, LANES, OTHER, 2 if lift[i] > 4 else 0] for i in range(c)], "openings": [[0, 0, 0, 0]]*c,
               "lift": [round(float(v), 2) for v in lift], "gates": [], "peaks": peaks, "room": [[112, 112]]*(n + 1), "map": [[round(float(a), 1), round(float(-b), 1)] for a, b in pos[::4]], "checkpoints": marks, "sea": sea, "grades": [round(float(v), 5) for v in grade],
               "climb": round(float(climb)), "level": 0, "landmark": land}, open(os.path.join(d, "route.json"), "w"))
    json.dump([at - 140, at - 70, at] if "beside" not in mark else [], open(os.path.join(d, "overhead.json"), "w")); json.dump([], open(os.path.join(d, "places.json"), "w")); json.dump([0]*c, open(os.path.join(d, "density.json"), "w"))
    tight = 1/np.abs(k).max(); print("TRACK %-9s %.1f km, sharpest bend %.0f m, bending %d%%, steepest %.1f%%, climbs %.0f m, viaducts %.1f km" % (info["id"], end/1000, tight, 100*(np.abs(k) > 1/4000).mean(), 100*np.abs(grade).max(), climb, (lift > 4).sum()*.04))
    build(info, k, k1, way, pos, grade, lift, one)


def build(info, k, k1, way, pos, grade, lift, one):
    """The concrete of the viaducts: edges, and pairs of piers."""
    bpy.ops.wm.read_factory_settings(use_empty=True); concrete = bpy.data.materials.new("Concrete"); n = len(k); c = len(grade)
    for i in np.flatnonzero((lift > .1) | (np.roll(lift, -1) > .1)):
        V, F = [], []; g0, g1 = grade[i], grade[(i + 1) % c]; l0, l1 = lift[i], lift[(i + 1) % c]; a0 = way[i*4]
        def spot(u, x):
            j = i*4 + min(int(u//10), 3); v = u - (j - i*4)*10; s = np.linspace(0, v, 9); s = (s[1:] + s[:-1])/2; b = way[j] + k[j]*s + (k1[j] - k[j])*s*s/20
            p = pos[j] + np.array([np.sin(b).mean(), np.cos(b).mean()])*v; a = way[j] + k[j]*v + (k1[j] - k[j])*v*v/20; p = (p + x*np.array([math.cos(a), -math.sin(a)]) - pos[i*4])
            return np.array([p[0]*math.cos(a0) - p[1]*math.sin(a0), p[0]*math.sin(a0) + p[1]*math.cos(a0)]), g0*u + (g1 - g0)*u*u/80
        def quad(*p): F.append(tuple(range(len(V), len(V) + 4))); V.extend([tuple(map(float, q)) for q in p])
        for x, flip in ((one[0] - .35, 0), (one[5] + .35, 1), (one[2] + .05, 1), (one[3] - .05, 0)):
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
        me = bpy.data.meshes.new("C%03d" % i); me.from_pydata(V, [], F); me.uv_layers.new(name="UVMap"); me.materials.append(concrete); col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER"); col.data.foreach_set("color_srgb", np.tile([.74, .72, .70, 1.0], len(me.loops)).astype(np.float32)); me.validate()
        bpy.context.scene.collection.objects.link(bpy.data.objects.new("C%03d" % i, me))
    if not bpy.data.objects:
        me = bpy.data.meshes.new("C000"); me.from_pydata([(0, 0, -50), (1, 0, -50), (0, 1, -50)], [], [(0, 1, 2)]); me.materials.append(concrete); bpy.context.scene.collection.objects.link(bpy.data.objects.new("C000", me))
    bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, "models", "city_%s.glb" % info["id"]), export_format="GLB", export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=True)


for info in json.load(open(os.path.join(ROOT, "data", "maps.json"), encoding="utf8")):
    if "track" in info: write(info)
