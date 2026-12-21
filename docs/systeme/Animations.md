# Animationen (`Shared.Animations`, Agent 34)

Prozedurale Animationen für alle Dino-Modelle des DinoBuilders. Es gibt keine Animation-Assets: Jede
Animation ist eine Formel, die die `Motor6D.Transform` der Gelenke relativ zur Ruhepose dreht. Welche Bewegung
ein Tier macht, hängt vom Bauplan (Modell-Attribut `BodyPlan`) und von Sonderfällen je Dino-Id ab.

**Stand:** Code geschrieben und von Hand geprüft (Struktur-Check: Blöcke, Klammern, Bezeichner), `rojo build` ok.
Nicht in Roblox Studio gelaufen (kein Luau-Compiler). Was in Studio zu prüfen ist: Abschnitt 10.

## 1. Dateien

| Datei | Inhalt |
|---|---|
| `src/shared/Animations/init.luau` | Öffentliche API, Spuren (Überblenden, Marker), ein Takt-Treiber für alle Modelle, LOD, Aufräumen |
| `src/shared/Animations/Config.luau` | Einstellungen (Treiber-Ereignis, LOD, Überblenden, Längen, Treffer-Zeitpunkte) |
| `src/shared/Animations/Profiles.luau` | Bewegungs-Parameter je Bauplan (`PLANS`) und Sonderfälle je Dino-Id (`SPECIALS`) |
| `src/shared/Animations/Rig.luau` | Gelenke sammeln, Masse aus `Shared.ModelData`, Gangart bestimmen, Posen-Helfer, `Transform` schreiben |
| `src/shared/Animations/Locomotion.luau` | `Idle` und `Walk` je Gangart |
| `src/shared/Animations/Actions.luau` | `Attack`, `Special`, `Super`, `Hit`, `KO`, `Roar`, `Victory`, Kampf-Stile |
| `src/client/Controllers/CompanionController/ProceduralAnim.luau` | geändert: Begleiter laufen jetzt über `Shared.Animations` (gleiche Schnittstelle wie vorher) |

Gelesen, nicht geändert: `Modules/DinoBuilder.luau`, `ModelData`, `Config/Battle.luau` (Super-Zeitpunkt, Siegesstile),
`CompanionController/init.luau`, `Config/Companions.luau`.

## 2. API

```lua
local Animations = require(ReplicatedStorage.Shared.Animations)

Animations.play(model, name, opts?) -> Track?   -- startet eine Animation (nil: unbekannter Name / keine Gelenke)
Animations.stop(model, name?, fade?)           -- name: diese ausblenden; ohne name: alles (ohne fade sofort + abmelden)
Animations.attach(model, opts?) -> boolean     -- optional: anmelden ohne abzuspielen (bleibt angemeldet)
Animations.detach(model)                       -- sofort abmelden, Ruhepose (wie stop(model))
Animations.setMoveSpeed(model, studsPerSecond?)-- Walk: Schrittfrequenz folgt der echten Geschwindigkeit
Animations.setUpdateInterval(model, seconds)   -- Mindestabstand zwischen Neuberechnungen (eigenes LOD)
Animations.isPlaying(model, name?) -> boolean
Animations.getLength(name, opts?, model?) -> (dauer?, trefferZeit?)   -- echte Sekunden
Animations.describe(model) -> { dinoId, plan, gait, scale, tempo, joints, neck, tail, attack, special, ... }
Animations.getActiveCount() -> number
Animations.NAMES, Animations.Config, Animations.Profiles, Animations.Actions   -- zum Tunen/Debuggen
```

**Namen:** `Idle`, `Walk` (Grund-Schleifen; eine blendet die andere aus) und `Attack`, `Special`, `Super`, `Hit`,
`KO`, `Victory`, `Roar` (Einmal-Animationen; liegen additiv darüber und dämpfen die Grund-Schleife). `KO` hält die
Endpose, bis `stop(model, "KO")` oder `stop(model)`. `Victory` läuft als Schleife (Intro + Wiederholung).

**Optionen (`opts`):**

| Feld | Wirkung |
|---|---|
| `speed` | Wiedergabe-Tempo (1 = normal) |
| `intensity` | Stärke der Bewegung (1 = normal) |
| `duration` | Einmal-Animation auf diese Länge (s) strecken |
| `impactTime` | `Attack`/`Special`/`Super`: Treffer genau nach so vielen Sekunden (Ausholen wird gestreckt/gestaucht) |
| `loop`, `hold` | Einmal-Animation wiederholen / Endpose halten |
| `fadeIn`, `fadeOut` | Überblenden in Sekunden |
| `moveSpeed` | `Walk`: Laufgeschwindigkeit in Studs/s |
| `style` | `Victory`: ID aus `Config.Battle.victoryAnimations` (`RoarShockwave`, `StompDust`, `BoneFireworks`, `Meteor`, `CrownDrop`, `VictoryDance`) |
| `side` | `Hit`/`KO`: -1 links, +1 rechts (Richtung) |
| `onMarker(marker)` | Rückruf bei Markern (siehe unten), läuft per `task.defer` |
| `onEnded()` | Rückruf, wenn eine Einmal-Animation zu Ende ist (bei `KO`: liegt am Boden) |
| `bodyPlan`, `profile` | nur beim ersten `play`/`attach` eines Modells: Bauplan bzw. einzelne Profil-Werte überschreiben |

**Rückgabe `Track`:** lesbar sind `track.name`, `track.duration` (echte Sekunden; Schleifen: eine Runde) und
`track.impactTime` (echter Treffer-Zeitpunkt oder nil).

