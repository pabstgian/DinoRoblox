#!/usr/bin/env python3
"""
check_requires.py - prüft jedes `require(...)` im Luau-Code gegen den Rojo-Baum (Fehler-Runde 07.12.2026).

Baut den Instanz-Baum so, wie Rojo 7 ihn aus default.project.json und den Ordnern erzeugt:
  - Ordner mit init.luau = ModuleScript, init.server.luau = Script, init.client.luau = LocalScript, sonst Folder
  - Name.luau = ModuleScript, Name.server.luau = Script, Name.client.luau = LocalScript, Name.json = ModuleScript,
    Name.model.json / .rbxm / .rbxmx = Modell (Inhalt unbekannt), Name.txt = StringValue, Name.csv = LocalizationTable
  - andere Dateien (.md, .gitkeep, .meta.json) erzeugen keine Instanz
Dann wird jedes require-Argument aufgelöst:
  - Anfang: `script`, `game`, `game:GetService("…")` oder eine lokale Variable, der vorher ein solcher Pfad
    zugewiesen wurde (`local Shared = ReplicatedStorage:WaitForChild("Shared")`)
  - Schritte: `.Name`, `["Name"]`, `.Parent`, `:WaitForChild("Name")`, `:FindFirstChild("Name")`
  - Typ-Umwandlungen (`:: ModuleScript`, `:: any`) und Klammern werden ignoriert
  - Hilfsfunktionen wie `requireChild(parent, "Name")` gelten als require(parent:WaitForChild("Name")),
    `pcall(require, Ausdruck)` wie require(Ausdruck)
Fehler: Ziel fehlt im Baum oder ist kein ModuleScript. Dynamische Aufrufe (Variable unbekannt, Name aus einer
Variablen) werden nur gezählt und mit --verbose aufgelistet.
Zusätzlich: Namen wie callService("LevelingService", …) / getController("MenuController") müssen als Modul
im Baum stehen (diese Dienste werden verzögert über FindFirstChild(name) geladen).

Aufruf: python -I tools/sim/check_requires.py [--verbose]
Rückgabewert 1, wenn ein Fehler gefunden wurde, sonst 0.
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "default.project.json"

#: Hilfsfunktionen, die wie require(parent:WaitForChild(name)) wirken.
REQUIRE_HELPERS = ("requireChild",)

#: Roblox-Dienste, die im Projekt nicht vorkommen, aber gültig sind (Zugriff darunter = unbekannt, kein Fehler).
KNOWN_SERVICES = {
    "Players", "RunService", "TweenService", "UserInputService", "HttpService", "MarketplaceService",
    "DataStoreService", "MessagingService", "TeleportService", "SoundService", "Lighting", "Workspace",
    "StarterGui", "StarterPack", "ContextActionService", "GuiService", "CollectionService", "Debris",
    "TextService", "PhysicsService", "ProximityPromptService", "BadgeService", "SocialService",
    "LocalizationService", "PolicyService", "AssetService", "ContentProvider", "TextChatService",
    "ServerStorage", "ReplicatedFirst", "Chat", "Teams", "MemoryStoreService", "AnalyticsService",
}


class Node:
    def __init__(self, name: str, cls: str, source: Path | None = None, opaque: bool = False):
        self.name = name
        self.cls = cls
        self.source = source
        self.opaque = opaque  # Inhalt unbekannt (Modell-Datei, fremder Dienst)
        self.parent: Node | None = None
        self.children: dict[str, Node] = {}

    def add(self, child: "Node") -> "Node":
        child.parent = self
        self.children[child.name] = child
        return child

    def path(self) -> str:
        parts = []
        node: Node | None = self
        while node is not None and node.cls != "DataModel":
            parts.append(node.name)
            node = node.parent
        return ".".join(reversed(parts)) or "game"


class Unknown:
    """Wert, der sich nicht statisch auflösen lässt (kein Fehler)."""

    def __init__(self, why: str):
        self.why = why


class Missing:
    """Pfad zeigt auf etwas, das es im Baum nicht gibt (Fehler)."""

    def __init__(self, where: str):
        self.where = where


# ---------------------------------------------------------------------------
# Baum aus Projekt und Dateisystem
# ---------------------------------------------------------------------------

SCRIPT_SUFFIXES = [
    (".server.luau", "Script"), (".server.lua", "Script"),
    (".client.luau", "LocalScript"), (".client.lua", "LocalScript"),
    (".luau", "ModuleScript"), (".lua", "ModuleScript"),
]
INIT_FILES = [
    ("init.luau", "ModuleScript"), ("init.lua", "ModuleScript"),
    ("init.server.luau", "Script"), ("init.server.lua", "Script"),
    ("init.client.luau", "LocalScript"), ("init.client.lua", "LocalScript"),
]
file_nodes: dict[Path, Node] = {}


def build_dir(name: str, path: Path) -> Node:
    cls, source = "Folder", None
    init_names = set()
    for file_name, init_cls in INIT_FILES:
        candidate = path / file_name
        if candidate.is_file():
            cls, source = init_cls, candidate
            init_names.add(file_name)
            break
    node = Node(name, cls, source or path)
    if source is not None:
        file_nodes[source.resolve()] = node
    for entry in sorted(path.iterdir()):
        if entry.name in init_names or entry.name.endswith(".meta.json"):
            continue
        child = build_entry(entry)
        if child is not None:
            node.add(child)
    return node


def build_entry(entry: Path) -> Node | None:
    if entry.is_dir():
        return build_dir(entry.name, entry)
    name = entry.name
    for suffix, cls in SCRIPT_SUFFIXES:
        if name.endswith(suffix):
            node = Node(name[: -len(suffix)], cls, entry)
            file_nodes[entry.resolve()] = node
            return node
    if name.endswith(".project.json"):
        return None
    if name.endswith(".model.json"):
        try:
            cls = json.loads(entry.read_text(encoding="utf-8")).get("ClassName", "Model")
        except (OSError, ValueError):
            cls = "Model"
        return Node(name[: -len(".model.json")], cls, entry, opaque=True)
    if name.endswith(".json"):
        return Node(name[: -len(".json")], "ModuleScript", entry)
    if name.endswith((".rbxm", ".rbxmx")):
        return Node(entry.stem, "Model", entry, opaque=True)
    if name.endswith(".txt"):
        return Node(entry.stem, "StringValue", entry)
    if name.endswith(".csv"):
        return Node(entry.stem, "LocalizationTable", entry)
    return None


def build_project_node(name: str, spec: dict, base: Path) -> Node:
    if "$path" in spec:
        target = (base / spec["$path"]).resolve()
        node = build_dir(name, target) if target.is_dir() else build_entry(target)
        if node is None:
            node = Node(name, spec.get("$className", "Folder"), target)
        node.name = name
        if "$className" in spec and node.cls == "Folder":
            node.cls = spec["$className"]
    else:
        node = Node(name, spec.get("$className", "Folder"))
    for key, value in spec.items():
        if not key.startswith("$") and isinstance(value, dict):
            node.add(build_project_node(key, value, base))
    return node


def build_tree() -> Node:
    project = json.loads(PROJECT.read_text(encoding="utf-8"))
    root = build_project_node("game", project["tree"], PROJECT.parent)
    root.cls = "DataModel"
    return root


# ---------------------------------------------------------------------------
# Luau lesen
# ---------------------------------------------------------------------------

LEX_RE = re.compile(r"""["'`]|--|\[=*\[""")
COMMENT_LONG_RE = re.compile(r"--\[(=*)\[")
STRING_LONG_RE = re.compile(r"\[(=*)\[")
_strip_cache: dict[Path, str] = {}


