"""Arttypische Merkmale als zusätzliche Blöcke.

Körper-Merkmale benutzen die Wirbelsäule (d.spine), Kopf-Merkmale den Kopf (d.head) – darum erst spine()
und einen *_head() bauen. Positionen entlang der Wirbelsäule: kinds=("tail","body","neck") + u von 0 (hinten,
Schwanzspitze) bis 1 (vorne). Jedes Teil hängt automatisch am Gelenk des Segments, auf dem es sitzt.
"""
import math
import random
from .core import (Frame, IDENT, pitch, yaw, roll, rot, mmul, mvec, vadd, vsub, vmul, vlerp, vlen, R, _norm,
                   _cross, rot_x_to_dir, rot_to_dir, LOD_CORE, LOD_DETAIL, SIDES)


# ---------------------------------------------------------------- Hilfen
def along(d, kinds, u):
    """Punkt auf der Wirbelsäulen-Mittellinie über mehrere Abschnitte. -> dict(pos,a,w,h,joint,frame)"""
    if isinstance(kinds, str):
        kinds = (kinds,)
    segs = [s for s in d.spine.segs if s.kind in kinds]
    return d.spine._interp(segs, u)


def _rotate(v, axis, deg):
    """Rodrigues: dreht v um axis."""
    k = _norm(axis)
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    kv = _cross(k, v)
    kd = k[0] * v[0] + k[1] * v[1] + k[2] * v[2]
    return tuple(v[i] * c + kv[i] * s + k[i] * kd * (1 - c) for i in range(3))


def _head(d):
    if d.head is None:
        raise ValueError("Kopf-Merkmal braucht zuerst einen Kopf (*_head)")
    return d.head


def curved_horn(d, name, start, direction, length, base, segs=3, curve=0.0, bend_axis=None, role="b",
                tip_role="w", collar_role="gdd", j="Head", taper=0.55, collar=True):
    """Horn/Stachel aus verjüngten Quadern + Pyramidenspitze, optional gebogen (curve Grad je Segment)."""
    dirv = _norm(direction)
    if bend_axis is None:
        bend_axis = _cross(dirv, (0, 0, 1))
        if vlen(bend_axis) < 1e-6:
            bend_axis = (0, 1, 0)
    p = start
    seg_len = length / (segs + 0.6)
    if collar:
        d.add(f"{name}c", "box", (base * 1.3, base * 1.3, base * 0.5), vadd(start, vmul(dirv, base * 0.1)),
              rot_to_dir(dirv), collar_role, j)
    th = base
    for k in range(segs):
        q = vadd(p, vmul(dirv, seg_len))
        d.beam(f"{name}{k}", p, q, th, th, role, j, extend=0.04)
        p = q
        th = th * (1 - (1 - taper) / max(1, segs - 1)) if segs > 1 else th * taper
        dirv = _norm(_rotate(dirv, bend_axis, curve))
    tip_len = seg_len * 1.1
    d.add(f"{name}t", "pyramid", (th * 0.95, th * 0.95, tip_len), vadd(p, vmul(dirv, tip_len / 2 - 0.01)),
          rot_to_dir(dirv), tip_role, j)
    return p


# ---------------------------------------------------------------- Hörner
def horns(d, where="brow", length=0.6, base=0.16, segs=3, up=35.0, out=12.0, curve=-8.0, role="b", tip_role="w",
          collar_role="gdd", at=None, pair=None, collar=True):
    """Hörner am Kopf. where: "brow" (Paar über den Augen), "nose" (eins auf der Nase), "cheek" (Paar an den
    Wangen), "skull" (Paar hinten am Schädel) oder at=(x,y,z) kopf-lokal (pair=True spiegelt).
    up = Steigung über der Kopf-Vorwärtsrichtung (Grad), out = nach aussen (Grad),
    curve = Biegung je Segment (negativ = Spitze biegt nach vorne/unten)."""
    hk = _head(d)
    sc = hk.scale
    pts = []
    if at is not None:
        pts = [("L", 1, at)] + ([("R", -1, (at[0], -at[1], at[2]))] if (pair or (pair is None and at[1] != 0)) else [])
    elif where == "nose":
        pts = [("", 0, hk.local["nose"])]
    elif where in ("brow", "cheek"):
        pts = [(sd, s, hk.local[f"{where}_{sd}"]) for sd, s in SIDES]
    elif where == "skull":
        sb = hk.local["skull_back"]
        pts = [(sd, s, (sb[0] + 0.1, s * 0.3, sb[2])) for sd, s in SIDES]
    else:
        raise ValueError(f"Unbekanntes where={where}")
    for sd, s, lp in pts:
        stretch = where == "nose"
        start = hk.p(lp, stretch=stretch)
        ld = (math.cos(math.radians(up)) * math.cos(math.radians(out)),
              s * math.cos(math.radians(up)) * math.sin(math.radians(out)), math.sin(math.radians(up)))
        dw = hk.dir(ld)
        axis = hk.dir((0, 1, 0)) if s == 0 else _cross(dw, hk.dir((0, 0, 1)))
        curved_horn(d, f"horn_{where}{sd}", start, dw, length * sc, base * sc, segs, -curve if s == 0 else curve,
                    axis, role, tip_role, collar_role, hk.joint, collar=collar)


