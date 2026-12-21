"""Megalosuchus = Megalosaurus + Suchomimus (Stärke: robuster Allrounder). Bauplan BigTheropod.

Konzept: "Flussräuber mit Gavial-Knauf". Der hochbeinige Suchomimus-Körper mit Hüftkamm und langer
Krokodilschnauze, aber mit der Wucht des Megalosaurus: breiterer, tieferer Rumpf, dicker Hals, durchgehender
Rückenfirst. Vorne endet die Krokodilschnauze in einem hohen, überhängenden Knauf (Megalosaurus-
Zwischenkiefer-Spitze, wie der Nasenknauf eines Gavials), auf dem Schwanz sitzt ein Krokodil-Schuppenkamm.
Eltern-Merkmale:
- Suchomimus: spino-Rumpf hochgestellt mit langem schrägem Hals, spino_skull mit langer Röhrenschnauze und
  Rosette, niedriger Hüftkamm (sail "hump") über Hüfte und Schwanzwurzel, lange Säulenbeine, Daumenkrallen-Arme,
  blaugrüner Kamm.
- Megalosaurus: Rückenfirst (keel) vom Hals bis zum Schwanz, dunkle Nackenborsten, grosse gelbgrüne Nachtaugen
  mit dunklen Augenringen und Brauenwulst, Tränenbein-Höcker, helle Querbänder auf Rumpf und Schwanz,
  überhängende Schnauzenspitze mit Hakenzähnen.
Hybrid-Eigenheit: hoher Hakenknauf vorne auf der Krokodilschnauze (Silhouette: lange flache Schnauze mit
hochgestellter Spitze) und doppelte Krokodil-Schuppenreihe als Sägekamm auf dem Schwanz.
Stärke "robuster Allrounder": schwerer, breiter Körper, dicke Arme mit Daumenkralle, kräftige Säulenbeine.
Palette: Flussschlamm-Ocker (Mischung Nachtgrau + Wüstensand), helle Megalosaurus-Bänder, blaugrüner
Suchomimus-Kamm, schwarze Borsten, gelbgrüne Nachtaugen.
"""
from lib import *
from hybrids._q1_tools import autolod, mod

MEGA = mod("Megalosaurus")

PAL = palette(
    (0.62, 0.55, 0.36),            # g  Flussschlamm-Ocker
    light=(0.86, 0.80, 0.62),      # gl helle Querbänder (Megalosaurus)
    dark=(0.28, 0.50, 0.58),       # gd Blaugrün: Hüftkamm, Firstkante (Suchomimus)
    darker=(0.12, 0.13, 0.15),     # gdd Borsten, Augenringe, Schuppenkamm
    belly=(0.95, 0.91, 0.78),
    belly_dark=(0.78, 0.70, 0.52),
    mouth=(0.82, 0.40, 0.42),
    eye=(0.80, 0.96, 0.30),        # gelbgrüne Nachtaugen
)


def gharial_knob(d):
    """Megalosaurus-Überhang auf der Spinosaurier-Rosette: hoher Knauf, der nach vorne überhängt, mit
    Hakenzähnen darunter, Nasenlöchern oben und dunkler Kante; dazu Tränenbein-Höcker und Nachtaugen-Ringe."""
    hk = d.head
    hk.box("knob", (0.46, 0.5, 0.46), (2.46, 0, 0.5), "g")
    hk.box("knobw", (0.3, 0.42, 0.2), (2.18, 0, 0.42), "g", shape="wedge", rot_=WEDGE_BACK)
    hk.box("knobf", (0.16, 0.44, 0.4), (2.76, 0, 0.47), "g", shape="wedge", rot_=WEDGE_UNDER_FWD)
    hk.box("knobtop", (0.38, 0.32, 0.05), (2.48, 0, 0.75), "gdd")
    for side, s in SIDES:
        hk.box(f"knobn{side}", (0.1, 0.05, 0.06), (2.54, 0.12 * s, 0.775), "k", lod=LOD_DETAIL)
        fang(hk, f"hook{side}", 2.68, 0.12 * s, 0.0, 0.26, 0.055, back=-14, lod=LOD_CORE)
        # Megalosaurus: Tränenbein-Höcker, Brauenwulst, dunkler Augenring um die Nachtaugen
        hk.box(f"lacr{side}", (0.18, 0.16, 0.14), (0.5, 0.24 * s, 0.5), "gdd", stretch=False, shape="pyramid",
               uniform=True)
        hk.box(f"ebrow{side}", (0.4, 0.12, 0.08), (0.3, 0.27 * s, 0.5), "gd", stretch=False)
        hk.box(f"ering{side}", (0.4, 0.03, 0.32), (0.3, 0.3 * s, 0.34), "gdd", stretch=False)


def croc_tail(d):
    """Hybrid: doppelte Reihe aufgestellter Krokodil-Schuppen als Sägekamm auf dem Schwanz."""
    for i in range(7):
        u = 0.14 + 0.62 * i / 6
        q = along(d, "tail", u)
        sz = 0.12 + 0.14 * min(1.0, q["w"] / 0.7)
        for side, s in SIDES:
            at = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.22, q["h"] / 2 - 0.02)))
            d.spike(f"csc{i}{side}", (sz * 1.3, sz * 0.5), sz * 1.25, at, R(q["a"], (-0.35, s * 0.18, 1)), "gdd",
                    q["joint"], lod=LOD_CORE if i % 2 == 0 else LOD_DETAIL)


RECIPE = dict(
    id="Megalosuchus",
    plan="BigTheropod",
    base_scale=1.1,
    palette=PAL,
    # Suchomimus-Rumpf (hochgestellter spino), aber schwerer (Megalosaurus-Wucht) mit durchgehendem First
    spine=spine_preset("spino", n_tail=5, n_neck=2, neck_len=1.25, neck_angle=30, neck_bend=-12, neck_w=0.82,
                       neck_end=0.6, back_z=2.6, hip_x=-1.1, body_len=2.5, body_w=1.22, body_h=1.34,
                       body_rise=0.32, tail_len=4.3, tail_base=0.82, tail_end=0.12, tail_lift=0.3,
                       tail_bend=1.3, tail_flat=1.3, profile=("keel", "round"), keel_h=0.26, belly_drop=0.26,
                       stripes_on=()),
    head=C(spino_skull, scale=1.0, snout=1.18, width=1.08, height=1.12, tilt=-10, jaw_open=16, rosette=1.0,
           crest=False, eye_size=1.25, tooth_len=1.1),
    limbs=[
        C(arms, style="thumbclaw", length=1.3, thick=1.35, claw_len=1.15),
        C(biped_legs, style="pillar", stride=(22, -13), foot="claw", toes=3, dew=True, thick=1.0, scale=1.18,
          meta=1.2),
    ],
    features=[
        # Suchomimus: niedriger langer Hüftkamm über Hüfte und Schwanzwurzel
        C(sail, kinds=("tail", "body"), u_from=0.4, u_to=0.8, height=0.95, n=6, profile="hump", thickness=0.1,
          role="gd", role2="gl", spine_role="gdd", edge_role="gdd"),
    ],
    extras=[gharial_knob, MEGA.nape_quills, MEGA.light_bands, croc_tail, autolod(158)],
)


def build():
    return assemble(RECIPE)
