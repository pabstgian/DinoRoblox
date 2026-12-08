"""
luau_values.py - liest Werte direkt aus den Luau-Config-Dateien (kein Abschreiben von Hand).

Kleiner Parser für Luau-Tabellen-Literale:
- Zahlen, Strings, true/false/nil, verschachtelte Tabellen ({ a = 1, ["b"] = 2, 3 })
- einfache Rechnungen mit Zahlen (30 * 60, 1 / 3, -2, 2 ^ 3)
- Typ-Casts `:: { ... }` / `:: Typ` werden übersprungen
- alles andere (Color3.fromRGB(...), Funktionsaufrufe, Variablen) wird als Raw-Objekt mit dem Quelltext behalten

Benutzung:
    mod = LuauModule("src/shared/Config/Luck.luau")
    mod.field("Luck", "baseLuck")            -> 1
    mod.field("Luck", "rarityExponent")      -> {"Uncommon": 0.5, ...}
    mod.local("list")                         -> [ {...}, ... ]   (local list: {...} = {...})

Nur die Python-Standardbibliothek. Läuft mit `python -I`.
"""

from __future__ import annotations

import re
from dataclasses import dataclass
from pathlib import Path


@dataclass
class Raw:
    """Ausdruck, den der Parser nicht ausrechnet (z. B. Color3.fromRGB(1, 2, 3))."""

    text: str

    def __repr__(self) -> str:  # pragma: no cover - nur Anzeige
        return f"Raw({self.text})"


_TOKEN_RE = re.compile(
    r"""
    (?P<ws>\s+)
  | (?P<longcomment>--\[(?P<eq1>=*)\[.*?\](?P=eq1)\])
  | (?P<comment>--[^\n]*)
  | (?P<longstr>\[(?P<eq2>=*)\[.*?\](?P=eq2)\])
  | (?P<str>"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*')
  | (?P<num>0[xX][0-9a-fA-F_]+|(?:\d[\d_]*\.?\d*|\.\d+)(?:[eE][+-]?\d+)?)
  | (?P<name>[A-Za-z_][A-Za-z0-9_]*)
  | (?P<op>::|\.\.\.|\.\.|==|~=|<=|>=|->|[{}\[\]().,;:=+\-*/^%#<>?|&])
    """,
    re.VERBOSE | re.DOTALL,
)


def tokenize(text: str, start: int = 0) -> list[tuple[str, str, int]]:
    tokens: list[tuple[str, str, int]] = []
    pos = start
    n = len(text)
    while pos < n:
        m = _TOKEN_RE.match(text, pos)
        if m is None:
            # unbekanntes Zeichen (z. B. Backtick-String): als Operator weitergeben
            tokens.append(("op", text[pos], pos))
            pos += 1
            continue
        kind = m.lastgroup
        value = m.group(0)
        if kind in ("ws", "comment", "longcomment"):
            pass
        elif kind in ("eq1", "eq2"):
            pass
        else:
            if kind == "longstr":
                kind = "str"
            tokens.append((kind, value, pos))
        pos = m.end()
    return tokens


def _unquote(s: str) -> str:
    if s.startswith("["):
        inner = s[s.index("[", 1) + 1 : s.rindex("]", 0, len(s) - 1)]
        return inner
    body = s[1:-1]
    out = []
    i = 0
    while i < len(body):
        c = body[i]
        if c == "\\" and i + 1 < len(body):
            nxt = body[i + 1]
            out.append({"n": "\n", "t": "\t", '"': '"', "'": "'", "\\": "\\"}.get(nxt, nxt))
            i += 2
        else:
            out.append(c)
            i += 1
    return "".join(out)


def _number(s: str) -> float | int:
    s = s.replace("_", "")
    if s.lower().startswith("0x"):
        return int(s, 16)
    if re.fullmatch(r"\d+", s):
        return int(s)
    return float(s)