# ---------------------------------------------------------------- Nackenschild
def frill(d, width=1.9, height=1.4, tilt=55.0, curve=6.0, thickness=0.09, rows=5, rim=11, rim_len=0.16, role="g",
          inner_role="gl", rim_role="gdd", spot_role="gd", spots=True, long_spikes=0, spike_len=0.8,
          spike_role="b", hooks=0, at=None, scale=None):
    """Nackenschild (Ceratopsier) aus Reihen von Platten + Innenfeld + Randzacken (Pyramiden).
    tilt = Neigung der untersten Reihe über der Horizontalen (nach hinten-oben), curve = jede Reihe kippt um so
    viele Grad weiter nach hinten (gewölbter Schild). long_spikes: lange Stacheln oben (Styracosaurus),
    hooks: nach vorne gebogene Haken oben (Kosmoceratops)."""
    hk = _head(d)
    sc = hk.scale if scale is None else scale
    W, H, T = width * sc, height * sc, thickness * sc
    lp = at or hk.local["skull_back"]
    origin = hk.p(lp, stretch=False)
    j = hk.joint
    # Kette entlang der Schildhöhe: Punkte + Winkel je Reihe (kopf-lokal gedreht, dann Welt)
    dz = H / rows
    chain = []
    p = origin
    for r in range(rows):
        th = tilt - curve * r
        fr_r = Frame(p, mmul(hk.frame.r, pitch(90 - th)))
        chain.append((p, fr_r))
        p = fr_r.p((0, 0, dz))
    chain.append((p, chain[-1][1]))

    def F(z):
        """Frame an Höhe z (0..H) auf dem Schild."""
        r = min(rows - 1, max(0, int(z / dz)))
        base, fr_r = chain[r]
        return Frame(fr_r.p((0, 0, z - r * dz)), fr_r.r)

    def wprof(t):
        return W * max(0.5, math.sqrt(max(0.0, 1 - ((t - 0.4) / 0.6) ** 2)))

    for r in range(rows):
        t = (r + 0.5) / rows
        d.box(f"frill{r}", (T, wprof(t), dz + 0.04), (0, 0, dz / 2), role, j, frame=chain[r][1])
    # Innenfeld (heller) vorne aufgesetzt
    for k, (z, wf, hz) in enumerate(((0.3, 0.62, 0.42), (0.66, 0.6, 0.28))):
        d.box(f"frillin{k}", (T * 0.5, wprof(z) * wf, H * hz), (T * 0.6, 0, 0), inner_role, j, frame=F(z * H))
    d.box("frillmid", (T * 0.6, 0.08 * sc, H * 0.5), (T * 0.75, 0, 0), spot_role, j, frame=F(0.45 * H),
          lod=LOD_DETAIL)
    if spots:
        for sd, s in SIDES:
            d.box(f"frillspot{sd}", (T * 0.6, W * 0.13, H * 0.16), (T * 0.85, s * W * 0.22, 0), spot_role, j,
                  frame=F(0.58 * H))
    # Randzacken entlang einer Ellipse
    zc, ry, rz = 0.4 * H, W / 2, 0.6 * H
    for i in range(rim):
        phi = math.radians(-105 + 210 * i / (rim - 1))
        y, z = ry * math.sin(phi) * 0.98, min(H, zc + rz * math.cos(phi) * 0.98)
        dl = _norm((0.0, math.sin(phi) / ry, math.cos(phi) / rz))
        fz = F(z)
        d.add(f"frillrim{i}", "pyramid", (rim_len * sc * 0.9, T * 1.1, rim_len * sc),
              fz.p((0, y + dl[1] * rim_len * sc * 0.4, dl[2] * rim_len * sc * 0.4)),
              mmul(fz.r, rot_to_dir(dl)), rim_role, j, lod=LOD_CORE if i % 2 == 0 else LOD_DETAIL)
    for i in range(long_spikes):
        phi = math.radians(-55 + 110 * i / max(1, long_spikes - 1)) if long_spikes > 1 else 0.0
        y, z = ry * math.sin(phi), min(H, zc + rz * math.cos(phi))
        fz = F(z)
        dl = _norm((0.25, math.sin(phi) * 0.8, math.cos(phi)))
        curved_horn(d, f"frillspike{i}", fz.p((0, y, 0)), fz.dir(dl),
                    spike_len * sc * (1 - 0.25 * abs(math.sin(phi))), 0.12 * sc, 2, 6, None, spike_role, "w",
                    rim_role, j)
    for i in range(hooks):
        y = -W * 0.35 + W * 0.7 * i / max(1, hooks - 1)
        z = min(H, zc + rz * math.cos(math.asin(min(0.99, y / ry))))
        fz = F(z)
        curved_horn(d, f"frillhook{i}", fz.p((0, y, 0)), fz.dir((0.3, 0, 1)), 0.35 * sc, 0.08 * sc, 2, 55,
                    fz.dir((0, 1, 0)), spike_role, "w", rim_role, j, collar=False)
    hk.anchors["frill_top"] = F(H).p((0, 0, 0))


