"""eggmodels.py - die 28 Voxel-Ei-Modelle (assets/eggs/pc/<EggId>.glb) als Flächen-Netz für die Bilder.

Die Modelle sind Ei + Nest + Scheibe aus einem Stück (Voxel-Stil, ca. 17'000 bis 19'000 Dreiecke). Für den
Software-Renderer werden sie vereinfacht:
  1. Dreiecke lesen (glTF 2.0, nur POSITION und Material-Farbe, Knoten-Transformationen werden angewendet).
  2. Standard (res = None): die Original-Dreiecke, je 2 zu einem Viereck (volle Qualität, ca. 9'000 bis 10'000
     Flächen je Ei).
  3. Schneller (res = Zahl): Würfel-Gitter mit `res` Zellen über die grösste Kante, Farbe je Zelle =
     flächengewichtete Mehrheit, nur Flächen zur Aussenluft, gleichfarbige Nachbarflächen zusammengefasst.
Ergebnis: Flächen in Modell-Einheiten, Fuss auf y = 0, Mitte der Grundfläche auf x = z = 0, Durchmesser der
Grundfläche (grösste waagrechte Kante) = 1. `world_faces` skaliert und setzt sie an einen CFrame.

Nur für tools/mapview (Bilder). Im Spiel werden die Modelle in Studio importiert (docs/systeme/Map.md, Eier-Tribüne).
"""
from __future__ import annotations

import json
import math
import os
import struct

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
MODEL_DIR = os.path.join(ROOT, "assets", "eggs", "pc")

_CACHE: dict = {}

_COMP = {5120: ("b", 1), 5121: ("B", 1), 5122: ("h", 2), 5123: ("H", 2), 5125: ("I", 4), 5126: ("f", 4)}
_NCOMP = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def path_of(egg_id: str) -> str:
    return os.path.join(MODEL_DIR, f"{egg_id}.glb")


def available(egg_id: str) -> bool:
    return os.path.isfile(path_of(egg_id))


def _read_glb(path):
    data = open(path, "rb").read()
    magic, _version, _length = struct.unpack_from("<4sII", data, 0)
    if magic != b"glTF":
        raise ValueError(f"keine GLB-Datei: {path}")
    off = 12
    js, binary = None, b""
    while off < len(data):
        clen, ctype = struct.unpack_from("<I4s", data, off)
        chunk = data[off + 8: off + 8 + clen]
        if ctype == b"JSON":
            js = json.loads(chunk.decode("utf-8"))
        elif ctype == b"BIN\x00":
            binary = chunk
        off += 8 + clen
    return js, binary


def _accessor(js, binary, idx):
    acc = js["accessors"][idx]
    view = js["bufferViews"][acc["bufferView"]]
    fmt, size = _COMP[acc["componentType"]]
    n = _NCOMP[acc["type"]]
    stride = view.get("byteStride") or size * n
    base = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    out = []
    for i in range(acc["count"]):
        vals = struct.unpack_from("<" + fmt * n, binary, base + i * stride)
        out.append(vals if n > 1 else vals[0])
    return out


def _mat_mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(4)) for j in range(4)] for i in range(4)]


def _node_matrix(node):
    if "matrix" in node:
        m = node["matrix"]  # spaltenweise
        return [[m[c * 4 + r] for c in range(4)] for r in range(4)]
    tx, ty, tz = node.get("translation", (0.0, 0.0, 0.0))
    qx, qy, qz, qw = node.get("rotation", (0.0, 0.0, 0.0, 1.0))
    sx, sy, sz = node.get("scale", (1.0, 1.0, 1.0))
    r = [
        [1 - 2 * (qy * qy + qz * qz), 2 * (qx * qy - qz * qw), 2 * (qx * qz + qy * qw)],
        [2 * (qx * qy + qz * qw), 1 - 2 * (qx * qx + qz * qz), 2 * (qy * qz - qx * qw)],
        [2 * (qx * qz - qy * qw), 2 * (qy * qz + qx * qw), 1 - 2 * (qx * qx + qy * qy)],
    ]
    return [
        [r[0][0] * sx, r[0][1] * sy, r[0][2] * sz, tx],
        [r[1][0] * sx, r[1][1] * sy, r[1][2] * sz, ty],
        [r[2][0] * sx, r[2][1] * sy, r[2][2] * sz, tz],
        [0.0, 0.0, 0.0, 1.0],
    ]


