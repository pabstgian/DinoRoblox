"""Mapusaurus – Rudeljaeger Suedamerikas (Carcharodontosaurier): lachsrosa-terrakotta mit dunklen Tigerstreifen.
Bauplan BigTheropod. Form-Merkmale gegenueber den Verwandten:
- Kopf HOCH, SCHMAL und lang (Messer-Profil), mit gezacktem Nasenkamm-Saum: eine Saegezahn-Reihe auf dem
  Schnauzenruecken von der Nase bis zu den Brauen (Giganotosaurus: flacher Kopf mit Brauenkaemmen;
  Carcharodontosaurus: riesiger Kastenschaedel; Allosaurus: Augenhoerner; Acrocanthosaurus: Doppelleiste)
- durchgehender Hautkamm aus kurzen, flachen Zacken (duenne Hautlappen, keine Stachel-Pyramiden wie bei
  Giganotosaurus) vom Nacken ueber Ruecken bis zur Schwanzmitte; Acrocanthosaurus hat stattdessen einen
  dicken runden Muskelkamm
- schlanker Rumpf, aber kraeftige Beine; Schwanz an der Basis dick, leicht angehoben (kein Strich-Schwanz)
- mittellanger, leicht schraeger Hals, Kopf etwas ueber Rueckenhoehe
- quer laufende Tigerstreifen ueber Ruecken und Schwanz (Rudel-Muster)."""
from lib import *

PAL = palette(
    (0.86, 0.56, 0.44),            # g  Lachsrosa-Terrakotta
    light=(0.96, 0.74, 0.62),
    dark=(0.36, 0.18, 0.15),       # gd Tigerstreifen / Hautkamm
    darker=(0.22, 0.11, 0.10),
    belly=(0.98, 0.91, 0.78),
    mouth=(0.78, 0.34, 0.40),
    eye=(0.55, 0.85, 0.30),
)


def saw_snout(d):
    """Gezackter Nasenkamm-Saum auf dem Schnauzenruecken + raue Brauenwuelste."""
    hk = d.head
    hk.box("ncrest", (1.25, 0.08, 0.1), (1.12, 0, 0.5), "gd")
    xs = (0.62, 0.82, 1.02, 1.22, 1.42, 1.62)
    for k, x in enumerate(xs):
        h = 0.2 if k in (1, 2) else 0.15
        hk.pyramid(f"saw{k}", (0.16, 0.06, h), (x, 0, 0.55 + h / 2), "gdd", rot_=pitch(18))
    for side, s in SIDES:
        hk.box(f"fbrow{side}", (0.42, 0.14, 0.1), (0.5, 0.3 * s, 0.7), "gdd", stretch=False)
        for k, x in enumerate((0.8, 1.15)):
            hk.box(f"fcheek{side}{k}", (0.14, 0.05, 0.07), (x, 0.375 * s, 0.14), "gdd", lod=LOD_DETAIL)


def skin_crest(d):
    """Durchgehender heller Hautsaum (ueberlappende Lappen) mit dunkler Saegezahn-Kante, vom Hinterkopf ueber
    Nacken und Ruecken bis zur Schwanzwurzel; am hoechsten ueber den Schultern."""
    pts = [("neck", u) for u in (0.15, 0.5, 0.85)] + [("body", u) for u in (0.08, 0.3, 0.52, 0.74, 0.95)] + \
          [("tail", u) for u in (0.96, 0.86, 0.76)]
    hs = (0.36, 0.44, 0.5, 0.52, 0.5, 0.45, 0.4, 0.34, 0.27, 0.2, 0.14)
    for k, ((kind, u), h) in enumerate(zip(pts, hs)):
        q = along(d, kind, u)
        fr = Frame(q["pos"], pitch(q["a"]))
        z0 = q["h"] / 2 - 0.03
        d.box(f"crest{k}", (0.56, 0.05, h), (0.0, 0, z0 + h / 2), "gl", q["joint"], frame=fr)
        d.pyramid(f"crtip{k}", (0.24, 0.06, 0.18), (0.06, 0, z0 + h + 0.06), "gd", q["joint"], rot=pitch(22),
                  frame=fr)


def tiger_stripes(d):
    """Quer laufende dunkle Streifen ueber Ruecken und Flanken."""
    pts = [("body", 0.85), ("body", 0.62), ("body", 0.38), ("body", 0.15), ("tail", 0.9), ("tail", 0.75),
           ("tail", 0.6), ("tail", 0.45), ("tail", 0.3)]
    for k, (kind, u) in enumerate(pts):
        q = along(d, kind, u)
        fr = Frame(q["pos"], pitch(q["a"]))
        d.box(f"tstripe{k}", (0.1, q["w"] + 0.04, q["h"] * 0.62), (0, 0, q["h"] * 0.2), "gd", q["joint"], frame=fr)


RECIPE = dict(
    id="Mapusaurus",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=4.2, body_len=2.45, neck_len=1.05, hip_x=-1.05,
                        back_z=2.3, body_rise=0.16, body_curve=1.4, body_w=0.96, body_h=1.06, tail_base=0.86,
                        tail_end=0.14, tail_lift=0.4, tail_bend=1.4, tail_flat=1.12, neck_angle=30, neck_bend=-8,
                        neck_w=0.7, neck_end=0.6),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.86, scales_on=(),
    ),
    head=C(theropod_head, scale=0.98, snout=1.28, width=0.62, height=1.08, tilt=-6, jaw_open=16, teeth=True,
           brow_horns=None, bumps=0, nose_ridge=False),
    limbs=[
        C(arms, style="short", length=0.8, thick=0.85, claws=3),
        C(biped_legs, stride=(24, -14), foot="claw", toes=3, dew=True, thick=1.05, scale=1.06, shin=1.05),
    ],
    features=[],
    extras=[saw_snout, skin_crest, tiger_stripes],
)


def build():
    return assemble(RECIPE)
