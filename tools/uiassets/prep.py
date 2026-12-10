# UI-Icons aus UiPictures aufbereiten: python tools/uiassets/prep.py <UiPictures-Entpackt> <Ausgabe>
# Danach PNGs hochladen und IDs in src/shared/Config/UiIcons.luau eintragen (Quellen: sources.json).
import sys, os, glob, json, random
from PIL import Image, ImageDraw, ImageFilter
SRC = sys.argv[1]   # ui extract root
OUT = sys.argv[2]
FIP = os.path.join(SRC, 'Free_Icon_Pack_v3.1__Basic_', 'Free Icon Pack v3.1 (Basic)')
FREEL = os.path.join(SRC, 'FREE', 'FREE', 'PNG Light')
def fip(name):
    hits = glob.glob(os.path.join(FIP, '**', '256*', name + ' 256px.png'), recursive=True)
    if not hits: raise SystemExit('missing ' + name)
    return hits[0]
def fip_in(name, sub):
    # nur Treffer unter FIP/**/<sub>/ (z. B. UI/X, sonst greift das X-Logo aus Social)
    hits = [h for h in glob.glob(os.path.join(FIP, '**', '256*', name + ' 256px.png'), recursive=True)
            if os.sep + sub + os.sep in h]
    if not hits: raise SystemExit('missing ' + name + ' in ' + sub)
    return hits[0]
def freel(name):
    hits = glob.glob(os.path.join(FREEL, '**', '2x', name + ' 512 px.png'), recursive=True)
    if not hits: raise SystemExit('missing ' + name)
    return hits[0]
MAP = {
 'inventory': fip('Backpack 1st'), 'team': fip('4 Players 1st'), 'lexicon': fip('Blue Book 1st'),
 'lab': fip('Purple Potion 1st'), 'shop': fip('Golden Shopping Cart 1st'), 'rebirth': fip('Rebirth 1st'),
 'settings': fip('Settings 1 1st'), 'menu': freel('Menu'), 'draw': fip('Golden Egg 1st'),
 'battle': fip('Sword 1st'), 'season': fip('Diamond Ticket 1st'), 'trade': fip('Trade 1st'),
 'park': fip('Green House 1st'), 'leaderboards': fip('Golden Trophy 1st'), 'currency': fip('White Skull 1st'),
 'coins': fip('Golden Coin 1st'), 'luck': fip('Clover 1st'), 'slots': fip('Box 1st'),
 'potion': fip('Green Potion 1st'), 'boost': fip('Lighting 1st'), 'gift': fip('Red Gift 1st'),
 'close': fip_in('X 1st', os.path.join('UI', 'X')), 'star': fip('Golden Star 1st'), 'lock': fip('Lock 1st'), 'check': fip('Checkmark 1st'),
 'timer': fip('Clock 1st'), 'trophy': fip('Golden Trophy 1st'), 'dna': fip('Blue Coil 1st'),
 'sell': fip('Green Cash 1st'), 'pack': fip('Chest 1st'), 'pass': fip('Golden Ticket 1st'),
 'sound': fip('Sound ON'), 'dino': fip('Paw 1st'), 'hp': fip('Heart 1st'), 'attack': fip('Sword 2nd'),
 'defense': fip('Shield 1st'), 'speed': fip('Blue Shoe 1st'), 'special': fip('Purple Star 1st'),
 'pause': freel('Pause'), 'moon': fip('Golden Planet 1st'), 'robux': fip('Green Robux 1st'),
 'meteor': fip('Fire'), 'xp': fip('Blue Star 1st'), 'sort': fip('Stats 1st'),
 'search': fip('Magnifying Glass 1st'), 'hybrid': fip('Red Coil 1st'), 'shield': fip('Shield 2nd'),
 'ko': fip('RIP 1st'), 'damage': fip('Bomb 1st'), 'perfect': fip('Target 1st'), 'friend': fip('Friend 1st'),
 'calendar': fip('Calendar 1st'), 'egg': fip('Golden Egg 1st'), 'info': fip('Info 1st'),
 'question': fip('Question Mark 1st'), 'plus': fip('Plus 1st'), 'soundOff': fip('Sound OFF'),
 'musicOn': fip('Music ON 1st'), 'musicOff': fip('Music OFF 1st'), 'warning': fip('Warning 1st'),
 'crown': fip('Crown 1st'), 'diamond': fip('Blue Diamond 1st'), 'upgrade': fip('Green Upgrade 1st'),
 'wheel': fip('Wheel 1st'), 'luckyBlock': fip('Lucky Block 1st'), 'trash': fip('Trash Can 1st'),
 'skip': fip('Skip 1st'), 'codes': fip('Codes 1st'), 'magnet': fip('Magnet 1st'),
}
SIZE = 512  # Ausgabe 512 px (Quellen 256 px): sauber hochgerechnet, Kanten nachgeschaerft
# Umfaerben (Rolle -> neue Farbe), Wunsch 10.12.2026: brauner Rucksack wird rot. Klappe hellrot, Unterteil und Seite
# dunkelrot, Schnallen/Kanten creme, damit oben und unten klar getrennt sind.
# Hinweis: Das Inventar-Icon im Spiel kommt seit 10.12.2026 aus backpack.py (neu gezeichnet nach Spieler-Referenz).
RECOLOR = {
    'inventory': {'CA6332': 'F2413F', 'BF552C': 'D12F38',   # Klappe
                  'B7522A': '8E1A28', 'AA4826': '72141F',   # Unterteil
                  'A0401F': '5E0F18', '99361C': 'FFF1C9'},  # Seite, Schnallen/Kanten
}
def hexrgb(h): return tuple(int(h[i:i+2], 16) for i in (0, 2, 4))
def recolor(im, table):
    src = [(hexrgb(k), hexrgb(v)) for k, v in table.items()]
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            best, bd = None, 60 * 60
            for (sr, sg, sb), new in src:
                d = (r - sr) ** 2 + (g - sg) ** 2 + (b - sb) ** 2
                if d < bd:
                    best, bd = new, d
            if best:
                px[x, y] = best + (a,)
    return im
