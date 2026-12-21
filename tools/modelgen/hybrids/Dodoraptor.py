"""Dodoraptor = Dodo + Eoraptor (Stärke: flinker Picker, weicht oft aus). Bauplan Avian.

Konzept: Pick-Dodo. Ein runder Dodo-Rumpf auf flinken, langen Eoraptor-Vogelbeinen; der Hals ist nicht
aufgerichtet, sondern weit nach vorne-unten gestreckt, als würde das Tier gerade zupicken. Vorne sitzt statt
des Hakenschnabels der kurzschnäuzige Eoraptor-Zahnkopf mit Riesenaugen, an den Stummelflügeln wachsen
lange Greifklauen, und hinten schaut ein langer Echsenschwanz mit dem gekräuselten Dodo-Federbusch heraus.
Eltern-Merkmale:
  Dodo     – runder birnenförmiger Rumpf mit Federsäumen, Brustlatz und gefiederten "Hosen", Stummelflügel,
             gekräuselter heller Schwanzfederbusch, kurze gelbe Läufe mit Zehen, graue Federsäume.
  Eoraptor – basal-Schädel mit kurzer rundlicher Schnauze, grossen Augen und kleinen Zähnen, Greifhand mit
             3 Krallenfingern, Schwanz, helle Punktreihe auf dem Rücken, Gelbgrün, Beine style="bird".
Hybrid-Eigenheit: Pick-Haltung (Kopf tief vor der Brust), Krallenfinger an den Flügeln, Echsenschwanz mit
Federbusch-Ende.
Palette: Gelbgrün (Eoraptor) auf Dodo-Grau, gelbe Läufe, helle Rückenpunkte.
"""
from lib import *
from hybrids._q2_tools import autolod, diet, mod

DODO = mod("Dodo")
EORA = mod("Eoraptor")

PAL = palette(
    (0.55, 0.57, 0.62),            # g  Taubengrau (Dodo): Rumpf, Flügel
    light=(0.68, 0.76, 0.32),      # gl Gelbgrün (Eoraptor): Kopf, Hals-Ende, Schwanz
    dark=(0.40, 0.38, 0.42),       # gd Dodo-Dunkelgrau: Federsäume, Flügel
    darker=(0.22, 0.32, 0.12),     # gdd Dunkelgrün: Kopfstreifen, Klauenfinger, Augenhöhle
    belly=(0.94, 0.92, 0.82),      # b  Brustlatz, Federbusch, Rückenpunkte
    belly_dark=(0.90, 0.80, 0.34), # bd Gelb: Läufe (Dodo)
    mouth=(0.90, 0.46, 0.48),
    eye=(0.35, 0.80, 0.95),
)


def green_ends(d):
    """Eoraptor-Grün vorne und hinten: Kopf, Kiefer, vorderer Hals und Schwanz gelbgrün, Dodo-Grau in der Mitte."""
    for p in d.parts:
        if p.joint in ("Head", "Jaw", "Neck2") or p.joint.startswith("Tail"):
            if p.role == "g":
                p.role = "gl"
            elif p.role == "gd" and not p.name.startswith(("plume", "whand")):
                p.role = "gdd"


def wing_claws(d):
    """Eoraptor-Greifhand am Flügelbug: Mittelhand + 3 lange Finger mit gebogenen Krallen (nach vorne-unten)."""
    for side, s in SIDES:
        W = d.anchors[f"wrist_{side}"]
        j = f"WingTip{side}"
        hf = Frame(vadd(W, (0.04, s * 0.04, -0.04)), pitch(-55))
        d.box(f"whand{side}", (0.2, 0.12, 0.1), (0.08, 0, 0), "gd", j, frame=hf)
        for f, (fl, fan) in enumerate(((0.2, 20.0), (0.32, 0.0), (0.26, -20.0))):
            ff = Frame(hf.p((0.16, s * (0.03 * (f - 1)), 0)), rot(hf.r, pitch(fan)))
            d.box(f"wfing{side}{f}", (fl, 0.05, 0.055), (fl / 2, 0, 0), "gdd", j, frame=ff)
            d.add(f"wfin{side}{f}", "pyramid", (0.06, 0.045, 0.16), ff.p((fl + 0.06, 0, -0.02)),
                  rot(ff.r, pitch(-40), rot_to_dir((1, 0, 0))), "w", j)


RECIPE = dict(
    id="Dodoraptor", plan="Avian", base_scale=0.5,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=4, n_body=3, n_neck=2, tail_len=1.9, body_len=1.8, neck_len=1.2, hip_x=-0.7,
                        back_z=1.8, body_rise=0.2, body_curve=1.0, body_arch=0.18, body_w=1.55, body_h=1.5,
                        tail_base=0.5, tail_end=0.12, tail_lift=0.35, tail_bend=1.0, neck_angle=30, neck_bend=-46,
                        neck_w=0.66, neck_end=0.5),
        tail_joints=2, neck_joints=2, belly_from=2, hip_u=0.3, shoulder_u=0.74,
        stripes_on=(), scales_on=("tail",), muscles_on=("body",), scale_size=0.7,
    ),
    head=C(basal_skull, scale=0.95, snout=0.75, height=1.1, width=1.0, jaw_open=16, tilt=-26, eye_size=1.45,
           tooth_len=0.7),
    limbs=[
        C(wings, style="feather", span=0.95, chord=0.62, sweep=40, dihedral=-34, wrist=0.5, claws=0, bone=0.12,
          feather_count=3, roles=dict(bone="gd", feather="gd", feather2="g", tip="gdd", covert="gl")),
        C(biped_legs, style="bird", stride=(22, -16), scale=0.82, thick=1.2, foot="claw", toes=3, foot_len=1.1),
    ],
    features=[],
    extras=[DODO.tail_tuft, DODO.body_feathers, EORA.back_dots, wing_claws, green_ends, diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