# ---------------------------------------------------------------- Rückenplatten
def back_plates(d, n=9, kinds=("tail", "body"), u_from=0.15, u_to=0.92, height=0.9, alternate=True, offset=0.12,
                thickness=0.06, role="gd", tip_role="gdd", vein_role="gl", lean=8.0, peak=0.6, min_h=0.35,
                parts=4, shape="plate"):
    """Stegosaurus-Platten (shape="plate") oder Rückenstacheln (shape="spike", Kentrosaurus) entlang des Rückens.
    alternate=True: zwei versetzte Reihen links/rechts. peak = Lage der grössten Platte (0..1).
    parts = 3 (sparsam) oder 4 Blöcke je Platte (+1 Ader bei detail full)."""
    for i in range(n):
        t = i / max(1, n - 1)
        u = u_from + (u_to - u_from) * t
        q = along(d, kinds, u)
        f = max(min_h, 1 - ((t - peak) / max(peak, 1 - peak)) ** 2)
        H = height * f
        s = (1 if i % 2 == 0 else -1) if alternate else 0
        top = vadd(q["pos"], R(q["a"], (0, s * offset * q["w"], q["h"] / 2 - 0.03)))
        fr = Frame(top, rot(pitch(q["a"]), roll(lean * s)))
        j = q["joint"]
        nm = f"plate{i}"
        if shape == "spike":
            d.box(nm + "c", (0.22 * H, thickness * 2.2, 0.12 * H), (0, 0, 0.05 * H), tip_role, j, frame=fr)
            d.add(nm, "pyramid", (0.26 * H, thickness * 2.0, H), fr.p((-0.08 * H, 0, 0.5 * H)),
                  mmul(fr.r, pitch(18)), role, j)
            continue
        d.box(nm + "a", (0.62 * H, thickness, 0.32 * H), (0, 0, 0.14 * H), role, j, frame=fr)
        d.box(nm + "b", (0.78 * H, thickness, 0.3 * H), (-0.03 * H, 0, 0.43 * H), role, j, frame=fr)
        if parts >= 4:
            d.box(nm + "c", (0.5 * H, thickness, 0.22 * H), (-0.06 * H, 0, 0.68 * H), role, j, frame=fr)
        d.add(nm + "t", "pyramid", (0.3 * H, thickness, 0.24 * H),
              fr.p((-0.08 * H, 0, (0.79 if parts >= 4 else 0.7) * H + 0.1 * H)), fr.r, tip_role, j)
        d.box(nm + "v", (0.05, thickness + 0.012, 0.55 * H), (0, 0, 0.38 * H), vein_role, j, frame=fr, lod=LOD_DETAIL)


# ---------------------------------------------------------------- Schwanzstacheln
def tail_spikes(d, pairs=2, length=0.75, base=0.12, u_from=0.04, u_to=0.22, out=60.0, back=35.0, role="w",
                collar_role="gdd", segs=1):
    """Thagomizer: Stachelpaare nahe der Schwanzspitze (u entlang des Schwanzes, 0 = Spitze)."""
    for i in range(pairs):
        u = u_from + (u_to - u_from) * (i / max(1, pairs - 1))
        q = along(d, "tail", u)
        for sd, s in SIDES:
            start = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.35, q["h"] * 0.3)))
            ld = (-math.sin(math.radians(back)), s * math.sin(math.radians(out)) * math.cos(math.radians(back)),
                  math.cos(math.radians(out)) * math.cos(math.radians(back)))
            curved_horn(d, f"tspike{i}{sd}", start, R(q["a"], ld), length * (1 - 0.15 * i), base, segs, 0, None,
                        role, role, collar_role, q["joint"])


