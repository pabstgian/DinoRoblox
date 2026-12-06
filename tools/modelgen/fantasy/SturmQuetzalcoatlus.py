"""Sturm-Quetzalcoatlus (Fantasy, Thema Sturm) – Basis Quetzalcoatlus.

Gleiche Form, aber Gewitterwolken-Palette (Schiefer, Wolkenweiss, Nachtblau) mit gelben Neon-Blitzen auf den
Flügeln, Neon-Spitzen entlang des Halses, grösserem Kamm und leuchtenden Funken auf dem Körper.
"""
from lib import *

BASE = load_recipe("Quetzalcoatlus")

PAL = palette(
    (0.40, 0.48, 0.66),            # g  Gewitter-Schiefer
    light=(0.82, 0.88, 0.96),      # gl Wolkenweiss (Flughaut hell)
    dark=(0.22, 0.27, 0.52),       # gd Nachtblau: Streifen, Kamm, Flügelknochen
    darker=(0.09, 0.11, 0.26),     # gdd
    belly=(0.84, 0.88, 0.95),
    belly_dark=(0.58, 0.64, 0.78), # bd Schnabel: kaltes Grau-Blau
    mouth=(0.55, 0.42, 0.70),
    eye=(1.0, 0.93, 0.18),         # am Blitzgelb (Neon)
    teeth=(0.95, 0.97, 1.0),
)


def lightning_wings(d, span=5.0, chord=1.2, sweep=8, dihedral=14, wrist=0.4, n=6):
    """Zickzack-Blitz aus Neon-Balken auf jeder Flughaut (gleiche Flügel-Parameter wie das Basismodell)."""
    wl = span * wrist
    for side, s in SIDES:
        S = d.joints[f"Wing{side}"].pivot
        wf = Frame(S, rot(yaw(sweep * s), roll(dihedral * s)))
        pts = []
        for i in range(n):
            t = 0.1 + 0.8 * i / (n - 1)
            c = chord * max(0.12, (1 - t) ** 0.8)
            x = -0.15 * chord * t - c * (0.5 + 0.3 * (1 if i % 2 == 0 else -1))
            pts.append((x, t * span))
        for i in range(n - 1):
            (x0, y0), (x1, y1) = pts[i], pts[i + 1]
            jn = f"Wing{side}" if y0 < wl else f"WingTip{side}"
            d.beam(f"bolt{side}{i}", wf.p((x0, s * y0, 0.05)), wf.p((x1, s * y1, 0.05)), 0.12, 0.06, "am", jn,
                   up=wf.dir((0, 0, 1)), extend=0.08).material = "Neon"
        # Funkenspitze am äusseren Ende
        d.spike(f"bolttip{side}", 0.1, 0.22, wf.p((pts[-1][0], s * pts[-1][1], 0.05)), wf.dir((-0.4, s * 1, 0)),
                "am", f"WingTip{side}").material = "Neon"


RECIPE = derive(
    BASE, id="SturmQuetzalcoatlus", palette=PAL,
    add_features=[
        C(back_plates, n=6, kinds=("neck",), u_from=0.1, u_to=0.95, height=0.55, alternate=False, shape="spike",
          role="gl", tip_role="am", parts=3),
        C(spots, kinds=("body", "tail", "neck"), n=8, size=0.14, role="am", material="Neon", seed=11,
          lod=LOD_CORE),
    ],
    extras=[lightning_wings],
    head=C(pterosaur_head, scale=1.1, beak_len=1.8, width=1.0, height=1.0, tilt=-14, jaw_open=6,
           crest="back", crest_len=0.85, crest_h=0.95),
)


def build():
    return assemble(RECIPE)
