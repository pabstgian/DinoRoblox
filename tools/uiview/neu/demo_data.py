"""demo_data.py - liest src/client/UIStyle/Demo/Data.luau (Beispiel-Dinos) und rechnet Data.build/Data.sort gleich."""
from __future__ import annotations

import os
import re

import theme as TH

PATH = os.path.join(TH.ROOT, "src", "client", "UIStyle", "Demo", "Data.luau")
ORDER = {"Common": 1, "Uncommon": 2, "Rare": 3, "Epic": 4, "Legendary": 5, "Mythic": 6, "Secret": 7}
ERA = {"Trias": 1, "Jura": 2, "Kreide": 3, "Eiszeit": 4}


def _parse():
    src = open(PATH, encoding="utf-8").read()
    limit = int(re.search(r"Data\.limit\s*=\s*(\d+)", src).group(1))
    base = []
    for line in re.findall(r"^\s*\{ dinoId = .*\},\s*$", src, re.M):
        e = {}
        for k, v in re.findall(r'(\w+) = ("[^"]*"|-?\d+|true|false)', line):
            if v.startswith('"'):
                e[k] = v.strip('"')
            elif v in ("true", "false"):
                e[k] = v == "true"
            else:
                e[k] = int(v)
        base.append(e)
    return limit, base


LIMIT, BASE = _parse()


def sort(items, mode="rarity"):
    def key(a):
        k = []
        if mode == "level":
            k.append(-a["level"])
        if mode == "era":
            k.append(ERA.get(a["era"], 0))
        k += [-ORDER.get(a["rarity"], 0), -a["level"], int(a["uid"])]
        return tuple(k)
    items.sort(key=key)


def build(count):
    out = []
    n = len(BASE)
    for i in range(1, count + 1):
        b = BASE[(i - 1) % n]
        rnd = (i - 1) // n
        out.append({"uid": str(i), "dinoId": b["dinoId"], "name": b["name"], "rarity": b["rarity"],
                    "variant": b["variant"], "era": b["era"], "level": b["level"] + rnd * 2,
                    "damage": b["damage"] + rnd * 15, "health": b["health"] + rnd * 120,
                    "equipped": b["equipped"] and rnd == 0})
    sort(out, "rarity")
    return out