# ---------------------------------------------------------------- Segel
def sail(d, kinds=("body",), u_from=0.0, u_to=1.0, height=1.6, n=9, profile="arc", thickness=0.06, role="gl",
         role2="gd", spine_role="gdd", edge_role="gdd", stripes=True):
    """Rückensegel aus Membran-Platten + Dornfortsätzen. profile: "arc" (Spinosaurus), "peak" (Dimetrodon),
    "hump" (Ouranosaurus, flach), "fin" (Rückenflosse, nach hinten geneigt)."""
    for i in range(n):
        t = (i + 0.5) / n
        u = u_from + (u_to - u_from) * t
        q = along(d, kinds, u)
        if profile == "arc":
            f = math.sin(math.pi * t)
        elif profile == "peak":
            f = 1 - abs(2 * t - 1) ** 1.2
        elif profile == "hump":
            f = math.sin(math.pi * t) ** 0.45
        elif profile == "fin":
            f = max(0.0, 1 - abs(t - 0.6) / 0.6) ** 0.8
        else:
            raise ValueError(profile)
        H = max(0.12, height * f)
        segs = [s for s in d.spine.segs if s.kind in ((kinds,) if isinstance(kinds, str) else kinds)]
        total = sum(s.len for s in segs) * (u_to - u_from)
        L = total / n
        top = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 - 0.04)))
        fr = Frame(top, pitch(q["a"]))
        j = q["joint"]
        d.box(f"sail{i}", (L * 1.02, thickness, H), (0, 0, H / 2), role if (i % 2 == 0 or not stripes) else role2,
              j, frame=fr)
        d.box(f"sailsp{i}", (0.06, thickness + 0.03, H + 0.08), (L * 0.45, 0, (H + 0.08) / 2), spine_role, j,
              frame=fr)
        d.box(f"sailtop{i}", (L * 1.02, thickness + 0.02, 0.05), (0, 0, H), edge_role, j, frame=fr, lod=LOD_DETAIL)


def dorsal_fin(d, u=0.55, kinds=("body",), height=0.7, length=0.9, thickness=0.08, role="g", edge_role="gd"):
    """Rückenflosse (Ichthyosaurier, Shonisaurus): 3 gestufte Blöcke, nach hinten geneigt + Kante."""
    q = along(d, kinds, u)
    top = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 - 0.04)))
    fr = Frame(top, pitch(q["a"]))
    j = q["joint"]
    for k, (fl, fz, fx) in enumerate(((1.0, 0.36, 0.0), (0.66, 0.32, -0.18), (0.36, 0.28, -0.36))):
        z0 = sum((0.36, 0.32, 0.28)[:k]) * height
        d.box(f"dfin{k}", (length * fl, thickness, fz * height), (fx * length, 0, z0 + fz * height / 2), role, j,
              frame=fr)
    d.box("dfinedge", (0.06, thickness + 0.02, height * 0.95), (length * 0.42, 0, height * 0.47), edge_role, j,
          frame=fr, rot=pitch(-30))


def tail_fin(d, style="shark", height=1.0, length=0.8, thickness=0.07, role="g", edge_role="gd"):
    """Schwanzflosse an der Schwanzspitze. style: "shark" (Mosasaurus: unterer Lappen grösser),
    "crescent" (Ichthyosaurus: Halbmond), "paddle" (flach senkrecht, Krokodil-artig)."""
    q = along(d, "tail", 0.0)
    tip = d.anchors["tail_tip"]
    j = d.spine.last_tail_joint
    fr = Frame(tip, pitch(q["a"]))
    lobes = []
    if style in ("shark", "crescent"):
        up_h, low_h = (0.55, 1.0) if style == "shark" else (1.0, 1.0)
        lobes = [("u", 1, up_h), ("d", -1, low_h)]
    for nm, sg, hf in lobes:
        H = height * hf
        p = (0.15 * length, 0, 0)
        for k in range(3):
            frac = (k + 1) / 3
            q2 = (-(length * 0.55) * frac + 0.15 * length, 0, sg * H * frac)
            d.beam(f"tfin{nm}{k}", fr.p(p), fr.p(q2), thickness, 0.32 * H * (1 - 0.25 * k), role, j, extend=0.05,
                   up=fr.dir((1, 0, 0)))
            p = q2
        d.add(f"tfin{nm}e", "box", (0.05, thickness + 0.02, H * 0.9),
              fr.p((-0.25 * length, 0, sg * H * 0.5)), mmul(fr.r, pitch(sg * 35)), edge_role, j, lod=LOD_DETAIL)
    if style == "paddle":
        for k in range(3):
            d.box(f"tfin{k}", (length * (1 - 0.25 * k), thickness, height * 0.25), (-length * 0.4, 0, height * 0.1 * k),
                  role, j, frame=fr)


