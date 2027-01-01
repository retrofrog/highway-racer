"""Composes and plays every song:  blender -b --factory-startup -P blender/music.py -- <song> [<song> ...]
Songs: menu sakura savanna canyon tropic pines snow autumn fjord night alpine. All notes are written here; nothing is sampled.
Each song becomes two files of equal length that the game plays together:
  music/<song>_base.ogg   chords, bass, light beat: always heard
  music/<song>_drive.ogg  full drums, runs and melody: fades in with speed
Notes and echoes wrap round the end, so the songs loop without a gap."""
import os, sys
import numpy as np
import aud

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SR = 44100
rng = np.random.default_rng(8)
hz = lambda midi: 440.0*2**((midi - 69)/12)
CACHE = {}


# ---------------------------------------------------------------- instruments
def env(n, attack, release):
    e = np.ones(n); a, r = max(1, int(attack*SR)), max(1, int(release*SR))
    a, r = min(a, n), min(r, n); e[:a] *= np.linspace(0, 1, a); e[-r:] *= np.linspace(1, 0, r)**1.5
    return e


def saw(f, t, open_, most=26):
    """Band-limited saw. `open_` is the filter cutoff in Hz over time."""
    out = np.zeros_like(t)
    for h in range(1, most + 1):
        if f*h > 15000: break
        out += np.sin(2*np.pi*f*h*t + h*.7)/h/np.sqrt(1 + (f*h/open_)**4)
    return out


def bass(f, d):
    t = np.arange(int(d*SR))/SR; x = saw(f, t, 180 + 1500*np.exp(-t*11), 18) + .8*np.sin(2*np.pi*f*t)
    return np.tanh(x*.9)*env(len(t), .004, .04)


def reese(f, d):
    t = np.arange(int(d*SR))/SR; w = 420 + 330*np.sin(2*np.pi*.9*t - 1)
    x = saw(f*.994, t, w, 16) + saw(f*1.006, t, w, 16) + 1.1*np.sin(2*np.pi*f*t)
    return np.tanh(x*.8)*env(len(t), .008, .05)


def pad(f, d):
    t = np.arange(int(d*SR))/SR; w = 700 + 500*np.sin(np.pi*t/d)
    return sum(saw(f*c, t, w, 12) for c in (.994, 1, 1.0065))*env(len(t), .35, .6)*.4


def pluck(f, d):
    t = np.arange(int(max(d, .35)*SR))/SR
    return saw(f, t, 500 + 5200*np.exp(-t*16), 20)*np.exp(-t*7)*env(len(t), .002, .05)


def lead(f, d):
    t = np.arange(int(d*SR))/SR; bend = f*(1 + .0045*np.sin(2*np.pi*5.4*t)*np.clip(t*4 - .8, 0, 1)); ph = np.cumsum(bend)/SR; out = np.zeros(len(t))
    for c in (.993, 1, 1.007):
        for h in range(1, 15):
            if f*h > 12000: break
            out += np.sin(2*np.pi*ph*c*h + h)/h/np.sqrt(1 + (f*h/3400)**2)
    return out*.42*env(len(t), .012, .09)


def keys(f, d):
    t = np.arange(int(max(d, .7)*SR))/SR
    x = np.sin(2*np.pi*f*t + 1.6*np.exp(-t*5)*np.sin(2*np.pi*f*t)) + .25*np.sin(2*np.pi*f*4*t)*np.exp(-t*14)
    return x*np.exp(-t*2.2)*env(len(t), .003, .2)


def piano(f, d):
    t = np.arange(int(max(d, .6)*SR))/SR; out = np.zeros(len(t))
    for h in range(1, 14):
        g = f*h*np.sqrt(1 + .0004*h*h)
        if g > 12000: break
        out += np.sin(2*np.pi*g*t + h)*np.exp(-t*(1.8 + .75*h))/h**.9
    return out*env(len(t), .002, .15)


def bell(f, d):
    t = np.arange(int(1.6*SR))/SR
    return sum(a*np.sin(2*np.pi*f*r*t)*np.exp(-t*k) for r, a, k in ((1, 1, 3), (2.01, .5, 4.5), (3.98, .28, 8), (6.8, .12, 14)))*env(len(t), .002, .2)


