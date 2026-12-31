"""Seamless textures:  blender -b --factory-startup -P blender/textures.py"""
import os
import bpy
import numpy as np

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'textures')
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(3)


def noise(n, low, high, slope=1.0):
    """Tileable noise containing only features between `low` and `high` cycles per tile. 0..1"""
    f = np.fft.fftfreq(n) * n
    r = np.hypot(*np.meshgrid(f, f))
    band = np.where((r >= low) & (r <= high), 1 / np.maximum(r, 1) ** slope, 0)
    x = np.fft.ifft2(np.fft.fft2(rng.standard_normal((n, n))) * band).real
    x = (x - x.mean()) / x.std()
    return np.clip(x * .2 + .5, 0, 1)


def write(name, a):
    h, w = a.shape[:2]
    if a.ndim == 2: a = np.repeat(a[..., None], 3, 2)
    px = np.ones((h, w, 4), np.float32); px[..., :3] = np.clip(a, 0, 1)
    img = bpy.data.images.new(name, w, h)
    img.colorspace_settings.name = 'Non-Color'
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = os.path.join(OUT, name + '.png'); img.file_format = 'PNG'; img.save()
    print('TEXTURE', name)


def smooth(a, lo, hi):
    t = np.clip((a - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


# Asphalt: 8 m per tile, small stones in dark binder.
n = 1024
stones = noise(n, 90, 420, .2)
height = stones * .8 + noise(n, 4, 60, 1) * .35
dx, dy = (np.roll(height, -1, 1) - np.roll(height, 1, 1)), (np.roll(height, -1, 0) - np.roll(height, 1, 0))
nrm = np.dstack([-dx * 2.2, -dy * 2.2, np.ones_like(dx)])
nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
write('asphalt_normal', nrm * .5 + .5)
tone = .20 + (stones - .5) * .20 + (noise(n, 1, 12, 1) - .5) * .10
write('asphalt_albedo', np.dstack([tone, tone * 1.0, tone * 1.05]))
# Puddles: one tile covers a 40 m chunk. Grey = depth, so wetness can move the shoreline.
write('puddles', noise(512, 2, 22, 1.7))
# Clouds for the sky, and grass.
write('clouds', noise(512, 2, 90, 1.75))
g = noise(512, 3, 200, .6); g2 = noise(512, 1, 8, 1)
write('grass', np.dstack([.20 + g * .16 + g2 * .10, .25 + g * .20 + g2 * .04, .10 + g * .09]))

# Building facade: 8 x 8 windows. A second image holds the lit windows.
c = 64; N = c * 8
wall = np.zeros((N, N, 3)); lit = np.zeros((N, N, 3))
yy, xx = np.mgrid[0:c, 0:c] / c
win = (smooth(xx, .12, .15) * smooth(1 - xx, .12, .15) * smooth(yy, .22, .25) * smooth(1 - yy, .14, .17))
mull = 1 - (np.abs(xx - .5) < .02)
win = win * mull
for j in range(8):
    for i in range(8):
        glass = np.array([.07, .09, .13]) * rng.uniform(.7, 1.5)
        base = np.array([.62, .60, .58]) * (.88 + .12 * (yy > .10))[..., None]
        s = np.s_[j*c:(j+1)*c, i*c:(i+1)*c]
        wall[s] = base * (1 - win[..., None]) + glass * win[..., None]
        if rng.random() < .42:
            tint = [(1, .74, .40), (1, .85, .62), (.75, .88, 1)][rng.choice(3, p=[.55, .33, .12])]
            glow = win * rng.uniform(.35, 1) * (.65 + .35 * yy)
            lit[s] = glow[..., None] * np.array(tint)
write('facade', wall); write('facade_lit', lit)
