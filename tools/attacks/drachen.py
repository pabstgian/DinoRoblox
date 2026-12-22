"""Erzeugt und prüft die Drachen-Angriffe und -Bewegungen aus tools/attacks/drachen.txt.

Aufruf:  python -B tools/attacks/drachen.py
Schreibt src/shared/Animations/DragonAttacks.luau und DragonProfiles.luau und (falls die Datei da ist) die Spalten
name/model/special/text in src/shared/Config/Dragons.luau. Ende 1 = Befunde, dann wird nichts geschrieben.
"""
import io
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
P = lambda *a: os.path.join(ROOT, *a)


def read(p):
    with io.open(p, encoding="utf-8", newline="") as f:
        return f.read().replace("\r\n", "\n")


def write(p, s):
    with io.open(p, "w", encoding="utf-8", newline="\n") as f:
        f.write(s)


MOVES = set("bite pounce charge tailSwing stomp headbutt armSwipe frontSwipe rearSwipe kick smash peck lunge strike shakeBite tailSlap wingGust breachBite solarDive gore rake tailWhip neckSlam dive coil trample hop bodySlam snap flipperSlap headSwing clamp wingBuffet scoop ram".split())
FX = set("aura orb suck sigil warp rail embers frost storm roarWave beam comet missiles bolt blades tracer spikes crack wave meteor chain breath quake spiral frame star ring dust explosion nova spikeBurst slash sparks shock burst splash geyser bigRing bite claw thud spark feathers leaves bubbles push drop peck sweep jab ripple flames smoke mist sparkles glow rainbow".split())
FOLLOW = set("settle shake hop roar recoil stomp tailFlick proud spinBack".split())
SOURCE = set("mouth head horn tail foot front claw wing body back ground".split())
COLORS = set("fire ember lava sun gold amber poison venom toxic jungle leaf moss wind ice frost water deep foam teal cyan storm volt arc void arcane shadow rose ruby crimson earth sand rock bone white steel".split())
EL = set("fire lava rock bone ice crystal metal water wind leaf feather sand mud snow gas storm void spirit sun wood".split())
HITS = set("crater quake crown nova blast gust zap glass cut bite splat bloom implode column".split())
SCENES = {
    "jaws": "rex blade croc shark needle beak sabre", "claws": "talon scythe hook paw",
    "horns": "tri uni twin antler crown bull pike", "club": "ball morning axe log fist foot hoof fluke skull anvil",
    "pack": "raptor wolf fish bird", "dive": "ptero manta eagle dragon", "whip": "spiked",
    "coil": "serpent eel vine chain", "shield": "plate frill shell", "cage": "ribs thorns",
    "spikes": "spike plate pillar thorn crystal", "wave": "", "vortex": "", "prison": "crystal",
    "arms": "neck vine root", "bubble": "", "fissure": "", "geyser": "", "portal": "hand tooth tail",
    "storm": "rain hail storm", "monolith": "pillar plate crystal", "meteor": "rock ice egg sun star spear gift cookie bell",
    "volley": "feather blade rock bone shell quill thorn icicle cane snowball gumdrop", "sonic": "notes hex spike round",
    "disc": "ball moon crest shell saw sun mint flake", "stream": "", "drill": "",
}
KEYS = set("kind el n scale from tear twist roll spin cut path surround pattern twin own whirl travels pose".split())
VALS = {"from": "front ground side sky", "cut": "cross side up down", "path": "over sweep down punch",
        "pattern": "row ring fan cross zig", "pose": "fan halo orbit lift"}
ANZAHL = {"C": (1, 2, 1), "R": (2, 3, 1), "E": (2, 4, 1), "L": (2, 4, 2), "M": (2, 5, 2), "S": (2, 6, 2), "W": (2, 5, 2)}  # normal-fx, bubble-fx, Szenen

bad = []


def err(n, t):
    bad.append(f"{n}: {t}")


def luaval(v):
    if v in ("true", "false") or re.match(r"^-?[\d.]+$", v):
        return v
    return f'"{v}"'


