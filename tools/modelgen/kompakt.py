"""Schreibt die Modelldaten der Fusions-Hybride platzsparend (22.12.2026, Wunsch des Nutzers): ohne Kommentare und unnötige
Leerzeichen, Werte unverändert. Nach build.py ausführen, das wieder die lange Form schreibt.

Aufruf:  python -B tools/modelgen/kompakt.py [Name ...]     (ohne Namen: alle aus Config/DragonHybrids)
"""
import io
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
read = lambda p: io.open(p, encoding="utf-8").read()
names = sys.argv[1:] or re.findall(r'id = "Hybrid_(\w+)"', read(os.path.join(ROOT, "src", "shared", "Config", "DragonHybrids.luau")))
before = after = done = 0
for n in names:
    p = os.path.join(ROOT, "src", "shared", "ModelData", "Dragons", n + ".luau")
    if not os.path.exists(p):
        print("fehlt:", n)
        continue
    s = read(p)
    before += len(s)
    head = f"-- ERZEUGT aus tools/modelgen/dragons/{n}.py (build.py, kompakt.py), nicht von Hand ändern\n"
    body = []
    for line in s.split("\n"):
        assert line.count('"') % 2 == 0
        line = re.sub(r'^((?:[^"]|"[^"]*")*?)--.*$', r"\1", line).strip()
        if line:
            parts = re.split(r'("[^"]*")', line)
            body.append("".join(x if i % 2 else re.sub(r"\s*([{},=])\s*", r"\1", x) for i, x in enumerate(parts)))
    s = head + "\n".join(body).replace(",}", "}") + "\n"
    after += len(s)
    done += 1
    io.open(p, "w", encoding="utf-8", newline="\n").write(s)
print(f"{done} Modelle, {before / 1e6:.2f} MB -> {after / 1e6:.2f} MB")
