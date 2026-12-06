"""Meteor-Rex (Mythic, Thema "Meteor") – Rex-Form aus dunklem Meteorgestein: glühende Neon-Risse in Flanken,
Schwanz und Schenkeln, Obsidian-Stacheln mit Glutansatz auf dem Rücken, Meteor-Splitter an den Schultern,
Lava im Maul, glühende Augen und Glut-Bauch. Basis TyrannosaurusRex (212 Teile; ein paar Kleinstdetails fallen
weg, damit die Zusatzblöcke unter 250 Teile bleiben).
"""
from lib import *

BASE = load_recipe("TyrannosaurusRex")

PAL = palette(
    (0.37, 0.30, 0.28),            # g   dunkles Meteorgestein
    light=(0.60, 0.46, 0.38),      # gl  heisse, helle Gesteinsflächen
    dark=(0.21, 0.16, 0.16),       # gd  Streifen/Platten
    darker=(0.10, 0.07, 0.07),     # gdd Obsidian (Stacheln, Schuppen)
    belly=(0.78, 0.30, 0.07),      # b   Glut-Bauch
    belly_dark=(0.55, 0.17, 0.04),  # bd  Lippen, Bauchlinien
    mouth=(1.0, 0.52, 0.08),       # p   Lava im Maul
    mouth_dark=(0.62, 0.13, 0.03),  # pd  Maul innen
    teeth=(1.0, 0.92, 0.68),       # w   glühend-heisse Zähne
    pupil=(0.04, 0.03, 0.03),
    eye=(1.0, 0.62, 0.08),         # am  Auge + alle Neon-Risse
)

DROP = ("bump", "shine", "nrid", "sscale", "jscale", "mscale", "dew")   # Kleinstdetails (Platz für die Zusatzblöcke)


def _flank_crack(d, name, u, s, kinds="body", pts=((-0.2, 0.3), (0.06, 0.08), (-0.1, -0.12), (0.12, -0.3)),
                 wid=0.15):
    """Zickzack-Riss an der Flanke: Punkte (x, z-Anteil der Höhe) entlang der Wirbelsäule, Neon."""
    q = along(d, kinds, u)
    y = s * (q["w"] / 2 + 0.012)
    prev = None
    for k, (x, zf) in enumerate(pts):
        p = vadd(q["pos"], R(q["a"], (x, y, zf * q["h"])))
        if prev is not None:
            b = d.beam(f"{name}{k}", prev, p, 0.08, wid * (1 - 0.1 * k), "am", q["joint"])
            b.material = "Neon"
        prev = p


def _top_crack(d, name, u, kinds="tail"):
    """Riss quer über den Rücken (Schwanz)."""
    q = along(d, kinds, u)
    zt = q["h"] / 2 + 0.012
    a = vadd(q["pos"], R(q["a"], (-0.12, -0.34 * q["w"], zt)))
    m = vadd(q["pos"], R(q["a"], (0.1, 0.0, zt)))
    b = vadd(q["pos"], R(q["a"], (-0.08, 0.34 * q["w"], zt)))
    for k, (p, r) in enumerate(((a, m), (m, b))):
        part = d.beam(f"{name}{k}", p, r, 0.09, 0.04, "am", q["joint"])
        part.material = "Neon"


def meteor(d):
    # 1) Kleinstdetails weg (Platz schaffen)
    d.remove(lambda p: p.name.startswith(DROP))
    # 2) Glühende Risse: Flanken (3 je Seite), Schwanzrücken, Schenkel
    for i, u in enumerate((0.28, 0.62, 0.9)):
        for sd, s in SIDES:
            pts = ((-0.2, 0.3), (0.06, 0.08), (-0.1, -0.12), (0.12, -0.3)) if i != 1 else \
                  ((0.15, 0.32), (-0.08, 0.1), (0.1, -0.1))
            _flank_crack(d, f"crk{i}{sd}", u, s, pts=pts)
    for i, u in enumerate((0.3, 0.62)):
        _top_crack(d, f"tcrk{i}", u)
    for sd, s in SIDES:
        H, K = d.anchors[f"hip_{sd}"], d.anchors[f"knee_{sd}"]
        a = vadd(vlerp(H, K, 0.1), (0.05, s * 0.3, 0.0))
        b = vadd(vlerp(H, K, 0.8), (0.12, s * 0.28, 0.0))
        part = d.beam(f"lcrk{sd}", a, b, 0.08, 0.14, "am", f"LegUpper{sd}")
        part.material = "Neon"
    # 3) Meteor-Splitter an den Schultern: schräg nach hinten-aussen-oben, Glut-Spitze
    q = along(d, "body", 0.72)
    for sd, s in SIDES:
        start = vadd(q["pos"], R(q["a"], (-0.1, s * q["w"] * 0.4, q["h"] * 0.38)))
        curved_horn(d, f"shard{sd}", start, R(q["a"], (-0.3, s * 0.55, 0.78)), 1.1, 0.19, 2, 10, None, "gl", "am",
                    "gdd", q["joint"])
    # 3b) Glühender Meteor-Kristall auf dem Rücken (Schulterbereich) + Riss auf dem Schädel
    q = along(d, "body", 0.5)
    top = vadd(q["pos"], R(q["a"], (0.0, 0.0, q["h"] / 2 - 0.02)))
    for k, (dx, dy, hh, tx) in enumerate(((0.0, 0.0, 0.8, 0), (-0.22, 0.14, 0.55, 14), (0.2, -0.14, 0.5, -16))):
        d.add(f"crystal{k}", "pyramid", (0.3, 0.3, hh), vadd(top, R(q["a"], (dx, dy, hh / 2 - 0.02))),
              rot(pitch(q["a"]), roll(tx * 1.5), pitch(tx)), "am", q["joint"], material="Neon")
    hk = d.head
    for nm, size, at in (("hcrk0", (0.55, 0.06, 0.04), (0.5, 0.0, 0.67)), ("hcrk1", (0.06, 0.34, 0.04), (0.8, 0.0, 0.67))):
        hk.box(nm, size, at, "am", stretch=False).material = "Neon"
    for p in d.parts:                       # Platz im LOD: kleinere Zusatzblöcke nur bei detail=full
        if p.name in ("crystal1", "crystal2", "hcrk1", "tcrk10", "tcrk11") or p.name.startswith("lcrk"):
            p.lod = LOD_DETAIL
    # 4) Glühende Teile: Augen, Glut-Basis der Stacheln, Splitter-Spitzen, Lava im Maul
    for p in d.parts:
        if p.name.startswith(("eye", "shardL", "shardR")) and p.role == "am":
            p.material = "Neon"
        elif p.name.startswith("plate") and p.name.endswith("c"):
            p.material = "Neon"                                   # Glutansatz der Stacheln, etwas grösser
            p.size = (p.size[0] * 1.5, p.size[1] * 1.7, p.size[2] * 2.2)
        elif p.role == "p":
            p.material = "Neon"


RECIPE = derive(
    BASE, id="MeteorRex", palette=PAL,
    add_features=[
        C(back_plates, n=7, kinds=("tail", "body", "neck"), u_from=0.12, u_to=0.92, height=1.0, alternate=False,
          shape="spike", role="gdd", tip_role="am", peak=0.62, min_h=0.4),
    ],
    extras=[meteor],
)


def build():
    return assemble(RECIPE)
