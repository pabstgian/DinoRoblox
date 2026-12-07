"""Staurikosaurus – Archetyp "basal" (wie Coelophysis), kleiner Trias-Jäger. Bauplan Raptor.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf basal_skull relativ GROSS und hoch (kurze Schnauze 0.95, height 1.1) auf kurzem Hals, hoch getragen.
- Körper spine_preset("basal") mit KURZEM, steilem Hals (n_neck=2), kurzem schmalem Rumpf und langem,
  dünnem, waagrechtem Peitschenschwanz.
- Arme style="grasp3" kurz, Beine style="runner" sehr lang (langer Mittelfuss): steht hochbeinig.
- Flecken (spots) und das "Kreuz des Südens" (Namensgeber) als vier helle Sternzacken auf dem Rücken.
Form-Unterschiede zu den Verwandten (Silhouette):
- Coelophysis: kurzer steiler Hals statt langem S-Hals, grosser Kopf auf kurzem Hals, längere Beine im
  Verhältnis, Sternzacken auf dem Rücken.
- Herrerasaurus: klein und zierlich, Kopf hoch statt tief, Schwanz waagrecht statt aufgestellt, kurze Arme.
Orange mit dunklen Flecken. Keine Hybride hängen am Staurikosaurus.
"""
from lib import *

PAL = palette(
    (0.92, 0.56, 0.20),
    light=(0.98, 0.74, 0.40),
    dark=(0.62, 0.30, 0.10),
    darker=(0.36, 0.16, 0.06),
    belly=(0.98, 0.92, 0.76),
    mouth=(0.88, 0.40, 0.42),
    eye=(0.30, 0.78, 0.55),
)


def southern_cross(d):
    """Kreuz des Südens: vier helle Sterne als kleine Zacken auf Rumpf und Schulter (in der Seitenansicht
    eine Reihe heller Spitzen), je mit flachem Vierzack."""
    stars = ((0.85, 0.0, 0.3), (0.2, 0.0, 0.26), (0.52, 0.42, 0.22), (0.52, -0.42, 0.22))
    for i, (u, y, sz) in enumerate(stars):
        q = along(d, ("body",), u)
        base = vadd(q["pos"], R(q["a"], (0.0, y * q["w"], q["h"] / 2 + 0.03)))
        for k, ang in enumerate((45, -45)):
            d.box(f"star{i}{k}", (sz, 0.05, 0.035), base, "b", q["joint"], rot=rot(pitch(q["a"]), yaw(ang)),
                  lod=LOD_CORE if k == 0 else LOD_DETAIL)
        d.spike(f"starp{i}", sz * 0.4, sz * 1.3, base, R(q["a"], (0, y * 0.6, 1)), "b", q["joint"])


RECIPE = dict(
    id="Staurikosaurus", plan="Raptor", base_scale=0.8,
    palette=PAL,
    # kurzer steiler Hals, kurzer Rumpf, langer waagrechter Peitschenschwanz
    spine=spine_preset("basal", n_neck=2, tail_len=4.8, body_len=1.4, back_z=2.15, body_rise=0.22,
                       body_w=0.58, body_h=0.66, tail_base=0.38, tail_end=0.05, tail_lift=0.2, tail_bend=0.8,
                       neck_len=0.62, neck_angle=62, neck_bend=-34, neck_w=0.42, neck_end=0.36),
    # grosser, hoher Kopf mit kürzerer Schnauze
    head=C(basal_skull, scale=0.64, snout=0.95, height=1.12, width=1.05, jaw_open=14, tilt=-8, eye_size=1.15),
    limbs=[
        C(arms, style="grasp3", length=0.7, thick=0.6, claw_len=1.0),
        # sehr lange Läuferbeine
        C(biped_legs, style="runner", stride=(24, -12), scale=0.92, thick=0.7, shin=1.05, meta=1.1,
          foot="claw", toes=3, dew=False),
    ],
    features=[
        C(spots, kinds=("body", "tail", "neck"), n=14, size=0.14, role="gdd", seed=7, top=True,
          u_from=0.05, u_to=0.95),
    ],
    extras=[southern_cross],
)


def build():
    return assemble(RECIPE)
