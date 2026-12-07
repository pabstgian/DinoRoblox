"""Smilodon – Säbelzahnkatze (Pleistozän, Eiszeit-Portal, Legendär).
Formmerkmale: kurzer, hoher Katzenschädel mit riesigen, flachen Säbel-Eckzähnen, die weit unter das Kinn ragen
(Maul offen, Kinnlappen am Unterkiefer), kleine runde Ohren, Backenbart; massiger Vorderkörper mit Schulterbuckel
und sehr kräftigen, dicken Vorderbeinen mit Pranken, abfallende Rückenlinie nach hinten, kurzer Stummelschwanz
mit dunkler Spitze. Fell: lohfarben mit hellem Bauch, dunklem Aalstrich und blassen Flecken.
Unterschied zu den anderen Eiszeit-Säugern: einzige mit Säbelzähnen und Stummelschwanz; Rücken fällt nach hinten
ab (Wolf waagrecht, Bär mit Buckel und hohen Beinen). Bauplan Ceratopsian (kurzhalsiger Vierbeiner)."""
from lib import *


PAL = palette(
    (0.78, 0.58, 0.32),          # g  Lohfarben
    light=(0.90, 0.72, 0.46),    # gl helle Fellpartien
    dark=(0.52, 0.34, 0.16),     # gd Aalstrich, Flecken
    darker=(0.28, 0.18, 0.09),   # gdd Ohrspitzen, Schwanzspitze, Augenhöhle
    belly=(0.96, 0.90, 0.78),    # b  cremeweisser Bauch, Schnauze
    belly_dark=(0.80, 0.70, 0.56),
    mouth=(0.80, 0.36, 0.40),
    eye=(0.95, 0.78, 0.20),
)


def cat_head(d, scale=0.5, tilt=-6.0, jaw_open=24.0):
    """Kurzer Katzenschädel (kopf-lokal: Ursprung Kiefergelenk, X vorne, Z oben)."""
    hk = HeadKit(d, None, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=0.9, at_offset=(-0.05, 0.0, -0.12),
                 head_pivot=(0.05, 0.0, 0.12))
    # Schädel: runder Hirnschädel aus 2 Blöcken, kurze breite Schnauze
    hk.box("cran", (0.9, 0.92, 0.66), (0.3, 0, 0.36), "g")
    hk.box("cranhi", (0.62, 0.7, 0.16), (0.28, 0, 0.74), "g")
    hk.box("crantop", (0.5, 0.36, 0.05), (0.26, 0, 0.83), "gd")
    hk.box("muzzle", (0.5, 0.64, 0.44), (0.95, 0, 0.24), "g")
    hk.box("bridge", (0.46, 0.34, 0.08), (0.92, 0, 0.48), "gl")
    hk.box("nosepad", (0.1, 0.26, 0.14), (1.22, 0, 0.38), "k")
    hk.box("roof", (0.9, 0.52, 0.05), (0.78, 0, -0.0), "p")
    for side, s in SIDES:
        eye(hk, side, s, 0.66, 0.5, 0.462, 0.75)
        hk.box(f"brow{side}", (0.3, 0.16, 0.08), (0.64, 0.36 * s, 0.66), "gd", stretch=False)
        hk.box(f"whisk{side}", (0.34, 0.16, 0.26), (1.04, 0.24 * s, 0.14), "b")
        hk.box(f"lip{side}", (0.62, 0.05, 0.12), (0.96, 0.33 * s, 0.02), "bd")
        hk.box(f"ruff{side}", (0.42, 0.1, 0.42), (0.1, 0.5 * s, 0.22), "gl", stretch=False)
        hk.box(f"ruffd{side}", (0.2, 0.06, 0.3), (-0.08, 0.54 * s, 0.16), "gd", stretch=False, lod=LOD_DETAIL)
        # kleine runde Ohren
        hk.box(f"ear{side}", (0.16, 0.2, 0.2), (0.02, 0.32 * s, 0.86), "g", stretch=False)
        hk.box(f"earin{side}", (0.04, 0.12, 0.12), (0.1, 0.32 * s, 0.85), "p", stretch=False, lod=LOD_DETAIL)
        hk.box(f"eartip{side}", (0.17, 0.21, 0.05), (0.02, 0.32 * s, 0.97), "gdd", stretch=False)
        # Säbelzahn: flache Klinge (Kasten) + Spitze, leicht nach hinten gebogen
        hk.box(f"saber{side}", (0.14, 0.05, 0.5), (1.06, 0.21 * s, -0.21), "w", rot_=pitch(-8), uniform=True)
        hk.pyramid(f"sabert{side}", (0.12, 0.05, 0.34), (1.01, 0.21 * s, -0.6), "w",
                   rot_=rot(pitch(-14), flip_down()))
        hk.box(f"sabrt{side}", (0.15, 0.07, 0.08), (1.07, 0.21 * s, 0.03), "bd", uniform=True, lod=LOD_DETAIL)
    for t in range(4):
        hk.box(f"inc{t}", (0.05, 0.05, 0.07), (1.2, -0.12 + 0.08 * t, -0.03), "w", uniform=True, lod=LOD_DETAIL)
    # Unterkiefer mit Kinnlappen (Flansch, der die Säbel schützt)
    hk.box("jaw", (0.95, 0.52, 0.17), (0.5, 0, -0.1), "g", jaw=True)
    hk.box("chin", (0.2, 0.42, 0.26), (0.92, 0, -0.16), "b", jaw=True)
    hk.box("jawbot", (0.78, 0.4, 0.04), (0.45, 0, -0.2), "b", jaw=True)
    hk.box("jawin", (0.9, 0.44, 0.04), (0.55, 0, 0.0), "pd", jaw=True)
    hk.box("tongue", (0.55, 0.26, 0.06), (0.5, 0, 0.04), "p", jaw=True)
    for side, s in SIDES:
        hk.box(f"jlip{side}", (0.85, 0.04, 0.05), (0.52, 0.25 * s, 0.0), "bd", jaw=True)
        hk.pyramid(f"lcan{side}", (0.06, 0.06, 0.12), (0.88, 0.17 * s, 0.06), "w", jaw=True)
    hk.box("throat", (0.5, 0.58, 0.36), (-0.12, 0, -0.18), "b", j=hk.parent, stretch=False)
    hk.set_anchor("skull_top", (0.3, 0, 0.8))
    return hk


