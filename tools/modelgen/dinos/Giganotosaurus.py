"""Giganotosaurus – Archetyp "carcharo" (Referenz für Carcharodontosaurier und Allosaurier: Carcharodontosaurus,
Mapusaurus, Acrocanthosaurus, Allosaurus, Sinraptor, Yangchuanosaurus). Bauplan BigTheropod.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf carcharo_skull: lang, niedrig, schmal, im Profil ein Dreieck (ein langer Keil als Oberseite), raue
  Augenwülste, dunkles Schädelfenster, flache Klingenzähne, eckiges Kinn.
- Körper spine_preset("carcharo"): langer waagrechter Rumpf, Rückenfirst aus Keilen (profile="keel"), sehr
  langer hoch getragener Schwanz, langer flacher Hals; grosse Nackenzacken als Krone.
- Arme style="grasp3" (3 lange Krallenfinger), Beine style="runner" (hoch, lange Schiene).
Hybride bauen weiter auf der alten Fassung (dinos/_v1/Giganotosaurus.py) auf: HYBRID_RECIPE, giga_skull.
"""
from lib import *

V1 = load_frozen("Giganotosaurus")
HYBRID_RECIPE = V1.RECIPE          # load_recipe("Giganotosaurus") liefert diese Fassung (Hybride bleiben gleich)
giga_skull = V1.giga_skull         # von Hybriden benutzt (GIGA.giga_skull)

PAL = palette(
    (0.42, 0.49, 0.60),            # g  Schiefer-Stahlblau
    light=(0.60, 0.67, 0.77),
    dark=(0.20, 0.24, 0.32),       # gd dunkle Schieferbänder, Rückenfirst
    darker=(0.09, 0.10, 0.15),     # gdd fast schwarz: Augenwülste, Zacken
    belly=(0.88, 0.86, 0.80),
    mouth=(0.78, 0.30, 0.36),
    eye=(0.98, 0.52, 0.10),        # glühend orange
)


def carcharo_crown(d):
    """Grosse Zacken auf Nacken und Schulter (über dem Rückenfirst) + dunkle Querbänder am Schwanz."""
    for k, (kind, u) in enumerate((("neck", 0.2), ("neck", 0.7), ("body", 0.92), ("body", 0.6))):
        q = along(d, kind, u)
        top = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 + 0.1)))
        d.spike(f"crown{k}", 0.16, 0.42 - 0.05 * k, top, R(q["a"], (-0.5, 0, 1)), "gdd", q["joint"])
    for k, u in enumerate((0.3, 0.55, 0.78)):
        q = along(d, "tail", u)
        d.box(f"tband{k}", (0.16, q["w"] + 0.03, q["h"] * 0.8), (0, 0, 0.05), "gd", q["joint"],
              frame=Frame(q["pos"], pitch(q["a"])))


RECIPE = dict(
    id="Giganotosaurus",
    plan="BigTheropod",
    base_scale=1.15,           # Grösse: nur hier ändern (grösser als der Rex)
    palette=PAL,
    spine=spine_preset("carcharo"),
    head=C(carcharo_skull, scale=1.12, snout=1.1, tilt=-3, jaw_open=22, tooth_len=1.1),
    limbs=[
        C(arms, style="grasp3", length=0.85, thick=1.05, claw_len=1.2),
        C(biped_legs, style="runner", stride=(24, -14), foot="claw", toes=3, dew=True, thick=1.3, scale=1.08),
    ],
    features=[],
    extras=[carcharo_crown],
)


def build():
    return assemble(RECIPE)
