"""Erzeugt src/shared/Animations/DragonHybridProfiles.luau: Bewegungs-Werte der 120 Fusions-Hybride (Config/DragonHybrids).

Aufruf:  python -B tools/attacks/drachen_hybride.py
Liest die Gelenke aus src/shared/ModelData/Dragons/<Name>.luau. Gleiche Regeln wie tools/attacks/drachen.py: Bodendrachen
schlagen ruhig mit den Flügeln, Zusatzgelenke (zweite Köpfe, Zusatzflügel, Ringe, Bänder ...) schwingen leicht.
Zeigt Gelenke an, für die es keine Regel gibt (sie bleiben starr).
"""
import io
import os
import re

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
P = lambda *a: os.path.join(ROOT, *a)
read = lambda p: io.open(p, encoding="utf-8").read()

NAMES = re.findall(r'id = "Hybrid_(\w+)"', read(P("src", "shared", "Config", "DragonHybrids.luau")))
# Gelenke, die Locomotion selbst bewegt
STD = re.compile(r"^(Root|Body|Hips|Chest|Spine\d*|Neck\d*|Head|Jaw|Tail\d*|Wing(Tip)?[LR]|(Leg|Arm|Front|Hind)\w*|Foot\w*|Hand[LR]|Toe\w*|Paw[LR]|Flipper(Front|Back|Hind)?[LR])$")

# Haltung, wo der Bauplan allein nicht passt (nach dem Ansehen der Modelle)
STEHT = dict(hindSwing=0, hindKnee=0, frontSwing=0, frontKnee=0)            # auf Säule, Nest oder Wirbel: Beine bleiben ruhig
SITZT = dict(hindSwing=0.1, hindKnee=0.1, frontSwing=0.18, frontKnee=0.2)   # sitzend oder liegend: nur kleine Schritte
LAEUFT = dict(gait="biped", airborne=False, groundWingBeat=True, wingFlapIdle=0.1, wingIdleHz=0.6, wingBeatWalk=0.15, wingHz=0.9)  # Vogel-Plan am Boden
OWN = {n: STEHT for n in "Ibexcrag Auroragale".split()}
OWN.update({n: SITZT for n in "Colossun Maskerion Orbitellar Prismfenn Twinguard Hibermaw Yetipuff".split()})
OWN.update({n: LAEUFT for n in "Flamopal Iridoscope Quartzstrix Duolume Lyrafrost Eggloo Thundernox".split()})
OWN.update(
    Pyronest={**LAEUFT, **STEHT}, Quillshard={**LAEUFT, **SITZT}, Snowhoot={**LAEUFT, **SITZT},
    Cragdelver=dict(gait="none", groundWingBeat=True, wingFlapIdle=0.1, wingIdleHz=0.5),   # steckt im Krater
    Opalash=dict(gait="wingWalk", airborne=False, wingFlapIdle=0, wingSpread=False, stepHz=1.0, strideK=3.5, frontSwing=0.3),
    Selenoctis=dict(wingFlapIdle=0.04, wingFlapWalk=0.12, wingHz=1.0, wingIdleHz=0.5),   # Flügel sind ein Umhang
)
lr = lambda s, v: -v if s == "L" else v
nr = lambda t: int(t or 0)
STARR = re.compile(r"^(Shell|Geode|GeodeLid|Valve|Plug|Col|Hole|Egg\d|Temple|Peaks|Drums|Drum\d|Splash|Grip\w+|Water|Rift|Hump|Block|Anvil|Core|Mid(Upper|Lower)[LR]|Moon|Mask|Rock|Base|Strings)$")  # gehört fest zum Körper
RULES = [  # (Muster, Funktion(Treffer) -> [(Art, Ausschlag, Hz, Phase)])
    (r"H(\d+)Neck(\d*)$", lambda m: [("x", 0.05, 0.27, int(m[1]) * 1.45), ("y", 0.05, 0.19, int(m[1]) * 1.45 + 1)]),
    (r"H(\d+)Head$", lambda m: [("y", 0.12, 0.16, int(m[1]) * 1.45 + 2), ("x", 0.05, 0.27, int(m[1]) * 1.45 + 0.8)]),
    (r"H(\d+)Jaw$", lambda m: [("x", 0.05, 0.27, int(m[1]) * 1.45)]),
    (r"MawJaw$", lambda m: [("x", 0.12, 0.4, 0)]),
    (r"Maw$", lambda m: [("y", 0.2, 0.22, 0)]),
    (r"Wing(?!Tip)(\w*?)([LR])\d*$", lambda m: [("f", lr(m[2], 0.14), 0, -0.7)]),
    (r"Wing\w*Tip\w*?([LR])\d*$", lambda m: [("f", lr(m[1], 0.09), 0, -1.5)]),
    (r"Flipper\w*Tip([LR])$", lambda m: [("z", lr(m[1], 0.14), 0.3, 0)]),
    (r"Ear([LR])$", lambda m: [("z", lr(m[1], 0.14), 0.5, 0)]),
    (r"Eye([LR])$", lambda m: [("y", 0.2, 0.23 if m[1] == "L" else 0.31, 0 if m[1] == "L" else 1.7)]),
    (r"(Shell|Tong|Stick|Bow|Hood|Claw(?:Tip)?)([LR])$", lambda m: [("y", lr(m[2], 0.08), 0.3, 0)]),
    (r"(Tail|Fluke|Whip|Tent|Fan)\w*?(\d*)$", lambda m: [("y", 0.12 if m[1] != "Fan" else 0.05, 0.3, -0.7 * nr(m[2]))]),
    # hängt oder weht
    (r"(Ribbon|Band|Str(?!ings)|Streamer|Scarf|Whisker|Barb|Feeler|Antenna|Tassel|Bell|Lure|Lantern|Lan|Pendant|Pendulum|Grape|Veil|Train|Pennant|Plume|Wattle|Flag|Flake|Anemone|Stalk|Chain|MorningStar|Lock|Bud|Rattle|Steam|Rudder|H\dLure)\D*(\d*)[LR]?$",
     lambda m: [("x", 0.1, 0.4, nr(m[2]) * 1.2), ("y", 0.08, 0.3, nr(m[2]) * 1.9)]),
    (r"Orbit$", lambda m: [("sy", 0, 0.08, 0)]),
    (r"(Ring|Halo|Gear|Wheel|Disc)\w*$", lambda m: [("y", 0.12, 0.12, 0)]),
    (r"(Drill|DrillTail|Prop|Saw)$", lambda m: [("z", 0.25, 0.25, 0)]),
    # schwebt frei
    (r"(Star|Pearl|Planet|Smoke|Shard|Float|Rune|Cube|Prism|Spark|Ember)\D*(\d*)$", lambda m: [("ty", 0.14, 0.25, nr(m[2]) * 1.4)]),
    # sitzt am Körper und wippt
    (r"(Crown|Crest|Hood|Cloak|Cape|Sail|Mane|Quills|Dorsal|Antlers?|Flower|Leaf|Fin|Claw|Pincer|Horn|Scythe|Trunk|Tusk|Sun|Orb|Ball|Comet|Crystal|Cloud|Flame|Galaxy|Club|Blade|Sword|Lyre|Scepter|Mace|Hammer|Mallet|Stinger|Hand$)\w*$", lambda m: [("x", 0.05, 0.3, 0)]),
]
EXTRA = {"Auroragale": [("Ring", "sy", 0, 0.1, 0)]}   # der Wirbel dreht sich

