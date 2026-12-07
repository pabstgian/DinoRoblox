"""Brontosaurus – "Donnerechse", der Referenz-Sauropode ("Bronto"): massig und kräftig.
Formmerkmale gegenüber den Verwandten:
- sehr tiefer, breiter Hals mit Kehlkiel (dreieckiger Querschnitt, Seitenansicht wie ein Keil), ca. 30° schräg hoch
- grosser, kastiger Kopf; Hüfte höher als die Schultern (Rücken fällt nach vorne leicht ab)
- glatter Rücken ohne Stacheln/Kamm (Apatosaurus/Diplodocus haben Kämme), breite Hüftwülste
- mittellanger, dicker Schwanz, schwere Säulenbeine
Bauplan Sauropod."""
from lib import *


def leg_shape(hind, front=None):
    """extras-Fabrik: formt die Bein-Quader aus lib.leg() nach, damit der Oberschenkel kein klobiger Block ist.
    hind/front = dict(thighU=(fx, fy, fz), thighD=(..), shin=(..), knee=(..), foot=k)
    Faktoren auf die Teilgrösse: X = vorne/hinten, Y = quer, Z = Beinlänge. foot = Fuss/Sohle/Nägel grösser."""
    def shape_legs(d):
        parts = {p.name: p for p in d.parts}
        for pre, cfg in (("", hind), ("f", front or hind)):
            for side in "LR":
                for key in ("thighU", "thighD", "shin", "knee"):
                    p = parts.get(f"{pre}{key}{side}")
                    if p is not None and key in cfg:
                        p.size = tuple(a * b for a, b in zip(p.size, cfg[key]))
                k = cfg.get("foot", 1.0)
                if k != 1.0:
                    F = d.anchors[f"{pre}footpt_{side}"]
                    for p in d.parts:
                        if p.name in (f"{pre}foot{side}", f"{pre}pad{side}") or p.name.startswith(f"{pre}nail{side}"):
                            p.size = (p.size[0] * k, p.size[1] * k, p.size[2])
                            p.pos = (F[0] + (p.pos[0] - F[0]) * k, F[1] + (p.pos[1] - F[1]) * k, p.pos[2])
    return shape_legs


def neck_keel(depth0=0.55, depth1=0.12):
    """Tiefer Kehlkiel unter dem Hals: zwei gestufte Quader je Segment (oben breit, unten schmal) ergeben einen
    dreieckigen Querschnitt; die Tiefe nimmt zum Kopf hin ab (Seitenansicht: Keil)."""
    def keel(d):
        segs = d.spine.of("neck")
        n = len(segs)
        for k, s in enumerate(segs):
            t = k / max(1, n - 1)
            dep = depth0 + (depth1 - depth0) * t
            f, L, w, h, j = s.frame, s.L, s.w, s.h, s.joint
            d.box(f"keelA{k}", (L * 1.12, w * 0.78, dep * 0.6), (0, 0, -h / 2 - dep * 0.3 + 0.04), "g", j, frame=f)
            d.box(f"keelB{k}", (L * 1.05, w * 0.42, dep * 0.5), (0, 0, -h / 2 - dep * 0.75 + 0.04), "b", j, frame=f)
            d.box(f"keelL{k}", (L * 0.8, w * 0.3, 0.04), (0, 0, -h / 2 - dep + 0.03), "bd", j, frame=f,
                  lod=LOD_DETAIL)
            for side, sg in SIDES:
                d.box(f"keelS{k}{side}", (0.08, 0.03, dep * 0.5), (L * 0.2, sg * w * 0.39, -h / 2 - dep * 0.3), "gd",
                      j, frame=f, lod=LOD_DETAIL)
    return keel


def hip_bulges(d):
    """Breite, flache Hüftwülste über den Oberschenkeln (massig, aber ohne Stacheln)."""
    q = along(d, ("body",), 0.18)
    f, w, h = q["frame"], q["w"], q["h"]
    for side, sg in SIDES:
        d.box(f"hipbul{side}", (0.9, 0.08, h * 0.45), (0, sg * (w / 2 + 0.03), h * 0.08), "gl", "Body", frame=f)
    d.box("sacrum", (1.0, w * 0.7, 0.12), (0, 0, h / 2 + 0.05), "gd", "Body", frame=f)


def withers(d):
    """Widerrist: füllt die Kerbe zwischen Schulter und dem tiefen Halsansatz (fliessender Übergang)."""
    q = along(d, ("body",), 0.92)
    n0 = d.spine.of("neck")[0]
    a = (q["a"] + n0.a) / 2
    top = vadd(q["pos"], R(a, (0.25, 0, q["h"] * 0.12)))
    fr = Frame(top, pitch(a))
    d.box("withers", (1.2, q["w"] * 0.78, q["h"] * 0.7), (0, 0, 0), "g", "Body", frame=fr)
    d.box("withtop", (1.1, q["w"] * 0.5, 0.07), (0, 0, q["h"] * 0.35 + 0.02), "gd", "Body", frame=fr)


PAL = palette(
    (0.52, 0.60, 0.28),          # g  Olivgrün
    dark=(0.33, 0.40, 0.16),
    darker=(0.20, 0.24, 0.10),
    belly=(0.95, 0.90, 0.68),
    mouth=(0.85, 0.42, 0.46),
    eye=(0.90, 0.35, 0.15),
)

RECIPE = dict(
    id="Brontosaurus",
    plan="Sauropod",
    # Grösse: nur über diese Zahl steuern (Rest der Masse bleibt).
    base_scale=0.8,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=4, tail_len=3.5, body_len=2.6, neck_len=3.5, hip_x=-1.2,
                        back_z=2.8, body_rise=-0.25, body_curve=1.0, body_arch=0.25, body_w=1.8, body_h=1.75,
                        tail_base=1.05, tail_end=0.14, tail_lift=-0.55, tail_bend=1.3, neck_angle=34, neck_bend=-2,
                        neck_w=1.25, neck_end=0.62, neck_flat=1.15),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=("tail",), belly_on=("tail", "body"),
    ),
    head=C(sauropod_head, scale=0.84, arch=0.35, snout=0.95, width=1.15, height=1.1, tilt=-22),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=1.09, thick=1.35, thigh=1.0, shin=0.95, meta=0.45, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=0.95, thick=1.25, thigh=1.0, shin=0.95, meta=0.5, knee=8, ankle=-8, foot="pillar",
                     toes=3)),
    ],
    features=[],
    # Oberschenkel schlank wie eine Säule statt breiter Block (Feedback Designer)
    extras=[neck_keel(), hip_bulges, withers,
            leg_shape(hind=dict(thighU=(0.6, 0.85, 1.3), thighD=(0.72, 0.9, 1.0)),
                      front=dict(thighU=(0.62, 0.88, 1.25), thighD=(0.75, 0.9, 1.0)))],
)


def build():
    return assemble(RECIPE)