def _apply(m, p):
    return (
        m[0][0] * p[0] + m[0][1] * p[1] + m[0][2] * p[2] + m[0][3],
        m[1][0] * p[0] + m[1][1] * p[1] + m[1][2] * p[2] + m[1][3],
        m[2][0] * p[0] + m[2][1] * p[1] + m[2][2] * p[2] + m[2][3],
    )


def _srgb(c):
    c = max(0.0, min(1.0, c))
    v = c * 12.92 if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055
    return int(round(v * 255))


def _material_info(mat):
    pbr = mat.get("pbrMetallicRoughness", {})
    r, g, b, _a = pbr.get("baseColorFactor", (1.0, 1.0, 1.0, 1.0))
    color = (_srgb(r), _srgb(g), _srgb(b))
    emis = mat.get("emissiveFactor", (0.0, 0.0, 0.0))
    strength = mat.get("extensions", {}).get("KHR_materials_emissive_strength", {}).get("emissiveStrength", 1.0)
    glow = max(emis) * strength
    if glow > 0.05:
        e = (_srgb(emis[0]), _srgb(emis[1]), _srgb(emis[2]))
        t = min(0.6, glow)
        color = tuple(int(round(color[i] + (e[i] - color[i]) * t)) for i in range(3))
    material = "Neon" if glow >= 0.5 else ("Metal" if pbr.get("metallicFactor", 0.0) >= 0.5 else "SmoothPlastic")
    return color, material


def _triangles(path):
    """[(a, b, c, color, material)] in Modell-Koordinaten (glTF: +Y oben)."""
    js, binary = _read_glb(path)
    mats = [_material_info(m) for m in js.get("materials", [])]
    tris = []

    def walk(idx, parent):
        node = js["nodes"][idx]
        m = _mat_mul(parent, _node_matrix(node))
        if "mesh" in node:
            for prim in js["meshes"][node["mesh"]]["primitives"]:
                if prim.get("mode", 4) != 4:
                    continue
                pos = [_apply(m, p) for p in _accessor(js, binary, prim["attributes"]["POSITION"])]
                ind = _accessor(js, binary, prim["indices"]) if "indices" in prim else list(range(len(pos)))
                color, material = mats[prim["material"]] if "material" in prim and mats else ((200, 200, 200), "SmoothPlastic")
                for i in range(0, len(ind) - 2, 3):
                    tris.append((pos[ind[i]], pos[ind[i + 1]], pos[ind[i + 2]], color, material))
        for child in node.get("children", ()):
            walk(child, m)

    ident = [[1.0 if i == j else 0.0 for j in range(4)] for i in range(4)]
    scene = js.get("scenes", [{"nodes": list(range(len(js["nodes"])))}])[js.get("scene", 0)]
    for root in scene["nodes"]:
        walk(root, ident)
    return tris


_DIRS = [((1, 0, 0), 0), ((-1, 0, 0), 0), ((0, 1, 0), 1), ((0, -1, 0), 1), ((0, 0, 1), 2), ((0, 0, -1), 2)]


def _voxelize(tris, res):
    lo = [min(min(t[0][i], t[1][i], t[2][i]) for t in tris) for i in range(3)]
    hi = [max(max(t[0][i], t[1][i], t[2][i]) for t in tris) for i in range(3)]
    ext = [hi[i] - lo[i] for i in range(3)]
    cell = max(ext) / res
    dims = [max(1, int(math.ceil(ext[i] / cell - 1e-6))) for i in range(3)]
    votes: dict = {}
    for a, b, c, color, material in tris:
        ux, uy, uz = b[0] - a[0], b[1] - a[1], b[2] - a[2]
        vx, vy, vz = c[0] - a[0], c[1] - a[1], c[2] - a[2]
        nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
        area2 = math.sqrt(nx * nx + ny * ny + nz * nz)
        if area2 <= 1e-12:
            continue
        nx, ny, nz = nx / area2, ny / area2, nz / area2
        # Stichproben auf dem Dreieck (mehr bei grossen Dreiecken), leicht nach innen versetzt
        steps = max(1, min(6, int(math.sqrt(area2 / 2) / cell * 2) + 1))
        w = area2 / 2 / (steps * (steps + 1) / 2)
        for i in range(steps):
            for j in range(steps - i):
                s, t = (i + 1 / 3) / steps, (j + 1 / 3) / steps
                px = a[0] + ux * s + vx * t - nx * cell * 0.25
                py = a[1] + uy * s + vy * t - ny * cell * 0.25
                pz = a[2] + uz * s + vz * t - nz * cell * 0.25
                key = (
                    min(dims[0] - 1, max(0, int((px - lo[0]) / cell))),
                    min(dims[1] - 1, max(0, int((py - lo[1]) / cell))),
                    min(dims[2] - 1, max(0, int((pz - lo[2]) / cell))),
                )
                cv = votes.setdefault(key, {})
                cv[(color, material)] = cv.get((color, material), 0.0) + w
    cells = {k: max(v.items(), key=lambda kv: kv[1])[0] for k, v in votes.items()}
    return cells, dims, lo, cell, ext