# ---------------------------------------------------------------- Keulenschwanz
def club_tail(d, size=0.55, role="gd", knob_role="gdd", handle=True):
    """Ankylosaurus-Keule an der Schwanzspitze: Kern, 2 Seitenlappen, Deckplatte, Knubbel, Endkappe."""
    q = along(d, "tail", 0.04)
    j = d.spine.last_tail_joint
    fr = Frame(q["pos"], pitch(q["a"]))
    S = size
    d.box("club", (S * 1.1, S * 1.45, S * 0.62), (0, 0, 0), role, j, frame=fr)
    d.box("clubcap", (S * 0.32, S * 0.85, S * 0.44), (-S * 0.66, 0, 0), role, j, frame=fr)
    d.box("clubtop", (S * 0.8, S * 1.05, 0.06), (0, 0, S * 0.32), knob_role, j, frame=fr)
    for sd, s in SIDES:
        d.box(f"clublobe{sd}", (S * 0.78, S * 0.42, S * 0.5), (S * 0.05, s * S * 0.82, -S * 0.02), role, j, frame=fr)
        for k in range(2):
            d.add(f"clubknob{sd}{k}", "pyramid", (S * 0.2, S * 0.2, S * 0.2),
                  fr.p(((0.25 - 0.5 * k) * S, s * S * 0.95, S * 0.1)), mmul(fr.r, roll(-80 * s)), knob_role, j,
                  lod=LOD_DETAIL)
    if handle:
        for k in range(3):
            q2 = along(d, "tail", 0.1 + 0.08 * k)
            d.box(f"clubh{k}", (0.22, q2["w"] * 1.1, q2["h"] * 0.5), (0, 0, q2["h"] * 0.3), knob_role, q2["joint"],
                  frame=Frame(q2["pos"], pitch(q2["a"])), lod=LOD_DETAIL)


# ---------------------------------------------------------------- Panzerplatten
def armor_plates(d, kinds=("body", "tail"), u_from=0.05, u_to=0.95, n=6, rows=(0.0, 40.0, 75.0), size=0.28,
                 role="gd", knob_role="gdd", knobs=True, side_spikes=True, spike_len=0.35, spike_role="bd",
                 taper_to_tail=True):
    """Osteoderm-Raster (Ankylosaurus/Nodosaurus/Scelidosaurus): Reihen flacher Platten um den Rücken
    (rows = Winkel vom Scheitel, 0 = Mitte), optional Knubbel und Seitenstacheln."""
    for i in range(n):
        t = i / max(1, n - 1)
        u = u_from + (u_to - u_from) * t
        q = along(d, kinds, u)
        sz = size * (0.6 + 0.4 * min(1.0, q["w"] / 0.9)) if taper_to_tail else size
        j = q["joint"]
        for ri, th in enumerate(rows):
            sides_ = (("", 0),) if th == 0 else SIDES
            for sd, s in sides_:
                th_r = math.radians(th)
                local = (0, (s or 1) * (q["w"] / 2 + 0.01) * math.sin(th_r), (q["h"] / 2 + 0.01) * math.cos(th_r))
                pos = vadd(q["pos"], R(q["a"], local))
                rr = mmul(pitch(q["a"]), roll(-(s or 1) * th))
                d.add(f"arm{i}{ri}{sd}", "box", (sz * 1.15, sz, 0.07), pos, rr, role, j)
                if knobs:
                    d.add(f"armk{i}{ri}{sd}", "pyramid", (sz * 0.45, sz * 0.45, sz * 0.4),
                          vadd(pos, mvec(rr, (0, 0, 0.035 + sz * 0.2))), rr, knob_role, j, lod=LOD_DETAIL)
        if side_spikes:
            for sd, s in SIDES:
                th_r = math.radians(95)
                local = (0, s * (q["w"] / 2) * math.sin(th_r), (q["h"] / 2) * math.cos(th_r))
                pos = vadd(q["pos"], R(q["a"], local))
                dirv = R(q["a"], (-0.35, s * 1.0, -0.15))
                d.spike(f"arms{i}{sd}", sz * 0.55, spike_len * (0.7 + 0.3 * min(1.0, q["w"])), pos, dirv,
                        spike_role, j)


