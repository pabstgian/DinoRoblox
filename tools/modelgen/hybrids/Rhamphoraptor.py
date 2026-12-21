"""Rhamphoraptor = Rhamphorhynchus + Utahraptor (Stärke: hohe Ausweichchance). Bauplan Raptor.

Konzept: Umhang-Raptor. Ein massiger Utahraptor, dessen lange Arme zu Flughaut-Flügeln geworden sind: halb
geöffnet hängen sie wie ein Fledermaus-Umhang seitlich am Körper herab (zum Ausweichen schlägt er sie auf und
springt zur Seite). Vorne sitzt statt des Raptor-Schädels ein langer gelber Zackenschnabel.
Eltern-Merkmale:
  Utahraptor      – massiger Rumpf mit Fassbauch, dicke Schwanzwurzel, Sichelkrallen-Beine (style="raptor"),
                    struppige orange Halsmähne + Firstreihe, Augenwülste, dunkle Flecken, Krallenhand am Flügelbug.
  Rhamphorhynchus – langer schmaler Schnabel mit nach vorne stehenden Nadelzähnen, Flughaut (lederbraun mit
                    Adern), langer dünner Schwanz mit grossem goldenem Rautensegel an der Spitze.
Hybrid-Eigenheit: halb gespreizte, nach unten hängende Flughaut-Arme (Umhang-Silhouette von vorne und oben),
Zackenkamm auf dem Schnabelfirst, Rautensegel an einem Raptor-Schwanz.
Stärke "hohe Ausweichchance": Flughaut-Umhang zum seitlichen Wegspringen/Gleiten.
Palette: Moosbraun (Rhamphorhynchus-Grün + Utah-Braun), orange Mähne/Streifen, lederbraune Flughaut, goldgelber
Schnabel und Schwanzsegel.
"""
from lib import *
from lib.core import mvec
from hybrids._q2_tools import autolod, membrane_limb, tail_vane

PAL = palette(
    (0.40, 0.36, 0.20),            # g  Moosbraun
    light=(0.72, 0.58, 0.34),      # gl Lederbraun (Rhamphorhynchus-Flughaut), Muskelflächen
    dark=(0.86, 0.46, 0.10),       # gd Utah-Orange: Mähne, Streifen
    darker=(0.18, 0.12, 0.08),     # gdd Flecken, Adern, Kanten
    belly=(0.93, 0.88, 0.70),
    belly_dark=(0.95, 0.76, 0.18), # bd Goldgelb: Schnabel + Schwanzsegel
    mouth=(0.80, 0.36, 0.38),
    eye=(0.98, 0.40, 0.10),
)


def saw_beak(d):
    """Zackenschnabel: nach vorne stehende Fangzähne an der Schnabelspitze (oben + unten), Zackenkamm auf dem
    Schnabelfirst, Utah-Augenwülste und Wangenfedern."""
    hk = d.head
    sc = hk.scale
    for side, s in SIDES:
        for k, (x, ln) in enumerate(((1.95, 0.26), (1.7, 0.22))):
            d.spike(f"pfang{side}{k}", 0.05 * sc, ln * sc, hk.p((x, 0.08 * s, 0.0)), hk.dir((0.9, s * 0.15, -0.55)),
                    "w", hk.joint)
        d.spike(f"plfang{side}", 0.05 * sc, 0.2 * sc, hk.p((1.9, 0.07 * s, -0.02), jaw=True),
                mvec(hk.R(jaw=True), (0.9, s * 0.15, 0.5)), "w", hk.jaw_joint)
        hk.box(f"ubrow{side}", (0.36, 0.1, 0.1), (0.24, 0.2 * s, 0.48), "gdd", stretch=False)
        p0 = hk.p((-0.02, 0.24 * s, 0.3), stretch=False)
        for k in range(2):
            p1 = vadd(p0, hk.dir(((-0.5 + 0.1 * k) * sc, s * 0.2 * sc, (-0.05 - 0.14 * k) * sc)))
            d.beam(f"cfth{side}{k}", vadd(p0, hk.dir((0, 0, -0.08 * k * sc))), p1, 0.03 * sc, 0.16 * sc,
                   "gd" if k == 0 else "gl", hk.joint, up=hk.dir((0, 0, 1)))
    for k, x in enumerate((0.75, 1.05, 1.35)):
        hk.pyramid(f"bsaw{k}", (0.12, 0.08, 0.14 - 0.02 * k), (x, 0, 0.36 - 0.06 * k), "gdd",
                   lod=LOD_CORE if k == 1 else LOD_DETAIL)


RECIPE = dict(
    id="Rhamphoraptor", plan="Raptor", base_scale=1.1,
    palette=PAL,
    spine=spine_preset("raptor", n_tail=5, tail_len=3.9, body_len=2.0, back_z=2.0, body_rise=0.12,
                       body_w=1.05, body_h=1.1, tail_base=0.66, tail_end=0.07, tail_lift=0.25, tail_bend=1.0,
                       tail_flat=0.9, neck_len=0.75, neck_w=0.66, neck_end=0.52, neck_angle=46, neck_bend=-26,
                       profile="round", belly_drop=0.3, profile_on=("body",)),
    head=C(pterosaur_head, scale=0.8, beak_len=1.05, width=1.2, height=1.15, tilt=-4, jaw_open=16, crest="none",
           teeth=True, eye_size=0.95),
    limbs=[
        C(membrane_limb, joints=("ArmUpper", "ArmLower"), span=3.1, wrist=0.4,
          chords=((0.0, 1.4), (0.4, 1.15), (0.75, 0.75), (1.0, 0.24)),
          sweep=22, sweep_out=34, dihedral=-10, dihedral_out=-26, panels=(3, 4), bone=0.13, claws=3, claw_len=1.4,
          roles=dict(bone="g", edge="gdd", membrane="gl", membrane2="g", vein="gdd", nail="w")),
        C(biped_legs, style="raptor", stride=(18, -12), scale=0.86, thick=1.25, foot="claw", toes=3),
    ],
    features=[
        C(feather_coat, regions=("neck",), n_neck=3, rows=(55.0,), length=0.6, width=0.48, lift=26.0,
          role="gd", role2="gdd"),
        C(feather_coat, regions=("body",), n=3, rows=(), ridge=True, length=0.48, width=0.48, lift=22.0,
          u_from=0.55, u_to=0.95, role="gd", role2="gdd", detail_every=0),
        C(spots, kinds=("body", "tail"), n=7, size=0.16, role="gdd", seed=3, top=False, lod=LOD_DETAIL),
    ],
    extras=[saw_beak, tail_vane(1.35, 1.25, role="bd", prof=(0.3, 0.7, 1.0, 0.9, 0.6, 0.3)), autolod(158)],
)


def build():
    return assemble(RECIPE)