def strip_comments(text: str) -> str:
    """Kommentare durch Leerzeichen ersetzen (Zeilennummern bleiben gleich). Texte bleiben erhalten."""
    out = []
    i, n = 0, len(text)
    while i < n:
        m = LEX_RE.search(text, i)
        if m is None:
            out.append(text[i:])
            break
        out.append(text[i : m.start()])
        i = m.start()
        token = m.group(0)
        if token in ("\"", "'", "`"):
            j = i + 1
            while j < n and text[j] != token and text[j] != "\n":
                j += 2 if text[j] == "\\" else 1
            out.append(text[i : j + 1])
            i = j + 1
        elif token == "--":
            long = COMMENT_LONG_RE.match(text, i)
            if long:
                close = text.find("]" + long.group(1) + "]", i)
                stop = n if close < 0 else close + len(long.group(1)) + 2
            else:
                close = text.find("\n", i)
                stop = n if close < 0 else close
            out.append(re.sub(r"[^\n]", " ", text[i:stop]))
            i = stop
        else:
            long = STRING_LONG_RE.match(text, i)
            close = text.find("]" + long.group(1) + "]", i)
            stop = n if close < 0 else close + len(long.group(1)) + 2
            out.append(text[i:stop])
            i = stop
    return "".join(out)


def stripped(path: Path) -> str:
    """Datei ohne Kommentare (zwischengespeichert)."""
    key = path.resolve()
    if key not in _strip_cache:
        _strip_cache[key] = strip_comments(path.read_text(encoding="utf-8", errors="replace"))
    return _strip_cache[key]


