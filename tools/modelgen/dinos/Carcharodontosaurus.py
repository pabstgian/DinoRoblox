"""Carcharodontosaurus – "Hai-Zahn-Echse", Archetyp "carcharo" (wie Giganotosaurus). Bauplan BigTheropod.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf carcharo_skull, aber HOCH (height 1.25) und gross: langer Keil-Schädel mit massiven Brauenwülsten,
  rauer Nasenleiste und übergrossen Klingenzähnen.
- Körper spine_preset("carcharo") schwer gemacht: tiefer, breiter Rumpf mit Rückenfirst, kurzer dicker
  gesenkter Hals (Angriffshaltung), kürzerer dicker Schwanz.
- Beine style="pillar" (Säulenbeine, schwerster der Familie), Arme style="grasp3".
Form-Unterschiede zu den Verwandten (Silhouette):
- Giganotosaurus: flacher Kopf, Läuferbeine, langer dünner Schwanz, Nackenzacken-Krone.
- Carcharodontosaurus: hoher Kastenkopf, dicke Säulenbeine, tiefer Rumpf, Doppelreihe stumpfer Knochenhöcker,
  keine Zacken-Krone. Mapusaurus ist schlank und hochbeinig, Acrocanthosaurus hat einen Rückenkamm.
Blutrot mit schwarzen Tigerbändern.
"""
from lib import *

PAL = palette(
    (0.60, 0.20, 0.20),            # g  dunkles Blutrot
    light=(0.78, 0.36, 0.32),
    dark=(0.24, 0.10, 0.11),       # gd schwarze Tigerbänder
    darker=(0.10, 0.05, 0.06),     # gdd Knochenschilde, Hornbasis
    belly=(0.90, 0.82, 0.66),      # b  Knochenbeige (Bauch, Schädel-Rauigkeiten)
    belly_dark=(0.70, 0.60, 0.46),
    mouth=(0.86, 0.36, 0.40),
    eye=(1.0, 0.86, 0.15),
)


def heavy_brows(d):
    """Massive knöcherne Brauenwülste (über dem carcharo-Augenwulst), raue Nasenleiste, Wangenwulst."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"cwulst{side}", (0.56, 0.22, 0.16), (0.42, 0.27 * s, 0.76), "gdd", stretch=False)
        hk.box(f"cwulstt{side}", (0.36, 0.16, 0.08), (0.4, 0.27 * s, 0.87), "bd", stretch=False)
        hk.box(f"ccheek{side}", (0.46, 0.06, 0.16), (0.12, 0.34 * s, 0.14), "gdd", stretch=False)
        for k in range(2):
            hk.box(f"cnarb{side}{k}", (0.16, 0.04, 0.08), (1.05 + 0.35 * k, 0.255 * s, 0.3), "bd", lod=LOD_DETAIL)
    for k, x in enumerate((0.85, 1.2, 1.55)):
        z = 0.81 - 0.58 * (hk.X(x) + 0.15) / (hk.X(2.15) + 0.15)
        hk.box(f"cnasal{k}", (0.26, 0.16, 0.09), (x, 0, z + 0.03), "gdd")


def tiger_bands(d):
    """Breite schwarze Tigerbänder quer über Rücken und Flanken (Schulter bis Schwanz)."""
    for k, (kind, u) in enumerate((("body", 0.2), ("body", 0.55), ("tail", 0.88), ("tail", 0.66), ("tail", 0.44))):
        q = along(d, kind, u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"tband{k}", (0.18, q["w"] + 0.04, q["h"] * 0.72), (0, 0, q["h"] * 0.16), "gd", q["joint"], frame=fr)


def bone_knobs(d):
    """Zwei Reihen stumpfer Knochenhöcker neben dem Rückenfirst vom Nacken bis zur Schwanzwurzel."""
    pts = [("neck", 0.5), ("body", 0.92), ("body", 0.7), ("body", 0.45), ("body", 0.2), ("tail", 0.9)]
    for i, (kind, u) in enumerate(pts):
        q = along(d, kind, u)
        sz = 0.22 if i < 3 else 0.17
        for side, s in SIDES:
            at = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.3, q["h"] / 2 + 0.02)))
            d.spike(f"cknob{i}{side}", sz, sz * 0.9, at, R(q["a"], (-0.2, s * 0.45, 1)), "bd" if i % 2 else "gdd",
                    q["joint"])


RECIPE = dict(
    id="Carcharodontosaurus",
    plan="BigTheropod",
    base_scale=1.12,           # Grösse: nur hier ändern (etwas grösser als der Rex, schwer)
    palette=PAL,
    # schwerer carcharo-Rumpf; n_neck=1 hält die Gelenke wie bisher (nur "Neck")
    spine=spine_preset("carcharo", n_neck=1, neck_len=0.78, neck_angle=16, neck_w=1.04, neck_end=0.94,
                       back_z=2.3, body_len=2.6, body_w=1.3, body_h=1.5, body_arch=0.1, tail_len=4.3,
                       tail_base=0.98, tail_end=0.15, tail_lift=0.3, tail_bend=1.3, stripes_on=("body",)),
    head=C(carcharo_skull, scale=1.2, snout=1.0, height=1.25, width=1.05, tilt=-10, jaw_open=24, tooth_len=1.4),
    limbs=[
        C(arms, style="grasp3", length=0.78, thick=1.2, claw_len=1.2),
        C(biped_legs, style="pillar", stride=(20, -12), foot="claw", toes=3, dew=True, thick=1.05, scale=1.12,
          foot_len=1.12),
    ],
    features=[],
    extras=[heavy_brows, tiger_bands, bone_knobs],
)


def build():
    return assemble(RECIPE)
