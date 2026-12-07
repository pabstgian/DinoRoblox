"""Thylacoleo carnifex – Beutellöwe (Pleistozän Australiens, Eiszeit-Portal).
Formmerkmale: kompakter, niedriger, sehr muskulöser Körper mit kurzen, dicken Beinen; kurzer, hoher, breiter
Kastenkopf mit nach vorne gerichteten Augen, abgerundeten Ohren und vorne zwei grossen Klingen-Schneidezähnen
(oben + unten) statt Eckzähnen, dazu lange Brechschere-Klinge an der Wange; dicke Daumenkralle an jeder
Vorderpfote (Kletterer); kräftiger, langer, dicker Stützschwanz (wie beim Känguru), der zum Boden hängt;
dunkle Querstreifen über Rücken und Hinterteil (Tigerstreifen). Fell: oliv-graubraun.
Unterschied zu den anderen Eiszeit-Säugern: niedrigstes Tier, Streifen, langer dicker Schwanz, Daumenkrallen,
Kastenkopf mit Schneide-Klingen vorne. Bauplan Ceratopsian (kurzbeiniger Vierbeiner)."""
from lib import *


PAL = palette(
    (0.58, 0.54, 0.40),          # g  Oliv-Graubraun
    light=(0.72, 0.68, 0.52),    # gl Flanken, Wangen
    dark=(0.36, 0.30, 0.20),     # gd Rückenstrich
    darker=(0.17, 0.13, 0.09),   # gdd Querstreifen, Augenhöhle
    belly=(0.92, 0.88, 0.74),    # b  Bauch, Kehle
    belly_dark=(0.72, 0.66, 0.52),
    mouth=(0.82, 0.42, 0.46),
    eye=(0.88, 0.52, 0.16),
)


def box_head(d, scale=0.9, tilt=-4.0, jaw_open=20.0):
    """Kurzer, hoher Kastenkopf mit Klingen-Schneidezähnen (kopf-lokal: Ursprung Kiefergelenk)."""
    hk = HeadKit(d, None, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=0.9, at_offset=(-0.05, 0.0, -0.12),
                 head_pivot=(0.05, 0.0, 0.12))
    hk.box("cran", (0.9, 0.96, 0.72), (0.32, 0, 0.38), "g")
    hk.box("crantop", (0.6, 0.5, 0.06), (0.3, 0, 0.77), "gd")
    hk.box("muzzle", (0.42, 0.7, 0.52), (0.95, 0, 0.27), "g")
    hk.box("muzzletop", (0.36, 0.4, 0.06), (0.95, 0, 0.55), "gd")
    hk.box("nose", (0.08, 0.3, 0.16), (1.18, 0, 0.42), "k")
    hk.box("roof", (0.85, 0.56, 0.05), (0.75, 0, 0.0), "p")
    for side, s in SIDES:
        # Augen nach vorne gerichtet (weiter vorne/innen als bei Katze/Wolf)
        eye(hk, side, s, 0.8, 0.56, 0.42, 0.62)
        hk.box(f"brow{side}", (0.3, 0.18, 0.09), (0.76, 0.33 * s, 0.7), "gd", stretch=False)
        hk.box(f"cheek{side}", (0.6, 0.12, 0.44), (0.28, 0.52 * s, 0.24), "gl", stretch=False)
        hk.box(f"cstripe{side}", (0.07, 0.05, 0.36), (0.2, 0.585 * s, 0.3), "gdd", stretch=False, lod=LOD_DETAIL)
        hk.box(f"lip{side}", (0.55, 0.05, 0.1), (0.92, 0.36 * s, 0.02), "bd")
        # Brechschere: lange Klinge an der Wange
        hk.box(f"blade{side}", (0.36, 0.04, 0.12), (0.62, 0.3 * s, -0.06), "w", uniform=True)
        # runde Ohren
        hk.box(f"ear{side}", (0.2, 0.1, 0.24), (0.06, 0.38 * s, 0.88), "g", stretch=False, rot_=roll(-20 * s))
        hk.box(f"earin{side}", (0.05, 0.06, 0.14), (0.12, 0.38 * s, 0.86), "p", stretch=False, lod=LOD_DETAIL)
        # grosse Klingen-Schneidezähne vorne (oben und unten)
        hk.pyramid(f"inc{side}", (0.11, 0.07, 0.3), (1.08, 0.07 * s, -0.12), "w", rot_=rot(pitch(10), flip_down()))
        hk.pyramid(f"linc{side}", (0.1, 0.07, 0.26), (0.98, 0.07 * s, 0.1), "w", rot_=pitch(-14), jaw=True)
    hk.box("jaw", (0.95, 0.62, 0.2), (0.5, 0, -0.11), "g", jaw=True)
    hk.box("jawbot", (0.8, 0.48, 0.04), (0.48, 0, -0.22), "b", jaw=True)
    hk.box("jawin", (0.88, 0.52, 0.04), (0.52, 0, 0.0), "pd", jaw=True)
    hk.box("tongue", (0.5, 0.3, 0.06), (0.48, 0, 0.04), "p", jaw=True)
    for side, s in SIDES:
        hk.box(f"jlip{side}", (0.85, 0.04, 0.05), (0.52, 0.3 * s, 0.0), "bd", jaw=True)
        hk.box(f"jblade{side}", (0.3, 0.04, 0.1), (0.6, 0.27 * s, 0.06), "w", jaw=True, uniform=True, lod=LOD_DETAIL)
    hk.box("throat", (0.55, 0.62, 0.36), (-0.12, 0, -0.2), "b", j=hk.parent, stretch=False)
    return hk


