"""Downloads the real height of the ground along a route:  blender -b --factory-startup -P blender/fetch_height.py -- <map id>
Only needed after fetch_map.py, or after changing where a route starts. Uses the public Open-Meteo elevation service
(Copernicus DEM, 90 m grid). Output: blender/osm/<map>_height.json, metres above the sea every 120 m."""
import json, os, sys, time, urllib.request
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import math
import numpy as np
import route as R

at = np.arange(0, R.sd[-1] + 1, 120.0)
x, y = np.interp(at, R.sd, R.p[:, 0]), np.interp(at, R.sd, R.p[:, 1])
lat, lon = R.lat0 + y/110574, R.lon0 + x/(111320*math.cos(math.radians(R.lat0))); high = []
for i in range(0, len(at), 90):
    url = 'https://api.open-meteo.com/v1/elevation?latitude=%s&longitude=%s' % (','.join('%.5f' % v for v in lat[i:i+90]), ','.join('%.5f' % v for v in lon[i:i+90]))
    with urllib.request.urlopen(urllib.request.Request(url, None, {'User-Agent': 'highway-racer-route-tool/1.0'}), timeout=40) as r: high += json.load(r)['elevation']
    time.sleep(1.5)
extra = {}
if R.MARK.get('place'):                                # The ground the landmark stands on.
    with urllib.request.urlopen(urllib.request.Request('https://api.open-meteo.com/v1/elevation?latitude=%.5f&longitude=%.5f' % tuple(R.MARK['place']), None, {'User-Agent': 'highway-racer-route-tool/1.0'}), timeout=40) as r: extra['landmark'] = json.load(r)['elevation'][0]
json.dump({**extra, 'note': 'Heights from Open-Meteo.com, Copernicus DEM GLO-90', 'every': 120, 'metres': high}, open(os.path.join(R.ROOT, 'blender', 'osm', R.MAP + '_height.json'), 'w'))
print('HEIGHT %s: %d points, %.0f to %.0f m, starts at %.0f, ends at %.0f' % (R.MAP, len(high), min(high), max(high), high[0], high[-1]))