def recipe(n, text, art):
    words = text.split()
    moves = words[0].split("+")
    kv = dict(w.split("=", 1) for w in words[1:])
    for m in moves:
        if m not in MOVES:
            err(n, f"Bewegung {m}")
    fx = kv.pop("fx").split(",")
    for f in fx:
        if f.split(":")[0] not in FX:
            err(n, f"Baustein {f}")
    if "follow" in kv and kv["follow"] not in FOLLOW:
        err(n, f"follow {kv['follow']}")
    if art == "bubble":
        if kv.get("source") not in SOURCE:
            err(n, f"source {kv.get('source')}")
        for c in ("color", "color2"):
            if c in kv and kv[c] not in COLORS:
                err(n, f"Farbe {kv[c]}")
    if len(moves) > 1 and "hits" not in kv:
        kv["hits"] = str(len(moves))
    if int(kv.get("hits", 1)) > 4:
        err(n, "mehr als 4 Schläge")
    out = ["move = " + (f'"{moves[0]}"' if len(moves) == 1 else "{ " + ", ".join(f'"{m}"' for m in moves) + " }")]
    for k in ("hits", "tempo", "reach", "windup", "power", "tilt", "jump", "spin", "rear", "roar", "roarMid", "twist",
              "follow", "source", "color", "color2"):
        if k in kv:
            out.append(f"{k} = {luaval(kv.pop(k))}")
    if kv:
        err(n, f"unbekannt {kv}")
    out.append("fx = { " + ", ".join(f'"{f}"' for f in fx) + " }")
    return "{ " + ", ".join(out) + " }", len(fx)


def scene(n, text):
    words = text.split()
    form = words[0]
    if form not in SCENES:
        return err(n, f"Szene {form}")
    kv = dict(w.split("=", 1) for w in words[1:])
    for k, v in kv.items():
        if k not in KEYS:
            err(n, f"Angabe {k}")
        if k in VALS and v not in VALS[k].split():
            err(n, f"{k}={v}")
    if "kind" in kv and kv["kind"] not in SCENES[form].split():
        err(n, f"{form} kind={kv['kind']}")
    if kv.get("el") not in EL:
        err(n, f"Stoff {kv.get('el')}")


# ---------------------------------------------------------------- Drachen, Plätze
slots = {}
for l in read(P("docs", "drachen", "drachen_daten.txt")).split("\n"):
    m = re.match(r"^(\w+) ([CRELMS])\|(\w+)\|", l)
    if m:
        slots[m[3]] = (m[1], m[2])
PLATZ = sorted(slots)   # die 124 Drachen mit Dino-Platz (nur diese trägt das Skript in Config/Dragons ein)
for m in re.finditer(r"\| \*\*(\w+)\*\* \| (\w)\w+ \| \d+ \|", read(P("docs", "drachen", "drachen-neu26.md"))):
    slots[m[1]] = ("", m[2])
for n in ("Ginger", "Snow", "Candy", "Ice", "Krampus"):   # 22.12.2026: Weihnachts-Drachen (W = immer zwei Szenen)
    slots["XmasDragon" + n] = ("", "S" if n == "Krampus" else "W")
rows = [r.split(" ;; ") for f in ("drachen.txt", "drachen_neu26.txt", "drachen_weihnacht.txt")
        for r in read(P("tools", "attacks", f)).split("\n") if r and r[0] != "#"]
names = [r[0].strip() for r in rows]
if sorted(names) != sorted(slots):
    err("Liste", f"fehlt {set(slots) - set(names)}, zu viel {set(names) - set(slots)}")
