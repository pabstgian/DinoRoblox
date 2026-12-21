# Dino-Modelle: Bauteil-Bibliothek und Anleitung

Für die Paket-Agenten (Dino-Modelle, Hybride, Fantasy-Versionen) und die Animations-Agenten.
Referenz ist der **Tyrannosaurus rex** (`tools/modelgen/dinos/TyrannosaurusRex.py`, 212 Teile, identisch mit
`docs/rex_generator.py`). Jeder Dino erreicht dieselbe Detailtiefe (150–250 Teile) und dieselbe Farblogik.

## 1. So funktioniert es

```
tools/modelgen/dinos/<DinoId>.py      (du schreibst: Python-Rezept)
        │  python tools/modelgen/build.py <DinoId> --preview
        ├─► src/shared/ModelData/Dinos/<DinoId>.luau   (Daten: Teile, Gelenke, Palette – generiert)
        └─► build/preview/<DinoId>.png / .glb / .forma (Vorschau zum Ansehen)
Roblox: DinoBuilder.build("<DinoId>", {...}) baut daraus zur Laufzeit ein Model mit Motor6D-Rig.
```

| Ordner (Python) | Ausgabe (Luau) | Inhalt |
|---|---|---|
| `tools/modelgen/dinos/` | `src/shared/ModelData/Dinos/` | die 100 Dinos (ID = wissenschaftlicher Name, PascalCase) |
| `tools/modelgen/hybrids/` | `src/shared/ModelData/Hybrids/` | die 100 Hybride (ID = Hybridname, z.B. `Rexatops`) |
| `tools/modelgen/fantasy/` | `src/shared/ModelData/Fantasy/` | derzeit leer: Fantasy-Dinos entfernt (07.12.2026), siehe Abschnitt 11 |
| `tools/modelgen/templates/` | – (nur Prüfung/Vorschau) | Bauplan-Vorlagen `Tpl*` zum Kopieren |
| `tools/modelgen/lib/` | – | die Bibliothek (**nicht ändern**, siehe Abschnitt 12) |

Dateiname = ID = `id` im Rezept. Die `.luau`-Dateien nie von Hand ändern.

## 2. Schnellstart: einen Dino schreiben

1. Passende Vorlage aus Abschnitt 8 wählen und nach `tools/modelgen/dinos/<DinoId>.py` kopieren.
2. `id`, `plan`, Palette, Proportionen und Merkmale anpassen.
3. Bauen und prüfen (im Projektordner):
   ```
   python tools/modelgen/build.py <DinoId> --preview
   ```
4. Vorschau ansehen: `build/preview/<DinoId>.png` (mit dem Read-Tool öffnen). Ansichten: F = Seite, R = vorne,
   T = oben, ISO = schräg. Grössere Schrägansicht: `--view iso --size 900`. Ohne Kleinteile: `--low`.
5. Korrigieren, bis das Tier **sofort erkennbar** ist. Erst dann ist die `.luau` fertig (sie wird bei jedem
   fehlerfreien Lauf neu geschrieben).

### Vorlage zum Kopieren

```python
"""<Name> – <ein Satz zum Aussehen>. Bauplan <Plan>."""
from lib import *

PAL = palette(
    (0.55, 0.60, 0.40),          # g  Hauptfarbe (Rest wird abgeleitet: gl hell, gd dunkel, gdd sehr dunkel)
    dark=(0.35, 0.40, 0.25),     # gd Streifen/Platten (optional)
    darker=(0.22, 0.26, 0.16),   # gdd Schuppen/Hornbasis (optional)
    belly=(0.93, 0.87, 0.74),    # b  Bauch
    eye=(0.98, 0.74, 0.18),      # am Auge
)

RECIPE = dict(
    id="Stegosaurus",            # = Dateiname
    plan="Armored",              # Bauplan (Abschnitt 6) – bestimmt die Animationen
    base_scale=1.0,              # Grössen-Normierung (Abschnitt 4)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=3.2, body_len=2.6, neck_len=0.9,
                        hip_x=-0.9, back_z=2.5, body_w=1.25, body_h=1.4, tail_lift=-0.6, neck_angle=-22),
        tail_joints=3, hip_u=0.25, shoulder_u=0.88,
    ),
    head=C(beak_head, scale=0.5, snout=1.2, tilt=-12),
    limbs=[C(quad_legs, hind=dict(scale=1.0, foot="pillar"), front=dict(scale=0.7, foot="pillar"))],
    features=[
        C(back_plates, n=13, kinds=("tail", "body", "neck"), height=1.05, parts=3),
        C(tail_spikes, pairs=2, length=0.8),
    ],
    extras=[],                   # optional: eigene Funktionen fn(d) für Sonderblöcke (Abschnitt 5.7)
)


def build():
    return assemble(RECIPE)
```

Reihenfolge beim Bauen: Wirbelsäule → Kopf → Gliedmassen → Merkmale → extras → auf den Boden stellen.

## 3. Prüfungen von build.py

`build.py` gibt pro Dino eine Zeile aus (Teile, Teile bei `detail=low`, Gelenke, Grösse in Studs) und prüft:

| Prüfung | Stufe |
|---|---|
| 150–250 Teile | FEHLER |
| alle 11 Farbrollen definiert **und benutzt** | FEHLER |
| jedes Teil hängt an einem existierenden Gelenk; jedes Gelenk hat mindestens ein LOD-1-Teil | FEHLER |
| Pflicht-Gelenke des Bauplans vorhanden (Abschnitt 6) | FEHLER |
| Modell steht auf dem Boden (tiefster Punkt z = 0, passiert automatisch) | FEHLER |
| Teilname ≠ Gelenk-Name, Dateiname = id, Bauplan bekannt | FEHLER |
| Höhe 1–7 Einheiten, Länge ≤ 14 Einheiten | WARNUNG |
| links/rechts gleich viele Teile | WARNUNG |
| `detail=low` hat mehr als 160 Teile | WARNUNG |

Bei FEHLER wird die `.luau` nicht geschrieben und der Exit-Code ist 1. Weitere Befehle:

```
python tools/modelgen/build.py                        # alle Dinos/Hybride/Fantasy bauen
python tools/modelgen/build.py --check                # nur prüfen
python tools/modelgen/build.py --templates --preview  # Vorlagen rendern
python tools/modelgen/tests/check_luau.py <Id>        # Luau-Export zurückrechnen und vergleichen
python tools/modelgen/tests/compare_rex.py            # Rex gegen das Original prüfen
python tools/modelgen/tests/contact_sheet.py out.png Id1 Id2 Id3 Id4   # 4 Vorschauen auf einem Bild
```

## 4. Koordinaten, Massstab, Pose

**Python (Modell-Raum, wie Rex-Skript):** X = vorne (Schnauze), Y = links, Z = oben. Einheit = Modell-Einheit.
Der Rex ist 8.9 lang und 3.96 hoch. Links = `+Y`, rechts = `-Y`; Seiten-Schleife: `for side, s in SIDES:` (`L`, +1 / `R`, −1).

**Roblox (Export):** `(x, y, z)_Modell → (−y, z, −x)_Roblox`. Y = oben, der Dino schaut nach **−Z** (LookVector),
links ist −X. Reine Drehung (keine Spiegelung). Teilgrösse `(sx, sy, sz) → (sy, sz, sx)`, Rotation `M·R·Mᵀ`,
gespeichert als Quaternion.

**Massstab:** 1 Modell-Einheit = `1.4 × base_scale` Studs (`STUDS_PER_UNIT` in `lib/export.py`). Der Rex ist damit
bei Massstab 1 etwa 5.5 Studs hoch = Spielergrösse. Ein Gewöhnlicher Dino auf Level 1 hat Massstab 1.
Seltenheit und Level vergrössert der DinoBuilder (`Config.Rarities[..].modelScale` × `Config.Leveling.getLevelScale`).

**Normierung:** Baue jeden Dino ungefähr in Rex-Grösse (Höhe 2.5–4.5 Einheiten, Länge ≤ 12). Grosse Tiere werden
nicht riesig modelliert, sondern höchstens mit `base_scale` 1.0–1.3 leicht grösser, kleine (Compsognathus,
Microraptor) mit `base_scale` 0.6–0.8 kleiner; ein Sauropode mit langem Hals bekommt z.B. `base_scale=0.75`.
Seltene Dinos wirken über die Seltenheits-Skalierung gross.