**Marker:** `Impact` (Treffer bei Attack/Special/Super), `Impact2` (zweiter Schlag: Super und Doppel-Spezials),
`RoarPeak` (Roar), `Down` (KO am Boden), Victory: `Shockwave` (RoarShockwave, Meteor), `Stomp` (StompDust, jede
Wiederholung), `Firework` (BoneFireworks, jede Wiederholung), `Meteor`, `Crown` (CrownDrop). Effekte (Schockwelle,
Staub, Feuerwerk, Krone) baut die UI an diesen Markern; dieses Modul bewegt nur den Körper.

### Standard-Längen (natürlich, `Config.clips`)

| Animation | Länge | Treffer | dämpft Idle/Walk |
|---|---|---|---|
| Attack | 0.9 s | 0.40 s | 45 % |
| Special | 1.6 s | 0.95 s | 65 % |
| Super | Treffer + 1.0 s | `Config.Battle.super.windupSeconds` (1.8 s) | 80 % |
| Hit | 0.5 s | – | 30 % |
| KO | 1.4 s (am Boden 1.0 s), hält | – | 100 % |
| Roar | 2.0 s (Höhepunkt 0.45 s) | – | 60 % |
| Victory | Intro + Schleife je Stil (z.B. RoarShockwave 2.4 + 3.0 s) | – | 65 % |

## 3. Einbau (für die UI-Agenten)

**Modell bauen:** `DinoBuilder.build(id, { animated = true, ... })`. Mit `animated = false` gibt es keine Gelenke;
`play` warnt einmal und gibt nil zurück. **ViewportFrame:** Das Modell muss in einem `WorldModel` im ViewportFrame
liegen, sonst bewegen sich die Gelenke nicht (Roblox-Regel).

**Kampf (Agent 26), Vorschlag zur Zuordnung der Ereignisse aus `Shared.Battle.Events`:**

```lua
-- Dino kommt aufs Feld
Animations.play(model, "Idle")
-- Normalangriff (Hit-Ereignis mit kind Normal): kurz ausholen, Treffer fast sofort
Animations.play(attacker, "Attack", { impactTime = 0.12, onMarker = function(m)
    if m == "Impact" then Animations.play(target, "Hit", { side = 1 }) end
end })
-- ComboStart(ref, isSuper, impactAt): Ausholen bis zum Einschlag strecken
Animations.play(model, if isSuper then "Super" else "Special", { impactTime = impactAt - jetzt })
-- KO: liegt danach am Boden; beim Wechsel Modell entfernen (Destroy meldet automatisch ab)
Animations.play(model, "KO", { onEnded = function() ... end })
-- Ende: Sieger
Animations.play(model, "Victory", { style = result.victoryAnimation, onMarker = zeigeEffekt })
```

**Zieh-UI / Menüs / Lexikon:** im WorldModel `Animations.play(model, "Idle")`; für die Enthüllung z.B.
`Animations.play(model, "Roar")` (Marker `RoarPeak` für Kamera-Wackeln). Beim Schliessen `model:Destroy()`
(meldet automatisch ab) oder `Animations.stop(model)`.

**Begleiter (Agent 21):** `CompanionController` ruft wie bisher `ProceduralAnim.attach/detach/play/step`;
`ProceduralAnim` leitet an `Shared.Animations` weiter (`attach` + `Idle`, `play` = Walk/Idle, `step` =
`setMoveSpeed`). `CompanionController/init.luau` ist unverändert.

## 4. Wie es funktioniert

- **Ein Treiber:** Eine Verbindung auf `RunService.PreSimulation` (= `Stepped`, `Config.driverEvent`) rechnet alle
  angemeldeten Modelle. Sie entsteht beim ersten `play` und wird getrennt, wenn kein Modell mehr angemeldet ist.
  `PreSimulation` läuft nach dem Animator; `DinoBuilder` legt einen `Animator` an, der `Transform` sonst
  überschreiben könnte.
- **Spuren:** Jede laufende Animation ist eine Spur mit Gewicht (Überblenden). Alle Spuren addieren ihre Drehungen;
  Einmal-Animationen dämpfen Idle/Walk (`suppress`). Gleiche Animation neu gestartet: die alte blendet in 0.08 s aus.
  `KO` blendet alle anderen Einmal-Animationen aus.
- **Gelenke:** Alle `Motor6D` mit Dino-Gelenk-Namen (docs/modelle.md Abschnitt 6, dazu `Neck2..`, `Tail1..TailN`
  in beliebiger Zahl, optional `HandL/R`). Fehlende Gelenke werden übersprungen. Hals- und Schwanzwerte sind
  Gesamt-Winkel und werden auf die vorhandenen Glieder verteilt (1 bis 4 Halsgelenke, 1 bis 6 Schwanzgelenke).
  Fremde `Motor6D` (z.B. Zubehör) bleiben unberührt.
- **Achsen (DinoBuilder):** X rechts, Y oben, Z hinten. +X dreht Beine nach vorn, hebt Kopf/Hals, senkt den Schwanz,
  schliesst den Kiefer. Kiefer öffnen = −X (Ruhepose ist schon ~20° offen; Brüllen öffnet um `jawRoar` weiter).
  Flügel/Flossen: links hoch = −Z, rechts hoch = +Z.
- **Gliedmassen-Ausrichtung:** Aus den Gelenk-Positionen (`Shared.ModelData`) wird pro Bein berechnet, ob es senkrecht
  hängt (Schwung um X) oder seitlich absteht (Spreizbein: Schwung um Y, Heben um Z). Krokodile, Beelzebufo und
  Megalania laufen so automatisch richtig. Flügel, die nach unten zeigen (gefaltet, Hände am Boden), schlagen nicht.
