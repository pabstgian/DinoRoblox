"""Eudistaurus = Eudimorphodon + Staurikosaurus (Stärke: schnell, höhere Krit-Chance). Bauplan Raptor.

Konzept: Segelarm-Stelzenjäger. Ein kleiner, hochbeiniger Staurikosaurus mit grossem Kopf auf kurzem steilem
Hals, dessen Arme türkise Flughäute tragen. Die Flughaut-Arme sind nicht hängend (wie beim Rhamphoraptor),
sondern steil nach oben-hinten aufgestellt: in der Seitenansicht stehen zwei Hautsegel als spitzes "V" über dem
Rücken. Im Maul sitzt das Zackengebiss des Eudimorphodon, an der Schwanzpeitsche das orange Rautensegel.
Eltern-Merkmale:
  Eudimorphodon  – Flughaut (türkis, mit Adern und Fingerknochen), Zackengebiss aus vielen kleinen, abwechselnd
                   langen/kurzen Zähnen, langer Schwanz mit orangem Rautensegel, tiefblauer Rücken.
  Staurikosaurus – grosser hoher basal-Schädel mit kurzer Schnauze auf kurzem steilem Hals, kurzer schmaler
                   Rumpf, sehr lange Läuferbeine, langer waagrechter Peitschenschwanz, dunkle Flecken,
                   "Kreuz des Südens" (helle Sternzacken auf dem Rücken).
Hybrid-Eigenheit: aufgestellte Hautsegel-Arme (V über dem Rücken), Stelzenbeine, Zackengebiss.
Stärke "schnell, höhere Krit-Chance": leicht, lange Beine, Zackengebiss reisst tiefe Wunden.
Palette: Meerblau (Eudimorphodon) mit orangen Flanken und Segel (Staurikosaurus), türkise Flughaut.
"""
from lib import *
from hybrids._q2_tools import autolod, diet, membrane_limb, mod, tail_vane

STAU = mod("Staurikosaurus")

PAL = palette(
    (0.20, 0.40, 0.62),            # g  Meerblau (Eudimorphodon)
    light=(0.96, 0.66, 0.30),      # gl Orange (Staurikosaurus): Muskelflächen, Flanken
    dark=(0.12, 0.64, 0.66),       # gd Türkis: Flughaut, Streifen
    darker=(0.07, 0.18, 0.32),     # gdd Nachtblau: Flecken, Adern
    belly=(0.97, 0.93, 0.80),
    belly_dark=(0.94, 0.52, 0.18), # bd Orange: Lippen, Rautensegel
    mouth=(0.86, 0.36, 0.42),
    eye=(0.35, 0.85, 0.50),
)


def jag_teeth(d):
    """Zackengebiss: dichte Reihen kleiner Zähne, abwechselnd lang/kurz (wie mehrspitzige Eudimorphodon-Zähne)."""
    hk = d.head
    zig = (0.07, 0.15, 0.07, 0.14, 0.06, 0.15, 0.07, 0.13, 0.06, 0.12)
    for side, s in SIDES:
        fang_row(hk, f"zt{side}", 0.3, 1.5, 10, 0.15 * s, -0.01, zig, 0.035, back=6, jitter=0.0)
        fang_row(hk, f"zp{side}", 1.68, 1.92, 2, 0.11 * s, -0.06, (0.16, 0.12), 0.04, back=4, jitter=0.0)
        fang_row(hk, f"zl{side}", 0.42, 1.72, 8, 0.14 * s, 0.0, zig[1:9], 0.033, down=False, jaw=True, back=6,
                 jitter=0.0)


RECIPE = dict(
    id="Eudistaurus", plan="Raptor", base_scale=0.78,
    palette=PAL,
    spine=spine_preset("basal", n_neck=2, n_tail=6, tail_len=4.2, body_len=1.4, back_z=2.2, body_rise=0.22,
                       body_w=0.6, body_h=0.68, tail_base=0.38, tail_end=0.06, tail_lift=0.25, tail_bend=0.8,
                       neck_len=0.62, neck_angle=62, neck_bend=-34, neck_w=0.42, neck_end=0.36, scales_on=()),
    head=C(basal_skull, scale=0.66, snout=0.95, height=1.12, width=1.05, jaw_open=18, tilt=-8, eye_size=1.15,
           teeth=False),
    limbs=[
        C(membrane_limb, joints=("ArmUpper", "ArmLower"), span=2.1, wrist=0.42,
          chords=((0.0, 0.95), (0.42, 0.85), (0.75, 0.55), (1.0, 0.16)),
          sweep=24, sweep_out=26, dihedral=60, dihedral_out=-10, panels=(3, 3), bone=0.1, claws=3, claw_len=1.0,
          roles=dict(bone="g", edge="gdd", membrane="gd", membrane2="gd", vein="gdd", nail="w")),
        C(biped_legs, style="runner", stride=(24, -12), scale=0.92, thick=0.72, shin=1.05, meta=1.1,
          foot="claw", toes=3, dew=False),
    ],
    features=[
        C(spots, kinds=("body", "tail", "neck"), n=10, size=0.14, role="gdd", seed=7, top=True,
          u_from=0.05, u_to=0.95),
    ],
    extras=[jag_teeth, STAU.southern_cross, tail_vane(0.95, 0.9, role="bd"), diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