**Ruhepose:** Die Daten sind die Anzeigepose (Rex: Laufpose, Maul 20° offen). Animationen drehen die Gelenke relativ
dazu. Halte die Pose lebendig, aber nicht extrem: Kiefer 5–25° offen, Beine leicht im Schritt (`stride`).

## 5. Funktionsreferenz

Alle Funktionen bekommen als erstes `d` (das Dino-Objekt) – im Rezept schreibst du nur `C(funktion, param=...)`.
Positionen entlang der Wirbelsäule: `kinds` = Abschnitte (`"tail"`, `"body"`, `"neck"`), `u` = 0 (hinten,
Schwanzspitze) … 1 (vorne). Kopf-Merkmale sitzen an Kopf-Ankern und skalieren mit dem Kopf.

### 5.1 Farbrollen – `palette(...)`

| Rolle | Bedeutung | Rolle | Bedeutung |
|---|---|---|---|
| `g` | Hauptfarbe | `b` | Bauch (hell, creme) |
| `gl` | Hell: Muskelflächen, Innenfelder | `bd` | Bauch dunkel: Schuppenlinien, Lippen, Schnabel |
| `gd` | Dunkel: Streifen, Platten | `p` / `pd` | Maul rosa / Maul innen dunkel |
| `gdd` | Sehr dunkel: Schuppen, Hornbasis, Augenhöhle | `w` | Zähne, Krallen, Hornspitzen |
| `k` | Pupille | `am` | Auge (Iris) |

```
palette(main, light=None, dark=None, darker=None, belly=(0.93,0.87,0.74), belly_dark=None,
        mouth=(0.82,0.38,0.45), mouth_dark=None, teeth=(0.97,0.96,0.92), pupil=(0.06,0.06,0.08),
        eye=(0.98,0.74,0.18), stripe=None, **overrides)
```
Ableitung wie beim Rex: `gl = main+0.12`, `gd = main×0.62`, `gdd = main×0.42`, `bd = belly×0.87`, `pd = mouth×0.66`.
`stripe=(..)` nimmt für `gd`/`gdd` einen anderen Ton (z.B. rote Streifen). Jede Rolle direkt überschreibbar
(`palette((..), gd="#7a3b1f")`). Farben als `(r,g,b)` 0..1, 0..255 oder `"#RRGGBB"`.
Helfer: `mix_palettes(a, b, t=0.5, take_from_b=(), take_from_a=())`, `lighten`, `darken`, `hue_shift`, `mix`,
`REX_PALETTE`. **Alle 11 Rollen müssen benutzt werden** (Mund-Innenraum, Augen und Krallen haben alle Köpfe/Beine).

### 5.2 Wirbelsäule – `spine_path(...)` + `spine(...)`

```
spine_path(n_tail=6, n_body=3, n_neck=1, tail_len=4.25, body_len=2.25, neck_len=0.63, hip_x=-1.05,
           back_z=2.07, body_rise=0.41, body_curve=2.2, body_arch=0.0, body_w=1.16, body_h=1.18,
           tail_base=0.76, tail_end=0.14, tail_lift=0.55, tail_bend=1.3, tail_flat=1.0,
           neck_angle=48.0, neck_bend=0.0, neck_w=0.8, neck_end=None, neck_flat=1.0)
```
Erzeugt Stützpunkte (Standard ≈ Rex). Wichtig: `back_z` (Rückenhöhe an der Hüfte – bestimmt mit der Beinlänge, ob
das Tier steht), `body_rise` (Rumpf steigt nach vorne; Vierbeiner ~0 oder negativ), `body_arch` (Buckel),
`tail_lift` (Spitze höher/tiefer), `tail_flat` (>1 = hoher Ruderschwanz), `neck_angle`/`neck_bend`
(Sauropode 55–70 / −5; Flugsaurier-S-Hals 50 / −35), `neck_len` + `n_neck` (bis 6, Sauropode 4).

```
spine(d, pts, wh, n_tail, n_body, n_neck, tail_joints=3, neck_joints=None, belly_from=3,
      stripes_on=('tail','body'), scales_on=None, muscles_on=('body',), belly_on=('tail','body','neck'),
      scale_size=1.0, stripe_pos=(-0.22, 0.2), top_stripe=True, hip_x=None, hip_u=0.33, shoulder_u=0.85,
      overlap=0.12, roles=None, scale_shape='box', profile=None, profile_on=None, keel_h=0.22,
      belly_drop=0.3, hump_at='shoulder', hump_h=0.45, hump_len=0.45)
```
`profile` (Rückenfirst `"keel"`, Fassbauch `"round"`, Buckel `"hump"`) und fertige Fleischfresser-Rümpfe
`spine_preset(kind)`: siehe Abschnitt 14.2. Ohne `profile` baut `spine` genau wie bisher.
Im Rezept: `spine=dict(path=spine_path(...), tail_joints=3, hip_u=0.25, ...)`. Pro Segment wie beim Rex:
Kern, Rückenstreifen, 2 Seitenstreifen, 2 Rückenschuppen (`scale_shape="pyramid"` = spitz), Bauchstreifen +
Schuppenlinien (ab `belly_from`), Muskelflächen am Rumpf. `hip_u`/`hip_x` = Hüfte (Body-Drehpunkt, Anker der
Hinterbeine), `shoulder_u` = Schulter (Anker für Arme/Vorderbeine/Flügel). Alternativ eigene Punkte:
`spine=dict(path=dict(pts=[(x,z),...], wh=[(w,h),...], n_tail=6, n_body=3, n_neck=1))` (siehe Rex).

### 5.3 Köpfe

Gemeinsame Parameter: `at` (Kiefergelenk, Standard = Halsende), `scale` (1 = Rex-Kopf), `snout`
(Schnauzen-Streckung), `width`, `height`, `tilt` (Grad, + = Nase hoch), `jaw_open` (Grad), `eye_size`, `throat`.
Jeder Kopf legt die Gelenke `Head` und `Jaw` an und setzt Anker für Merkmale:
`brow_L/R, cheek_L/R, eye_L/R, nose, skull_top, skull_back, snout_top, jaw_tip`.

| Funktion | Wofür | Besondere Parameter |
|---|---|---|
| `theropod_head` | Fleischfresser (Rex-Kopf) | `teeth`, `brow_horns`, `bumps`, `tooth_len`, `nose_ridge` |
| `beak_head` | Pflanzenfresser mit Hornschnabel | `teeth="blunt"/False`, `duck` (Entenschnabel), `hook`, `beak_role`, `brow` |
| `sauropod_head` | Sauropoden | `arch` (1 = Brachiosaurus-Nasenbogen, 0 = Diplodocus) |
| `ceratopsian_head` | Ceratopsier (ohne Hörner/Schild!) | `beak_role`, `cheek_horns` |
| `pterosaur_head` | Flugsaurier | `beak_len`, `teeth` (Nadelzähne), `crest="back"/"sail"/"none"`, `crest_len`, `crest_h`, `crest_role` |
| `marine_head` | Mosasaurier, Pliosaurier, Ichthyosaurier, Krokodile | `teeth`, `eyes_top` (Krokodil), `tooth_len`, `bumps` |
| `dome_head` | Pachycephalosaurier | `dome`, `spikes` (Stygimoloch), `spike_len`, `dome_role` |
| `crest_head` | Hadrosaurier = `beak_head(duck=True)` + `head_crest` | `crest="tube"/"helmet"/"spike"/"ridge"/"flat"`, `crest_size` + alle `beak_head`-Parameter |

Zähne: Fleischfresser bekommen zackige Pyramiden-Zähne (unregelmässige Längen, gekippt; Anzahl passt sich der
Schnauzenlänge an). Pflanzenfresser bekommen Schnabel + stumpfe Blockzähne. Bausteine für eigene Köpfe:
`HeadKit`, `eye`, `tooth`, `teeth_row`, `blunt_teeth` (siehe `lib/heads.py`).

**Fleischfresser:** nicht mehr `theropod_head` für alle, sondern je Familie ein eigener Schädel
(`tyrant_skull`, `carcharo_skull`, `abeli_skull`, `spino_skull`, `raptor_skull`, `basal_skull`, `megalo_skull`,
`synapsid_skull`, `rauisuchian_skull`, `monitor_skull`, `bird_skull`), siehe Abschnitt 14.1.