attacks, seen = [], {}
info = {}
for r in rows:
    r = [x.strip() for x in r]
    if len(r) != 8:
        err(r[0], f"{len(r)} Spalten")
        continue
    n, normal, bubble, scenes, hits, mini, special, text = r
    rar = slots.get(n, ("", "C"))[1]
    a, na = recipe(n, normal, "normal")
    b, nb = recipe(n, bubble, "bubble")
    sc = scenes.split(" | ")
    for s in sc + [mini]:
        scene(n, s)
    for h in hits.split("+"):
        if h not in HITS:
            err(n, f"Einschlag {h}")
    x, y, z = ANZAHL[rar]
    if na > x or nb > y or len(sc) != z:
        err(n, f"{rar}: {na} / {nb} Bausteine, {len(sc)} Szenen (erlaubt {x} / {y} / {z})")
    for art, key in (("Normal", normal), ("Super", bubble), ("Szene", scenes), ("Name", special), ("klein", mini), ("Text", text)):
        if (art, key) in seen:
            err(n, f"{art} gleich wie {seen[(art, key)]}")
        seen[(art, key)] = n
    if '"' in text or len(text) > 90:
        err(n, "Text")
    info[n] = (special, text)
    attacks.append(f'L.{n} = {{\n\trecipe = {{\n\t\tnormal = {a},\n\t\tbubble = {b},\n\t}},\n\tsignature = {{ "{scenes}", "{hits}", "{mini}" }},\n}}')


# ---------------------------------------------------------------- Bewegung
def osc(j, axis, amp, hz, ph=0):
    return (j, axis, amp, hz, ph)


def pair(a, amp, hz, ph=0, kind="z"):
    """Paar links/rechts gespiegelt (Flügel, Ohren): links hoch = negativ."""
    return [osc(a + "L", kind, -amp, hz, ph), osc(a + "R", kind, amp, hz, ph)]


def kette(js, axis, amp, hz, ph=0):
    return [osc(j, axis, round(amp * (0.7 + 0.3 * i), 3), hz, round(ph - 0.7 * i, 2)) for i, j in enumerate(js)]


def kopf(h, necks, ph):
    out = []
    for i in range(necks):
        nn = f"{h}Neck" + ("" if i == 0 else str(i + 1))
        out += [osc(nn, "x", 0.05, 0.27, ph), osc(nn, "y", 0.05, 0.19, ph + 1)]
    return out + [osc(h + "Head", "y", 0.12, 0.16, ph + 2), osc(h + "Head", "x", 0.05, 0.27, ph + 0.8), osc(h + "Jaw", "x", 0.05, 0.27, ph)]