out, offen = [], {}
for n in NAMES:
    p = P("src", "shared", "ModelData", "Dragons", n + ".luau")
    if not os.path.exists(p):
        print("(noch) kein Modell:", n)
        continue
    t = read(p)
    joints = re.findall(r'\{\s*"(\w+)",\s*"\w*",\s*-?[\d.e-]+,\s*-?[\d.e-]+,\s*-?[\d.e-]+\s*\}', t)
    plan = re.search(r'bodyPlan\s*=\s*"(\w+)"', t)[1]
    size = float(re.search(r"size\s*=\s*\{\s*[\d.]+,\s*([\d.]+)", t)[1])
    prof = {}
    if "WingL" in joints and plan not in ("Pterosaur", "Avian") and "gait" not in OWN.get(n, {}):  # Bodendrachen
        small = size < 6
        prof = dict(groundWingBeat=True, wingFlapIdle=0.13 if small else 0.1, wingIdleHz=0.8 if small else 0.5,
                    wingBeatWalk=0.17 if small else 0.13, wingHz=1.1 if small else 0.7, tailWagIdle=0.13)
    prof.update(OWN.get(n, {}))
    extras = list(EXTRA.get(n, []))
    for j in dict.fromkeys(joints):
        if STD.match(j) or STARR.match(j) or any(e[0] == j for e in extras):
            continue
        for pat, fn in RULES:
            m = re.match(pat, j)
            if m:
                extras += [(j, *x) for x in fn(m)]
                break
        else:
            offen.setdefault(j, []).append(n)
    f = [f"{k} = {str(v).lower() if isinstance(v, bool) else (chr(34) + v + chr(34) if isinstance(v, str) else v)}" for k, v in prof.items()]
    if extras:
        f.append("extras = { " + ", ".join(f'{{ "{j}", "{k}", {round(a, 3)}, {h}, {round(ph, 2)} }}' for j, k, a, h, ph in extras) + " }")
    if f:
        out.append(f"\t{n} = {{ " + ", ".join(f) + " },")
io.open(P("src", "shared", "Animations", "DragonHybridProfiles.luau"), "w", encoding="utf-8", newline="\n").write("""--!nonstrict
-- ERZEUGT von tools/attacks/drachen_hybride.py aus den Gelenken der Modelle, nicht von Hand ändern.
-- Bewegungs-Werte der Fusions-Hybride (22.12.2026), Form wie Animations/DragonProfiles. Schlüssel = Modell-Name.
return {
""" + "\n".join(out) + "\n}\n")
print(len(out), "Profile; ohne Regel:", offen or "keine")
