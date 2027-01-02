"""Wheels. Each is centred on its hub, turns round X, and shows its face to the outside of the car."""
from common import *

TAU = 2*math.pi


def _bars(sign, m, bars, deep):
    """Spokes. A bar runs from (angle, radius, width, how far out) to the same four at its outer end; `bend` hollows it."""
    bm = bmesh.new()
    for (a0, r0, w0, x0), (a1, r1, w1, x1), bend in bars:
        p0 = Vector((0, math.sin(a0)*r0, math.cos(a0)*r0)); p1 = Vector((0, math.sin(a1)*r1, math.cos(a1)*r1))
        d = (p1 - p0).normalized(); side = Vector((0, d.z, -d.y)); rings = []
        for s in (0, .5, 1):
            p = p0.lerp(p1, s); w = w0 + (w1 - w0)*s; x = x0 + (x1 - x0)*s - bend*math.sin(math.pi*s)
            rings.append([bm.verts.new((sign*(x - k), p.y + side.y*w/2*e, p.z + side.z*w/2*e)) for k, e in ((0, -1), (0, 1), (deep, 1.3), (deep, -1.3))])
        for a, b in zip(rings, rings[1:]):
            for i in range(4): bm.faces.new((a[i], a[(i+1) % 4], b[(i+1) % 4], b[i]))
        bm.faces.new(rings[0]); bm.faces.new(rings[-1])
    return finish(bm, 'spokes', [m], 30)


def _design(style, rr, hw):
    """The spokes of an alloy wheel."""
    out, hub, lip = [], rr*.15, rr*.95
    xi, xo = hw*.40, hw*.70                      # The face at the hub and at the rim: hollow towards the middle.
    if style == 'five':
        for i in range(5): a = TAU*i/5; out.append(((a, hub, rr*.36, xi), (a, lip, rr*.21, xo), 0))
    elif style == 'six':
        xi = hw*.52
        for i in range(6): a = TAU*i/6; out.append(((a, hub, rr*.30, xi), (a, lip, rr*.24, xo), 0))
    elif style == 'multi':
        for i in range(10): a = TAU*i/10; out.append(((a, hub, rr*.13, xi), (a, lip, rr*.09, xo), 0))
    elif style == 'seven':
        for i in range(7): a = TAU*i/7; out.append(((a, hub, rr*.24, xi), (a, lip, rr*.15, xo), 0))
    elif style == 'twin':
        for i in range(5):
            for s in (-1, 1): a = TAU*i/5; out.append(((a + s*.13, hub, rr*.12, xi), (a + s*.19, lip, rr*.09, xo), 0))
    elif style == 'y':
        xm = xi + (xo - xi)*.5
        for i in range(5):
            a = TAU*i/5; out.append(((a, hub, rr*.24, xi), (a, rr*.56, rr*.15, xm), 0))
            for s in (-1, 1): out.append(((a, rr*.50, rr*.11, xm), (a + s*.27, lip, rr*.09, xo), 0))
    elif style == 'eight':                       # Short spokes inside a deep polished lip.
        for i in range(8): a = TAU*i/8; out.append(((a, hub, rr*.22, hw*.30), (a, rr*.78, rr*.17, hw*.40), 0))
    elif style == 'fan':
        xi = hw*.30
        for i in range(14): a = TAU*i/14; out.append(((a, hub, rr*.09, xi), (a + .30, lip, rr*.065, xo), hw*.04))
    return out, xi


def tyre(r, rr, hw, at=0.0, flip=False, seg=32):
    return lathe([(at + o*hw, q) for o, q in ((-.80, rr), (-.97, rr + .010), (-1, rr + (r - rr)*.5), (-.965, r - (r - rr)*.20), (-.82, r - .005), (-.5, r),
                                              (.5, r), (.82, r - .005), (.965, r - (r - rr)*.20), (1, rr + (r - rr)*.5), (.97, rr + .010), (.80, rr))], MATS['Tyre'], seg=seg, flip=flip, angle=50)


def _holes(sign, count, radius, x, size, m, turn=0.0):
    out = []
    for i in range(count):
        a = TAU*(i + turn)/count; rot = Matrix.Rotation(-a, 3, 'X')
        out.append(rbox((.02, size[0], size[1]), rot @ Vector((sign*x, 0, radius)), m, min(size)*.45, 2, rot))
    return out


