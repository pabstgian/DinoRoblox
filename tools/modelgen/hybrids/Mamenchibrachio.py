"""Mamenchibrachio – Mamenchisaurus + Brachiosaurus: Baukran-Sauropode.

Konzept: kompakter Rumpf mit hohen Schultern, daraus steigt der Hals erst fast senkrecht wie ein Kranturm auf
und knickt oben in einen langen, waagrechten Ausleger um. Am Ende hängt der Kopf schräg nach unten wie ein
Kranhaken. Kurzer Schwanz mit Knochenkeule als Gegengewicht.
Eltern-Merkmale:
  Mamenchisaurus – absurd langer dünner Hals mit dunklen Halsrippen-Leisten, kurzer Schwanz mit Keule.
  Brachiosaurus  – senkrecht aufsteigender Halsansatz, hohe Schultern mit Widerrist, längere Vorderbeine,
                   Nasenbogen-Helm, helle Giraffen-Flecken.
Hybrid-Eigenheit: geknickter Kranhals (senkrechter Turm + waagrechter Ausleger + hängender Kopf), Kehlsack.
Stärke "Fernangriff": grösste Reichweite aller Hybride.
Bauplan Sauropod."""
import math
from lib import *


def leg_shape(hind, front=None):
    """Bein-Quader nachformen (aus den Sauropoden kopiert): schlanke Säulen-Oberschenkel."""
    def shape_legs(d):
        parts = {p.name: p for p in d.parts}
        for pre, cfg in (("", hind), ("f", front or hind)):
            for side in "LR":
                for key in ("thighU", "thighD", "shin", "knee"):
                    p = parts.get(f"{pre}{key}{side}")
                    if p is not None and key in cfg:
                        p.size = tuple(a * b for a, b in zip(p.size, cfg[key]))
    return shape_legs


def crane_path():
    """Rumpf + Schwanz aus spine_path, Hals von Hand: 2 Turmsegmente steil, Knick, 3 Auslegersegmente."""
    base = spine_path(n_tail=4, n_body=3, n_neck=0, tail_len=2.3, body_len=2.3, neck_len=0.0, hip_x=-1.0,
                      back_z=2.3, body_rise=1.0, body_curve=1.0, body_arch=0.12, body_w=1.3, body_h=1.45,
                      tail_base=0.75, tail_end=0.3, tail_lift=-0.5, tail_bend=1.0)
    pts = list(base["pts"])
    x, z = pts[-1]
    for ang, L in ((84, 1.25), (80, 1.25), (50, 0.85), (6, 1.75), (0, 1.75), (-12, 1.6)):
        x += L * math.cos(math.radians(ang))
        z += L * math.sin(math.radians(ang))
        pts.append((round(x, 3), round(z, 3)))
    wh = list(base["wh"])
    for k in range(6):
        w = 0.72 * (0.3 / 0.72) ** (k / 5)
        wh.append((round(w, 3), round(w * 1.15, 3)))
    return dict(pts=pts, wh=wh, n_tail=4, n_body=3, n_neck=6)


def neck_ribs(d):
    """Halsrippen (Mamenchisaurus): je Halssegment eine dunkle Leiste unten an beiden Seiten."""
    for s in d.spine.of("neck"):
        for sd, sg in SIDES:
            d.box(f"nrib{s.k}{sd}", (s.L * 0.95, 0.04, max(0.06, s.h * 0.3)),
                  (0, sg * (s.w / 2 + 0.005), -s.h * 0.28), "gdd", s.joint, frame=s.frame)


