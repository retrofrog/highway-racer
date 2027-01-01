"""Downloads a stretch of toll road and what is beside it:  blender -b --factory-startup -P blender/fetch_toll.py -- <map id>
Only needed to add or change a route in data/maps.json: "points" are a start and an end near the toll road, "begin" and
"long" (metres) the part of it that is used. The way is found here, over motorways only and in the direction of traffic.
Uses the public Overpass service; data (c) OpenStreetMap contributors, ODbL.
Output in blender/osm: <map>_route.json (the line), <map>_lanes.json (the motorways) and <map>_city.json (surroundings)."""
import collections, heapq, json, math, os, sys, time, urllib.error, urllib.parse, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__)); MAP = sys.argv[-1]
INFO = next(m for m in json.load(open(os.path.join(HERE, "..", "data", "maps.json"), encoding="utf8")) if m["id"] == MAP)
A, B = INFO["points"]; NOTE = "Extract of OpenStreetMap data (c) OpenStreetMap contributors, ODbL."
SAVE = lambda what, data: json.dump(data, open(os.path.join(HERE, "osm", "%s_%s.json" % (MAP, what)), "w", encoding="utf8"), ensure_ascii=False, separators=(",", ":"))


def overpass(query, tail="out tags geom;"):
    for wait in (30, 60, 90, 120, None):         # The service is free and shared: go slowly, and wait when it asks us to.
        time.sleep(5)
        try:
            body = urllib.parse.urlencode({"data": "[out:json][timeout:90];(" + query + ");" + tail}).encode()
            with urllib.request.urlopen(urllib.request.Request("https://overpass-api.de/api/interpreter", body, {"User-Agent": "highway-racer-route-tool/1.0"}), timeout=110) as r: out = json.load(r)
            if out.get("remark"): raise RuntimeError(out["remark"])
            return out["elements"]
        except urllib.error.HTTPError as e:
            if e.code not in (429, 504) or wait is None: raise
            print("TOLL waiting", wait, flush=True); time.sleep(wait)


def far(a, b): return math.hypot((a[1] - b[1])*111320*math.cos(math.radians(a[0])), (a[0] - b[0])*110574)


la, lo = sorted([A[0], B[0]]), sorted([A[1], B[1]]); box = "(%f,%f,%f,%f)" % (la[0] - .04, lo[0] - .07, la[1] + .04, lo[1] + .07)
net = overpass('way["highway"~"^motorway(_link)?$"]%s;node["barrier"="toll_booth"]%s;node["highway"="motorway_junction"]%s;' % (box, box, box), "out body geom;")
at, graph, booths, exits = {}, collections.defaultdict(list), [], []
for w in net:
    if w["type"] == "node": (booths if w["tags"].get("barrier") else exits).append(w); continue
    t, n = w["tags"], w["nodes"]
    for i, p in zip(n, w["geometry"]): at[i] = (p["lat"], p["lon"])
    for a, b in zip(n, n[1:]):
        d = far(at[a], at[b])*(1 if t["highway"] == "motorway" else 4); graph[a].append((b, d, w))
        if t.get("oneway") == "no": graph[b].append((a, d, w))
main = {n for n in graph if any(x[2]["tags"]["highway"] == "motorway" for x in graph[n])}; best = None
for s in sorted(main, key=lambda n: far(at[n], A))[:12]:
    dist, prev, heap = {s: 0}, {}, [(0, s)]
    while heap:
        c, n = heapq.heappop(heap)
        if c > dist[n]: continue
        for k, d, w in graph[n]:
            if c + d < dist.get(k, 1e18): dist[k] = c + d; prev[k] = (n, w); heapq.heappush(heap, (c + d, k))
    for e in sorted(dist, key=lambda n: far(at[n], B))[:3]:
        score = far(at[e], B)*3 + far(at[s], A) + dist[e]*.12
        if best is None or score < best[0]: best = (score, s, e, prev)
