"""Beelzelania – Hybrid aus Beelzebufo und Megalania (Episch, Stärke: Giftbiss, Blutung über Zeit).
Bauplan Sprawler (Rumpf, Spreizbeine und Schwanz von der Megalania).

Konzept: "Krötenwaran". Ein langer, flacher Riesenwaran auf Spreizbeinen mit schleifendem Schwanz, aber vorne
sitzt auf dem Waranhals der riesige, flache Hornfrosch-Kopf des Beelzebufo: so breit wie der Körper, Maul quer
über die ganze Breite, Glubschaugen oben mit Hornknubbeln, Trommelfell. Aus dem Froschmaul hängt die lange
gespaltene Waranzunge. Hinter dem Kopf sitzen zwei grosse Giftdrüsen-Polster, der Rücken trägt die hellen
Krötenleisten und Warzen. Warnfarben: giftiges Gelbgrün mit schwarzen Flecken und orangen Augen.

Eltern-Merkmale:
- Beelzebufo: riesiger flacher Breitkopf mit Quermaul, Glubschaugen mit Hornknubbeln, Trommelfell, Zähnchen,
  dicke Zunge, Kehlsack; helle Rückenleisten, Warzen, Querbänder auf den Beinen, Schwimmhaut-Füsse hinten.
- Megalania: langer flacher Waranleib mit Fassbauch, langer Hals mit Kehlfalte, sehr langer seitlich
  abgeflachter Schwanz mit dunklen Ringen, Spreizbeine mit Krallenfüssen, Perlschuppen-Tupfen,
  lange gespaltene Zunge.
Hybrid-Eigenheit: Froschkopf (breiter als hoch) auf Waranhals, Giftdrüsen-Polster im Nacken, Warnfarben.
Unterschied zu Majungabufo: hier Waranleib + Froschkopf (lang und flach), dort Froschleib + Theropodenkopf.
Stärke: Giftbiss (Blutung über Zeit).
Palette: Gift-Gelbgrün mit schwarzen Flecken, gelbe Perltupfen, blassgelber Bauch, violette Zunge, orange Augen.
"""
from lib import *
from hybrids._q3_tools import mod, autolod, budget, sprawl

FROG = mod("Beelzebufo")
MEGA = mod("Megalania")


def toad_back(d):
    """Krötenleisten (helle Drüsenwülste) links/rechts über Rumpf und Nacken + Warzen und schwarze Flecken."""
    for sg in d.spine.of("body") + d.spine.of("neck"):
        for side, s in SIDES:
            d.box(f"ridge{sg.idx}{side}", (sg.L * 0.85, 0.1, 0.07), (0, s * sg.w * 0.3, sg.h / 2 + 0.06), "gl",
                  sg.joint, frame=sg.frame)
    rnd = ((-0.25, 0.14, 0.16), (0.22, -0.22, 0.18), (0.05, 0.36, 0.13))
    for sg in d.spine.of("body"):
        for k, (fx, fy, sz) in enumerate(rnd):
            d.box(f"blot{sg.idx}{k}", (sz * 1.4, sz, 0.04), (sg.L * fx, sg.w * fy, sg.h / 2 + 0.04), "gd", sg.joint,
                  frame=sg.frame)
            d.pyramid(f"wart{sg.idx}{k}", (0.09, 0.09, 0.08), (sg.L * fx + 0.12, sg.w * fy * 0.7, sg.h / 2 + 0.08),
                      "gdd", sg.joint, frame=sg.frame, lod=LOD_DETAIL)


def poison_glands(d):
    """Hybrid: zwei grosse Giftdrüsen-Polster (Parotiden) hinter dem Froschkopf auf dem Waranhals."""
    q = along(d, "neck", 0.75)
    fr = Frame(q["pos"], pitch(q["a"]))
    for side, s in SIDES:
        d.box(f"gland{side}", (0.55, 0.3, 0.26), (0, s * q["w"] * 0.32, q["h"] / 2 + 0.08), "am", q["joint"], frame=fr)
        d.box(f"glandd{side}", (0.36, 0.2, 0.06), (0.02, s * q["w"] * 0.32, q["h"] / 2 + 0.23), "gd", q["joint"],
              frame=fr)
        for k in range(2):
            d.box(f"pore{side}{k}", (0.06, 0.06, 0.04), (-0.12 + 0.22 * k, s * q["w"] * 0.32, q["h"] / 2 + 0.27), "k",
                  q["joint"], frame=fr, lod=LOD_DETAIL)