TOKEN_RE = re.compile(r'\s*(?:(?P<str>"(?:[^"\\]|\\.)*"|\'(?:[^\'\\]|\\.)*\')|(?P<num>\d+(?:\.\d+)?)|(?P<id>[A-Za-z_]\w*)|(?P<op>::|[.:()\[\],]))')


def tokenize(expr: str) -> list[tuple[str, str]] | None:
    tokens, pos = [], 0
    while pos < len(expr):
        if expr[pos:].strip() == "":
            break
        m = TOKEN_RE.match(expr, pos)
        if not m:
            return None
        kind = m.lastgroup
        tokens.append((kind, m.group(kind)))
        pos = m.end()
    return tokens


def drop_casts(tokens: list[tuple[str, str]]) -> list[tuple[str, str]]:
    """`:: Typ` entfernen (Typ = Name mit Punkten, optional ?)."""
    out, i = [], 0
    while i < len(tokens):
        if tokens[i] == ("op", "::"):
            i += 1
            while i < len(tokens) and (tokens[i][0] == "id" or tokens[i] == ("op", ".")):
                i += 1
            continue
        out.append(tokens[i])
        i += 1
    return out


class Resolver:
    def __init__(self, tree: Node, script: Node, env: dict[str, object]):
        self.tree = tree
        self.script = script
        self.env = env

    def service(self, name: str):
        node = self.tree.children.get(name)
        if node is not None:
            return node
        if name in KNOWN_SERVICES:
            return Unknown(f"Dienst {name} (nicht im Projekt)")
        return Missing(f'game:GetService("{name}")')

    def child(self, value, name: str):
        if isinstance(value, (Unknown, Missing)):
            return value
        if value.opaque:
            return Unknown(f"{value.path()} ist eine Modell-Datei")
        found = value.children.get(name)
        if found is None:
            return Missing(f"{value.path()}.{name}")
        return found

    def resolve(self, expr: str):
        tokens = tokenize(expr)
        if tokens is None:
            return Unknown("nicht lesbar")
        tokens = drop_casts(tokens)
        value, rest = self.parse(tokens)
        if rest:
            return Unknown("Ausdruck zu komplex")
        return value

    def parse(self, tokens):
        if not tokens:
            return Unknown("leer"), []
        kind, text = tokens[0]
        if (kind, text) == ("op", "("):
            depth, j = 0, 0
            for j, tok in enumerate(tokens):
                if tok == ("op", "("):
                    depth += 1
                elif tok == ("op", ")"):
                    depth -= 1
                    if depth == 0:
                        break
            inner, _ = self.parse(tokens[1:j])
            value, rest = inner, tokens[j + 1 :]
        elif kind == "id":
            if text == "script":
                value = self.script
            elif text == "game":
                value = self.tree
            elif text in self.env:
                value = self.env[text]
            else:
                return Unknown(f"Variable {text}"), []
            rest = tokens[1:]
        else:
            return Unknown("kein Instanz-Ausdruck"), []
        return self.postfix(value, rest)

    def postfix(self, value, tokens):
        i = 0
        while i < len(tokens):
            tok = tokens[i]
            if tok == ("op", ".") and i + 1 < len(tokens) and tokens[i + 1][0] == "id":
                name = tokens[i + 1][1]
                if name == "Parent":
                    if isinstance(value, Node):
                        value = value.parent if value.parent is not None else Missing(f"{value.path()}.Parent")
                else:
                    value = self.child(value, name)
                i += 2
            elif tok == ("op", "[") and i + 2 < len(tokens) and tokens[i + 1][0] == "str" and tokens[i + 2] == ("op", "]"):
                value = self.child(value, tokens[i + 1][1][1:-1])
                i += 3
            elif tok == ("op", ":") and i + 2 < len(tokens) and tokens[i + 1][0] == "id" and tokens[i + 2] == ("op", "("):
                method = tokens[i + 1][1]
                depth, j = 0, i + 2
                while j < len(tokens):
                    if tokens[j] == ("op", "("):
                        depth += 1
                    elif tokens[j] == ("op", ")"):
                        depth -= 1
                        if depth == 0:
                            break
                    j += 1
                args = tokens[i + 3 : j]
                first = args[0] if args else None
                if method in ("WaitForChild", "FindFirstChild") and first and first[0] == "str":
                    value = self.child(value, first[1][1:-1])
                elif method == "GetService" and first and first[0] == "str" and value is self.tree:
                    value = self.service(first[1][1:-1])
                else:
                    return Unknown(f":{method}(...)"), []
                i = j + 1
            else:
                return value, tokens[i:]
        return value, []


