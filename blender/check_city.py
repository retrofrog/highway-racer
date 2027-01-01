"""Looks for buildings that stand on the road, along their whole walls, as the game draws both:
  blender -b --factory-startup -P blender/check_city.py -- <map>"""
import bpy, sys, os, json, math
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); MAP = sys.argv[sys.argv.index("--") + 1]
d = json.load(open(os.path.join(ROOT, "data", MAP, "route.json"))); k = np.radians(d["bends"])/10; n = len(k); k1 = np.roll(k, -1); pos, way, p, a = [], [], np.zeros(2), 0.0
AROUND = 24                                    # Chunks that are on screen together.
for i in range(n + AROUND*4):                  # The lap starts over after its end, as in endless mode.
    u = np.arange(10) + .5; b = a + k[i % n]*u + (k1[i % n] - k[i % n])*u*u/20; c = p + np.cumsum(np.c_[np.sin(b), np.cos(b)], 0)
    for m in (0, 2, 4, 6, 8): pos.append(c[m - 1] if m else p); way.append(a + k[i % n]*m + (k1[i % n] - k[i % n])*m*m/20)
    p = c[-1]; a += (k[i % n] + k1[i % n])*5
pos, way = np.array(pos), np.array(way); L = np.array(d["lines"]); s = np.arange(len(pos))*2.0; u = s/40; i0 = u.astype(int); f = u - i0
lo, hi = [L[i0 % len(L), j]*(1 - f) + L[(i0 + 1) % len(L), j]*f for j in (0, 5)]
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "models", "city_%s.glb" % MAP)); bad = {}
for o in bpy.data.objects:
    if o.type != "MESH": continue
    c = int("".join(x for x in o.name.split(".")[0] if x.isdigit())); me = o.data; names = [m.name.split(".")[0] for m in me.materials]; v = np.array([w.co[:] for w in me.vertices]); pts = []
    for q in me.polygons:
        if names[q.material_index] not in ("Shop", "Upper", "House", "MetalWall", "GlassWall"): continue
        w = v[list(q.vertices)]
        if w[:, 2].min() > 5: continue
        for e, g in zip(w, np.roll(w, -1, 0)): pts.append(e[:2] + (g - e)[:2]*np.linspace(0, 1, max(2, int(np.hypot(*(g - e)[:2])/2) + 1))[:, None])
    if not pts: continue
    pts = np.unique(np.round(np.concatenate(pts), 1), axis=0)
    for lap in (0, 1):
        at = (c + lap*n//4)*20
        if at >= len(pos): continue
        t = way[at]; w = pos[at] + pts@np.array([[math.cos(t), -math.sin(t)], [math.sin(t), math.cos(t)]]); near = slice(max(0, at - AROUND*20), min(len(pos), at + AROUND*20))
        for q in np.array_split(w, len(w)//400 + 1):
            e = q[:, None] - pos[near][None]; h = way[near]; x = e[..., 0]*np.cos(h) - e[..., 1]*np.sin(h); z = e[..., 0]*np.sin(h) + e[..., 1]*np.cos(h); on = (np.abs(z) < 1.5) & (x > lo[near] + .3) & (x < hi[near] - .3)
            for j in np.flatnonzero(on.any(0)): bad.setdefault(int(s[near][j])//40*40, set()).add(c)
print("CHECK", MAP, "%d places with a building on the road" % len(bad), {a: sorted(b) for a, b in sorted(bad.items())[:30]})
sys.exit(len(bad) > 0)
