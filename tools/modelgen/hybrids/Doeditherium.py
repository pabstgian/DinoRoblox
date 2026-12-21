"""Doeditherium – Hybrid aus Doedicurus und Megatherium (Stärke: Panzer-Faultier, Verteidigung steigt bei
Treffern). Bauplan Ornithopod (aufgerichtet auf zwei Beinen, Arme über arms()).

Konzept: "Schildkröten-Faultier": ein aufgerichtetes Riesenfaultier, das den hohen Kuppelpanzer des
Glyptodonten wie einen Rucksack-Schild auf dem Rücken trägt. Der kurze, dicke Stützschwanz ist aus
Knochenringen gepanzert und endet am Boden in der Stachel-Morgenstern-Keule. Vorne die langen Fellarme mit
den drei Sichelkrallen, auf dem Faultierkopf die Knochenkappe des Doedicurus.

Eltern-Merkmale:
- Doedicurus: hoher Kuppelpanzer aus gestuften Schichten mit Rosetten-Platten (helle Mitte, dunkler Rand),
  dunkler Panzersaum, helle Scheitelplatten, Schwanz aus Knochenringen, Keule mit grossen Knochenstacheln,
  Knochenkappe auf dem Kopf, Sandbraun.
- Megatherium: aufgerichteter Birnen-Rumpf, breite Hüftpolster, kurzer Hals, stumpfer Faultierkopf mit
  tiefem Unterkiefer, Greiflippe und Augenmaske, lange Arme mit Fellmantel und drei riesigen Sichelkrallen,
  Krallenfüsse, graubraunes Fell, Stativ-Haltung mit dem Schwanz am Boden.
Hybrid-Eigenheit: der Kuppelpanzer sitzt senkrecht auf dem aufrechten Rücken (Schildkröte auf zwei Beinen),
der Stützschwanz wird zur Morgenstern-Keule – Silhouette: Buckel-Schild hinten, Krallen vorne.
Palette: graubraunes Faultierfell, heller Sand-Panzer mit dunklen Rosetten und Knochen-Stacheln.
Unterschied zu Apatotherium: kurzer Hals, kurzer Keulenschwanz, Panzer statt Hautlappen.
"""
from lib import *
from hybrids._q4_tools import autolod, diet, mod, drop

DOE = mod("Doedicurus")
MEG = mod("Megatherium")

SPINE_PTS = [(-2.45, 0.5), (-2.02, 0.45), (-1.58, 0.45), (-1.16, 0.56), (-0.8, 0.8),    # Keulenschwanz am Boden
             (-0.45, 1.25), (-0.12, 2.05), (0.15, 2.78), (0.36, 3.35),                  # aufrechter Rumpf
             (0.62, 3.72)]                                                            # kurzer Hals
SPINE_WH = [(0.36, 0.34), (0.42, 0.4), (0.5, 0.46), (0.6, 0.55), (0.74, 0.68),
            (1.75, 1.7), (1.6, 1.5), (1.25, 1.15),
            (0.72, 0.72)]


def capped_head(d, scale=1.15, tilt=-8.0, jaw_open=8.0):
    """Faultierkopf (Megatherium) mit der Knochenkappe des Doedicurus."""
    hk = MEG.sloth_head(d, scale=scale, tilt=tilt, jaw_open=jaw_open)
    hk.box("bonecap", (0.6, 0.62, 0.1), (0.15, 0, 0.66), "gdd")
    for k, (x, y) in enumerate(((0.02, 0.15), (0.02, -0.15), (0.28, 0.15), (0.28, -0.15))):
        hk.box(f"capp{k}", (0.2, 0.2, 0.05), (x, y, 0.72), "gl", lod=LOD_DETAIL)
    return hk