def leg_shape(hind, front=None):
    """Formt die lib.leg()-Quader nach (Faktoren X vorne, Y quer, Z Länge) – schlanke Säuger-Schenkel."""
    def shape_legs(d):
        parts = {p.name: p for p in d.parts}
        for pre, cfg in (("", hind), ("f", front or hind)):
            for side in "LR":
                for key in ("thighU", "thighD", "shin", "knee", "meta"):
                    p = parts.get(f"{pre}{key}{side}")
                    if p is not None and key in cfg:
                        p.size = tuple(a * b for a, b in zip(p.size, cfg[key]))
    return shape_legs


def body_fur(d):
    """Runder Rumpf (Fellmantel über den Kernquader), Schulterbuckel, Aalstrich, abgesetzte Brust."""
    for sg in d.spine.of("body"):
        d.box(f"furw{sg.idx}", (sg.L * 0.92, sg.w + 0.1, sg.h * 0.6), (0, 0, -0.04), "g", sg.joint, frame=sg.frame)
    q = along(d, ("body",), 0.86)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("shump", (0.9, q["w"] * 0.8, 0.22), (0, 0, q["h"] / 2 + 0.06), "g", q["joint"], frame=fr)
    d.box("shumpd", (0.7, 0.18, 0.05), (0, 0, q["h"] / 2 + 0.18), "gd", q["joint"], frame=fr)
    d.box("chest", (0.6, q["w"] * 0.72, 0.12), (0.2, 0, -q["h"] / 2 - 0.04), "b", q["joint"], frame=fr)
    for side, s in SIDES:
        d.box(f"shld{side}", (0.75, 0.08, 0.6), (0.05, s * (q["w"] / 2 + 0.07), -0.05), "gl", q["joint"], frame=fr)
    # Kehl-/Nackenfell
    n = along(d, ("neck",), 0.4)
    fn = Frame(n["pos"], pitch(n["a"]))
    d.box("neckfur", (0.5, n["w"] * 0.9, 0.2), (0, 0, -n["h"] / 2 - 0.05), "b", n["joint"], frame=fn)


def bobtail(d):
    """Stummelschwanz mit dunkler Quaste."""
    tip = d.anchors["tail_tip"]
    j = d.spine.of("tail")[0].joint
    d.box("tailtuft", (0.2, 0.22, 0.22), vadd(tip, (-0.06, 0, -0.02)), "gdd", j)


def paws(d):
    """Breite Pranken vorne (Säbelkatzen packten mit den Vorderbeinen), Zehenballen."""
    for side, s in SIDES:
        F = d.anchors[f"ffootpt_{side}"]
        d.box(f"fpaw{side}", (0.5, 0.5, 0.14), vadd(F, (0.22, 0, -0.07)), "g", f"FrontFoot{side}")
        d.box(f"fpad{side}", (0.4, 0.42, 0.04), vadd(F, (0.2, 0, -0.15)), "bd", f"FrontFoot{side}", lod=LOD_DETAIL)
        H = d.anchors[f"footpt_{side}"]
        d.box(f"hpad{side}", (0.36, 0.36, 0.04), vadd(H, (0.2, 0, -0.13)), "bd", f"Foot{side}", lod=LOD_DETAIL)


RECIPE = dict(
    id="Smilodon",
    plan="Ceratopsian",
    # ca. 2 m lang, 1.1 m Schulterhöhe: kleiner als der Rex, Legendär-Skalierung macht ihn im Spiel gross
    base_scale=0.8,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=2, n_body=3, n_neck=2, tail_len=0.7, body_len=2.4, neck_len=0.8, hip_x=-1.2,
                        back_z=2.75, body_rise=0.35, body_curve=1.0, body_arch=0.1, body_w=0.98, body_h=1.05,
                        tail_base=0.34, tail_end=0.26, tail_lift=-0.35, tail_bend=1.0, neck_angle=34,
                        neck_bend=-14, neck_w=0.8, neck_end=0.68),
        tail_joints=2, belly_from=1, hip_u=0.18, shoulder_u=0.84,
        stripes_on=(), scales_on=(), muscles_on=("body",),
    ),
    head=C(cat_head, scale=0.9, tilt=-6, jaw_open=24),
    limbs=[
        C(quad_legs, stride=9,
          hind=dict(scale=1.05, thick=0.85, thigh=1.0, shin=1.05, meta=0.95, hip_a=18, knee=-56, ankle=44, foot="claw",
                    toes=4, toe_spread=1.1),
          front=dict(scale=1.05, thick=1.2, thigh=0.95, shin=1.05, meta=0.5, hip_a=-12, knee=14, ankle=8,
                     foot="claw", toes=4, toe_spread=1.1)),
    ],
    features=[C(spots, kinds=("body",), n=12, size=0.16, role="gd", seed=7, top=False)],
    extras=[leg_shape(hind=dict(thighU=(0.75, 0.9, 1.0), thighD=(0.8, 0.85, 1.0)),
                      front=dict(thighU=(0.7, 0.9, 1.0), thighD=(0.85, 0.9, 1.0))),
            body_fur, bobtail, paws],
)


def build():
    return assemble(RECIPE)