class _Parser:
    def __init__(self, text: str, tokens: list[tuple[str, str, int]]):
        self.text = text
        self.tokens = tokens
        self.i = 0

    # --- Hilfen ---------------------------------------------------------
    def peek(self, k: int = 0) -> tuple[str, str, int]:
        j = self.i + k
        if j < len(self.tokens):
            return self.tokens[j]
        return ("eof", "", len(self.text))

    def next(self) -> tuple[str, str, int]:
        tok = self.peek()
        self.i += 1
        return tok

    def expect(self, value: str) -> None:
        tok = self.next()
        if tok[1] != value:
            raise ValueError(f"erwartet {value!r}, gefunden {tok[1]!r} bei {tok[2]}")

    def skip_balanced(self, open_: str, close: str) -> None:
        depth = 0
        while True:
            tok = self.next()
            if tok[0] == "eof":
                raise ValueError("unerwartetes Dateiende")
            if tok[1] == open_:
                depth += 1
            elif tok[1] == close:
                depth -= 1
                if depth == 0:
                    return

    def skip_type(self) -> None:
        """Überspringt eine Typ-Angabe nach `::` oder `:`."""
        tok = self.peek()
        if tok[1] == "{":
            self.skip_balanced("{", "}")
        elif tok[1] == "(":
            self.skip_balanced("(", ")")
            if self.peek()[1] == "->":
                self.next()
                self.skip_type()
        else:
            self.next()  # Name
            while self.peek()[1] == ".":
                self.next()
                self.next()
            if self.peek()[1] == "<":
                self.skip_balanced("<", ">")
        while self.peek()[1] in ("?",):
            self.next()
        if self.peek()[1] in ("|", "&"):
            self.next()
            self.skip_type()

    # --- Ausdrücke ------------------------------------------------------
    BINARY = {"+": 1, "-": 1, "*": 2, "/": 2, "%": 2, "^": 4}

    def expr(self, min_prec: int = 0):
        left = self.unary()
        while True:
            op = self.peek()[1]
            prec = self.BINARY.get(op)
            if prec is None or prec < min_prec or self.peek()[0] != "op":
                break
            self.next()
            right = self.expr(prec + (0 if op == "^" else 1))
            left = self._apply(op, left, right)
        if self.peek()[1] == "::":
            self.next()
            self.skip_type()
        return left

    @staticmethod
    def _apply(op: str, a, b):
        if isinstance(a, (int, float)) and isinstance(b, (int, float)) and not isinstance(a, bool) and not isinstance(b, bool):
            if op == "+":
                return a + b
            if op == "-":
                return a - b
            if op == "*":
                return a * b
            if op == "/":
                return a / b
            if op == "%":
                return a % b
            if op == "^":
                return a ** b
        return Raw(f"({a!r} {op} {b!r})")

    def unary(self):
        tok = self.peek()
        if tok[1] == "-" and tok[0] == "op":
            self.next()
            v = self.unary()
            return -v if isinstance(v, (int, float)) else Raw(f"-{v!r}")
        if tok[1] == "not":
            self.next()
            v = self.unary()
            return (not v) if isinstance(v, bool) else Raw(f"not {v!r}")
        return self.primary()

    def primary(self):
        kind, value, pos = self.peek()
        if kind == "num":
            self.next()
            return _number(value)
        if kind == "str":
            self.next()
            return _unquote(value)
        if kind == "name" and value in ("true", "false", "nil"):
            self.next()
            return {"true": True, "false": False, "nil": None}[value]
        if value == "{":
            return self.table()
        if value == "(":
            self.next()
            v = self.expr()
            self.expect(")")
            return v
        if kind == "name":
            # Name mit Feldzugriffen und Aufrufen: als Raw behalten
            start = pos
            self.next()
            end = pos + len(value)
            while True:
                nk, nv, npos = self.peek()
                if nv in (".", ":") and self.peek(1)[0] == "name":
                    self.next()
                    _, n2, p2 = self.next()
                    end = p2 + len(n2)
                elif nv == "(":
                    depth = 0
                    while True:
                        t = self.next()
                        if t[1] == "(":
                            depth += 1
                        elif t[1] == ")":
                            depth -= 1
                            if depth == 0:
                                end = t[2] + 1
                                break
                elif nv == "[":
                    depth = 0
                    while True:
                        t = self.next()
                        if t[1] == "[":
                            depth += 1
                        elif t[1] == "]":
                            depth -= 1
                            if depth == 0:
                                end = t[2] + 1
                                break
                else:
                    break
            return Raw(self.text[start:end])
        if kind == "name" and value == "function":
            raise ValueError("Funktionen werden nicht gelesen")
        raise ValueError(f"unerwartetes Token {value!r} bei {pos}")

    def table(self):
        self.expect("{")
        array: list = []
        mapping: dict = {}
        while self.peek()[1] != "}":
            kind, value, _ = self.peek()
            if value == "[":
                self.next()
                key = self.expr()
                self.expect("]")
                self.expect("=")
                mapping[key] = self.expr()
            elif kind == "name" and self.peek(1)[1] == "=" and self.peek(1)[0] == "op":
                self.next()
                self.next()
                mapping[value] = self.expr()
            else:
                array.append(self.expr())
            if self.peek()[1] in (",", ";"):
                self.next()
        self.expect("}")
        if mapping and array:
            for idx, v in enumerate(array, start=1):
                mapping[idx] = v
            return mapping
        if array:
            return array
        return mapping


