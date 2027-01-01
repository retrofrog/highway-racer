"""Walls, shop fronts and roofs:  blender -b --factory-startup -P blender/town_textures.py
Mostly pale, because every building tints them with its own colour. Four variants side by side. Each wall comes with
<name>_n (relief) and <name>_r (roughness: glass mirrors the sky, plaster does not)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import textures as T
np, noise, write = T.np, T.noise, T.write
rng = np.random.default_rng(12); T.rng = rng
H = 512


class Wall:
    """Colour, height in centimetres and roughness of one 4 m piece of wall. y runs up from the ground."""
    def __init__(w, tone=.92):
        w.a = np.full((H, H, 3), tone)*(1 - .09*noise(H, 1, 30, 1)[..., None]); w.z = noise(H, 20, 200, .4)*.5; w.r = np.full((H, H), .88); w.g = np.zeros((H, H, 3))
        drip = noise(H, 1, 60, .6)[0][None, :]; up = np.linspace(0, 1, H)[:, None]
        w.a *= (1 - .16*np.clip(drip*2 - .9, 0, 1)*up)[..., None]; w.a *= (1 - .30*np.exp(-up*16)*(.6 + .8*noise(H, 2, 20, 1)))[..., None]      # Rain from above, splashes from below.

    def s(w, x0, x1, y0, y1): return np.s_[max(0, round(y0*H)):max(0, round(y1*H)), max(0, round(x0*H)):max(0, round(x1*H))]

    def box(w, x0, x1, y0, y1, c, k=1.0, z=None, r=None):
        q = w.s(x0, x1, y0, y1); w.a[q] = w.a[q]*(1 - k) + np.array(c)*k
        if z is not None: w.z[q] = z
        if r is not None: w.r[q] = r

    def shade(w, x0, x1, y0, y1, dark):          # The shadow that something above throws on the wall.
        q = w.s(x0, x1, y0, y1); n = w.a[q].shape[0]; w.a[q] *= (1 - dark*np.linspace(0, 1, n)**1.5)[:, None, None]

    def window(w, x0, x1, y0, y1, panes=2, curtain=None, bars=False):
        w.box(x0 - .022, x1 + .022, y0 - .03, y1 + .025, (.84, .84, .81), z=3, r=.7); w.box(x0 - .035, x1 + .035, y0 - .05, y0 - .025, (.78, .77, .74), z=7, r=.8); w.shade(x0 - .03, x1 + .03, y0 - .14, y0 - .05, .28)
        q = w.s(x0, x1, y0, y1); n, m = w.a[q].shape[:2]; yy, xx = np.mgrid[0:n, 0:m]/max(n, 1)
        glass = np.array([.07, .10, .13])[None, None] + (yy**1.4)[..., None]*np.array([.16, .22, .28]); streak = np.clip(1 - np.abs((xx - yy*.5) % .55 - .2)*9, 0, 1); glass = glass + streak[..., None]*.07
        if curtain is not None: cover = (np.abs(xx/max(xx.max(), .01) - .5) > .26)[..., None]; glass = np.where(cover, np.array(curtain)*(.55 + .18*np.sin(xx*90))[..., None], glass)
        w.a[q] = glass; w.z[q] = -5; w.r[q] = .10
        for i in range(1, panes): c = x0 + (x1 - x0)*i/panes; w.box(c - .009, c + .009, y0, y1, (.80, .80, .78), z=0, r=.6)
        w.box(x0, x1, y0 + (y1 - y0)*.68, y0 + (y1 - y0)*.68 + .014, (.80, .80, .78), z=0, r=.6)
        if bars:
            for c in np.arange(x0 + .02, x1, .035): w.box(c, c + .006, y0, y1, (.20, .21, .22), z=2, r=.5)
        w.shade(x0, x1, y1 - .07, y1, .55)

    def vent(w, x, y):
        w.shade(x - .01, x + .14, y - .10, y, .35); w.box(x, x + .13, y, y + .10, (.86, .87, .87), z=14, r=.5); cy, cx = np.mgrid[0:H, 0:H]/H; d = np.hypot(cx - x - .05, cy - y - .05); w.a[d < .040] = (.30, .32, .33); w.a[(d < .040) & (np.sin(d*900) > .3)] = (.52, .54, .55)

    def normal(w, strength=.055):
        dx, dy = (np.roll(w.z, -1, 1) - np.roll(w.z, 1, 1))*strength, (np.roll(w.z, -1, 0) - np.roll(w.z, 1, 0))*strength
        v = np.dstack([-dx, -dy, np.ones_like(dx)]); return v/np.linalg.norm(v, axis=2, keepdims=True)*.5 + .5


def shop(i):
    w = Wall(); sign = [(.72, .11, .09), (.10, .29, .56), (.88, .64, .08), (.08, .42, .24)][i]; light = [(.96, .95, .9), (.95, .96, 1), (.12, .10, .08), (.98, .97, .9)][i]
    if i == 0:                                                      # Closed rolling door, a little rusty.
        w.box(.06, .94, 0, .70, (.58, .61, .64), z=-3, r=.45); q = w.s(.06, .94, 0, .70); n, m = w.a[q].shape[:2]; rib = np.sin(np.arange(n)/n*2*np.pi*22)[:, None]; w.z[q] = rib*1.8 - 3; w.a[q] *= (.88 + .12*rib)[..., None]
        rust = np.clip(noise(H, 2, 50, .8)[q]*3 - 1.75, 0, 1)[..., None]*np.linspace(1, .1, n)[:, None, None]; w.a[q] = w.a[q]*(1 - rust*.6) + np.array((.34, .20, .11))*rust*.6; w.box(.46, .54, .05, .08, (.2, .2, .2), z=1)
    else:                                                           # Open, with shelves full of goods.
        w.box(.05, .95, 0, .70, (.085, .075, .07), z=-16, r=.7)
        for y0, y1 in ((.05, .19), (.22, .35), (.38, .50), (.53, .64)):
            w.box(.06, .94, y0 - .012, y0, (.42, .34, .25), z=-8); x = .07
            while x < .91: d = rng.uniform(.022, .060); c = rng.uniform(.12, .80, 3); w.box(x, x + d - .006, y0, y0 + (y1 - y0)*rng.uniform(.55, .95), c, z=-10, r=.5); w.box(x, x + d - .006, y0 + .03, y0 + .045, np.clip(c*1.5 + .1, 0, 1), .8); x += d
        w.g[w.s(.05, .95, .03, .70)] = (.62, .47, .30); w.g *= (w.a*1.7 + .04); w.shade(.05, .95, .5, .70, .45)
        w.box(.40, .60, 0, .17, (.46, .34, .22), z=-2, r=.6); w.box(.39, .61, .165, .19, (.62, .50, .36), z=0, r=.4)                            # Counter.
        if i == 3:                                                  # Striped awning.
            q = w.s(.03, .97, .55, .73); n, m = w.a[q].shape[:2]; stripe = (np.arange(m)//20 % 2)[None, :, None]; w.a[q] = np.where(stripe, (.90, .88, .82), (.78, .24, .12))*np.linspace(.72, 1, n)[:, None, None]; w.z[q] = np.linspace(22, 4, n)[:, None]; w.r[q] = .85; w.g[q] = 0
    w.box(0, 1, .74, .95, sign, z=10, r=.35); w.box(0, 1, .935, .95, np.clip(np.array(sign)*1.35, 0, 1), z=12); w.box(0, 1, .74, .752, np.array(sign)*.6, z=12); x = .17
    while x < .80: d = rng.uniform(.030, .060); w.box(x, x + d - .012, .805, .885, light, z=12, r=.3); x += d                                       # Lettering you cannot read while passing.
    w.g[w.s(.02, .98, .75, .94)] = w.a[w.s(.02, .98, .75, .94)]*.55; w.shade(0, 1, .68, .74, .4)
    for x0, x1 in ((0, .035), (.965, 1)): w.box(x0, x1, 0, .74, (.80, .79, .76), z=6, r=.8)
    w.box(0, 1, 0, .018, (.45, .44, .42), z=8); return w


def upper(i):
    w = Wall()
    if i == 1: w.window(.12, .88, .30, .76, 4, (.80, .74, .62))
    else: w.window(.10, .42, .30, .76, 2, [(.76, .70, .60), None, (.55, .62, .66), (.78, .58, .46)][i]); w.window(.58, .90, .30, .76, 2, None if i == 3 else (.74, .70, .64))
    if i in (0, 3): w.vent(.435, .12)
    if i == 2:                                                      # Balcony with railings and some laundry.
        w.box(.02, .98, .10, .15, (.72, .71, .68), z=24, r=.85); w.shade(0, 1, .02, .10, .45)
        for c in np.arange(.03, .97, .030): w.box(c, c + .007, .15, .33, (.22, .24, .25), z=22, r=.4)
        w.box(.02, .98, .33, .345, (.22, .24, .25), z=23, r=.4)
        for c, col in ((.45, (.75, .25, .22)), (.52, (.85, .84, .80)), (.48, (.25, .38, .60))): w.box(c, c + .045, .20, .33, col, z=23)
    if i == 1: w.box(.945, .965, 0, 1, (.66, .67, .68), z=9, r=.4)                                                                         # Drainpipe.
    w.box(0, 1, .955, 1, (.80, .79, .76), z=9, r=.8); w.shade(0, 1, .87, .955, .30); w.box(0, 1, 0, .012, (.62, .61, .58), z=3); return w


def house(i):
    w = Wall()
    if i in (0, 2):
        c = np.array((.30, .17, .10) if i == 0 else (.20, .30, .34)); w.box(.535, .825, 0, .69, (.80, .79, .76), z=4, r=.8); w.box(.56, .80, 0, .66, c, z=-3, r=.45)
        for x0 in (.585, .69):
            for y0, y1 in ((.05, .28), (.33, .60)): w.box(x0, x0 + .085, y0, y1, c*1.25, z=-1.5, r=.45)
        w.box(.775, .79, .30, .34, (.75, .65, .35), z=3, r=.2); w.shade(.56, .80, .58, .66, .5); w.window(.12, .42, .30, .68, 2, (.72, .66, .58), i == 0)
    elif i == 1: w.window(.14, .46, .30, .70, 2, None, True); w.window(.56, .88, .30, .70, 2, (.66, .70, .62), True)
    else: w.box(.20, .80, .46, .50, (.70, .69, .66), z=5); w.a *= (1 - .10*np.clip(noise(H, 1, 12, 1)*2 - 1, 0, 1))[..., None]
    w.box(0, 1, 0, .10, (.42, .40, .38), .65, z=4, r=.8)
    for x in np.arange(0, 1, .0625): w.box(x, x + .004, 0, .10, (.28, .27, .26), z=1)
    return w


for name, kind in (('town_shop', shop), ('town_upper', upper), ('town_house', house)):
    four = [kind(i) for i in range(4)]; side = lambda f: np.concatenate([f(w) for w in four], 1)
    write(name, side(lambda w: w.a)); write(name + '_n', side(lambda w: w.normal())); write(name + '_r', side(lambda w: w.r))
    if name == 'town_shop': write('town_shop_lit', side(lambda w: w.g))
h = 256; y, x = np.mgrid[0:h, 0:h]/h
rib = .80 + .14*np.sin(x*2*np.pi*24); rust = np.clip(noise(h, 1, 40, .8)*3 - 1.9, 0, 1)[..., None]; metal = np.dstack([rib*(1 - .16*noise(h, 1, 12, 1))]*3); write('town_metal', metal*(1 - rust*.45) + np.array((.42, .26, .15))*rust*.45)
g = np.full((h, h, 3), (.20, .32, .42))*(1 + .5*y[..., None]); cell = np.floor(x*4) + 4*np.floor(y*2); g *= (.86 + .28*rng.random(8)[cell.astype(int)])[..., None]; g[(x*4 % 1 < .03) | (y*2 % 1 < .03)] = (.70, .73, .75); write('town_glass', g)
row = (y*8) % 1; wave = np.cos((x*8 + (np.floor(y*8) % 2)*.5)*2*np.pi); tile = (.58 + .42*row)*(.88 + .12*wave); moss = np.clip(noise(h, 1, 30, .8)*2.4 - 1.4, 0, 1)[..., None]
write('town_roof', np.dstack([tile*(1 - .25*noise(h, 1, 60, .8))]*3)*(1 - moss*.30) + np.array((.30, .33, .22))*moss*.20)
high = row*3 + wave*1.2; v = np.dstack([-(np.roll(high, -1, 1) - np.roll(high, 1, 1))*.5, -(np.roll(high, -1, 0) - np.roll(high, 1, 0)).clip(-1, 1)*.5, np.ones_like(high)]); write('town_roof_n', v/np.linalg.norm(v, axis=2, keepdims=True)*.5 + .5)
c = .60 + .22*(noise(512, 2, 60, 1) - .5) + .10*(noise(512, 60, 200, .3) - .5); yy, xx = np.mgrid[0:512, 0:512]/512; c[((xx*8 % 1) < .02) | ((yy*8 % 1) < .02)] *= .72; write('town_paving', np.dstack([c*1.03, c*.98, c*.90]))


# The same walls at night: some windows are lit, with curtains and a darker bottom.
def lit_of(kind, spots):
    out = []
    for i in range(4):
        a = np.zeros((H, H, 3)); w = Wall()
        for x0, x1, y0, y1 in spots(i):
            if rng.random() < .62:
                q = w.s(x0, x1, y0, y1); n, m = a[q].shape[:2]; yy, xx = np.mgrid[0:n, 0:m]; fall = (.55 + .45*yy/max(n, 1))*(1 - .35*(np.abs(xx/max(m, 1) - .5) > .30)); a[q] = np.array([(1, .78, .45), (1, .88, .66), (.80, .90, 1)][rng.integers(3)])*rng.uniform(.5, 1)*fall[..., None]
                c = (x0 + x1)/2; a[w.s(c - .009, c + .009, y0, y1)] = 0; a[w.s(x0, x1, y0 + (y1 - y0)*.68, y0 + (y1 - y0)*.68 + .014)] = 0
        out.append(a)
    write('town_%s_lit' % kind, np.concatenate(out, 1))


lit_of('upper', lambda i: [(.12, .88, .30, .76)] if i == 1 else [(.10, .42, .30, .76), (.58, .90, .30, .76)])
lit_of('house', lambda i: [(.12, .42, .30, .68)] if i in (0, 2) else [(.14, .46, .30, .70), (.56, .88, .30, .70)] if i == 1 else [])
b = np.zeros((h, h, 3))
for i in range(4):
    for j in range(2):
        if rng.random() < .5: b[int((j/2 + .02)*h):int((j/2 + .48)*h), int((i/4 + .012)*h):int((i/4 + .238)*h)] = np.array([(1, .84, .58), (.86, .93, 1)][rng.integers(2)])*rng.uniform(.35, .9)
write('town_glass_lit', b)
