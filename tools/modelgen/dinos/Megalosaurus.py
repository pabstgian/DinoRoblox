"""Megalosaurus – Archetyp "megalo" (Referenz Torvosaurus). Der erste benannte Dinosaurier, hier als
Nacht-Lauerjäger. Bauplan Raptor (Animations-Set bleibt).

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf megalo_skull mit schwächerer Überhang-Spitze (overhang 0.6), länger und flacher als beim Torvosaurus,
  grosse Nachtaugen mit dunklen Augenringen und Brauenwulst.
- Körper spine_preset("megalo"), aber ohne Buckel: durchgehender Rückenfirst (profile="keel") vom Hals bis zur
  Schwanzspitze, waagrechte Rückenlinie, längerer zweigliedriger Hals, langer leicht erhobener Schwanz,
  schlankerer Rumpf; kurze Reihe dunkler Nackenborsten.
- Arme style="thumbclaw", länger als beim Torvosaurus. Beine style="runner" (leichter, länger).
Form-Unterschiede zu Torvosaurus (schwarze Seitensilhouette):
- Torvosaurus: Buckel über der Hüfte, Rumpf fällt nach vorne ab, kurzer dicker Hals, hoher Hammerkopf,
  Doppelreihe Schuppenplatten, Säulenbeine – Megalosaurus: gerade Firstlinie ohne Buckel, Hals und Kopf
  gestreckt nach vorne, niedrigerer Kopf, längere dünnere Beine, keine Platten.
Dunkles Nachtgrau mit hellen Querbändern, gelbgrüne Augen.
"""
from lib import *

PAL = palette(
    (0.36, 0.38, 0.42),            # g  Nachtgrau
    light=(0.62, 0.64, 0.66),      # gl helle Querbänder
    dark=(0.20, 0.21, 0.25),       # gd Rückenfirst
    darker=(0.10, 0.10, 0.13),     # gdd Borsten, Augenringe
    belly=(0.84, 0.82, 0.74),
    mouth=(0.78, 0.36, 0.40),
    eye=(0.80, 0.96, 0.30),        # leuchtend gelbgrüne Nachtaugen
)


def night_eyes(d):
    """Dunkle Augenringe + Brauenwulst über den grossen Augen."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"ering{side}", (0.52, 0.03, 0.4), (0.52, 0.385 * s, 0.38), "gdd", stretch=False)
        hk.box(f"ebrow{side}", (0.48, 0.16, 0.1), (0.5, 0.34 * s, 0.66), "gd", stretch=False)


def nape_quills(d):
    """Kurze Reihe dunkler, nach hinten gelegter Borsten über Nacken und Schultern (ragen über den First)."""
    for i, (u, L) in enumerate(((0.9, 0.5), (0.8, 0.64), (0.7, 0.6), (0.6, 0.46))):
        q = along(d, ("body", "neck"), u)
        at = vadd(q["pos"], R(q["a"], (0, 0, q["h"] * 0.62)))
        d.spike(f"quill{i}", (0.26, 0.12), L, at, R(q["a"], (-1.0, 0, 0.8)), "gdd", q["joint"])


def light_bands(d):
    """Helle Querbänder auf Rumpf und Schwanz (Nachtmuster)."""
    for k, (kind, u) in enumerate((("body", 0.3), ("body", 0.7), ("tail", 0.85), ("tail", 0.62), ("tail", 0.4),
                                   ("tail", 0.2))):
        q = along(d, kind, u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"lband{k}", (0.12, q["w"] + 0.035, q["h"] * 0.6), (0, 0, q["h"] * 0.18), "gl", q["joint"], frame=fr,
              lod=LOD_CORE if k < 4 else LOD_DETAIL)


RECIPE = dict(
    id="Megalosaurus", plan="Raptor",
    base_scale=1.0,            # Grösse: nur hier ändern (schlanker als Torvosaurus, ähnlich lang)
    palette=PAL,
    spine=spine_preset("megalo", profile="keel", keel_h=0.3, n_neck=2, neck_len=1.05, neck_angle=14,
                       neck_bend=-10, neck_w=0.86, neck_end=0.72, back_z=2.4, body_rise=0.04, body_arch=0.0,
                       body_len=2.45, body_w=1.08, body_h=1.2, tail_len=4.7, tail_base=0.8, tail_end=0.1,
                       tail_lift=0.5, tail_bend=1.3, stripes_on=("tail", "body"), stripe_pos=(-0.25,)),
    head=C(megalo_skull, scale=0.98, snout=1.22, height=0.76, tilt=-10, jaw_open=18, overhang=0.6, eye_size=1.3,
           tooth_len=1.05),
    limbs=[
        C(arms, style="thumbclaw", length=1.0, thick=1.3, claw_len=0.9),
        C(biped_legs, style="runner", stride=(22, -12), foot="claw", toes=3, dew=True, thick=1.2, scale=1.08,
          foot_len=1.05),
    ],
    features=[],
    extras=[night_eyes, nape_quills, light_bands],
)


def build():
    return assemble(RECIPE)
