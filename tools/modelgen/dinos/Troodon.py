"""Troodon – Archetyp "raptor" in der Troodontiden-Form (raptor_skull(troodont=True)). Bauplan Raptor.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf raptor_skull(troodont=True): kurze, schmale Schnauze, Riesenaugen, gewölbter Hirnschädel; dazu ein
  heller Eulen-Gesichtsschleier um die Augen (extras owl_disc).
- Körper spine_preset("raptor") hoch gestellt: langer, fast senkrechter S-Hals (n_neck=3), kurzer schmaler
  Rumpf, Schwanz schräg aufwärts mit grossem Fächer.
- Dichtes Federkleid (feather_coat an Rumpf, Hals, Oberschenkel) + Halskrause, Arme style="wingarm",
  Beine style="runner" (Stelzenbeine mit sehr langem Mittelfuss).
Form-Unterschiede zu den Verwandten (Silhouette):
- Velociraptor: langer Steilhals und kleiner Rundkopf statt S-Hals mit flachem Langkopf, viel längere
  Beine (höchster der Familie), Halskrause.
- Deinonychus/Utahraptor: zierlich, kein Kastenkopf, Stelzenbein statt kräftigem Raptorbein.
- Microraptor: keine Flügel, steht hoch.
Schieferblau mit hellem Gesicht und gelben Augen. Hybride (Troodactyl) bauen auf HYBRID_RECIPE (alte Fassung).
"""
from lib import *

PAL = palette(
    (0.40, 0.46, 0.60),
    light=(0.62, 0.70, 0.82),
    dark=(0.22, 0.26, 0.38),
    darker=(0.12, 0.14, 0.22),
    belly=(0.92, 0.93, 0.95),
    mouth=(0.80, 0.42, 0.50),
    eye=(1.0, 0.92, 0.20),
)


# ---------------------------------------------------------------- alte Fassung (eingefroren, für Hybride)
def big_brain(d):
    """(alt) Gewölbter, grosser Hirnschädel hinter den riesigen Augen + heller Gesichtsschleier."""
    hk = d.head
    hk.box("dome", (0.72, 0.82, 0.36), (0.24, 0, 0.7), "g", stretch=False)
    hk.box("dometop", (0.5, 0.56, 0.06), (0.22, 0, 0.9), "gd", stretch=False)
    for sd, s in SIDES:
        hk.box(f"disc{sd}", (1.1, 0.02, 0.85), (0.48, 0.43 * s, 0.42), "b", stretch=False)


HYBRID_RECIPE = dict(
    id="Troodon", plan="Raptor",
    base_scale=0.85,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=3, tail_len=3.0, body_len=1.45, neck_len=1.35, hip_x=-0.55,
                        back_z=2.2, body_rise=0.38, body_curve=1.0, body_w=0.62, body_h=0.7, tail_base=0.4,
                        tail_end=0.08, tail_lift=0.35, tail_bend=0.8, neck_angle=84, neck_bend=-32, neck_w=0.36,
                        neck_end=0.3),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.9, stripes_on=("tail",), scales_on=(),
    ),
    head=C(theropod_head, scale=0.56, snout=1.4, height=0.82, width=0.8, jaw_open=12, brow_horns=None, bumps=0,
           eye_size=2.35, tooth_len=0.55, nose_ridge=False),
    limbs=[
        C(arms, style="long", length=1.1, thick=0.7, claws=3, claw_len=1.0, upper_a=-35, lower_a=-55, hand_a=-30),
        C(biped_legs, stride=(18, -10), scale=0.9, thick=0.58, meta=1.75, shin=1.25, foot="claw", toes=3,
          sickle=True, dew=False),
    ],
    features=[
        C(feathers, region="arms", n=4, length=0.6, width=0.18, role="gl", role2="gd"),
        C(feathers, region="tail", u_from=0.0, u_to=0.55, n=4, length=0.75, width=0.17, spread=32, lift=6),
        C(feathers, region="body", u_from=0.15, u_to=0.95, n=3, length=0.5, width=0.16, spread=14, lift=-22,
          role="gl", role2="gd"),
        C(feathers, region="neck", u_from=0.0, u_to=1.0, n=3, length=0.3, width=0.12, sides=True, top=True,
          spread=60, lift=-20),
        C(feather_crest, n=3, length=0.45, width=0.1, lift=35),
    ],
    extras=[big_brain],
)