def _outside(cells, dims):
    """Leere Zellen, die von aussen erreichbar sind (Rand um das Gitter eingeschlossen)."""
    X, Y, Z = dims
    seen = set()
    stack = [(-1, -1, -1)]
    seen.add((-1, -1, -1))
    while stack:
        x, y, z = stack.pop()
        for (dx, dy, dz), _ax in _DIRS:
            q = (x + dx, y + dy, z + dz)
            if q in seen or not (-1 <= q[0] <= X and -1 <= q[1] <= Y and -1 <= q[2] <= Z) or q in cells:
                continue
            seen.add(q)
            stack.append(q)
    return seen


def _greedy(cells, outside, dims):
    """Aussenflächen je Richtung und Schicht, gleichfarbige Rechtecke zusammengefasst.
    Ergebnis: [(normal, axis, layer, u0, u1, v0, v1, key, ua, va, sign)] in Zell-Koordinaten."""
    quads = []
    for (n, axis) in _DIRS:
        sign = n[axis]
        ua, va = [a for a in range(3) if a != axis]
        layers: dict = {}
        for key, val in cells.items():
            nb = list(key)
            nb[axis] += sign
            if tuple(nb) in outside:
                layers.setdefault(key[axis], {})[(key[ua], key[va])] = val
        for layer, mask in layers.items():
            for (u, v) in sorted(mask, key=lambda q: (q[1], q[0])):
                val = mask.get((u, v))
                if val is None:
                    continue
                u1 = u + 1
                while mask.get((u1, v)) == val:
                    u1 += 1
                v1 = v + 1
                while all(mask.get((uu, v1)) == val for uu in range(u, u1)):
                    v1 += 1
                for uu in range(u, u1):
                    for vv in range(v, v1):
                        del mask[(uu, vv)]
                quads.append((n, axis, layer, u, u1, v, v1, val, ua, va, sign))
    return quads


def _exact(tris):
    """Original-Dreiecke als Flächen; benachbarte gleichfarbige Dreiecke derselben Ebene (Voxel-Seite = 2 Dreiecke)
    werden zu Vierecken. Ergebnis: [(normal, [Punkte], color, material)] in Modell-Koordinaten."""
    faces = []
    i = 0
    while i < len(tris):
        a, b, c, color, material = tris[i]
        ux, uy, uz = b[0] - a[0], b[1] - a[1], b[2] - a[2]
        vx, vy, vz = c[0] - a[0], c[1] - a[1], c[2] - a[2]
        n = (uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx)
        ln = math.sqrt(n[0] * n[0] + n[1] * n[1] + n[2] * n[2])
        if ln <= 1e-12:
            i += 1
            continue
        n = (n[0] / ln, n[1] / ln, n[2] / ln)
        poly = [a, b, c]
        if i + 1 < len(tris):
            a2, b2, c2, color2, material2 = tris[i + 1]
            if color2 == color and material2 == material:
                shared = [p for p in (a2, b2, c2) if p in poly]
                if len(shared) == 2:
                    extra = next(p for p in (a2, b2, c2) if p not in poly)
                    d = sum((extra[k] - a[k]) * n[k] for k in range(3))
                    if abs(d) < 1e-5:
                        # Viereck: das neue Eck zwischen die beiden gemeinsamen Ecken setzen
                        for k in range(3):
                            p, q = poly[k], poly[(k + 1) % 3]
                            if p in shared and q in shared:
                                poly = poly[: k + 1] + [extra] + poly[k + 1:]
                                break
                        i += 1
        faces.append((n, poly, color, material))
        i += 1
    return faces