def fork_tongue(d):
    """Lange gespaltene Waranzunge aus dem Froschmaul (Megalania)."""
    hk = d.head
    hk.box("tstem", (1.1, 0.12, 0.06), (1.9, 0, 0.08), "p", jaw=True)
    for side, s in SIDES:
        hk.box(f"tfork{side}", (0.4, 0.08, 0.05), (2.6, s * 0.1, 0.08), "p", jaw=True, rot_=yaw(s * 22))
        hk.box(f"tforkt{side}", (0.16, 0.06, 0.045), (2.85, s * 0.2, 0.08), "pd", jaw=True, rot_=yaw(s * 22))


def leg_bands(d):
    """Schwarze Querbänder an Oberschenkeln und Oberarmen (Frosch-Beinbänder)."""
    for side, s in SIDES:
        for jn, pre in (("LegUpper", "lb"), ("FrontUpper", "fb")):
            j = f"{jn}{side}"
            A = d.joints[j].pivot
            low = d.joints[{"LegUpper": "LegLower", "FrontUpper": "FrontLower"}[jn] + side].pivot
            for k, t in enumerate((0.4, 0.75)):
                d.box(f"{pre}{side}{k}", (0.12, 0.38, 0.36), vlerp(A, low, t), "gd", j)


PAL = palette(
    (0.62, 0.74, 0.16),            # g  giftiges Gelbgrün
    light=(0.98, 0.88, 0.30),      # gl gelbe Perltupfen, Krötenleisten, Trommelfell
    dark=(0.10, 0.10, 0.08),       # gd schwarze Giftflecken, Bänder
    darker=(0.22, 0.12, 0.06),     # gdd Hornknubbel, Warzen, Schwanzringe
    belly=(0.98, 0.94, 0.62),      # b  blassgelber Bauch / Kehlsack
    belly_dark=(0.86, 0.74, 0.40),
    mouth=(0.66, 0.30, 0.56),      # p  violette Zunge (Megalania)
    eye=(0.98, 0.42, 0.06),        # am orange Glubschaugen + Giftdrüsen
)

RECIPE = dict(
    id="Beelzelania",
    plan="Sprawler",
    base_scale=0.95,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=4.3, body_len=2.4, neck_len=1.0, hip_x=-1.0,
                        back_z=1.05, body_rise=0.06, body_curve=1.0, body_arch=0.12, body_w=1.24, body_h=0.76,
                        tail_base=0.64, tail_end=0.08, tail_lift=-0.66, tail_bend=0.8, tail_flat=1.3, neck_angle=18,
                        neck_bend=-8, neck_w=0.72, neck_end=0.66),
        tail_joints=3, belly_from=3, hip_u=0.15, shoulder_u=0.88, stripes_on=(), scales_on=(),
        profile="round", belly_drop=0.32, muscles_on=(), roles=dict(top="gdd"),
    ),
    head=C(FROG.frog_head, scale=0.86, jaw_open=18, tilt=2),
    limbs=[
        C(quad_legs, stride=12,
          hind=dict(scale=0.66, thick=1.12, hip_a=8, knee=-20, ankle=12, shin=0.62, meta=0.7, foot="webbed", toes=4,
                    claws=True, dew=False, foot_len=1.3, toe_spread=1.3),
          front=dict(scale=0.54, thick=1.08, hip_a=-6, knee=10, ankle=-4, shin=0.62, meta=0.7, foot="claw", toes=3,
                     dew=False, foot_len=1.1)),
    ],
    features=[
        C(spots, kinds=("body", "tail"), n=10, size=0.16, role="gl", seed=7, u_from=0.0, u_to=1.0),
    ],
    extras=[MEGA.monitor_details, MEGA.tail_bands, toad_back, poison_glands, fork_tongue, leg_bands,
            budget(246)],
)


def build():
    d = assemble(RECIPE)
    sprawl(d, 66.0)
    autolod(156)(d)
    d.ground()
    return d