# ---------------------------------------------------------------- neue Fassung
def owl_disc(d):
    """Heller Gesichtsschleier um die Riesenaugen (Nachtjäger) mit dunklem Rand oben."""
    hk = d.head
    for sd, s in SIDES:
        hk.box(f"disc{sd}", (0.62, 0.02, 0.5), (0.3, 0.312 * s, 0.33), "b", stretch=False)
        hk.box(f"discr{sd}", (0.66, 0.03, 0.05), (0.3, 0.318 * s, 0.6), "gdd", stretch=False, lod=LOD_DETAIL)


def tail_fan(d):
    """Grosser Schwanzfächer: drei Seitenpaare, zur Spitze länger, und eine Endfeder."""
    for k, u in enumerate((0.05, 0.2, 0.36)):
        q = along(d, "tail", u)
        for sd, s in SIDES:
            base = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.4, 0)))
            ln = 0.72 - 0.12 * k
            d.beam(f"tfan{sd}{k}", base, vadd(base, R(q["a"], (-ln * 0.7, s * ln * 0.6, 0.05))), 0.17, 0.035,
                   "gl" if k % 2 == 0 else "gd", q["joint"], lod=LOD_CORE if k < 2 else LOD_DETAIL)
    q = along(d, "tail", 0.0)
    tip = d.anchors["tail_tip"]
    d.beam("tfanend", tip, vadd(tip, R(q["a"], (-0.6, 0, 0.03))), 0.22, 0.035, "gd", d.spine.last_tail_joint)


def neck_ruff(d):
    """Halskrause: abstehende Federplatten am Halsansatz (in der Seitenansicht ein Kragen)."""
    q = along(d, "neck", 0.12)
    for k, (dz, out) in enumerate(((-0.3, 0.5), (0.1, 0.45))):
        for sd, s in SIDES:
            base = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.45, q["h"] * 0.15)))
            d.beam(f"ruff{k}{sd}", base, vadd(base, R(q["a"], (-0.7, s * out, dz))), 0.2, 0.035,
                   "gl" if k % 2 == 0 else "gd", q["joint"])
    base = vadd(q["pos"], R(q["a"], (0, 0, q["h"] * 0.5)))
    d.beam("rufftop", base, vadd(base, R(q["a"], (-0.7, 0, 0.4))), 0.04, 0.2, "gd", q["joint"])


RECIPE = dict(
    id="Troodon", plan="Raptor",
    base_scale=0.85,
    palette=PAL,
    # hoch gestellt: langer Steilhals, schmaler kurzer Rumpf, Schwanz schräg aufwärts
    spine=spine_preset("raptor", n_tail=5, n_neck=3, tail_len=3.3, body_len=1.45, hip_x=-0.55, back_z=2.35,
                       body_rise=0.34, body_w=0.6, body_h=0.68, tail_base=0.38, tail_end=0.08, tail_lift=0.55,
                       neck_len=1.4, neck_angle=80, neck_bend=-30, neck_w=0.36, neck_end=0.28,
                       stripes_on=("tail",)),
    head=C(raptor_skull, troodont=True, scale=0.62, snout=1.0, eye_size=1.15, jaw_open=12, tilt=-6,
           tooth_len=0.8),
    limbs=[
        C(arms, style="wingarm", length=1.05, thick=0.7, feathers=5, roles=dict(feather="gl", feather2="gd")),
        # Stelzenbeine: runner + sehr langer Mittelfuss
        C(biped_legs, style="runner", stride=(18, -10), scale=0.9, thick=0.72, meta=1.15, foot="claw", toes=3,
          dew=False, sickle=True),
    ],
    features=[
        C(feather_coat, regions=("body", "neck", "thigh"), n=3, n_neck=2, n_thigh=2, rows=(62.0,),
          length=0.36, width=0.4),
        C(feather_crest, n=3, length=0.45, width=0.1, lift=35),
    ],
    extras=[owl_disc, tail_fan, neck_ruff],
)


def build():
    return assemble(RECIPE)
