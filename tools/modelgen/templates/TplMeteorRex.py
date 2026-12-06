"""Vorlage Fantasy-Version: Meteor-Rex = Rex-Form + dunkle Lava-Palette + leuchtende Risse (Neon-Blöcke)
+ Rückenstacheln. Echte Fantasy-Modelle liegen in tools/modelgen/fantasy/<FantasyId>.py
(IDs aus src/shared/Data/FantasyDinos.luau, baseDinoId = Basismodell)."""
from lib import *

BASE = load_recipe("TyrannosaurusRex")

RECIPE = derive(
    BASE, id="TplMeteorRex",
    palette=palette((0.22, 0.18, 0.2), light=(0.36, 0.28, 0.3), dark=(0.12, 0.1, 0.11), darker=(0.06, 0.05, 0.06),
                    belly=(0.3, 0.22, 0.2), eye=(1.0, 0.45, 0.05), teeth=(1.0, 0.93, 0.8)),
    add_features=[
        C(spots, kinds=("body", "tail", "neck"), n=16, size=0.2, role="am", material="Neon", seed=7, lod=LOD_CORE),
        C(back_plates, n=7, kinds=("tail", "body"), u_from=0.3, u_to=0.95, height=0.45, alternate=False,
          shape="spike", role="gl", tip_role="am"),
    ],
)


def build():
    return assemble(RECIPE)