- **Skalierung:** Drehungen sind massstabsfrei. Verschiebungen (Rumpf heben, Ausfallschritt) werden in Modell-Einheiten
  gerechnet und mit dem Attribut `Scale` multipliziert (`DinoBuilder.setScale` wird über `AttributeChanged` erkannt).
  Grosse Tiere atmen und laufen langsamer: `tempo = clamp((Höhe/5.5)^-0.35, 0.5, 1.5)`.
- **Walk-Takt:** Mit `moveSpeed` ist die Schrittfrequenz = Geschwindigkeit / (Hüfthöhe × Massstab × `strideK`)
  (Flieger, Schwimmer, Schlangen: Körperlänge statt Hüfthöhe), begrenzt auf `minStepHz..maxStepHz`; langsames Gehen
  macht kleinere Schritte. Ohne `moveSpeed`: `stepHz × tempo`.
- **LOD:** Modelle in `workspace` werden ab 90 Studs Kamera-Abstand mit 15 Hz, ab 220 Studs mit 5 Hz berechnet
  (dazwischen wird die letzte Pose erneut geschrieben, `reapplyOnSkippedFrames`). Viewport/WorldModel: immer volle Rate.
- **Aufräumen:** `model.Destroying` meldet ab. Modelle ohne Parent (Pool) werden nicht gerechnet und nach 30 s ohne
  Parent abgemeldet. Hat ein Modell keine Spur mehr (alles zu Ende), wird es abgemeldet und steht in der Ruhepose
  (ausser es wurde per `attach` angemeldet). Fehler in einem Modell stoppen nur dieses Modell (Warnung einmal).

## 5. Gangarten und Parameter je Bauplan

Gangart (`gait`) kommt aus dem Profil; fehlen die nötigen Gelenke, wird sie aus den vorhandenen Gelenken bestimmt.

| Bauplan | Gangart | Schritt (Hz) | Angriff / Spezial | Besonderes |
|---|---|---|---|---|
| `BigTheropod` | biped | 1.25 | bite / roarBite | kleine Armschwünge, Schwanz pendelt gegengleich |
| `Raptor` | biped | 1.8 | pounce / leapSlash | grössere Schritte, steifer Schwanz, mehr Umschauen |
| `Ornithopod` | quad (mit Front-Gelenken) sonst biped | 1.4 | tailSwing / rearStomp | Vorderbein läuft ¼ Takt nach |
| `Sauropod` | quad | 0.9 | stomp / rearStomp | kleine Hals-Ausschläge (`neckAction` 0.6), Passgang-Folge |
| `Ceratopsian` | quad | 1.35 | charge / chargeRam | Kopf senken, Hörner stossen |
| `Armored` | quad | 1.15 | tailSwing / spinTail | Keule/Thagomizer schwingt, Rumpf dreht mit |
| `Sprawler` | sprawl | 1.25 | lunge / deathRoll | Rumpf schlängelt seitlich, Spreizbeine, Rolle nach dem Biss |
| `Pterosaur` | fly | Flügel 1.0 (Stand) – 1.8 Hz | peck / wingGust | schwebt im Stand mit leichtem Flügelschlag |
| `Avian` | fly | Flügel 1.4 – 3.0 Hz | peck / wingGust | Kopfnicken beim Laufen |
| `MarineReptile` | swim (`tail`) | 0.8 | lunge / breachBite | Schwanz schlägt seitlich, Flossen steuern |
| `Other` | auto | 1.5 | bite / roarBite | z.B. ohne Beine mit Schwanzkette = slither |

Alle Werte (Schwung, Knie, Rumpf-Wippen, Nicken, Schwanz, Kiefer, Flügel) stehen in `Profiles.luau` (`BASE`, `PLANS`).

**Kampf-Stile** (`Actions.STYLES`): `bite` (Ausfallschritt, Maul auf, zuschnappen), `pounce` (ducken, springen, treten,
Arme schlagen), `charge` (Kopf runter, vorstossen, Hörner hoch), `tailSwing`, `stomp` (vorne hochsteigen, stampfen;
Zweibeiner stampfen mit einem Bein), `headbutt`, `armSwipe`, `frontSwipe`, `rearSwipe` (aufrichten, beide Arme/
Vorderbeine schlagen), `kick` (auf den Schwanz lehnen, beidbeinig treten), `smash` (Arme über den Kopf, auf den Boden),
`peck`, `lunge`, `strike` (Hals zurückziehen, vorschnellen), `shakeBite`, `tailSlap`, `wingGust`, `breachBite`.
Spezials (`Actions.SPECIAL_DEFS`) = Stil + Extras (`roar`, `shake`, `paw`, `spin`, `roll`, `double`).
**Super** = Kraft sammeln (ducken, zittern), Brüllen, Spezial-Stil mit Stärke 1.6 und zweitem Schlag (`Impact2`).

**Brüll-Stile** (`roarStyle`): `roar` (Hals hoch, Maul weit auf, Vibrato, Flügel auf), `rear` (auf die Hinterbeine
aufrichten), `chestBeat` (Brust trommeln), `hiss` (Schlange).

**Siegesstile:** `RoarShockwave` (Brüllen, dann stolz), `StompDust` (abwechselnd stampfen; Flieger/Schwimmer tanzen),
`BoneFireworks` (hüpfen, nach oben schauen), `Meteor` (in den Himmel schauen, brüllen), `CrownDrop` (hochschauen,
Kopf nickt beim Aufsetzen der Krone), `VictoryDance` (wiegen, wippen, Arme/Flügel abwechselnd).

## 6. Sonderfälle je Dino-Id (`Profiles.SPECIALS`)