def back_shield(d):
    """Kuppelpanzer auf dem aufrechten Rücken: gestufte Schichten im Rumpf-Rahmen (lokal z = Rückenseite),
    abwechselnd helle Schichten und dunkle Ringe, dunkler Saum, Rosetten an den Flanken, Scheitelplatten."""
    q = along(d, ("body",), 0.42)
    fr = Frame(q["pos"], pitch(q["a"]))
    L = 2.55
    layers = ((L, 2.42, 0.46, 0.08, "gl"), (L - 0.12, 2.4, 0.36, 0.48, "gl"), (L - 0.4, 2.1, 0.3, 0.8, "gd"),
              (L - 0.85, 1.7, 0.26, 1.07, "gl"), (L - 1.4, 1.14, 0.18, 1.28, "gd"))
    for k, (lx, wy, hz, z, role) in enumerate(layers):
        d.box(f"shell{k}", (lx, wy * 0.86, hz), (0, 0, z), role, "Body", frame=fr)
        d.box(f"shellw{k}", (lx * 0.86, wy, hz * 0.98), (0, 0, z), role, "Body", frame=fr)
    d.box("rim", (L + 0.05, 2.26, 0.1), (0, 0, -0.18), "gdd", "Body", frame=fr)
    d.box("rimw", (L * 0.86, 2.52, 0.1), (0, 0, -0.18), "gdd", "Body", frame=fr)
    rows = ((0.08, 1.225, 0.0), (0.48, 1.215, 0.5))
    n = 5
    span = L * 0.86 - 0.5
    for r, (z, y, off) in enumerate(rows):
        for i in range(n - (1 if off else 0)):
            x = -span / 2 + span * (i + off) / (n - 1)
            for side, s in SIDES:
                d.box(f"ros{r}{i}{side}", (0.4, 0.05, 0.27), (x, s * y, z), "gd", "Body", frame=fr)
                d.box(f"rosc{r}{i}{side}", (0.18, 0.06, 0.12), (x, s * (y + 0.01), z), "b", "Body", frame=fr,
                      lod=LOD_DETAIL)
    for i in range(3):
        d.box(f"crown{i}", (0.34, 0.34, 0.06), (-0.42 + 0.42 * i, 0, 1.4), "b", "Body", frame=fr)


def trim_fur(d):
    """Rückenfell des Faultiers liegt unter dem Panzer: weglassen (spart Teile)."""
    drop(d, "backfur", "fur", "haunchst")


PAL = palette(
    (0.47, 0.39, 0.31),            # g  graubraunes Faultierfell (Megatherium)
    light=(0.74, 0.62, 0.42),      # gl heller Sand-Panzer (Doedicurus)
    dark=(0.36, 0.27, 0.17),       # gd Panzerringe, Rosetten, dunkles Fell
    darker=(0.18, 0.13, 0.09),     # gdd Panzersaum, Kopfkappe, Augenmaske
    belly=(0.88, 0.82, 0.68),      # b  Knochen: Keulenstacheln, Rosetten-Mitten, Bauch
    belly_dark=(0.64, 0.56, 0.43),
    mouth=(0.78, 0.46, 0.46),
    teeth=(0.93, 0.89, 0.80),      # w  Krallen (elfenbein)
    eye=(0.48, 0.30, 0.14),
)

RECIPE = dict(
    id="Doeditherium",
    plan="Ornithopod",
    base_scale=1.05,
    palette=PAL,
    spine=dict(
        path=dict(pts=SPINE_PTS, wh=SPINE_WH, n_tail=5, n_body=3, n_neck=1),
        tail_joints=3, belly_from=99, hip_u=0.1, shoulder_u=0.84, stripes_on=(), scales_on=(), muscles_on=(),
    ),
    head=C(capped_head, scale=1.15, tilt=-8, jaw_open=8),
    limbs=[
        C(biped_legs, hip=(-0.35, 0.62, 1.15), stride=(14, -6), scale=0.95, thick=1.55, thigh=0.75, shin=0.7,
          meta=0.45, knee=-35, ankle=45, foot="claw", toes=3, dew=False, foot_len=1.25, toe_spread=1.3),
        C(arms, shoulder=(0.3, 0.62, 2.95), style="long", length=2.3, thick=1.9, claws=3, claw_len=2.3,
          upper_a=-55, lower_a=-18, hand_a=-35),
    ],
    features=[C(club_tail, size=0.78, role="gl", knob_role="gd", handle=False)],
    extras=[MEG.pear_body, trim_fur, MEG.arm_fur, MEG.ruff, back_shield, DOE.tail_rings, DOE.mace,
            diet(248), autolod(158)],
)


def build():
    return assemble(RECIPE)
