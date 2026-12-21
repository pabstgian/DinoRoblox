"""Supercamarus – Hybrid aus Supersaurus und Camarasaurus (Stärke: regeneriert HP im Kampf).
Bauplan Sauropod.

Konzept: "Kamel-Titan": der riesige, lange Supersaurus-Körper mit Peitschenschwanz trägt zwei Buckel
hintereinander wie ein Trampeltier, aus dem vorderen Buckel steigt ein langer S-Hals auf, der vorne einen
schweren Camarasaurus-Kastenkopf trägt.

Eltern-Merkmale:
- Supersaurus: sehr lange Säulenbeine, langer tief hängender Peitschenschwanz, runder Rückenbuckel mit
  dunkler Firstlinie, langer Hals, salbeigrüne Haut.
- Camarasaurus: grosser Kastenkopf mit hoher Stirnplatte, Nasenbuckel vor den Augen, Wangen und stumpfer
  Schnauze, Stiernacken-Buckel an der Schulter, S-Bogen im Hals (steil aus der Schulter, vorne geknickt),
  senfgelbe Zeichnung und grüne Augen.
Hybrid-Eigenheit: Doppelbuckel (Hüftbuckel + höherer Schulterbuckel mit Sattel dazwischen) und ein langer
S-Hals mit übergrossem Kastenkopf; am Hals helle "Heil"-Bänder in Moosgrün (Stärke: regeneriert HP).
Palette: Salbeigrün (Supersaurus) mit Senfgelb (Camarasaurus) an Buckeln, Kopfplatten und Streifen.
"""
import math

from lib import *
from hybrids._q4_tools import leg_shape, autolod, diet, mod, neck_angles

SUP = mod("Supersaurus")
CAM = mod("Camarasaurus")


def double_hump(d):
    """Zwei Buckel hintereinander (Trampeltier): runder Hüftbuckel und höherer Schulterbuckel, Sattel dazwischen.
    Senkrechte Blöcke in der Rumpfmitte verankert (keine Lücken), dunkle Firstlinie, helle Seitenwülste."""
    segs = d.spine.of("body")
    x_a, x_b = segs[0].p0[0], segs[-1].p1[0]
    humps = ((0.02, 0.42, 1.0, 5), (0.56, 1.0, 1.45, 5))   # u_von, u_bis, Höhe, Blöcke
    for h_i, (u0, u1, rise, n) in enumerate(humps):
        step = (x_b - x_a) * (u1 - u0) / n
        for i in range(n):
            t = (i + 0.5) / n
            x = x_a + (x_b - x_a) * (u0 + (u1 - u0) * t)
            q = d.spine.at_x(x)
            zc, h, w = q["pos"][2], q["h"], q["w"]
            top = zc + h / 2 + rise * math.sin(math.pi * t) ** 0.7
            H = top - zc
            d.box(f"hmp{h_i}{i}", (step * 1.1, w * 0.8, H), (x, 0, zc + H / 2), "g", "Body")
            d.box(f"hmpr{h_i}{i}", (step * 1.0, w * 0.42, 0.08), (x, 0, top + 0.02), "gd" if i % 2 else "gdd", "Body")
            if 0 < i < n - 1:
                for side, sg in SIDES:
                    d.box(f"hmps{h_i}{i}{side}", (step * 0.8, 0.05, H * 0.3), (x, sg * w * 0.41, top - H * 0.3),
                          "gd", "Body", lod=LOD_DETAIL)


def heal_bands(d):
    """Moosgrüne Bänder rund um den Hals (Regeneration) – je Band ein heller Ring."""
    for k, u in enumerate((0.2, 0.45, 0.7)):
        q = along(d, ("neck",), u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"heal{k}", (0.16, q["w"] * 1.08, q["h"] * 1.08), (0, 0, 0), "gl", q["joint"], frame=fr)


def big_box_head(d):
    """Camarasaurus-Kastenkopf (Stirnplatte, Nasenbuckel, Wangen, stumpfe Schnauze) + Kehlwamme."""
    CAM.box_head(d)
    hk = d.head
    hk.box("chinbox", (0.5, 0.5, 0.12), (0.6, 0, -0.2), "gd", jaw=True)


PAL = palette(
    (0.58, 0.66, 0.44),            # g  Salbeigrün (Supersaurus)
    light=(0.62, 0.84, 0.46),      # gl Moosgrün: Heil-Bänder, Muskelflächen
    dark=(0.82, 0.64, 0.24),       # gd Senfgelb (Camarasaurus): Streifen, Buckel-First, Kopfplatten
    darker=(0.30, 0.30, 0.16),     # gdd Oliv-Dunkel
    belly=(0.96, 0.92, 0.76),
    belly_dark=(0.80, 0.74, 0.56),
    mouth=(0.84, 0.40, 0.42),
    eye=(0.35, 0.65, 0.30),        # grüne Camarasaurus-Augen
)

RECIPE = dict(
    id="Supercamarus",
    plan="Sauropod",
    base_scale=0.95,
    palette=PAL,
    spine=dict(
        path=neck_angles(spine_path(n_tail=6, n_body=3, n_neck=4, tail_len=4.7, body_len=2.9, neck_len=3.5, hip_x=-1.3,
                        back_z=3.0, body_rise=0.25, body_curve=1.0, body_arch=0.1, body_w=1.8, body_h=1.9,
                        tail_base=0.95, tail_end=0.09, tail_lift=-1.0, tail_bend=1.2, neck_angle=68, neck_bend=-26,
                        neck_w=1.1, neck_end=0.62), (74, 66, 42, 12)),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=(),
    ),
    head=C(sauropod_head, scale=1.15, arch=0.6, snout=0.6, width=1.3, height=1.4, tilt=-20),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=1.33, thick=1.1, thigh=1.05, shin=1.0, meta=0.45, knee=-12, ankle=12, foot="pillar",
                    toes=3),
          front=dict(scale=1.3, thick=1.05, thigh=1.12, shin=1.0, meta=0.5, knee=8, ankle=-8, foot="pillar",
                     toes=3)),
    ],
    features=[],
    extras=[SUP.whip_tail, double_hump, big_box_head, heal_bands,
            leg_shape(hind=dict(thighU=(0.6, 0.85, 1.25), thighD=(0.72, 0.9, 1.0)),
                      front=dict(thighU=(0.62, 0.88, 1.2), thighD=(0.75, 0.9, 1.0))),
            diet(248), autolod(158)],
)


def build():
    return assemble(RECIPE)
