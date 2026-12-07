"""Deinonychus – Archetyp "raptor" (wie Velociraptor). Bauplan Raptor.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf raptor_skull ohne Wangenfedern, aber kurz und HOCH (snout 0.9, height 1.3) mit schweren Brauenwülsten
  und Nasenleiste: wuchtiger Kastenkopf statt der langen flachen Velociraptor-Schnauze.
- Körper spine_preset("raptor") grösser und kräftiger, mit Rückenfirst (profile="keel"), Schwanz als steifer
  Stab schräg nach OBEN getragen, am Ende ein grosser senkrechter Federfächer.
- Arme style="wingarm" (Federn nur an Armen und Schwanz), Beine style="raptor" (Sichelkralle).
Form-Unterschiede zu den Verwandten (Silhouette):
- Velociraptor: kein Federkleid am Rumpf (glatter First statt Schindeln), hoher Kastenkopf, Schwanz steil
  aufgestellt mit Endfächer statt waagrechtem Stab mit Seitenfahnen, kein Federschopf; grösser.
- Utahraptor: schlanker Rumpf ohne Fassbauch und ohne Halsmähne, dünnere Beine, Schwanz hoch statt tief.
- Troodon: kurzer kräftiger Hals statt langem Steilhals, Raptorbein statt Stelzenbein.
Rostrot mit schwarzblauen Querstreifen. Hybride (Archaeonychus) bauen auf HYBRID_RECIPE (alte Fassung) auf.
"""
from lib import *

PAL = palette(
    (0.84, 0.38, 0.14),
    light=(0.95, 0.60, 0.28),
    dark=(0.20, 0.17, 0.26),
    darker=(0.09, 0.08, 0.13),
    belly=(0.97, 0.88, 0.70),
    mouth=(0.84, 0.36, 0.40),
    eye=(1.0, 0.82, 0.10),
)

# ---------------------------------------------------------------- alte Fassung (eingefroren, für Hybride)
HYBRID_RECIPE = dict(
    id="Deinonychus", plan="Raptor", base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.3, body_len=1.8, neck_len=0.8, hip_x=-0.6,
                        back_z=2.0, body_rise=0.25, body_curve=1.0, body_w=0.82, body_h=0.88, tail_base=0.56,
                        tail_end=0.1, tail_lift=0.25, tail_bend=0.6, neck_angle=55, neck_bend=-28, neck_w=0.5,
                        neck_end=0.42),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.9, scale_shape="pyramid",
    ),
    head=C(theropod_head, scale=0.64, snout=1.2, height=1.0, width=0.95, jaw_open=18, brow_horns=True, bumps=2,
           tooth_len=1.1),
    limbs=[
        C(arms, style="long", length=1.25, thick=0.9, claws=3, claw_len=1.3, upper_a=-35, lower_a=-55, hand_a=-30),
        C(biped_legs, stride=(20, -12), scale=0.78, thick=0.85, meta=1.3, foot="claw", toes=3, sickle=True,
          dew=False),
    ],
    features=[
        C(feathers, region="arms", n=4, length=0.6, width=0.22, role="gl", role2="gd"),
        C(feathers, region="tail", u_from=0.0, u_to=0.4, n=3, length=0.75, width=0.2, spread=40, lift=8),
        C(feathers, region="neck", u_from=0.0, u_to=1.0, n=2, length=0.32, width=0.13, sides=False, top=True),
        C(feather_crest, n=3, length=0.35, width=0.1),
    ],
)


# ---------------------------------------------------------------- neue Fassung
def heavy_brow(d):
    """Schwere Brauenwülste (Keil nach vorne) und Nasenleiste: macht den Kastenkopf in der Seitenansicht höher."""
    hk = d.head
    for sd, s in SIDES:
        hk.box(f"brow{sd}", (0.36, 0.12, 0.12), (0.36, 0.25 * s, 0.56), "gd", shape="wedge", stretch=False)
        hk.box(f"cheekb{sd}", (0.34, 0.04, 0.14), (0.0, 0.31 * s, 0.06), "gdd", stretch=False, lod=LOD_DETAIL)
    hk.box("nasal", (0.8, 0.22, 0.16), (1.02, 0, 0.25), "g")
    hk.box("nasalb", (0.6, 0.12, 0.04), (1.0, 0, 0.34), "gd", lod=LOD_DETAIL)


def tail_plume(d):
    """Grosser senkrechter Federfächer am Schwanzende (oben + unten gespreizt) und zwei Seitenpaare davor."""
    q = along(d, "tail", 0.0)
    j = d.spine.last_tail_joint
    tip = d.anchors["tail_tip"]
    for k, (ang, ln) in enumerate(((55, 0.55), (28, 0.75), (0, 0.85), (-28, 0.7), (-52, 0.5))):
        a = q["a"] + ang
        end = vadd(tip, R(a, (-ln, 0, 0)))
        base = vadd(tip, R(q["a"], (0.25, 0, 0)))
        d.beam(f"plume{k}", base, end, 0.04, 0.2, "gl" if k % 2 == 0 else "gd", j,
               lod=LOD_CORE if k in (0, 2, 4) else LOD_DETAIL)
    for k, u in enumerate((0.16, 0.3)):
        q2 = along(d, "tail", u)
        for sd, s in SIDES:
            base = vadd(q2["pos"], R(q2["a"], (0, s * q2["w"] * 0.4, 0.02)))
            ln = 0.55 - 0.1 * k
            d.beam(f"tvane{sd}{k}", base, vadd(base, R(q2["a"], (-ln * 0.8, s * ln * 0.5, 0.06))), 0.16, 0.035,
                   "gd" if k == 0 else "gl", q2["joint"])


def back_bands(d):
    """Breite schwarzblaue Querbänder über Hals und Schultern (setzt die Rumpfstreifen nach vorne fort)."""
    for k, u in enumerate((0.25, 0.75)):
        q = along(d, "neck", u)
        d.box(f"nband{k}", (0.1, q["w"] + 0.03, q["h"] * 0.6), (0, 0, q["h"] * 0.2), "gd", q["joint"],
              frame=Frame(q["pos"], pitch(q["a"])))


RECIPE = dict(
    id="Deinonychus", plan="Raptor", base_scale=1.0,
    palette=PAL,
    # kräftiger als Velociraptor, Rückenfirst, Schwanz steil nach oben getragen
    spine=spine_preset("raptor", n_tail=5, tail_len=3.6, body_len=1.85, back_z=2.05, body_w=0.84, body_h=0.92,
                       tail_base=0.52, tail_end=0.12, tail_lift=1.25, tail_bend=1.0, neck_len=0.8, neck_w=0.52,
                       neck_end=0.44, neck_angle=58, neck_bend=-30, profile="keel", keel_h=0.2,
                       profile_on=("tail", "body")),
    # kurzer, hoher Kastenkopf mit Brauenwülsten (statt langer flacher Schnauze)
    head=C(raptor_skull, scale=0.68, snout=0.9, height=1.3, width=1.05, jaw_open=18, tilt=-2, tooth_len=1.25),
    limbs=[
        C(arms, style="wingarm", length=1.25, thick=0.95, feathers=5, claw_len=1.3),
        C(biped_legs, style="raptor", stride=(20, -12), scale=0.86, thick=0.95, foot="claw", toes=3),
    ],
    features=[],
    extras=[heavy_brow, tail_plume, back_bands],
)


def build():
    return assemble(RECIPE)
