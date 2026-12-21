"""Torvoleo = Torvosaurus + Thylacoleo (Stärke: Pranke betäubt manchmal). Bauplan BigTheropod.

Konzept: "Pranken-Schlächter". Der buckelige Torvosaurus-Körper auf Säulenbeinen, aber mit zwei gewaltigen
Pranken-Armen wie ein Beutellöwe: dicker bepelzter Unterarm, breite Pfote mit Ballen und eine riesige gebogene
Daumenkralle. Der schwere Schwanz hängt wie der Stützschwanz des Beutellöwen tief zum Boden. Über Rücken und
Hinterteil laufen dunkle Tigerstreifen.
Eltern-Merkmale:
- Torvosaurus: megalo_skull (vorne höher als hinten, überhängende Spitze mit Hakenzähnen, Tränenbein-Buckel),
  megalo-Rumpf mit Hüftbuckel, kurzer sehr dicker Hals, Doppelreihe dunkler Schuppenplatten, Säulenbeine,
  Daumenkrallen-Arme, Moosgrün.
- Thylacoleo: grosse Klingen-Schneidezähne vorne (oben und unten), lange Brechschere-Klinge an der Wange, runde
  Ohren, dunkle Querstreifen über Rücken, Hinterteil und Schwanz, dicke Daumenkralle an der Vorderpfote,
  dicker hängender Stützschwanz, Oliv-Graubraun.
Hybrid-Eigenheit: übergrosse Pranken-Arme (dicker als bei jedem anderen Theropoden, mit Pfote und Ballen) und
der zum Boden hängende Stützschwanz (Silhouette: Schwanz fällt nach hinten-unten statt waagrecht).
Stärke "Pranke betäubt": Prankenhieb mit der Daumenkralle.
Palette: Oliv-Graubraun (Mischung Moosgrün + Beutellöwe), helles Fell an Unterarm und Wangen, moosgrüne Platten,
fast schwarze Tigerstreifen, orange Augen.
"""
from lib import *
from hybrids._q1_tools import autolod, diet, mod

TORV = mod("Torvosaurus")
THYL = mod("Thylacoleo")

PAL = palette(
    (0.54, 0.50, 0.34),            # g  Oliv-Graubraun
    light=(0.74, 0.70, 0.52),      # gl helles Fell: Unterarm, Wangen, Muskelflächen
    dark=(0.28, 0.34, 0.20),       # gd Moosgrün: Schuppenplatten, Brauen
    darker=(0.13, 0.11, 0.08),     # gdd Tigerstreifen, Augenhöhle
    belly=(0.90, 0.86, 0.70),
    belly_dark=(0.70, 0.64, 0.50),
    mouth=(0.80, 0.38, 0.40),
    eye=(0.98, 0.52, 0.12),
)


def leo_face(d):
    """Beutellöwen-Gesicht am Megalosaurier-Schädel: Klingen-Schneidezähne vorne oben/unten, Brechschere-Klinge
    an der Wange, runde Ohren, helle Wangen."""
    hk = d.head
    for side, s in SIDES:
        hk.pyramid(f"linc{side}", (0.14, 0.09, 0.42), (1.86, 0.08 * s, -0.48), "w", rot_=rot(pitch(14), flip_down()))
        hk.pyramid(f"jinc{side}", (0.13, 0.09, 0.34), (1.5, 0.08 * s, 0.14), "w", rot_=pitch(-18), jaw=True)
        hk.box(f"lblade{side}", (0.5, 0.04, 0.12), (0.72, 0.36 * s, -0.08), "w", uniform=True)
        hk.box(f"lcheek{side}", (0.5, 0.08, 0.3), (0.18, 0.4 * s, 0.16), "gl", stretch=False)
        hk.box(f"ear{side}", (0.22, 0.1, 0.26), (0.0, 0.34 * s, 0.62), "g", stretch=False, rot_=roll(-20 * s))
        hk.box(f"earin{side}", (0.05, 0.06, 0.15), (0.06, 0.35 * s, 0.6), "p", stretch=False, lod=LOD_DETAIL)


def paw_arms(d):
    """Pranken: bepelzter dicker Unterarm, breite Pfote mit Ballen, Daumen mit grosser gebogener Kralle."""
    for side, s in SIDES:
        E, W = d.anchors[f"elbow_{side}"], d.anchors[f"hand_{side}"]
        j = f"ArmLower{side}"
        d.beam(f"pfur{side}", vlerp(E, W, 0.1), vlerp(E, W, 0.85), 0.44, 0.48, "gl", j)
        d.box(f"paw{side}", (0.56, 0.52, 0.3), vadd(W, (0.14, 0, -0.08)), "g", j, rot=pitch(-40))
        d.box(f"ppad{side}", (0.42, 0.42, 0.04), vadd(W, (0.04, 0, -0.22)), "bd", j, rot=pitch(-40), lod=LOD_DETAIL)
        d.box(f"pthumb{side}", (0.22, 0.16, 0.16), vadd(W, (0.1, s * 0.22, 0.02)), "g", j)
        curved_horn(d, f"pclaw{side}", vadd(W, (0.2, s * 0.3, 0.0)), (0.7, s * 0.3, -0.2), 0.85, 0.14, segs=1,
                    curve=-40, role="w", tip_role="w", collar=False, j=j, taper=0.6)


RECIPE = dict(
    id="Torvoleo",
    plan="BigTheropod",
    base_scale=1.08,
    palette=PAL,
    # Torvosaurus-Rumpf (Hüftbuckel, dicker kurzer Hals), Schwanz hängt als Stützschwanz nach unten
    spine=spine_preset("megalo", tail_len=4.0, tail_base=1.0, tail_end=0.28, tail_lift=-1.55, tail_bend=1.6),
    head=C(megalo_skull, scale=1.08, snout=1.0, tilt=-4, jaw_open=22, tooth_len=1.05),
    limbs=[
        C(arms, style="thumbclaw", length=1.6, thick=2.0, claw_len=1.2, upper_a=-28, lower_a=-52, hand_a=-30),
        C(biped_legs, style="pillar", stride=(20, -12), foot="claw", toes=3, dew=True, thick=1.08, scale=1.15,
          foot_len=1.1),
    ],
    features=[],
    extras=[leo_face, paw_arms, TORV.megalo_plates, THYL.stripes, diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
