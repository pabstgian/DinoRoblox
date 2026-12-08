"""packdata.py - Pack-Liste wie Draw.GetPacks (Welle C 08.12.2026), aus den Configs gelesen.

Kein Bildschirm (kein NAME). Liest Config/Economy.packs, Config/Packs (extra, texts) und Config/Worlds (stages) über
tools/sim/luau_values und baut die Felder, die DrawService.getPacks an den Client schickt (Name, Preis-Texte,
Glück ×, Deckel ×, Stufe, Pool-Text). Spieler-Werte (Münzen, Fossilien, Glück, offene Etappen) sind Beispielwerte.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
sys.path.insert(0, os.path.join(ROOT, "tools", "sim"))

from luau_values import LuauModule  # noqa: E402

CONFIG = os.path.join(ROOT, "src", "shared", "Config")


def format_integer(n):
    s = "%d" % int(n)
    neg = s.startswith("-")
    s = s.lstrip("-")
    out = ""
    for i, ch in enumerate(s):
        out += ch
        rem = len(s) - i - 1
        if rem > 0 and rem % 3 == 0:
            out += "'"
    return ("-" if neg else "") + out


def format_decimal(value, decimals):
    """Luck.formatDecimal: feste Stellen, Nullen am Ende weg, Komma, Apostroph-Tausender."""
    text = ("%." + str(decimals) + "f") % value
    if "." in text:
        text = text.rstrip("0").rstrip(".")
    if "." in text:
        a, b = text.split(".")
        return format_integer(int(a)) + "," + b
    return format_integer(int(text))


def format_significant(value):
    if value >= 100:
        return format_integer(int(value + 0.5))
    if value >= 10:
        return format_decimal(value, 1)
    return format_decimal(value, 2)


def format_large(value):
    """Luck.formatLarge: 1.5e6 -> "1,5 Mio.", 300000 -> "300'000"."""
    for size, name in ((1e12, "Bio."), (1e9, "Mrd."), (1e6, "Mio.")):
        if value >= size * 0.9995:
            return format_significant(value / size) + " " + name
    if value >= 1000:
        return format_integer(int(value + 0.5))
    return format_significant(value)


def format_multiplier(value):
    return "×" + format_decimal(value, 2)


def format_luck(value):
    return format_decimal(value, 2) if value < 10 else format_large(value)


def fill(template, values):
    out = template
    for k, v in values.items():
        out = out.replace("{" + k + "}", str(v))
    return out


_cache = {}


def load():
    if _cache:
        return _cache
    eco = LuauModule(os.path.join(CONFIG, "Economy.luau"))
    pk = LuauModule(os.path.join(CONFIG, "Packs.luau"))
    wo = LuauModule(os.path.join(CONFIG, "Worlds.luau"))
    _cache["packs"] = eco.field("Economy", "packs")
    _cache["coinsName"] = eco.field("Economy", "coins")["displayName"]
    _cache["fossilsName"] = eco.field("Economy", "currency")["displayName"]
    _cache["extra"] = pk.field("Packs", "extra")
    _cache["texts"] = pk.field("Packs", "texts")
    _cache["stages"] = wo.field("Worlds", "stages")
    _cache["worldTexts"] = wo.field("Worlds", "texts")
    _cache["roman"] = wo.field("Worlds", "romanNumerals")
    return _cache


def stage_name(stage_id):
    for st in load()["stages"]:
        if st["id"] == stage_id:
            return st["name"]
    return stage_id


def stage_order():
    return [st["id"] for st in load()["stages"]]


def pool_ids(max_stage):
    seen, out = set(), []
    for st in load()["stages"]:
        for dino in list(st.get("dinoIds") or []) + list(st.get("borrowed") or []):
            if dino not in seen:
                seen.add(dino)
                out.append(dino)
        if st["id"] == max_stage:
            break
    return out


def get_packs(coins, fossils, locked_ids=()):
    """Liste wie DrawService.buildPackList (ohne Chancen), sortiert nach order."""
    d = load()
    texts = d["texts"]
    out = []
    for i, p in enumerate(d["packs"]):
        currency = "Coins" if p.get("currency") == "Coins" else "Fossils"
        price = p["priceCoins"] if currency == "Coins" else p["priceCurrency"]
        extra = d["extra"].get(p["id"]) or {}
        cap = p.get("capMultiplier", 1) or 1
        max_stage = p.get("maxStage")
        if max_stage:
            stages = []
            for sid in stage_order():
                stages.append(sid)
                if sid == max_stage:
                    break
            pool = fill(texts["poolRange"], {"from": stage_name(stages[0]), "to": stage_name(stages[-1]),
                                             "count": len(pool_ids(max_stage))})
        else:
            pool = texts["poolChoice"]
        locked = p["id"] in locked_ids
        balance = coins if currency == "Coins" else fossils
        out.append({
            "id": p["id"], "name": p["displayName"], "description": extra.get("description", ""),
            "order": extra.get("order", 100 + i), "price": price, "priceText": format_integer(price),
            "priceShort": format_large(price), "cardCount": p["cardCount"], "luckMultiplier": p["luckMultiplier"],
            "luckMultiplierText": format_multiplier(p["luckMultiplier"]), "portalChoice": bool(p.get("portalChoice")),
            "kind": "coins" if currency == "Coins" else "fossils", "currency": currency,
            "currencyName": d["coinsName"] if currency == "Coins" else d["fossilsName"], "tier": p.get("tier"),
            "tierName": fill(texts["tierName"], {"tier": p["tier"]}) if p.get("tier") else None,
            "capMultiplier": cap, "capMultiplierText": format_multiplier(cap),
            "capNote": fill(texts["capNote"], {"cap": format_multiplier(cap)}) if cap > 1 else None,
            "poolText": pool, "maxStage": max_stage, "locked": locked,
            "lockedText": fill(texts["stageLocked"], {"stage": stage_name(max_stage)}) if locked and max_stage else None,
            "canAfford": balance >= price and not locked,
        })
    out.sort(key=lambda x: x["order"])
    return out


def groups():
    t = load()["texts"]
    return [{"id": "coins", "title": t["coinGroup"], "currency": "Coins"},
            {"id": "fossils", "title": t["fossilGroup"], "currency": "Fossils"}]