# ---------------------------------------------------------------- Federn
def feathers(d, region="tail", u_from=0.0, u_to=0.7, n=4, length=0.5, width=0.14, role="gl", role2="gd",
             spread=35.0, lift=10.0, sides=True, top=False):
    """Federbüschel als schmale Platten. region: "tail", "body", "neck" (an der Wirbelsäule) oder "arms"
    (am Unterarm, braucht arms()) bzw. "legs" (Oberschenkel, braucht Beine)."""
    if region in ("tail", "body", "neck"):
        for i in range(n):
            u = u_from + (u_to - u_from) * (i / max(1, n - 1))
            q = along(d, region, u)
            j = q["joint"]
            L = length * (1.0 if region != "tail" else (0.8 + 0.4 * (1 - u)))
            if sides:
                for sd, s in SIDES:
                    base = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.45, q["h"] * 0.1)))
                    dl = R(q["a"], (-math.cos(math.radians(spread)), s * math.sin(math.radians(spread)),
                                    math.sin(math.radians(lift))))
                    d.beam(f"fth{region[0]}{i}{sd}", base, vadd(base, vmul(_norm(dl), L)), width, 0.04,
                           role if i % 2 == 0 else role2, j)
            if top:
                base = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2)))
                dl = R(q["a"], (-math.cos(math.radians(lift + 20)), 0, math.sin(math.radians(lift + 20))))
                d.beam(f"ftht{region[0]}{i}", base, vadd(base, vmul(_norm(dl), L * 0.8)), 0.04, width,
                       role2 if i % 2 == 0 else role, j)
    elif region == "arms":
        for sd, s in SIDES:
            E, W = d.anchors[f"elbow_{sd}"], d.anchors[f"hand_{sd}"]
            for i in range(n):
                t = (i + 0.5) / n
                p = vlerp(E, W, t)
                end = vadd(p, (-length * 0.6, s * 0.05, -length * 0.8))
                d.beam(f"ftha{sd}{i}", p, end, 0.04, width, role if i % 2 == 0 else role2, f"ArmLower{sd}")
    elif region == "legs":
        for sd, s in SIDES:
            H, K = d.anchors[f"hip_{sd}"], d.anchors[f"knee_{sd}"]
            for i in range(n):
                t = (i + 0.5) / n
                p = vadd(vlerp(H, K, t), (0, s * 0.25, 0))
                end = vadd(p, (-length, s * 0.15, -length * 0.3))
                d.beam(f"fthl{sd}{i}", p, end, width, 0.04, role if i % 2 == 0 else role2, f"LegUpper{sd}")
    else:
        raise ValueError(region)


def feather_crest(d, n=5, length=0.5, width=0.1, role="gl", role2="gd", spread=30.0, lift=50.0, at="skull_top"):
    """Federschopf auf dem Kopf (Fächer nach hinten-oben)."""
    hk = _head(d)
    base = hk.anchors[at]
    for i in range(n):
        t = i / max(1, n - 1) - 0.5
        ld = (-math.cos(math.radians(lift)), math.sin(math.radians(spread * 2 * t)), math.sin(math.radians(lift)))
        dw = hk.dir(_norm(ld))
        L = length * hk.scale * (1 - 0.3 * abs(t))
        d.beam(f"fcrest{i}", base, vadd(base, vmul(dw, L)), 0.04, width * hk.scale, role if i % 2 == 0 else role2,
               hk.joint, up=hk.dir((0, 0, 1)))


# ---------------------------------------------------------------- Kopfkämme
def head_crest(d, style="tube", size=1.0, role="gd", edge_role="gdd", light_role="gl"):
    """Kopfkamm. style:
    "tube"   Parasaurolophus-Röhre nach hinten     "helmet" Corythosaurus-Helm
    "spike"  Saurolophus-Dorn                       "ridge"  Mittelkamm auf der Schnauze (Monolophosaurus, Guanlong)
    "double" zwei Längskämme (Dilophosaurus)        "fan"    Querkamm über den Augen (Cryolophosaurus)"""
    hk = _head(d)
    sc = hk.scale * size
    j = hk.joint
    if style == "tube":
        start = hk.p((0.95, 0, 0.42))
        dw = hk.dir(_norm((-0.92, 0, 0.42)))
        L = 1.9 * sc
        p = start
        for k in range(4):
            q = vadd(p, vmul(dw, L / 4))
            d.beam(f"crest{k}", p, q, 0.24 * hk.scale * (1 - 0.08 * k), 0.2 * hk.scale * (1 - 0.08 * k), role, j,
                   extend=0.05, up=hk.dir((0, 0, 1)))
            p = q
        d.beam("crestline", vadd(start, hk.dir((0, 0, 0.1 * hk.scale))), vadd(p, hk.dir((0, 0, 0.08 * hk.scale))),
               0.1 * hk.scale, 0.04, light_role, j, up=hk.dir((0, 0, 1)), lod=LOD_DETAIL)
        d.add("crestcap", "box", (0.12 * hk.scale, 0.2 * hk.scale, 0.18 * hk.scale), p, rot_x_to_dir(dw), edge_role,
              j)
    elif style == "helmet":
        layers = ((1.0, 0.16), (0.9, 0.16), (0.72, 0.14), (0.46, 0.12))
        z = 0.6
        for k, (lx, hz) in enumerate(layers):
            hk.box(f"crest{k}", (0.95 * lx * size, 0.18, hz * size), (0.45, 0, z + hz * size / 2), role,
                   stretch=False)
            z += hz * size
        hk.box("crestedge", (0.5 * size, 0.2, 0.05), (0.45, 0, z), edge_role, stretch=False)
        hk.box("crestband", (0.06, 0.2, 0.4 * size), (0.45, 0, 0.6 + 0.25 * size), light_role, stretch=False,
               lod=LOD_DETAIL)
    elif style == "spike":
        start = hk.p((0.2, 0, 0.62), stretch=False)
        curved_horn(d, "crest", start, hk.dir((-0.85, 0, 0.5)), 0.8 * sc, 0.14 * hk.scale, 2, 0, None, role,
                    edge_role, edge_role, j, collar=False)
    elif style == "ridge":
        hs = (0.22, 0.32, 0.36, 0.28, 0.16)
        for k, h in enumerate(hs):
            x = 1.45 - 0.25 * k
            hk.box(f"crest{k}", (0.26, 0.08, h * size), (x, 0, 0.42 + h * size / 2), role)
        hk.box("crestedge", (1.1, 0.09, 0.04), (0.95, 0, 0.42 + 0.33 * size), edge_role, lod=LOD_DETAIL)
    elif style == "double":
        hs = (0.12, 0.26, 0.36, 0.3, 0.18)
        for sd, s in SIDES:
            for k, h in enumerate(hs):
                x = 1.5 - 0.27 * k
                hk.box(f"crest{sd}{k}", (0.28, 0.05, h * size), (x, s * 0.17, 0.42 + h * size / 2), role)
            hk.box(f"crestedge{sd}", (1.2, 0.06, 0.04), (0.98, s * 0.17, 0.42 + 0.3 * size), edge_role,
                   lod=LOD_DETAIL)
    elif style == "fan":
        hs = (0.22, 0.34, 0.28, 0.34, 0.22)
        for k, h in enumerate(hs):
            y = -0.3 + 0.15 * k
            hk.box(f"crest{k}", (0.1, 0.15, h * size), (0.55, y, 0.66 + h * size / 2), role, stretch=False)
        hk.box("crestedge", (0.12, 0.7, 0.05), (0.55, 0, 0.66 + 0.2 * size), light_role, stretch=False,
               lod=LOD_DETAIL)
    else:
        raise ValueError(style)