_, s, e, prev = best; way, used = [e], []
while way[-1] != s: n, w = prev[way[-1]]; way.append(n); used.append(w)
way, used = way[::-1], used[::-1]; gone = [0.0]
for a, b in zip(way, way[1:]): gone.append(gone[-1] + far(at[a], at[b]))
first, last = INFO.get("begin", 0), INFO.get("begin", 0) + INFO.get("long", 1e9); keep = [i for i, g in enumerate(gone) if first <= g <= last]
way, used, gone = [way[i] for i in keep], [used[min(i, len(used) - 1)] for i in keep], [gone[i] - gone[keep[0]] for i in keep]
steps = []
for n, w, g in zip(way, used, gone):
    name = w["tags"].get("name", w["tags"]["highway"])
    if not steps or steps[-1]["name"] != name: steps.append({"name": name, "distance": 0, "maneuver": {"type": "continue"}, "at": g})
    steps[-1]["distance"] = g - steps[-1]["at"]
print("TOLL %s %.1f km, links %.0f m:" % (MAP, gone[-1]/1000, sum(gone[i+1] - gone[i] for i in range(len(way) - 1) if used[i]["tags"]["highway"] != "motorway")), [(round(x["at"]), x["name"]) for x in steps])
SAVE("route", {"note": NOTE, "routes": [{"distance": gone[-1], "geometry": {"coordinates": [[at[n][1], at[n][0]] for n in way]}, "legs": [{"steps": steps}]}]})
line = []
for n in way:
    if not line or far(line[-1], at[n]) > 110: line.append(at[n])
line.append(at[way[-1]]); near = lambda p, r: min(far(p, q) for q in line) < r
g = lambda e: [[round(p["lat"], 6), round(p["lon"], 6)] for p in e["geometry"] if p]
KEEP = ("highway", "name", "lanes", "width", "oneway", "bridge", "tunnel", "layer", "maxspeed", "shoulder")
SAVE("lanes", {"note": NOTE, "ways": [{"t": {k: v for k, v in w["tags"].items() if k in KEEP}, "p": g(w)} for w in net if w["type"] == "way" and any(near((p["lat"], p["lon"]), 130) for p in w["geometry"])]})
around = lambda r, part: "(around:%d,%s)" % (r, ",".join("%.5f,%.5f" % p for p in part)); got = {}
for i in range(0, len(line) - 1, 60):                       # In pieces: the service does not like long lines.
    L = line[i:i + 61]
    for e in overpass('way["building"]' + around(170, L) + ';way["highway"~"^(motorway|trunk|primary|secondary|tertiary|residential|unclassified)(_link)?$"]' + around(150, L) + ';way["waterway"]' + around(170, L)
                      + ';way["railway"="rail"]' + around(150, L) + ';way["landuse"="industrial"]' + around(120, L) + ';node["place"~"^(suburb|village|quarter|town|hamlet)$"]["name"]' + around(1500, L) + ';'): got[(e["type"], e["id"])] = e
    print("TOLL", MAP, "piece", i, len(got), flush=True)
out = {"note": NOTE, "buildings": [], "roads": [], "water": [], "rail": [], "industrial": [], "places": [], "villages": [],
       "gates": [[b["lat"], b["lon"]] for b in booths if b["id"] in set(way)], "exits": [[x["tags"]["name"], x["lat"], x["lon"]] for x in exits if x["tags"].get("name") and near((x["lat"], x["lon"]), 250)]}
for e in got.values():
    t = e.get("tags", {})
    if e["type"] == "node": out["villages"].append([t["name"], e["lat"], e["lon"]]); continue
    if "building" in t:
        if len(e.get("geometry", [])) > 3: out["buildings"].append({"p": g(e), "n": t.get("name", ""), "k": t["building"], "l": t.get("building:levels")})
    elif "highway" in t: out["roads"].append({"p": g(e), "k": t["highway"], "b": t.get("bridge", "no") != "no", "n": t.get("name", "")})
    elif "waterway" in t: out["water"].append({"p": g(e), "k": t["waterway"]})
    elif t.get("railway") == "rail": out["rail"].append({"p": g(e)})
    elif "landuse" in t: out["industrial"].append({"p": g(e)})
SAVE("city", out); print("TOLL", MAP, {k: len(v) for k, v in out.items() if k != "note"}, "exits", [x[0] for x in out["exits"]][:20])