def leg_shape(hind, front=None):
    """Formt die lib.leg()-Quader nach (Faktoren X vorne, Y quer, Z Länge)."""
    def shape_legs(d):
        parts = {p.name: p for p in d.parts}
        for pre, cfg in (("", hind), ("f", front or hind)):
            for side in "LR":
                for key in ("thighU", "thighD", "shin", "knee", "meta"):
                    p = parts.get(f"{pre}{key}{side}")
                    if p is not None and key in cfg:
                        p.size = tuple(a * b for a, b in zip(p.size, cfg[key]))
    return shape_legs


def stripes(d):
    """Dunkle Querstreifen über Rücken, Hinterteil und Schwanzansatz (über den Rücken gezogen)."""
    for i, u in enumerate((0.08, 0.22, 0.36, 0.5, 0.64)):
        q = along(d, ("body",), u)
        fr = Frame(q["pos"], pitch(q["a"]))
        w, h = q["w"], q["h"]
        d.box(f"xstr{i}", (0.1, w + 0.04, 0.05), (0, 0, h / 2 + 0.05), "gdd", q["joint"], frame=fr)
        for side, s in SIDES:
            d.box(f"xstr{i}{side}", (0.1, 0.04, h * 0.45), (0, s * (w / 2 + 0.025), h * 0.25), "gdd", q["joint"],
                  frame=fr)
    for i, u in enumerate((0.72, 0.88)):
        q = along(d, ("tail",), u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"tstr{i}", (0.09, q["w"] + 0.03, q["h"] + 0.03), (0, 0, 0), "gdd", q["joint"], frame=fr)


def bulk(d):
    """Muskulöser Vorderkörper: breite Schultern, tiefe Brust, Fellmantel."""
    for sg in d.spine.of("body"):
        d.box(f"furw{sg.idx}", (sg.L * 0.9, sg.w + 0.1, sg.h * 0.55), (0, 0, -0.06), "g", sg.joint, frame=sg.frame)
    q = along(d, ("body",), 0.85)
    fr = Frame(q["pos"], pitch(q["a"]))
    for side, s in SIDES:
        d.box(f"shld{side}", (0.7, 0.12, 0.6), (0.0, s * (q["w"] / 2 + 0.08), -0.02), "gl", q["joint"], frame=fr)
    d.box("chest", (0.6, q["w"] * 0.7, 0.12), (0.15, 0, -q["h"] / 2 - 0.05), "b", q["joint"], frame=fr)


def thumb_claws(d):
    """Daumenkralle: dicker, gebogener Haken innen an jeder Vorderpfote + kurzer Daumen."""
    for side, s in SIDES:
        F = d.anchors[f"ffootpt_{side}"]
        j = f"FrontFoot{side}"
        d.box(f"thumb{side}", (0.2, 0.14, 0.14), vadd(F, (0.12, -s * 0.24, 0.0)), "g", j)
        d.spike(f"tclaw{side}", (0.1, 0.08), 0.32, vadd(F, (0.18, -s * 0.3, 0.02)), (0.7, -s * 0.5, 0.35), "w", j)
        d.box(f"fpaw{side}", (0.46, 0.46, 0.12), vadd(F, (0.2, 0, -0.06)), "g", j)


RECIPE = dict(
    id="Thylacoleo",
    plan="Ceratopsian",
    # ca. 1.5 m lang, 0.7 m Schulterhöhe: kleiner Räuber
    base_scale=0.62,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=4, n_body=3, n_neck=1, tail_len=2.2, body_len=2.4, neck_len=0.5, hip_x=-1.05,
                        back_z=2.2, body_rise=0.1, body_curve=1.0, body_arch=0.18, body_w=1.15, body_h=1.1,
                        tail_base=0.62, tail_end=0.2, tail_lift=-1.2, tail_bend=1.25, neck_angle=14,
                        neck_w=0.9, neck_end=0.8),
        tail_joints=3, belly_from=2, hip_u=0.18, shoulder_u=0.85,
        stripes_on=(), scales_on=(), muscles_on=("body",),
    ),
    head=C(box_head, scale=0.95, tilt=-4, jaw_open=20),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=0.8, thick=1.15, thigh=1.0, shin=1.0, meta=0.75, hip_a=16, knee=-48, ankle=36,
                    foot="claw", toes=4),
          front=dict(scale=0.85, thick=1.25, thigh=0.95, shin=1.0, meta=0.45, hip_a=-10, knee=14, ankle=4,
                     foot="claw", toes=4)),
    ],
    features=[],
    extras=[leg_shape(hind=dict(thighU=(0.8, 0.9, 1.0), thighD=(0.85, 0.9, 1.0)),
                      front=dict(thighU=(0.75, 0.95, 1.0), thighD=(0.9, 0.95, 1.0))),
            bulk, stripes, thumb_claws],
)


def build():
    return assemble(RECIPE)
