"""Gigantopithecus blacki – Riesenaffe, Pleistozän Südostasiens (ca. 2 Mio. – 300 000 Jahre), aufgerichtet
rund 3 m gross, Verwandter des Orang-Utans. Look angelehnt an ARK (aufrechter "Bigfoot"-Riese), eigenes Block-Design.

Formmerkmale (Silhouette von der Seite sofort lesbar):
- aufrecht-gebückter Zweibeiner: Rumpf leicht nach vorne geneigt, mächtiger Nacken-/Schulterbuckel
- sehr breite, runde Schultern; lange, dicke Arme hängen vor dem Körper, Hände fast am Boden
- kurze, kräftige Beine mit grossen, flachen Füssen (Sohlengänger)
- heller Brustfleck, zotteliges orange-rotes Fell (Fellzotteln an Armen, Flanken, Rücken, Schenkeln)
- grosser Kopf weit vorne unter dem Buckel: dunkles nacktes Gesicht, schwerer Überaugenwulst,
  Backenwülste, Bart, Haarkappe mit Scheitelkamm, vorstehendes Maul
Bauplan Ornithopod (Zweibeiner-Plan; Arme über arms() mit ArmUpperL/R, ArmLowerL/R, Hand an ArmLower)."""
from lib import *

PAL = palette(
    (0.72, 0.34, 0.13),            # g  orange-rotes Fell
    light=(0.88, 0.52, 0.22),      # gl helle Fellspitzen, Brust
    dark=(0.46, 0.19, 0.08),       # gd dunkle Fellsträhnen
    darker=(0.25, 0.13, 0.08),     # gdd tiefe Schatten, Augenhöhlen, Nägelbetten
    belly=(0.34, 0.27, 0.24),      # b  dunkle nackte Haut: Gesicht, Sohlen
    belly_dark=(0.22, 0.17, 0.15), # bd Lippen, Nase, Backenwülste, Hände, Fingerglieder
    mouth=(0.72, 0.36, 0.38),
    teeth=(0.95, 0.92, 0.82),
    eye=(0.42, 0.25, 0.12),
)

# Wirbelsäule von Hand: kurzer Steiss (Tail1), fast senkrechter Rumpf (3 Segmente), kurzer Hals nach vorne
SPINE_PTS = [(-0.84, 1.6), (-0.45, 1.78), (-0.18, 2.34), (0.12, 2.84), (0.45, 3.2), (0.9, 3.32)]
SPINE_WH = [(0.95, 0.72), (1.5, 1.3), (1.62, 1.36), (2.0, 1.18), (0.86, 0.82)]
SHOULDER = (0.38, 1.02, 2.98)


