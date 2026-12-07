"""Basilosaurus – urzeitlicher Wal (Urwal, Archaeoceti), Eozän (ca. 41–34 Mio. Jahre), bis 18 m lang.

Formmerkmale:
- extrem langer, aalartig schlanker Körper (längstes Modell der Meeresgruppe), sanft auf- und abwogend
  (Wale schwimmen mit senkrechter Wellenbewegung)
- kleiner, langgestreckter Kopf mit Wolfs-/Krokodilmaul: vorne lange Fangzähne, hinten breite dreieckige
  Sägezähne (heterodont, Säugetier-Gebiss), Nasenöffnung mitten auf der Schnauze
- WAAGRECHTE Schwanzfluke (von oben breit, von der Seite fast unsichtbar) – Reptilien/Haie haben senkrechte
- kleine Brustflossen mit Ellbogen, winzige Hinterbeinchen mit Zehen am Becken (Rest der Landvorfahren)
- glatter Rücken ohne Stacheln, niedriger Rückenkiel, helle Flecken auf graubraunem Rücken, cremeweisser Bauch
Unterscheidung: Mosasaurus hat Haischwanz (senkrecht, unterer Lappen grösser) + Rückenzacken, Ichthyosaurus
Nadelschnauze + Rückenflosse, Liopleurodon/Kronosaurus Riesenkopf + 4 grosse Paddel. Bauplan MarineReptile.
"""
import math
from lib import *

SQ2 = 2 ** 0.5


def _path():
    """Lange Wirbelsäule mit sanfter senkrechter Welle (Amplitude nimmt zum Kopf hin ab)."""
    n_tail, n_body, n_neck = 6, 4, 1
    xs = [-6.6 + 5.0 * i / n_tail for i in range(n_tail)] + [-1.6 + 3.8 * i / n_body for i in range(n_body + 1)]
    xs.append(2.65)
    pts = []
    for x in xs:
        t = (x + 6.6) / 9.25
        amp = 0.2 * (1 - t) ** 1.3
        pts.append((round(x, 3), round(1.05 + amp * math.sin(t * 2.6 * math.pi) + 0.08 * t, 3)))
    wh = [(0.22, 0.22), (0.32, 0.34), (0.44, 0.46), (0.58, 0.6), (0.72, 0.74), (0.86, 0.86),
          (0.98, 0.94), (1.08, 1.04), (1.04, 1.0), (0.94, 0.9),
          (0.8, 0.76)]
    return dict(pts=pts, wh=wh, n_tail=n_tail, n_body=n_body, n_neck=n_neck)


def whale_jaw(d):
    """Säugetier-Gebiss: hinten je Kiefer 3 breite dreieckige Sägezähne mit Nebenzacken, vorne 1 langer
    Fangzahn; Nasenöffnung mitten auf der Schnauze; Kiefer-Wulst."""
    hk = d.head
    for side, s in SIDES:
        for k in range(3):
            x = 0.45 + 0.32 * k
            # breite dreieckige Sägezähne
            hk.pyramid(f"saw{side}{k}", (0.2, 0.06, 0.2), (x, 0.27 * s, -0.12), "w", rot_=flip_down())
            hk.pyramid(f"sawl{side}{k}", (0.18, 0.06, 0.18), (x + 0.12, 0.25 * s, 0.1), "w", jaw=True)
        hk.pyramid(f"fang{side}", (0.08, 0.08, 0.3), (2.1, 0.17 * s, -0.13), "w", rot_=flip_down())
        hk.pyramid(f"fangj{side}", (0.07, 0.07, 0.26), (2.0, 0.16 * s, 0.11), "w", jaw=True)
        hk.box(f"blow{side}", (0.18, 0.06, 0.04), (1.35, 0.07 * s, 0.34), "k")
        hk.box(f"jowl{side}", (0.55, 0.06, 0.16), (0.3, 0.33 * s, -0.12), "gd", jaw=True, stretch=False)