def call_args(text: str, open_index: int) -> tuple[str, int] | None:
    """Text zwischen der Klammer bei open_index und der passenden schliessenden Klammer."""
    depth, i = 0, open_index
    while i < len(text):
        c = text[i]
        if c in "\"'":
            j = i + 1
            while j < len(text) and text[j] != c:
                j += 2 if text[j] == "\\" else 1
            i = j
        elif c == "(":
            depth += 1
        elif c == ")":
            depth -= 1
            if depth == 0:
                return text[open_index + 1 : i], i
        i += 1
    return None


def split_top_level_comma(args: str) -> list[str]:
    parts, depth, start, i = [], 0, 0, 0
    while i < len(args):
        c = args[i]
        if c in "\"'":
            j = i + 1
            while j < len(args) and args[j] != c:
                j += 2 if args[j] == "\\" else 1
            i = j
        elif c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
        elif c == "," and depth == 0:
            parts.append(args[start:i])
            start = i + 1
        i += 1
    parts.append(args[start:])
    return [p.strip() for p in parts]


ASSIGN_RE = re.compile(r"\blocal\s+([A-Za-z_]\w*)\s*(?::\s*[^=\n]+?)?\s*=\s*(?!=)")
CALL_RE = re.compile(r"(?<![\w.:])(require|" + "|".join(REQUIRE_HELPERS) + r")\s*\(")
#: Neue Zuweisung ohne `local` (z. B. in einer Schleife): die Variable gilt danach als unbekannt.
REASSIGN_RE = re.compile(r"(?m)^[ 	]*([A-Za-z_]\w*)\s*=(?!=)")


