"""Erzeugt src/shared/Config/DragonHybrids.luau (120 Fusions-Hybride der Drachenwelt) aus docs/drachen/drachen-hybride.md.

Aufruf:  python -B tools/sim/drachen_hybride.py [boost.json]
boost.json = { "<Name>": boost, ... } aus tools/sim/drachen_hybride.luau (in Studio gerechnet, mit den echten Kampfwerten).
Ohne Datei bleiben die Werte, die schon in DragonHybrids.luau stehen (neue Namen: 1).
"""
import io
import json
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
P = lambda *a: os.path.join(ROOT, *a)
read = lambda p: io.open(p, encoding="utf-8").read()
ORDER = ["Common", "Rare", "Epic", "Legendary", "Mythic", "Secret"]
OUT = P("src", "shared", "Config", "DragonHybrids.luau")

slots = {m[3]: (m[1], m[2]) for m in re.finditer(r'\{ dino = "(\w+)", egg = "(\w+)", name = "(\w+)"', read(P("src", "shared", "Config", "Dragons.luau")))}
rar = {m[1]: m[2] for m in re.finditer(r"\| \*\*(\w+)\*\* \| (\w+) \| \d+ \|", read(P("docs", "drachen", "drachen-liste.md")))}
AGES = ["Trias", "Jura", "Kreide", "Eiszeit"]
eggkey = lambda n: (AGES.index(slots[n][1].split("_")[0]), int(slots[n][1].split("_")[1]))

boost = {}
if len(sys.argv) > 1:
    boost = json.loads(read(sys.argv[1]))
elif os.path.exists(OUT):
    boost = {m[1]: float(m[2]) for m in re.finditer(r'id = "Hybrid_(\w+)".*?boost = ([\d.]+)', read(OUT))}

rows, bad = [], []
for l in read(P("docs", "drachen", "drachen-hybride.md")).splitlines():
    c = [x.strip() for x in l.strip("|").split(" | ")]
    if len(c) != 14 or not c[0].strip().isdigit():
        continue
    name, r = c[1].strip("*"), c[2]
    a, b = c[4].split(" + ")
    special, text = c[12], c[13].rstrip("| ").strip()
    if ORDER[max(ORDER.index(rar[a]), ORDER.index(rar[b]))] != r:
        bad.append(f"{name}: Seltenheit")
    # Vorlage (Rolle, Wirkung des Spezial-Angriffs): der seltenere Elternteil, bei gleicher Seltenheit der aus dem späteren Ei
    t = max((x for x in (a, b) if rar[x] == r), key=eggkey)
    if '"' in special + text or "\\" in text:
        bad.append(f"{name}: Text")
    rows.append((name, r, a, b, t, special, text))
if len(rows) != 120 or len({x[0] for x in rows}) != 120:
    bad.append(f"{len(rows)} Zeilen")
if len({frozenset(x[2:4]) for x in rows}) != len(rows):
    bad.append("Paar doppelt")
if bad:
    sys.exit("\n".join(bad))

out = ['''--!strict
--[[
	Config/DragonHybrids – Fusions-Hybride der Drachenwelt (22.12.2026, Wunsch des Nutzers).
	ERZEUGT von tools/sim/drachen_hybride.py aus docs/drachen/drachen-hybride.md. Werte: tools/sim/drachen_hybride.luau.

	Zwei Drachen ergeben im DNA-Labor der Drachenwelt den passenden Hybrid-Drachen (Dragons.getHybridFor).
	  id       steht als "Dragon_Hybrid_<Name>" im Spielstand der Spieler: nie ändern, nie löschen.
	  parents  Dino-Arten der beiden Eltern-Drachen (Namen im Kommentar dahinter).
	  dino     Elternteil, von dem Seltenheit, Rolle und Wirkung des Spezial-Angriffs kommen (der seltenere). Nie ändern.
	  boost    Faktor auf HP, Angriff und Verteidigung: der Hybrid ist im Kampfwert 1,56- bis 1,85-mal so stark wie sein
	           stärkerer Elternteil (wie bei den Dino-Hybriden).

	Dieses Modul lädt nichts. Config/Dragons hängt die Liste an extraSlots an.
]]

return {''']
for r in ORDER:
    out.append(f"\t-- {r}")
    for n, rr, a, b, t, s, x in rows:
        if rr == r:
            out.append(f'\t{{ kind = "Hybrid", id = "Hybrid_{n}", rarity = "{r}", parents = {{ "{slots[a][0]}", "{slots[b][0]}" }}, dino = "{slots[t][0]}", egg = "", boost = {boost.get(n, 1):.3f}, name = "{n}", model = "{n}", special = "{s}", text = "{x}" }}, -- {a} + {b}')
out.append("}\n")
io.open(OUT, "w", encoding="utf-8", newline="\n").write("\n".join(out))
print(len(rows), "Hybride,", sum(n not in boost for n, *_ in rows), "ohne Wert")