### 5.4 Gliedmassen

```
biped_legs(d, hip=None, spread=None, stride=(22, -12), **leg_parameter)
quad_legs(d, hind=None, front=None, hip=None, shoulder=None, stride=10)   # hind/front = dict(leg_parameter)
leg(d, side, s, hip, names=('LegUpper','LegLower','Foot'), parent='Body', scale=1.0, thick=1.0, thigh=1.0,
    shin=1.0, meta=1.0, hip_a=0, knee=-45, ankle=62, foot='claw', toes=3, claws=True, dew=True,
    foot_len=1.0, toe_spread=1.0, sickle=False, roles=None, style=None)
```
`style` = Bein-Archetyp `"pillar"`, `"runner"`, `"raptor"`, `"stubby"`, `"bird"` (Abschnitt 14.3); geht auch über
`biped_legs(..., style=...)`. Ohne `style` = Rex-Bein wie bisher.
Jedes Bein wie beim Rex: Oberschenkel aus 2 Teilen, Kniescheibe, Unterschenkel, Mittelfuss + Schuppenplatte, Fuss,
Zehen, Krallen. `foot`: `"claw"` (Theropode, +`dew` Afterkralle, +`sickle` Sichelkralle), `"hoof"` (stumpf),
`"pillar"` (Säulenfuss), `"webbed"` (Schwimm-/Flugsaurierfuss). `knee`/`ankle` sind relativ (Rex −45/+62;
Säulenbein ~−10/+10; Vorderbein mit Ellbogen nach hinten +20/−15). `hip=None` nimmt die Hüfte aus der Wirbelsäule.
`hip=(x, y, z)` ist der linke Hüftpunkt (rechts wird gespiegelt). Prüfe in der Seitenansicht, dass die Füsse
unter dem Körper stehen; das Modell wird automatisch auf den tiefsten Punkt gestellt.

```
arms(d, shoulder=None, spread=None, style='short', length=1.0, thick=1.0, claws=2, claw_len=1.0,
     upper_a=-50, lower_a=10, hand_a=-35, feathers=0, roles=None)
```
`style="short"`: Rex-Ärmchen. `style="long"`: Raptoren, Spinosaurus, Therizinosaurus (`claw_len=3`), Deinocheirus;
`feathers` = Federn am Unterarm. Arm-Archetypen `style="nub"`, `"grasp3"`, `"thumbclaw"`, `"wingarm"`: Abschnitt 14.4.

```
wings(d, shoulder=None, style='membrane', span=3.2, chord=1.1, sweep=8, dihedral=6, wrist=0.42,
      panels=(4, 5), claws=3, bone=0.12, roles=None, feather_count=7)
flippers(d, front=None, back=None, roles=None)   # front/back = dict(at, length, width, sweep, droop) oder False
```
`wings` Rollen-Schlüssel: `bone, edge, membrane, membrane2, vein, nail, feather, feather2, tip, covert`
(z.B. `roles=dict(membrane="gd", membrane2="gd")`). `style="feather"` für Archaeopteryx/Microraptor.

### 5.5 Merkmale

| Funktion | Wofür | Wichtige Parameter |
|---|---|---|
| `horns` | Hörner am Kopf | `where="brow"/"nose"/"cheek"/"skull"` oder `at=(x,y,z)` kopf-lokal, `length`, `base`, `segs`, `up`, `out`, `curve`, `role`, `tip_role` |
| `frill` | Nackenschild | `width`, `height`, `tilt`, `curve`, `rows`, `rim`, `long_spikes` (Styracosaurus), `hooks` (Kosmoceratops), `spots` |
| `back_plates` | Rückenplatten / Rückenstacheln | `n`, `kinds`, `u_from`, `u_to`, `height`, `peak`, `alternate`, `parts` (3/4), `shape="plate"/"spike"` |
| `tail_spikes` | Thagomizer | `pairs`, `length`, `u_from`, `u_to`, `out`, `back` |
| `sail` | Rückensegel | `kinds`, `u_from`, `u_to`, `height`, `n`, `profile="arc"/"peak"/"hump"/"fin"` |
| `dorsal_fin` | Rückenflosse | `u`, `height`, `length` |
| `tail_fin` | Schwanzflosse | `style="shark"/"crescent"/"paddle"`, `height`, `length` |
| `club_tail` | Keulenschwanz | `size`, `handle` |
| `armor_plates` | Osteoderm-Raster | `n`, `rows` (Winkel vom Scheitel), `size`, `knobs`, `side_spikes`, `spike_len` |
| `feathers` | Federbüschel | `region="tail"/"body"/"neck"/"arms"/"legs"`, `n`, `length`, `width`, `sides`, `top`, `spread` |
| `feather_crest` | Federschopf am Kopf | `n`, `length`, `spread`, `lift` |
| `feather_coat` | Federkleid aus Schindel-Platten (Rumpf, Hals, Oberschenkel) | `regions`, `n`, `n_neck`, `n_thigh`, `rows`, `ridge`, `length`, `width`, `lift` (Abschnitt 14.5) |
| `head_crest` | Kopfkamm | `style="tube"/"helmet"/"spike"/"ridge"/"double"/"fan"`, `size` |
| `shoulder_spikes` | Schulterstacheln | `n`, `u`, `length`, `out`, `back` |
| `scutes` | Krokodil-Rückenschilde | `kinds`, `n`, `rows` (2/4), `size`, `side_spikes` (Desmatosuchus) |
| `spots` | Flecken / Fantasy-Overlay | `kinds`, `n`, `size`, `role`, `seed`, `material` ("Neon"), `lod` |

Hilfen: `curved_horn(d, name, start, direction, length, base, segs, curve, ...)` (beliebiger gebogener Stachel,
Weltkoordinaten), `along(d, kinds, u)` (Punkt auf der Wirbelsäule → `pos, a, w, h, joint, frame`).

### 5.6 Rezepte, Hybride, Ableitungen

`C(fn, **kw)`, `assemble(recipe)`, `load_recipe("Triceratops", frozen=True)` (liefert `HYBRID_RECIPE`, falls das
Skript eines hat, sonst `RECIPE`; Abschnitt 14.6), `load_frozen("TyrannosaurusRex")` (Modul `dinos/_v1/<Id>.py`),
`hybrid(a, b, id, head='a', spine='b', limbs='b', features=('a:*','b:*'), palette=None, plan=None, base_scale=None, head_kw=None, spine_kw=None, limbs_kw=None, extras=())`,
`derive(base, id, palette=None, add_features=(), remove_features=(), extras=(), **changes)`,
`pick_features(recipe, ["horns", "frill"])`.

### 5.7 Eigene Blöcke (extras)

Wenn eine Bibliotheksfunktion nicht reicht, schreibe im eigenen Dino-Skript eine Funktion `fn(d)` und trage sie
in `extras` ein. Werkzeuge auf `d`:

```
d.box(name, size, at, role, j="Body", rot=IDENT, frame=None, lod=1, material=None)  # Quader
d.pyramid(name, size, at, role="w", j=..., rot=..., frame=...)   # Spitze lokal +Z; rot=flip_down() -> unten
d.wedge(name, size, at, role, j=...)                             # Keil: hohe Seite hinten (-X), Schräge vorne
d.gable(name, size, at, role, j=..., rot=..., frame=..., down=False)  # Satteldach aus 2 Keilen (Abschnitt 14.7)
d.spike(name, base, length, at, direction, role, j)              # Pyramide in Richtung direction
d.beam(name, a, b, w, h, role, j, up=(0,0,1))                    # Quader von Punkt a nach b
Frame(origin, rot)  .p(local) .sub(...)   pitch(a) yaw(a) roll(a) rot(A, B)   SIDES   LOD_CORE / LOD_DETAIL
d.spine.at("body", u) / d.spine.top("tail", u) / along(d, ("tail","body"), u)   d.head.p((x,y,z))   d.anchors[...]
```
Beispiel Iguanodon-Daumenstachel (braucht `arms(...)` davor, Anker `hand_L/R`):

