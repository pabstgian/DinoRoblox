"""Mammuthus primigenius – Wollmammut (Pleistozän, Eiszeit, ca. 400 000 bis 4 000 Jahre). Seltenheit Mythisch.

Formmerkmale (Silhouette sofort lesbar):
- hoher, spitz gewölbter Schädel-Dom mit Haarschopf, darunter steile Stirn und kleine, fellige Ohren
- langer Rüssel, der fast bis zum Boden hängt und vorne einrollt, mit Ringfalten und Greiffingern
- riesige, weit ausgreifende Stosszähne: erst nach unten-aussen, dann nach vorn-oben und mit den Spitzen
  nach innen gebogen (das Erkennungszeichen)
- hoher Schulterbuckel, Rücken fällt steil zur tiefen Hüfte ab, kurzer Stummelschwanz mit Haarquaste
- langes Zottelfell: Fellschürze an Flanken, Hals und Beinen mit unregelmässig ausgefransten Enden
- dicke Säulenbeine mit runden Elefantenfüssen und hellen Zehennägeln
Unterscheidung: Coelodonta (Wollnashorn) ist tief und lang mit Nasenhörnern und ohne Rüssel/Zähne;
Paraceratherium ist hochbeinig-schlank mit langem Hals und kleinem Kopf; Chalicotherium hat Pferdekopf,
lange Vorderbeine und Krallen.
Bauplan Sauropod (schwerer Vierbeiner mit Säulenbeinen; Rüssel und Zähne hängen am Head-Gelenk).
"""
from lib import *


PAL = palette(
    (0.50, 0.31, 0.18),          # g  rotbraunes Fell
    light=(0.68, 0.47, 0.29),    # gl helle Fellspitzen
    dark=(0.33, 0.19, 0.10),     # gd dunkles Zottelfell
    darker=(0.19, 0.11, 0.06),   # gdd Fellenden, Haut am Rüssel
    belly=(0.95, 0.90, 0.76),    # b  Elfenbein (Stosszähne)
    belly_dark=(0.80, 0.73, 0.58),  # bd Zahnwurzel, Zehennägel
    mouth=(0.78, 0.45, 0.45),
    eye=(0.45, 0.26, 0.12),      # am dunkelbraunes Auge
)


def leg_shape(hind, front=None):
    """Formt die Bein-Quader aus lib.leg() zu Säulen (wie Camarasaurus)."""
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


def chain(d, name, pts, widths, role, j, lod=LOD_CORE, up=(0, 0, 1)):
    """Verjüngte Quaderkette durch Weltpunkte pts (Rüssel, Stosszahn)."""
    for k in range(len(pts) - 1):
        w = widths[k]
        d.beam(f"{name}{k}", pts[k], pts[k + 1], w, w, role, j, lod=lod, up=up, extend=w * 0.5)


