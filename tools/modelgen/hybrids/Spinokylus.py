"""Spinokylus – Hybrid aus Spinosaurus und Ankylosaurus (Stärke: Panzer-Segel, stark in Wasser-Arenen).
Bauplan Armored.

Konzept: kurzer, hoch gewölbter Panzer-Tank (Schildkrötenkuppel) auf vier Säulenbeinen, auf dessen Kuppel ein
gepanzertes Spinosaurus-Segel steht. Vorne ein tief gehaltener, schmaler Krokodilkopf mit Rosette, hinten ein
kurzer Schwanz mit einer Paddel-Keule (Ankylosaurus-Keule mit senkrechter Ruderflosse).

Eltern-Merkmale:
- Spinosaurus: Rückensegel aus Dornfortsätzen und Haut (Bogenform), spino_skull mit Röhrenschnauze, Rosette
  und Stirnkamm, Paddelfüsse mit Schwimmhaut (hinten).
- Ankylosaurus: Osteoderm-Platten mit Kegeln auf dem Rücken, lange seitliche Panzerstacheln, Keulenschwanz,
  Schädel-Hörnchen, breite Säulenbeine.
Hybrid-Eigenheit: "Panzer-Segel": jeder Segeldorn trägt oben einen Osteoderm-Kegel und das Segel sitzt auf
einer hohen Kuppel; die Keule hat eine senkrechte Ruderflosse (Paddel-Keule).
Eigene Palette: Bronze-Moos mit türkisem Segel und goldenen Panzerplatten.
"""
import math

from lib import *
from lib.core import mmul, mvec


def osteoderm(d, n=4, size=0.5, rows=(0.3, 0.46), spike_len=0.75, plate_h=0.13):
    """Osteoderm-Platten (Ankylosaurus) seitlich neben dem Segel, Kegel auf der inneren Reihe, lange Stacheln."""
    for i in range(n):
        u = 0.1 + 0.82 * i / (n - 1)
        q = along(d, ("body", "tail"), u)
        sz = size * (0.55 + 0.45 * min(1.0, q["w"] / 1.1))
        j = q["joint"]
        for ri, f in enumerate(rows):
            for sd, s in SIDES:
                local = (0, s * f * q["w"], q["h"] / 2 + plate_h / 2 - 0.03 - 0.12 * ri)
                pos = vadd(q["pos"], R(q["a"], local))
                rr2 = mmul(pitch(q["a"]), roll(-s * (22 + 22 * ri)))
                d.add(f"osd{i}{ri}{sd}", "box", (sz * 1.1, sz * (0.9 if ri == 0 else 0.7), plate_h), pos, rr2,
                      "gd" if (i + ri) % 2 == 0 else "gdd", j, LOD_DETAIL if ri == 1 and i % 2 else LOD_CORE)
                if ri == 0:
                    kh = sz * 0.7
                    d.add(f"osk{i}{sd}", "pyramid", (sz * 0.5, sz * 0.5, kh),
                          vadd(pos, mvec(rr2, (0, 0, plate_h / 2 + kh / 2 - 0.01))), rr2, "bd", j,
                          LOD_CORE if i % 2 == 0 else LOD_DETAIL)
        for sd, s in SIDES:
            pos = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.5, q["h"] * 0.2)))
            d.spike(f"osp{i}{sd}", sz * 0.6, spike_len * (0.7 + 0.3 * min(1.0, q["w"])), pos,
                    R(q["a"], (-0.3, s * 1.0, 0.15)), "bd", j)