def metal(f, d):
    """Bronze key of a Balinese metallophone. Two slightly different tunings beat against each other."""
    t = np.arange(int(1.1*SR))/SR; out = np.zeros(len(t))
    for det in (-3.1, 3.1):
        for r, a, k in ((1, 1, 4.2), (2.72, .52, 7), (5.25, .30, 12), (8.6, .16, 22)): out += a*np.sin(2*np.pi*(f*r + det)*t + r)*np.exp(-t*k)
    hit = rng.standard_normal(len(t))*np.exp(-t*240)*.6
    return (out*.6 + hit)*env(len(t), .001, .2)


def gong(f, d):
    t = np.arange(int(5.5*SR))/SR; wob = 1 + .28*np.sin(2*np.pi*1.7*t)
    return sum(a*np.sin(2*np.pi*f*r*t + r)*np.exp(-t*k) for r, a, k in ((1, 1, .55), (1.51, .35, .9), (2.03, .45, 1.1), (2.74, .22, 1.8), (4.1, .12, 3)))*wob*env(len(t), .012, 1)


# ---------------------------------------------------------------- drums
def hiss(sec, lo, hi):
    n = int(sec*SR); f = np.fft.rfftfreq(n, 1/SR); x = np.fft.rfft(rng.standard_normal(n))/np.sqrt(1 + (lo/np.maximum(f, 1))**6)/np.sqrt(1 + (f/hi)**6)
    x = np.fft.irfft(x, n); return x/np.abs(x).max()


def drum(kind):
    T = lambda s: np.arange(int(s*SR))/SR
    if kind == 'kick': t = T(.32); return np.tanh(1.7*np.sin(2*np.pi*(47*t + 95/32*(1 - np.exp(-32*t))))*np.exp(-t*9)) + .25*hiss(.32, 2000, 9000)*np.exp(-t*220)
    if kind == 'snare': t = T(.28); return .75*hiss(.28, 900, 9000)*np.exp(-t*17) + .7*np.sin(2*np.pi*(185*t + 2*(1 - np.exp(-40*t))))*np.exp(-t*22)
    if kind == 'clap': t = T(.30); e = sum(np.exp(-np.clip(t - o, 0, 9)*95)*(t >= o) for o in (0, .011, .023)) + .6*np.exp(-np.clip(t - .03, 0, 9)*17)*(t >= .03); return .55*hiss(.30, 900, 7000)*e
    if kind == 'hat': t = T(.07); return .5*hiss(.07, 7500, 16000)*np.exp(-t*62)
    if kind == 'open': t = T(.30); return .42*hiss(.30, 6500, 15000)*np.exp(-t*11)
    if kind == 'rim': t = T(.06); return .7*np.sin(2*np.pi*1750*t)*np.exp(-t*90) + .3*hiss(.06, 2500, 9000)*np.exp(-t*130)
    if kind == 'crash': t = T(2.4); return .5*hiss(2.4, 4200, 15000)*np.exp(-t*2.1)
    if kind == 'low': t = T(.34); return .95*np.sin(2*np.pi*(92*t + 34/22*(1 - np.exp(-22*t))))*np.exp(-t*11)          # Kendang, open stroke.
    if kind == 'high': t = T(.16); return .75*np.sin(2*np.pi*(265*t + 70/45*(1 - np.exp(-45*t))))*np.exp(-t*26) + .25*hiss(.16, 1500, 7000)*np.exp(-t*80)
    if kind == 'shaker': t = T(.09); return .3*hiss(.09, 5000, 12000)*np.sin(np.pi*np.clip(t/.09, 0, 1))
    if kind == 'ceng': t = T(.20); return .4*hiss(.20, 3200, 14000)*np.exp(-t*20) + .15*np.sin(2*np.pi*3130*t)*np.exp(-t*24)