```python
def thumb_spikes(d):
    for side, s in SIDES:
        d.spike(f"thumb{side}", 0.08, 0.3, d.anchors[f"hand_{side}"], (0.3, s * 0.5, 0.7), "w", f"ArmLower{side}")

RECIPE = dict(..., extras=[thumb_spikes])
```

`j` = Gelenk, an dem das Teil hängt (es bewegt sich mit). Nutze `along(...)["joint"]` bzw. `d.head.joint`.
`lod=LOD_DETAIL` für Kleinteile (fallen bei `detail="low"` weg). `material` nur für Fantasy-Effekte ("Neon").

## 6. Gelenk-Namen (verbindlich für Animationen)

Jedes Teil hängt an genau einem Gelenk. Im Roblox-Modell heisst das grösste Teil der Gruppe wie das Gelenk und
enthält den `Motor6D` gleichen Namens.

| Gelenk | Eltern | Drehpunkt | Inhalt |
|---|---|---|---|
| `Root` | – | Boden unter der Modellmitte | unsichtbares PrimaryPart |
| `Body` | Root | Hüfte (Wirbelsäule) | Rumpf-Segmente + Rückenmerkmale am Rumpf |
| `Neck`, `Neck2`, `Neck3`, `Neck4` | Body → Neck → … | Halsansatz je Abschnitt | Halssegmente, Kehle |
| `Head` | letztes Halsgelenk | Halsende | Schädel, Augen, obere Zähne, Hörner, Kamm, Schild |
| `Jaw` | Head | Kiefergelenk | Unterkiefer, Zunge, untere Zähne |
| `Tail1` … `TailN` | Body → Tail1 → … | Schwanzansatz je Abschnitt (Tail1 am Rumpf) | Schwanzsegmente, Keule, Stacheln, Flosse |
| `LegUpperL/R`, `LegLowerL/R`, `FootL/R` | Body → … | Hüfte, Knie, Knöchel | Hinterbeine (alle Läufer) |
| `FrontUpperL/R`, `FrontLowerL/R`, `FrontFootL/R` | Body → … | Schulter, Ellbogen, Handgelenk | Vorderbeine (Vierbeiner) |
| `ArmUpperL/R`, `ArmLowerL/R` | Body → … | Schulter, Ellbogen | Arme (Zweibeiner; Hand + Krallen in ArmLower) |
| `WingL/R`, `WingTipL/R` | Body → Wing | Schulter, Handgelenk | Flügel |
| `FlipperFrontL/R`, `FlipperBackL/R` | Body | Flossenansatz | Flossen |

Achsen: Alle Gelenk-Frames sind am Modell ausgerichtet (Roblox: X rechts, Y oben, Z hinten).
Kiefer öffnen / Kopf nicken / Beine schwingen = Drehung um X; Schwanz wedeln = Drehung um Y.

**Baupläne** (`plan`, bestimmt die Animations-Sets; Pflicht-Gelenke werden geprüft):

| Plan | Körper | Pflicht (zusätzlich zu Root, Body, Head, Jaw, Tail1) |
|---|---|---|
| `BigTheropod` | grosser Zweibeiner-Fleischfresser, kurze Arme | Neck, LegUpper/LegLower/Foot L+R, ArmUpper L+R |
| `Raptor` | kleiner/mittlerer Zweibeiner, lange Arme, oft Federn | wie BigTheropod |
| `Ornithopod` | Pflanzenfresser auf 2 oder 4 Beinen (Front* optional) | Neck, LegUpper L+R, Foot L+R |
| `Sauropod` | Langhals-Vierbeiner | Neck, LegUpper L+R, FrontUpper L+R |
| `Ceratopsian` | Horn-Vierbeiner | Neck, LegUpper L+R, FrontUpper L+R |
| `Armored` | Ankylosaurier, Stegosaurier | Neck, LegUpper L+R, FrontUpper L+R |
| `Sprawler` | niedrige Spreizbeiner (Krokodile, Dimetrodon, Desmatosuchus, Tanystropheus) | Neck, LegUpper L+R, FrontUpper L+R |
| `Pterosaur` | Flugsaurier mit Flughaut | Neck, Wing L+R, WingTip L+R |
| `Avian` | gefiederte Flieger (Archaeopteryx, Microraptor) | Neck, Wing L+R, LegUpper L+R, Foot L+R |
| `MarineReptile` | Schwimmer mit Flossen | FlipperFront L+R |
| `Other` | alles andere | – |

## 7. Detailregeln (aus dem Game-Design)

- Nur Quader (+ Pyramiden für Zähne/Spitzen). Grosse Körperteile = wenige grosse Blöcke, Details = kleine Blöcke.
- Muster sind aufgesetzte dünne Blöcke (Streifen, Flecken), keine Texturen.
- 11 Farbrollen wie beim Rex, mit eigenen Tönen. Kräftige, gut unterscheidbare Hauptfarben pro Dino.
- Arttypische Merkmale als Zusatzblöcke: Hörner + Schild (Ceratopsier), Platten + Stacheln (Stegosaurier),
  Segel (Spinosaurus, Dimetrodon, Ouranosaurus), Keule + Panzer (Ankylosaurier), langer Hals (Sauropoden),
  Flügel (Flugsaurier), Flossen (Meeresreptilien).
- **Fleischfresser: zackige Pyramiden-Zähne. Pflanzenfresser: Schnabel oder stumpfe Zähne.**
- Kiefer, Kopf, Beine, Schwanz sind getrennte Gelenke (passiert automatisch).
- **Varianten (Gold, Diamond, Shadow, Neon, Galaxy, Rainbow) ändern nur Farbe/Material – nie die Form.** Keine
  eigenen Varianten-Modelle bauen; das macht der DinoBuilder.
- Eigene Designs; keine Modelle aus bestehenden Roblox-Spielen nachbauen.
- Erkennbarkeit vor Genauigkeit: Silhouette (Seitenansicht) und Kopf müssen das Tier sofort verraten.
- **Unterscheidbar durch Form, nicht nur Farbe** (Designer-Feedback 07.12.2026): ähnliche Dinos (z.B. die grossen
  Theropoden, die Sauropoden, Krokodile, Meeresreptilien, Flugsaurier) brauchen je ein eigenes Formmerkmal –
  Kopfform, Kamm/Hörner, Hals-/Schwanzlänge, Beinbau, Rückenlinie. Test: Vorschau in Graustufen nebeneinander.
- Sauropoden: dicke Oberschenkel, Säulenbeine (Muster `leg_shape`-extra in den Sauropoden-Rezepten).
- Weitere wiederverwendbare `extras` aus der Überarbeitung: `gator_head` (Deinosuchus), `sarco_face` (Sarcosuchus),
  `crown_spikes` (Styracosaurus), `sprint_legs` (Gallimimus), `membrane_wings` (Tapejara).

## 8. Bauplan-Rezepte (Vorlagen in `tools/modelgen/templates/`)

