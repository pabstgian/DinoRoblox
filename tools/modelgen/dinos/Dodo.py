"""Dodo (Raphus cucullatus) – flugunfähige Riesentaube von Mauritius, Holozän (bis ca. 1680 ausgerottet).
Formmerkmale: runder, birnenförmiger Rumpf, dicker S-Hals, grosser Kopf mit nackter heller Gesichtshaut und
riesigem gelbgrünem Hakenschnabel mit dunkler Kuppe, winzige Stummelflügel, Büschel aus gekräuselten hellen
Schwanzfedern, kurze kräftige gelbe Beine. Klein (Common).
Bauplan Avian (Flügel + Beine; Stummelflügel flattern nur)."""
from lib import *

PAL = palette(
    (0.55, 0.57, 0.62),            # g  Taubengrau
    light=(0.74, 0.76, 0.78),      # gl nackte Gesichtshaut, helle Federn
    dark=(0.40, 0.38, 0.42),       # gd Flügel, Federsäume
    darker=(0.27, 0.25, 0.27),     # gdd Schnabelkuppe, Krallen-Basis
    belly=(0.90, 0.88, 0.82),      # b  Brust, Schwanzbüschel
    belly_dark=(0.86, 0.80, 0.38), # bd gelbgrüner Schnabel + gelbe Beine
    mouth=(0.84, 0.46, 0.44),
    teeth=(0.30, 0.27, 0.25),      # w  dunkle Krallen
    eye=(0.97, 0.86, 0.35),
)


def dodo_head(d, scale=0.7, tilt=-10.0, jaw_open=8.0, eye_size=0.75):
    """Dodo-Kopf: gefiederter Hinterkopf, nackte helle Gesichtshaut, sehr langer, hoher Schnabel mit
    Kuppe und nach unten gebogenem Haken, Unterschnabel am Jaw-Gelenk."""
    hk = HeadKit(d, None, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=0.6, at_offset=(-0.05, 0.0, -0.06),
                 head_pivot=(0.0, 0.0, 0.1))
    hk.box("cran", (0.62, 0.56, 0.58), (0.08, 0, 0.34), "g")
    hk.box("crantop", (0.44, 0.4, 0.06), (0.05, 0, 0.65), "gd")
    hk.box("hood", (0.2, 0.6, 0.5), (-0.24, 0, 0.32), "gd")
    hk.box("face", (0.42, 0.6, 0.46), (0.42, 0, 0.3), "gl")
    # Oberschnabel in 3 Stufen + Kuppe + Haken
    hk.box("beak0", (0.42, 0.44, 0.38), (0.82, 0, 0.28), "bd")
    hk.box("beak1", (0.46, 0.38, 0.32), (1.22, 0, 0.27), "bd")
    hk.box("beakbulb", (0.32, 0.4, 0.38), (1.58, 0, 0.27), "gdd")
    hk.box("beakhook", (0.18, 0.3, 0.32), (1.74, 0, 0.08), "gdd", rot_=pitch(-20))
    hk.box("beakridge", (0.7, 0.16, 0.05), (1.05, 0, 0.46), "gd", lod=LOD_DETAIL)
    hk.box("roof", (1.25, 0.32, 0.04), (1.0, 0, 0.12), "p")
    for side, s in SIDES:
        eye(hk, side, s, 0.36, 0.4, 0.3, eye_size)
        hk.box(f"nos{side}", (0.26, 0.04, 0.05), (1.1, 0.19 * s, 0.36), "k", lod=LOD_DETAIL)
        hk.box(f"gape{side}", (0.7, 0.04, 0.06), (0.95, 0.2 * s, 0.1), "gd", lod=LOD_DETAIL)
        hk.box(f"cheekf{side}", (0.18, 0.06, 0.3), (0.2, 0.3 * s, 0.22), "g")
    hk.box("jaw", (1.2, 0.34, 0.16), (0.9, 0, 0.03), "bd", jaw=True)
    hk.box("jawtip", (0.24, 0.26, 0.14), (1.55, 0, 0.04), "gdd", jaw=True)
    hk.box("jawin", (1.2, 0.26, 0.04), (0.95, 0, 0.11), "pd", jaw=True)
    hk.box("tongue", (0.6, 0.16, 0.05), (0.75, 0, 0.13), "p", jaw=True)
    hk.box("throat", (0.44, 0.44, 0.3), (-0.08, 0, -0.1), "b", j=hk.parent, stretch=False)
    hk.set_anchor("skull_top", (0.05, 0, 0.68), stretch=False)
    return hk


