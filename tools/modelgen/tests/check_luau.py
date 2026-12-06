"""Rundlauf-Test des Luau-Exports: liest src/shared/ModelData/*/<Id>.luau wie der DinoBuilder
(Gelenk-Drehpunkt + Position + Quaternion), rechnet zurück in Modell-Koordinaten und vergleicht mit Python.

    python tools/modelgen/tests/check_luau.py [Id ...]
"""
import glob
import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MG = os.path.dirname(HERE)
ROOT = os.path.dirname(os.path.dirname(MG))
sys.path.insert(0, MG)
try:
    sys.stdout.reconfigure(encoding="utf-8")
except Exception:
    pass
from lib import load_module, STUDS_PER_UNIT  # noqa: E402

NUM = r"-?\d+(?:\.\d+)?"


def quat_to_mat(x, y, z, w):
    n = math.sqrt(x * x + y * y + z * z + w * w)
    x, y, z, w = x / n, y / n, z / n, w / n
    return ((1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)),
            (2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)),
            (2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)))


def parse(path):
    text = open(path, encoding="utf-8").read()
    joints = {}
    for m in re.finditer(r'\{ "(\w+)", "(\w*)", (' + NUM + '), (' + NUM + '), (' + NUM + r') \},', text):
        joints[m.group(1)] = tuple(float(m.group(i)) for i in (3, 4, 5))
    parts = []
    pat = (r'\{ "(\w+)", "(\w+)", "(\w+)", "([BWP])", (\d), \{ (' + NUM + '), (' + NUM + '), (' + NUM + r') \}, '
           r'\{ (' + NUM + '), (' + NUM + '), (' + NUM + r') \}(?:, \{ (' + NUM + '), (' + NUM + '), (' + NUM +
           '), (' + NUM + r') \})?')
    for m in re.finditer(pat, text):
        g = m.groups()
        q = tuple(float(v) for v in g[11:15]) if g[11] is not None else None
        parts.append(dict(name=g[0], joint=g[1], role=g[2], shape=g[3], lod=int(g[4]),
                          size=tuple(float(v) for v in g[5:8]), pos=tuple(float(v) for v in g[8:11]), quat=q))
    return joints, parts


def main(ids):
    paths = []
    for folder in ("Dinos", "Hybrids", "Fantasy"):
        paths += glob.glob(os.path.join(ROOT, "src", "shared", "ModelData", folder, "*.luau"))
    ok_all = True
    for path in sorted(paths):
        did = os.path.splitext(os.path.basename(path))[0]
        if ids and did not in ids:
            continue
        joints, parts = parse(path)
        d = load_module(did).build()
        k = STUDS_PER_UNIT * d.base_scale
        lo, hi = d.bbox()
        cx, cy = (lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2
        mine = {p.name: p for p in d.parts}
        worst_p = worst_r = worst_s = 0.0
        for p in parts:
            jp = joints[p["joint"]]
            w = tuple(jp[i] + p["pos"][i] for i in range(3))            # Roblox-Welt (Studs)
            model = (-w[2] / k + cx, -w[0] / k + cy, w[1] / k)            # zurück: x=-z, y=-x, z=y
            ref = mine[p["name"]]
            worst_p = max(worst_p, max(abs(model[i] - ref.pos[i]) for i in range(3)))
            size_m = (p["size"][2] / k, p["size"][0] / k, p["size"][1] / k)
            worst_s = max(worst_s, max(abs(size_m[i] - ref.size[i]) for i in range(3)))
            Rr = quat_to_mat(*p["quat"]) if p["quat"] else ((1, 0, 0), (0, 1, 0), (0, 0, 1))
            # lokale Achsen zurückrechnen: Modell-Achse X (vorne) = -Roblox-Z-Spalte usw.
            col = lambda c: (-Rr[2][c], -Rr[0][c], Rr[1][c])  # noqa: E731
            ax_x, ax_y, ax_z = tuple(-v for v in col(2)), tuple(-v for v in col(0)), col(1)
            for i, axis in enumerate((ax_x, ax_y, ax_z)):
                ref_axis = (ref.rot[0][i], ref.rot[1][i], ref.rot[2][i])
                worst_r = max(worst_r, max(abs(axis[j] - ref_axis[j]) for j in range(3)))
        ok = len(parts) == len(d.parts) and worst_p < 0.003 and worst_r < 0.002 and worst_s < 0.003
        ok_all &= ok
        print(f"{'OK ' if ok else 'ERR'} {did:<22} Teile {len(parts)}/{len(d.parts)}  Pos {worst_p:.4f}  "
              f"Rot {worst_r:.4f}  Grösse {worst_s:.4f}  Gelenke {len(joints)}")
    return 0 if ok_all else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
