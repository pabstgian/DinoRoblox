"""Farbrollen (11 Stück, verbindlich für alle Dinos).

g   Hauptfarbe          gl  Hell (Muskelflächen)   gd  Dunkel (Streifen, Platten)
gdd Sehr dunkel (Schuppen, Hörner-Basis)           b   Bauch        bd  Bauch dunkel
p   Maul rosa           pd  Maul dunkel            w   Zähne/Krallen
k   Pupille             am  Auge (Iris)
"""
import colorsys

ROLES = ("g", "gl", "gd", "gdd", "b", "bd", "p", "pd", "w", "k", "am")

REX_PALETTE = {
    "g": (0.40, 0.64, 0.47), "gl": (0.52, 0.76, 0.58), "gd": (0.24, 0.43, 0.31), "gdd": (0.16, 0.30, 0.22),
    "b": (0.93, 0.87, 0.74), "bd": (0.80, 0.73, 0.60), "p": (0.82, 0.38, 0.45), "pd": (0.55, 0.20, 0.27),
    "w": (0.97, 0.96, 0.92), "k": (0.06, 0.06, 0.08), "am": (0.98, 0.74, 0.18),
}


def rgb(c):
    """Akzeptiert (r,g,b) 0..1, (r,g,b) 0..255 oder '#RRGGBB'."""
    if isinstance(c, str):
        c = c.lstrip("#")
        return tuple(int(c[i:i + 2], 16) / 255 for i in (0, 2, 4))
    if max(c) > 1.0:
        return tuple(x / 255 for x in c)
    return tuple(float(x) for x in c)


def _clamp(c):
    return tuple(round(min(1.0, max(0.0, x)), 3) for x in c)


def lighten(c, amt=0.12):
    return _clamp(tuple(x + amt for x in rgb(c)))


def darken(c, f=0.62):
    return _clamp(tuple(x * f for x in rgb(c)))


def hue_shift(c, dh):
    h, l, s = colorsys.rgb_to_hls(*rgb(c))
    return _clamp(colorsys.hls_to_rgb((h + dh) % 1.0, l, s))


def mix(a, b, t=0.5):
    a, b = rgb(a), rgb(b)
    return _clamp(tuple(a[i] + (b[i] - a[i]) * t for i in range(3)))


def palette(main, light=None, dark=None, darker=None, belly=(0.93, 0.87, 0.74), belly_dark=None,
            mouth=(0.82, 0.38, 0.45), mouth_dark=None, teeth=(0.97, 0.96, 0.92), pupil=(0.06, 0.06, 0.08),
            eye=(0.98, 0.74, 0.18), stripe=None, **overrides):
    """Erzeugt alle 11 Rollen aus einem Grundton.

    main   Hauptfarbe (g). Daraus: gl = +0.12, gd = x0.62, gdd = x0.42 (wie beim Rex).
    stripe optional: eigener Ton für Streifen/Platten (gd, gdd werden daraus abgeleitet).
    Jede Rolle lässt sich zusätzlich direkt überschreiben: palette((..), gd=(..), am="#ff3300").
    """
    g = _clamp(rgb(main))
    st = rgb(stripe) if stripe is not None else g
    pal = {
        "g": g,
        "gl": _clamp(rgb(light)) if light is not None else lighten(g, 0.12),
        "gd": _clamp(rgb(dark)) if dark is not None else darken(st, 0.62 if stripe is None else 1.0),
        "gdd": _clamp(rgb(darker)) if darker is not None else darken(st, 0.42 if stripe is None else 0.68),
        "b": _clamp(rgb(belly)),
        "bd": _clamp(rgb(belly_dark)) if belly_dark is not None else darken(belly, 0.87),
        "p": _clamp(rgb(mouth)),
        "pd": _clamp(rgb(mouth_dark)) if mouth_dark is not None else darken(mouth, 0.66),
        "w": _clamp(rgb(teeth)),
        "k": _clamp(rgb(pupil)),
        "am": _clamp(rgb(eye)),
    }
    for k, v in overrides.items():
        if k not in ROLES:
            raise ValueError(f"Unbekannte Rolle {k}")
        pal[k] = _clamp(rgb(v))
    return pal


def mix_palettes(a, b, t=0.5, take_from_b=(), take_from_a=()):
    """Mischt zwei Paletten (für Hybride). take_from_b=('gd','gdd') übernimmt Rollen 1:1 von b."""
    out = {}
    for r in ROLES:
        if r in take_from_b:
            out[r] = tuple(b[r])
        elif r in take_from_a:
            out[r] = tuple(a[r])
        else:
            out[r] = mix(a[r], b[r], t)
    return out