| Paket | Vorlage | Hinweise |
|---|---|---|
| Grosse Theropoden | `dinos/TyrannosaurusRex.py` | **Neu: Archetypen aus Abschnitt 14 verwenden** (Kopf, `spine_preset`, Bein-/Arm-Stil; Zuordnung in 14.9). Alte Hinweise: `theropod_head(snout, height, brow_horns)`; Giganotosaurus/Carcharodontosaurus: `snout≈1.15`, schmaler; Allosaurus: `horns(where="brow", length=0.2)`; Carnotaurus: `horns(where="brow", out=80, up=10)` + `arms(length=0.6)`; Spinosaurus/Baryonyx/Suchomimus: `marine_head(snout=1.4, eyes_top=False)` oder `theropod_head(snout=1.5, height=0.8)` + `sail(profile="arc")` + `arms(style="long", claw_len=1.5)`; Cryolophosaurus `head_crest("fan")`, Dilophosaurus `head_crest("double")`, Monolophosaurus/Guanlong `head_crest("ridge")`, Yutyrannus `feathers` |
| Raptoren | `templates/TplRaptor.py` | `theropod_head(scale≈0.55, snout≈1.3, brow_horns=False)`, `arms(style="long", feathers=3)`, `sickle=True`, `feathers`, `feather_crest`; Compsognathus/Coelophysis klein (`base_scale` 0.6–0.8), Gallimimus/Oviraptor `beak_head`, Therizinosaurus `beak_head` + `arms(claw_len=3)` + Federn |
| Sauropoden | `templates/TplSauropod.py` | Brachiosaurus `arch=1`, Vorderbeine länger; Diplodocus/Apatosaurus/Brontosaurus `neck_angle≈25`, langer Schwanz, `arch=0`; Amargasaurus `back_plates(shape="spike")` am Hals; Mamenchisaurus `n_neck=5`; Saltasaurus `armor_plates(knobs=True, side_spikes=False)` |
| Ceratopsier | `dinos/Triceratops.py` | Styracosaurus `frill(long_spikes=6)` + langes Nasenhorn; Kosmoceratops `frill(hooks=8)`; Pachyrhinosaurus Nasenknubbel statt Horn; Protoceratops/Psittacosaurus klein, kurzer `frill` bzw. keiner, Psittacosaurus zweibeinig (`plan="Ornithopod"`) |
| Panzer-Dinos | `templates/TplAnkylo.py`, `templates/TplStego.py` | Ankylosaurus/Euoplocephalus/Nodosaurus `armor_plates` (+`club_tail` nur Ankylosauriden); Stegosaurus/Kentrosaurus/Huayangosaurus `back_plates` (Kentrosaurus hinten `shape="spike"` + `shoulder_spikes`), Gigantspinosaurus `shoulder_spikes(n=1, length=1.4)`; Scelidosaurus `scutes` |
| Ornithopoden | `templates/TplHadro.py`, `templates/TplPachy.py` | Parasaurolophus `crest="tube"`, Corythosaurus `"helmet"`, Edmontosaurus/Maiasaura `"flat"`/`"ridge"`; Iguanodon `beak_head` + `arms(style="long")` + Daumenstachel als `extras` (Abschnitt 5.7); Pachycephalosaurus/Stygimoloch `dome_head`; Ouranosaurus `sail(profile="hump")` |
| Flugsaurier | `dinos/Pteranodon.py` | Quetzalcoatlus: langer Hals (`n_neck=3`), riesiger Kopf, kleiner Kamm; Tapejara `crest="sail"`; Rhamphorhynchus/Dimorphodon/Eudimorphodon `teeth=True`, langer Schwanz mit `tail_fin(style="paddle")`-Fähnchen; Archaeopteryx/Microraptor `plan="Avian"`, `wings(style="feather")` + `biped_legs` (+ `feathers(region="legs")`) |
| Meeresreptilien | `templates/TplMarine.py` | Mosasaurus `tail_fin("shark")`; Ichthyosaurus/Shonisaurus `tail_fin("crescent")` + `dorsal_fin`, `marine_head(snout=1.5)`; Plesiosaurus/Elasmosaurus `n_neck=4–6`, kleiner Kopf, kurzer Schwanz, grosse Flossen; Liopleurodon/Kronosaurus grosser Kopf, kurzer Hals; Nothosaurus Paddel + kurze Beine möglich |
| Trias | `templates/TplDimetro.py`, `TplRaptor.py` | Coelophysis/Eoraptor/Herrerasaurus/Staurikosaurus/Liliensternus → Raptor-Plan; Plateosaurus/Mussaurus/Melanorosaurus → Sauropod-Plan (kürzerer Hals) oder Ornithopod; Postosuchus `Sprawler` + `theropod_head` + `scutes`; Desmatosuchus `scutes(side_spikes=2)`; Tanystropheus `Sprawler` mit `n_neck=5`; Dimetrodon `sail(profile="peak")`; Nothosaurus/Shonisaurus → Meeres-Vorlage; Eudimorphodon → Flugsaurier |
| Rest | passende Vorlage | Sarcosuchus/Deinosuchus `Sprawler` + `marine_head(eyes_top=True, snout=1.4)` + `scutes(rows=4)`; Deinocheirus `beak_head` + `arms(claw_len=2.5)` + Buckel `sail(profile="hump", height=0.6)`; Dreadnoughtus/Argentinosaurus → Sauropod |

## 9. Grenzen

- **150–250 Teile** bei `detail=full` (der Rex hat 212). Ziel `detail=low` ≤ 160 (Kleinteile mit `lod=LOD_DETAIL`).
- Teile werden gezählt, auch winzige. Sparen: weniger Segmente (`n_tail=5`), `parts=3` bei Platten, `knobs=False`,
  `rows=(0, 45)` bei Panzern, weniger Federn.
- Teure Optionen: `scutes(rows=4)` (~5 Teile je Reihe und Position), `armor_plates` mit 3 Reihen + Knubbeln,
  `wings(style="feather")`, lange Hälse (`n_neck` 4–6). Lieber weniger Positionen (`n`) als winzige Teile.
- Kleinste sinnvolle Teilgrösse ≈ 0.03 Einheiten.
- Teilnamen sind frei, dürfen aber nicht wie ein Gelenk heissen (`Head`, `Body` …).

## 10. Hybride (für die Hybrid-Pakete)

Datei `tools/modelgen/hybrids/<HybridId>.py`, Eltern aus `src/shared/Config/Hybrids.luau`. Muster:
`templates/TplRexatops.py`:

```python
from lib import *
A = load_recipe("TyrannosaurusRex")
B = load_recipe("Triceratops")
RECIPE = hybrid(A, B, id="Rexatops", plan="BigTheropod", head="a", spine="a", limbs="a",
                features=["a:*", "b:horns", "b:frill"],
                palette=mix_palettes(A["palette"], B["palette"], 0.55, take_from_b=("gd", "gdd")))
def build():
    return assemble(RECIPE)
```
Regeln: Körperbau (spine + limbs) von einem Elternteil → `plan` von diesem. Kopf vom anderen oder vom selben.
Merkmale beider Eltern mischen (Kopf-Merkmale haften an jedem Kopf, Rücken-Merkmale an jeder Wirbelsäule).
Palette mischen, damit beide Eltern erkennbar sind. Parameter anpassen: `head_kw=dict(scale=0.9)`,
`spine_kw=...`, oder Merkmal-Liste nachbearbeiten (siehe Vorlage). Teilezahl ≤ 250 beachten.

## 11. Fantasy-Versionen (entfernt) und Grösse pro Dino

**Stand 07.12.2026:** Alle Fantasy-Dinos mit Namenszusatz (Meteor-Rex, Zeitriss-Allosaurus, Gewitter-Brachiosaurus …)
sind auf Wunsch des Designers entfernt: Rezepte, `ModelData/Fantasy/*.luau` und `templates/TplMeteorRex.py` gelöscht,
Seit der Fehler-Runde C sind auch `Data/FantasyDinos.luau` und `fantasyDinoIds` gelöscht (`docs/ABGLEICH.md` V4).
Mythisch und Secret sind jetzt echte Dinos (Seltenheit in `Data/DinoStats.luau`, siehe `docs/balancing.md` 7).
Der Ordner `fantasy/` im Generator bleibt für spätere Event-Modelle. Der Rückfall "Fantasy-Dino nutzt das Modell seines
Basis-Dinos" im DinoBuilder ist seit Fehler-Runde C entfernt; ein Event-Dino braucht ein eigenes Modell (sonst
Elternteil bei Hybriden bzw. Platzhalter):

**Grösse später ändern:** `src/shared/Config/ModelSizes.luau`, `perDino = { Dreadnoughtus = 1.2 }` (Faktor auf das
gebaute Modell, Grenzen 0.25–4). Gilt beim Ziehen, als Begleiter, im Park und im Kampf, weil alle Stellen
`DinoBuilder.scaleFor(level, rarity, dinoId)` nutzen. Kein Neubau der Modelle nötig. Die Grundgrösse im Rezept
(`base_scale`) bleibt die Form-Grösse; `ModelSizes` ist der Regler für das Spiel.

Muster für ein späteres Event-Modell (Datei `tools/modelgen/fantasy/<Id>.py`, ID als normaler Eintrag in `Data/DinoStats.luau`):

