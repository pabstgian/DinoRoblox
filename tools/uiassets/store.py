# Store-Icons aus dem Pack "Stylized Game Essentials" (UiPictures/Stylized_Game_Essentials_147_Icons.zip).
# python tools/uiassets/store.py <entpackter Ordner All_Icons> <Ausgabe>
# Danach PNGs hochladen und IDs in src/shared/Config/UiIcons.luau eintragen (Abschnitt "Store").
import sys, os
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from bag import square
SRC, OUT = sys.argv[1], sys.argv[2]
MAP = {
    'eggBasic': 'basic_egg', 'eggRare': 'rare_egg', 'eggGolden': 'golden_egg', 'eggHatch': 'hatching_egg',
    'chestWood': 'wooden_chest', 'chestSilver': 'silver_chest', 'chestGold': 'gold_chest', 'chestCrystal': 'crystal_chest',
    'coinStack': 'stack_of_coins', 'moneyBag': 'money_bag', 'luckPotion': 'luck_potion', 'luckBoost': 'luck_boost',
    'limitedStar': 'limited_time_star', 'limitedOffer': 'limited_offer', 'mysteryBox': 'mystery_box',
    'premiumPass': 'premium_pass',
}
os.makedirs(OUT, exist_ok=True)
for key, name in MAP.items():
    im = Image.open(os.path.join(SRC, name + '.png')).convert('RGBA')
    square(im).save(os.path.join(OUT, key + '.png'))
    print(key)