def square(path, size=SIZE, table=None):
    im = Image.open(path).convert('RGBA')
    if table:
        im = recolor(im, table)
    bb = im.getbbox(); im = im.crop(bb)
    side = max(im.size); pad = int(side * 0.04)
    c = Image.new('RGBA', (side + 2*pad, side + 2*pad), (0,0,0,0))
    c.alpha_composite(im, ((c.width-im.width)//2, (c.height-im.height)//2))
    # vorvervielfacht skalieren (keine dunklen Raender), dann Farbe leicht schaerfen und Alpha-Kante straffen
    big = c.convert('RGBa').resize((size, size), Image.LANCZOS).convert('RGBA')
    r, g, b, a = big.split()
    rgb = Image.merge('RGB', (r, g, b)).filter(ImageFilter.UnsharpMask(radius=1.6, percent=70, threshold=2))
    a = a.point(lambda v: 0 if v < 8 else (255 if v > 247 else max(0, min(255, int((v - 128) * 1.35 + 128)))))
    out = rgb.convert('RGBA'); out.putalpha(a)
    return out
os.makedirs(os.path.join(OUT, 'icons'), exist_ok=True)
for k, p in MAP.items():
    square(p, table=RECOLOR.get(k)).save(os.path.join(OUT, 'icons', k + '.png'))
# Noppen-Kachel nach Referenz: regelmaessiges Raster kleiner Quadrate, abwechselnd hell gefuellt / dunkel gefuellt mit
# Ring. Weiss/Schwarz mit Alpha, damit es auf jeder Verlaufsfarbe wirkt. 8x8 Zellen à 32 px = 256 px.
random.seed(7)
T = 256; cell = 32; st = 18
tile = Image.new('RGBA', (T, T), (0,0,0,0)); d = ImageDraw.Draw(tile)
for r in range(8):
    for c in range(8):
        x = c*cell + (cell-st)//2; y = r*cell + (cell-st)//2
        light = random.random() < 0.5
        if light:
            d.rectangle([x, y, x+st-1, y+st-1], fill=(255,255,255,70))
            d.rectangle([x, y, x+st-1, y+st-1], outline=(0,0,0,40), width=2)
            d.line([x+3, y+3, x+st-5, y+3], fill=(255,255,255,90), width=2)
        else:
            d.rectangle([x, y, x+st-1, y+st-1], fill=(0,0,0,38))
            d.rectangle([x, y, x+st-1, y+st-1], outline=(255,255,255,80), width=2)
tile.save(os.path.join(OUT, 'studs.png'))
json.dump({k: os.path.basename(v) for k, v in MAP.items()}, open(os.path.join(OUT, 'sources.json'), 'w'), indent=1)
print(len(MAP), 'icons')