# ---------------------------------------------------------------- Schulterstacheln
def shoulder_spikes(d, n=1, u=0.78, length=1.1, base=0.2, out=75.0, back=40.0, up=5.0, spacing=0.35, role="w",
                    collar_role="gdd", body_role="b", segs=2):
    """Grosse Stacheln seitlich an der Schulter (Gigantspinosaurus n=1, Kentrosaurus, Edmontonia n=2-3)."""
    for i in range(n):
        q = along(d, "body", u - i * spacing / max(0.01, sum(s.len for s in d.spine.of("body"))))
        for sd, s in SIDES:
            start = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.47, q["h"] * 0.05)))
            ld = (-math.sin(math.radians(back)), s * math.cos(math.radians(back)) * math.sin(math.radians(out)),
                  math.sin(math.radians(up)) + 0.0)
            curved_horn(d, f"shspike{i}{sd}", start, R(q["a"], _norm(ld)), length * (1 - 0.2 * i), base, segs, 4,
                        None, body_role, role, collar_role, q["joint"])


# ---------------------------------------------------------------- Rückenschilde (Krokodil)
def scutes(d, kinds=("neck", "body", "tail"), u_from=0.0, u_to=1.0, n=12, rows=2, size=0.18, role="gdd",
           keel_role="gd", keel=True, side_spikes=0, spike_len=0.45, spike_role="w"):
    """Krokodil-Rückenschilde in Reihen (rows = 2 oder 4), mit Kiel. side_spikes: Anzahl grosser
    Schulterstacheln je Seite (Desmatosuchus)."""
    offs = (0.22,) if rows == 2 else (0.15, 0.4)
    for i in range(n):
        u = u_from + (u_to - u_from) * (i / max(1, n - 1))
        q = along(d, kinds, u)
        j = q["joint"]
        sz = size * (0.5 + 0.5 * min(1.0, q["w"] / 0.8))
        for oi, o in enumerate(offs):
            th = math.degrees(math.asin(min(0.95, o * 2)))
            for sd, s in SIDES:
                local = (0, s * o * q["w"], (q["h"] / 2 + 0.01) * math.cos(math.radians(th)))
                pos = vadd(q["pos"], R(q["a"], local))
                rr = mmul(pitch(q["a"]), roll(-s * th))
                d.add(f"scu{i}{oi}{sd}", "box", (sz * 1.2, sz, 0.05), pos, rr, role, j)
                if keel and oi == 0:
                    d.add(f"scuk{i}{sd}", "box", (sz, 0.04, 0.06), vadd(pos, mvec(rr, (0, 0, 0.05))), rr, keel_role,
                          j, lod=LOD_DETAIL)
    for i in range(side_spikes):
        q = along(d, "body", 0.85 - 0.18 * i)
        for sd, s in SIDES:
            start = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.48, q["h"] * 0.15)))
            curved_horn(d, f"dspike{i}{sd}", start, R(q["a"], _norm((-0.3 + 0.4 * (i == 0), s * 1.0, 0.25))),
                        spike_len * (1.3 if i == 0 else 1.0), 0.13, 2, 8, None, spike_role, spike_role, "gdd",
                        q["joint"])


