"""Nothomosa = Nothosaurus + Mosasaurus. Langer, flacher Nothosaurus-Rumpf mit vier abgespreizten Schwimmhaut-
Paddelbeinen und gebändertem Schwanz, dazu der spitze Echsenkopf des Mosasaurus (vorragende Schnauzenspitze, Brauenwulst,
Kehlsack, Fangzähne), die grosse Haischwanz-Flosse und der Zackenkamm. Petrolgrün mit sandfarbenen Bändern.
Plan MarineReptile (Körperbau Nothosaurus)."""
from lib import *

A = load_recipe("Nothosaurus")
B = load_recipe("Mosasaurus")

PAL = palette(
    (0.28, 0.48, 0.42),                 # g  Mosasaurus-Petrol
    light=(0.84, 0.72, 0.46),           # gl Nothosaurus-Sand (Bänder, Schwimmhaut, Flankenfelder)
    dark=(0.46, 0.30, 0.16),            # gd braune Querbänder
    darker=(0.09, 0.18, 0.20),
    belly=(0.93, 0.90, 0.76),
    mouth=(0.86, 0.40, 0.42),
    eye=(0.95, 0.80, 0.20),
)

mosa = [e for e in B["extras"] if e.__name__ == "lizard_head"]
noth = [e for e in A["extras"] if e.__name__ in ("flank_band", "fangs")]


def thin_teeth(d):
    """Jeder zweite Unterkiefer-Zahn fällt weg (Teilezahl; die langen Fangzähne bleiben)."""
    import re
    d.remove(lambda p: re.fullmatch(r"lt[LR]\d+", p.name) and int(p.name[3:]) % 2 == 1)

RECIPE = hybrid(
    A, B, id="Nothomosa", plan="MarineReptile",
    head="b", spine="a", limbs="a",
    features=[
        C(tail_fin, style="shark", height=1.6, length=1.25, thickness=0.11),
        C(back_plates, n=6, kinds=("tail", "body"), u_from=0.2, u_to=0.9, height=0.55, alternate=False,
          shape="spike", peak=0.5, min_h=0.5),
    ],
    extras=mosa + noth + [thin_teeth],
    palette=PAL,
    base_scale=1.0,
    head_kw=dict(scale=0.95, snout=1.25, width=0.85, height=0.9, jaw_open=20, eye_size=0.9, tooth_len=1.2, bumps=1),
)


def build():
    return assemble(RECIPE)