def wheel(r, w, right, style='seven', name='Wheel', rim='Rim', ratio=.70):
    f, rr, hw, sign = not right, r*ratio, w/2, (1 if right else -1)
    M = MATS
    mat('Disc', (.30, .30, .32), .38, .9); mat('Steel', (.62, .63, .65), .45, .7)
    L = lambda profile, m, seg=32, angle=35: lathe(profile, M[m], seg=seg, flip=f, angle=angle)
    if style == 'truck_rear':                    # Two tyres side by side; the outer wheel is a deep dish.
        g = hw + .012
        parts = [tyre(r, rr, hw, g, f), tyre(r, rr, hw, -g, f),
                 L([(g + hw*.80, rr), (g + hw*.88, rr*.985), (g + hw*.78, rr*.93), (g - hw*.45, rr*.86), (g - hw*.62, rr*.58), (g - hw*.50, rr*.52),
                    (g - hw*.50, rr*.36), (g - hw*.05, rr*.31), (g + hw*.05, rr*.20), (g + hw*.05, 0)], rim),
                 L([(-g - hw*.7, rr), (-g - hw*.7, 0)], 'Trim', 16)]
        parts += _holes(sign, 8, rr*.72, g - hw*.52, (rr*.20, rr*.11), M['Trim'], .5)
        parts += [lathe([(g - hw*.50 + .02, 0), (g - hw*.50 + .02, .016), (g - hw*.50, .019)], M['Chrome'], seg=6, flip=f,
                        at=(0, math.sin(TAU*i/10)*rr*.44, math.cos(TAU*i/10)*rr*.44)) for i in range(10)]
        return join(parts, name)
    parts = [tyre(r, rr, hw, 0, f)]
    if style in ('steel', 'truck_front'):
        truck_ = style == 'truck_front'
        if truck_:
            parts.append(L([(hw*.80, rr), (hw*.88, rr*.985), (hw*.78, rr*.93), (hw*.52, rr*.86), (hw*.46, rr*.62), (hw*.78, rr*.52), (hw*.90, rr*.46),
                            (hw*.90, rr*.32), (hw*1.22, rr*.27), (hw*1.28, rr*.19), (hw*1.28, 0)], rim))
            parts += _holes(sign, 8, rr*.74, hw*.50, (rr*.20, rr*.11), M['Trim'], .5)
            parts += [lathe([(hw*.90 + .022, 0), (hw*.90 + .022, .016), (hw*.90, .019)], M['Chrome'], seg=6, flip=f,
                            at=(0, math.sin(TAU*i/10)*rr*.39, math.cos(TAU*i/10)*rr*.39)) for i in range(10)]
        else:                                    # Pressed steel with a small cap.
            parts.append(L([(hw*.80, rr), (hw*.88, rr*.985), (hw*.76, rr*.93), (hw*.52, rr*.84), (hw*.42, rr*.62), (hw*.56, rr*.40), (hw*.62, rr*.30), (hw*.62, 0)], rim))
            parts += _holes(sign, 10, rr*.70, hw*.44, (rr*.15, rr*.09), M['Trim'])
            parts.append(L([(hw*.72, 0), (hw*.71, rr*.13), (hw*.62, rr*.22)], 'Chrome', 20))
        parts.append(L([(-hw*.7, rr), (-hw*.7, 0)], 'Trim', 16))
        return join(parts, name)
    bars, xi = _design(style, rr, hw)
    deep = style == 'eight'
    lip = [(hw*.80, rr), (hw*.88, rr*.985), (hw*.84, rr*.955)] + ([(hw*.46, rr*.82), (hw*.40, rr*.78), (-hw*.75, rr*.76)] if deep else [(hw*.66, rr*.925), (-hw*.75, rr*.90)])
    parts += [L(lip, rim), L([(-hw*.74, rr*.9), (-hw*.74, 0)], 'Trim', 16),
              L([(hw*.00, rr*.30), (hw*.00, rr*.80), (-hw*.18, rr*.80), (-hw*.18, rr*.30)], 'Disc', 28),             # Brake disc behind the spokes.
              L([(xi, 0), (xi, rr*.17), (xi - .025, rr*.21), (-hw*.12, rr*.24)], rim, 20),
              L([(xi + .010, 0), (xi + .010, rr*.075), (xi, rr*.10)], 'Chrome', 12),
              _bars(sign, M[rim], bars, hw*.22)]
    if style in ('five', 'six', 'seven', 'y', 'eight'):
        parts += [lathe([(xi + .010, 0), (xi + .010, .008), (xi, .011)], M['Chrome'], seg=6, flip=f,
                        at=(0, math.sin(TAU*(i + .5)/5)*rr*.135, math.cos(TAU*(i + .5)/5)*rr*.135)) for i in range(5)]
    return join(parts, name)


def place_wheels(r, w, track, axles, style='seven', rim='Rim', ratio=.70, rear=None):
    """`rear`: another style for every axle but the first. Twin rear wheels reach further in, not further out."""
    for right in (True, False):
        made = {}
        for i, y in enumerate(axles):
            st = rear if (rear and i > 0) else style
            name = 'Wheel_%s%d' % ('R' if right else 'L', i)
            if st not in made: ob = made[st] = wheel(r, w, right, st, name, rim, ratio)
            else: ob = bpy.data.objects.new(name, made[st].data); bpy.context.scene.collection.objects.link(ob)
            ob.location = ((track - (w/2 if st != 'truck_rear' else w + .012))*(1 if right else -1), y, r)
