"""Suchomimus – "Krokodil-Nachahmer", der hochbeinige Spinosaurier. Archetyp "spino" (wie Spinosaurus).
Bauplan BigTheropod.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf spino_skull mit der längsten Schnauze der Familie (snout 1.3), schmal, leicht gesenkt.
- Körper spine_preset("spino") hochgestellt: Rumpf steigt nach vorne, langer schräger Hals (n_neck=2),
  niedriger, langer Hüftkamm sail(profile="hump") über Hüfte und Schwanzwurzel, mittelhoher Ruderschwanz.
- Beine style="pillar" lang und kräftig (hoch aufgerichtet), Arme style="thumbclaw" lang.
Form-Unterschiede zu den Verwandten (Silhouette):
- Spinosaurus: riesiges Segel über dem Rücken, kurze Stummelbeine.
- Suchomimus: nur ein niedriger Kamm über der HÜFTE, hohe Beine, längste Schnauze, Kopf weit vorne.
  Baryonyx ist klein ohne Kamm, mit Läuferbeinen und riesiger Daumenkralle.
Wüstensand-Gold mit blaugrünen Querstreifen und Kamm.
"""
from lib import *

PAL = palette(
    (0.84, 0.70, 0.40),            # g  Wüstensand-Gold
    light=(0.95, 0.85, 0.58),
    dark=(0.30, 0.52, 0.60),       # gd Blaugrün: Streifen + Kamm
    darker=(0.17, 0.27, 0.33),
    belly=(0.97, 0.93, 0.80),
    mouth=(0.84, 0.44, 0.44),
    eye=(0.90, 0.35, 0.12),
)


def teal_bands(d):
    """Blaugrüne Querstreifen über Schulter, Rumpf und Schwanz."""
    for k, (kind, u) in enumerate((("body", 0.86), ("body", 0.6), ("tail", 0.62), ("tail", 0.44), ("tail", 0.26))):
        q = along(d, kind, u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"tband{k}", (0.12, q["w"] + 0.03, q["h"] * 0.5), (0, 0, q["h"] * 0.24), "gd", q["joint"], frame=fr)


RECIPE = dict(
    id="Suchomimus",
    plan="BigTheropod",
    base_scale=1.1,            # Grösse: etwas grösser als der Rex, aber schlank
    palette=PAL,
    # hochgestellter spino-Rumpf; n_neck=2 hält die Gelenke wie bisher (Neck, Neck2)
    spine=spine_preset("spino", n_tail=5, n_neck=2, neck_len=1.35, neck_angle=34, neck_bend=-12, neck_w=0.64,
                       neck_end=0.46, back_z=2.55, hip_x=-1.1, body_len=2.45, body_w=1.0, body_h=1.12,
                       body_rise=0.42, tail_len=4.4, tail_base=0.68, tail_end=0.12, tail_lift=0.35,
                       tail_bend=1.3, tail_flat=1.35, stripes_on=()),
    head=C(spino_skull, scale=0.95, snout=1.3, width=0.9, tilt=-12, jaw_open=14, rosette=0.8, crest=False),
    limbs=[
        C(arms, style="thumbclaw", length=1.35, thick=1.05, claw_len=1.05),
        C(biped_legs, style="pillar", stride=(24, -14), foot="claw", toes=3, dew=True, thick=0.85, scale=1.2,
          meta=1.25),
    ],
    features=[
        # niedriger langer Hüftkamm (Hautsegel) über Hüfte und Schwanzwurzel
        C(sail, kinds=("tail", "body"), u_from=0.36, u_to=0.82, height=0.78, n=7, profile="hump", thickness=0.1,
          role="gd", role2="gl", spine_role="gdd", edge_role="gdd"),
    ],
    extras=[teal_bands],
)


def build():
    return assemble(RECIPE)
