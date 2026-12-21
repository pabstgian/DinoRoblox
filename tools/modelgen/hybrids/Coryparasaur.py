"""Coryparasaur – Hybrid aus Corythosaurus und Parasaurolophus (Stärke: Team-Angriff und -Verteidigung).
Bauplan Ornithopod (zweibeinig, Arme ohne Front-Gelenke).

Konzept: "Fanfaren-Rufer". Der Hadrosaurier hat sich auf die Hinterbeine aufgerichtet, Brust heraus, Hals steil
nach oben, und bläst wie ein Herold zum Sammeln: Aus dem roten Corythosaurus-Helm wächst die lange
Parasaurolophus-Röhre nach hinten und endet in einem trichterförmig aufgeweiteten Schallbecher.

Eltern-Merkmale:
- Corythosaurus: hoher, gestufter roter Helmkamm auf der Stirn, goldene Flanken, rote Flecken.
- Parasaurolophus: lange, nach hinten geschwungene Röhre (dunkle Ringe, helle Oberkante), petrolgrüner Körper,
  Entenschnabel.
Hybrid-Eigenheit: Helm UND Röhre zu einem Instrument verbunden, die Röhre endet in einem Schallbecher
(Fanfare); aufrechte Herold-Haltung auf zwei Beinen mit kurzen, vor der Brust angelegten Armen; aufgeblähter
heller Kehl-Resonanzsack unter dem Hals.
Stärke: Ruf stärkt das ganze Team (Team-Angriff und -Verteidigung).
Palette: Parasaurolophus-Petrol als Hauptfarbe, Corythosaurus-Gold (Flanken, Muskelflächen) und -Rot (Helm,
Streifen), orange Röhre (Parasaurolophus-Kamm), türkise Augen.
"""
from lib import *
from hybrids._q5_tools import autolod, diet

PAL = palette(
    (0.22, 0.56, 0.54),            # g  Petrol (Parasaurolophus)
    light=(0.95, 0.78, 0.40),      # gl Gold (Corythosaurus): Muskelflächen, Röhren-Oberkante
    dark=(0.80, 0.24, 0.14),       # gd Rot (Corythosaurus): Helm, Streifen, Flecken
    darker=(0.12, 0.28, 0.32),     # gdd dunkles Petrol: Schuppen, Ringe
    belly=(0.98, 0.93, 0.78),
    belly_dark=(0.90, 0.50, 0.18), # bd Orange: Schnabel, Röhre (Parasaurolophus-Kamm)
    mouth=(0.84, 0.40, 0.44),
    eye=(0.25, 0.80, 0.88),
)


def fanfare(d, size=1.55):
    """Röhre aus der Oberkante des Helms nach hinten, am Ende ein aufgeweiteter Schallbecher (3 Ringe)."""
    hk = d.head
    sc = hk.scale
    top = 0.6 + 0.58 * size                      # Oberkante des Bibliotheks-Helms (head_crest "helmet")
    pts = [(0.35, top - 0.12), (-0.15, top + 0.12), (-0.8, top + 0.2), (-1.45, top + 0.1), (-2.0, top - 0.12)]
    P = [hk.p((x, 0, z), stretch=False) for x, z in pts]
    up = hk.dir((0, 0, 1))
    for k in range(len(P) - 1):
        f = 1 - 0.06 * k
        d.beam(f"tube{k}", P[k], P[k + 1], 0.34 * sc * f, 0.3 * sc * f, "bd", "Head", extend=0.08, up=up)
        d.beam(f"tubetop{k}", vadd(P[k], hk.dir((0, 0, 0.14 * sc))), vadd(P[k + 1], hk.dir((0, 0, 0.13 * sc))),
               0.12 * sc, 0.05 * sc, "gl", "Head", up=up, lod=LOD_DETAIL if k % 2 else LOD_CORE)
    for k in (1, 3):
        q = vlerp(P[k], P[k + 1], 0.5)
        d.box(f"tubering{k}", (0.09 * sc, 0.38 * sc, 0.34 * sc), q, "gdd", "Head", rot=rot_x_to_dir(vsub(P[k + 1], P[k]), up))
    # Schallbecher: drei immer grössere, kurze Ringe, aussen gold, innen dunkel
    a, b = P[-2], P[-1]
    dv = vsub(b, a)
    L = vlen(dv)
    dn = (dv[0] / L, dv[1] / L, dv[2] / L)
    rb = rot_x_to_dir(dv, up)
    for k, (w, ln) in enumerate(((0.42, 0.12), (0.56, 0.12), (0.72, 0.1))):
        c = vadd(b, vmul(dn, (0.02 + 0.12 * k) * sc))
        d.add(f"bell{k}", "box", (ln * sc, w * sc, w * sc * 0.9), c, rb, "gd" if k == 2 else "bd", "Head")
    d.add("bellin", "box", (0.04 * sc, 0.5 * sc, 0.46 * sc), vadd(b, vmul(dn, 0.3 * sc)), rb, "gdd", "Head")


def throat_sac(d):
    """Aufgeblähter Kehl-Resonanzsack unter dem Hals (hell, mit rotem Rand)."""
    for i, (u, sz) in enumerate(((0.35, 0.42), (0.7, 0.5))):
        q = along(d, ("neck",), u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"sac{i}", (sz, q["w"] * 0.95, sz * 0.8), (0, 0, -q["h"] / 2 - sz * 0.22), "b", q["joint"], frame=fr)
        d.box(f"sacr{i}", (sz * 0.7, q["w"] * 1.0, 0.06), (0, 0, -q["h"] / 2 - sz * 0.58), "gd", q["joint"],
              frame=fr, lod=LOD_DETAIL)


RECIPE = dict(
    id="Coryparasaur",
    plan="Ornithopod",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=3.3, body_len=2.2, neck_len=1.35, hip_x=-0.8,
                        back_z=2.75, body_rise=1.25, body_curve=1.1, body_arch=0.0, body_w=1.15, body_h=1.25,
                        tail_base=0.8, tail_end=0.14, tail_lift=-0.9, tail_bend=0.9, neck_angle=72,
                        neck_bend=-30, neck_w=0.6, neck_end=0.5),
        tail_joints=3, belly_from=3, hip_u=0.27, shoulder_u=0.86,
    ),
    head=C(crest_head, crest="helmet", crest_size=1.55, scale=0.74, tilt=-6, jaw_open=12),
    limbs=[
        C(arms, style="long", length=1.1, thick=1.1, claws=3, upper_a=-58, lower_a=-5, hand_a=-30),
        C(biped_legs, stride=(18, -10), scale=1.08, thick=1.15, shin=1.0, meta=0.85, knee=-36, ankle=46,
          foot="hoof", toes=3, claws=True, dew=False),
    ],
    features=[
        C(spots, kinds=("body", "tail"), n=8, size=0.2, role="gd", seed=3),
        C(back_plates, n=6, kinds=("body",), u_from=0.1, u_to=0.9, height=0.22, parts=3, role="gdd",
          shape="spike"),
    ],
    extras=[fanfare, throat_sac, diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
