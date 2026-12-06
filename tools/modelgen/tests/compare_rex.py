"""Vergleicht den Bibliotheks-Rex mit dem Original docs/rex_generator.py (Teile, Masse, Bounding Box).

    python tools/modelgen/tests/compare_rex.py
"""
import os
import re
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
MG = os.path.dirname(HERE)
ROOT = os.path.dirname(os.path.dirname(MG))
sys.path.insert(0, MG)
try:
    sys.stdout.reconfigure(encoding="utf-8")
except Exception:
    pass

from lib import load_module, pitch  # noqa: E402

NUM = r"(-?[\d.]+)"


def original():
    tmp = tempfile.mkdtemp()
    subprocess.run([sys.executable, "-I", os.path.join(ROOT, "docs", "rex_generator.py")], cwd=tmp, check=True,
                   capture_output=True)
    parts = {}
    for line in open(os.path.join(tmp, "rex7.forma"), encoding="utf-8"):
        m = re.match(r"(\w+) = (box|cone)\((.*?)\)(.*)\| move\(" + NUM + ", " + NUM + ", " + NUM + r"\)", line)
        if not m:
            continue
        name, kind, args = m.group(1), m.group(2), [float(a.split("=")[-1]) for a in m.group(3).split(",")]
        pos = tuple(float(m.group(i)) for i in (5, 6, 7))
        if kind == "box":
            size = tuple(args[:3])
        else:
            r, h = args[0], args[2]
            size = (r * 2 ** 0.5, r * 2 ** 0.5 * 0.75, h)
        parts[name] = (kind, size, pos)
    return parts


def main():
    orig = original()
    d = load_module("TyrannosaurusRex").build()
    mine = {p.name: p for p in d.parts}
    print(f"Original: {len(orig)} Teile   Bibliothek: {len(mine)} Teile")
    missing = sorted(set(orig) - set(mine))
    extra = sorted(set(mine) - set(orig))
    print("fehlen:", missing or "-", " zusätzlich:", extra or "-")
    # gemeinsamer Höhenversatz (Original stellt auf die Füsse, Bibliothek auf den tiefsten Punkt)
    common = [n for n in orig if n in mine]
    dz = sum(mine[n].pos[2] - orig[n][2][2] for n in common) / len(common)
    worst_p, worst_s = (0, ""), (0, "")
    for n in common:
        _, size, pos = orig[n]
        p = mine[n]
        dp = max(abs(p.pos[0] - pos[0]), abs(p.pos[1] - pos[1]), abs(p.pos[2] - dz - pos[2]))
        ds = max(abs(a - b) for a, b in zip(sorted(p.size), sorted(size)))
        worst_p = max(worst_p, (dp, n))
        worst_s = max(worst_s, (ds, n))
    print(f"Höhenversatz {dz:+.4f}  max. Positionsabweichung {worst_p[0]:.4f} ({worst_p[1]})  "
          f"max. Grössenabweichung {worst_s[0]:.4f} ({worst_s[1]})")
    lo = [min(v[2][i] for v in orig.values()) for i in range(3)]
    hi = [max(v[2][i] for v in orig.values()) for i in range(3)]
    mlo = [min(p.pos[i] for p in d.parts) for i in range(3)]
    mhi = [max(p.pos[i] for p in d.parts) for i in range(3)]
    print("Mittelpunkt-BBox Original  ", [round(hi[i] - lo[i], 3) for i in range(3)])
    print("Mittelpunkt-BBox Bibliothek", [round(mhi[i] - mlo[i], 3) for i in range(3)])
    blo, bhi = d.bbox()
    print("Volle BBox Bibliothek (L,B,H)", [round(bhi[i] - blo[i], 3) for i in range(3)])
    ok = not missing and not extra and worst_p[0] < 0.01 and worst_s[0] < 0.01
    print("ERGEBNIS:", "identisch" if ok else "Abweichungen")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
