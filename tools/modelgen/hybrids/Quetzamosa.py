"""Quetzamosa = Quetzalcoatlus + Mosasaurus. Langer, flacher Mosasaurus-Schlangenkörper mit Haischwanz-Flosse,
Zackenkamm, Kehlsack und kleinen Hinterflossen, aber mit den riesigen Flughaut-Flügeln und dem langen, spitzen
Speerschnabel samt Knochenkamm des Quetzalcoatlus. Petrolgrün mit karminroten Flügelknochen. Plan Pterosaur."""
from lib import *

A = load_recipe("Quetzalcoatlus")
B = load_recipe("Mosasaurus")

PAL = palette(
    (0.26, 0.42, 0.40),                 # g  Mosasaurus-Petrol
    light=(0.66, 0.64, 0.58),           # gl Quetzalcoatlus-Flughaut hell
    dark=(0.62, 0.18, 0.20),            # gd Karminrot (Knochen, Kamm, Streifen)
    darker=(0.12, 0.14, 0.15),
    belly=(0.92, 0.88, 0.74),
    belly_dark=(0.86, 0.80, 0.62),      # bd Schnabel: helles Horn
    mouth=(0.82, 0.38, 0.42),
    eye=(0.95, 0.80, 0.20),
)

wing_fn = [f for f, kw in A["limbs"] if f.__name__ == "membrane_wings"][0]
flank = [e for e in B["extras"] if e.__name__ == "flank_band"]

RECIPE = hybrid(
    A, B, id="Quetzamosa", plan="Pterosaur",
    head="a", spine="b", limbs="b",
    features=[
        C(tail_fin, style="shark", height=1.7, length=1.3, thickness=0.11),
        C(back_plates, n=6, kinds=("tail", "body"), u_from=0.2, u_to=0.9, height=0.55, alternate=False,
          shape="spike", peak=0.5, min_h=0.5),
    ],
    extras=flank,
    palette=PAL,
    base_scale=0.95,
    head_kw=dict(scale=1.1, beak_len=1.3, height=1.1, tilt=-8, jaw_open=8),
    spine_kw=dict(path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.6, body_len=3.0, neck_len=1.5, hip_x=-1.2,
                                  back_z=1.2, body_rise=0.0, body_curve=1.0, body_arch=0.05, body_w=1.0, body_h=1.0,
                                  tail_base=0.8, tail_end=0.26, tail_lift=0.3, tail_bend=1.4, tail_flat=1.35,
                                  neck_angle=12, neck_bend=-4, neck_w=0.8, neck_end=0.5),
                  tail_joints=3, belly_from=2, hip_u=0.1, shoulder_u=0.8),
)
# Riesige Flughaut-Flügel (Quetzalcoatlus-Funktion, aber im Flug gespreizt) + kleine Mosasaurus-Hinterflossen
RECIPE["limbs"] = [
    C(wing_fn, span=5.4, wrist=0.46, chords=((0.0, 1.0), (0.46, 0.7), (0.75, 0.42), (1.0, 0.12)), sweep=6, sweep_out=30,
      dihedral=14, dihedral_out=4, panels=(4, 5), tip_spike=0.4, bone=0.15,
      roles=dict(membrane="gl", membrane2="g", vein="gdd", bone="gd", edge="gdd", tip="gdd")),
    C(flippers, front=False, back=dict(length=0.75, width=0.4, sweep=60, droop=22)),
]


def build():
    return assemble(RECIPE)