class Track:
    def __init__(self, bpm, bars):
        self.step, self.bars = 60/bpm/4*SR, bars; self.n = int(round(bars*16*self.step))
        self.bus = {k: np.zeros((2, self.n)) for k in ('base', 'base_pump', 'drive', 'drive_pump', 'base_room', 'drive_room')}
        self.kicks = []

    def put(self, bus, at, x, vel=1.0, pan=0.0, room=0.0):
        """Adds a sound at a step (sixteenths from the start), wrapping round the end."""
        i = int(round(at*self.step)) % self.n; L, Rr = np.cos((pan + 1)*np.pi/4)*1.41, np.sin((pan + 1)*np.pi/4)*1.41
        for part, off in ((x[:self.n - i], i), (x[self.n - i:], 0)):
            if len(part):
                for c, g in ((0, L), (1, Rr)):
                    self.bus[bus][c, off:off + len(part)] += part*vel*g
                    if room: self.bus[bus.split('_')[0] + '_room'][c, off:off + len(part)] += part*vel*g*room

    def note(self, bus, at, length, midi, inst, vel=1.0, pan=0.0, room=0.0):
        key = (inst.__name__, round(midi, 3), round(length, 3))
        if key not in CACHE: CACHE[key] = inst(hz(midi), length*self.step/SR)
        self.put(bus, at, CACHE[key], vel, pan, room)

    def hit(self, bus, at, kind, vel=1.0, pan=0.0, room=0.0):
        if kind not in CACHE: CACHE[kind] = drum(kind)
        self.put(bus, at, CACHE[kind], vel, pan, room)
        if kind == 'kick': self.kicks.append(at)

    def finish(self, name, pump=.55, room=1.9, wet=.55, drive=1.0, low=.74, high=1.75):
        t = np.arange(self.n)/SR; duck = np.ones(self.n)
        for k in self.kicks:
            i = int(round(k*self.step)) % self.n; m = min(int(.34*SR), self.n - i); duck[i:i+m] = np.minimum(duck[i:i+m], 1 - pump*np.exp(-np.arange(m)/SR/.085))
        ir = rng.standard_normal((2, int(room*2*SR)))*np.exp(-np.arange(int(room*2*SR))/SR*(5.0/room)); tail = np.zeros((2, self.n)); tail[:, :ir.shape[1]] = ir
        f = np.fft.rfftfreq(self.n, 1/SR); R = np.fft.rfft(tail)/np.sqrt(1 + (220/np.maximum(f, 1))**4)/np.sqrt(1 + (f/5200)**4); R /= np.sqrt((ir**2).sum()/2)
        stems = []
        for s in ('base', 'drive'):
            x = self.bus[s] + self.bus[s + '_pump']*duck + wet*np.fft.irfft(np.fft.rfft(self.bus[s + '_room'])*R, self.n)
            X = np.fft.rfft(x)/np.sqrt(1 + (32/np.maximum(f, 1))**6)
            # Less boom and more air, so it also works on small speakers.
            X = X*(low + (1 - low)/(1 + (150/np.maximum(f, 1))**2))*(1 + (high - 1)/(1 + (1900/np.maximum(f, 1))**2)); stems.append(np.fft.irfft(X, self.n))
        stems[1] *= drive; mix = stems[0] + stems[1]; rms = np.sqrt((mix**2).mean()); g = .16/rms
        out = [np.tanh(s*g*1.05)/1.05 for s in stems]; both = out[0] + out[1]; top = np.abs(both).max()
        if top > .97: out = [o*.97/top for o in out]
        for s, o in zip(('base', 'drive'), out):
            path = os.path.join(ROOT, 'music', '%s_%s.ogg' % (name, s))
            aud.Sound.buffer(o.T.astype(np.float32).copy(order='C'), SR).write(path, SR, aud.CHANNELS_STEREO, aud.FORMAT_S16, aud.CONTAINER_OGG, aud.CODEC_VORBIS, 128000)
        P = np.abs(np.fft.rfft(both.mean(0)))**2; B = lambda a, b: 100*P[(f >= a) & (f < b)].sum()/P.sum()
        db = lambda x: 20*np.log10(np.sqrt((x**2).mean()) + 1e-9); eight = np.array_split(both, 8, 1)
        print('SONG %-9s %.1f s | loud %.1f dB (base %.1f, drive %.1f), peak %.2f | <120 %d%%  120-500 %d%%  500-2k %d%%  2k-6k %d%%  >6k %d%% | parts %s | seam %.3f' % (
            name, self.n/SR, db(both), db(out[0]), db(out[1]), np.abs(both).max(), B(30, 120), B(120, 500), B(500, 2000), B(2000, 6000), B(6000, 20000),
            ' '.join('%.0f' % db(p) for p in eight), np.abs(both[:, 0] - both[:, -1]).max()))


