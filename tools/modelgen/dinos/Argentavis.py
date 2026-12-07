"""Argentavis magnificens – riesiger Greifvogel (Teratornithide), Miozän Argentiniens (ca. 6 Mio. Jahre),
Spannweite um 6–7 m. Formmerkmale: gewaltige ausgebreitete Schwingen mit gespreizten Handschwingen-"Fingern"
und weissem Deckfeder-Feld (Kondor-Look), nackter rötlicher Kopf und Hals, wuchtiger elfenbeinfarbener
Hakenschnabel, weisse flauschige Halskrause, kurzer Fächerschwanz, kräftige Greiffüsse mit Krallen.
Bauplan Avian (Flügel + Beine)."""
import math
from lib import *

PAL = palette(
    (0.20, 0.18, 0.19),            # g  Schwarzbraunes Gefieder
    light=(0.36, 0.33, 0.33),      # gl Federsäume, Beine
    dark=(0.12, 0.11, 0.12),       # gd Handschwingen
    darker=(0.07, 0.06, 0.07),     # gdd Federspitzen, Wachshaut
    belly=(0.94, 0.92, 0.88),      # b  weisse Halskrause + Deckfeder-Feld
    belly_dark=(0.78, 0.44, 0.38), # bd nackte rötliche Kopf-/Halshaut
    mouth=(0.86, 0.46, 0.46),
    teeth=(0.92, 0.86, 0.70),      # w  elfenbeinfarbener Schnabel, Krallen
    eye=(0.85, 0.22, 0.12),
)


def raptor_head(d, scale=0.7, tilt=-12.0, jaw_open=10.0, eye_size=0.75):
    """Kahler Greifvogel-Kopf: nackter Schädel (bd), Augenwulst, dunkle Wachshaut, langer hoher Schnabel mit
    steil nach unten gebogenem Haken, Unterschnabel, Hautlappen (Karunkeln) auf der Stirn."""
    hk = HeadKit(d, None, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=0.6, at_offset=(-0.04, 0.0, -0.06),
                 head_pivot=(0.0, 0.0, 0.1))
    hk.box("cran", (0.66, 0.56, 0.54), (0.12, 0, 0.32), "bd")
    hk.box("crantop", (0.4, 0.36, 0.06), (0.1, 0, 0.62), "p")
    hk.box("nape", (0.3, 0.5, 0.42), (-0.22, 0, 0.28), "bd")
    for k in range(3):
        hk.box(f"wart{k}", (0.12, 0.14, 0.08), (0.18 + 0.16 * k, 0, 0.64 - 0.03 * k), "p", lod=LOD_DETAIL,
               uniform=True)
    hk.box("cere", (0.3, 0.42, 0.34), (0.58, 0, 0.32), "gdd")
    hk.box("beak", (0.5, 0.36, 0.34), (0.96, 0, 0.32), "w")
    hk.box("beaktop", (0.62, 0.2, 0.06), (0.92, 0, 0.5), "w")
    hk.box("hook", (0.22, 0.28, 0.34), (1.26, 0, 0.22), "w", rot_=pitch(-28))
    hk.box("hooktip", (0.12, 0.18, 0.2), (1.32, 0, 0.04), "gdd", rot_=pitch(-50))
    hk.box("roof", (0.9, 0.28, 0.04), (0.85, 0, 0.14), "p")
    for side, s in SIDES:
        eye(hk, side, s, 0.3, 0.42, 0.28, eye_size)
        hk.box(f"browr{side}", (0.36, 0.12, 0.1), (0.34, 0.26 * s, 0.56), "gdd")
        hk.box(f"nos{side}", (0.12, 0.04, 0.07), (0.66, 0.21 * s, 0.38), "k", lod=LOD_DETAIL)
        hk.box(f"gape{side}", (0.55, 0.04, 0.05), (0.85, 0.18 * s, 0.17), "gdd", lod=LOD_DETAIL)
        hk.box(f"jowl{side}", (0.3, 0.06, 0.26), (0.05, 0.29 * s, 0.24), "bd")
    hk.box("jaw", (0.9, 0.3, 0.12), (0.72, 0, 0.08), "w", jaw=True)
    hk.box("jawbase", (0.4, 0.34, 0.12), (0.3, 0, 0.06), "bd", jaw=True)
    hk.box("jawin", (0.85, 0.22, 0.04), (0.75, 0, 0.15), "pd", jaw=True)
    hk.box("tongue", (0.5, 0.14, 0.05), (0.62, 0, 0.17), "p", jaw=True)
    hk.box("throat", (0.42, 0.4, 0.3), (-0.08, 0, -0.08), "bd", j=hk.parent, stretch=False)
    hk.set_anchor("skull_top", (0.1, 0, 0.65), stretch=False)
    return hk


