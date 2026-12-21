"""Prüft die Angriffs-Rezepte (src/shared/Animations/AttackRecipes.luau) gegen die Effekt-Bausteine.

Aufruf:  python -I -B tools/attacks/check.py [--doc]   (--tabelle ist dasselbe)
Ende 0 = "keine Befunde", Ende 1 = Befunde (Liste auf der Konsole).

Geprüft wird:
  1. Jeder Eintrag hat normal und bubble, jede Bewegung (move) ist gesetzt.
  2. Jeder Baustein in fx existiert in AttackFxBlocks.luau und steht in Blocks.GROUP (Treffer-Arten wie
     crit/whiff/deflect gehören nicht in Rezepte).
  3. Die 22 einfachen Dinos (Teil 4): Normalangriff genau ein Baustein, Bubble 1 bis 2 Bausteine; kein Motiv
     (Baustein samt Argument) des Normalangriffs kommt zweimal vor; keine zwei haben denselben Rhythmus
     (Bewegung + Tempo + Nachbewegung).
  4. Keine zwei Arten haben dieselbe Bubble (Bewegung + Quelle + Farbe + Bausteine).
  5. Hybride: die Bausteinfolge der Bubble ist je Hybrid einzigartig (Grundlage für Teil 3).
"""
import io
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
RECIPES = os.path.join(ROOT, "src", "shared", "Animations", "AttackRecipes.luau")
BLOCKS = os.path.join(ROOT, "src", "client", "Controllers", "BattleUIController", "AttackFxBlocks.luau")

COMMONS = [
    "Eoraptor", "Mussaurus", "Staurikosaurus", "Melanorosaurus", "Camarasaurus", "Guanlong", "Gigantspinosaurus",
    "Huayangosaurus", "Iguanodon", "Gallimimus", "Oviraptor", "Maiasaura", "Protoceratops", "Psittacosaurus",
    "Euoplocephalus", "Saltasaurus", "Nodosaurus", "Kosmoceratops", "Dodo", "Castoroides", "Procoptodon", "Kairuku",
]


def read(path):
    with io.open(path, encoding="utf-8", newline="") as f:
        return f.read().replace("\r\n", "\n")


def block_names(src):
    funcs = set(re.findall(r"^function Blocks\.(\w+)\(", src, re.M))
    group_src = src[src.index("Blocks.GROUP = {"):]
    group_src = group_src[: group_src.index("}")]
    groups = dict(re.findall(r"(\w+) = \"(\w+)\"", group_src))
    return funcs, groups


def field(body, name):
    m = re.search(r"\b%s = (\{[^{}]*\}|\"[^\"]*\"|[\w.]+)" % name, body)
    return m.group(1) if m else None


def parse_part(text, key):
    m = re.search(r"^\t%s = \{(.*)\},?$" % key, text, re.M)
    if not m:
        return None
    body = m.group(1)
    fx = re.search(r"\bfx = \{([^{}]*)\}", body)
    return {
        "move": field(body, "move"),
        "tempo": field(body, "tempo") or "1",
        "follow": field(body, "follow") or "-",
        "source": field(body, "source") or "-",
        "color": field(body, "color") or "-",
        "color2": field(body, "color2") or "-",
        "fx": re.findall(r"\"([^\"]+)\"", fx.group(1)) if fx else [],
    }


def main():
    src = read(RECIPES)
    funcs, groups = block_names(read(BLOCKS))
    hybrid_at = src.index("Hybride", src.index("local R = {}"))
    found = []
    entries = {}
    for m in re.finditer(r"^R\.(\w+) = \{\n(.*?)^\}", src, re.M | re.S):
        name, text = m.group(1), m.group(2)
        rec = {"normal": parse_part(text, "normal"), "bubble": parse_part(text, "bubble"), "hybrid": m.start() > hybrid_at}
        entries[name] = rec
        for key in ("normal", "bubble"):
            part = rec[key]
            if part is None:
                found.append("%s: %s fehlt" % (name, key))
                continue
            if not part["move"]:
                found.append("%s.%s: move fehlt" % (name, key))
            if not part["fx"]:
                found.append("%s.%s: fx leer" % (name, key))
            for entry in part["fx"]:
                block = entry.split(":")[0]
                if block not in funcs:
                    found.append("%s.%s: Baustein '%s' gibt es nicht" % (name, key, entry))
                elif block not in groups:
                    found.append("%s.%s: Baustein '%s' steht nicht in Blocks.GROUP" % (name, key, entry))

    motif, rhythm = {}, {}
    for name in COMMONS:
        rec = entries.get(name)
        if rec is None or rec["normal"] is None or rec["bubble"] is None:
            found.append("%s: einfacher Dino fehlt im Rezeptbuch" % name)
            continue
        n, b = rec["normal"], rec["bubble"]
        if len(n["fx"]) != 1:
            found.append("%s: Normalangriff braucht genau einen Baustein (hat %d)" % (name, len(n["fx"])))
        if not 1 <= len(b["fx"]) <= 2:
            found.append("%s: Bubble braucht 1 bis 2 Bausteine (hat %d)" % (name, len(b["fx"])))
        motif.setdefault(",".join(n["fx"]), []).append(name)
        rhythm.setdefault((n["move"], n["tempo"], n["follow"]), []).append(name)
    for key, names in motif.items():
        if len(names) > 1:
            found.append("gleiches Motiv '%s' im Normalangriff: %s" % (key, ", ".join(names)))
    for key, names in rhythm.items():
        if len(names) > 1:
            found.append("gleicher Rhythmus %s: %s" % ("/".join(key), ", ".join(names)))

    bubbles, closers = {}, {}
    for name, rec in entries.items():
        b = rec["bubble"]
        if b is None:
            continue
        bubbles.setdefault((b["move"], b["source"], b["color"], b["color2"], ",".join(b["fx"])), []).append(name)
        if rec["hybrid"]:
            closers.setdefault(",".join(b["fx"]), []).append(name)
    for key, names in bubbles.items():
        if len(names) > 1:
            found.append("gleiche Bubble: %s" % ", ".join(names))
    for key, names in closers.items():
        if len(names) > 1:
            found.append("Hybride mit gleicher Bausteinfolge (%s): %s" % (key, ", ".join(names)))

    hybrids = sum(1 for r in entries.values() if r["hybrid"])
    print("%d Einträge (%d Hybride), %d Bausteine" % (len(entries), hybrids, len(groups)))
    if "--tabelle" in sys.argv or "--doc" in sys.argv:
        for name in COMMONS:
            rec = entries.get(name)
            if rec and rec["normal"] and rec["bubble"]:
                n, b = rec["normal"], rec["bubble"]
                print("| %s | %s | %s | %s | %s | %s |" % (name, n["move"].strip('"'), n["tempo"], n["follow"].strip('"'), ", ".join(n["fx"]), ", ".join(b["fx"])))
    if found:
        print("%d Befunde:" % len(found))
        for line in found:
            print("  - " + line)
        return 1
    print("keine Befunde")
    return 0


if __name__ == "__main__":
    sys.exit(main())
