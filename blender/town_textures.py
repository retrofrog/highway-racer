"""Walls, shop fronts and roofs:  blender -b --factory-startup -P blender/town_textures.py
Mostly pale, because every building tints them with its own colour. Four variants side by side."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import textures as T
np, noise, write, rng = T.np, T.noise, T.write, T.rng
H = 256


def blank(v=.92):
    a = np.full((H, H, 3), v); a *= (1 - .10*(noise(H, 1, 30, 1)[..., None])); a[:14] *= .72      # Damp stain near the ground.
    return a


def rect(a, x0, x1, y0, y1, c, k=1.0):
    s = np.s_[int(y0*H):int(y1*H), int(x0*H):int(x1*H)]; a[s] = a[s]*(1 - k) + np.array(c)*k


def window(a, x0, x1, y0, y1, lit=None):
    rect(a, x0 - .02, x1 + .02, y0 - .025, y1 + .025, (.80, .80, .78)); rect(a, x0, x1, y0, y1, (.10, .13, .17))
    rect(a, x0, x1, y0 + (y1 - y0)*.55, y1, (.24, .30, .36)); m = (x0 + x1)/2; rect(a, m - .008, m + .008, y0, y1, (.75, .75, .73))


def shop(i):
    a = blank(); glow = np.zeros((H, H, 3)); sign = [(.80, .12, .10), (.10, .32, .62), (.95, .72, .10), (.08, .48, .26)][i]
    rect(a, 0, 1, .74, .95, sign); rect(a, .18, .82, .81, .88, (.96, .95, .9)); rect(a, 0, 1, .71, .74, (.3, .3, .3))
    if i == 0:                                                      # Closed rolling door.
        rect(a, .06, .94, 0, .70, (.56, .60, .64))
        for y in np.arange(.02, .70, .035): rect(a, .06, .94, y, y + .012, (.40, .44, .48))
    else:                                                           # Open, with goods inside.
        rect(a, .05, .95, 0, .70, (.13, .11, .10))
        for y in ((.06, .20), (.26, .38), (.44, .54)):
            for x in np.arange(.09, .90, .055): rect(a, x, x + .043, y[0], y[0] + (y[1] - y[0])*rng.uniform(.5, 1), rng.uniform(.18, .75, 3))
        rect(glow, .05, .95, .04, .70, (.55, .42, .26)); glow *= a*1.6
        if i == 3: rect(a, .05, .95, .52, .70, (.85, .35, .15)); rect(glow, .05, .95, .5, .7, (0, 0, 0))
    rect(a, 0, .035, 0, .72, (.78, .77, .74)); rect(a, .965, 1, 0, .72, (.78, .77, .74))
    return a, glow


def upper(i):
    a = blank()
    if i == 1: window(a, .12, .88, .28, .74)
    else: window(a, .10, .42, .28, .74); window(a, .58, .90, .28, .74)
    if i in (0, 3): rect(a, .44, .56, .12, .24, (.85, .86, .86)); rect(a, .46, .54, .14, .22, (.35, .37, .38))      # Air conditioner.
    rect(a, 0, 1, .96, 1, (.74, .73, .70)); return a


def house(i):
    a = blank()
    if i in (0, 2): rect(a, .56, .80, 0, .66, (.32, .20, .13) if i == 0 else (.24, .32, .36)); window(a, .12, .42, .30, .68)
    elif i == 1: window(a, .14, .46, .30, .70); window(a, .56, .88, .30, .70)
    rect(a, 0, 1, 0, .10, (.45, .44, .42), .6); return a


sh = [shop(i) for i in range(4)]
write('town_shop', np.concatenate([s[0] for s in sh], 1)); write('town_shop_lit', np.concatenate([s[1] for s in sh], 1))
write('town_upper', np.concatenate([upper(i) for i in range(4)], 1)); write('town_house', np.concatenate([house(i) for i in range(4)], 1))
y, x = np.mgrid[0:H, 0:H]/H
rib = .80 + .14*np.sin(x*2*np.pi*24); write('town_metal', np.dstack([rib*(1 - .16*noise(H, 1, 12, 1))]*3))
g = np.full((H, H, 3), (.22, .34, .44))*(1 + .5*y[..., None]); g[(x*4 % 1 < .03) | (y*2 % 1 < .03)] = (.75, .78, .8); write('town_glass', g)
row = (y*8) % 1; tile = (.66 + .34*row)*(.90 + .10*np.cos((x*8 + (np.floor(y*8) % 2)*.5)*2*np.pi)); write('town_roof', np.dstack([tile*(1 - .22*noise(H, 1, 40, .8))]*3))
c = .60 + .22*(noise(512, 2, 60, 1) - .5) + .10*(noise(512, 60, 200, .3) - .5); write('town_paving', np.dstack([c*1.03, c*.98, c*.90]))
# The same walls at night: some windows are lit.
def lit_of(kind, spots):
    out = []
    for i in range(4):
        a = np.zeros((H, H, 3))
        for x0, x1, y0, y1 in spots(i):
            if rng.random() < .62: rect(a, x0, x1, y0, y1, [(1, .78, .45), (1, .88, .66), (.80, .90, 1)][rng.integers(3)] * np.array([rng.uniform(.5, 1)]*3))
        out.append(a)
    write('town_%s_lit' % kind, np.concatenate(out, 1))


lit_of('upper', lambda i: [(.12, .88, .28, .74)] if i == 1 else [(.10, .42, .28, .74), (.58, .90, .28, .74)])
lit_of('house', lambda i: [(.12, .42, .30, .68)] if i in (0, 2) else [(.14, .46, .30, .70), (.56, .88, .30, .70)] if i == 1 else [])
b = np.zeros((H, H, 3))
for i in range(4):
    for j in range(2):
        if rng.random() < .5: rect(b, i/4 + .012, i/4 + .238, j/2 + .02, j/2 + .48, np.array([(1, .84, .58), (.86, .93, 1)][rng.integers(2)])*rng.uniform(.35, .9))
write('town_glass_lit', b)
