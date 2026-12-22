"""Schneller Betrachter ohne Forma + Sammelbild im echten Grössenverhältnis.

    python tools/modelgen/tests/dragon_sheet.py view <Id> out.png [--sil]        # 4 Ansichten (--sil: Schattenriss)
    python tools/modelgen/tests/dragon_sheet.py iso <Id> out.png [az] [el]       # eine grosse Ansicht
    python tools/modelgen/tests/dragon_sheet.py sheet out.png Id:Seltenheit[:Winkel] ...
        # Sammelbild, Grösse wie im Spiel; Winkel = Blick für den Schattenriss (0 Seite, 90 vorne)
    python tools/modelgen/tests/dragon_sheet.py check <Id> ...                   # lose Teile, Grösse im Spiel, Bild mit
        # 4 Ansichten nach build/preview/check/<Id>.png
    python tools/modelgen/tests/dragon_sheet.py grid out.png "Titel" <Id> ...    # Übersicht, jeder Drache gleich gross

Zeichnet Quader, Keile und Pyramiden so, wie der DinoBuilder sie in Roblox baut (Pyramide = CornerWedgePart mit
verschobener Basis). Teile mit material="Neon" leuchten (keine Schattierung).
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
from lib import STUDS_PER_UNIT  # noqa: E402
from lib.recipe import load_module, assemble  # noqa: E402

BOX_F = ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3))


def get(name, folder="dragons"):
    m = load_module(name, folder)
    return m.build() if hasattr(m, "build") else assemble(m.RECIPE)


def polys(p):
    """Flächen (lokal) eines Teils als Liste von Punktlisten."""
    hx, hy, hz = (c / 2 for c in p.size)
    if p.shape == "box":
        c = [(x, y, z) for x in (-hx, hx) for y in (-hy, hy) for z in (-hz, hz)]
        return [[c[i] for i in f] for f in BOX_F]
    if p.shape == "wedge":
        a, b, t = (-hx, -hz), (hx, -hz), (-hx, hz)
        L, R = [(x, -hy, z) for x, z in (a, b, t)], [(x, hy, z) for x, z in (a, b, t)]
        return [L, R[::-1], [L[0], R[0], R[1], L[1]], [L[1], R[1], R[2], L[2]], [L[2], R[2], R[0], L[0]]]
    # Pyramide wie im DinoBuilder: CornerWedge, Spitze mittig über dem Soll-Mittelpunkt, Basis zur Seite versetzt.
    # Roblox (x, y, z) = Modell (-y, z, -x); Spitze bei Roblox (+x, +y, -z) -> Modell (+x, -y); Verschiebung zurück.
    ap = (0.0, 0.0, hz)
    b = [(0.0, 0.0, -hz), (-2 * hx, 0.0, -hz), (-2 * hx, 2 * hy, -hz), (0.0, 2 * hy, -hz)]
    return [b] + [[b[i], b[(i + 1) % 4], ap] for i in range(4)]


def scene(items):
    """items: [(dino, skala, (x, y, z)-Versatz)] -> Dreiecke (Welt), Normalen, Farben, Neon-Merker, Teil-Nummer."""
    T, N, C, E, I = [], [], [], [], []
    pid = 0
    for d, k, off in items:
        off = np.array(off, float)
        for p in d.parts:
            pid += 1
            M = np.array(p.rot)
            pos = np.array(p.pos)
            col = d.palette[p.role]
            cen = pos * k + off
            for f in polys(p):
                w = (np.array(f) @ M.T + pos) * k + off
                n = np.cross(w[1] - w[0], w[2] - w[0])
                ln = np.linalg.norm(n)
                if ln < 1e-12:
                    continue
                n = n / ln
                if np.dot(n, w.mean(0) - cen) < 0 and p.shape != "pyramid":
                    n = -n
                elif p.shape == "pyramid":
                    ce = ((np.array(polys(p)[0]).mean(0) * 0.75) @ M.T + pos) * k + off
                    if np.dot(n, w.mean(0) - ce) < 0:
                        n = -n
                for i in range(1, len(f) - 1):
                    T.append((w[0], w[i], w[i + 1]))
                    N.append(n), C.append(col), E.append(p.material == "Neon"), I.append(pid)
    return np.array(T), np.array(N), np.array(C, float), np.array(E), np.array(I)


def render(items, W, H, az=0.0, el=0.0, ppu=None, center=None, ss=2, sil=False, bg=(0.93, 0.95, 0.98), ground=False,
           margin=0.06):
    """az: 0 = Seite (Nase rechts), 90 = von vorne; el = Blick von oben (Grad). Rückgabe: Bild, Projektion."""
    T, N, C, E, I = scene(items)
    a, e = math.radians(az), math.radians(el)
    # Blick auf die rechte Seite (-Y): rechts = +X
    right = np.array((math.cos(a), math.sin(a), 0.0))
    fwd = np.array((-math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), -math.sin(e)))
    up = np.cross(right, fwd)
    P = np.stack((T @ right, T @ up, T @ fwd), -1)
    lo, hi = P[..., :2].reshape(-1, 2).min(0), P[..., :2].reshape(-1, 2).max(0)
    w, h = W * ss, H * ss
    if ppu is None:
        ppu = min(W * (1 - 2 * margin) / (hi[0] - lo[0]), H * (1 - 2 * margin) / (hi[1] - lo[1]))
    if center is None:
        center = (lo + hi) / 2
    s = ppu * ss

    def proj(q):
        return (q[..., 0] - center[0]) * s + w / 2, h / 2 - (q[..., 1] - center[1]) * s

    zb = np.full((h, w), np.inf)
    ib = np.zeros((h, w), int)
    nb = np.zeros((h, w, 3))
    img = np.tile(np.array(bg), (h, w, 1))
    X, Y = proj(P)
    Z = P[..., 2]
    sun = np.array((0.45, -0.55, 0.85))
    sun = right * 0.35 - fwd * 0.55 + np.array((0, 0, 0.9))
    sun = sun / np.linalg.norm(sun)
    front = N @ fwd < 0
    if ground:      # weicher Bodenschatten
        gs = np.zeros((h, w))
        im = Image.new("L", (w, h), 0)
        dr = ImageDraw.Draw(im)
        G = T.copy()
        G[..., 0] += G[..., 2] * -0.25
        G[..., 1] += G[..., 2] * 0.35
        G[..., 2] = 0
        gx, gy = proj(np.stack((G @ right, G @ up, G @ fwd), -1))
        for t in range(len(T)):
            dr.polygon([(gx[t, i], gy[t, i]) for i in range(3)], fill=255)
        from PIL import ImageFilter
        im = im.filter(ImageFilter.GaussianBlur(4 * ss))
        gs = np.asarray(im) / 255.0
        img = img * (1 - 0.28 * gs[..., None])
    for t in np.nonzero(front)[0]:
        x, y, z = X[t], Y[t], Z[t]
        x0, x1 = max(0, int(x.min())), min(w - 1, int(x.max()) + 1)
        y0, y1 = max(0, int(y.min())), min(h - 1, int(y.max()) + 1)
        if x0 > x1 or y0 > y1:
            continue
        den = (y[1] - y[2]) * (x[0] - x[2]) + (x[2] - x[1]) * (y[0] - y[2])
        if abs(den) < 1e-9:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        l0 = ((y[1] - y[2]) * (gx - x[2]) + (x[2] - x[1]) * (gy - y[2])) / den
        l1 = ((y[2] - y[0]) * (gx - x[2]) + (x[0] - x[2]) * (gy - y[2])) / den
        l2 = 1 - l0 - l1
        m = (l0 >= -1e-6) & (l1 >= -1e-6) & (l2 >= -1e-6)
        zz = l0 * z[0] + l1 * z[1] + l2 * z[2]
        sub = zb[y0:y1 + 1, x0:x1 + 1]
        m &= zz < sub - 1e-6
        if not m.any():
            continue
        sub[m] = zz[m]
        n = N[t]
        if sil:
            c = np.array((0.08, 0.09, 0.12))
        elif E[t]:
            c = np.clip(C[t] * 1.08 + 0.05, 0, 1)
        else:
            sh = 0.62 + 0.42 * max(0.0, float(n @ sun)) + 0.10 * n[2]
            c = np.clip(C[t] * sh, 0, 1)
        img[y0:y1 + 1, x0:x1 + 1][m] = c
        ib[y0:y1 + 1, x0:x1 + 1][m] = I[t]
        nb[y0:y1 + 1, x0:x1 + 1][m] = n
    if not sil:     # feine Kanten zwischen Teilen und Flächen
        ed = np.zeros((h, w), bool)
        for ax in (0, 1):
            di = np.diff(ib, axis=ax) != 0
            dn = np.abs(np.diff(nb, axis=ax)).sum(-1) > 0.3
            r = di | dn
            if ax == 0:
                ed[1:] |= r
            else:
                ed[:, 1:] |= r
        img[ed] *= 0.72
    im = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).resize((W, H), Image.LANCZOS)
    return im, dict(ppu=ppu, center=center, right=right, up=up)


def quad(d, size=1100, sil=False):
    """4 Ansichten: Seite, vorne, oben, schräg."""
    s = size // 2
    out = Image.new("RGB", (size, size), "white")
    dr = ImageDraw.Draw(out)
    for i, (nm, az, el) in enumerate((("Seite", 0, 0), ("vorne", 90, 0), ("oben", 0, 89.9), ("schraeg", 48, 22))):
        im, _ = render([(d, 1.0, (0, 0, 0))], s, s, az, el, sil=sil)
        out.paste(im, ((i % 2) * s, (i // 2) * s))
        dr.text(((i % 2) * s + 8, (i // 2) * s + 6), nm, fill="red")
    dr.line((s, 0, s, size), fill="gray"), dr.line((0, s, size, s), fill="gray")
    return out


RARITY = dict(Common=1.0, Rare=1.2, Epic=1.4, Legendary=2.0, Mythic=2.8, Secret=3.8)   # Config/Rarities modelScale
SHEET_AZ, SHEET_EL = 46, 12


def _cell(job):
    """Ein Modell für das Sammelbild: Farbbild mit Schatten oder Schattenriss, knapp zugeschnitten."""
    name, ppu, sil, az = job
    d = get(name)
    a, e = math.radians(az), math.radians(SHEET_EL)
    P = np.array([c for p in d.parts for c in p.corners()])
    u = P @ np.array((math.cos(a), math.sin(a), 0))
    v = P @ np.array((-math.sin(a) * math.sin(e), math.cos(a) * math.sin(e), math.cos(e)))
    w, h = np.ptp(u), np.ptp(v)
    if ppu is None:
        ppu = min(230 / w, 200 / h) if sil else min(330 / w, 250 / h)
    pad = 0 if sil else 26
    im, _ = render([(d, 1.0, (0, 0, 0))], int(w * ppu) + 8 + 2 * pad, int(h * ppu) + 8 + pad, az, SHEET_EL, ppu=ppu,
                   center=np.array(((u.max() + u.min()) / 2, (v.max() + v.min()) / 2 - pad / 2 / ppu)), sil=sil,
                   ground=not sil, ss=2)
    return im


def sheet(out, specs, px=12.0, cols=4):
    """Alle Modelle im selben Massstab (px Pixel pro Stud, Stufe 1 inkl. Seltenheit) + Spielfigur + Schattenrisse."""
    from concurrent.futures import ProcessPoolExecutor
    angles = [float((s.split(":") + ["", SHEET_AZ])[2] or SHEET_AZ) if s.count(":") > 1 else SHEET_AZ for s in specs]
    specs = [s.split(":")[:2] for s in specs]
    jobs = []
    for n, r in specs:
        jobs.append((n, px * STUDS_PER_UNIT * get(n).base_scale * RARITY[r], False, SHEET_AZ))
    jobs += [(n, None, False, SHEET_AZ) for n, r in specs if r == "Common"]
    jobs += [(n, None, True, a) for (n, _), a in zip(specs, angles)]
    with ProcessPoolExecutor(min(6, os.cpu_count() or 2)) as ex:
        ims = list(ex.map(_cell, jobs))
    k = len(specs)
    zoom = dict(zip([n for n, r in specs if r == "Common"], ims[k:]))
    sils = ims[-k:]

    def font(z, bold=True):
        try:
            return ImageFont.truetype("arialbd.ttf" if bold else "arial.ttf", z)
        except OSError:
            return ImageFont.load_default()
    bg, ink, soft = (237, 242, 250), (32, 38, 54), (96, 106, 128)
    gap = 36
    rows = [list(range(i, min(k, i + cols))) for i in range(0, k, cols)]
    rowh = [max(ims[i].height + (zoom[specs[i][0]].height + 40 if specs[i][0] in zoom else 0) for i in r) for r in rows]
    widths = [[max(ims[i].width, 230, zoom[specs[i][0]].width + 40 if specs[i][0] in zoom else 0) for i in r] for r in rows]
    W = max(sum(w) + gap * (len(w) + 1) + 70 for w in widths)
    H = 90 + sum(h + 96 for h in rowh) + 60 + 270
    im = Image.new("RGB", (W, H), bg)
    dr = ImageDraw.Draw(im)
    dr.text((gap, 24), "Drachen-Probe: 8 Modelle im gleichen Massstab (Grösse wie im Spiel, Level 1)", fill=ink, font=font(34))
    y = 90
    for r, rh, ws in zip(rows, rowh, widths):
        base = y + rh
        x = gap + 70 + (W - 70 - sum(ws) - gap * (len(ws) + 1)) // 2
        s = px                                             # Spielfigur, 5 Studs hoch
        fx = gap + 14
        for (x0, z0, x1, z1), c in (((0, 0, 0.95, 2), (70, 92, 140)), ((1.05, 0, 2, 2), (70, 92, 140)),
                                    ((0, 2, 2, 4), (60, 140, 200)), ((-1, 2, -0.05, 4), (240, 200, 90)),
                                    ((2.05, 2, 3, 4), (240, 200, 90)), ((0.4, 4, 1.6, 5), (240, 200, 90))):
            dr.rectangle((fx + x0 * s, base - 26 - z1 * s, fx + x1 * s, base - 26 - z0 * s), fill=c)
        dr.text((fx - 12, base - 20), "Spieler", fill=soft, font=font(16, False))
        for i, w in zip(r, ws):
            n, rar = specs[i]
            c = ims[i]
            im.paste(c, (x + (w - c.width) // 2, base - c.height))
            if n in zoom:
                z = zoom[n]
                zy = base - c.height - z.height - 24
                im.paste(z, (x + (w - z.width) // 2, zy))
                dr.rectangle((x + (w - z.width) // 2 - 4, zy - 4, x + (w + z.width) // 2 + 4, zy + z.height + 2),
                             outline=soft, width=2)
                dr.text((x + (w - z.width) // 2 + 4, zy), "vergrössert", fill=soft, font=font(16, False))
            dr.text((x + w / 2, base + 14), n, fill=ink, font=font(28), anchor="ma")
            dr.text((x + w / 2, base + 48), rar, fill=soft, font=font(20, False), anchor="ma")
            x += w + gap
        y = base + 96
    dr.line((gap, y, W - gap, y), fill=(200, 208, 224), width=2)
    dr.text((gap, y + 12), "Schattenrisse (alle gleich gross)", fill=ink, font=font(24))
    cw = (W - 2 * gap) / k
    for i, z in enumerate(sils):
        im.paste(z, (int(gap + cw * (i + 0.5) - z.width / 2), y + 60 + (230 - z.height) // 2))
    im.save(out)
    print(out, im.size)


def liste():
    """Name -> (Seltenheit, Grösse 1-10) aus docs/drachen/drachen-liste.md, drachen-neu26.md und drachen-hybride.md."""
    import re
    text = ""
    for f in ("drachen-liste.md", "drachen-neu26.md", "drachen-hybride.md"):
        text += open(os.path.join(HERE, "..", "..", "..", "docs", "drachen", f), encoding="utf-8").read()
    return {m[1]: (m[2], int(m[3])) for m in re.finditer(r"\| \*\*(\w+)\*\* \| (\w+) \| (\d+) \|", text)}


ZIEL = {1: 4, 2: 5, 3: 6.5, 4: 9, 5: 12, 6: 17, 7: 23, 8: 28, 9: 33, 10: 43}   # Grösse -> Mass im Spiel (Studs)


def lose(d, low=False):
    """Gruppen von Teilen, die den Rest des Modells nicht berühren."""
    P = [p for p in d.parts if not low or p.lod == 1]
    S = []
    for p in P:
        o = []
        for f in polys(p):
            f = np.array(f, float)
            c = f.mean(0)
            for i in range(len(f)):
                for t in (0, .25, .5, .75):
                    e = f[i] * (1 - t) + f[(i + 1) % len(f)] * t
                    o += [c + (e - c) * r for r in (1, .6, .25)]
        S.append(np.array(o) @ np.array(p.rot).T + np.array(p.pos))
    par = list(range(len(P)))

    def find(a):
        while par[a] != a:
            a = par[a]
        return a
    for i, p in enumerate(P):
        Rm, h = np.array(p.rot), np.array(p.size) / 2 + 0.03
        for k, q in enumerate(S):
            if find(i) != find(k):
                lo = (q - np.array(p.pos)) @ Rm
                m = (np.abs(lo) <= h).all(1)
                if p.shape == "wedge":
                    m &= lo[:, 0] / p.size[0] + lo[:, 2] / p.size[2] <= 0.06
                if m.any():
                    par[find(i)] = find(k)
    g = {}
    for i, p in enumerate(P):
        g.setdefault(find(i), []).append(p.name)
    return sorted(g.values(), key=len)[:-1]


def check(name):
    d = get(name)
    r, g = liste()[name]
    lo, hi = d.bbox()
    L, B, H = ((hi[i] - lo[i]) * STUDS_PER_UNIT * d.base_scale * RARITY[r] for i in range(3))
    m = (L * B * H) ** (1 / 3)
    out = os.path.join(HERE, "..", "..", "..", "build", "preview", "check")
    os.makedirs(out, exist_ok=True)
    quad(d).save(os.path.join(out, name + ".png"))
    t = f"{name} ({r}, Grösse {g}): {d.count()} Teile, im Spiel L{L:.1f} B{B:.1f} H{H:.1f} Studs, Mass {m:.1f} / Ziel {ZIEL[g]}"
    if not 0.8 <= m / ZIEL[g] <= 1.25:
        t += f"  -> base_scale {d.base_scale * ZIEL[g] / m:.2f} nehmen"
    for lw in (False, True):
        x = lose(d, lw)
        if x:
            t += f"\n   LOSE Teile{' in der vereinfachten Ansicht' if lw else ''}: {[q[:6] for q in x]}"
    return t


def _gridcell(a):
    name, w, h = a
    return render([(get(name), 1.0, (0, 0, 0))], w, h, 40, 14, margin=0.05)[0]


def grid(out, title, ids, cols=5, w=400, h=360):
    from concurrent.futures import ProcessPoolExecutor
    li = liste()
    with ProcessPoolExecutor(8) as ex:
        ims = list(ex.map(_gridcell, [(i, w, h) for i in ids]))
    rows = -(-len(ids) // cols)
    im = Image.new("RGB", (cols * w + 40, 90 + rows * (h + 70)), (237, 242, 250))
    dr = ImageDraw.Draw(im)
    f = lambda z: ImageFont.truetype("arialbd.ttf", z)  # noqa: E731
    dr.text((30, 24), title, fill=(32, 38, 54), font=f(38))
    farbe = dict(Common=(110, 118, 132), Rare=(40, 110, 210), Epic=(140, 60, 200), Legendary=(205, 130, 0),
                 Mythic=(205, 40, 70), Secret=(20, 20, 30))
    for k, (n, c) in enumerate(zip(ids, ims)):
        x, y = 20 + (k % cols) * w, 80 + (k // cols) * (h + 70)
        im.paste(c, (x, y))
        dr.text((x + w / 2, y + h + 2), n, fill=(32, 38, 54), font=f(26), anchor="ma")
        dr.text((x + w / 2, y + h + 32), li[n][0], fill=farbe[li[n][0]], font=f(19), anchor="ma")
    im.save(out)
    print(out, im.size)


if __name__ == "__main__":
    if sys.argv[1] == "check":
        from concurrent.futures import ProcessPoolExecutor
        with ProcessPoolExecutor(4) as ex_:
            print("\n".join(ex_.map(check, sys.argv[2:])))
        sys.exit()
    if sys.argv[1] == "grid":
        grid(sys.argv[2], sys.argv[3], sys.argv[4:])
        sys.exit()
    a = [x for x in sys.argv[1:] if not x.startswith("--")]
    if a[0] == "sheet":
        sheet(a[1], a[2:])
        sys.exit()
    d = get(a[1])
    if a[0] == "view":
        quad(d, sil="--sil" in sys.argv).save(a[2])
    else:
        render([(d, 1.0, (0, 0, 0))], 1000, 1000, float(a[3]) if len(a) > 3 else 48,
               float(a[4]) if len(a) > 4 else 18)[0].save(a[2])