def check_file(path: Path, tree: Node, problems: list, unknown: list) -> int:
    script = file_nodes.get(path.resolve())
    if script is None:
        return 0
    text = stripped(path)
    env: dict[str, object] = {}
    # Zuweisungen und Aufrufe in Textreihenfolge abarbeiten.
    events = []
    for m in ASSIGN_RE.finditer(text):
        line_end = text.find("\n", m.end())
        expr = text[m.end() : line_end if line_end >= 0 else len(text)]
        events.append((m.start(), "assign", m.group(1), expr))
    for m in REASSIGN_RE.finditer(text):
        events.append((m.start(), "reassign", m.group(1), ""))
    for m in CALL_RE.finditer(text):
        if re.search(r"function\s+$", text[max(0, m.start() - 20) : m.start()]):
            continue  # Definition der Hilfsfunktion, kein Aufruf
        found = call_args(text, m.end() - 1)
        if found:
            events.append((m.start(), "call", m.group(1), found[0]))
    # pcall(require, Ausdruck) wie require(Ausdruck)
    for m in re.finditer(r"(?<![\w.:])pcall\s*\(", text):
        found = call_args(text, m.end() - 1)
        if found:
            args = split_top_level_comma(found[0])
            if len(args) == 2 and args[0] == "require":
                events.append((m.start(), "call", "require", args[1]))
    events.sort(key=lambda e: e[0])
    count = 0
    for pos, kind, name, payload in events:
        line = text.count("\n", 0, pos) + 1
        resolver = Resolver(tree, script, env)
        if kind == "reassign":
            env.pop(name, None)
            continue
        if kind == "assign":
            expr = payload.strip().rstrip(";")
            if CALL_RE.search(expr) or not re.match(r"[\w(]", expr):
                env.pop(name, None)
                continue
            value = resolver.resolve(expr)
            if isinstance(value, Node) or isinstance(value, Missing):
                env[name] = value
            else:
                env.pop(name, None)
            continue
        count += 1
        rel = path.relative_to(ROOT).as_posix()
        if name == "require":
            target = resolver.resolve(payload)
            shown = payload.strip()
        else:
            args = split_top_level_comma(payload)
            if len(args) != 2 or not re.fullmatch(r'"[^"]*"', args[1]):
                unknown.append((rel, line, f"{name}({payload.strip()})", "Name nicht als Text"))
                continue
            parent = resolver.resolve(args[0])
            target = resolver.child(parent, args[1][1:-1]) if not isinstance(parent, (Unknown, Missing)) else parent
            shown = f"{name}({payload.strip()})"
        if isinstance(target, Missing):
            problems.append((rel, line, shown, f"fehlt im Rojo-Baum: {target.where}"))
        elif isinstance(target, Unknown):
            unknown.append((rel, line, shown, target.why))
        elif target.cls != "ModuleScript":
            problems.append((rel, line, shown, f"{target.path()} ist {target.cls}, kein ModuleScript"))
    return count


#: Roblox-Klassen und -Dienste mit Endung Service/Controller (kein eigenes Modul).
ROBLOX_NAMES = KNOWN_SERVICES | {"ReplicatedStorage", "ServerScriptService", "StarterPlayer", "AnimationController"}


def check_lazy_names(tree: Node, problems: list) -> int:
    """Namen wie callService("LevelingService", …): ein Modul mit diesem Namen muss im Baum stehen."""
    modules = set()

    def walk(node: Node):
        if node.cls == "ModuleScript":
            modules.add(node.name)
        for child in node.children.values():
            walk(child)

    walk(tree)
    count = 0
    for path in sorted(file_nodes):
        if path.suffix not in (".luau", ".lua"):
            continue
        text = stripped(path)
        for m in re.finditer(r'\b[A-Za-z_]\w*\(\s*"([A-Za-z]+(?:Service|Controller))"', text):
            name = m.group(1)
            if name in ROBLOX_NAMES:
                continue
            count += 1
            if name not in modules:
                line = text.count("\n", 0, m.start()) + 1
                rel = path.relative_to(ROOT).as_posix()
                problems.append((rel, line, m.group(0) + ")", "kein Modul mit diesem Namen im Rojo-Baum"))
    return count


def main() -> int:
    verbose = "--verbose" in sys.argv
    tree = build_tree()
    problems: list = []
    unknown: list = []
    total = 0
    for path in sorted(file_nodes):
        if path.suffix in (".luau", ".lua"):
            total += check_file(path, tree, problems, unknown)
    lazy = check_lazy_names(tree, problems)
    print(f"# require-Prüfung gegen den Rojo-Baum ({PROJECT.name})\n")
    print(f"- Dateien: {sum(1 for p in file_nodes if p.suffix in ('.luau', '.lua'))}")
    print(f"- require-Aufrufe: {total} (aufgelöst: {total - len(unknown)}, dynamisch/unbekannt: {len(unknown)})")
    print(f"- Dienst-/Controller-Namen in verzögerten Aufrufen: {lazy}")
    print(f"- Fehler: {len(problems)}\n")
    for rel, line, shown, why in problems:
        print(f"FEHLER {rel}:{line}: {shown} -> {why}")
    if verbose and unknown:
        print("\nNicht statisch auflösbar (kein Fehler):")
        for rel, line, shown, why in unknown:
            print(f"  {rel}:{line}: {shown} ({why})")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