def mammoth_head(d, at, scale=1.0, tilt=0.0, jaw_open=10.0):
    """Mammutkopf: hoher Dom, steile Stirn, kleine Ohren, Rüssel, kleines Maul, gewaltige Stosszähne."""
    hk = HeadKit(d, at, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=2.0, head_pivot=(0.0, 0.0, 0.5))
    # Schädel + Dom
    hk.box("cran", (1.05, 1.0, 1.2), (0.25, 0, 0.5), "g")
    hk.box("dome", (0.8, 0.82, 0.42), (0.2, 0, 1.25), "g")
    hk.box("dome2", (0.5, 0.6, 0.25), (0.12, 0, 1.52), "gd")
    hk.box("tuft", (0.36, 0.4, 0.14), (0.08, 0, 1.68), "gdd")
    hk.box("face", (0.3, 0.86, 0.95), (0.84, 0, 0.6), "g")
    hk.box("brow", (0.22, 0.9, 0.14), (0.86, 0, 1.0), "gd")
    hk.box("cheekfur", (0.7, 1.06, 0.4), (0.15, 0, 0.18), "gd")
    # Maul unter dem Rüssel (klein)
    hk.box("roof", (0.5, 0.42, 0.05), (0.62, 0, 0.02), "p")
    hk.box("jaw", (0.6, 0.48, 0.2), (0.55, 0, -0.1), "g", jaw=True)
    hk.box("jawin", (0.52, 0.38, 0.04), (0.58, 0, 0.005), "pd", jaw=True)
    hk.box("tongue", (0.3, 0.22, 0.05), (0.55, 0, 0.035), "p", jaw=True)
    hk.box("chin", (0.3, 0.4, 0.14), (0.78, 0, -0.18), "gd", jaw=True)
    hk.box("jlip", (0.08, 0.4, 0.06), (0.86, 0, -0.02), "bd", jaw=True)
    for side, s in SIDES:
        eye(hk, side, s, 0.62, 0.78, 0.5, size=0.62)
        hk.box(f"eyefur{side}", (0.34, 0.06, 0.1), (0.62, 0.52 * s, 0.92), "gdd", lod=LOD_DETAIL)
        # kleine Fellohren
        hk.box(f"ear{side}", (0.3, 0.08, 0.36), (0.0, 0.55 * s, 0.85), "gd")
        hk.box(f"earfur{side}", (0.22, 0.06, 0.16), (-0.04, 0.6 * s, 0.66), "gdd", lod=LOD_DETAIL)
        # Zahnscheiden (Alveolen) beidseits der Rüsselwurzel
        hk.box(f"sheath{side}", (0.45, 0.28, 0.42), (0.9, 0.3 * s, 0.18), "gl")
        hk.box(f"lip{side}", (0.4, 0.04, 0.05), (0.62, 0.2 * s, 0.0), "bd")
        # Stosszahn: Weltpunkte aus kopf-lokalen Punkten, Spitzen nach innen
        loc = [(1.05, 0.32, 0.0), (1.35, 0.46, -0.4), (1.85, 0.6, -0.62), (2.4, 0.66, -0.52), (2.85, 0.6, -0.15),
               (3.08, 0.44, 0.28), (3.08, 0.24, 0.62)]
        pts = [hk.p((x, s * y, z), stretch=False) for x, y, z in loc]
        hk.box(f"tbase{side}", (0.26, 0.32, 0.26), (1.06, 0.32 * s, 0.02), "bd", lod=LOD_CORE)
        chain(d, f"tusk{side}", pts[:-1], (0.27, 0.24, 0.21, 0.18, 0.15), "b", "Head")
        a, b = pts[-2], pts[-1]
        dv = vsub(b, a)
        d.add(f"tusktip{side}", "pyramid", (0.15, 0.15, vlen(dv) + 0.05), vlerp(a, b, 0.55), rot_to_dir(dv), "w",
              "Head")
    # Rüssel: hängt fast bis zum Boden und rollt vorne ein
    loc = [(0.98, 0, 0.55), (1.12, 0, 0.05), (1.2, 0, -0.5), (1.2, 0, -1.05), (1.18, 0, -1.55), (1.3, 0, -1.92),
           (1.52, 0, -2.0), (1.66, 0, -1.84)]
    pts = [hk.p(p, stretch=False) for p in loc]
    widths = (0.46, 0.4, 0.34, 0.3, 0.25, 0.21, 0.17)
    chain(d, "trunk", pts, widths, "g", "Head")
    for k in range(1, 5):
        q = vlerp(pts[k], pts[k + 1], 0.5)
        dv = vsub(pts[k + 1], pts[k])
        d.add(f"tring{k}", "box", (0.05, widths[k] + 0.04, widths[k] + 0.04), q, rot_x_to_dir(dv), "gdd", "Head",
              LOD_DETAIL)
    d.add("tfinger", "box", (0.1, 0.12, 0.12), vadd(pts[-1], (0.02, 0, 0.08)), IDENT, "gdd", "Head")
    hk.box("throat", (0.6, 0.7, 0.4), (-0.15, 0, 0.1), "gd", j=hk.parent)
    hk.set_anchor("skull_top", (0.1, 0, 1.75))
    return hk


def fur_skirt(d):
    """Zottelfell: Schürze an beiden Flanken und am Hals, mit ausgefransten, unregelmässig langen Enden."""
    lens = (0.42, 0.3, 0.5, 0.36)
    for sg in d.spine.of("body") + d.spine.of("neck"):
        f = sg.frame
        for side, s in SIDES:
            d.box(f"skirt{sg.idx}{side}", (sg.L * 0.95, 0.07, sg.h * 0.5), (0, s * (sg.w / 2 + 0.03), -sg.h * 0.2),
                  "gd", sg.joint, frame=f)
            for k in range(3):
                lx = -sg.L * 0.33 + k * sg.L * 0.33
                ln = lens[(k + sg.idx) % 4]
                d.box(f"fringe{sg.idx}{side}{k}", (sg.L * 0.3, 0.06, ln),
                      (lx, s * (sg.w / 2 + 0.02), -sg.h * 0.45 - ln / 2 + 0.05), "gdd", sg.joint, frame=f,
                      lod=LOD_DETAIL if k == 1 else LOD_CORE)
        # Bauchfell hängt mittig
        d.box(f"bellyfur{sg.idx}", (sg.L * 0.8, sg.w * 0.7, 0.25), (0, 0, -sg.h / 2 - 0.1), "gdd", sg.joint, frame=f)


