"""DireBear simus – Kurznasenbär (Pleistozän, Eiszeit-Portal, Episch).
Formmerkmale: sehr hohe, lange und dicke Beine (steht wie auf Stelzen), kurzer, hoher Rumpf mit mächtigem
Schulterbuckel, Rücken fällt zur Hüfte ab; runder, breiter Bärenkopf mit sehr kurzer, hoher Schnauze (hell),
heller "Brillen"-Zeichnung um die Augen, kleinen runden Ohren; fast kein Schwanz (Stummel); breite Sohlengänger-
Tatzen mit langen hellen Krallen. Fell: dunkles Schokoladenbraun.
Unterschied zu den anderen Eiszeit-Säugern: höchstes Tier mit den längsten Beinen, kein sichtbarer Schwanz,
kürzeste Schnauze; Buckel wie Daeodon, aber kleiner runder Kopf und dicke Säulenbeine statt Hufe.
Bauplan Ceratopsian (Vierbeiner). Aufrichten (Rearing) bräuchte eine eigene Animation (Body um X kippen)."""
from lib import *


PAL = palette(
    (0.40, 0.27, 0.18),          # g  Schokoladenbraun
    light=(0.55, 0.39, 0.26),    # gl Schulter-/Muskelflächen
    dark=(0.26, 0.17, 0.11),     # gd Rückenstrich, Beine
    darker=(0.14, 0.09, 0.06),   # gdd Augenhöhle, Ohren, Sohlen
    belly=(0.86, 0.74, 0.54),    # b  helle Schnauze, Brille, Brustfleck
    belly_dark=(0.66, 0.54, 0.38),
    mouth=(0.76, 0.34, 0.36),
    eye=(0.62, 0.36, 0.14),
)


def bear_head(d, scale=0.9, tilt=-10.0, jaw_open=14.0):
    """Runder Bärenkopf mit sehr kurzer, hoher Schnauze (kopf-lokal: Ursprung Kiefergelenk)."""
    hk = HeadKit(d, None, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=0.9, at_offset=(-0.05, 0.0, -0.14),
                 head_pivot=(0.05, 0.0, 0.14))
    hk.box("cran", (0.86, 1.0, 0.74), (0.3, 0, 0.4), "g")
    hk.box("cranhi", (0.6, 0.78, 0.16), (0.24, 0, 0.84), "g")
    hk.box("crantop", (0.44, 0.4, 0.05), (0.22, 0, 0.93), "gd")
    hk.box("fore", (0.3, 0.7, 0.36), (0.72, 0, 0.6), "g")
    # kurze, hohe, stumpfe Schnauze
    hk.box("muzzle", (0.42, 0.62, 0.5), (0.92, 0, 0.27), "b")
    hk.box("muzzletop", (0.3, 0.44, 0.08), (0.9, 0, 0.55), "bd")
    hk.box("nose", (0.12, 0.34, 0.2), (1.16, 0, 0.4), "k")
    hk.box("roof", (0.7, 0.5, 0.05), (0.7, 0, 0.0), "p")
    for side, s in SIDES:
        hk.box(f"spec{side}", (0.36, 0.05, 0.34), (0.66, 0.5 * s, 0.5), "b", stretch=False)
        eye(hk, side, s, 0.68, 0.52, 0.53, 0.62)
        hk.box(f"brow{side}", (0.26, 0.14, 0.07), (0.66, 0.38 * s, 0.73), "gd", stretch=False)
        hk.box(f"cheek{side}", (0.5, 0.14, 0.46), (0.18, 0.52 * s, 0.26), "gl", stretch=False)
        hk.box(f"lip{side}", (0.5, 0.05, 0.1), (0.92, 0.32 * s, 0.02), "bd")
        # kleine runde Ohren seitlich oben
        hk.box(f"ear{side}", (0.18, 0.22, 0.2), (0.06, 0.42 * s, 0.94), "gd", stretch=False)
        hk.box(f"earin{side}", (0.04, 0.12, 0.1), (0.15, 0.42 * s, 0.92), "gdd", stretch=False, lod=LOD_DETAIL)
        hk.pyramid(f"can{side}", (0.08, 0.08, 0.18), (1.0, 0.2 * s, -0.06), "w", rot_=flip_down())
        teeth_row(hk, f"ut{side}", 0.55, 0.85, 3, 0.24 * s, -0.01, r=0.05, len_scale=0.45)
    for t in range(4):
        hk.box(f"inc{t}", (0.05, 0.05, 0.07), (1.1, -0.12 + 0.08 * t, -0.03), "w", uniform=True, lod=LOD_DETAIL)
    hk.box("jaw", (0.95, 0.56, 0.2), (0.5, 0, -0.11), "g", jaw=True)
    hk.box("chin", (0.3, 0.46, 0.18), (0.88, 0, -0.1), "b", jaw=True)
    hk.box("jawbot", (0.75, 0.42, 0.04), (0.45, 0, -0.22), "gd", jaw=True)
    hk.box("jawin", (0.85, 0.48, 0.04), (0.55, 0, 0.0), "pd", jaw=True)
    hk.box("tongue", (0.5, 0.28, 0.06), (0.52, 0, 0.04), "p", jaw=True)
    for side, s in SIDES:
        hk.box(f"jlip{side}", (0.8, 0.04, 0.05), (0.55, 0.27 * s, 0.0), "bd", jaw=True)
        hk.pyramid(f"lcan{side}", (0.07, 0.07, 0.15), (0.9, 0.18 * s, 0.07), "w", jaw=True)
    hk.box("throat", (0.6, 0.66, 0.4), (-0.12, 0, -0.2), "g", j=hk.parent, stretch=False)
    return hk


