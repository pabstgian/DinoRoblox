"""Scelidostern = Scelidosaurus + Liliensternus (Stärke: Schuppenpanzer, Verteidigung steigt im Kampf).
Bauplan Raptor.

Konzept: Gepanzerter Langbein-Jäger. Der grosse, hochbeinige Liliensternus läuft auf zwei Beinen und greift mit
langen Krallenarmen nach vorne, trägt aber den Panzer des Scelidosaurus: zwei parallele Reihen gekielter
Knochenkegel ziehen sich als "Doppelkamm" von der Schnauze über den Schädel, den Hals, den Rücken bis zur
Schwanzspitze; hinter dem Kopf sitzen die dreizackigen Nackenschilde.
Eltern-Merkmale:
  Scelidosaurus – Doppelreihen gekielter Kegel links/rechts (keine Mittelreihe) von Hals bis Schwanz, eine
                  Flankenreihe am Rumpf, dreizackige Nackenschilde, cremefarbene Kegel auf Braun.
  Liliensternus – sehr lange Schnauze mit Oberkiefer-Knick, langer S-Hals, hohe Hüfte, sehr lange Läuferbeine,
                  lange nach vorne greifende Arme mit grossen Krallen, Rückenfirst, dunkle Querbänder,
                  Violettgrau.
Hybrid-Eigenheit: Kegel-Doppelkamm, der schon auf der Schnauze beginnt (Panzer-Kammträger) – ein Zweibeiner
mit Ankylosaurier-Rüstung; die Nackenschilde stehen wie Schulterklappen ab.
Palette: Mauve (Liliensternus-Violett + Scelido-Braun), cremefarbene Panzerkegel, dunkle Querbänder.
"""
import math

from lib import *
from lib.core import mmul, mvec
from hybrids._q2_tools import autolod, diet, mod

SCEL = mod("Scelidosaurus")
LILI = mod("Liliensternus")

PAL = palette(
    (0.52, 0.40, 0.48),            # g  Mauve (Liliensternus-Violett + Scelidosaurus-Braun)
    light=(0.70, 0.60, 0.74),      # gl helles Violettgrau: Muskelflächen
    dark=(0.90, 0.80, 0.55),       # gd Creme: Panzerkegel (Scelidosaurus)
    darker=(0.22, 0.13, 0.20),     # gdd dunkle Kegel, Querbänder, Kanten
    belly=(0.93, 0.89, 0.76),
    belly_dark=(0.80, 0.70, 0.52), # bd Lippen, Schild-Zacken
    mouth=(0.84, 0.38, 0.46),
    eye=(0.96, 0.52, 0.10),
)


def head_ridges(d, n=4):
    """Doppelkamm auf dem Schädel: zwei Reihen gekielter Kegel von der Schnauze bis zum Hinterkopf."""
    hk = d.head
    for k in range(n):
        x = 1.5 - 0.38 * k
        z = 0.3 + 0.05 * k
        sz = 0.13 + 0.03 * k
        for side, s in SIDES:
            hk.pyramid(f"hkeel{side}{k}", (sz * 1.4, sz * 0.6, sz * 1.3), (x, 0.11 * s, z + sz * 0.5),
                       "gd" if k % 2 == 0 else "gdd", rot_=roll(-s * 14), lod=LOD_CORE if k != 1 else LOD_DETAIL)


def keel_rows(d, n=11, rows=(30.0, 64.0), size=0.36):
    """Scelidosaurus-Kegelreihen (nach Scelidosaurus.keel_rows), hier nur 2 Reihen je Seite + Flanke am Rumpf."""
    for i in range(n):
        u = 0.03 + 0.9 * i / (n - 1)
        q = along(d, ("neck", "body", "tail"), u)
        sz = size * (0.5 + 0.5 * min(1.0, q["w"] / 0.7))
        j = q["joint"]
        for ri, th in enumerate(rows):
            if ri == 1 and q["w"] < 0.45:
                continue
            for sd, s in SIDES:
                tr = math.radians(th)
                local = (0, s * (q["w"] / 2) * math.sin(tr), (q["h"] / 2) * math.cos(tr))
                pos = vadd(q["pos"], R(q["a"], local))
                rr = mmul(pitch(q["a"]), roll(-s * th))
                k = (1.0, 0.78)[ri]
                d.add(f"keel{i}{ri}{sd}", "pyramid", (sz * 1.5 * k, sz * 0.62 * k, sz * 1.25 * k),
                      vadd(pos, mvec(rr, (0, 0, sz * 0.55 * k))), rr, "gd" if (i + ri) % 2 == 0 else "gdd", j,
                      LOD_CORE if ri == 0 else LOD_DETAIL)


RECIPE = dict(
    id="Scelidostern", plan="Raptor", base_scale=1.05,
    palette=PAL,
    spine=spine_preset("basal", n_tail=6, tail_len=4.4, body_len=2.0, body_w=0.82, body_h=0.86, back_z=2.35,
                       body_rise=0.18, tail_base=0.54, tail_end=0.1, tail_lift=0.45, tail_bend=1.3, neck_len=1.3,
                       neck_w=0.48, neck_end=0.38, neck_angle=50, neck_bend=-28, profile="keel", keel_h=0.2,
                       scales_on=(), stripes_on=("body",)),
    head=C(basal_skull, scale=0.68, snout=1.3, height=0.95, width=0.9, jaw_open=16, tilt=-4),
    limbs=[
        C(arms, style="grasp3", length=1.25, thick=0.85, claw_len=1.5, upper_a=-25, lower_a=-30),
        C(biped_legs, style="runner", stride=(22, -12), scale=1.0, thick=0.86, foot="claw", toes=3, dew=True),
    ],
    features=[],
    extras=[head_ridges, keel_rows, SCEL.tricorn, LILI.back_bands, diet(246), autolod(158)],
)


def build():
    return assemble(RECIPE)