def ruff(d):
    """Weisse Halskrause: zwei Ringe flauschiger Federblöcke um den Halsansatz; der Hals darüber ist nackt."""
    for p in d.parts:
        if p.joint == "Neck2" and p.name.startswith("s") and p.role in ("g", "gd"):
            p.role = "bd"
    q = along(d, ("neck",), 0.12)
    fr = Frame(q["pos"], pitch(q["a"]))
    w, h = q["w"], q["h"]
    for k in range(8):
        ang = k * 45.0
        off = mvec_roll(ang, (0, 0, 1))
        d.box(f"ruff{k}", (0.36, 0.34, 0.24), (0.0, off[1] * (w / 2 + 0.06), off[2] * (h / 2 + 0.06)), "b",
              q["joint"], frame=fr, rot=roll(ang))
    q2 = along(d, ("neck",), 0.38)
    f2 = Frame(q2["pos"], pitch(q2["a"]))
    for k in range(4):
        ang = 45.0 + k * 90.0
        off = mvec_roll(ang, (0, 0, 1))
        d.box(f"ruffo{k}", (0.24, 0.26, 0.18), (0.08, off[1] * (q2["w"] / 2 + 0.04), off[2] * (q2["h"] / 2 + 0.04)),
              "b", q2["joint"], frame=f2, rot=roll(ang), lod=LOD_DETAIL)


def mvec_roll(ang, v):
    """Dreht v um die X-Achse (roll)."""
    r = roll(ang)
    return tuple(r[i][0] * v[0] + r[i][1] * v[1] + r[i][2] * v[2] for i in range(3))


def tail_fan(d):
    """Kurzer breiter Fächerschwanz aus 7 Steuerfedern + helle Säume."""
    q = along(d, "tail", 0.35)
    base = q["pos"]
    for i in range(7):
        t = (i - 3) / 3.0
        ang = 180 + 0.0
        L = 1.1 - 0.12 * abs(t)
        end = vadd(base, (-L, t * 0.75, -0.08 * abs(t) - 0.1))
        d.beam(f"rect{i}", base, end, 0.24, 0.05, "g" if i % 2 == 0 else "gd", q["joint"])
        if i % 2 == 0:
            tip = vadd(end, (-0.15, t * 0.1, -0.01))
            d.beam(f"rectt{i}", end, tip, 0.22, 0.055, "gdd", q["joint"], lod=LOD_DETAIL)


def primaries(d):
    """Gespreizte Handschwingen ("Finger") an der Flügelspitze – typisch für grosse Segler."""
    for side, s in SIDES:
        tip, wr = d.anchors[f"wing_tip_{side}"], d.anchors[f"wrist_{side}"]
        od = vsub(tip, wr)
        n = vlen(od)
        od = vmul(od, 1.0 / n)
        for k in range(5):
            th = math.radians(4 + 13 * k)
            base = vadd(vadd(tip, vmul(od, -0.35 - 0.05 * k)), (-0.28 * k, 0, 0))
            L = 0.95 - 0.08 * k
            end = vadd(base, vadd(vmul(od, L * math.cos(th)), (-L * math.sin(th), 0, -0.04 * k)))
            d.beam(f"prim{side}{k}", base, end, 0.2, 0.04, "gd" if k % 2 else "gdd", f"WingTip{side}")


def body_plumage(d):
    """Federsäume an Brust und Flanken, gefiederte "Hosen" an den Oberschenkeln, nackte graue Läufe."""
    for i in range(3):
        q = along(d, ("body",), 0.15 + 0.32 * i)
        fr = Frame(q["pos"], pitch(q["a"]))
        for side, s in SIDES:
            d.box(f"flank{side}{i}", (0.5, 0.06, q["h"] * 0.45), (-0.05, s * (q["w"] / 2 + 0.02), -q["h"] * 0.12),
                  "gl" if i == 1 else "g", q["joint"], frame=fr, rot=pitch(-14))
    for side, s in SIDES:
        hip = d.anchors[f"hip_{side}"]
        d.box(f"pants{side}", (0.55, 0.42, 0.5), vadd(hip, (0.02, s * 0.04, -0.2)), "g", f"LegUpper{side}")
        d.box(f"pantsf{side}", (0.4, 0.34, 0.22), vadd(hip, (-0.08, s * 0.05, -0.52)), "gd", f"LegUpper{side}")
    for p in d.parts:
        if p.name[:4] in ("meta", "foot") or p.name.startswith("toe"):
            p.role = "gl"


RECIPE = dict(
    id="Argentavis",
    plan="Avian",
    # Riesenvogel (Spannweite ~7 m): breiter als der Rex lang ist hoch
    base_scale=0.8,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=2, n_body=3, n_neck=2, tail_len=0.7, body_len=2.0, neck_len=1.0, hip_x=-0.8,
                        back_z=2.2, body_rise=0.35, body_curve=1.0, body_arch=0.1, body_w=1.25, body_h=1.25,
                        tail_base=0.6, tail_end=0.4, tail_lift=-0.15, tail_bend=1.0, neck_angle=55, neck_bend=-38,
                        neck_w=0.62, neck_end=0.42),
        tail_joints=1, neck_joints=2, belly_from=2, hip_u=0.3, shoulder_u=0.78,
        stripes_on=(), scales_on=(), muscles_on=("body",),
    ),
    head=C(raptor_head, scale=0.85, tilt=-10, jaw_open=10),
    limbs=[
        C(wings, style="feather", span=4.0, chord=1.55, sweep=4, dihedral=14, wrist=0.4, claws=0, bone=0.16,
          feather_count=8, roles=dict(bone="g", feather="g", feather2="gd", tip="gdd", covert="b", edge="gl")),
        C(biped_legs, stride=(14, -8), scale=0.8, thick=0.95, thigh=0.9, shin=0.9, meta=0.85, foot="claw", toes=3,
          dew=True, foot_len=1.15, toe_spread=1.3),
    ],
    features=[],
    extras=[ruff, tail_fan, primaries, body_plumage],
)


def build():
    return assemble(RECIPE)
