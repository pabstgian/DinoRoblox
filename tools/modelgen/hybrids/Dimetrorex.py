"""Dimetrorex = Dimetrodon + Tyrannosaurus rex ("Batterie-Segler"). Bauplan Sprawler.

Konzept: niedriger, kurzer und gedrungener Spreizbeiner mit einem riesigen Rex-Schädel (Kopf fast so gross wie
der Rumpf). Das Segel ist in zwei Hälften gespalten, die V-förmig nach aussen kippen, und läuft nach vorne bis
über den Nacken: am höchsten über den Schultern, wie eine brechende Welle. Kurzer dicker Stummelschwanz.

Eltern-Merkmale:
- Dimetrodon: Rückensegel aus Dornfortsätzen mit Haut dazwischen, Säbel-Eckzähne mit Kiefer-Stufe, dunkles
  Schläfenfenster, niedrige Spreizbein-Haltung mit Krallenfüssen, gerundeter Bauch.
- T. rex: tyrant_skull (tiefer Kasten, Wangenflügel, Augenhöcker, Augen nach vorn, Bananenzähne), dicke
  Säulen-Hinterbeine mit Keil-Muskel und Afterkralle, Nacken-Muskelwülste.
Hybrid-Eigenheit: gespaltenes V-Doppelsegel, nach vorne verschoben bis über den Hals; Riesenkopf auf Stummelkörper.
Stärke "Spezial lädt schneller": Segelbahnen wie Ladebalken in Gelb und Eisblau (gl/am).
Palette: Nachtblau-Schiefer, Segel eisblau/gelb, gelbes Auge.
"""
import math

from lib import *

PAL = palette(
    (0.24, 0.29, 0.42),            # g  Schiefer-Nachtblau
    light=(0.56, 0.80, 0.92),      # gl Eisblau: Segelbahnen, Muskelflächen
    dark=(0.12, 0.15, 0.26),       # gd dunkle Streifen
    darker=(0.07, 0.08, 0.14),     # gdd Segel-Dornen, Hornbasis
    belly=(0.88, 0.86, 0.78),
    belly_dark=(0.66, 0.66, 0.62),
    mouth=(0.82, 0.32, 0.42),
    eye=(1.0, 0.88, 0.16),         # am Auge + gelbe Lade-Bahnen
)


def twin_sail(d, n=8, height=1.9, splay=17.0, u_from=0.04, u_to=0.95):
    """Zwei Segelhälften (V nach aussen gekippt) über Rumpf und Hals; Profil steigt bis über die Schulter und
    fällt zum Kopf hin steil ab. Je Bahn: Haut (abwechselnd gl/am), Dornfortsatz (gdd), Kante (gd)."""
    kinds = ("body", "neck")
    segs = [s for s in d.spine.segs if s.kind in kinds]
    total = sum(s.len for s in segs) * (u_to - u_from)
    L = total / n
    for i in range(n):
        t = (i + 0.5) / n
        u = u_from + (u_to - u_from) * t
        q = along(d, kinds, u)
        H = max(0.25, height * math.sin(math.pi * t ** 2.1))
        for sd, s in SIDES:
            base = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.12, q["h"] / 2 - 0.05)))
            fr = Frame(base, rot(pitch(q["a"]), roll(s * splay)))
            j = q["joint"]
            d.box(f"tsail{i}{sd}", (L * 1.02, 0.06, H), (0, 0, H / 2), "gl" if i % 2 == 0 else "am", j, frame=fr)
            d.box(f"tspine{i}{sd}", (0.07, 0.1, H + 0.12), (L * 0.45, 0, (H + 0.12) / 2), "gdd", j, frame=fr)
            d.box(f"tedge{i}{sd}", (L * 1.02, 0.09, 0.06), (0, 0, H), "gd", j, frame=fr, lod=LOD_DETAIL)


def synapsid_fangs(d):
    """Dimetrodon-Säbelzähne + Kiefer-Stufe + Schläfenfenster am Rex-Schädel."""
    hk = d.head
    hk.box("jstep", (0.32, 0.6, 0.12), (1.08, 0, -0.1), "g")
    for sd, s in SIDES:
        fang(hk, f"saber{sd}", 1.1, 0.27 * s, -0.12, 0.55, 0.1, back=6, lod=LOD_CORE)
        fang(hk, f"lsaber{sd}", 1.3, 0.24 * s, 0.0, 0.28, 0.07, down=False, jaw=True, back=4, lod=LOD_CORE)
        hk.box(f"temp{sd}", (0.34, 0.03, 0.3), (0.02, 0.53 * s, 0.42), "gdd", stretch=False)


def rex_neck(d):
    """Rex-Nackenwülste + helles Flankenband am Stummelkörper."""
    q = along(d, "neck", 0.4)
    fr = Frame(q["pos"], pitch(q["a"]))
    for sd, s in SIDES:
        d.box(f"neckm{sd}", (0.45, 0.07, q["h"] * 0.55), (0, s * (q["w"] / 2 + 0.02), q["h"] * 0.05), "gl",
              q["joint"], frame=fr)
        q2 = along(d, "body", 0.45)
        d.box(f"flank{sd}", (1.6, 0.04, 0.1), (0, s * (q2["w"] / 2 + 0.02), -q2["h"] * 0.15), "am", "Body",
              frame=Frame(q2["pos"], pitch(q2["a"])), lod=LOD_DETAIL)


RECIPE = dict(
    id="Dimetrorex", plan="Sprawler", base_scale=1.05,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=4, n_body=3, n_neck=1, tail_len=2.2, body_len=2.1, neck_len=0.5, hip_x=-0.8,
                        back_z=1.3, body_rise=0.12, body_curve=1.0, body_w=1.3, body_h=1.0, tail_base=0.8,
                        tail_end=0.2, tail_lift=-0.35, tail_bend=1.1, neck_angle=16, neck_w=1.0, neck_end=0.95),
        tail_joints=2, belly_from=2, hip_u=0.15, shoulder_u=0.86, scales_on=(), stripes_on=("tail",), muscles_on=(),
        profile="round", belly_drop=0.3,
    ),
    head=C(tyrant_skull, scale=1.08, snout=0.95, width=1.0, height=1.02, tilt=4, jaw_open=24, tooth_len=1.0,
           look=26),
    limbs=[
        C(quad_legs, stride=10,
          hind=dict(style="pillar", scale=0.66, thick=1.2, hip_a=-12, knee=-70, ankle=86, foot="claw", toes=3,
                    dew=True),
          front=dict(scale=0.55, thick=0.95, hip_a=-10, knee=50, ankle=-30, foot="claw", toes=3)),
    ],
    features=[C(twin_sail, n=8, height=1.95, splay=17.0)],
    extras=[synapsid_fangs, rex_neck],
)


def build():
    return assemble(RECIPE)
