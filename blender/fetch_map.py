"""Downloads a route and its surroundings:  blender -b --factory-startup -P blender/fetch_map.py -- <map id>
Only needed to add or change a route in data/maps.json. Uses the public OSRM and Overpass services;
data (c) OpenStreetMap contributors, ODbL."""
import json, os, sys, time, urllib.error, urllib.parse, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
MAP = sys.argv[-1]
INFO = next(m for m in json.load(open(os.path.join(HERE, "..", "data", "maps.json"), encoding="utf8")) if m["id"] == MAP)
START, FINISH = INFO["points"][0], INFO["points"][-1]
AGENT = {'User-Agent': 'highway-racer-route-tool/1.0'}


def get(url, data=None):
    body = urllib.parse.urlencode({'data': data}).encode() if data else None
    with urllib.request.urlopen(urllib.request.Request(url, body, AGENT), timeout=100) as r: return json.load(r)


def overpass(query):
    # The service is free and shared: go slowly, and wait when it asks us to.
    for wait in (60, 90, None):
        time.sleep(8)
        try: out = get('https://overpass-api.de/api/interpreter', '[out:json][timeout:90];(' + query + ');out tags geom;'); break
        except urllib.error.HTTPError as e:
            if e.code != 429 or wait is None: raise
            print("MAP waiting", wait); time.sleep(int(e.headers.get("Retry-After") or wait))
    if out.get('remark'): raise RuntimeError(out['remark'])
    return out['elements']


pts = ';'.join('%f,%f' % (lo, la) for la, lo in INFO["points"])
route = get('https://router.project-osrm.org/route/v1/driving/%s?overview=full&geometries=geojson&steps=true' % pts)
# Some routes first drive the wrong way and turn round. Begin where they last pass the start.
rt = route["routes"][0]; pts = rt["geometry"]["coordinates"]
near = [((lo - START[1])*110400)**2 + ((la - START[0])*110574)**2 for lo, la in pts]
cut = max(i for i, d in enumerate(near) if d < 90**2)
if INFO.get("skip"):
    run = 0
    for cut in range(1, len(pts)):
        run += (((pts[cut][0] - pts[cut-1][0])*110400)**2 + ((pts[cut][1] - pts[cut-1][1])*110574)**2)**.5
        if run >= INFO["skip"]: break
gone = sum((((a[0] - b[0])*110400)**2 + ((a[1] - b[1])*110574)**2)**.5 for a, b in zip(pts[:cut], pts[1:cut+1]))
rt["geometry"]["coordinates"], rt["distance"], rt["skipped"] = pts[cut:], rt["distance"] - gone, gone
json.dump(route, open(os.path.join(HERE, 'osm', MAP + '_route.json'), "w", encoding="utf8"))
print("MAP starts after %.0f m, at %s; %.0f m left" % (gone, pts[cut], rt["distance"]))
at = -gone
for st in [s for leg in route['routes'][0]['legs'] for s in leg['steps']]:
    print('MAP %6.0f m  %s (%s %s)' % (at, st['name'] or '-', st['maneuver']['type'], st['maneuver'].get('modifier', ''))); at += st['distance']
line, last = [], None
for lon, lat in route['routes'][0]['geometry']['coordinates']:
    if last is None or ((lon - last[0])*110400)**2 + ((lat - last[1])*110574)**2 > 120**2: line.append('%.5f,%.5f' % (lat, lon)); last = (lon, lat)
line.append('%.5f,%.5f' % (lat, lon)); L = ','.join(line)
A = lambda r: '(around:%d,%s)' % (r, L)
buildings = overpass('way["building"]' + A(110) + ';')
roads = overpass('way["highway"~"^(motorway|trunk|primary|secondary|tertiary)(_link)?$|^(residential|unclassified|service|living_street)$"]' + A(110) + ';')
KEYS = ('amenity', 'shop', 'office', 'tourism', 'industrial', 'man_made', 'leisure')
other = overpass('way["waterway"]' + A(150) + ';way["railway"="rail"]' + A(120) + ';way["landuse"="industrial"]' + A(90) + ';'
                 + 'nwr["name"][~"^(%s)$"~"."]' % '|'.join(KEYS) + A(110) + ';')
villages = overpass('node["place"~"^(suburb|village|quarter|neighbourhood|town|hamlet)$"]["name"]' + A(900) + ';')
g = lambda e: [[round(p['lat'], 6), round(p['lon'], 6)] for p in e['geometry'] if p]
out = {'note': 'Extract of OpenStreetMap data (c) OpenStreetMap contributors, ODbL.', 'buildings': [], 'roads': [], 'water': [], 'rail': [], 'industrial': [], 'places': [], 'villages': [[e['tags']['name'], e['lat'], e['lon']] for e in villages]}
for e in buildings:
    t = e['tags']
    if len(e.get('geometry', [])) > 3: out['buildings'].append({'p': g(e), 'n': t.get('name', ''), 'k': t.get('building'), 'l': t.get('building:levels')})
for e in roads: t = e['tags']; out['roads'].append({'p': g(e), 'k': t['highway'], 'b': t.get('bridge', '') == 'yes', 'n': t.get('name', '')})
for e in other:
    t = e['tags']
    if 'geometry' in e:
        if 'waterway' in t: out['water'].append({'p': g(e), 'k': t['waterway']})
        elif t.get('railway') == 'rail': out['rail'].append({'p': g(e)})
        elif t.get('landuse') == 'industrial': out['industrial'].append({'p': g(e)})
    kind = next((t[k] for k in KEYS if k in t), None)
    if kind and 'name' in t and ('lat' in e or 'geometry' in e):
        la, lo = (e['lat'], e['lon']) if 'lat' in e else [sum(p[i] for p in g(e))/len(g(e)) for i in (0, 1)]
        out['places'].append({'at': [la, lo], 'k': kind, 'n': t['name']})
json.dump(out, open(os.path.join(HERE, 'osm', MAP + '_city.json'), 'w', encoding='utf8'), ensure_ascii=False, separators=(',', ':'))
print('MAP', {k: len(v) for k, v in out.items() if k != 'note'}, 'levels known', sum(bool(b['l']) for b in out['buildings']))