def tail_tuft(d):
    """Gekräuselter Schwanzfederbusch: 5 helle Federn, die sich vom Schwanz nach oben-vorne einrollen."""
    q = along(d, "tail", 0.15)
    j = q["joint"]
    base = q["pos"]
    for i, (dy, ln, ang, role) in enumerate(((0.0, 0.7, 70, "b"), (0.18, 0.6, 60, "gl"), (-0.18, 0.6, 60, "gl"),
                                             (0.32, 0.45, 45, "b"), (-0.32, 0.45, 45, "b"))):
        p0 = vadd(base, (-0.05, dy, 0.05))
        p1 = vadd(p0, R(180 - ang, (ln, 0, 0)))          # nach hinten-oben
        p2 = vadd(p1, R(180 - ang - 70, (ln * 0.55, 0, 0)))  # Spitze rollt sich nach vorne ein
        d.beam(f"plume{i}", p0, p1, 0.2, 0.06, role, j)
        d.beam(f"plumec{i}", p1, p2, 0.17, 0.05, role, j, lod=LOD_DETAIL if i > 2 else LOD_CORE)


def body_feathers(d):
    """Federsäume am Rumpf, heller Brustlatz, gefiederte Oberschenkel; Schienbein/Lauf gelb (bd)."""
    for i in range(3):
        q = along(d, ("body",), 0.2 + 0.3 * i)
        fr = Frame(q["pos"], pitch(q["a"]))
        for side, s in SIDES:
            d.box(f"fsaum{side}{i}", (0.42, 0.05, 0.1), (0.0, s * (q["w"] / 2 + 0.02), q["h"] * 0.05), "gd", q["joint"],
                  frame=fr, rot=pitch(-15), lod=LOD_DETAIL if i == 1 else LOD_CORE)
    # Rundung: Bauchkugel, Flankenpolster, Brustwölbung
    for i, u in enumerate((0.25, 0.6)):
        q = along(d, ("body",), u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"paunch{i}", (0.7, q["w"] * 0.8, 0.22), (0, 0, -q["h"] / 2 - 0.1), "b", q["joint"], frame=fr)
        for side, s in SIDES:
            d.box(f"flankpad{side}{i}", (0.7, 0.16, q["h"] * 0.6), (0, s * (q["w"] / 2 + 0.06), -0.05), "g",
                  q["joint"], frame=fr)
            d.box(f"shoulderf{side}{i}", (0.5, 0.12, q["h"] * 0.35), (0.1, s * (q["w"] / 2 + 0.06), q["h"] * 0.3),
                  "gl", q["joint"], frame=fr, lod=LOD_DETAIL)
    # Halsfedern: abstehende Säume am S-Hals
    for i, u in enumerate((0.25, 0.75)):
        q = along(d, ("neck",), u)
        fr = Frame(q["pos"], pitch(q["a"]))
        for side, s in SIDES:
            d.box(f"neckf{side}{i}", (0.3, 0.06, q["h"] * 0.7), (-0.05, s * (q["w"] / 2 + 0.02), 0), "gd" if i else "g",
                  q["joint"], frame=fr, rot=pitch(-12))
    qb = along(d, ("body",), 0.85)
    fb = Frame(qb["pos"], pitch(qb["a"]))
    d.box("bib", (0.3, qb["w"] * 0.7, qb["h"] * 0.6), (0.3, 0, -qb["h"] * 0.12), "b", qb["joint"], frame=fb)
    for p in d.parts:
        if p.name[:4] in ("shin", "meta") or p.name[:4] == "foot" or p.name.startswith("toe"):
            p.role = "bd"
    for side, s in SIDES:
        hip = d.anchors[f"hip_{side}"]
        d.box(f"pants{side}", (0.5, 0.36, 0.42), vadd(hip, (0.0, s * 0.03, -0.12)), "g", f"LegUpper{side}")


RECIPE = dict(
    id="Dodo",
    plan="Avian",
    # Truthahn-gross: klein gegenüber dem Rex
    base_scale=0.45,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=2, n_body=3, n_neck=2, tail_len=0.6, body_len=1.9, neck_len=1.15, hip_x=-0.7,
                        back_z=1.75, body_rise=0.25, body_curve=1.0, body_arch=0.15, body_w=1.55, body_h=1.55,
                        tail_base=0.55, tail_end=0.3, tail_lift=0.25, tail_bend=1.0, neck_angle=82, neck_bend=-30,
                        neck_w=0.72, neck_end=0.58),
        tail_joints=1, neck_joints=2, belly_from=2, hip_u=0.3, shoulder_u=0.72,
        stripes_on=(), scales_on=(), muscles_on=("body",),
    ),
    head=C(dodo_head, scale=1.0, tilt=-14, jaw_open=2),
    limbs=[
        C(wings, style="feather", span=0.8, chord=0.6, sweep=45, dihedral=-38, wrist=0.5, claws=0, bone=0.12,
          feather_count=3, roles=dict(bone="gd", feather="gd", feather2="g", tip="gdd", covert="gl")),
        C(biped_legs, stride=(12, -8), scale=0.7, thick=1.05, thigh=0.9, shin=0.9, meta=0.8, foot="claw", toes=3,
          dew=True, foot_len=1.1),
    ],
    features=[],
    extras=[tail_tuft, body_feathers],
)


def build():
    return assemble(RECIPE)