Aus den Modell-Runden (docs/STAND.md). Gesucht wird erst mit `DinoId`, dann mit `ModelId` (Platzhalter-Modelle von
Hybriden nehmen so die Sonderfälle des Eltern-Modells).

| Dino | Sonderfall |
|---|---|
| Gigantopithecus | Knöchelgang: `ArmUpper` laufen als Vorderbeine **gegengleich** zum Bein derselben Seite, Rumpf leicht vorgeneigt; Angriff `smash`, Brüllen = Brust trommeln |
| Procoptodon | Hüpfen: beide Beine gleichzeitig, Rumpf hebt ab, Schwanz als Gegengewicht; Angriff Doppeltritt (auf den Schwanz gelehnt) |
| Megatherium | langsamer Zweibeiner; richtet sich zum Brüllen/Spezial auf (`rear`), Arm-Hieb |
| Chalicotherium | Vierbeiner (Ornithopod mit Front-Gelenken); Vorderbein-Hieb, richtet sich auf |
| DireBear | Kreuzgang; Vorderpranken-Hieb, richtet sich zum Brüllen voll auf |
| Sabertooth, Direwolf, Thylacoleo | Trab, Sprung-Angriff (`pounce`) |
| Andrewsarchus, Daeodon, WoollyRhino, Megaloceros, Mammoth | Trab bzw. Säuger-Werte; Daeodon/Nashorn/Riesenhirsch/Mammut stossen (`charge`) |
| Castoroides | Biss, Spezial = Schwanz auf den Boden klatschen |
| Titanoboa | Schlängeln: Welle über `Body`+`Tail1..Tail6`, Hals gleicht aus, Kobra-Wiegen im Stand; Angriff `strike`, Spezial mit S-Kurve, Brüllen = Zischen |
| Kronosaurus, Liopleurodon | Flossen-Flug (alle vier Flossen schlagen, hinten versetzt, Anstellwinkel dreht mit), Schwanz ruhig; Biss mit Kopfschütteln |
| Plesiosaurus, Elasmosaurus | Flossen-Flug, Angriff mit Halsstoss |
| Basilosaurus | Wal: Schwanz schlägt auf und ab |
| Megalodon | Schwanz-Schwimmer, Biss mit Kopfschütteln |
| Brachiosaurus, Barosaurus | Hals fast senkrecht: kaum Nicken (`neckNod` 0.008, `neckAction` 0.3) |
| Mamenchisaurus, Dreadnoughtus | langer Hebel: kleine Hals-Ausschläge (`neckNod` 0.012, `neckAction` 0.4) |
| Nothosaurus | Beine hängen an den Flossen-Gelenken: Flossen schwingen wie Spreizbeine im Kreuzgang, Rumpf schlängelt |
| Quetzalcoatlus | steht auf den gefalteten Flügeln: **kein Flügelschlag im Stand** (Hände bleiben am Boden), beim Laufen schwingen `WingL/R` wie Vorderbeine (`WingTip` = Hand gleicht aus); keine Flügel-Spreizung in Kampf-Animationen |
| Dodo, Kairuku | Laufvögel (biped), Watscheln (Pinguin stärker), Flügel nur kurz lüften |
| Beelzebufo | Frosch-Hüpfen (Spreizbeine), Vorderbeine greifen im Sprung nach vorn |
| Psittacosaurus | läuft zweibeinig, Front-Gelenke als Ärmchen (`frontAsArms`) |
| Majungasaurus, Baryonyx | kurze geknickte Beine: kleinere Schritte |
| Pachycephalosaurus, Stygimoloch | Kopfstoss |
| Iguanodon, Plateosaurus, Therizinosaurus, Deinocheirus | Arm-Hieb (Therizino/Deinocheirus Spezial: aufrichten und mit beiden Armen) |
| Tanystropheus | Halsstoss |
| Monolophosaurus, Yangchuanosaurus | nur 1 Halsgelenk: kein Sonderfall nötig (Hals-Werte sind Gesamt-Winkel) |

Neuen Sonderfall anlegen: Eintrag in `Profiles.SPECIALS` mit den Feldern aus `Profiles.BASE`.

### Hybride (`Profiles.SPECIALS`, Abschnitt "Hybride")

Grundlage: Docstrings in `tools/modelgen/hybrids/<Id>.py`. 39 der 50 Hybride haben einen Eintrag; die anderen 11
(Compsorex, Deinospinus, Dimetrorex, Ichthyoraptor, Mosarex, Protoraptor, Shonichthys, Spinokylus, Spinorex,
Styracokylus, Yutyraptor) passen zu ihrem Bauplan. Deinospinus braucht keinen Eintrag: Hinterbeine sind gespreizt,
Arm-Beine senkrecht, das erkennt `Rig` je Beinpaar aus den Gelenk-Positionen.