class LuauModule:
    """Eine Luau-Datei. Liest Zuweisungen auf oberster Ebene (Spalte 0)."""

    def __init__(self, path: str | Path):
        self.path = Path(path)
        self.text = self.path.read_text(encoding="utf-8")
        self._tokens = tokenize(self.text)
        self._pos_index = {pos: idx for idx, (_, _, pos) in enumerate(self._tokens)}

    def _parse_at(self, char_pos: int):
        # erstes Token ab char_pos suchen
        idx = None
        for k, (_, _, pos) in enumerate(self._tokens):
            if pos >= char_pos:
                idx = k
                break
        if idx is None:
            raise ValueError("Position ausserhalb der Datei")
        parser = _Parser(self.text, self._tokens)
        parser.i = idx
        return parser.expr()

    def field(self, module_name: str, dotted: str):
        """Wert von `Module.a.b = <Ausdruck>` (Zeilenanfang). Fehlt die Zuweisung: KeyError."""
        pattern = re.compile(r"^" + re.escape(module_name) + r"\." + re.escape(dotted) + r"\s*=(?!=)\s*", re.M)
        m = pattern.search(self.text)
        if m is None:
            raise KeyError(f"{module_name}.{dotted} nicht gefunden in {self.path.name}")
        return self._parse_at(m.end())

    def has_field(self, module_name: str, dotted: str) -> bool:
        pattern = re.compile(r"^" + re.escape(module_name) + r"\." + re.escape(dotted) + r"\s*=(?!=)", re.M)
        return pattern.search(self.text) is not None

    def local(self, name: str):
        """Wert von `local name[: Typ] = <Ausdruck>` (Zeilenanfang)."""
        pattern = re.compile(r"^local\s+" + re.escape(name) + r"\b[^=\n]*=\s*", re.M)
        m = pattern.search(self.text)
        if m is None:
            raise KeyError(f"local {name} nicht gefunden in {self.path.name}")
        return self._parse_at(m.end())


