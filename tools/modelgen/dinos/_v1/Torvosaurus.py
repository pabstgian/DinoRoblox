"""Torvosaurus – der "wilde Echse", schwerster Jura-Megalosaurier: moosgruen mit dunklen Schuppenplatten.
Bauplan BigTheropod. Form-Merkmale gegenueber den Verwandten:
- sehr massig und tief gebaut: breitester, hoechster Rumpf der Gruppe, waagrecht, kurze sehr dicke Beine
- riesiger langer Kopf mit tiefen Kiefern (hoher Unterkiefer), Messerkiel auf der Nase und haengender
  Oberkiefer-Spitze mit Hakenzaehnen; Kopf gerade nach vorne (Rex: Kopf hoch, Brauenhoerner)
- kurzer, sehr dicker Nacken (Nackenbulle)
- sehr kurze, aber dicke Arme mit je einer riesigen Daumenkralle
- doppelte Reihe dunkler Schuppenplatten (Osteoderm-Look) von Nacken bis Schwanzmitte (statt Stacheln/Segel)."""
from lib import *

PAL = palette(
    (0.40, 0.48, 0.30),            # g  Moosgrün
    light=(0.56, 0.62, 0.42),
    dark=(0.22, 0.29, 0.18),
    darker=(0.09, 0.13, 0.09),
    belly=(0.82, 0.76, 0.56),
    mouth=(0.76, 0.33, 0.34),
    eye=(0.98, 0.45, 0.10),
)


def torvo_skull(d):
    """Messerkiel auf der Nase, hängende Schnauzenspitze, schwere Brauenwülste, tiefer Unterkiefer."""
    hk = d.head
    for k, (x, h) in enumerate(((0.95, 0.08), (1.3, 0.13), (1.62, 0.18))):
        hk.box(f"tkeel{k}", (0.36, 0.08, h), (x, 0, 0.44 + h / 2), "gdd")
    # Hängende Prämaxilla: Schnauzenspitze tiefer als der Kiefer, mit zwei Hakenzähnen
    hk.box("tpremax", (0.32, 0.58, 0.34), (1.86, 0, 0.0), "g")
    hk.box("tpremaxb", (0.3, 0.5, 0.05), (1.86, 0, -0.18), "bd")
    # tiefer Unterkiefer: Kehlsack-artige Verstaerkung unter dem Kiefer
    hk.box("tjawdeep", (1.3, 0.58, 0.2), (0.75, 0, -0.36), "g", jaw=True)
    hk.box("tjawdeepb", (1.1, 0.46, 0.05), (0.75, 0, -0.47), "b", jaw=True)
    for side, s in SIDES:
        hk.pyramid(f"thook{side}", (0.09, 0.07, 0.24), (1.9, 0.2 * s, -0.3), "w", rot_=flip_down())
        hk.box(f"tbrow{side}", (0.6, 0.22, 0.16), (0.6, 0.34 * s, 0.7), "gdd", stretch=False)
        hk.box(f"tcheek{side}", (0.8, 0.06, 0.08), (0.4, 0.47 * s, 0.3), "gl", stretch=False, lod=LOD_DETAIL)


def thumb_claws(d):
    """Riesige gebogene Daumenkralle an jeder (kurzen) Hand."""
    for side, s in SIDES:
        h = d.anchors[f"hand_{side}"]
        d.box(f"thumbb{side}", (0.16, 0.14, 0.14), vadd(h, (0.02, s * 0.02, 0.0)), "gd", f"ArmLower{side}")
        d.spike(f"thumb{side}", 0.13, 0.46, vadd(h, (0.08, s * 0.03, -0.02)), (0.55, s * 0.15, -0.8), "w",
                f"ArmLower{side}")


def neck_bulge(d):
    """Dicker Nackenwulst ueber dem kurzen Hals."""
    q = along(d, "neck", 0.45)
    fr = Frame(q["pos"], pitch(q["a"]))
    d.box("nbulge", (q["w"] * 0.9, q["w"] * 0.95, q["h"] * 0.4), (0, 0, q["h"] * 0.38), "g", q["joint"], frame=fr)


def osteoderms(d):
    """Doppelreihe dicker, niedriger Schuppenplatten mit Hoecker (von Nacken bis Schwanzmitte)."""
    for i in range(10):
        u = 0.4 + 0.58 * i / 9
        q = along(d, ("tail", "body", "neck"), u)
        sz = 0.2 + 0.16 * min(1.0, q["w"] / 1.4)
        for side, s in SIDES:
            pos = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.2, q["h"] / 2)))
            fr = Frame(pos, rot(pitch(q["a"]), roll(-12 * s)))
            d.box(f"osd{i}{side}", (sz * 1.2, sz, 0.1), (0, 0, 0.03), "gdd", q["joint"], frame=fr,
                  lod=LOD_DETAIL)
            d.add(f"osk{i}{side}", "pyramid", (sz * 0.8, sz * 0.7, sz * 0.6), fr.p((0, 0, 0.08 + sz * 0.3)), fr.r,
                  "gd", q["joint"])


RECIPE = dict(
    id="Torvosaurus",
    plan="BigTheropod",
    base_scale=1.08,           # Grösse: nur hier ändern
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=1, tail_len=4.3, body_len=2.5, neck_len=0.6, hip_x=-1.0,
                        back_z=1.95, body_rise=0.08, body_w=1.55, body_h=1.5, tail_base=1.0, tail_end=0.16,
                        tail_lift=0.05, tail_bend=1.0, neck_angle=16, neck_w=1.12, neck_end=1.0),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.85, scales_on=(),
    ),
    head=C(theropod_head, scale=1.3, snout=1.25, width=0.88, height=1.0, tilt=-4, jaw_open=18, teeth=True,
           brow_horns=None, bumps=0, nose_ridge=False, tooth_len=1.15),
    limbs=[
        C(arms, style="short", length=0.85, thick=2.0, claws=2, claw_len=1.0),
        C(biped_legs, stride=(20, -12), foot="claw", toes=3, dew=True, thick=1.4, scale=0.9, shin=0.95,
          foot_len=1.15),
    ],
    features=[
    ],
    extras=[torvo_skull, thumb_claws, neck_bulge, osteoderms],
)


def build():
    return assemble(RECIPE)