```python
from lib import *
BASE = load_recipe("TyrannosaurusRex")
RECIPE = derive(BASE, id="MeteorRex", palette=palette((0.22, 0.18, 0.2), eye=(1.0, 0.45, 0.05)),
                add_features=[C(spots, n=16, role="am", material="Neon", lod=LOD_CORE),
                              C(back_plates, shape="spike", alternate=False, n=7, height=0.45, role="gl",
                                tip_role="am")])
def build():
    return assemble(RECIPE)
```
Leuchtende Teile: `material="Neon"` (bleibt bei Varianten Neon). Themen-Ideen: Lava = dunkle Palette + Neon-Risse,
Frost = hellblau + Kristall-Stacheln (`spots`/`curved_horn` mit `role="gl"`), Gewitter = gelbe Neon-Zacken,
Geist = blass + `material="Glass"`. Gibt es noch kein Fantasy-Modell, baut der DinoBuilder das Basismodell.

## 12. Zusammenarbeit (mehrere Agenten gleichzeitig)

- Schreibe nur deine eigenen Dateien: `tools/modelgen/{dinos,hybrids,fantasy}/<Id>.py`, die erzeugten
  `src/shared/ModelData/*/<Id>.luau` und `build/preview/<Id>.*`.
- **`tools/modelgen/lib/` nicht ändern** (alle Pakete hängen daran). Fehlt etwas, baue es als `extras`-Funktion in
  deinem Skript. Echte Bibliotheksfehler in der Rückmeldung melden.
- Baue mit `build.py <deine Ids>` statt ohne Argumente, damit du keine fremden Dateien neu schreibst.
- Baust du einen Dino um, von dem Hybride abhängen: erst die alte Fassung nach `dinos/_v1/<Id>.py` kopieren und im
  neuen Skript `HYBRID_RECIPE` setzen (Abschnitt 14.6), sonst ändern sich die Hybride mit.

## 13. Roblox-Seite (DinoBuilder)

`src/shared/Modules/DinoBuilder.luau`, Daten über `src/shared/ModelData/init.luau` (`ModelData.get(id)`,
`.has(id)`, `.list()`).

```lua
local DinoBuilder = require(ReplicatedStorage.Shared.Modules.DinoBuilder)
local model = DinoBuilder.build("Triceratops", {
    variant = "Gold", level = 12, rarity = "Rare",   -- oder scale = 1.5
    detail = "full",          -- "low" für Begleiter/Park
    animated = true,          -- false: alles verankert, keine Gelenke (Karten-Viewport, Park-Statue)
    anchored = true,          -- Root verankert; Begleiter per model:PivotTo(cf) bewegen
    cframe = CFrame.new(0, 0, 0), parent = workspace,
})
DinoBuilder.getJoint(model, "Jaw")      -- Motor6D
DinoBuilder.getJoints(model)            -- { [Name] = Motor6D }
DinoBuilder.applyVariant(model, "Neon") -- nur Farbe/Material
DinoBuilder.setHueShift(model, t)       -- Regenbogen-Hook (jede Frame von der Zieh-UI)
DinoBuilder.setScale(model, s)          -- Level-Up
DinoBuilder.scaleFor(level, rarity, dinoId) -- Rarities.modelScale × Leveling.getLevelScale × ModelSizes.get(dinoId)
```
- Aufbau: unsichtbares `Root` (PrimaryPart, am Boden), je Gelenk ein Träger-Teil mit Gelenk-Namen und `Motor6D`,
  übrige Teile per `Weld`; `AnimationController` + `Animator`. Teile: `CanCollide/CanTouch/CanQuery = false`,
  `Massless`, `SmoothPlastic`, Schatten nur bei grossen Teilen. Attribute: Modell `DinoId`, `ModelId`, `Detail`,
  `Scale`, `Variant`, `BodyPlan`, (`MissingModel`); Teil `Role` (Farbrolle).
- Pyramiden → `CornerWedgePart` (Spitze an einer Ecke; der Builder verschiebt das Teil so, dass die Spitze mittig
  sitzt, `Settings.cornerWedgeApex`). Keile → `WedgePart`. Kein MeshPart-Upload nötig.
- Vorlagen werden pro (ID, Detail) einmal gebaut, danach geklont und mit `Model:ScaleTo` skaliert.
- Fehlt ein Modell: Fantasy → Basismodell, Hybrid → ein Elternteil, sonst Platzhalter (`Settings.fallbackId`),
  mit Warnung und Attribut `MissingModel`.
- Datenformat einer `.luau`: siehe Kopf von `src/shared/ModelData/init.luau`.

**In Studio zu prüfen** (ausserhalb von Studio nicht testbar):
1. Zahn-Ausrichtung der `CornerWedgePart` (Spitzen mittig? sonst Vorzeichen in `Settings.cornerWedgeApex` drehen).
2. `Model:ScaleTo` skaliert Motor6D/Weld-Offsets korrekt (sonst `Settings.useScaleTo = false`).
3. Varianten-Looks (Gold-Metal, Diamond-Glass-Transparenz auf Handys, Neon-Farben).
4. Performance mit vielen Begleitern: `detail="low"`, ggf. `animated=false` für ferne/stehende Modelle.

## 14. Archetypen für Fleischfresser

Früher waren alle Fleischfresser gleich aufgebaut: `theropod_head`, dieselben `biped_legs`, `arms` und ein
Kasten-Rücken. Jetzt gibt es pro Familie eigene Bausteine. Sie nutzen Keile (`wedge` → `WedgePart`) und
Pyramiden (`pyramid` → `CornerWedgePart`), damit die Tiere schon als **schwarze Seiten-Silhouette** verschieden
sind, besonders am Kopf. Alle alten Funktionen bauen mit ihren Standardwerten genau wie vorher.

Referenzen (eine pro Archetyp, zum Abschauen): `TyrannosaurusRex` (tyrant), `Giganotosaurus` (carcharo),
`Carnotaurus` (abeli), `Spinosaurus` (spino), `Velociraptor` (raptor), `Coelophysis` (basal),
`Torvosaurus` (megalo), `Dimetrodon` (synapsid).

### 14.1 Köpfe – `lib/heads_carn.py`

Gemeinsame Parameter (wie bei `theropod_head`):
`(d, at=None, scale=1.0, snout=1.0, width=1.0, height=1.0, tilt=0.0, jaw_open=…, teeth=True, eye_size=1.0,
tooth_len=1.0, throat=True, …)`. Jeder Schädel legt die Gelenke `Head` und `Jaw` an und setzt dieselben Anker
(`brow_L/R, cheek_L/R, eye_L/R, nose, skull_top, skull_back, snout_top, jaw_tip`), also passen `horns`,
`head_crest`, `feather_crest` weiter. Die alten Parameter `brow_horns`, `bumps`, `nose_ridge`, `eyes_top` werden
angenommen und ignoriert (damit `head_kw` aus Hybriden nicht bricht). Andere unbekannte Parameter → Fehler.

| Funktion | Form in der Seitenansicht | Eigene Parameter (Standard) | Für |
|---|---|---|---|
| `tyrant_skull` | tiefer Kasten-Hinterkopf, Stirn fällt steil zur hohen stumpfen Schnauze, Wangenflügel, Augen nach vorn, dicke Bananenzähne, Kehle | `jaw_open=20`, `look=30` (Blick nach vorn, Grad), `bosses=True` (Augen-/Wangenhöcker) | Tyrannosaurier |
| `carcharo_skull` | lang, niedrig, schmal; Oberseite ein einziger langer Keil, Augenwulst, Klingenzähne, Kinn | `jaw_open=20`, `brow_ridge=True`, `chin=True` | Carcharodontosaurier, Allosaurier |
| `abeli_skull` | kurz, hoch, stumpf, fast senkrechte Schnauze, Knubbelhaut | `jaw_open=18`, `horns=None/"bull"/"dome"/"nose"`, `horn_len=1.0`, `horn_role="b"`, `knobs=True` | Abelisaurier, Ceratosaurus |
| `spino_skull` | niedriger Hinterkopf, lange Röhrenschnauze in 2 Stufen, Rosette vorne, Nasenlöcher weit hinten, Kegelzähne | `jaw_open=16`, `crest=True` (Stirnkamm), `rosette=1.0` | Spinosaurier |
| `raptor_skull` | flach und lang, Schnauze leicht nach oben gebogen, grosse Augen | `jaw_open=14`, `troodont=False` (kurze Schnauze, Riesenaugen), `cheek_feathers=False`, `feather_roles=("gl","gd")` | Dromaeosaurier, Troodon |
| `basal_skull` | leicht, spitz, Knick mit zahnloser Lücke im Oberkiefer, hängende Pyramiden-Spitze | `jaw_open=14`, `crest=None/"double"/"fan"/"ridge"/"helmet"`, `crest_size=1.0`, `crest_role="gd"`, `crest_edge="gdd"` | frühe Theropoden, Kammträger |
| `megalo_skull` | vorne höher als hinten (Oberseite steigt als Keil), überhängende Zwischenkiefer-Spitze mit Hakenzähnen | `jaw_open=18`, `overhang=1.0` | Megalosaurier |
| `synapsid_skull` | hoch und kurz, Stirn fällt als Keil, Kiefer-Stufe mit Säbel-Eckzähnen, Schläfenfenster | `jaw_open=14`, `saber=1.0` | Dimetrodon |
| `rauisuchian_skull` | hoher schmaler Krokodil-Hochkopf, gewölbte Nase (Keil auf/Keil ab), Knochen-Lid | `jaw_open=18` | Postosuchus |
| `monitor_skull` | flach und lang, Oberseite flacher Keil, kleine Augen, Züngel-Zunge | `jaw_open=16`, `tongue_out=1.0`, `nasal_crest=True` | Megalania |
| `bird_skull` | runder Hirnschädel mit Kuppel, kurze spitze Schnauze, kleine Zähne | `jaw_open=10` | Archaeopteryx |