def ape_head(d, scale=0.95, tilt=0.0, jaw_open=8.0):
    """Grosser Menschenaffen-Kopf: Haarkappe + Scheitelkamm, flaches helles Gesicht, schwerer Überaugenwulst,
    Backenwülste, breite Nase, vorstehendes Maul mit Eckzähnen, Backen- und Kinnbart, kleine Ohren."""
    hk = HeadKit(d, None, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=0.7, at_offset=(-0.12, 0.0, -0.12),
                 head_pivot=(-0.1, 0.0, 0.2))
    hk.box("cran", (0.74, 0.8, 0.74), (0.0, 0, 0.42), "g")
    hk.box("cap", (0.62, 0.86, 0.2), (0.04, 0, 0.84), "gl")
    hk.box("crest", (0.52, 0.22, 0.16), (-0.04, 0, 0.98), "gd")
    hk.box("nape", (0.3, 0.7, 0.5), (-0.36, 0, 0.5), "gd")
    hk.box("face", (0.14, 0.62, 0.56), (0.4, 0, 0.42), "b")
    hk.box("browridge", (0.22, 0.76, 0.14), (0.5, 0, 0.67), "bd")
    hk.box("brow2", (0.12, 0.5, 0.06), (0.56, 0, 0.75), "gdd", lod=LOD_DETAIL)
    hk.box("muzzle", (0.32, 0.52, 0.32), (0.58, 0, 0.18), "b")
    hk.box("nose", (0.1, 0.26, 0.16), (0.53, 0, 0.42), "bd")
    hk.box("lipU", (0.08, 0.46, 0.08), (0.75, 0, 0.05), "bd")
    hk.box("roof", (0.5, 0.42, 0.04), (0.5, 0, -0.01), "p")
    for side, s in SIDES:
        hk.box(f"sock{side}", (0.06, 0.22, 0.16), (0.47, 0.17 * s, 0.54), "gdd", stretch=False)
        hk.box(f"eye{side}", (0.06, 0.15, 0.11), (0.485, 0.17 * s, 0.54), "am", stretch=False)
        hk.box(f"pup{side}", (0.07, 0.06, 0.08), (0.495, 0.17 * s, 0.54), "k", stretch=False)
        hk.box(f"shine{side}", (0.075, 0.03, 0.03), (0.5, 0.2 * s, 0.57), "w", stretch=False, lod=LOD_DETAIL)
        hk.set_anchor(f"eye_{side}", (0.47, 0.17 * s, 0.54), stretch=False)
        hk.box(f"nos{side}", (0.05, 0.08, 0.06), (0.59, 0.07 * s, 0.37), "k", lod=LOD_DETAIL)
        # Backenwulst (Orang-Utan-Flansch) + Backenbart
        hk.box(f"flange{side}", (0.14, 0.24, 0.7), (0.36, 0.42 * s, 0.42), "bd")
        hk.box(f"beard{side}", (0.36, 0.16, 0.5), (0.14, 0.44 * s, 0.22), "g")
        hk.box(f"beardt{side}", (0.22, 0.12, 0.22), (0.16, 0.46 * s, -0.08), "gd", lod=LOD_DETAIL)
        hk.box(f"ear{side}", (0.12, 0.06, 0.16), (0.0, 0.42 * s, 0.5), "bd")
        hk.pyramid(f"canU{side}", (0.06, 0.06, 0.13), (0.7, 0.15 * s, -0.04), "w", rot_=flip_down())
        blunt_teeth(hk, f"molU{side}", 0.4, 0.56, 2, 0.17 * s, -0.03, size=0.07)
    hk.box("jaw", (0.64, 0.54, 0.18), (0.38, 0, -0.1), "b", jaw=True)
    hk.box("chin", (0.14, 0.48, 0.2), (0.72, 0, -0.1), "bd", jaw=True)
    hk.box("jawbeard", (0.56, 0.66, 0.16), (0.28, 0, -0.26), "g", jaw=True)
    hk.box("chinbeard", (0.24, 0.4, 0.22), (0.6, 0, -0.3), "gd", jaw=True)
    hk.box("jawin", (0.54, 0.42, 0.04), (0.4, 0, 0.005), "pd", jaw=True)
    hk.box("tongue", (0.34, 0.26, 0.05), (0.4, 0, 0.035), "p", jaw=True)
    for side, s in SIDES:
        hk.pyramid(f"canL{side}", (0.06, 0.06, 0.11), (0.66, 0.13 * s, 0.06), "w", jaw=True)
    hk.box("throat", (0.5, 0.66, 0.4), (-0.1, 0, -0.16), "g", j=hk.parent, stretch=False)
    hk.set_anchor("skull_top", (0.0, 0, 1.0), stretch=False)
    return hk