| Hybrid | Werte | Grund |
|---|---|---|
| Pachytops | `attack="headbutt"`, `special="headbuttCharge"` | Kuppel als Rammbock (Bison-Haltung) |
| Pachyrex | `attack="headbutt"` | "Kopfstoss plus Biss" (Spezial bleibt `roarBite`) |
| Carnoraptor, Ankylotops, Dreadnokylus | `attack="charge"` | Stierhörner / Horn-Lanzen / Hals als Rammbalken |
| Triceraptor | `attack="charge"`, `special="chargeRam"` | Sturmlauf mit gesenkten Hörnern |
| Rexatops, Raptorex | `attack="bite"` (Rexatops auch `jawClose=0.2`) | Rex-Kiefer, "starker Biss" |
| Pterorex | `attack="bite"`, `special="leapSlash"` | Sturzflug-Spezial mit Greif-Fängen |
| Brachirex | Brachiosaurus-Hals (`neckNod 0.008`, `neckIdle 0.012`, `look 0.07`, `neckAction 0.3`), `attack="bite"`, Rex-Kiefer (0.45/0.6/0.2) | senkrechter Kranhals mit Rex-Kopf |
| Ankyrex, Saltakylus | Skorpion-Schwanz: `tailWag` 0.12 / 0.1, `tailWagIdle 0.05`; Ankyrex `attack="bite"`, Saltakylus `attack="tailSwing"`, `special="spinTail"` | Keule hoch über dem Rücken |
| Dilophoraptor | `attack="strike"`, `roarStyle="hiss"`, `tailWag 0.08`, `tailWagIdle 0.05` | Kobra-Schirm, Skorpion-Schwanz zittert |
| Ankyraptor, Stegorex, Desmatokylus | `special="spinTail"` | Keule / Thagomizer |
| Amargadocus | `attack="tailSwing"` | Diplodocus-Peitschenschwanz |
| Mamenchibrachio | `neckNod 0.012`, `neckIdle 0.015`, `look 0.09`, `neckAction 0.4`, `attack="strike"` | Kranhals wie Mamenchisaurus, "Fernangriff" |
| Plateobrachio | Brachiosaurus-Hals, `attack="armSwipe"` | zweibeinige Giraffe, Daumenkrallen |
| Gallovi | `attack="peck"`, `neckNod 0.02`, `neckIdle 0.02` | Periskop-Hals, Hakenschnabel |
| Stegotops | `roarStyle="rear"`, `special="rearSwipe"`, `rearUp 0.35` | aufgebäumt, Huf-Vorderbeine; Angriff bleibt `tailSwing` |
| Therizorex / Therizitops | `attack="armSwipe"`, `special="rearSwipe"`, `rearUp` 0.5 / 0.4 | Sensenklauen |
| Baryosaurus | `hindSwing 0.36`, `hindKnee 0.55`, `attack="armSwipe"` | geduckt wie Baryonyx, Daumen-Enterhaken |
| Iguanorex | `attack="frontSwipe"` | Daumen-Lanzen an den Vorderbeinen |
| Deinotheri | `frontLag=π`, `frontKnee 0.2`, `stepHz 1.0`, `attack="frontSwipe"`, `special="rearSwipe"`, `roarStyle="rear"` | Knöchelgänger, siehe unten |
| Sarcorex, Postorex | `gait="quad"` | Rex-Säulenbeine senkrecht; `sprawl` würde schlängeln und bei K.O. in der Luft liegen |
| Quetzarex | wie Quetzalcoatlus (`gait="wingWalk"` …), `attack="bite"`, `special="strike"` | steht auf den gefalteten Flügeln |
| Microspinus | `wingFlapIdle 0.06`, `wingFlapWalk 0.45`, `attack="strike"` | Sturzflug, Speer-Schnauze |
| Troodactyl | `wingFlapIdle 0.35`, `wingIdleHz 2.2`, `wingHz 2.6` | Rüttelflug (Kolibri) |
| Quetzamosa | `tailWag 0.3`, `tailWagIdle 0.15`, `tailLag 0.9` | Schlangenleib schlängelt im Flug |
| Tapejaraptor, Raptoryx, Archaeonychus | `attack="pounce"` | Greif-/Sprungangriff |
| Kronospinus, Liogiga | `swimStyle="flipper"`, `flipperAmp 0.55`, `attack="shakeBite"` | Pliosaurier-Paddel |
| Plesiorex, Tanyplesio | `swimStyle="flipper"`, `flipperAmp 0.5`, `neckAction 0.7`, `attack="strike"` | senkrechter Hals, Fernbiss |

**Deinotheri (Knöchelgang):** Die Arme sind im Modell `Front*`-Gelenke, nicht `ArmUpper*`. `gait="knuckle"` braucht
`ArmUpper*` und fiele zurück. Darum Vierbeiner mit `frontLag=π`: Arm gegengleich zum Bein derselben Seite, also
derselbe Takt wie `knuckle`. Unterschied: der "Ellbogen" (`FrontLower`) beugt wie ein Knie nach hinten (Studio-Test).

### Bauplan-Abdeckung der 50 Hybride

Alle 50 Modelle (`src/shared/ModelData/Hybrids/<Id>.luau`) nutzen 10 Baupläne, alle stehen in `Profiles.PLANS`:

| Bauplan | Anzahl | Gangart (nach Profil) |
|---|---|---|
| Raptor | 10 | biped |
| MarineReptile | 7 | swim: `tail` (Ichthyoraptor, Mosarex, Shonichthys), `flipper` (Kronospinus, Liogiga, Plesiorex, Tanyplesio) |
| Sauropod | 6 | quad |
| Sprawler | 5 | sprawl (Sarcorex, Postorex: quad) |
| BigTheropod, Armored, Pterosaur, Avian | je 4 | biped / quad / fly (Quetzarex: wingWalk) / fly |
| Ornithopod, Ceratopsian | je 3 | Ornithopod: Iguanorex quad, Plateobrachio + Stegotops biped; Ceratopsian quad |

Gelenke, die ein Bauplan nicht bewegt, bleiben in Ruhe oder werden mitbewegt, ohne Fehler: alle Posen-Helfer
(`Rig.rot/move/limb/chain/wave`) überspringen fehlende Gelenke, Ketten mit 0 Gliedern kehren sofort zurück.
Geprüfte Sonderfälle: Mosarex (`ArmUpper` bei MarineReptile: Arme atmen im Stand mit), Rexatops (`ArmUpper` bei
Ceratopsian: schwingen beim Laufen mit), Quetzamosa (Pterosaur ohne Beine, mit `FlipperBack`: Beine werden
übersprungen, Flossen bleiben im Flug ruhig), Schwimmer ohne Beine, Deinotheri ohne `ArmUpper`. Alle Gelenk-Namen der
Hybride sind Dino-Gelenke (`Neck..Neck4`, `Tail1..Tail4`); keine `HandL/R`.