def load(egg_id: str, res: int | None = None):
    """Modell eines Eis oder None. Flächen in Einheiten (Durchmesser der Grundfläche = 1).
    res = None: Original-Geometrie (volle Qualität); res = Zahl: vereinfachtes Würfel-Gitter (schneller)."""
    key = (egg_id, res)
    if key in _CACHE:
        return _CACHE[key]
    path = path_of(egg_id)
    if not os.path.isfile(path):
        _CACHE[key] = None
        return None
    tris = _triangles(path)
    if res is None:
        lo = [min(min(t[0][i], t[1][i], t[2][i]) for t in tris) for i in range(3)]
        hi = [max(max(t[0][i], t[1][i], t[2][i]) for t in tris) for i in range(3)]
        ext = [hi[i] - lo[i] for i in range(3)]
        foot = max(ext[0], ext[2]) or 1.0
        cx, cz = lo[0] + ext[0] / 2, lo[2] + ext[2] / 2
        faces = [(n, [((p[0] - cx) / foot, (p[1] - lo[1]) / foot, (p[2] - cz) / foot) for p in pts], color, material)
                 for n, pts, color, material in _exact(tris)]
        model = {"id": egg_id, "faces": faces, "height": ext[1] / foot, "foot": 1.0, "cells": len(tris)}
        _CACHE[key] = model
        return model
    cells, dims, lo, cell, ext = _voxelize(tris, res)
    outside = _outside(cells, dims)
    quads = _greedy(cells, outside, dims)
    foot = max(ext[0], ext[2]) or 1.0
    cx, cz = lo[0] + ext[0] / 2, lo[2] + ext[2] / 2

    def to_unit(p):
        return ((p[0] - cx) / foot, (p[1] - lo[1]) / foot, (p[2] - cz) / foot)

    faces = []
    for n, axis, layer, u0, u1, v0, v1, (color, material), ua, va, sign in quads:
        plane = layer + (1 if sign > 0 else 0)
        corners = []
        for uu, vv in ((u0, v0), (u1, v0), (u1, v1), (u0, v1)):
            g = [0.0, 0.0, 0.0]
            g[axis] = plane
            g[ua] = uu
            g[va] = vv
            corners.append(to_unit((lo[0] + g[0] * cell, lo[1] + g[1] * cell, lo[2] + g[2] * cell)))
        # Umlaufsinn so, dass die Normale nach aussen zeigt
        e1 = [corners[1][i] - corners[0][i] for i in range(3)]
        e2 = [corners[2][i] - corners[0][i] for i in range(3)]
        cr = (e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0])
        if cr[0] * n[0] + cr[1] * n[1] + cr[2] * n[2] < 0:
            corners.reverse()
        faces.append((tuple(float(x) for x in n), corners, color, material))
    model = {"id": egg_id, "faces": faces, "height": ext[1] / foot, "foot": 1.0, "cells": len(cells)}
    _CACHE[key] = model
    return model


def world_faces(model, cf, scale, dim=0.0, dim_to=(0, 0, 0)):
    """Flächen an CFrame cf (Fuss-Mitte), skaliert (Studs je Einheit). dim > 0 dunkelt die Farben ab (gesperrt)."""
    out = []
    for n, pts, color, material in model["faces"]:
        if dim > 0:
            color = tuple(int(round(color[i] + (dim_to[i] - color[i]) * dim)) for i in range(3))
            material = "SmoothPlastic" if material == "Neon" else material
        wp = [cf.point((p[0] * scale, p[1] * scale, p[2] * scale)) for p in pts]
        out.append((cf.vector(n), wp, color, material))
    return out


if __name__ == "__main__":
    import sys
    import time

    for eid in sys.argv[1:] or ["Trias_1", "Trias_7"]:
        t0 = time.time()
        m = load(eid)
        print(eid, "Flächen", len(m["faces"]) if m else None, "Zellen", m and m["cells"], "Höhe", m and round(m["height"], 2),
              f"{time.time() - t0:.1f}s")