EXTRA = {
    "Abyssling": [osc("Lure", "x", 0.12, 0.35), osc("Lure2", "x", 0.18, 0.35, -0.8)],
    "Blazeglide": kette(["BandL1", "BandL2", "BandL3"], "x", 0.14, 0.7) + kette(["BandR1", "BandR2", "BandR3"], "x", 0.14, 0.7, 0.5),
    "Cavernip": pair("Ear", 0.14, 0.45), "Snapwing": pair("Ear", 0.16, 0.6), "Snowbun": pair("Ear", 0.14, 0.4),
    "Cometail": kette(["Trail", "Trail2"], "x", 0.1, 0.6) + kette(["Trail", "Trail2"], "y", 0.12, 0.45),
    "Crystarion": pair("Wing2", 0.14, 0, -0.6, "f") + pair("WingTip2", 0.09, 0, -1.5, "f") + [osc("Scepter", "z", 0.1, 0.25)],
    "Doublemaw": [osc("Maw", "y", 0.2, 0.22), osc("MawJaw", "x", 0.12, 0.4)],
    "Dualflare": kette(["TailL1", "TailL2", "TailL3"], "y", 0.12, 0.3) + kette(["TailR1", "TailR2", "TailR3"], "y", 0.12, 0.3, 2.2),
    "Eclipsar": [osc("Sun", "ty", 0.3, 0.22), osc("Moon", "ty", 0.3, 0.22, 3.14)],
    "Fenrimor": kette(["TailB1", "TailB2"], "y", 0.12, 0.3, 1.1) + kette(["TailC1", "TailC2"], "y", 0.12, 0.3, 2.3),
    "Fumadrake": [osc(f"Smoke{i}", "ty", 0.1, 0.35, i * 1.3) for i in (1, 2, 3)],
    "Vulkarion": [osc("Smoke", "ty", 0.12, 0.25)],
    "Glaciakhan": pair("Wing2", 0.12, 0.35, -0.6) + pair("WingTip2", 0.08, 0.35, -1.5) + [osc("Trident", "x", 0.04, 0.25)],
    "Glimdrake": [osc("LegL", "x", 0.15, 0.6), osc("LegR", "x", 0.15, 0.6, 1.2)],
    "Grimsoot": [osc("Cloak", "x", 0.05, 0.3)],
    "Infernarch": [osc("Sun", "ty", 0.08, 0.3)],
    "Iridrax": [osc("TailFan", "x", 0.08, 0.25)] + [x for i in range(1, 7) for x in pair(f"FanSIDE{i}", 0.012 * i, 0.3, -0.25 * i)],
    "Jadefin": [osc("TailUp", "y", 0.14, 0.5), osc("TailDown", "y", 0.14, 0.5, -0.8)],
    "Jadelong": [osc("Pearl", "sy", 0, 0.12), osc("Pearl", "ty", 0.12, 0.3)],
    "Lanternis": [osc("Tassel", "x", 0.18, 0.45)],
    "Leojade": [osc("Bell", "z", 0.1, 0.5)],
    "Moltenarch": [x for i, s in ((1, "L"), (2, "L"), (1, "R"), (2, "R")) for x in kette([f"Tent{s}{i}", f"TentTip{s}{i}"], "y", 0.12, 0.28, i + (2 if s == "R" else 0))],
    "Narwyrm": [osc("FlukeL", "x", 0.14, 0.4), osc("FlukeR", "x", 0.14, 0.4)],
    "Nightfin": [osc("FlipperTipL", "z", -0.14, 0.3), osc("FlipperTipR", "z", 0.14, 0.3)],
    "Opalisk": [osc("EyeL", "y", 0.2, 0.23), osc("EyeR", "y", 0.2, 0.31, 1.7)],
    "Ouroborox": [osc("Scales", "sx", 0, 0.08), osc("Core", "sy", 0, 0.12)],
    "Personax": [osc(f"Mask{i}", "ty", 0.25, 0.25, i * 1.57) for i in (1, 2, 3, 4)],
    "Phoenash": [x for i in range(1, 6) for x in kette([f"Str{i}", f"StrTip{i}"], "x", 0.09, 0.35, i * 0.9)],
    "Rankwing": pair("WingB", 0.16, 0, -1, "f") + [osc("WingBTipL", "f", -0.1, 0, -1.9), osc("WingBTipR", "f", 0.1, 0, -1.9)],
    "Septahydra": [x for i in range(1, 7) for x in kopf(f"H{i}", 2, i * 1.05)],
    "Trihydron": [x for i in (1, 2) for x in kopf(f"H{i}", 3, i * 2.1)],
    "Twinscale": kopf("H1", 2, 2) + [osc("TailL", "y", 0.14, 0.3), osc("TailR", "y", 0.14, 0.3, 1.8)],
    "Serafyr": pair("WingFront", 0.28, 0.7) + pair("WingMid", 0.28, 0.7, -0.9) + pair("WingBack", 0.28, 0.7, -1.8),
    "Slithik": [osc("HoodL", "y", 0.08, 0.3), osc("HoodR", "y", -0.08, 0.3)],
    "Spectrill": [osc("Wing2L", "f", -0.18, 0, -0.7), osc("Wing2R", "f", 0.18, 0, -0.7), osc("LegL", "x", 0.12, 0.5), osc("LegR", "x", 0.12, 0.5, 1)],
    "Splintail": [osc("Stinger", "x", 0.12, 0.3)],
    "Veilwing": [x for i in (1, 2, 3) for x in (osc(f"Ribbon{i}", "x", 0.1, 0.4, i * 1.2), osc(f"Ribbon{i}", "y", 0.12, 0.3, i * 1.9))],
}
EXTRA.update({   # die 26 Drachen für Secret, Limited und Hybrid
    "Gravitor": [osc("Ring", "y", 0.35, 0.12), osc("Ring", "ty", 0.12, 0.25)],
    "Solarion": pair("Wing2", 0.12, 0.35, -0.6) + pair("WingTip2", 0.08, 0.35, -1.5) + [osc("Sun", "sy", 0, 0.1)],
    "Perlathan": [osc("FlukeL", "x", 0.12, 0.35), osc("FlukeR", "x", 0.12, 0.35), osc("Crest", "x", 0.05, 0.3)],
    "Auroryx": [osc("BandL", "y", 0.12, 0.35), osc("BandR", "y", 0.12, 0.35, 1.2)],
    "Argusar": [osc("TailFan", "x", 0.08, 0.25), osc("TailFan", "z", 0.05, 0.18, 1)],
    "Dreadflare": [osc("TailFlame", "x", 0.12, 0.6), osc("TailFlame", "y", 0.12, 0.45, 1)],
    "Lavafang": kette(["TailB1", "TailB2"], "y", 0.12, 0.3, 1.1) + kette(["TailC1", "TailC2"], "y", 0.12, 0.3, 2.3),
    "Runegard": [osc("TailClub", "y", 0.08, 0.22)],
    "Stellantler": [osc("Antlers", "z", 0.025, 0.2)],
    "Voltaris": [osc("Bolt1", "y", 0.1, 0.7), osc("Bolt2", "y", 0.14, 0.7, -0.7)],
    "Cryophoenix": [osc("Fan", "x", 0.07, 0.3), osc("Crown", "x", 0.05, 0.45)],
    "Emberbat": pair("Ear", 0.14, 0.5),
    "Gemgrove": [osc("Flower1", "x", 0.07, 0.25), osc("Flower2", "x", 0.07, 0.25, 1.4)],
    "Glaciohydra": [x for i in range(1, 5) for x in kopf(f"H{i}", 2, i * 1.45)],
})
EXTRA.update({   # 22.12.2026: die 5 Weihnachts-Drachen
    "XmasDragonGinger": [osc("Star", "z", 0.1, 0.45)],
    "XmasDragonIce": [osc("Star", "ty", 0.12, 0.3), osc("Star", "sy", 0, 0.1), osc("Flake", "x", 0.08, 0.35)],
    "XmasDragonKrampus": pair("Wing2", 0.12, 0.35, -0.6) + pair("WingTip2", 0.08, 0.35, -1.5) + [osc("Bell", "z", 0.2, 0.6), osc("Bell", "x", 0.12, 0.45, 1)],
})
EXTRA["Iridrax"] = [(j.replace("SIDE", j[-1])[:-1] if "SIDE" in j else j, *r) for j, *r in EXTRA["Iridrax"]]
OWN = {  # Gangart und Haltung, wo der Bauplan allein nicht passt
    "Personax": dict(gait="wingWalk", airborne=False, wingFlapIdle=0, wingSpread=False, stepHz=1.0, strideK=3.5, frontSwing=0.3),
    "Grimsoot": dict(gait="fly", wingFlapIdle=0.12, wingFlapWalk=0.3, wingHz=1.0, wingIdleHz=0.7),
    "Slithik": dict(gait="fly", wingFlapIdle=0.16, wingFlapWalk=0.45, wingHz=1.6),
    "Glaciakhan": dict(rearUp=0.4, roarStyle="rear"),
    "Solkaiser": dict(rearUp=0.5, roarStyle="rear"),
    "Leviafrost": dict(undulate=0.3, tailLag=0.9), "Ribbonar": dict(undulate=0.4, tailLag=0.8, tailWagIdle=0.25),
    "Serafyr": dict(undulate=0.25, tailLag=0.9, tailWagIdle=0.2),
    "Jadelong": dict(tailWagIdle=0.25, tailWag=0.35, tailLag=0.9),
    "Auroravel": dict(swimStyle="whale", tailWagIdle=0.25),
    "Gravitor": dict(gait="fly", wingFlapIdle=0.14, wingFlapWalk=0.35, wingHz=0.8, wingIdleHz=0.5),
    "Solarion": dict(rearUp=0.4),
    "Frostvine": dict(tailWagIdle=0.25, tailWag=0.35, tailLag=0.8),
    "XmasDragonKrampus": dict(rearUp=0.4),
    "Frosthorn": dict(rearUp=0.3), "Cryophoenix": dict(roarStyle="rear"),
}
prof = []
for n in names:
    if not os.path.exists(P("src", "shared", "ModelData", "Dragons", n + ".luau")):
        print(f"(noch) kein Modell: {n}")
        continue
    t = read(P("src", "shared", "ModelData", "Dragons", n + ".luau"))
    joints = set(re.findall(r'\{ "(\w+)", "\w*", -?[\d.e-]+, ', t))
    plan = re.search(r'bodyPlan = "(\w+)"', t)[1]
    size = float(re.search(r"size = \{ [\d.]+, ([\d.]+)", t)[1])
    p = {}
    flieger = plan in ("Pterosaur", "Avian")
    if "WingL" in joints and not flieger and OWN.get(n, {}).get("gait") is None:
        # Bodendrachen: ruhiger Flügelschlag im Stand, kleine schneller als grosse
        p = dict(groundWingBeat=True, wingFlapIdle=0.13 if size < 6 else 0.1, wingIdleHz=0.8 if size < 6 else 0.5,
                 wingBeatWalk=0.17 if size < 6 else 0.13, wingHz=1.1 if size < 6 else 0.7, tailWagIdle=0.13)
    p.update(OWN.get(n, {}))
    ex = EXTRA.get(n, [])
    for j, *_ in ex:
        if j not in joints:
            err(n, f"Gelenk {j} fehlt im Modell")
    f = [f"{k} = {str(v).lower() if isinstance(v, bool) else (chr(34) + v + chr(34) if isinstance(v, str) else v)}" for k, v in p.items()]
    if ex:
        f.append("extras = { " + ", ".join(f'{{ "{j}", "{k}", {round(a, 3)}, {h}, {round(ph, 2)} }}' for j, k, a, h, ph in ex) + " }")
    if f:
        prof.append(f"\t{n} = {{ " + ", ".join(f) + " },")

