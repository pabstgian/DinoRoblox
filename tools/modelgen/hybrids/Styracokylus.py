"""Styracokylus – Styracosaurus + Ankylosaurus: Stachel-Igel mit Kuppelpanzer.

Konzept: kurzer, hoch gewölbter Kuppelpanzer (wie eine Schildkröte/Glyptodon) auf kurzen Beinen. Aus dem Panzer
strahlen lange Stacheln in alle Richtungen wie eine Krone, der Kopf trägt die Styracosaurus-Strahlenkrone und das
lange Nasenhorn, der Schwanz endet in einer Morgenstern-Keule.
Eltern-Merkmale:
  Styracosaurus – Strahlenkrone aus 6 langen Stacheln am kurzen Schild, langes gerades Nasenhorn, Ceratopsier-Kopf
                  mit Schnabel.
  Ankylosaurus  – Osteoderm-Platten mit Knubbeln, Seitenstacheln, Keulenschwanz.
Hybrid-Eigenheit: Kuppelpanzer, dessen Stacheln radial wie eine zweite Strahlenkrone über den ganzen Körper
laufen; Keule mit Stacheln (Morgenstern). Stärke "Stachelkragen und Keulenschwanz".
Bauplan Armored."""
import math
from lib import *
from lib.core import mmul, mvec, _norm


def crown_spikes(d, width=1.4, height=0.85, tilt=62.0, curve=9.0, rows=4, n=6, length=1.6, short=2):
    """Strahlenkrone: lange gerade Stacheln radial aus dem oberen Schildrand (wie Styracosaurus)."""
    hk = d.head
    sc = hk.scale
    W, H = width * sc, height * sc
    dz = H / rows
    chain, p = [], hk.p(hk.local["skull_back"], stretch=False)
    for r in range(rows):
        fr = Frame(p, mmul(hk.frame.r, pitch(90 - (tilt - curve * r))))
        chain.append(fr)
        p = fr.p((0, 0, dz))

    def F(z):
        r = min(rows - 1, max(0, int(z / dz)))
        return Frame(chain[r].p((0, 0, z - r * dz)), chain[r].r)

    zc, ry, rz = 0.4 * H, W / 2, 0.6 * H
    for i in range(n):
        phi = math.radians(-64 + 128 * i / (n - 1))
        y, z = ry * math.sin(phi) * 0.95, min(H, zc + rz * math.cos(phi) * 0.95)
        fz = F(z)
        dl = _norm((-0.2, math.sin(phi), math.cos(phi)))
        L = length * sc * (1 - 0.22 * abs(math.sin(phi)))
        curved_horn(d, f"crown{i}", fz.p((0, y, 0)), fz.dir(dl), L, 0.14 * sc, 2, 3, None, "b", "w", "gdd",
                    hk.joint)
    for i in range(short):
        s = 1 if i % 2 == 0 else -1
        phi = math.radians(s * 100)
        y, z = ry * math.sin(phi) * 0.95, max(0.05, zc + rz * math.cos(phi) * 0.95)
        fz = F(z)
        d.spike(f"crowns{i}", 0.1 * sc, 0.45 * sc, fz.p((0, y, 0)), fz.dir(_norm((0, s, -0.1))), "b", hk.joint)


def shell_spikes(d, n=5):
    """Lange Stacheln radial aus dem Kuppelpanzer (Mitte nach oben, Seitenreihen schräg nach aussen)."""
    body = d.spine.of("body")
    cx = (body[0].p0[0] + body[-1].p1[0]) / 2
    cz = min(s.c[2] for s in body) - 0.9
    for i in range(n):
        u = 0.1 + 0.8 * i / (n - 1)
        q = along(d, ("body",), u)
        w, h = q["w"], q["h"]
        top = vadd(q["pos"], R(q["a"], (0, 0, h / 2 + 0.05)))
        rad = _norm((top[0] - cx, 0, top[2] - cz))
        L = 1.7 - 0.6 * abs(u - 0.5)
        curved_horn(d, f"shs{i}", top, rad, L, 0.17, 2, -6, None, "b", "w", "gdd", q["joint"])
        if i % 2 == 0:
            for sd, s in SIDES:
                base = vadd(q["pos"], R(q["a"], (0, s * w * 0.4, h * 0.3)))
                dv = _norm((rad[0] * 0.6, s * 0.75, rad[2] * 0.55))
                curved_horn(d, f"shl{i}{sd}", base, dv, L * 0.8, 0.14, 1, 0, None, "b", "w", "gdd", q["joint"],
                            collar=False)