def knuckle(d):
    """Gelenk-Wulst am Knick des Kranhalses + Kehlsack unter dem Ausleger."""
    s = d.spine.of("neck")[2]
    d.box("knuckle", (0.6, s.w * 1.2, 0.6), s.p0, "gd", s.joint, rot=pitch(s.a))
    d.pyramid("knucklek", (0.3, 0.3, 0.35), vadd(s.p0, R(s.a, (-0.1, 0, 0.45))), "gdd", s.joint, rot=pitch(s.a - 30))
    s4 = d.spine.of("neck")[4]
    d.box("pouch", (s4.L * 0.8, s4.w * 0.8, 0.22), (0, 0, -s4.h / 2 - 0.08), "b", s4.joint, frame=s4.frame)


def nasal_helmet(d):
    """Brachiosaurus-Nasenbogen-Helm."""
    hk = d.head
    hk.box("helm", (0.44, 0.36, 0.3), (0.52, 0, 0.9), "g", stretch=False)
    hk.box("helmtop", (0.34, 0.28, 0.16), (0.5, 0, 1.1), "gd", stretch=False)
    hk.box("helmcap", (0.24, 0.2, 0.06), (0.48, 0, 1.2), "gdd", stretch=False)
    for side, s in SIDES:
        hk.box(f"helmside{side}", (0.3, 0.03, 0.18), (0.52, 0.185 * s, 0.92), "gl", stretch=False)


def withers(d):
    """Widerrist-Buckel über den hohen Schultern (Brachiosaurus)."""
    q = along(d, ("body",), 0.8)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("wither", (0.9, q["w"] * 0.7, 0.24), (0, 0, q["h"] / 2 + 0.08), "g", q["joint"], frame=fr)
    d.box("withertop", (0.7, q["w"] * 0.45, 0.06), (0, 0, q["h"] / 2 + 0.22), "gd", q["joint"], frame=fr)


PAL = palette(
    (0.56, 0.70, 0.30),          # g  Limettengrün
    light=(0.96, 0.88, 0.40),    # gl Gelbe Giraffen-Flecken
    dark=(0.28, 0.42, 0.16),
    darker=(0.12, 0.20, 0.10),   # gdd Halsrippen
    belly=(0.95, 0.92, 0.74),
    mouth=(0.86, 0.42, 0.46),
    eye=(0.95, 0.40, 0.12),
)

RECIPE = dict(
    id="Mamenchibrachio",
    plan="Sauropod",
    base_scale=0.72,
    palette=PAL,
    spine=dict(path=crane_path(), tail_joints=2, neck_joints=4, belly_from=1, hip_u=0.2, shoulder_u=0.85,
               stripes_on=("body",), scales_on=("body",)),
    head=C(sauropod_head, scale=0.62, arch=1.0, tilt=-62),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=0.95, thick=1.05, thigh=0.95, shin=0.95, meta=0.45, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=1.12, thick=1.05, thigh=1.22, shin=1.25, meta=0.5, knee=8, ankle=-8, foot="pillar",
                     toes=3)),
    ],
    features=[
        C(club_tail, size=0.62, role="gd", knob_role="gdd", handle=False),
        C(spots, kinds=("body", "neck"), n=12, size=0.26, role="gl", seed=11, top=False),
    ],
    extras=[neck_ribs, knuckle, nasal_helmet, withers,
            leg_shape(hind=dict(thighU=(0.62, 0.86, 1.25), thighD=(0.74, 0.9, 1.0)),
                      front=dict(thighU=(0.64, 0.88, 1.2), thighD=(0.76, 0.9, 1.0)))],
)


def autolod(d, keep=158):
    """extra (zuletzt): kleinste Kernteile als LOD_DETAIL markieren, bis detail=low höchstens keep Teile hat."""
    core = [p for p in d.parts if p.lod <= LOD_CORE]
    per = {}
    for p in core:
        per[p.joint] = per.get(p.joint, 0) + 1
    for p in sorted(core, key=lambda p: p.volume):
        if d.count(1) <= keep:
            break
        if per[p.joint] > 1:
            p.lod = LOD_DETAIL
            per[p.joint] -= 1


RECIPE["extras"].append(autolod)


def build():
    return assemble(RECIPE)
