"""Mussaurus – "Mäuseechse": kleiner, früher PFLANZENFRESSER (Sauropodomorph), niedlich wie ein Jungtier.
Form-Merkmale:
- kleiner runder Kopf mit kurzer, STUMPFER Schnauze, Hornschnabel und Blattzähnchen (keine Raubzähne, Maul fast zu),
  grosse Kulleraugen, runde Stirn – kein Theropoden-Kopf.
- Hals mittellang, schräg nach oben-vorne gebogen (S-förmig); Kopf deutlich über dem Rücken.
- runder, tief hängender Fassrumpf (breit und hoch), kurze stämmige Säulenbeine auf allen vieren.
- langer, dicker, nach unten hängender Schwanz.
Unterschied zu den Verwandten: Plateosaurus läuft zweibeinig mit langem waagrechtem Hals und spitzem Kopf;
Melanorosaurus ist gross, hochschultrig und trägt den Hals nach unten; Psittacosaurus ist zweibeinig mit
Kastenkopf, Papageienschnabel und Schwanzborsten. Mussaurus ist klein, rund, niedrig, Hals hoch, Kopf winzig-rund.
Orange-Honig mit Babytupfen. Bauplan Sauropod."""
from lib import *


def leg_shape(hind, front=None):
    """extras-Fabrik: formt die Bein-Quader aus lib.leg() nach (Faktoren auf die Teilgrösse, X/Y/Z)."""
    def shape_legs(d):
        parts = {p.name: p for p in d.parts}
        for pre, cfg in (("", hind), ("f", front or hind)):
            for side in "LR":
                for key in ("thighU", "thighD", "shin", "knee"):
                    p = parts.get(f"{pre}{key}{side}")
                    if p is not None and key in cfg:
                        p.size = tuple(a * b for a, b in zip(p.size, cfg[key]))
    return shape_legs


def baby_face(d):
    """Runde Stirn, Hinterkopf-Wulst, Pausbacken, runde Nasenkuppe und Blattzähnchen am Schnabelrand."""
    hk = d.head
    hk.box("dome", (0.5, 0.56, 0.16), (0.32, 0, 0.66), "g", stretch=False)
    hk.box("domecap", (0.34, 0.4, 0.06), (0.32, 0, 0.76), "gl", stretch=False)
    hk.box("occip", (0.2, 0.56, 0.4), (-0.06, 0, 0.34), "g", stretch=False)
    hk.box("nosecap", (0.36, 0.5, 0.12), (1.3, 0, 0.36), "gl")
    for side, s in SIDES:
        hk.box(f"cpad{side}", (0.34, 0.07, 0.2), (0.78, 0.31 * s, 0.1), "gl", stretch=False)
        # kleine Blattzähnchen hinter dem Schnabel (stumpf, flach, kaum sichtbar)
        for k in range(3):
            hk.box(f"leaf{side}{k}", (0.07, 0.03, 0.06), (1.05 + 0.13 * k, 0.27 * s, -0.035), "w", lod=LOD_DETAIL,
                   uniform=True)


def neck_folds(d):
    """Weiche Kehlfalten unter dem Hals (hell) – betont den gebogenen Hals."""
    for k, u in enumerate((0.2, 0.55, 0.85)):
        q = along(d, "neck", u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"nfold{k}", (0.2, q["w"] * 0.8, 0.06), (0, 0, -q["h"] / 2 - 0.01), "bd", q["joint"], frame=fr)


PAL = palette(
    (0.93, 0.64, 0.30),          # g  Honig-Orange
    light=(1.0, 0.82, 0.52),
    dark=(0.70, 0.40, 0.18),
    darker=(0.44, 0.24, 0.12),
    belly=(0.99, 0.94, 0.80),
    mouth=(0.92, 0.52, 0.52),
    eye=(0.24, 0.20, 0.16),      # dunkle Kulleraugen
    bd=(0.78, 0.60, 0.40),       # Schnabel / Lippen
)

RECIPE = dict(
    id="Mussaurus",
    plan="Sauropod",
    base_scale=0.55,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=3, tail_len=3.0, body_len=1.85, neck_len=1.6, hip_x=-0.8,
                        back_z=1.42, body_rise=0.06, body_curve=1.0, body_arch=0.16, body_w=1.5, body_h=1.42,
                        tail_base=0.8, tail_end=0.14, tail_lift=-0.55, tail_bend=1.6, neck_angle=72,
                        neck_bend=-20, neck_w=0.74, neck_end=0.44),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.24, shoulder_u=0.84,
        stripes_on=("tail", "body"), scales_on=(), overlap=0.25,
    ),
    head=C(beak_head, scale=0.7, snout=0.5, width=1.15, height=1.05, tilt=-14, jaw_open=3, teeth=False,
           eye_size=1.8, brow=False, beak_role="bd"),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=0.6, thick=1.45, thigh=0.95, shin=0.85, meta=0.55, knee=-16, ankle=16, foot="hoof", toes=3),
          front=dict(scale=0.54, thick=1.35, thigh=0.9, shin=0.85, meta=0.5, knee=12, ankle=-12, foot="hoof",
                     toes=3)),
    ],
    features=[
        C(spots, kinds=("body", "tail"), n=12, size=0.2, role="gd", seed=3, top=True, lod=LOD_CORE),
    ],
    extras=[baby_face, neck_folds,
            leg_shape(hind=dict(thighU=(0.8, 0.85, 1.0), thighD=(0.9, 0.9, 1.0)),
                      front=dict(thighU=(0.8, 0.85, 1.0), thighD=(0.9, 0.9, 1.0)))],
)


def build():
    return assemble(RECIPE)