def hump(d):
    """Hoher Schulterbuckel mit hellem Fellkamm, der in den Rücken übergeht."""
    q = along(d, ("body",), 0.82)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("hump", (1.3, q["w"] * 0.74, 0.4), (-0.05, 0, q["h"] / 2 + 0.12), "g", q["joint"], frame=fr)
    d.box("hump2", (0.8, q["w"] * 0.52, 0.3), (0.05, 0, q["h"] / 2 + 0.4), "gd", q["joint"], frame=fr)
    d.box("humptop", (0.5, q["w"] * 0.34, 0.12), (0.08, 0, q["h"] / 2 + 0.58), "gl", q["joint"], frame=fr)
    q2 = along(d, ("body",), 0.5)
    fr2 = Frame(q2["pos"], pitch(q2["a"]))
    d.box("ridge", (1.0, q2["w"] * 0.4, 0.1), (0, 0, q2["h"] / 2 + 0.06), "gl", q2["joint"], frame=fr2)


def leg_fur(d):
    """Fellhosen an allen vier Beinen: dicker Mantel am Oberschenkel, Fransen am Knie."""
    for pre, up, low in (("", "LegUpper", "LegLower"), ("f", "FrontUpper", "FrontLower")):
        for side, s in SIDES:
            K = d.anchors[f"{pre}knee_{side}"]
            H = d.anchors[f"{pre}hip_{side}"]
            mid = vlerp(H, K, 0.55)
            d.box(f"{pre}lfur{side}", (0.78, 0.62, 0.9), mid, "gd", f"{up}{side}")
            d.box(f"{pre}lfr{side}", (0.66, 0.66, 0.22), vadd(K, (0, 0, -0.08)), "gdd", f"{low}{side}")
            d.box(f"{pre}ankfur{side}", (0.58, 0.58, 0.14), vadd(d.anchors[f"{pre}ankle_{side}"], (0, 0, 0.12)), "gd",
                  f"{low}{side}", lod=LOD_DETAIL)


def tail_tuft(d):
    tip = d.anchors["tail_tip"]
    d.box("tailtuft", (0.18, 0.2, 0.38), vadd(tip, (0, 0, -0.12)), "gdd", "Tail3")


RECIPE = dict(
    id="Mammuthus",
    plan="Sauropod",
    base_scale=1.25,             # Riese: grösser als der Rex (Mythisch)
    palette=PAL,
    spine=dict(
        path=dict(
            pts=[(-2.05, 1.55), (-1.95, 1.9), (-1.8, 2.2),                 # Stummelschwanz (hängt)
                 (-1.6, 2.4), (-0.6, 2.72), (0.35, 3.08), (1.15, 3.12),     # Rumpf steigt steil zur Schulter
                 (1.7, 2.92)],                                             # kurzer, dicker Hals (Sattel vor dem Buckel)
            wh=[(0.12, 0.12), (0.2, 0.2), (0.3, 0.3),
                (1.55, 1.6), (1.8, 1.85), (1.75, 1.95),
                (1.25, 1.45)],
            n_tail=3, n_body=3, n_neck=1),
        tail_joints=3, belly_from=3, hip_u=0.15, shoulder_u=0.82, stripes_on=("body",), scales_on=(), muscles_on=(),
        roles=dict(belly="gdd", belly_line="gd"),
    ),
    head=C(mammoth_head, at=(1.9, 0, 2.55), scale=1.2, tilt=0, jaw_open=6),
    limbs=[
        C(quad_legs, stride=6,
          hip=(-1.25, 0.52, 1.95), shoulder=(0.85, 0.55, 2.55),
          hind=dict(scale=1.0, thick=1.3, thigh=1.0, shin=1.0, meta=0.45, knee=-8, ankle=8, foot="pillar", toes=3),
          front=dict(scale=1.2, thick=1.15, thigh=1.05, shin=1.0, meta=0.45, knee=6, ankle=-6, foot="pillar",
                     toes=3)),
    ],
    features=[],
    extras=[leg_shape(hind=dict(thighU=(0.62, 0.9, 1.25), thighD=(0.78, 0.95, 1.0), foot=1.1),
                      front=dict(thighU=(0.62, 0.9, 1.25), thighD=(0.78, 0.95, 1.0), foot=1.1)),
            fur_skirt, hump, leg_fur, tail_tuft],
)


def build():
    return assemble(RECIPE)