## 7. Offene Werte (alle Standard, in `Animations/Config.luau` bzw. `Profiles.luau`)

| Wert | Standard |
|---|---|
| `driverEvent` | `"PreSimulation"` |
| `reapplyOnSkippedFrames` | `true` |
| `maxDelta`, `orphanTimeout` | 0.1 s, 30 s |
| LOD | Prüfen alle 0.5 s; ab 90 Studs 15 Hz, ab 220 Studs 5 Hz |
| Überblenden | Idle↔Walk 0.25 s, Einmal-Animation ein 0.06 s / aus 0.15 s, Neustart 0.08 s |
| Tempo nach Grösse | Referenz 5.5 Studs, Exponent 0.35, Grenzen 0.5–1.5 |
| Längen/Treffer | siehe Tabelle in Abschnitt 2; `superRecover` 1.0 s, Super-Treffer aus `Config.Battle.super.windupSeconds` |
| Stärke | Attack 1.0, Special 1.3, Super 1.6 |
| Standard-Siegesstil | `RoarShockwave` (wie `Config.Battle.defaultVictoryAnimationId`) |
| Profil-Werte | alle Amplituden/Frequenzen in `Profiles.luau` (Abschnitt 5/6) |

## 8. Offene Punkte und Hinweise

- **Begleiter schweben** nach Bauplan (`Config.Companions.hoverByPlan`: Pterosaur 2.5, Avian 2.0). Das gilt auch für
  Quetzalcoatlus (läuft hier auf den Flügeln) und die Laufvögel Dodo/Kairuku. Vorschlag für Agent 21/Config: Ausnahme
  je Dino-Id (z.B. `hoverByDino = { Quetzalcoatlus = 0, Dodo = 0, Kairuku = 0 }`). Nicht meine Datei.
- **Bauplan `Mammal`** (Vorschlag aus STAND.md) ist nicht nötig: Säuger laufen mit Dino-Plänen plus Sonderfällen.
  Kommt der Plan später, genügt ein Eintrag in `Profiles.PLANS.Mammal`.
- **Hybride:** bekommen die Bewegung ihres Bauplans (`BodyPlan` des Hybrid-Modells). Sonderfälle gelten nur, wenn
  die Hybrid-Id selbst in `SPECIALS` steht oder das Platzhalter-Modell eines Elternteils gebaut wurde. 39 Hybride
  haben einen eigenen Eintrag (Abschnitt 6). Begleiter-Schweben gilt auch für Quetzarex (läuft auf den Flügeln)
  und Archaeonychus (steht in Mantel-Haltung; im Stand kein Flügelschlag, weil die Flügel nach unten zeigen).
- **Baryosaurus** ("Spezial trifft doppelt"): Es gibt kein Spezial mit Kralle + Biss und zweitem Schlag
  (`double` haben nur `rearStomp`, `doubleKick`, `tailSlap`). Bleibt `roarBite` (ein Treffer-Marker).
- **Effekte** (Schockwelle, Staub, Feuerwerk, Meteor, Krone, Kamera-Wackeln) sind nicht Teil dieses Moduls; die UI
  hängt sie an die Marker.
- **Server:** `play` auf dem Server warnt einmal; `Transform` wird nicht repliziert.
- K.O.-Lage (wie tief der Rumpf sinkt) ist aus den Modellmassen geschätzt (`bodyR`), siehe Studio-Test.

## 9. Debug in Studio

```lua
local A = require(game.ReplicatedStorage.Shared.Animations)
local m = workspace.CompanionModels:GetChildren()[1]   -- oder ein selbst gebautes Modell
print(A.describe(m))                  -- Bauplan, Gangart, Gelenkzahl, Spreizung, Angriff
A.play(m, "Roar")  A.play(m, "Special")  A.play(m, "KO")  A.stop(m, "KO")
A.play(m, "Victory", { style = "VictoryDance" })
```

## 10. Studio-Test-Checkliste

1. **Pose sichtbar:** Ein mit `animated = true` gebautes Modell in `workspace`, `play(m, "Idle")`: atmet, schaut sich
   um. Wenn nichts passiert: `Config.driverEvent = "Heartbeat"` probieren; prüfen, ob der Animator `Transform`
   zurücksetzt (dann muss `reapplyOnSkippedFrames` an bleiben).
2. **Vorzeichen:** Walk beim T. rex: Fuss schwingt nach vorn, Knie beugt nach hinten, Schwanz pendelt gegengleich.
   Kiefer: `Roar` öffnet weiter, `Attack` schnappt zu (ohne den Oberkiefer zu durchdringen; sonst `jawClose` senken).
3. **Vierbeiner:** Triceratops, Brachiosaurus, Ankylosaurus: Vorderbeine im Takt, keine Beine durch den Bauch.
   Brachiosaurus/Barosaurus nicken kaum, Mamenchisaurus/Dreadnoughtus nur leicht.
4. **Spreizbeine:** Deinosuchus, Sarcosuchus, Megalania, Beelzebufo: Beine schwingen waagrecht vor/zurück und heben sich
   beim Vorschwingen (Vorzeichen um Y/Z in `Rig.limb`).