def torso(d):
    """Nacken-/Schulterbuckel, Trapezmuskeln, Brust, runder Bauch, Gesäss, Fellzotteln an Rücken und Flanken."""
    # Buckel hinter dem Kopf (höchster Punkt der Rückenlinie) + Trapezmuskeln zu den Schultern
    d.box("hump", (1.0, 1.4, 0.66), (-0.1, 0, 3.48), "g", rot=pitch(-30))
    d.box("humpfur", (0.78, 1.0, 0.14), (-0.22, 0, 3.8), "gd", rot=pitch(-30))
    d.box("humptuft", (0.4, 0.6, 0.14), (-0.02, 0, 3.86), "gl", rot=pitch(-24), lod=LOD_DETAIL)
    for side, s in SIDES:
        d.box(f"trap{side}", (0.85, 0.7, 0.42), (0.2, 0.62 * s, 3.32), "g", rot=rot(pitch(-20), roll(-24 * s)))
        d.box(f"trapfur{side}", (0.6, 0.5, 0.1), (0.12, 0.66 * s, 3.54), "gl", rot=rot(pitch(-20), roll(-24 * s)), lod=LOD_DETAIL)
        # Brustmuskeln (heller)
        d.box(f"pec{side}", (0.3, 0.62, 0.5), (0.66, 0.36 * s, 2.72), "gl", rot=pitch(-42))
        # Flankenzotteln (hängen nach unten)
        for i, (x, z) in enumerate(((-0.2, 2.28), (0.12, 2.74))):
            d.box(f"shag{side}{i}", (0.6, 0.12, 0.62), (x, (0.78 + 0.06 * i) * s, z), "gd" if i else "g",
                  rot=rot(pitch(-28), roll(6 * s)))
        # Rückenzotteln
        d.box(f"bfur{side}", (0.2, 0.5, 0.7), (-0.62, 0.32 * s, 2.92), "gd", rot=pitch(-30))
        # Gesäss
        d.box(f"glute{side}", (0.6, 0.62, 0.6), (-0.74, 0.34 * s, 1.8), "g", rot=pitch(-20))
    # runder Bauch
    d.box("belly", (0.5, 1.0, 0.78), (0.4, 0, 2.02), "gl", rot=pitch(-8))
    d.box("navel", (0.06, 0.12, 0.08), (0.65, 0, 1.98), "bd", rot=pitch(-8), lod=LOD_DETAIL)
    d.box("bellyfur", (0.14, 1.12, 0.16), (0.2, 0, 1.56), "gd", rot=pitch(-28))
    d.box("backfur", (0.22, 0.9, 1.0), (-0.92, 0, 2.38), "g", rot=pitch(-26))
    d.box("tailfur", (0.32, 0.7, 0.4), (-0.86, 0, 1.5), "gd", "Tail1")