def load_config(root: str | Path) -> dict:
    """Alle für Balancing und Simulation nötigen Werte aus src/shared/Config und src/shared/Data."""
    root = Path(root)
    cfg_dir = root / "src" / "shared" / "Config"
    data_dir = root / "src" / "shared" / "Data"

    rar = LuauModule(cfg_dir / "Rarities.luau")
    var = LuauModule(cfg_dir / "Variants.luau")
    luck = LuauModule(cfg_dir / "Luck.luau")
    draw = LuauModule(cfg_dir / "Draw.luau")
    eco = LuauModule(cfg_dir / "Economy.luau")
    lvl = LuauModule(cfg_dir / "Leveling.luau")
    sp = LuauModule(cfg_dir / "SeasonPass.luau")
    comp = LuauModule(cfg_dir / "Companions.luau")
    bat = LuauModule(cfg_dir / "Battle.luau")
    portals = LuauModule(cfg_dir / "Portals.luau")
    hyb = LuauModule(cfg_dir / "Hybrids.luau")
    mon = LuauModule(cfg_dir / "Monetization.luau")
    lab = LuauModule(cfg_dir / "Lab.luau")
    mm = LuauModule(cfg_dir / "Matchmaking.luau")
    pt_path = cfg_dir / "PlaytimeRewards.luau"
    pt = LuauModule(pt_path) if pt_path.exists() else None
    # Rebirth/Welten 07.12.2026 (Config/Rebirth.luau, Config/Worlds.luau). Fehlen die Dateien: kein Rebirth, alle Welten offen.
    rb_path = cfg_dir / "Rebirth.luau"
    rb = LuauModule(rb_path) if rb_path.exists() else None
    wd_path = cfg_dir / "Worlds.luau"
    wd = LuauModule(wd_path) if wd_path.exists() else None
    # Welle D 08.12.2026: Rebirth-Traits (Config/Traits.luau). Fehlt die Datei: keine Traits.
    tr_path = cfg_dir / "Traits.luau"
    tr = LuauModule(tr_path) if tr_path.exists() else None
    dino_stats = LuauModule(data_dir / "DinoStats.luau")
    hybrid_stats = LuauModule(data_dir / "HybridStats.luau")
    balance = LuauModule(data_dir / "Balance.luau")

    return {
        "rarities": rar.local("list"),
        "variants": var.local("list"),
        "variantRollOrder": var.field("Variants", "rollOrder"),
        "luck": {
            # mega fast-paced 08.12.2026: luckPerDraw, capMaxFactor (fehlen sie: 0 bzw. kein Höchstwert)
            **{key: luck.field("Luck", key) for key in ("luckPerDraw", "capMaxFactor") if luck.has_field("Luck", key)},
            # Welle E 08.12.2026: Pet-Glück im Produkt (Deckel stacking.caps.pets), Luck3x-Gamepass
            **{
                key: luck.field("Luck", key)
                for key in ("stacking", "gamepassMultipliers", "petLuckCountsForWorlds")
                if luck.has_field("Luck", key)
            },
            **{
            key: luck.field("Luck", key)
            for key in (
                "baseLuck",
                "luckPerWin",
                "maxEarnedLuck",
                "capPerRebirth",
                "maxCompanionLuck",
                "maxTotalLuck",
                "streakTiers",
                "gamepassMultiplier",
                "potion",
                "companionLuck",
                "rarityExponent",
                "rarityMaxProbability",
                "maxNonCommonShare",
            )
            },
        },
        "draw": {
            "cooldownSeconds": draw.field("Draw", "cooldownSeconds"),
            "fastOpenCooldownSeconds": draw.field("Draw", "fastOpenCooldownSeconds"),
            "cardsPerDraw": draw.field("Draw", "cardsPerDraw"),
            "tripleOpenCardsPerDraw": draw.field("Draw", "tripleOpenCardsPerDraw"),
            "inventory": draw.field("Draw", "inventory"),
        },
        "economy": {
            "currency": eco.field("Economy", "currency"),
            "currencyPerWin": eco.field("Economy", "currencyPerWin"),
            "currencyPerLoss": eco.field("Economy", "currencyPerLoss"),
            "xpPerWin": eco.field("Economy", "xpPerWin"),
            "xpPerLoss": eco.field("Economy", "xpPerLoss"),
            # fast-paced 07.12.2026: Fusionskosten nach Seltenheit des selteneren Elternteils (vorher fest fusionCost).
            "fusionCostByRarity": (
                eco.field("Economy", "fusionCostByRarity")
                if eco.has_field("Economy", "fusionCostByRarity")
                else None
            ),
            # Münzen-Wirtschaft 08.12.2026: der Verkauf bringt Münzen (Economy.coins), nicht mehr Fossilien.
            # Ältere Stände (Economy.sellPrice in Fossilien) werden noch gelesen.
            "coins": eco.field("Economy", "coins") if eco.has_field("Economy", "coins") else None,
            "sellPrice": eco.field("Economy", "sellPrice") if eco.has_field("Economy", "sellPrice") else None,
            "variantSellMultiplier": (
                eco.field("Economy", "variantSellMultiplier")
                if eco.has_field("Economy", "variantSellMultiplier")
                else None
            ),
            "hybridSellMultiplier": (
                eco.field("Economy", "hybridSellMultiplier")
                if eco.has_field("Economy", "hybridSellMultiplier")
                else None
            ),
            "packs": eco.field("Economy", "packs"),
            # Welle B 08.12.2026: Seltenheiten, deren Deckel pro Karte der Pack-Faktor capMultiplier anhebt
            "packCapRarities": (
                eco.field("Economy", "packCapRarities") if eco.has_field("Economy", "packCapRarities") else []
            ),
        },
        "leveling": {
            "maxLevel": lvl.field("Leveling", "maxLevel"),
            "xpCurve": lvl.field("Leveling", "xpCurve"),
            "fossilize": lvl.field("Leveling", "fossilize"),
        },
        "seasonPass": {
            "seasonLengthDays": sp.field("SeasonPass", "seasonLengthDays"),
            "tierCount": sp.field("SeasonPass", "tierCount"),
            "xpPerWin": sp.field("SeasonPass", "xpPerWin"),
            "xpPerLoss": sp.field("SeasonPass", "xpPerLoss"),
            "xpPerTier": sp.field("SeasonPass", "xpPerTier"),
            "free": sp.field("SeasonPass", "free"),
            "premium": sp.field("SeasonPass", "premium"),
        },
        "companions": {
            "freeSlots": comp.field("Companions", "freeSlots"),
            "tiers": comp.field("Companions", "tiers"),
            "variantLuckMultiplier": comp.field("Companions", "variantLuckMultiplier"),
            "maxLuckBonus": comp.field("Companions", "maxLuckBonus"),
            # Welle E 08.12.2026: Pets geben Münzen UND Glück (Profile je Art, Pet-Glück in Prozent)
            **{
                key: comp.field("Companions", key)
                for key in ("petProfiles", "petProfileByRole", "petProfileOverrides", "petLuck", "bestWeights")
                if comp.has_field("Companions", key)
            },
        },
        "battle": {
            "autoAttackIntervalSeconds": bat.field("Battle", "autoAttackIntervalSeconds"),
            "startCountdownSeconds": bat.field("Battle", "startCountdownSeconds"),
            "koSwapSeconds": bat.field("Battle", "koSwapSeconds"),
            "ratings": bat.field("Battle", "ratings"),
            "super": bat.field("Battle", "super"),
            "block": bat.field("Battle", "block"),
            "bossRaid": bat.field("Battle", "bossRaid"),
            "modes": bat.field("Battle", "modes"),
            "forfeitGivesFullReward": bat.field("Battle", "forfeitGivesFullReward"),
        },
        "matchmaking": {
            "bot": mm.field("Matchmaking", "bot"),
            "search": mm.field("Matchmaking", "search"),
        },
        "portals": portals.local("list"),
        "hybrids": hyb.local("list"),
        "monetization": {
            "gamepasses": mon.local("gamepasses"),
            "products": mon.local("products"),
        },
        "lab": {"result": lab.field("Lab", "result"), "costMultiplier": lab.field("Lab", "costMultiplier")},
        # fast-paced 07.12.2026: Spielzeit-Belohnungen (Config/PlaytimeRewards.luau), fehlt die Datei: keine.
        "playtime": (
            {
                "enabled": pt.field("PlaytimeRewards", "enabled"),
                "rewards": pt.field("PlaytimeRewards", "rewards"),
                # Welle E 08.12.2026: Gamepass der Sitzung (60 Min.)
                **(
                    {"sessionPass": pt.field("PlaytimeRewards", "sessionPass")}
                    if pt.has_field("PlaytimeRewards", "sessionPass")
                    else {}
                ),
            }
            if pt is not None
            else {"enabled": False, "rewards": []}
        ),
        # Rebirth/Welten 07.12.2026
        "rebirth": (
            {
                "enabled": rb.field("Rebirth", "enabled"),
                "luckFactorPerRebirth": rb.field("Rebirth", "luckFactorPerRebirth"),
                "requiredWorld": rb.field("Rebirth", "requiredWorld"),
                "maxCount": rb.field("Rebirth", "maxCount"),
                "price": rb.field("Rebirth", "price"),
                # Welle E 08.12.2026: Start-Glück nach dem Rebirth (Luck.startLuckFor)
                **({"luckBonus": rb.field("Rebirth", "luckBonus")} if rb.has_field("Rebirth", "luckBonus") else {}),
            }
            if rb is not None
            else {"enabled": False}
        ),
        "worlds": (
            {
                "enabled": wd.field("Worlds", "enabled"),
                "order": wd.field("Worlds", "order"),
                "startWorld": wd.field("Worlds", "startWorld"),
                # mega fast-paced 08.12.2026: 12 Etappen (je Welt I/II/III) statt fester Welten-Schwellen
                "startStage": wd.field("Worlds", "startStage"),
                "stages": wd.field("Worlds", "stages"),
                "stageBonus": wd.field("Worlds", "stageBonus"),
                "countTemporaryBoosts": wd.field("Worlds", "countTemporaryBoosts"),
            }
            if wd is not None
            else {"enabled": False}
        ),
        # Welle D 08.12.2026: Rebirth-Traits (Angebot, Deckel, Liste; Wirkungen rechnet progression.py nach)
        "traits": (
            {
                "enabled": tr.field("Traits", "enabled"),
                "offerSize": tr.field("Traits", "offerSize"),
                "tierWeights": tr.field("Traits", "tierWeights"),
                "tierOrder": tr.field("Traits", "tierOrder"),
                "caps": tr.field("Traits", "caps"),
                "list": tr.field("Traits", "list"),
            }
            if tr is not None
            else {"enabled": False}
        ),
        "dinoStats": dino_stats.local("DinoStats"),
        "hybridStats": hybrid_stats.local("HybridStats"),
        "balance": {
            key: balance.field("Balance", key)
            for key in (
                "RarityOrder",
                "StatMultiplier",
                "HpRarityFactor",
                "SpeedPerRarityStep",
                "ReferenceHp",
                "HybridRatingTarget",
                "Special",
                "Battle",
                "Level",
                "VariantStatBonus",
                "HybridStrengthFactor",
                "RarityStrength",
            )
        },
    }


if __name__ == "__main__":  # Selbsttest
    import json
    import sys

    root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[2]
    cfg = load_config(root)
    print(json.dumps({k: (len(v) if isinstance(v, (list, dict)) else v) for k, v in cfg.items()}, indent=1, default=str))
    print("Rarities:", [(r["id"], r["oneIn"]) for r in cfg["rarities"]])
    print("Luck:", cfg["luck"]["rarityExponent"], cfg["luck"]["streakTiers"])
    print("Dinos:", len(cfg["dinoStats"]), "Hybride:", len(cfg["hybridStats"]), len(cfg["hybrids"]))