5. **Sonderfälle:** Gigantopithecus Knöchelgang (Arm gegengleich zum Bein derselben Seite), Procoptodon hüpft
   beidbeinig, Titanoboa schlängelt (Welle läuft zum Schwanz), Kronosaurus/Liopleurodon schlagen mit allen Flossen,
   Nothosaurus läuft auf den Flossen-Beinen, Quetzalcoatlus hebt im Stand keine Hände, Psittacosaurus läuft zweibeinig.
6. **Flieger:** Pteranodon/Archaeopteryx schlagen im Stand leicht, im Walk stark; Flügel-Vorzeichen (beide hoch
   gleichzeitig).
7. **Schwimmer:** Mosasaurus/Megalodon Schwanz seitlich, Basilosaurus auf/ab.
8. **Kampf:** Attack/Special/Super je Bauplan ansehen; Marker `Impact` kommt sichtbar im Treffer-Moment;
   `impactTime` streckt das Ausholen richtig. Super trifft bei 1.8 s.
9. **KO:** fällt zur Seite und liegt am Boden (nicht in der Luft, nicht tief im Boden: sonst `bodyR` in `Rig.build`
   anpassen); Schwimmer drehen den Bauch nach oben; `stop(m, "KO")` steht wieder auf.
10. **Grösse:** gleiches Modell bei `scale` 0.35 und 3: gleiche Bewegung, Ausfallschritt/Hüpfen proportional,
    grosse Tiere langsamer. Nach `DinoBuilder.setScale` passt sich die Bewegung an.
11. **ViewportFrame:** Modell in `WorldModel`: Idle läuft; ohne WorldModel bewegt sich nichts (erwartet).
12. **Begleiter:** laufen/stehen wie vorher, Schrittfrequenz passt zur Geschwindigkeit, Pool: zurückgelegte Modelle
    stehen in Ruhepose; `Animations.getActiveCount()` sinkt, wenn Begleiter verschwinden.
13. **Leistung:** 30 Begleiter + Kampf im MicroProfiler: der Takt-Treiber (PreSimulation) sollte unter ~1 ms bleiben
    (Desktop). Sonst LOD-Abstände in `Config.lod` senken.
14. **Aufräumen:** `model:Destroy()` während einer Animation: keine Fehler, `getActiveCount()` sinkt.
15. **Hybride** (`-- STUDIO-TEST:` in `Profiles.luau`): Stegotops brüllt aufgerichtet (Schwanz nicht im Boden, sonst
    `rearUp` senken), Deinotheri läuft im Kreuzgang auf den Fäusten (Ellbogen-Beuge), Sarcorex/Postorex liegen bei
    K.O. am Boden, Quetzarex läuft auf den Flügeln wie Quetzalcoatlus, Microspinus gleitet (wenig Flügelschlag),
    Troodactyl rüttelt (schneller Schlag im Stand), Pachytops Kopfstoss, Dilophoraptor zischt. Alle 50 Hybride
    einmal `Idle`, `Walk`, `Attack`, `Special`, `KO`: keine Warnung `[Animations] Fehler bei ...`.

## 11. Angriffs-Effekte: Politur, Uhr und Angriffs-Labor (14.12.2026)

Dieser Abschnitt wurde am 14.12.2026 neu angelegt (auf diesem Rechner fehlte er, ebenso `tools/attacks/check.py`).

**Dateien**

| Datei | Aufgabe |
|---|---|
| `Shared/Animations/Clock.luau` | Angriffs-Uhr: Tempo, Pause, Einzelbild. Im Spiel Tempo 1. |
| `BattleUIController/AttackFxKit.luau` | Gemeinsame Formen: Glühkugel, Stern, weicher Ring, feiner Ring, spitze Linie, Bogen, Blitz, Funken. Nur Roblox-eigene Texturen. |
| `BattleUIController/AttackFxBlocks.luau` | Alle Bausteine, auf dem Kit gebaut. Neu: `crit`, `whiff`, überarbeitetes `deflect`, acht kleine Treffer-Bausteine. |
| `BattleUIController/AttackFx.luau` | Hit-Stop, Rückstoss, Treffer-Arten, Zeit über die Uhr. |
| `BattleUIController/Strikes.luau`, `Arena.luau` | Fristen, Bewegung und Wackeln über die Uhr; `Arena:recoil`. |
| `BattleUIController/AttackLab.luau` | Angriffs-Labor (nur Studio). |
| `tools/attacks/check.py` | Prüft Rezepte gegen Bausteine. |

**Regeln der Politur**

- Keine harten Kanten: Linien laufen spitz zu, Kugeln haben weissen Kern, Farbrand und weichen Rand, Ringe sind
  feine Linien mit weichem Schein, Stacheln sind spitze Dreiecke, Brocken sind rund.
- Alles blendet ein und aus. Nichts verschwindet, solange es sichtbar ist.
- Qualität 0 ist gewollt einfach (weniger Teile, kein Schein), Qualität 1 und 2 fügen Schein, Kern und Partikel hinzu.
- Abbruch räumt sofort auf (`AttackFx:cancel`).
- Hit-Stop: Krit 3 Bilder, Stufe 5 zwei (Normalangriff); Super und Krit 4, Stufe 4 und 5 drei (Bubble). Nie bei
  Ausgewichen oder Blockiert.
- Rückstoss nach Wucht (`Arena:recoil`), Blockiert 40 %, Ausgewichen keiner. Kamera-Wackeln klingt weich aus.
- Treffer-Arten: Krit = weisser Kreuz-Stern, Blockiert = grüne Ringe und Abpraller, Ausgewichen = Luftlinien vorbei.
- Helligkeit gedämpft (Wunsch des Nutzers, 14.12.2026): kein Neon als Standard, kleiner Kern, Schein über
  Transparenz und Farbverlauf statt voller Helligkeit, Punktlichter schwächer. Kein eigener Bloom im Kampf.