if bad:
    print("\n".join(bad))
    sys.exit(1)

HEAD = "--!nonstrict\n-- ERZEUGT von tools/attacks/drachen.py aus tools/attacks/drachen*.txt, nicht von Hand ändern.\n"
write(P("src", "shared", "Animations", "DragonAttacks.luau"), HEAD + """--[[
	Animations/DragonAttacks – eigene Angriffe der Drachen, auch Secret, Limited und Hybrid (21.12.2026, Wunsch des Nutzers).
	Schlüssel = Modell-Name (Config/Dragons, Spalte model). Gelesen von Animations/Attacks, nur mit Dragons.live.
	recipe    wie ein Eintrag in AttackRecipes (normal, bubble); der Super spielt bubble
	signature wie eine Zeile in AttackSignatures (Szenen, Einschläge, kleine Szene)
]]
local L = {}

""" + "\n".join(attacks) + "\n\nreturn { list = L }\n")
write(P("src", "shared", "Animations", "DragonProfiles.luau"), HEAD + """--[[
	Animations/DragonProfiles – Bewegungs-Werte der Drachen (21.12.2026). Schlüssel = Modell-Name.
	Felder wie in Profiles.SPECIALS. extras = Zusatzgelenke, die sonst stillstehen (zweite Köpfe, Zusatzflügel, Monde …):
	  { Gelenk, Art, Ausschlag, Hz, Phase }; Art "x"/"y"/"z" schwingt um die Achse, "f" schlägt mit den Flügeln (um z),
	  "ty" schwebt auf und ab (Studs bei Massstab 1), "sx"/"sy" dreht sich dauernd (Hz = Umdrehungen je Sekunde).
]]
return {
""" + "\n".join(prof) + "\n}\n")
cfg = P("src", "shared", "Config", "Dragons.luau")
if os.path.exists(cfg):
    s = read(cfg)
    by = {d: n for n, (d, _) in slots.items() if d}
    order = []

    def fill(m):
        n = by[m[1]]
        order.append(n)
        return f'{{ dino = "{m[1]}", egg = "{m[2]}", name = "{n}", model = "{n}", special = "{info[n][0]}", text = "{info[n][1]}" }}'

    s = re.sub(r'\{ dino = "(\w+)", egg = "(\w+)", name = "[^"]*", model = "[^"]*"(?:, special = "[^"]*", text = "[^"]*")? \}', fill, s)
    assert sorted(order) == PLATZ, "Plätze in Config/Dragons passen nicht"
    write(cfg, s)
print(f"{len(attacks)} Angriffe, {len(prof)} Bewegungs-Profile, keine Befunde")
