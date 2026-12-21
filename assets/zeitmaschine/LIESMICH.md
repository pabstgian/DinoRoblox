# Zeitmaschine (Blender-Modell)

- `Zeitmaschine.blend`: Modell plus Vorschau-Licht und Kamera. Die Objekte `Render_*` sind nur für die Vorschau da und werden nicht exportiert.
- `Zeitmaschine.fbx`: nur die Maschine (alle Objekte `TM_*` unter dem Wurzel-Objekt `Zeitmaschine`).
- `build_zeitmaschine.py`: Bauskript. Es baut alles neu:
  `blender.exe -b --factory-startup --python build_zeitmaschine.py -- <Ordner> [render]`
- `renders/`: Vorschaubilder.
- `stats.json`: Dreiecke pro Objekt.

## Grösse

- Einheit 1 = 1 Meter, Z zeigt nach oben, die Vorderseite zeigt nach −Y.
- Sockel: Durchmesser 15. Mit den Türmen ist die Maschine 19 breit und etwa 12 hoch.
- Ungefähr 280 000 Dreiecke in 87 Objekten, ein Material pro Objekt.
- Jedes Objekt hat weniger als 19 000 Dreiecke, damit es unter die Roblox-Grenze von 20 000 pro MeshPart fällt.

## Teile für die Animation

Jedes bewegliche Teil hat seinen Drehpunkt schon im Objekt-Ursprung. Die Achsen sind lokal angegeben.

| Objekt | Drehachse | Kinder |
|---|---|---|
| `TM_Ring_Aussen` (Zahnkranz-Ring) | lokal X (Achse durch die Säulen-Lager) | `_Glow`, `TM_Ring_Mitte` |
| `TM_Ring_Mitte` | lokal Z (senkrecht, Zapfen oben und unten) | `_Messing`, `_Glow`, `TM_Ring_Innen` |
| `TM_Ring_Innen` (mit Ziffern) | lokal Y (Zapfen-Achse) | `_Messing`, `_Glow`, `TM_Sanduhr_Messing` |
| `TM_Sanduhr_Messing` (Kern) | frei, Mitte der Sanduhr | `TM_Sanduhr_Glas`, `TM_Sanduhr_Sand` |
| `TM_Kern_Splitter`, `TM_Kern_Halo` | lokal Z, Mitte des Kerns | – |
| `TM_Zahnrad_{L,R}_{Gross,Klein,Mini}` | lokal Z (Radachse) | – |
| `TM_Uhr_Stundenzeiger`, `TM_Uhr_Minutenzeiger` | lokal Z | – |
| `TM_Hebel_1..3` (Pult) | lokal X (Kippen) | `_Knauf` |
| `TM_Anzeige_{1,2}_Nadel` | lokal Z | – |
| `TM_Startknopf` | Drücken entlang lokal Z | – |
| `TM_Ventil_{L,R}` | lokal Z | – |

## Leuchtende Teile

Leuchtende Teile tragen ein Material, dessen Name mit `Glow` beginnt: Cyan, Violett, Amber, Rot oder Grün. In Roblox werden sie zu Neon.

Die Teile mit den Materialien `Glas` und `KernGlas` sind durchsichtig.
