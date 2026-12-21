"""Brontomammoth – Hybrid aus Brontosaurus und Mammut (Stärke: Stosszahn-Riese mit riesigen HP).
Bauplan Sauropod.

Konzept: "Eiszeit-Donnerechse": ein Brontosaurus, dessen Vorderkörper in ein dickes Mammut-Zottelfell
gehüllt ist. Am Ende des langen, schräg getragenen Halses sitzt ein Mammutkopf mit hohem Schädel-Dom,
hängendem Rüssel und riesigen, eingedrehten Stosszähnen. Hinten schaut der nackte, grün geschuppte
Brontosaurus-Schwanz aus dem Fell, an der Spitze mit Mammut-Haarquaste.

Eltern-Merkmale:
- Brontosaurus: langer, tiefer Hals (ca. 30° schräg), Hüfte höher als die Schultern, breite Hüftwülste,
  Widerrist, mittellanger dicker Schwanz, schwere Säulenbeine, olivgrüne Haut.
- Mammut: Kopf mit Schädel-Dom, Haarschopf, kleinen Fellohren, Rüssel mit Ringfalten, weit ausgreifenden
  eingedrehten Stosszähnen; Zottelfell-Schürze mit ausgefransten Enden, hoher Schulterbuckel, Fellhosen an
  den Beinen, Schwanzquaste, rotbraunes Fell.
Hybrid-Eigenheit: Fellmähne entlang des ganzen Langhalses mit hängender Fellwamme darunter (statt des
Brontosaurus-Kehlkiels), Rüssel und Stosszähne hoch oben am Halsende; vorne Fell, hinten Schuppen.
Palette: Mammut-Rotbraun als Fell, Brontosaurus-Olivgrün am nackten Schwanz und an den Hüftwülsten,
Elfenbein-Stosszähne.
"""
from lib import *
from hybrids._q4_tools import leg_shape, autolod, diet, mod

MAM = mod("Mammoth")
BRO = mod("Brontosaurus")


def mammoth_head(d, scale=0.8, tilt=0.0, jaw_open=6.0):
    """Mammutkopf (Mammut-Rezept) am Halsende des Brontosaurus."""
    return MAM.mammoth_head(d, None, scale=scale, tilt=tilt, jaw_open=jaw_open)


def body_fur(d):
    """Zottelfell-Schürze an den Rumpfflanken mit ausgefransten Enden + Bauchfell (wie beim Mammut)."""
    lens = (0.46, 0.32, 0.52, 0.38)
    for sg in d.spine.of("body"):
        f = sg.frame
        for side, s in SIDES:
            d.box(f"skirt{sg.idx}{side}", (sg.L * 0.95, 0.08, sg.h * 0.55), (0, s * (sg.w / 2 + 0.03), -sg.h * 0.18),
                  "gd", sg.joint, frame=f)
            for k in range(2):
                lx = -sg.L * 0.25 + k * sg.L * 0.5
                ln = lens[(k + sg.idx) % 4]
                d.box(f"fringe{sg.idx}{side}{k}", (sg.L * 0.45, 0.07, ln),
                      (lx, s * (sg.w / 2 + 0.02), -sg.h * 0.45 - ln / 2 + 0.06), "gdd", sg.joint, frame=f)
        d.box(f"bellyfur{sg.idx}", (sg.L * 0.8, sg.w * 0.7, 0.26), (0, 0, -sg.h / 2 - 0.1), "gdd", sg.joint, frame=f)


def neck_mane(d):
    """Hybrid: Fellmähne oben auf dem Langhals und hängende Fellwamme darunter (statt Kehlkiel)."""
    segs = d.spine.of("neck")
    n = len(segs)
    for k, sg in enumerate(segs):
        f, L, w, h, j = sg.frame, sg.L, sg.w, sg.h, sg.joint
        t = k / max(1, n - 1)
        d.box(f"mane{k}", (L * 0.95, w * 0.62, 0.18), (0, 0, h / 2 + 0.07), "gd", j, frame=f)
        dep = 0.42 - 0.24 * t
        d.box(f"wattle{k}", (L * 0.9, w * 0.6, dep), (0, 0, -h / 2 - dep / 2 + 0.06), "gd", j, frame=f)
        d.box(f"wattlef{k}", (L * 0.4, w * 0.4, 0.2), (L * 0.15, 0, -h / 2 - dep + 0.02), "gdd", j, frame=f)


def scaly_tail(d):
    """Nackter Brontosaurus-Schwanz: Schwanzkerne olivgrün, Haarquaste (Mammut) an der Spitze."""
    for p in d.parts:
        if p.joint.startswith("Tail") and p.role == "g":
            p.role = "gl"
    for p in d.parts:
        if p.name in ("humptop", "ridge"):
            p.role = "gd"
    tip = d.anchors["tail_tip"]
    d.box("tailtuft", (0.24, 0.24, 0.42), vadd(tip, (-0.04, 0, -0.12)), "gdd", d.spine.last_tail_joint)
    d.box("tailtuft2", (0.18, 0.2, 0.2), vadd(tip, (-0.22, 0, -0.26)), "gd", d.spine.last_tail_joint)


PAL = palette(
    (0.50, 0.31, 0.18),            # g  rotbraunes Mammutfell
    light=(0.50, 0.58, 0.28),      # gl Brontosaurus-Olivgrün (nackter Schwanz, Hüftwülste)
    dark=(0.33, 0.19, 0.10),       # gd dunkles Zottelfell
    darker=(0.19, 0.11, 0.06),     # gdd Fellenden, Rüsselringe
    belly=(0.95, 0.90, 0.76),      # b  Elfenbein (Stosszähne), Bauch
    belly_dark=(0.80, 0.73, 0.58), # bd Zahnwurzel, Nägel
    mouth=(0.80, 0.42, 0.45),
    eye=(0.90, 0.35, 0.15),        # Brontosaurus-Orange-Auge
)

RECIPE = dict(
    id="Brontomammoth",
    plan="Sauropod",
    base_scale=0.85,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=4, tail_len=3.4, body_len=2.6, neck_len=3.9, hip_x=-1.2,
                        back_z=2.8, body_rise=-0.1, body_curve=1.0, body_arch=0.25, body_w=1.85, body_h=1.8,
                        tail_base=1.05, tail_end=0.16, tail_lift=-0.6, tail_bend=1.3, neck_angle=46, neck_bend=-4,
                        neck_w=1.2, neck_end=0.72, neck_flat=1.1),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail",), scales_on=("tail",), belly_on=("tail",), muscles_on=(),
    ),
    head=C(mammoth_head, scale=0.82, tilt=-4, jaw_open=6),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=1.09, thick=1.38, thigh=1.0, shin=0.95, meta=0.45, knee=-12, ankle=12, foot="pillar",
                    toes=3),
          front=dict(scale=1.0, thick=1.3, thigh=1.0, shin=0.95, meta=0.5, knee=8, ankle=-8, foot="pillar",
                     toes=3)),
    ],
    features=[],
    extras=[BRO.hip_bulges, BRO.withers, body_fur, neck_mane, MAM.hump, MAM.leg_fur, scaly_tail,
            leg_shape(hind=dict(thighU=(0.6, 0.85, 1.3), thighD=(0.72, 0.9, 1.0), foot=1.1),
                      front=dict(thighU=(0.62, 0.88, 1.25), thighD=(0.75, 0.9, 1.0), foot=1.1)),
            diet(248), autolod(158)],
)


def build():
    return assemble(RECIPE)