`CARN_SKULLS` = Wörterbuch Name → Funktion (`"tyrant"`, `"carcharo"` …). Bausteine für eigene Köpfe:
`fang(hk, name, x, y, z, length, rx=0.06, ry=None, down=True, back=0.0, jaw=False, role="w", lod=LOD_DETAIL)`,
`fang_row(hk, prefix, x0, x1, n, y, z, lens, rx=0.06, ry=None, down=True, jaw=False, back=0.0, jitter=1.0, zfn=None,
len_scale=1.0, lod=LOD_DETAIL)`, `carn_eye(hk, side, s, x, z, y, size=1.0, look=0.0, round_pupil=False,
socket="gdd")`, `lower_jaw(hk, L, W, H, x_from=0.0, tongue=0.6, lip=True, scale_row=True, bot=True)`,
`hgable(hk, name, size, at, role="g", down=False, jaw=False, lod=LOD_CORE, stretch=True)`.

### 14.2 Rumpf – `spine(profile=...)` und `spine_preset(kind, **kw)`

| `profile` | Wirkung | Zusatz-Parameter |
|---|---|---|
| `None` (Standard) | Kasten wie bisher (Rückenstreifen, Bauchstreifen + Schuppenlinien) | – |
| `"keel"` | Rückenstreifen wird ein Satteldach (First oben), schmaler hoher Rücken | `keel_h=0.22` (Anteil der Segmenthöhe) |
| `"round"` | Bauchstreifen + Schuppenlinien werden ein umgekehrtes Dach (Fassbauch) | `belly_drop=0.3` |
| `"hump"` | Buckel aus Kasten + 2 Keilen an Schulter oder Hüfte, Anker `hump` | `hump_at="shoulder"/"hip"`, `hump_h=0.45`, `hump_len=0.45` |

Mehrere gehen als Tupel (`profile=("keel", "hump")`). `profile_on` = Abschnitte für keel/round
(Standard keel: Schwanz, Rumpf, Hals; round: Rumpf, Hals).

`spine_preset(kind, **kw)` liefert das fertige `RECIPE["spine"]`-dict. `kw` überschreibt Werte; Pfad-Parameter
(`tail_len`, `back_z`, `neck_angle` …) gehen an `spine_path`, alle anderen (`profile`, `hip_u`, `stripes_on` …) an
`spine`. Werte stehen in `SPINE_PRESETS`.

| `kind` | Rumpf |
|---|---|
| `"tyrant"` | schwerer Rumpf, dicker kurzer S-Hals, Fassbauch (`round`) |
| `"carcharo"` | langer waagrechter Rumpf, langer hoch getragener Schwanz, Rückenfirst (`keel`) |
| `"abeli"` | langer tiefer Rumpf, sehr dicke Schwanzwurzel, kurzer dicker Hals |
| `"spino"` | langer Hals, tief liegender Rumpf mit Fassbauch, hoher Paddelschwanz (`tail_flat=2.1`) |
| `"raptor"` | schlank, steifer dünner Stabschwanz, S-Hals |
| `"basal"` | sehr schlank, langer S-Hals (`n_neck=3`), peitschenlanger Schwanz (`n_tail=7`) |
| `"megalo"` | hohe Hüfte mit Buckel (`hump`, `hump_at="hip"`), Rumpf fällt nach vorne ab, kurzer dicker Hals |

### 14.3 Beine – `leg(..., style=...)` / `biped_legs(..., style=...)`

`LEG_STYLES[style] = (thick, thigh, shin, meta, knee, ankle)`: die ersten vier sind Faktoren auf die
eigenen Werte, `knee`/`ankle` werden addiert. Dazu kommen eigene Teile.

| `style` | Form | Faktoren | Eigene Teile | Für |
|---|---|---|---|---|
| `"pillar"` | dick, kurzer Mittelfuss, steiler | 1.3 / 1.02 / 0.98 / 0.7, +10 / −12 | Keil-Muskel hinten am Oberschenkel | tyrant, megalo |
| `"runner"` | lang und dünn, langer Mittelfuss | 0.8 / 0.96 / 1.3 / 1.42, −6 / +8 | Schienbein-Kamm (Keil) | carcharo, abeli, basal |
| `"raptor"` | 2 Bodenzehen, keine Afterkralle | 0.86 / 1.0 / 1.08 / 0.9, 0 / +4 | angehobene gebogene Sichelkralle | raptor |
| `"stubby"` | kurz, breiter Fuss (`foot_len`×1.12, `toe_spread`×1.4) | 1.12 / 0.92 / 0.62 / 0.7, +12 / −10 | Schwimmhaut-Platte | spino |
| `"bird"` | sehr dünn, lange Zehen (`foot_len`×1.25), keine Afterkralle | 0.58 / 0.92 / 1.32 / 1.38, −4 / +6 | Hallux (Zehe nach hinten) | bird, kleine Coelurosaurier |

### 14.4 Arme – `arms(..., style=...)`

Jeder Stil hat eigene Standardwinkel (`ARM_STYLES`), solange `upper_a`/`lower_a`/`hand_a` auf dem Standard
(−50/10/−35) stehen. Anker `hand_L/R` wie bisher.

| `style` | Form | Für |
|---|---|---|
| `"nub"` | winziger Ober-/Unterarm, Hand mit Fingerstummeln (`claws` = Anzahl, z.B. 4) | Abelisaurier |
| `"grasp3"` | lange Greifhand, 3 gefächerte Finger mit Krallen | Allosaurier, Carcharodontosaurier, frühe Theropoden |
| `"thumbclaw"` | kräftiger Arm, riesige gebogene Daumenkralle (`claw_len`) + 2 kleine Finger | Spinosaurier, Megalosaurier |
| `"wingarm"` | Schwungfedern-Fächer am Unterarm (`feathers`, Standard 6) + Deckfedern, 3 Krallen | Dromaeosaurier |

### 14.5 Federkleid – `feather_coat`

```
feather_coat(d, regions=("body","neck","thigh"), n=4, n_neck=3, n_thigh=3, rows=(38.0, 82.0), ridge=True,
             length=0.42, width=0.3, lift=14.0, u_from=0.12, u_to=0.92, role="gl", role2="gd",
             thigh_role=None, detail_every=2)
```
Schindel-Platten links/rechts am Rumpf (`n` Positionen × `rows` = Winkel vom Rückenscheitel), am Hals (`n_neck`)
und an den Oberschenkeln (`n_thigh`, braucht die Beine davor). Die hintere Kante ist um `lift` Grad abgehoben,
`ridge=True` setzt eine Firstreihe. Jede `detail_every`-te Platte ist `LOD_DETAIL`. Für Raptoren, Yutyrannus,
Guanlong, Compsognathus. Teuer: `n`×`len(rows)`×2 Teile, lieber eine Reihe (`rows=(62.0,)`).

### 14.6 Umbau ohne die Hybride zu ändern