# ---------------------------------------------------------------- shared playing
MINOR, MAJOR, PELOG = [0, 2, 3, 5, 7, 8, 10], [0, 2, 4, 5, 7, 9, 11], [0, 1, 3, 7, 8]
FORM = ['pad bass kick hat arp', 'pad bass kick hat arp snare A', 'pad bass kick hat arp snare A stab perc', 'pad bass kick hat arp snare B stab perc',
        'pad arp soft', 'pad bass hat arp stab build', 'pad bass kick hat arp snare B stab perc top', 'pad bass kick hat arp snare A stab perc top']


def degree(root, scale, d): return root + 12*(d//len(scale)) + scale[d % len(scale)]


def parse(tune):
    """'0:4:7 6:2:5' means step:length:scale degree."""
    return [tuple(float(v) for v in n.split(':')) for n in tune.split()]


def melody(T, bar, tune, root, scale, inst, vel, bus='drive_pump', room=.5, pan=0, echo=True):
    for at, length, d in parse(tune):
        m = degree(root, scale, int(d)); T.note(bus, bar*16 + at, length, m, inst, vel, pan, room)
        if echo:
            for k, g in ((3, .30), (6, .16)): T.note(bus, bar*16 + at + k, min(length, 2), m, inst, vel*g, pan + (.6 if k == 3 else -.6), room)


def check(name, scale, chords, A, B):
    """Lists long or stressed melody notes that rub a semitone against the chord under them."""
    bad = []
    for which, tune in (('A', A), ('B', B)):
        for half in (0, 1):
            for at, length, d in parse(tune[half]):
                off, tones = chords[(half*4 + int(at//16)) % len(chords)]; note = degree(0, scale, int(d)) % 12; pcs = {(off + t) % 12 for t in tones}
                if (length >= 4 or at % 8 == 0) and note not in pcs and (note - 1) % 12 in pcs: bad.append('%s%d bar %d degree %d' % (which, half + 1, at//16 + 1, d))
    print('SONG %-9s clashes: %s' % (name, ', '.join(bad) or 'none'))


def song(name, bpm, root, scale, chords, A, B, *, beat, bass_steps, arp, inst_pad=pad, inst_bass=bass, inst_arp=pluck, inst_lead=lead, inst_soft=bell, stab=None, bars=64, pump=.55, mix=None, extra=None, **out):
    """chords: per bar (root offset, [intervals]). A and B: eight-bar tunes as two four-bar strings."""
    check(name, scale, chords, A, B)
    T = Track(bpm, bars); v = dict(pad=.20, bass=.50, arp=.17, lead=.26, soft=.20, stab=.12, kick=.95, snare=.55, hat=.30); v.update(mix or {})
    for bar in range(bars):
        part = FORM[(bar//8) % 8].split(); off, tones = chords[bar % len(chords)]; at = bar*16; last = bar % 8 == 7
        if 'pad' in part:
            for i, iv in enumerate(tones): T.note('base_pump', at, 16.5, root + 12 + off + iv, inst_pad, v['pad'], (-.5, .5, -.2, .3)[i % 4], .5)
        if 'bass' in part:
            for s, length, up in bass_steps: T.note('base_pump', at + s, length, root - 12 + off + up, inst_bass, v['bass'])
        if 'arp' in part:
            pool = [root + 24 + off + iv for iv in tones] + [root + 36 + off + tones[0]]
            for s, k in arp: T.note('drive_pump', at + s, 1.5, pool[k % len(pool)] + 12*(k//len(pool)), inst_arp, v['arp']*(1.15 if s % 4 == 0 else .85), .55*np.sin((at + s)*.7), .35)
        if 'stab' in part and stab:
            for s in stab:
                for i, iv in enumerate(tones): T.note('drive_pump', at + s, 1.6, root + 12 + off + iv, pluck, v['stab'], (-.6, .6, 0, .3)[i % 4], .45)
        tune = A if 'A' in part else B if 'B' in part else None
        if tune and bar % 4 == 0: melody(T, bar, tune[(bar//4) % 2], root + 24, scale, inst_lead, v['lead'])
        if 'top' in part and tune and bar % 4 == 0: melody(T, bar, tune[(bar//4) % 2], root + 36, scale, inst_soft, v['soft']*.5, pan=.3, echo=False)
        if 'soft' in part and bar % 4 == 0: melody(T, bar, A[(bar//4) % 2], root + 24, scale, inst_soft, v['soft'], 'base', .8)
        for bus, on, kind, steps, vel, pan in beat:
            if on in part and not (on == 'kick' and last and 'top' not in part and bar % 16 == 15):
                for s in steps: T.hit(bus, at + s, kind, vel*v.get(kind, 1.0), pan, .12 if kind in ('snare', 'clap') else 0)
        if 'build' in part and bar % 8 >= 4:
            for s in range(0, 16, 4 if bar % 8 < 6 else 2 if not last else 1): T.hit('drive', at + s, 'snare', .10 + .28*((bar % 8 - 4)*16 + s)/64)
        if last and 'snare' in part:
            for s, g in ((12, .5), (13, .35), (14, .55), (15, .6)): T.hit('drive', at + s, 'snare', g*v['snare'])
        if bar % 8 == 0 and 'kick' in part: T.hit('drive', at, 'crash', .42, -.2, .3)
        if extra: extra(T, bar, at, part, off, tones)
    T.finish(name, pump=pump, **out)


FOUR = [('base', 'kick', 'kick', (0, 4, 8, 12), 1, 0), ('base', 'hat', 'hat', range(0, 16, 2), .7, .25), ('drive', 'kick', 'open', (2, 6, 10, 14), .55, -.2), ('drive', 'snare', 'snare', (4, 12), 1, 0), ('drive', 'snare', 'clap', (4, 12), .55, .1),
        ('drive', 'perc', 'shaker', range(16), .7, -.35)]
m3, M3, m7, M7 = [0, 3, 7, 12], [0, 4, 7, 12], [0, 3, 7, 10], [0, 4, 7, 11]
UPDOWN = list(zip(range(16), (0, 1, 2, 3, 4, 3, 2, 1)*2))


# ---------------------------------------------------------------- phonk
def cowbell(f, d):
    """Two detuned squares through a narrow band, as on an old drum machine, driven hard."""
    t = np.arange(int(max(d, .22)*SR))/SR; out = np.zeros(len(t))
    for r, a in ((1, 1), (1.4983, .62)):
        for h in range(1, 14, 2):
            if f*r*h > 14000: break
            out += a*np.sin(2*np.pi*f*r*h*t)/h/np.sqrt(1 + (f*r*h/4200)**4)
    return np.tanh(out*(.35 + 1.9*np.exp(-t*26) + .9*np.exp(-t*5.5))*1.5)*np.exp(-t*3.2)*env(len(t), .001, .05)*.8


def eight(f, d):
    """Overdriven 808: a short drop in pitch, then a long growl."""
    t = np.arange(int(d*SR))/SR; ph = f*t + f*1.6/26*(1 - np.exp(-26*t)); x = np.sin(2*np.pi*ph)
    x = np.tanh(x*5.5*np.exp(-t*.9) + .35); x -= x.mean(); g = np.tanh(3*np.sin(4*np.pi*ph))*.18
    return (x*.85 + g)*np.exp(-t*1.1)*env(len(t), .002, .035)


def choir(f, d):
    """Dark voices on "ah", a little out of tune."""
    t = np.arange(int(d*SR))/SR; out = np.zeros(len(t))
    for c in (.991, 1, 1.008):
        for h in range(1, 22):
            g = f*c*h
            if g > 5000: break
            out += np.sin(2*np.pi*g*t + h*1.3 + .5*np.sin(2*np.pi*4.6*t + c*9))*(np.exp(-((g - 640)/190)**2) + .55*np.exp(-((g - 1080)/210)**2) + .16*np.exp(-((g - 2500)/420)**2) + .10/h)
    return out*env(len(t), .18, .35)*.55


def phonk(name, bpm, root, riffs, line, kicks, *, bars=48, chords=(0, 0, -4, -2), choir_on=True, bell_up=12, drive=1.6, seed=1, shuffle=.0, swing808=0, plan=('intro', 'drop', 'drop2', 'break', 'drop', 'drop2')):
    """riffs: four one-bar cowbell figures (step:semitones). line: 808 as (step, length, semitones). Everything hits together, loud."""
    global rng
    rng = np.random.default_rng(seed); T = Track(bpm, bars); at_ = lambda s: s + (shuffle if int(s) % 2 else 0)
    for bar in range(bars):
        part = plan[(bar//8) % 6]; at = bar*16; off = chords[bar % len(chords)]; last = bar % 8 == 7; full = part.startswith('drop')
        riff = [tuple(int(v) for v in n.split(':')) for n in riffs[(bar % 4)].split()]
        for s, semi in riff:                                   # The hook is always there; its echo and octave come with speed.
            T.note('base', at + at_(s), 1.4, root + 24 + bell_up + semi, cowbell, .52 if s % 4 == 0 else .44, -.12, .22)
            if full: T.note('drive', at + at_(s), 1.4, root + 36 + bell_up + semi, cowbell, .24, .45, .35); T.note('drive', at + at_(s) + 3, 1.2, root + 24 + bell_up + semi, cowbell, .14, -.7, .4)
        if part != 'break':
            for s, length, semi in line: T.note('base_pump', at + s, length, root - 12 + off + semi, eight, .36 if full else .27)
        for s in kicks if part != 'break' else (0,):
            T.hit('base', at + s, 'kick', .80 if full else .66)
            if full: T.hit('drive', at + s, 'kick', .55)
        if part != 'intro' or bar % 8 >= 4:
            for s in (4, 12): T.hit('base', at + s, 'clap', .85, .05, .25); T.hit('drive', at + s, 'snare', .75 if full else .3, 0, .15)
        for s in range(0, 16, 2): T.hit('base', at + at_(s), 'hat', .30 if s % 4 else .42, .25)
        if full:
            for s in range(1, 16, 2): T.hit('drive', at + at_(s), 'hat', .26, .3)
            for s in (2, 6, 10, 14): T.hit('drive', at + s, 'open', .34, -.25)
            if bar % 2: [T.hit('drive', at + 12 + k/3, 'hat', .20 + .025*k, .45 - k*.08) for k in range(12)]          # Rolling hats.
            if part == 'drop2': [T.hit('drive', at + s, 'rim', .40, -.45) for s in (3, 6, 11, 14)]
        if choir_on and part != 'intro':
            for semi in (0, 7, 12): T.note('base' if part == 'break' else 'drive_pump', at, 16.3, root + 12 + off + semi, choir, .22 if part == 'break' else .13, (semi - 6)/9, .5)
        if bar % 8 == 0 and part != 'intro': T.hit('drive', at, 'crash', .55, -.2, .3)
        if last:
            for k in range(8): T.hit('drive', at + 12 + k/2, 'snare', .18 + .06*k, 0, .1)
    # Hot tape: the whole mix is squeezed, the way the genre likes it.
    T.finish(name, pump=.60, drive=drive, room=2.0, wet=.40, low=.62, high=1.9)


def menu():       # The hook of the game, right from the first bar: full phonk while you choose a car.
    phonk('menu', 130, 41, ['0:0 2:0 3:3 6:0 8:7 10:5 11:3 14:-2', '0:0 2:0 3:3 6:5 8:3 10:0 12:-2 14:-5', '0:0 2:0 3:3 6:0 8:7 10:5 11:3 14:-2', '0:12 2:10 3:7 6:5 8:7 10:5 12:3 14:2'],
          [(0, 3, 0), (3, 3, 0), (6, 3, 0), (10, 2, 3), (12, 4, 0)], (0, 3, 6, 10, 12), chords=(0, 0, -4, -2), seed=3, drive=1.7, plan=('drop', 'drop2', 'break', 'drop', 'drop2', 'drop'))


def autumn():    # Falling leaves at dusk: classic drift.
    phonk('autumn', 136, 42, ['0:0 2:0 4:0 6:3 8:0 10:0 12:-2 14:0', '0:0 2:0 4:0 6:3 8:5 10:3 12:0 14:-2', '0:0 2:0 4:0 6:3 8:0 10:0 12:-2 14:0', '0:7 3:7 6:5 8:3 11:3 14:2'],
          [(0, 3, 0), (3, 3, 0), (6, 4, 0), (10, 3, 3), (13, 3, 0)], (0, 3, 6, 10), seed=11)


def canyon():    # Hot and dusty: bouncing and bright.
    phonk('canyon', 142, 45, ['0:0 3:3 6:5 8:7 11:5 14:3', '0:0 3:3 6:5 8:3 11:2 14:0', '0:0 3:3 6:5 8:7 11:10 14:7', '0:8 3:7 6:5 8:3 11:5 14:2'],
          [(0, 5, 0), (6, 2, 0), (8, 5, 0), (14, 2, 5)], (0, 6, 8, 14), chords=(0, -4, 3, -2), seed=12, choir_on=False)


def sakura():    # An old scale over a heavy beat.
    phonk('sakura', 132, 40, ['0:0 2:1 4:3 7:7 10:8 12:7 14:3', '0:0 2:1 4:3 7:7 10:3 12:1 14:0', '0:12 2:8 4:7 7:3 10:7 12:8 14:7', '0:12 2:8 4:7 6:3 8:1 10:3 12:1 14:0'],
          [(0, 4, 0), (4, 2, 0), (7, 4, 1), (12, 4, 0)], (0, 4, 7, 12), chords=(0, 0, 1, 0), seed=13)


def fjord():    # Open water: long notes, wide voices.
    phonk('fjord', 138, 44, ['0:12 4:10 6:7 10:8 14:7', '0:5 4:7 6:3 10:2 14:3', '0:12 4:10 6:7 10:8 14:12', '0:15 4:14 6:10 10:7 14:5'],
          [(0, 8, 0), (8, 3, 0), (11, 5, 0)], (0, 8, 11), chords=(0, -4, 3, -2), seed=14, drive=1.7)


def night():    # One in the morning, empty road, full throttle.
    phonk('night', 160, 39, ['0:0 1:0 3:0 4:0 6:3 7:0 9:0 10:-2 12:0 14:5', '0:0 1:0 3:0 4:0 6:3 7:0 9:5 10:3 12:2 14:-2', '0:0 1:0 3:0 4:0 6:3 7:0 9:0 10:-2 12:0 14:7', '0:8 2:7 4:5 6:3 8:7 10:5 12:3 14:2'],
          [(0, 2.8, 0), (3, 2.8, 0), (6, 2, 0), (8, 2.8, 0), (11, 2.8, 3), (14, 2, 1)], (0, 3, 6, 8, 11), bars=48, chords=(0, 0, 1, -2), seed=15, drive=1.8)


def alpine():    # Mountain pass: the touge one.
    phonk('alpine', 150, 38, ['0:0 2:7 3:0 5:8 6:0 8:7 10:3 11:0 13:5 14:3', '0:0 2:7 3:0 5:8 6:0 8:10 10:8 11:7 13:3 14:2', '0:0 2:7 3:0 5:8 6:0 8:7 10:3 11:0 13:5 14:3', '0:12 2:11 3:8 5:7 6:5 8:3 10:2 11:3 13:-1 14:0'],
          [(0, 3, 0), (3, 3, 0), (6, 5, 0), (11, 2, -1), (13, 3, 0)], (0, 3, 6, 11, 13), chords=(0, 0, -4, -5), seed=16, drive=1.7)


def snow():    # Cold air: falling lines, a heavy half-step.
    phonk('snow', 146, 41, ['0:12 3:10 6:8 8:7 11:3 14:0', '0:12 3:10 6:8 8:7 11:5 14:7', '0:12 3:10 6:8 8:7 11:3 14:1', '0:0 2:1 4:3 6:7 8:8 10:7 12:3 14:1'],
          [(0, 3, 0), (4, 2, 0), (6, 4, 0), (11, 2, 1), (13, 3, 0)], (0, 4, 6, 11), chords=(0, 0, 1, -4), seed=17, drive=1.7)


def savanna():    # Sunrise over the plains: five notes, like a gamelan with an 808.
    phonk('savanna', 134, 43, ['0:0 2:3 4:7 6:8 8:7 12:3 14:2', '0:0 2:3 4:7 6:8 8:12 12:8 14:7', '0:12 2:8 4:7 6:3 8:2 12:3 14:0', '0:7 2:8 4:12 6:8 8:7 10:3 12:2 14:0'],
          [(0, 4, 0), (4, 3, 0), (8, 3, 0), (11, 4, 3)], (0, 4, 8, 11), chords=(0, 0, -4, 3), seed=18, choir_on=False)


def pines():    # Flat out through the forest: quick, bright, always climbing.
    phonk('pines', 154, 40, ['0:0 2:3 3:5 6:7 8:10 11:7 14:5', '0:3 2:5 3:7 6:10 8:12 11:10 14:7', '0:0 2:3 3:5 6:7 8:10 11:12 14:15', '0:15 2:12 4:10 6:7 8:10 10:7 12:5 14:3'],
          [(0, 3, 0), (3, 3, 0), (8, 3, 0), (11, 2, 0), (14, 2, 3)], (0, 3, 8, 11, 14), chords=(0, 3, -4, -2), seed=19, drive=1.6)


def tropic():    # Sun, sea and a bouncing bass.
    phonk('tropic', 140, 43, ['0:7 3:10 6:12 8:10 11:7 14:5', '0:3 3:7 6:10 8:7 11:5 14:3', '0:7 3:10 6:12 8:15 11:12 14:10', '0:12 2:10 4:7 6:5 8:7 11:10 14:12'],
          [(0, 3, 0), (3, 3, 0), (6, 2, 3), (8, 3, 0), (11, 3, 0), (14, 2, 5)], (0, 3, 6, 8, 11, 14), chords=(0, 3, -4, -2), seed=20, choir_on=False)


def lavender():    # Warm evening: slow bass, long bells.
    phonk('lavender', 128, 41, ['0:0 3:7 6:10 9:12 12:10 14:7', '0:3 3:7 6:10 9:7 12:5 14:3', '0:0 3:7 6:10 9:14 12:12 14:10', '0:8 3:7 6:5 9:3 12:5 14:7'],
          [(0, 4, 0), (6, 3, 0), (9, 3, 0), (13, 3, 3)], (0, 6, 9, 13), chords=(0, -4, 3, -2), seed=21, drive=1.5)


def salt():    # Nothing but horizon: wide, light and fast.
    phonk('salt', 144, 44, ['0:12 2:7 5:10 8:12 11:15 14:12', '0:10 2:7 5:3 8:7 11:10 14:7', '0:12 2:7 5:10 8:12 11:17 14:15', '0:15 2:12 5:10 8:7 11:5 14:3'],
          [(0, 3, 0), (4, 2, 0), (8, 3, 0), (12, 3, 0)], (0, 4, 8, 12), chords=(0, 3, -2, -4), seed=22, choir_on=False)


def jungle():    # Drums in the trees.
    phonk('jungle', 152, 39, ['0:0 1:3 3:0 4:6 6:5 8:3 10:0 11:-2 13:0 14:3', '0:0 1:3 3:0 4:6 6:8 8:6 10:5 12:3 14:0', '0:0 1:3 3:0 4:6 6:5 8:3 10:0 11:-2 13:0 14:6', '0:12 2:10 4:8 6:6 8:5 10:3 12:1 14:0'],
          [(0, 2, 0), (2, 2, 0), (5, 2, 0), (8, 3, 0), (11, 2, 3), (13, 3, 0)], (0, 2, 5, 8, 11, 13), chords=(0, 0, 1, -2), seed=23, drive=1.7)


def volcano():    # Heavy and angry, the hardest one.
    phonk('volcano', 148, 36, ['0:0 2:1 3:0 6:6 8:5 10:1 12:0 14:-2', '0:0 2:1 3:0 6:6 8:8 10:6 12:5 14:1', '0:0 2:1 3:0 6:6 8:5 10:1 12:0 14:-4', '0:12 2:11 4:8 6:7 8:6 10:3 12:1 14:0'],
          [(0, 3, 0), (3, 3, 0), (7, 3, 1), (10, 2, 0), (12, 4, -2)], (0, 3, 7, 10, 12), chords=(0, 1, 0, -4), seed=24, drive=1.9)


for name in sys.argv[sys.argv.index('--') + 1:]:
    CACHE.clear(); globals()[name]()
