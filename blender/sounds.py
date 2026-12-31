"""Synthesises every sound:  blender -b --factory-startup -P blender/sounds.py
Loops are filtered in a circle, so their end joins their start without a click."""
import os, wave
import numpy as np

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'sounds')
os.makedirs(OUT, exist_ok=True)
SR = 44100
rng = np.random.default_rng(11)


def save(name, x, peak=.8, loop=False):
    x = x - x.mean()
    x = x / np.abs(x).max() * peak
    if not loop:
        n = min(len(x)//4, 400); x[-n:] *= np.linspace(1, 0, n); x[:60] *= np.linspace(0, 1, 60)
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(SR)
        f.writeframes((x*32767).astype('<i2').tobytes())
    seam = abs(x[0] - x[-1]) / (np.abs(np.diff(x)).max() + 1e-9)
    print('SOUND %-12s %.2fs rms %.3f%s' % (name, len(x)/SR, np.sqrt((x**2).mean()), ' seam %.2f' % seam if loop else ''))


def shape(x, gain):
    """Filter in a circle with gain(frequency)."""
    f = np.fft.rfftfreq(len(x), 1/SR)
    return np.fft.irfft(np.fft.rfft(x)*gain(f), len(x))


def band(lo, hi, order=2):
    return lambda f: 1/np.sqrt(1 + (lo/np.maximum(f, 1))**(2*order))/np.sqrt(1 + (f/hi)**(2*order))


def noise(sec, lo, hi, order=2):
    x = shape(rng.standard_normal(int(sec*SR)), band(lo, hi, order))
    return x/x.std()


def wobble(n, cycles, depth):
    """Slow variation that also loops."""
    t = np.arange(n)/n*2*np.pi
    return 1 + depth*sum(np.sin(t*c + rng.uniform(0, 6))/len(cycles) for c in cycles)


def engine(name, cycle_hz, sec, bright, fire, lag=None, deep=1.0, rough=.07, rasp=.30, whine=0.0):
    """One engine loop. `fire`: strength of each cylinder in firing order; uneven ones burble. `lag`: how late each fires."""
    n, cycles, k_ = int(sec*SR), round(cycle_hz*sec), len(fire); hits = np.zeros(n); lag = lag or [0]*k_
    for c in range(cycles):
        for k in range(k_):
            hits[int((c + (k + lag[k])/k_)/cycles*n) % n] += fire[k]*rng.uniform(1 - rough, 1 + rough)
    pipes = [(75/deep, 1.0*deep, 40), (150/deep, .9, 55), (270, .75, 80), (480, .5*bright, 140), (950, .32*bright, 300), (2100, .16*bright, 800)]
    body = shape(hits, lambda f: sum(a/(1 + ((f - c)/w)**2) for c, a, w in pipes)); body /= body.std()
    gate = shape(hits, lambda f: 1/(1 + (f/220)**2)); gate = np.clip(gate/gate.max(), 0, 1)
    x = body + noise(sec, 500, 3800)*gate*rasp*bright
    if whine: t = np.arange(n)/SR; h = round(cycle_hz*sec*k_*2.5)/sec; x += whine*(np.sin(2*np.pi*h*t) + .4*np.sin(4*np.pi*h*t))
    save(name, np.tanh(x*.75), .8, True)


# Recorded at 2400 and 5400 rpm: 20 and 45 cycles a second.
V8 = dict(fire=[1, .80, .94, .72, .98, .84, .90, .76], lag=[0, .05, -.04, .06, 0, -.05, .04, -.03])
ENGINES = {
    'sedan': dict(fire=[1, .93, .97, .90], rasp=.20),                                             # Four in line, plain.
    'angkot': dict(fire=[1, .72, .95, .68], lag=[0, .10, 0, -.08], rough=.16, rasp=.45, whine=.16),    # Tired four with a big turbo.
    'suv': dict(fire=[1, .88, .96, .84, .98, .86], lag=[0, .10, 0, .10, 0, .10], deep=1.35, rough=.12, rasp=.38),  # Lazy V6.
    'sport': dict(fire=[1, .96, .98, .95, .99, .97], rough=.03, rasp=.26),                             # Straight six, smooth howl.
    'gt': dict(**V8, whine=.05),
    'hyper': dict(fire=[1, .97, .99, .96, 1, .98, .97, .99, .96, .98], rough=.02, rasp=.34, whine=.07),   # Ten cylinders, screaming.
}
BRIGHT = {'sedan': .8, 'angkot': .9, 'suv': .75, 'sport': 1.35, 'gt': 1.1, 'hyper': 1.7}
for car_, spec in ENGINES.items():
    engine('engine_%s_low' % car_, 20, 2.0, .65*BRIGHT[car_], **spec); engine('engine_%s_high' % car_, 45, 2.0, 1.2*BRIGHT[car_], **spec)
n4 = int(4*SR)
save('wind', noise(4, 180, 900, 1)*wobble(n4, (3, 5, 11), .35), .7, True)
save('road', (noise(4, 40, 160) + .45*noise(4, 1800, 6500, 1))*wobble(n4, (2, 7), .15), .7, True)
n2 = int(2*SR); t2 = np.arange(n2)/SR
flutter = 1 + .35*np.sin(2*np.pi*38*t2)*wobble(n2, (3, 5), .5)
save('nitro_loop', np.tanh((noise(2, 250, 2600, 1) + .5*noise(2, 50, 140))*flutter*.7) + .10*np.sin(2*np.pi*1240*t2), .8, True)
grit = np.clip(noise(2, 10, 60), 0, None)
save('scrape', noise(2, 900, 5200)*(.4 + grit) + .5*noise(2, 2350, 2500, 4)*(.3 + grit), .7, True)
save('skid', noise(2, 850, 1150, 4)*wobble(n2, (9, 14, 23), .5) + .35*noise(2, 1900, 2400, 3) + .3*noise(2, 3000, 8000, 1), .6, True)


def sweep(sec, path, env, width=.45):
    """Noise whose pitch follows path(0..1)."""
    n = int(sec*SR); u = np.linspace(0, 1, n); out = np.zeros(n)
    for c in np.geomspace(120, 9000, 20):
        out += noise(sec, c*.85, c*1.18, 3)*np.exp(-(np.log(c/path(u))/width)**2)
    return out*env(u)


bell = lambda peak, a, b: (lambda u: np.where(u < peak, (u/peak)**a, ((1 - u)/(1 - peak))**b))
save('whoosh', sweep(.55, lambda u: 1900*(1 - .72*u), bell(.32, 2, 1.8), .7), .8)
n = int(.9*SR); t = np.arange(n)/SR
thump = np.sin(2*np.pi*(48*t + 60/9*(1 - np.exp(-9*t))))*np.exp(-6*t)
save('nitro_start', sweep(.9, lambda u: 350*(1 + 9*u**.6), lambda u: np.exp(-2.6*u)*np.minimum(1, u*40), .8)*.5 + thump*2.2, .9)
n = int(1.9*SR); t = np.arange(n)/SR
hit = noise(1.9, 60, 2400, 2)*np.exp(-9*t) + 2.0*np.sin(2*np.pi*(42*t + 5*(1 - np.exp(-14*t))))*np.exp(-7*t)
metal = sum(np.sin(2*np.pi*f*t + rng.uniform(0, 6))*np.exp(-d*t)*a for f, d, a in
            [(187, 5, .5), (311, 6, .5), (523, 7, .4), (846, 8, .3), (1390, 10, .25), (2210, 12, .2)])
glass = np.zeros(n)
for _ in range(46):
    s = int(rng.uniform(.05, 1.1)**1.2*SR); m = min(n - s, int(.12*SR)); q = np.arange(m)/SR
    glass[s:s+m] += np.sin(2*np.pi*rng.uniform(2800, 8200)*q)*np.exp(-q*rng.uniform(35, 90))*rng.uniform(.05, .3)
save('crash', np.tanh((hit*.9 + metal*.8 + glass*.9)*1.1), .95)
n = int(.5*SR); t = np.arange(n)/SR
ding = sum(np.where(t > s, np.sin(2*np.pi*f*(t - s))*np.exp(-9*(t - s)), 0) + .25*np.where(t > s, np.sin(4*np.pi*f*(t - s))*np.exp(-14*(t - s)), 0)
           for s, f in ((0, 880), (.07, 1318.5)))
save('near_miss', ding, .6)
n = int(.7*SR); t = np.arange(n)/SR
tone = sum(np.sin(2*np.pi*f*k*t)/k**1.1 for f in (392, 494) for k in range(1, 9))
save('horn', np.tanh(tone*.7)*np.minimum(1, t*60)*np.minimum(1, (.7 - t)*14), .6)
stones = np.clip(noise(2, 18, 120), 0, None)**1.5
save('gravel', noise(2, 50, 260, 1)*(.6 + .5*stones) + .8*noise(2, 700, 4200, 1)*stones, .75, True)
# ---- weather, turbo, gear changes, menus and money
drops = np.zeros(int(4*SR)); at_ = rng.integers(0, len(drops), 5200); drops[at_] = rng.uniform(.2, 1, 5200)**3
save('rain', noise(4, 900, 7000, 1)*.5 + shape(drops, band(1200, 6000))*26, .6, True)
save('turbo', np.sin(2*np.pi*2400*t2 + .5*np.sin(2*np.pi*11*t2)) + .35*np.sin(2*np.pi*4800*t2) + .30*noise(2, 2000, 5200), .5, True)
ts = lambda sec: np.arange(int(sec*SR))/SR
t = ts(.42); save('blowoff', sweep(.42, lambda u: 3600*(1 - .62*u), lambda u: np.minimum(1, u*30)*np.exp(-3.2*u), .5)*(1 + .55*np.sin(2*np.pi*31*t[:int(.42*SR)])), .7)
t = ts(.16); save('shift', np.sin(2*np.pi*(70*t + 3*(1 - np.exp(-60*t))))*np.exp(-t*30) + .6*noise(.16, 700, 5000)*np.exp(-t*75), .7)
t = ts(.05); save('click', np.sin(2*np.pi*1150*t)*np.exp(-t*95) + .25*noise(.05, 2500, 9000)*np.exp(-t*160), .5)
ring = lambda sec, notes, k, over=(1, 2, 3.01): sum(np.where(ts(sec) >= s, sum(np.sin(2*np.pi*f*o*(ts(sec) - s))*np.exp(-k*o**.6*(ts(sec) - s))/o**1.3 for o in over), 0)*g for s, f, g in notes)
save('select', ring(.30, [(0, 659.3, 1), (.055, 987.8, .9)], 13), .55)
save('refuse', ring(.35, [(0, 196, 1), (.11, 155.6, 1)], 12, (1, 2, 3, 4)), .55)
save('checkpoint', ring(1.0, [(0, 587.3, 1), (.09, 880, 1), (.18, 1174.7, .9)], 5.5), .6)
t = ts(.95); coins = sum(np.where(t >= s, np.sin(2*np.pi*f*(t - s))*np.exp(-16*(t - s)), 0) for s, f in zip(np.sort(rng.uniform(.05, .5, 12)), rng.uniform(2600, 5200, 12)))
save('cash', ring(.95, [(.0, 1318.5, .9), (.10, 1760, 1)], 6, (1, 2.4, 3.9)) + .35*coins + .3*noise(.95, 2000, 9000)*np.exp(-t*60), .6)


def brass(sec, f, bright):
    t = ts(sec); e = np.minimum(1, t*30)*np.minimum(1, (sec - t)*7)
    return sum(np.sin(2*np.pi*f*h*t + .1*h*np.sin(2*np.pi*5.5*t))/h/np.sqrt(1 + (f*h/(500 + bright*e))**4) for h in range(1, 14))*e


def fanfare(notes, sec):
    x = np.zeros(int(sec*SR))
    for at, length, midis in notes:
        for m in midis:
            y = brass(length, 440*2**((m - 69)/12), 2600); i = int(at*SR); x[i:i + len(y)] += y[:len(x) - i]
    d = int(.11*SR); wet = x.copy()
    for k in range(1, 6): wet[d*k:] += x[:-d*k]*.42**k
    return wet


save('medal', fanfare([(0, .16, (62, 66, 69)), (.17, .16, (62, 66, 69)), (.34, .16, (62, 66, 69)), (.51, .42, (67, 71, 74)), (.95, .42, (69, 73, 76)), (1.38, 1.5, (62, 69, 74, 78))], 3.3), .7)
save('finish', fanfare([(0, .22, (62, 65, 69)), (.24, .22, (65, 69, 72)), (.48, 1.1, (67, 71, 74))], 2.0), .65)
# Added last, so the random numbers behind every older sound stay the same. A small four with a raspy intake, revving high.
hachi = dict(fire=[1, .90, .97, .87], lag=[0, .03, 0, -.03], deep=.82, rough=.05, rasp=.48)
engine('engine_hachi_low', 20, 2.0, .80, **hachi); engine('engine_hachi_high', 45, 2.0, 1.75, **hachi)
