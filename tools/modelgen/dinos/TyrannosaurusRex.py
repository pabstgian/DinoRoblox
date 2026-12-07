"""Tyrannosaurus rex – Archetyp "tyrant" (Referenz für Tyrannosaurier: Tarbosaurus, Daspletosaurus,
Albertosaurus, Gorgosaurus, Yutyrannus). Bauplan BigTheropod.

Aufbau (docs/modelle.md, Abschnitt 14 "Archetypen für Fleischfresser"):
- Kopf tyrant_skull: tiefer, hinten sehr breiter Kasten mit Wangenflügeln, Augen nach vorn gerichtet,
  Keil-Stirn fällt zur kurzen hohen Schnauze ab, Postorbital-Buckel, dicke Bananen-Zähne, tiefer Unterkiefer.
- Körper spine_preset("tyrant"): tiefer Fass-Rumpf mit gerundetem Bauch (profile="round"), kurzer dicker
  S-Hals, dicke Schwanzwurzel.
- Beine style="pillar" (dick, kurzer Mittelfuss, Keil-Muskel am Oberschenkel), Winzig-Ärmchen mit 2 Fingern.
Hybride bauen weiter auf der alten Fassung (dinos/_v1/TyrannosaurusRex.py) auf: HYBRID_RECIPE, rex_details.
"""
from lib import *

V1 = load_frozen("TyrannosaurusRex")
HYBRID_RECIPE = V1.RECIPE          # load_recipe("TyrannosaurusRex") liefert diese Fassung (Hybride bleiben gleich)
rex_details = V1.rex_details       # von Hybriden benutzt (REX.rex_details)


def tyrant_body(d):
    """Nackenwülste am S-Hals, Brustpaket, Schwanzwurzel-Muskel, helles Flankenband, Oberschenkel-Streifen."""
    q = along(d, "neck", 0.3)
    fr = Frame(q["pos"], pitch(q["a"]))
    for side, s in SIDES:
        d.box(f"neckm{side}", (0.55, 0.07, q["h"] * 0.5), (0, s * (q["w"] / 2 + 0.02), q["h"] * 0.1), "gl",
              q["joint"], frame=fr)
    q = along(d, "body", 0.86)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("chest", (0.62, q["w"] * 0.7, 0.18), (0.08, 0, -q["h"] / 2 - 0.2), "b", "Body", frame=fr)
    q = along(d, "tail", 0.88)
    fr = Frame(q["pos"], pitch(q["a"]))
    for side, s in SIDES:
        d.box(f"caudo{side}", (0.75, 0.05, q["h"] * 0.42), (0, s * (q["w"] / 2 + 0.015), -q["h"] * 0.08), "gl",
              q["joint"], frame=fr)
        for k, (kind, u, ln) in enumerate((("body", 0.45, 1.9), ("tail", 0.8, 1.3))):
            q2 = along(d, kind, u)
            d.box(f"flank{side}{k}", (ln, 0.03, 0.08), (0, s * (q2["w"] / 2 + 0.02), -q2["h"] * 0.14), "gl",
                  q2["joint"], frame=Frame(q2["pos"], pitch(q2["a"])), lod=LOD_DETAIL)
        H, K = d.anchors[f"hip_{side}"], d.anchors[f"knee_{side}"]
        d.beam(f"thighs{side}", vadd(vlerp(H, K, 0.2), (0.12, s * 0.42, 0)), vadd(vlerp(H, K, 0.7), (0.14, s * 0.38, 0)),
               0.05, 0.12, "gd", f"LegUpper{side}", lod=LOD_DETAIL)


RECIPE = dict(
    id="TyrannosaurusRex",
    plan="BigTheropod",
    base_scale=1.0,            # Grösse: nur hier ändern (1.0 = Referenz, ca. 5.5 Studs hoch)
    palette=dict(REX_PALETTE),
    spine=spine_preset("tyrant"),
    head=C(tyrant_skull, scale=1.05, jaw_open=22, tooth_len=1.05),
    limbs=[
        C(arms, style="short", claws=2, thick=1.15, length=0.85),
        C(biped_legs, style="pillar", stride=(22, -12), foot="claw", toes=3, dew=True, foot_len=1.1, scale=1.12),
    ],
    features=[],
    extras=[tyrant_body],
)


def build():
    return assemble(RECIPE)