def dome_shell(d, n=4):
    """Kuppelpanzer: Platten (Mitte + 2 Seitenreihen) mit Knubbeln, tiefe Seitenschürze."""
    for i in range(n):
        u = 0.06 + 0.88 * i / (n - 1)
        q = along(d, ("body",), u)
        w, h = q["w"], q["h"]
        L = 0.95 * sum(s.len for s in d.spine.of("body")) / n
        for ri, th in enumerate((0.0, 42.0, 78.0)):
            for sd, s in ((("", 0),) if th == 0 else SIDES):
                t = math.radians(th)
                local = (0, (s or 1) * (w / 2 + 0.02) * math.sin(t), (h / 2 + 0.02) * math.cos(t))
                pos = vadd(q["pos"], R(q["a"], local))
                rr = mmul(pitch(q["a"]), roll(-(s or 1) * th))
                d.add(f"shp{i}{ri}{sd}", "box", (L, w * (0.42 if ri == 0 else 0.36), 0.12), pos, rr,
                      "gd" if (i + ri) % 2 == 0 else "gdd", q["joint"])
                if ri == 1:
                    d.add(f"shk{i}{sd}", "pyramid", (0.24, 0.24, 0.2), vadd(pos, mvec(rr, (0, 0, 0.14))), rr, "bd",
                          q["joint"], lod=LOD_DETAIL)


def mace(d):
    """Stacheln an der Keule (Morgenstern)."""
    q = along(d, "tail", 0.04)
    j = d.spine.last_tail_joint
    fr = Frame(q["pos"], pitch(q["a"]))
    for k, (dv, L) in enumerate((((0, 0, 1), 0.5), ((-0.6, 0, 0.8), 0.42), ((0.4, 0.9, 0.5), 0.38),
                                  ((0.4, -0.9, 0.5), 0.38), ((-0.9, 0, 0.1), 0.45))):
        d.spike(f"mace{k}", 0.16, L * 1.4, fr.p((0, 0, 0.12)), fr.dir(_norm(dv)), "b", j)


PAL = palette(
    (0.22, 0.50, 0.36),          # g  Smaragdgrün
    light=(0.42, 0.72, 0.52),
    dark=(0.12, 0.30, 0.22),     # gd Panzerplatten dunkelgrün
    darker=(0.30, 0.18, 0.10),   # gdd Hornbasis braun
    belly=(0.98, 0.92, 0.62),    # b  Stacheln strohgelb
    belly_dark=(0.86, 0.74, 0.36),
    mouth=(0.84, 0.40, 0.46),
    eye=(0.98, 0.30, 0.15),
)

RECIPE = dict(
    id="Styracokylus",
    plan="Armored",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=4, n_body=3, n_neck=1, tail_len=2.0, body_len=2.2, neck_len=0.75, hip_x=-1.2,
                        back_z=1.55, body_rise=0.0, body_curve=1.0, body_arch=1.05, body_w=2.1, body_h=1.8,
                        tail_base=0.75, tail_end=0.28, tail_lift=-0.35, tail_bend=1.0, neck_angle=18, neck_w=0.9,
                        neck_end=0.85),
        tail_joints=2, belly_from=2, hip_u=0.2, shoulder_u=0.86, stripes_on=(), scales_on=(),
        top_stripe=False, muscles_on=(),
    ),
    head=C(ceratopsian_head, scale=1.1, tilt=-10, jaw_open=10, cheek_horns=False),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=0.62, thick=1.4, shin=0.8, meta=0.55, knee=-22, ankle=26, foot="hoof", toes=3),
          front=dict(scale=0.58, thick=1.35, shin=0.85, meta=0.5, knee=20, ankle=-14, foot="hoof", toes=3)),
    ],
    features=[
        C(horns, where="nose", length=1.9, base=0.2, segs=3, up=62, out=0, curve=-2, role="b", tip_role="w"),
        C(frill, width=1.4, height=0.85, tilt=62, curve=9, rows=4, rim=5, rim_len=0.14, role="g", inner_role="gl",
          rim_role="gdd", spot_role="gd"),
        C(club_tail, size=0.72, role="gd", knob_role="bd", handle=False),
    ],
    extras=[crown_spikes, dome_shell, shell_spikes, mace],
)


def autolod(d, keep=158):
    """extra (zuletzt): kleinste Kernteile als LOD_DETAIL markieren, bis detail=low höchstens keep Teile hat."""
    core = [p for p in d.parts if p.lod <= LOD_CORE]
    per = {}
    for p in core:
        per[p.joint] = per.get(p.joint, 0) + 1
    for p in sorted(core, key=lambda p: p.volume):
        if d.count(1) <= keep:
            break
        if per[p.joint] > 1:
            p.lod = LOD_DETAIL
            per[p.joint] -= 1


RECIPE["extras"].append(autolod)


def build():
    return assemble(RECIPE)