- Kleine Treffer-Effekte sitzen vor dem Ziel (dem Angreifer zugewandt) und sind mindestens 28 % der Zielhöhe gross.

**Kleine Treffer-Bausteine (Normalangriff)**

| Baustein | Form | Richtung | Rhythmus |
|---|---|---|---|
| `bite` | zwei Zahnbögen | schliessen sich | 1 Schlag |
| `claw` | drei gebogene Risse | schräg | 3 kurz versetzt |
| `thud` | Bodenring und Staub | nach aussen | 1 |
| `spark` | Lichtpunkt und Funken | zurück zum Angreifer | 1 |
| `push` | Druckring und drei Luftlinien | vorwärts durchs Ziel | 1 |
| `drop` | dicke Linie | senkrecht von oben | 1, dann Ring |
| `peck` / `peck:2` | kurze Stiche | schräg von oben | 1 oder 2 im Takt 0,11 s |
| `sweep:r`, `:l`, `:up`, `:down` | Sichel | je eine Richtung | 1 |
| `jab`, `jab:2`, `jab:3` | parallele Stich-Linien | vom Angreifer ins Ziel | 1 |
| `steps:2`, `steps:3` | Tritt-Ringe mit Staub | laufen aufs Ziel zu | Takt 0,09 s |
| `ripple:3` | Bodenringe | nach aussen | Takt 0,1 s |
| `chip` | runde Splitter | springen im Bogen weg | 1 |
| `feathers`, `leaves`, `bubbles` | Flocken, Blätter, Blasen | trudeln, wirbeln, steigen | 1 |

**Die 22 einfachen Dinos** (Normalangriff: Bewegung, Tempo, Nachbewegung, Baustein; Bubble: Bausteine)

| Dino | Bewegung | Tempo | Danach | Normal | Bubble |
|---|---|---|---|---|---|
| Eoraptor | snap | 1.4 | hop | bite | warp, star |
| Mussaurus | headbutt | 1.1 | settle | push | star, leaves |
| Staurikosaurus | snap | 1.6 | shake | claw | sparks:3 |
| Melanorosaurus | stomp | 0.9 | settle | thud | dust |
| Camarasaurus | neckSlam | 0.85 | settle | drop | leaves, ring |
| Guanlong | bite | 1.25 | settle | sweep:down | sparks:2, star |
| Gigantspinosaurus | ram | 1.0 | settle | jab:2 | spikeBurst |
| Huayangosaurus | tailSwing | 1.1 | tailFlick | sweep:r | slash:2 |
| Iguanodon | armSwipe | 1.0 | settle | jab | tracer, spark |
| Gallimimus | hop | 1.3 | settle | steps:2 | warp, thud |
| Oviraptor | peck | 1.3 | settle | peck | suck, spark |
| Maiasaura | headSwing | 0.95 | settle | sweep:l | ring, thud |
| Protoceratops | snap | 1.15 | recoil | leaves | bite, dust |
| Psittacosaurus | peck | 1.35 | hop | peck:2 | sparks:3 |
| Euoplocephalus | tailSwing | 0.9 | settle | chip | dust |
| Saltasaurus | trample | 1.1 | settle | steps:3 | spikeBurst |
| Nodosaurus | ram | 0.8 | recoil | spark | ring, dust |
| Kosmoceratops | gore | 1.2 | settle | jab:3 | sparks:3, star |
| Dodo | peck | 1.5 | hop | feathers | feathers, star |
| Castoroides | tailSlap | 1.0 | settle | ripple:3 | splash |
| Procoptodon | kick | 1.1 | hop | sweep:up | star, dust |
| Kairuku | peck | 1.2 | settle | bubbles | bubbles, splash |

Gallovi steht im Abschnitt Hybride und wird mit Teil 3 behandelt.

**Angriffs-Labor** (Studio, Knopf «Angriffe» unten rechts)

- Tempo 1×, 0,5×, 0,25×, 0,1× (Taste T), Pause (Leertaste), Bild vor und zurück (Punkt und Komma), Schleife (L).
- Kamera: Kampf, Beide, Angreifer, Ziel, Oben (Taste K).
- Liste umschalten zwischen Dinos und Bausteinen (Galerie aller Bausteine mit Vorlage aus `docs/VFX.md`).
- Messwerte: Zeit, Bausteine, Hit-Stops, Instanzen. Schalter «Hit-Stop» zum Vergleich mit und ohne.
- `AttackLab.checkAll()` und `AttackLab.checkBlocks()` prüfen alle Angriffe und alle Bausteine in Qualität 2 und 0.

**Prüfung**

```
python -I -B tools/attacks/check.py --tabelle
```

Stand 14.12.2026: 224 Einträge (100 Hybride), 61 Bausteine, keine Befunde.

**Getestet und offen**

- Getestet in der Edit-Vorschau (ohne Play): alle Bausteine in Qualität 2, 1 und 0 ohne Fehler, nach 5 s kein Rest;
  Spitze 42 Instanzen je Baustein. Vorher-Nachher-Bilder der 10 Angriffe in `VFX/vergleich/` (nicht im Repo).
- Offen (braucht einen Play-Test): Hit-Stop und Rückstoss im echten Kampf, Labor-Bedienung, `checkAll()` und
  `checkBlocks()`, Handy-Leistung, Zuschauer-Ansicht.
- Offen: Töne (Teil 5), eigener Abschluss je Hybrid (Teil 3), Aufnahme-, Boss-, Netz- und Handy-Modus im Labor.
