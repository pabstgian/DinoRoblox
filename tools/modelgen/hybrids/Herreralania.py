"""Herreralania – Hybrid aus Herrerasaurus und Megalania (Legendär, Stärke: stark gegen Trias-Dinos).
Bauplan Sprawler (Rumpf, Spreizbeine und Schwanz von der Megalania).

Konzept: "Raubsaurier-Waran". Der lange, flache Megalania-Leib auf Spreizbeinen mit schleifendem, geringeltem
Schwanz trägt vorne auf dem Waranhals den grossen, hohen Herrerasaurus-Schädel mit Zahnkerbe, langen
Fangzähnen und rauen Augenleisten, fauchend weit offen. Über Nacken, Rücken und Schwanzwurzel läuft ein hoher
Kamm aus Dornen auf einem Rückenfirst; die Vorderfüsse tragen die grossen Hakenkrallen des Herrerasaurus.

Eltern-Merkmale:
- Herrerasaurus: hoher robuster basal-Schädel mit Kerbe im Oberkiefer, langen Zähnen, rauen dunklen
  Augenleisten und Wangenwulst, Maul fauchend offen; Rückenfirst (keel), dunkle Querbänder, grosse
  Hakenkrallen, rotbraun.
- Megalania: flacher langer Waranleib mit Fassbauch, langer Hals mit Kehlfalte und Schulterfalte,
  Spreizbeine mit Krallenfüssen, sehr langer seitlich abgeflachter Schwanz mit dunklen Ringen, gelbe
  Perlschuppen-Tupfen.
Hybrid-Eigenheit: Theropoden-Kopf auf Waranhals + hoher Dornenkamm von Nacken bis Schwanzwurzel (von der Seite
eine Zackenlinie, die keiner der Eltern hat).
Unterschied zu Beelzelania (gleicher Waranleib): schmaler hoher Zahnschädel statt flachem Froschkopf,
Dornenkamm statt Krötenleisten, Rostrot statt Giftgrün.
Stärke: stark gegen Trias-Dinos (Urjäger der Trias).
Palette: Rostrot-Braun mit gelben Perltupfen, dunkle Bänder und Dornen, cremefarbener Bauch, gelbe Augen.
"""
from lib import *
from hybrids._q3_tools import mod, autolod, budget, sprawl

HERRERA = mod("Herrerasaurus")
MEGA = mod("Megalania")


def back_bands(d):
    """Dunkle Herrerasaurus-Querbänder über Rücken und Hals."""
    for k, (kind, u) in enumerate((("body", 0.2), ("body", 0.55), ("body", 0.88), ("neck", 0.5))):
        q = along(d, kind, u)
        d.box(f"band{k}", (0.16, q["w"] + 0.03, q["h"] * 0.55), (0, 0, q["h"] * 0.22), "gd", q["joint"],
              frame=Frame(q["pos"], pitch(q["a"])))


def hook_claws(d):
    """Grosse Herrerasaurus-Hakenkrallen an den Vorderfüssen (nach vorne-unten gebogen)."""
    for side, s in SIDES:
        F = d.anchors.get(f"ffootpt_{side}") or d.joints[f"FrontFoot{side}"].pivot
        for k in range(2):
            start = vadd(F, (0.18, s * (0.05 + 0.12 * k), 0.1))
            curved_horn(d, f"hook{side}{k}", start, (1.0, s * 0.15, 0.35), 0.4 - 0.06 * k, 0.08, 2, 45,
                        (0, 1, 0), "w", "w", "gdd", f"FrontFoot{side}", collar=False)


PAL = palette(
    (0.60, 0.33, 0.22),            # g  Rostrot-Braun (Herrerasaurus-Rot + Waran-Braun)
    light=(0.90, 0.76, 0.40),      # gl gelbe Perltupfen, Muskelflächen
    dark=(0.34, 0.16, 0.12),       # gd dunkle Querbänder, Dornen, Rückenfirst
    darker=(0.16, 0.08, 0.06),     # gdd Dornspitzen, Augenleisten, Schwanzringe
    belly=(0.92, 0.84, 0.66),      # b  cremefarbener Bauch
    mouth=(0.80, 0.32, 0.42),
    eye=(0.98, 0.72, 0.12),
)

RECIPE = dict(
    id="Herreralania",
    plan="Sprawler",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=4.3, body_len=2.4, neck_len=1.3, hip_x=-1.0,
                        back_z=1.05, body_rise=0.06, body_curve=1.0, body_arch=0.1, body_w=1.1, body_h=0.74,
                        tail_base=0.64, tail_end=0.08, tail_lift=-0.66, tail_bend=0.8, tail_flat=1.3, neck_angle=30,
                        neck_bend=-12, neck_w=0.6, neck_end=0.5),
        tail_joints=3, belly_from=3, hip_u=0.15, shoulder_u=0.88, stripes_on=(), scales_on=(),
        profile=("keel", "round"), profile_on=("body", "neck"), keel_h=0.24, belly_drop=0.3, muscles_on=(),
    ),
    head=C(basal_skull, scale=0.7, snout=1.1, height=1.2, width=1.12, jaw_open=24, tilt=-2, tooth_len=1.35),
    limbs=[
        C(quad_legs, stride=12,
          hind=dict(scale=0.64, thick=1.12, hip_a=8, knee=-20, ankle=12, shin=0.62, meta=0.7, foot="claw", toes=3,
                    dew=False, foot_len=1.2),
          front=dict(scale=0.56, thick=1.08, hip_a=-6, knee=10, ankle=-4, shin=0.62, meta=0.7, foot="claw", toes=3,
                     dew=False, foot_len=1.1)),
    ],
    features=[
        C(back_plates, n=10, kinds=("tail", "body", "neck"), u_from=0.42, u_to=0.92, height=0.62, alternate=False,
          shape="spike", peak=0.55, min_h=0.4, role="gd", tip_role="gdd"),
        C(spots, kinds=("body", "tail"), n=10, size=0.16, role="gl", seed=7, u_from=0.0, u_to=1.0),
    ],
    extras=[HERRERA.brow_ridges, MEGA.monitor_details, MEGA.tail_bands, back_bands, hook_claws, budget(246)],
)


def build():
    d = assemble(RECIPE)
    sprawl(d, 64.0)
    autolod(156)(d)
    d.ground()
    return d