def ape_limbs(d):
    """Schultern, Fellärmel, grosse Hände mit Fingern, dicke Fellschenkel, helle Sohlen."""
    for side, s in SIDES:
        S = d.joints[f"ArmUpper{side}"].pivot
        E = d.anchors[f"elbow_{side}"]
        W = d.anchors[f"hand_{side}"]
        ua, la = f"ArmUpper{side}", f"ArmLower{side}"
        # runde Schulter (Deltamuskel) + Fellärmel
        d.box(f"delt{side}", (0.72, 0.6, 0.66), vadd(S, (-0.02, 0.06 * s, -0.06)), "g", ua)
        d.box(f"deltfur{side}", (0.5, 0.2, 0.5), vadd(S, (-0.06, 0.36 * s, -0.12)), "gd", ua, lod=LOD_DETAIL)
        d.beam(f"sleeve{side}", vlerp(S, E, 0.25), vlerp(S, E, 0.95), 0.62, 0.66, "g", ua)
        d.beam(f"fsleeve{side}", vlerp(E, W, 0.05), vlerp(E, W, 0.7), 0.5, 0.54, "g", la)
        # hängende Fellsträhnen hinter Ober- und Unterarm
        for k in range(2):
            t = 0.3 + 0.4 * k
            d.box(f"uhair{side}{k}", (0.2, 0.44, 0.48), vadd(vlerp(S, E, t), (-0.3, 0.04 * s, -0.12)),
                  "gd" if k else "g", ua, rot=pitch(-18))
            d.box(f"fhair{side}{k}", (0.18, 0.36, 0.42), vadd(vlerp(E, W, t * 0.9), (-0.26, 0.03 * s, -0.08)),
                  "g" if k else "gd", la, rot=pitch(-14))
        d.box(f"elbfur{side}", (0.3, 0.46, 0.3), vadd(E, (-0.2, 0, -0.05)), "gd", la, lod=LOD_DETAIL)
        # grosse Hand: Handrücken, Handfläche, 4 gekrümmte Finger, Daumen
        d.box(f"palm{side}", (0.34, 0.42, 0.44), vadd(W, (0.02, 0, -0.2)), "bd", la)
        d.box(f"palmin{side}", (0.06, 0.34, 0.36), vadd(W, (-0.16, 0, -0.2)), "b", la, lod=LOD_DETAIL)
        for k in range(4):
            dy = (-0.15 + 0.1 * k)
            d.box(f"fing{side}{k}", (0.12, 0.09, 0.28), vadd(W, (0.1, dy, -0.5)), "bd", la, rot=pitch(15))
            d.box(f"nail{side}{k}", (0.05, 0.07, 0.06), vadd(W, (0.04, dy, -0.63)), "w", la, lod=LOD_DETAIL)
        d.box(f"thumb{side}", (0.1, 0.09, 0.22), vadd(W, (0.18, 0.22 * s, -0.32)), "bd", la, rot=roll(-20 * s))
        # Beine: dicke Fellschenkel, Wadenfell, helle Fusssohlen
        for p in d.parts:
            if p.joint == f"LegUpper{side}" and p.name.startswith(("thighU", "thighD")):
                k = 0.55 if p.name.startswith("thighU") else 0.8
                p.size = (p.size[0] * k, p.size[1], p.size[2])
        hip, knee, ank = d.anchors[f"hip_{side}"], d.anchors[f"knee_{side}"], d.anchors[f"ankle_{side}"]
        d.box(f"thighfur{side}", (0.5, 0.12, 0.6), vadd(vlerp(hip, knee, 0.45), (-0.04, 0.37 * s, 0.0)), "g",
              f"LegUpper{side}")
        d.box(f"thighback{side}", (0.16, 0.5, 0.6), vadd(vlerp(hip, knee, 0.5), (-0.36, 0.0, -0.05)), "gd",
              f"LegUpper{side}", rot=pitch(-10))
        d.box(f"calffur{side}", (0.56, 0.6, 0.38), vadd(vlerp(knee, ank, 0.35), (-0.04, 0, 0.0)), "gd",
              f"LegLower{side}")
        F = d.anchors[f"footpt_{side}"]
        d.box(f"sole{side}", (0.86, 0.6, 0.05), vadd(F, (0.24, 0, -0.17)), "b", f"Foot{side}")
        d.box(f"bigtoe{side}", (0.26, 0.14, 0.14), vadd(F, (0.54, 0.3 * s, -0.08)), "bd", f"Foot{side}",
              rot=yaw(-25 * s))
    # nackte Haut an Händen und Füssen
    for p in d.parts:
        if p.name.startswith(("toe", "foot", "hand")):
            p.role = "bd"


RECIPE = dict(
    id="Gigantopithecus",
    plan="Ornithopod",
    # aufgerichtet ~3 m (Rex = 1.0): aufrecht etwa Rex-hoch gebaut, base_scale klein halten
    base_scale=0.85,
    palette=PAL,
    spine=dict(
        path=dict(pts=SPINE_PTS, wh=SPINE_WH, n_tail=1, n_body=3, n_neck=1),
        tail_joints=1, belly_from=1, hip_u=0.04, shoulder_u=0.85,
        stripes_on=(), scales_on=(), muscles_on=(),
    ),
    head=C(ape_head, scale=1.2, tilt=0, jaw_open=8),
    limbs=[
        C(biped_legs, hip=(-0.3, 0.5, 1.66), stride=(18, 0), scale=1.0, thick=1.35, thigh=1.05, shin=0.95,
          meta=0.4, knee=-32, ankle=16, foot="claw", toes=4, claws=False, dew=False, foot_len=1.3, toe_spread=1.4),
        C(arms, shoulder=SHOULDER, style="long", length=2.5, thick=2.3, claws=0, upper_a=-60, lower_a=-98,
          hand_a=0),
    ],
    features=[],
    extras=[torso, ape_limbs],
)


def build():
    return assemble(RECIPE)