Hybride lesen ihre Eltern über `load_recipe(...)`. Damit ein Umbau die Hybride nicht verändert:
1. Altes Skript unverändert nach `tools/modelgen/dinos/_v1/<Id>.py` kopieren (wird nicht gebaut: Ordner mit `_`).
2. Im neuen Skript: `V1 = load_frozen("<Id>")` und `HYBRID_RECIPE = V1.RECIPE`. Von Hybriden benutzte
   Helfer weiterreichen (z.B. `snout_crest = V1.snout_crest` beim Spinosaurus).
3. `load_recipe("<Id>")` liefert dann `HYBRID_RECIPE`; `load_recipe("<Id>", frozen=False)` das neue `RECIPE`.

Sollen die Hybride später auf die neue Fassung umsteigen: im Hybrid-Skript `load_recipe(..., frozen=False)`
nutzen (oder `HYBRID_RECIPE` im Eltern-Skript löschen) und die Hybride neu bauen und prüfen.
Die acht Referenzen oben sind so eingefroren.

### 14.7 Keile – `d.gable` und Drehungen

`d.gable(name, size, at, role, j="Body", rot=IDENT, frame=None, lod=LOD_CORE, down=False)`: Satteldach aus zwei
Keilen `name+"L"`/`name+"R"`; `size=(Länge, Gesamtbreite, Höhe)`, First oben in der Mitte; `down=True` dreht es
um (Kiel unten, z.B. Bauch). Fertige Drehungen für `shape="wedge"` (Grundform: Boden voll, hohe Seite hinten):

| Konstante | Keil |
|---|---|
| `WEDGE_FWD` | hoch hinten, fällt nach vorne ab (Grundform) |
| `WEDGE_BACK` | hoch vorne, fällt nach hinten ab |
| `WEDGE_UNDER_BACK` | oben voll, tief hinten (Unterseite steigt nach vorne) |
| `WEDGE_UNDER_FWD` | oben voll, tief vorne |
| `GABLE_L` / `GABLE_R` | Dachhälfte, First links / rechts |
| `GABLE_DOWN_L` / `GABLE_DOWN_R` | umgekehrte Dachhälfte |

Pyramiden: Spitze lokal +Z; `pitch(-90)` richtet sie nach vorne (+X).

### 14.8 Beispiel

```python
from lib import *

RECIPE = dict(
    id="Albertosaurus", plan="BigTheropod", base_scale=0.95,
    palette=palette((0.55, 0.42, 0.30)),
    spine=spine_preset("tyrant", body_h=1.15, tail_len=4.6),          # schlanker als der Rex
    head=C(tyrant_skull, scale=0.9, snout=1.2, width=0.85, jaw_open=18),
    limbs=[
        C(arms, style="nub", claws=2, length=0.8),
        C(biped_legs, style="runner", stride=(22, -12), foot="claw", toes=3, dew=True),
    ],
    features=[C(horns, where="brow", length=0.18)],
)
def build():
    return assemble(RECIPE)
```

### 14.9 Referenzen und Zuordnung der übrigen Fleischfresser

| Referenz | Kopf | Rumpf | Arme / Beine | Merkmal | Teile (low) |
|---|---|---|---|---|---|
| TyrannosaurusRex | `tyrant_skull` | `tyrant` (round) | `short` / `pillar` | Muskelflächen | 219 (132) |
| Giganotosaurus | `carcharo_skull` | `carcharo` (keel) | `grasp3` / `runner` | Stirn-Zacken, Querbänder | 237 (143) |
| Carnotaurus | `abeli_skull(horns="bull")` | `abeli` | `nub` / `runner` | Flanken-Knubbel, Flecken | 207 (135) |
| Spinosaurus | `spino_skull` | `spino` (round) | `thumbclaw` / `stubby` | Segel `arc` + Schwanzflosse | 229 (157) |
| Velociraptor | `raptor_skull(cheek_feathers=True)` | `raptor` | `wingarm` / `raptor` | `feather_coat`, Schwanzfächer | 229 (152) |
| Coelophysis | `basal_skull` | `basal` | `grasp3` / `runner` | Peitschen-Ringe | 230 (136) |
| Torvosaurus | `megalo_skull` | `megalo` (hump) | `thumbclaw` / `pillar` | Doppelreihe Schuppenplatten | 236 (150) |
| Dimetrodon | `synapsid_skull` | eigener Spreizer-Rumpf (round) | `quad_legs` | Segel `peak` | 194 (147) |

Empfehlung für die übrigen Fleischfresser (Archetyp + Zweit-Unterschied innerhalb der Familie):

| Archetyp | Dino | Zweit-Unterschied |
|---|---|---|
| tyrant | Tarbosaurus | schmaler langer Kopf (`snout≈1.2`, `width≈0.85`), Arme `nub` (winzig) |
| tyrant | Daspletosaurus | kurzer tiefer Kopf (`snout≈0.85`, `height≈1.15`) + Augenhörner (`horns(where="brow")`) |
| tyrant | Albertosaurus | leicht: Beine `runner`, schlanker Rumpf (`body_h` kleiner), langer Kopf |
| tyrant | Gorgosaurus | Beine `runner` + Rückenfirst (`profile="keel"`) + Augenhörnchen |
| tyrant | Yutyrannus | `feather_coat` (ganzer Körper) + Nasenkamm `head_crest("ridge")`, Arme `grasp3` |
| carcharo | Carcharodontosaurus | höherer Kopf (`height≈1.15`), Beine `pillar` (schwerer als Giga) |
| carcharo | Mapusaurus | schlanker Kopf (`width≈0.8`), kleiner, dunkle Querbänder |
| carcharo | Acrocanthosaurus | niedriger Rückenkamm `sail(profile="hump", height≈0.6)` |
| carcharo | Allosaurus | Augenhörnchen `horns(where="brow", length≈0.2)`, kleiner, `chin=False` |
| carcharo | Sinraptor | flacher langer Kopf (`snout≈1.25`) + Doppelleiste `head_crest("double", size≈0.5)` |
| carcharo | Yangchuanosaurus | Nasenknubbel `horns(where="nose", length≈0.15)` + Hump an der Schulter |
| abeli | Majungasaurus | `horns="dome"`, Beine `pillar` (kurz, stämmig) |
| abeli | Ceratosaurus | `horns="nose"` + Osteodermreihe `back_plates` klein, Arme `grasp3` statt `nub` |
| spino | Baryonyx | kein Segel, Daumenkralle gross (`claw_len≈1.6`), Beine `runner` |
| spino | Suchomimus | niedriger Hüftkamm `sail(profile="hump", height≈0.6)`, längste Schnauze (`snout≈1.2`) |
| raptor | Deinonychus | grösser und schwerer, Federn nur an Armen/Schwanz (kein `feather_coat`), Streifen |
| raptor | Utahraptor | massig (`body_w` grösser, Beine `thick≈1.2`), Kopf `height≈1.15` |
| raptor | Microraptor | `wings(style="feather")` an Armen + Beinfedern, Beine `bird` |
| raptor | Troodon | `troodont=True` (Riesenaugen, kurze Schnauze), Beine `runner` |
| basal | Dilophosaurus | `crest="double"` |
| basal | Cryolophosaurus | `crest="fan"` (Querkamm) |
| basal | Monolophosaurus | `crest="ridge"`, grösser |
| basal | Guanlong | `crest="helmet"` + leichter `feather_coat` |
| basal | Liliensternus | grösser, lange Schnauze (`snout≈1.25`), Rückenstreifen |
| basal | Herrerasaurus | robuster Kopf (`height≈1.1`), `grasp3` mit grossen Krallen (`claw_len≈1.4`) |
| basal | Eoraptor | kurze Schnauze (`snout≈0.85`), klein, Beine `bird` |
| basal | Staurikosaurus | kurzer Hals (`n_neck=2`), Flecken (`spots`) |
| basal | Compsognathus | winzig, Beine `bird`, Federflaum (`feather_coat`, 1 Reihe) |
| megalo | Megalosaurus | ohne Schuppenplatten, `overhang≈0.6`, Rückenfirst statt Buckel |
| rauisuchian | Postosuchus | Sprawler + `scutes` |
| monitor | Megalania | Sprawler, `tongue_out` |
| bird | Archaeopteryx | `wings(style="feather")` + Beine `bird` |
