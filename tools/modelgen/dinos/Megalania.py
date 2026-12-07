"""Megalania (Varanus priscus) – Archetyp "monitor". Riesenwaran, Pleistozän Australiens (ca. 1,5 Mio.–40 000
Jahre), 5–7 m lang. Bauplan Sprawler (Animations-Set bleibt).

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf monitor_skull: flach und lang, Oberseite als flacher Keil, kleine Augen unter Knochenplatten,
  Ohröffnung, niedriger Nasenkamm, gebogene Sägezähne, lange gespaltene Zunge (tongue_out) aus dem Maul.
- Körper: eigener flacher Spreizer-Rumpf mit hängendem Fassbauch (profile="round"), langer schlanker
  Waranhals (2 Segmente) mit Kehlfalte, sehr langer, seitlich abgeflachter Schwanz, der am Boden schleift.
- Beine: echter Spreizbeiner (Oberschenkel/Oberarme waagrecht zur Seite, Unterschenkel senkrecht, breite
  Krallenfüsse; Pose über sprawl() nach dem Bau).
Form-Unterschiede (schwarze Seitensilhouette):
- Postosuchus: hoch auf geraden Säulenbeinen mit hohem Kastenkopf – Megalania: Bauch knapp über dem Boden,
  flacher Kopf auf langem Hals, Zunge, Schwanz am Boden.
- Krokodile: Rückenschilde, flache Riesenschnauze. Dimetrodon: Segel.
Perlschuppen-Haut: dunkles Graubraun mit hellgelben Tupfen und dunklen Ringen am Schwanz.
"""
from lib import *
from lib.core import mmul, mvec


def _subtree(d, jn):
    out, changed = {jn}, True
    while changed:
        changed = False
        for n, j in d.joints.items():
            if j.parent in out and n not in out:
                out.add(n)
                changed = True
    return out


def rotate_subtree(d, jn, Rm):
    """Dreht Gelenk jn samt allen Kind-Gelenken und Teilen um seinen Drehpunkt (Ruhepose-Vorwärtskinematik)."""
    sub = _subtree(d, jn)
    c = d.joints[jn].pivot
    for p in d.parts:
        if p.joint in sub:
            p.pos = vadd(c, mvec(Rm, vsub(p.pos, c)))
            p.rot = mmul(Rm, p.rot)
    for n in sub:
        if n != jn:
            d.joints[n].pivot = vadd(c, mvec(Rm, vsub(d.joints[n].pivot, c)))


def sprawl(d, out=58.0):
    """Spreizbein-Pose: Oberschenkel/-arm um 'out' Grad zur Seite, Unterschenkel zurück senkrecht."""
    for side, s in SIDES:
        for up, low in (("LegUpper", "LegLower"), ("FrontUpper", "FrontLower")):
            rotate_subtree(d, f"{up}{side}", roll(s * out))
            rotate_subtree(d, f"{low}{side}", roll(-s * out))


def monitor_details(d):
    """Schläfenschuppen, Kehlfalte unter dem Hals, Schulterfalte."""
    hk = d.head
    hk.box("tongueb", (0.34, 0.06, 0.035), (2.0, 0, 0.04), "p", jaw=True)   # schliesst die Lücke Zunge -> Gabel
    for side, s in SIDES:
        hk.box(f"temple{side}", (0.34, 0.05, 0.16), (0.02, s * 0.33, 0.2), "gl", stretch=False, lod=LOD_DETAIL)
    q = along(d, "neck", 0.35)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("gular", (0.7, q["w"] * 0.8, 0.2), (0.05, 0, -q["h"] / 2 - 0.06), "b", q["joint"], frame=fr)
    d.wedge("gularw", (0.36, q["w"] * 0.7, 0.18), (0.48, 0, -q["h"] / 2 - 0.05), "b", q["joint"],
            rot=WEDGE_UNDER_FWD, frame=fr)
    q = along(d, "body", 0.92)
    fr = Frame(q["pos"], pitch(q["a"]))
    for side, s in SIDES:
        d.box(f"sfold{side}", (0.16, 0.04, q["h"] * 0.6), (0, s * (q["w"] / 2 + 0.015), -q["h"] * 0.05), "gd",
              "Body", frame=fr)


def tail_bands(d):
    """Dunkle Querbänder (Ringe) am hinteren Schwanz."""
    for k, u in enumerate((0.1, 0.25, 0.4, 0.55)):
        q = along(d, "tail", u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"tband{k}", (0.14, q["w"] + 0.04, q["h"] + 0.04), (0, 0, 0), "gdd", q["joint"], frame=fr)


PAL = palette(
    (0.50, 0.44, 0.33),            # g  Graubraun
    light=(0.86, 0.76, 0.42),      # gl hellgelbe Perlschuppen-Tupfen
    dark=(0.32, 0.26, 0.18),
    darker=(0.14, 0.11, 0.08),
    belly=(0.84, 0.78, 0.60),
    mouth=(0.62, 0.30, 0.50),      # p  violett-rosa Zunge/Maul
    eye=(0.96, 0.58, 0.12),
)

RECIPE = dict(
    id="Megalania",
    plan="Sprawler",
    base_scale=0.95,               # 5–7 m, schwer, aber flach: etwas kleiner als Rex-Norm
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=4.3, body_len=2.4, neck_len=1.2, hip_x=-1.0,
                        back_z=1.05, body_rise=0.06, body_curve=1.0, body_arch=0.1, body_w=1.16, body_h=0.74,
                        tail_base=0.64, tail_end=0.08, tail_lift=-0.66, tail_bend=0.8, tail_flat=1.3, neck_angle=26,
                        neck_bend=-12, neck_w=0.6, neck_end=0.48),
        tail_joints=3, belly_from=3, hip_u=0.15, shoulder_u=0.88, stripes_on=(), scales_on=("tail", "body"),
        scale_shape="box", scale_size=0.7, profile="round", belly_drop=0.32,
    ),
    head=C(monitor_skull, scale=0.74, snout=1.12, width=0.95, tilt=-6, jaw_open=14, tongue_out=1.0,
           tooth_len=0.9),
    limbs=[
        C(quad_legs, stride=12,
          hind=dict(scale=0.62, thick=1.12, hip_a=8, knee=-20, ankle=12, shin=0.62, meta=0.7, foot="claw", toes=3,
                    dew=False, foot_len=1.2),
          front=dict(scale=0.54, thick=1.08, hip_a=-6, knee=10, ankle=-4, shin=0.62, meta=0.7, foot="claw", toes=3,
                     dew=False, foot_len=1.1)),
    ],
    features=[
        C(spots, kinds=("body", "neck"), n=14, size=0.17, role="gl", seed=7, u_from=0.0, u_to=1.0),
    ],
    extras=[monitor_details, tail_bands],
)


def build():
    d = assemble(RECIPE)
    sprawl(d, 68.0)
    d.ground()
    return d
