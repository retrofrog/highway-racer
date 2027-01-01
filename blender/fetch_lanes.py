"""Downloads what the road itself is like: lanes, width, one-way or not, and the road on the other side of a median.
    blender -b --factory-startup -P blender/fetch_lanes.py -- <map id>      (after fetch_map.py)
Output: blender/osm/<map>_lanes.json, every street within 45 m of the route with its OpenStreetMap tags (ODbL)."""
import json, math, os, sys, time, urllib.error, urllib.parse, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MAP = sys.argv[-1]
KEEP = ('highway', 'name', 'lanes', 'lanes:forward', 'lanes:backward', 'width', 'oneway', 'junction', 'bridge', 'tunnel', 'layer', 'maxspeed', 'surface', 'sidewalk', 'shoulder', 'dual_carriageway', 'lit')
route = json.load(open(os.path.join(ROOT, 'blender', 'osm', MAP + '_route.json'), encoding='utf8'))['routes'][0]['geometry']['coordinates']
pts, last = [], None
for lon, lat in route:                                  # A point every 60 m is enough to search round.
    if last is None or math.hypot((lon - last[0])*111000, (lat - last[1])*111000) > 60: pts.append('%.5f,%.5f' % (lat, lon)); last = (lon, lat)
ways = {}
for i in range(0, len(pts), 110):
    q = '[out:json][timeout:60];way(around:45,%s)[highway~"^(motorway|trunk|primary|secondary|tertiary|unclassified|residential|living_street|service)(_link)?$"];out tags geom;' % ','.join(pts[max(0, i - 1):i + 110])
    for wait in (30, 60, 90, None):
        try:
            r = urllib.request.urlopen(urllib.request.Request('https://overpass-api.de/api/interpreter', urllib.parse.urlencode({'data': q}).encode(), {'User-Agent': 'highway-racer-route-tool/1.0'}), timeout=90); got = json.load(r)['elements']; break
        except urllib.error.HTTPError as e:
            if e.code not in (429, 504) or wait is None: raise
            time.sleep(wait)
    for w in got: ways[w['id']] = {'t': {k: v for k, v in w['tags'].items() if k in KEEP}, 'p': [[round(g['lat'], 6), round(g['lon'], 6)] for g in w['geometry']]}
    time.sleep(6)
json.dump({'note': 'From OpenStreetMap contributors, ODbL', 'ways': list(ways.values())}, open(os.path.join(ROOT, 'blender', 'osm', MAP + '_lanes.json'), 'w', encoding='utf8'), ensure_ascii=False)
print('LANES', MAP, len(ways), 'streets')
