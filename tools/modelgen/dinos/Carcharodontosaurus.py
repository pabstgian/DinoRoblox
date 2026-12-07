"""Carcharodontosaurus – "Hai-Zahn-Echse": sehr pompös, stark und furchteinflössend. Anders als der lange, flache
Giganotosaurus: riesiger, HOHER Kastenschädel mit massiven knöchernen Brauenwülsten, rauer, narbiger Schnauze
und übergrossen Messerzähnen; kurzer, dicker, gesenkter Hals (Angriffshaltung), Doppelreihe stumpfer
Knochenhöcker auf Nacken und Rücken, tiefer massiger Rumpf, kurzer dicker Schwanz, dicke Säulenbeine,
schwarze Tigerbänder. Bauplan BigTheropod."""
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


def carcha_skull(d):
    """Massive Brauenwülste, narbige Schnauze, Wangen- und Kinnwülste."""
    hk = d.head
    for side, s in SIDES:
        # Massiver knöcherner Brauenwulst (Kastenform, ragt seitlich und nach oben)
        hk.box(f"cwulst{side}", (0.62, 0.24, 0.24), (0.5, 0.36 * s, 0.74), "gdd", stretch=False)
        hk.box(f"cwulstt{side}", (0.42, 0.16, 0.1), (0.46, 0.38 * s, 0.9), "bd", stretch=False)
        hk.pyramid(f"cwulstz{side}", (0.18, 0.16, 0.18), (0.7, 0.38 * s, 0.92), "gdd", stretch=False,
                   rot_=pitch(-25), lod=LOD_DETAIL)
        # Narbige Schnauze: raue Knochenflecken
        for k in range(3):
            hk.box(f"cnarb{side}{k}", (0.16, 0.05, 0.1), (1.0 + 0.3 * k, 0.37 * s, 0.32 - 0.06 * (k % 2)), "bd",
                   lod=LOD_DETAIL)
        # Wangenwulst
        hk.box(f"ccheek{side}", (0.42, 0.08, 0.16), (0.2, 0.5 * s, 0.3), "gdd", stretch=False)
    # Rauer Nasenkamm mittig
    hk.box("cnasal", (1.05, 0.2, 0.08), (1.25, 0, 0.5), "gdd")
    # Tiefes Kinn
    hk.box("cchin", (0.9, 0.5, 0.12), (1.2, 0, -0.32), "g", jaw=True)


def tiger_bands(d):
    """Breite schwarze Tigerbänder quer über Rücken und Flanken (Schulter bis Schwanz)."""
    for k, (kind, u) in enumerate((("body", 0.18), ("body", 0.5), ("tail", 0.88), ("tail", 0.62))):
        q = along(d, kind, u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"tband{k}", (0.18, q["w"] + 0.04, q["h"] * 0.72), (0, 0, q["h"] * 0.16), "gd", q["joint"], frame=fr)


def bone_knobs(d):
    """Gepanzerter Rücken: zwei Reihen stumpfer Knochenhöcker vom Nacken bis zur Schwanzwurzel (nach aussen
    gekippt) – grösser am Nacken/Schulter."""
    pts = [("neck", 0.2), ("neck", 0.75), ("body", 0.92), ("body", 0.7), ("body", 0.45), ("body", 0.2),
           ("tail", 0.9)]
    for i, (kind, u) in enumerate(pts):
        q = along(d, kind, u)
        sz = 0.3 if i < 4 else 0.22
        for side, s in SIDES:
            at = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.2, q["h"] / 2 - 0.02)))
            d.spike(f"cknob{i}{side}", sz, sz * 1.3, at, R(q["a"], (-0.3, s * 0.3, 1)), "gdd" if i % 2 else "bd",
                    q["joint"])


RECIPE = dict(
    id="Carcharodontosaurus",
    plan="BigTheropod",
    base_scale=1.12,           # Grösse: nur hier ändern (etwas grösser als der Rex)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=3.7, body_len=2.45, neck_len=0.72, hip_x=-1.05,
                        back_z=2.45, body_rise=0.2, body_arch=0.12, body_w=1.42, body_h=1.42, tail_base=0.98,
                        tail_end=0.16, tail_lift=0.2, tail_bend=1.2, neck_angle=24, neck_w=1.04, neck_end=0.92),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.85, scales_on=("tail",),
    ),
    head=C(theropod_head, scale=1.28, snout=1.12, width=0.86, height=1.22, tilt=-10, jaw_open=26, teeth=True,
           brow_horns=None, bumps=0, tooth_len=1.5),
    limbs=[
        C(arms, style="short", length=0.85, thick=1.05, claws=3, claw_len=1.2),
        C(biped_legs, stride=(20, -14), foot="claw", toes=3, dew=True, thick=1.22, scale=1.1, shin=1.15, meta=1.1, foot_len=1.1),
    ],
    features=[],
    extras=[carcha_skull, tiger_bands, bone_knobs],
)


def build():
    return assemble(RECIPE)