def flukes(d):
    """Waagrechte Schwanzfluke: zwei breite, nach hinten gepfeilte Lappen aus je 3 flachen Platten + Kante."""
    tip = d.anchors["tail_tip"]
    j = d.spine.last_tail_joint
    a = d.spine.of("tail")[0].a
    fr = Frame(tip, pitch(a))
    up = fr.dir((0, 0, 1))
    d.box("flukeroot", (0.55, 0.42, 0.16), (0.05, 0, 0), "g", j, frame=fr)
    for side, s in SIDES:
        pts = [(0.15, s * 0.12, 0), (-0.02, s * 0.62, 0), (-0.28, s * 1.1, 0), (-0.62, s * 1.5, 0)]
        for k in range(3):
            chord = 0.62 * (1 - 0.26 * k)
            d.beam(f"fluke{side}{k}", fr.p(vadd(pts[k], (-chord * 0.3, 0, 0))),
                   fr.p(vadd(pts[k + 1], (-chord * 0.3, 0, 0))), chord, 0.1 - 0.015 * k, "g", j, up=up, extend=0.08)
        d.beam(f"flukeedge{side}", fr.p((0.2, s * 0.15, 0.03)), fr.p((-0.56, s * 1.47, 0.02)), 0.09, 0.06, "gd", j,
               up=up)
        d.spike(f"fluketip{side}", (0.12, 0.06), 0.28, fr.p((-0.62, s * 1.5, 0)), fr.dir((-0.8, s * 0.6, 0)),
                "gdd", j)


def hind_legs(d):
    """Winzige Hinterbeinchen am Becken (Schwanzansatz): Oberschenkel, Unterschenkel, Fuss mit 3 Zehen."""
    q = along(d, "tail", 0.9)
    j = q["joint"]
    for side, s in SIDES:
        hip = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.42, -q["h"] * 0.32)))
        knee = vadd(hip, (0.16, s * 0.13, -0.28))
        ank = vadd(knee, (-0.2, s * 0.05, -0.16))
        foot = vadd(ank, (0.1, s * 0.01, -0.06))
        d.beam(f"hthigh{side}", hip, knee, 0.15, 0.14, "g", j)
        d.beam(f"hshin{side}", knee, ank, 0.11, 0.1, "g", j)
        d.box(f"hfoot{side}", (0.2, 0.15, 0.06), foot, "gd", j)
        for t in range(3):
            d.box(f"htoe{side}{t}", (0.08, 0.03, 0.03), vadd(foot, (0.11, -0.04 + 0.04 * t, -0.01)), "w", j,
                  lod=LOD_DETAIL if t != 1 else LOD_CORE)


def countershade(d):
    """Cremeweisse untere Flanken an Rumpf, Hals und vorderem Schwanz."""
    for kind in ("tail", "body", "neck"):
        for sg in d.spine.of(kind):
            if kind == "tail" and sg.k < 2:
                continue
            for side, s in SIDES:
                d.box(f"flk{sg.idx}{side}", (sg.L * 0.94, 0.04, sg.h * 0.34), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.24),
                      "b", sg.joint, frame=sg.frame)


def back_keel(d):
    """Niedriger Rückenkiel am hinteren Schwanz (kein Stachel, keine Flosse)."""
    for k, u in enumerate((0.12, 0.28, 0.44)):
        q = along(d, "tail", u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.wedge(f"keel{k}", (0.55, 0.07, 0.12 - 0.02 * k), (0, 0, q["h"] / 2 + 0.05), "gd", q["joint"], frame=fr)


PAL = palette(
    (0.52, 0.49, 0.45),            # g  Graubraun (Walhaut)
    light=(0.72, 0.69, 0.62),      # gl helle Flecken
    dark=(0.32, 0.30, 0.29),
    darker=(0.14, 0.13, 0.14),
    belly=(0.92, 0.88, 0.80),      # b  cremeweisser Bauch
    mouth=(0.80, 0.42, 0.44),
    eye=(0.55, 0.35, 0.18),        # am braunes Säugetier-Auge
)

RECIPE = dict(
    id="Basilosaurus",
    plan="MarineReptile",
    base_scale=1.2,                # 18 m: einer der grössten Meeresjäger (Modell selbst schon sehr lang)
    palette=PAL,
    spine=dict(path=_path(), tail_joints=4, belly_from=2, hip_u=0.05, shoulder_u=0.85,
               stripes_on=("body",), scales_on=(), muscles_on=("body",)),
    head=C(marine_head, scale=0.85, snout=1.35, width=0.72, height=0.82, tilt=1, jaw_open=20, eye_size=0.6,
           tooth_len=0.8, bumps=0),
    limbs=[C(flippers, front=dict(length=0.85, width=0.42, sweep=38, droop=30), back=False)],
    features=[
        C(spots, kinds=("body", "tail"), n=9, size=0.18, role="gl", seed=4, u_from=0.1, u_to=0.95),
    ],
    extras=[countershade, whale_jaw, flukes, hind_legs, back_keel],
)


def build():
    return assemble(RECIPE)
