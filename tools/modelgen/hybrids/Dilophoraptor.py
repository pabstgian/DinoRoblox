"""Dilophoraptor = Dilophosaurus + Velociraptor ("Schirm-Giftjäger"). Bauplan Raptor.

Konzept: schlanker Raptor in Drohhaltung: Hals steil aufgerichtet, um den Hals ein voll aufgespannter, runder
Hautschirm mit Augenflecken, der Schwanz ist hoch über den Rücken gebogen. Auf dem Kopf der hohe Doppelkamm.

Eltern-Merkmale:
- Dilophosaurus: basal_skull mit hohem Doppelkamm (zwei Längskämme), Knick mit Lücke im Oberkiefer,
  Hautkragen am Hals (hier voll aufgespannt), schlanker S-Hals.
- Velociraptor: Sichelkralle (Raptor-Beine mit 2 Bodenzehen), Federflügel-Arme mit Schwungfedern,
  Federfahne am Schwanz.
Hybrid-Eigenheit: runder Gift-Schirm (360-Grad-Fächer statt angelegtem Kragen) mit Augenflecken +
Skorpion-Schwanz, der hoch über den Rücken steht; Giftzähne vorne.
Stärke "Giftangriffe mit hohem Tempo": Warnfarben (Giftgelb/Violett/Rot), lange Giftzähne.
Palette: Giftgelb mit violetten Bändern, roter Schirmrand und rote Augenflecken.
"""
import math

from lib import *

PAL = palette(
    (0.84, 0.76, 0.16),            # g  Giftgelb
    light=(0.98, 0.92, 0.48),
    dark=(0.44, 0.16, 0.54),       # gd Violett: Bänder, Kamm, Schirmrippen
    darker=(0.18, 0.06, 0.24),
    belly=(0.97, 0.95, 0.82),
    belly_dark=(0.82, 0.78, 0.56),
    mouth=(0.88, 0.36, 0.44),
    eye=(0.96, 0.16, 0.14),        # am Auge + rote Schirm-Augenflecken
)


def umbrella(d, n=9, r1=1.05, lean=18.0):
    """Aufgespannter Hautschirm rund um den oberen Hals: Rippen (gd) + Haut (abwechselnd gl/g), roter Rand,
    zwei grosse Augenflecken. Hängt am Kopf-nahen Halsgelenk."""
    from lib.core import mmul
    q = along(d, "neck", 0.86)
    j = q["joint"]
    r0 = q["w"] * 0.45
    span = 230.0
    for i in range(n):
        phi = -span / 2 + span * i / (n - 1)
        fr = Frame(q["pos"], rot(pitch(q["a"]), roll(-phi), pitch(lean)))
        d.box(f"umb{i}", (0.05, 2 * math.pi * r1 * (span / 360) / n * 1.15, r1 - r0), (0, 0, (r0 + r1) / 2),
              "gl" if i % 2 == 0 else "g", j, frame=fr)
        d.box(f"umbr{i}", (0.08, 0.06, r1 - r0 + 0.12), (0.02, 0, (r0 + r1) / 2 + 0.06), "gd", j, frame=fr)
        d.box(f"umbe{i}", (0.09, 2 * math.pi * r1 * (span / 360) / n * 1.15, 0.08), (0.01, 0, r1), "am", j, frame=fr,
              lod=LOD_DETAIL)
    for sd, s in SIDES:
        fr = Frame(q["pos"], rot(pitch(q["a"]), roll(-s * 55), pitch(lean)))
        d.box(f"umbeye{sd}", (0.07, 0.3, 0.3), (0.03, 0, r0 + (r1 - r0) * 0.55), "am", j, frame=fr)
        d.box(f"umbpup{sd}", (0.08, 0.14, 0.14), (0.04, 0, r0 + (r1 - r0) * 0.55), "k", j, frame=fr,
              lod=LOD_DETAIL)
    del mmul


def venom_fangs(d):
    """Lange Giftzähne vorne im Oberkiefer."""
    hk = d.head
    for sd, s in SIDES:
        fang(hk, f"venom{sd}", 1.72, 0.12 * s, -0.06, 0.3, 0.05, back=-8, lod=LOD_CORE)


def tail_fan(d):
    """Velociraptor-Federfahne am Schwanz (hier am hoch gebogenen Skorpion-Schwanz)."""
    for k, u in enumerate((0.1, 0.3)):
        q = along(d, "tail", u)
        for side, s in SIDES:
            base = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.4, 0)))
            ln = 0.55 - 0.1 * k
            d.beam(f"tfan{side}{k}", base, vadd(base, R(q["a"], (-ln * 0.75, s * ln * 0.65, 0.03))), 0.15, 0.035,
                   "gd" if k % 2 == 0 else "gl", q["joint"])
    q = along(d, "tail", 0.0)
    tip = d.anchors["tail_tip"]
    d.beam("tfanend", tip, vadd(tip, R(q["a"], (-0.5, 0, 0.02))), 0.2, 0.035, "gd", d.spine.last_tail_joint)


RECIPE = dict(
    id="Dilophoraptor", plan="Raptor", base_scale=0.9,
    palette=PAL,
    spine=spine_preset("raptor", n_tail=6, n_neck=3, tail_len=3.9, body_len=1.6, body_w=0.66, body_h=0.74,
                       back_z=2.0, body_rise=0.3, tail_base=0.4, tail_end=0.1, tail_lift=2.4, tail_bend=2.2,
                       neck_len=1.35, neck_angle=84, neck_bend=-30, neck_w=0.42, neck_end=0.34,
                       stripes_on=("tail", "body"), scales_on=(), muscles_on=()),
    head=C(basal_skull, scale=0.66, snout=1.05, jaw_open=24, tilt=-4, crest="double", crest_size=2.0,
           crest_role="gd", crest_edge="am"),
    limbs=[
        C(arms, style="wingarm", length=1.05, thick=0.8, feathers=5),
        C(biped_legs, style="raptor", stride=(20, -12), scale=0.86, thick=0.85, foot="claw", toes=3),
    ],
    features=[C(umbrella, n=9, r1=1.1, lean=34.0)],
    extras=[venom_fangs, tail_fan],
)


def build():
    return assemble(RECIPE)