def armored_sail(d, kinds=("body",), u_from=0.0, u_to=1.0, height=2.4, n=7):
    """Gepanzertes Spinosaurus-Segel: senkrechte Haut-Felder (türkis/bronze), dunkle Dornen, auf jedem Dorn ein
    Osteoderm-Kegel (Hybrid)."""
    segs = [s for s in d.spine.segs if s.kind in kinds]
    L = sum(s.len for s in segs) * (u_to - u_from) / n
    for i in range(n):
        t = (i + 0.5) / n
        u = u_from + (u_to - u_from) * t
        q = along(d, kinds, u)
        H = max(0.2, height * math.sin(math.pi * t) ** 0.85)
        top = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 - 0.05)))
        fr = Frame(top, IDENT)
        j = q["joint"]
        sink = 0.3
        d.box(f"sail{i}", (L * 1.03, 0.08, H + sink), (0, 0, (H - sink) / 2), "gl" if i % 2 == 0 else "gd", j,
              frame=fr)
        d.box(f"sailsp{i}", (0.08, 0.12, H + 0.1), (L * 0.45, 0, (H + 0.1) / 2 - 0.05), "gdd", j, frame=fr)
        d.pyramid(f"sailk{i}", (0.2, 0.2, 0.22), fr.p((L * 0.45, 0, H + 0.14)), "bd", j)
        d.box(f"sailtop{i}", (L * 1.03, 0.1, 0.05), (0, 0, H), "gdd", j, frame=fr, lod=LOD_DETAIL)


def carapace_rim(d):
    """Breiter Panzerrand (Ankylosaurus-Schild) seitlich über den Beinen, leicht nach unten geneigt."""
    for sg in d.spine.of("body"):
        for sd, s in SIDES:
            d.box(f"rim{sg.k}{sd}", (sg.L * 0.98, 0.42, 0.12), (0, s * (sg.w / 2 + 0.12), sg.h * 0.08), "gd",
                  sg.joint, frame=sg.frame, rot=roll(-s * 18))


def club_paddle(d):
    """Hybrid: senkrechte Ruderflosse auf und unter der Keule (Paddel-Keule)."""
    q = along(d, "tail", 0.04)
    j = d.spine.last_tail_joint
    fr = Frame(q["pos"], pitch(q["a"]))
    d.wedge("cfin", (0.75, 0.06, 0.6), (-0.15, 0, 0.55), "gl", j, frame=fr)
    d.wedge("cfinb", (0.6, 0.06, 0.4), (-0.12, 0, -0.45), "gl", j, frame=fr, rot=WEDGE_UNDER_FWD)


PAL = palette(
    (0.36, 0.38, 0.22),            # g  Bronze-Moos
    light=(0.22, 0.76, 0.72),      # gl Türkis: Segel-Felder, Ruderflosse, Muskelflächen
    dark=(0.74, 0.55, 0.22),       # gd Bronze-Gold: Panzerplatten, Segel-Felder
    darker=(0.15, 0.13, 0.08),     # gdd Dornen, dunkle Platten
    belly=(0.90, 0.84, 0.64),
    belly_dark=(0.86, 0.80, 0.58), # bd Panzerkegel, Stacheln (Horn)
    mouth=(0.80, 0.36, 0.40),
    eye=(1.0, 0.56, 0.12),
)

RECIPE = dict(
    id="Spinokylus",
    plan="Armored",
    base_scale=1.05,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=2.5, body_len=2.6, neck_len=0.45, hip_x=-1.1,
                        back_z=1.75, body_rise=-0.15, body_curve=1.0, body_arch=0.55, body_w=2.0, body_h=1.5,
                        tail_base=0.8, tail_end=0.3, tail_lift=-0.25, tail_bend=1.0, neck_angle=-18, neck_w=0.9,
                        neck_end=0.8),
        tail_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85, stripes_on=(), scales_on=(),
        top_stripe=False, muscles_on=(), belly_on=("body", "neck"),
    ),
    head=C(spino_skull, scale=0.8, snout=1.1, width=1.1, tilt=-14, jaw_open=16, rosette=1.2),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=0.82, thick=1.35, shin=0.85, meta=0.6, knee=-22, ankle=28, foot="webbed", toes=3,
                    foot_len=1.4, toe_spread=1.4),
          front=dict(scale=0.74, thick=1.3, shin=0.9, meta=0.55, knee=22, ankle=-15, foot="hoof", toes=3)),
    ],
    features=[
        C(club_tail, size=0.8, role="gd", knob_role="bd", handle=False),
        C(horns, where="skull", length=0.35, base=0.14, segs=1, up=-5, out=65, curve=0, role="gdd", tip_role="bd"),
    ],
    extras=[armored_sail, osteoderm, carapace_rim, club_paddle],
)


def build():
    return assemble(RECIPE)