def leg_shape(hind, front=None):
    """Formt die lib.leg()-Quader nach (Faktoren X vorne, Y quer, Z Länge) – lange Säulenbeine."""
    def shape_legs(d):
        parts = {p.name: p for p in d.parts}
        for pre, cfg in (("", hind), ("f", front or hind)):
            for side in "LR":
                for key in ("thighU", "thighD", "shin", "knee", "meta"):
                    p = parts.get(f"{pre}{key}{side}")
                    if p is not None and key in cfg:
                        p.size = tuple(a * b for a, b in zip(p.size, cfg[key]))
    return shape_legs


def hump(d):
    """Mächtiger Schulterbuckel aus 3 Stufen + Fellkranz, heller Brustfleck."""
    q = along(d, ("body",), 0.82)
    fr = Frame(q["pos"], pitch(q["a"]))
    w, h = q["w"], q["h"]
    d.box("hump0", (1.1, w * 0.9, 0.3), (0, 0, h / 2 + 0.1), "g", q["joint"], frame=fr)
    d.box("hump1", (0.75, w * 0.7, 0.2), (0.05, 0, h / 2 + 0.33), "g", q["joint"], frame=fr)
    d.box("humptop", (0.5, w * 0.4, 0.06), (0.05, 0, h / 2 + 0.45), "gd", q["joint"], frame=fr)
    for side, s in SIDES:
        d.box(f"humps{side}", (0.9, 0.08, h * 0.55), (0.05, s * (w / 2 + 0.03), h * 0.15), "gl", q["joint"], frame=fr)
    d.box("bib", (0.5, w * 0.5, 0.08), (0.3, 0, -h / 2 - 0.04), "b", q["joint"], frame=fr)
    # Fellmantel über dem Rumpf: macht ihn rund statt kantig
    for sg in d.spine.of("body"):
        d.box(f"furw{sg.idx}", (sg.L * 0.9, sg.w + 0.12, sg.h * 0.55), (0, 0, -0.06), "g", sg.joint, frame=sg.frame)
    n = along(d, ("neck",), 0.5)
    fn = Frame(n["pos"], pitch(n["a"]))
    d.box("neckfur", (0.6, n["w"] + 0.14, n["h"] * 0.8), (0, 0, 0.05), "g", n["joint"], frame=fn)


def stub_tail(d):
    tip = d.anchors["tail_tip"]
    d.box("tailstub", (0.2, 0.2, 0.18), vadd(tip, (-0.04, 0, 0.0)), "gd", d.spine.of("tail")[0].joint)


def bear_paws(d):
    """Breite Tatzen mit langen hellen Krallen (vorne länger)."""
    for pre, jn, key, cl in (("f", "FrontFoot", "ffootpt", 0.3), ("", "Foot", "footpt", 0.22)):
        for side, s in SIDES:
            F = d.anchors[f"{key}_{side}"]
            d.box(f"{pre}tatze{side}", (0.5, 0.46, 0.14), vadd(F, (0.14, 0, -0.06)), "gd", f"{jn}{side}")
            d.box(f"{pre}sohle{side}", (0.46, 0.42, 0.04), vadd(F, (0.14, 0, -0.145)), "gdd", f"{jn}{side}",
                  lod=LOD_DETAIL)
            for t in range(4):
                dy = (-0.15 + 0.1 * t)
                d.spike(f"{pre}kr{side}{t}", 0.06, cl, vadd(F, (0.38, dy, -0.08)), (1.0, 0, -0.35), "w",
                        f"{jn}{side}")


RECIPE = dict(
    id="DireBear",
    plan="Ceratopsian",
    # ca. 3 m lang, 1.6 m Schulterhöhe (aufgerichtet 3.4 m): einer der grössten Eiszeit-Räuber
    base_scale=0.95,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=1, n_body=3, n_neck=2, tail_len=0.4, body_len=2.8, neck_len=0.8, hip_x=-1.3,
                        back_z=3.55, body_rise=0.4, body_curve=1.0, body_arch=0.12, body_w=1.2, body_h=1.2,
                        tail_base=0.3, tail_end=0.2, tail_lift=-0.2, tail_bend=1.0, neck_angle=16,
                        neck_bend=-14, neck_w=1.0, neck_end=0.82),
        tail_joints=1, belly_from=1, hip_u=0.1, shoulder_u=0.86,
        stripes_on=(), scales_on=(), muscles_on=("body",), roles=dict(belly="gd", belly_line="gdd"),
    ),
    head=C(bear_head, scale=1.05, tilt=-10, jaw_open=14),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=1.45, thick=0.78, thigh=1.0, shin=1.0, meta=0.5, hip_a=10, knee=-24, ankle=14,
                    foot="pillar", toes=3),
          front=dict(scale=1.5, thick=0.84, thigh=1.0, shin=1.05, meta=0.42, hip_a=-6, knee=10, ankle=-4,
                     foot="pillar", toes=3)),
    ],
    features=[],
    extras=[leg_shape(hind=dict(thighU=(0.7, 0.85, 1.0), thighD=(0.8, 0.85, 1.0), shin=(1.15, 1.05, 1.0)),
                      front=dict(thighU=(0.62, 0.85, 1.0), thighD=(0.8, 0.9, 1.0), shin=(1.15, 1.05, 1.0))),
            hump, stub_tail, bear_paws],
)


def build():
    return assemble(RECIPE)