# ---------------------------------------------------------------- Federkleid
def feather_coat(d, regions=("body", "neck", "thigh"), n=4, n_neck=3, n_thigh=3, rows=(38.0, 82.0), ridge=True,
                 length=0.42, width=0.3, lift=14.0, u_from=0.12, u_to=0.92, role="gl", role2="gd", thigh_role=None,
                 detail_every=2):
    """Federkleid aus überlappenden Platten (wie Dachziegel): je Position eine Mittelreihe (ridge) und Reihen
    links/rechts (rows = Winkel vom Rückenscheitel in Grad), die hintere Kante ist um lift Grad abgehoben.
    regions: "body", "neck", "tail" (an der Wirbelsäule, n bzw. n_neck Positionen) und "thigh" (n_thigh
    Platten aussen am Oberschenkel, braucht Beine). length/width relativ zur Segmentgrösse (× Breite).
    detail_every: jede k-te Platte wird LOD_DETAIL (0 = alle Kern-Teile)."""
    for region in regions:
        if region in ("body", "neck", "tail"):
            cnt = n_neck if region == "neck" else n
            for i in range(cnt):
                u = u_from + (u_to - u_from) * (i / max(1, cnt - 1))
                q = along(d, region, u)
                j = q["joint"]
                w, h = q["w"], q["h"]
                pl, pw = length * (0.6 + 0.5 * w), width * w
                angles = ([(0.0, 0, 0)] if ridge else []) + [(th, s, ri + 1) for ri, th in enumerate(rows)
                                                              for _, s in SIDES]
                for th, s, ri in angles:
                    th_r = math.radians(th)
                    surf = (0.0, (s or 1) * (w / 2) * math.sin(th_r), (h / 2) * math.cos(th_r))
                    rr = rot(pitch(q["a"]), roll(-(s or 1) * th), pitch(-lift))
                    pos = vadd(vadd(q["pos"], R(q["a"], surf)), mvec(rr, (-pl * 0.3, 0, 0.02)))
                    sd = "" if s == 0 else ("L" if s > 0 else "R")
                    lod = LOD_DETAIL if (detail_every and (i + ri) % detail_every == detail_every - 1) else LOD_CORE
                    d.add(f"fcoat{region[0]}{i}{ri}{sd}", "box", (pl, pw * (0.8 if s == 0 else 1.0), 0.035), pos, rr,
                          role if (i + ri) % 2 == 0 else role2, j, lod)
        elif region == "thigh":
            for sd, s in SIDES:
                H, K = d.anchors[f"hip_{sd}"], d.anchors[f"knee_{sd}"]
                for i in range(n_thigh):
                    t = (i + 0.4) / n_thigh
                    p = vadd(vlerp(H, K, t * 0.8), (0.05, s * 0.3, 0.06))
                    end = vadd(p, (-length * 0.75, s * 0.12, -length * 0.55))
                    d.beam(f"fcoatl{sd}{i}", p, end, 0.04, width * 0.55, thigh_role or (role2 if i % 2 else role),
                           f"LegUpper{sd}", lod=LOD_DETAIL if (detail_every and i % detail_every == 1) else LOD_CORE)
        else:
            raise ValueError(region)


# ---------------------------------------------------------------- Flecken / Fantasy-Overlay
def spots(d, kinds=("body", "tail"), n=10, size=0.18, role="gd", seed=1, sides=True, top=True, material=None,
          u_from=0.05, u_to=0.95, lod=LOD_DETAIL):
    """Verstreute flache Flecken auf der Haut (Muster, Leoparden-Flecken) – mit material="Neon" und role="am"
    auch für Fantasy-Versionen (Lava-Risse, Kristalle)."""
    rnd = random.Random(seed)
    for i in range(n):
        u = rnd.uniform(u_from, u_to)
        q = along(d, kinds, u)
        choices = []
        if sides:
            choices += [1, -1]
        if top:
            choices += [0]
        s = rnd.choice(choices)
        sz = size * rnd.uniform(0.7, 1.3)
        if s == 0:
            local = (rnd.uniform(-0.2, 0.2), rnd.uniform(-0.25, 0.25) * q["w"], q["h"] / 2 + 0.005)
            size3 = (sz * 1.3, sz, 0.03)
        else:
            local = (rnd.uniform(-0.2, 0.2), s * (q["w"] / 2 + 0.005), rnd.uniform(-0.15, 0.3) * q["h"])
            size3 = (sz * 1.3, 0.03, sz * 0.8)
        d.add(f"spot{i}", "box", size3, vadd(q["pos"], R(q["a"], local)), pitch(q["a"]), role, q["joint"], lod,
              material)
