# Balancing: Dinos, Hybride, Fantasy-Dinos

Agent 2 (Stats & Fakten). Daten in `src/shared/Data/`:

| Datei | Inhalt |
|---|---|
| `DinoStats.luau` | 124 Dinos (100 aus dem Prompt + 24 Eiszeit-/Känozoikum-Tiere, Abschnitt 4a): Seltenheit, Rolle, HP/Angriff/Verteidigung/Tempo (Level 1), Spezialfähigkeit, echter Fakt, bodyPlan, Ernährung, Tags |
| `HybridStats.luau` | 100 Hybride (1–50 Auswahl aus den 100 des Prompts, 51–100 neu seit 14.12.2026): Seltenheit, Werte, Spezialfähigkeit, Passiv (maschinenlesbar), Fantasie-Text, Ernährung, Tags |
| `SpecialTypes.luau` | Katalog aller 31 Effekt-Typen (Spezial und Passiv) mit Parametern |
| `Balance.luau` | Regeln und Zahlen, nach denen die Werte erzeugt wurden, plus Level-Skalierung, Stärkewert-Vorschlag und Kampf-Empfehlungen |
| `Types.luau` | gemeinsame Luau-Typen |
| `init.luau` | bündelt alles: `Data.DinoStats`, `Data.getBaseStats(id)`, `Data.getStatsAtLevel(id, level)`, `Data.getSpecial(id)`, `Data.getPassive(id)`, `Data.getFact(id)`, `Data.getTags(id)` |

Die IDs folgen der Namensregel aus `AGENTEN_KONTEXT.md` (z. B. `TyrannosaurusRex`, `Rexatops`). Namen, Portale, Hybrid-Eltern und Zieh-Chancen stehen bei Agent 1 in `src/shared/Config/` und werden hier nicht doppelt gepflegt. Fantasy-Dinos gibt es derzeit keine (Abschnitt 7).

## 1. Kampfmodell, auf dem die Zahlen beruhen

Die Werte sind auf die Kampf-Konfiguration von Agent 1 abgestimmt (`Config/Battle.luau`, `Config/Rarities.luau`). Ändert Agent 16 dort etwas Grundlegendes, verschiebt sich die Kampfdauer. Die Daten bleiben aber in sich stimmig.

- **Normaler Treffer** (Empfehlung, `Balance.normalHitDamage`): Schaden = A × A / (A + D). A = Angriff des Angreifers, D = Verteidigung des Ziels. Die Formel ist skalenfrei: Wachsen Angriff, Verteidigung und HP mit dem Level gleich stark, bleibt die Kampfdauer gleich.
- **Angriffstakt:** `Config.Battle.autoAttackIntervalSeconds` (1,8 s) × 100 / Tempo. Empfohlen ist eine Begrenzung auf 0,8 bis 3,0 s (`Balance.attackInterval(speed, baseInterval)`).
- **Spezial:** Schaden = power × normaler Treffer × Kombo-Faktor. Der Kombo-Faktor ist das Mittel der Kreis-Bewertungen aus der Config (Perfekt 1,0, Gut 0,65, Verpasst 0,25). Die Ladezeit (5 / 5 / 5,5 / 6 / 6,5 / 7 / 8 s) und die Kreis-Anzahl (3 / 3 / 4 / 4 / 5 / 6 / 7) kommen aus `Config.Rarities`.
- **Super:** 2,5 × Spezial, wenn die Leiste voll ist (100 Punkte, Perfekt +10, Gut +5 pro Kreis). Im Modell anteilig eingerechnet.
- **Blocken:** 50 % weniger Schaden, Warnung 1 s vorher (Prompt bzw. `Config.Battle.block`).
- **Krit** (gesetzter Wert, `Balance.Battle`): Grundchance 5 %, Faktor 1,5.
- **Effekte:** Gleiche Effekte stapeln nicht, der stärkere zählt. Nach einer Betäubung folgen 3 s Immunität.

Die Rechnungen nehmen an, dass ein Spieler im Mittel einen Kombo-Faktor von 0,7 erreicht und die Hälfte der Blocks gelingt.

## 2. Stat-Bereiche pro Seltenheit (Level 1)

Grundlage ist ein ausgewogener Gewöhnlich-Dino mit HP 1350, Angriff 100, Verteidigung 100 und Tempo 100. Pro Seltenheit werden Angriff und Verteidigung mit dem Seltenheitsfaktor multipliziert. HP bekommen zusätzlich den HP-Faktor: Seltene Dinos haben stärkere Spezials und mehr Kreise (also mehr Super), und ohne den Ausgleich wären Kämpfe zwischen seltenen Teams kürzer. Das Tempo steigt nur um 3 Punkte pro Stufe. Mythisch und Secret sind die hochgestuften echten Dinos (Abschnitt 4).

| Seltenheit | Faktor A/V | HP-Faktor | Kampfwert* | HP | Angriff | Verteidigung | Tempo | Spezial-power (Strike) |
|---|---|---|---|---|---|---|---|---|
| Gewöhnlich | 1,00 | 1,000 | 1,00 | 1120–1770 | 88–119 | 81–121 | 81–129 | 2,2 |
| Ungewöhnlich | 1,10 | 1,070 | 1,19 | 1320–2110 | 98–131 | 88–127 | 80–129 | 2,5 |
| Selten | 1,21 | 1,142 | 1,40 | 1540–2480 | 106–145 | 98–145 | 82–133 | 2,8 |
| Episch | 1,33 | 1,167 | 1,57 | 1870–2870 | 119–154 | 107–160 | 86–139 | 3,1 |
| Legendär | 1,46 | 1,238 | 1,84 | 2000–3280 | 128–176 | 123–146 | 89–136 | 3,4 |
| Mythisch | 1,61 | 1,326 | 2,19 | 2280–3410 | 151–195 | 147–168 | 99–113 | 3,8 |
| Secret | 1,77 | 1,371 | 2,49 | 2760–4110 | 161–215 | 159–184 | 99–110 | 4,2 |

Bereiche nachgeführt von Agent 36 (07.12.2026) aus den aktuellen Daten (inkl. Eiszeit und hochgestufte Dinos). Die oberen Grenzen bei Secret (Shonisaurus 4110 HP, Megalodon Angriff 215) folgen aus den Rollen-Vorlagen (Koloss bzw. Damage) und sind keine Ausreisser, siehe Abschnitt 13.

\*Kampfwert = HP × ausgeteilter Schaden pro Sekunde / erlittener Schaden pro Sekunde gegen einen Referenzgegner, relativ zu Gewöhnlich. Ein Episch-Dino ist also etwa 1,6-mal so stark wie ein Gewöhnlich-Dino auf gleichem Level. Jede Stufe ist 12–19 % stärker als die vorige.

**Spezial-Stärke:** `power` = Grundstärke der Seltenheit minus Kosten des Effekts. Reiner Treffer (Strike) und MultiHit kosten 0, ArmorPierce und Bleed 0,3, Slow, Weaken und EnergySteal 0,4, Stun, Shield und Buff 0,5, Heal 0,6. Hybride bekommen +0,1. Effekt-Parameter wachsen leicht mit der Seltenheitsstufe i (0 = Gewöhnlich … 6 = Secret): ArmorPierce 0,35 + 0,05·i, Blutung 0,06 × Angriff pro s für 4 + 0,5·i s, Betäubung 1,0 + 0,1·i s, Slow 25 % + 2,5 %·i für 4 s, Weaken 20 % + 2,5 %·i für 5 s, Heal 10 % + 1,5 %·i der max. HP, Shield 35 % + 3 %·i für 3 s, Buff 20 % + 3 %·i für 6 s, EnergySteal 30 % + 3 %·i. Die fertigen Werte stehen direkt in den Daten. Seltene Dinos haben also stärkere Spezials, brauchen aber mehr und schwierigere Kreise. Das entspricht dem Prompt.

## 3. Rollenprinzip

Jeder Dino hat eine Rolle (`role`). Alle Rollen haben innerhalb einer Seltenheit denselben Kampfwert, nur die Verteilung ist anders. Jeder Dino weicht zusätzlich um bis zu ±5 % bei Angriff und Verteidigung und ±4 Tempo ab, und die HP gleichen das wieder aus. So sind keine zwei Dinos gleich, aber keiner ist stärker.

| Rolle | Vorlage A / V / T (Gewöhnlich) | HP | Typische Dinos |
|---|---|---|---|
| Balanced (Ausgewogen) | 100 / 100 / 100 | 1350 | Allosaurus, Stegosaurus, Iguanodon, Plesiosaurus |
| Damage (Schaden) | 116 / 94 / 90 | 1183 | T. rex, Spinosaurus, Giganotosaurus, Mosasaurus |
| Speed (Schnell) | 100 / 84 / 126 | 1283 | Velociraptor, Pteranodon, Compsognathus, Gallimimus |
| Tank, Variante Panzer | 92 / 116 / 84 | 1556 | Ankylosaurus, Triceratops, Nodosaurus |
| Tank, Variante Koloss | 92 / 100 / 80 | 1722 | Brachiosaurus, Argentinosaurus, Shonisaurus |

Verteilung (124 inkl. Eiszeit): 33 Tank, 31 Balanced, 29 Damage, 31 Speed. Ohne Eiszeit: 26 Tank, 25 Balanced, 23 Damage, 26 Speed.

Zeit bis zum K.O. in Sekunden (Zeile greift Spalte an, gleiche Seltenheit, Mittelwerte):

| | Balanced | Damage | Speed | Panzer | Koloss |
|---|---|---|---|---|---|
| Balanced | 30 | 26 | 27 | 38 | 39 |
| Damage | 26 | 22 | 23 | 32 | 33 |
| Speed | 26 | 22 | 23 | 33 | 33 |
| Panzer | 38 | 32 | 33 | 48 | 49 |
| Koloss | 39 | 33 | 34 | 49 | 50 |

Die Rollen wurden bewusst nicht extrem gestreut. Bei stärkeren Unterschieden würde ein Kampf Tank gegen Tank über 3 Minuten dauern.

## 4. Seltenheiten pro Portal

**Stand 07.12.2026:** Fantasy-Dinos sind entfernt. Mythisch und Secret sind jetzt echte Dinos, die aus Legendär/Episch hochgestuft wurden (Designer-Entscheid). Jedes Portal hat jede Stufe von Gewöhnlich bis Secret.

| Portal | Gewöhnlich | Ungewöhnlich | Selten | Episch | Legendär | Mythisch | Secret | Summe |
|---|---|---|---|---|---|---|---|---|
| Trias | 5 | 4 | 2 | 1 | 1 | 1 | 1 | 15 |
| Jura | 10 | 8 | 6 | 2 | 2 | 2 | 1 | 31 |
| Kreide | 16 | 13 | 12 | 6 | 4 | 3 | 1 | 55 |
| Eiszeit | 4 | 4 | 5 | 4 | 3 | 2 | 1 | 23 |
| Gesamt | 35 | 29 | 25 | 13 | 10 | 8 | 4 | 124 |

- **Secret:** Shonisaurus (Trias), Brachiosaurus (Jura), Tyrannosaurus rex (Kreide), Megalodon (Eiszeit).
- **Mythisch:** Dimetrodon (Trias), Stegosaurus, Allosaurus (Jura), Spinosaurus, Giganotosaurus, Mosasaurus (Kreide), Titanoboa, Mammoth (Eiszeit).
- **Legendär:** Postosuchus (Trias), Torvosaurus, Liopleurodon (Jura), Argentinosaurus, Carcharodontosaurus, Dreadnoughtus, Quetzalcoatlus (Kreide).
- **Episch:** Herrerasaurus (Trias), Diplodocus, Dilophosaurus (Jura), Triceratops, Velociraptor, Ankylosaurus, Therizinosaurus, Pteranodon, Deinosuchus (Kreide).
- **Gewöhnlich:** kleine oder wenig bekannte Arten wie Eoraptor, Compsognathus, Mussaurus, Psittacosaurus, Microraptor, Dimorphodon und die meisten Hadrosaurier.

Hochgestuft wurden 15 Dinos (Skript-Umrechnung mit den Faktoren aus Abschnitt 2: Angriff/Verteidigung × Faktor-Verhältnis, HP × Faktor- und HP-Faktor-Verhältnis, Tempo +3 je Stufe, `power` = neue Grundstärke minus Effektkosten). Die Effekt-Parameter der Spezials (Dauer, Prozent) hat Agent 36 am 07.12.2026 auf die neue Stufe nachgerechnet (Abschnitt 13). Shonisaurus liegt mit 4110 HP über dem alten Secret-Bereich, das folgt aus der Koloss-Vorlage und ist im Kampfwert gleich stark wie die anderen Secret (Abschnitt 13).

Begründung: Die Ikonen jedes Zeitalters sind jetzt die seltensten Karten (T. rex, Brachiosaurus, Shonisaurus als Secret). Die Anzahl fällt ungefähr mit jeder Stufe, so wie die Zieh-Chancen. Ist eine Stufe in einem Portal leer, nimmt das Ziehen die nächst häufigere (DrawService).

### 4a. Eiszeit-Portal und Beelzebufo (07.12.2026, Designer-Auftrag)

Neues 4. Portal `Eiszeit` (Anzeige „Eiszeit-Portal“, Zeitalter „Känozoikum“) mit 23 Tieren, dazu Beelzebufo im Kreide-Portal. Es sind keine Dinosaurier (`isDinosaur = false`), sie werden aber wie Dinos behandelt: Karten, Ziehen, Kampf, Lexikon, Begleiter, Park, Leveln. Seltenheiten wie vom Designer vorgeschlagen.

| Id | Anzeige | Seltenheit | Rolle | HP | A | V | T | Spezial (Typ, power) | bodyPlan |
|---|---|---|---|---|---|---|---|---|---|
| Megalodon | Megalodon | Secret | Damage | 2760 | 215 | 159 | 107 | Riesenzahn-Biss (Bleed 7 s, 3,9) | MarineReptile |
| Titanoboa | Titanoboa | Mythisch | Balanced | 2790 | 167 | 158 | 113 | Würgegriff (Stun 1,5 s, 3,3) | Other |
| Mammoth | Wollmammut | Mythisch | Tank (Koloss) | 3410 | 151 | 168 | 99 | Stosszahn-Ramme (ArmorPierce 0,6, 3,5) | Mammal |
| Paraceratherium | Paraceratherium | Legendär | Tank (Koloss) | 3080 | 135 | 141 | 95 | Erdbebenschritt (Slow 35 %, 3,0) | Mammal |
| Sabertooth | Sabertooth | Legendär | Damage | 2090 | 171 | 140 | 102 | Säbelbiss (Bleed 6 s, 3,1) | Mammal |
| Basilosaurus | Basilosaurus | Legendär | Speed | 2410 | 143 | 123 | 136 | Königswelle (MultiHit 3, 3,4) | MarineReptile |
| Argentavis | Argentavis | Episch | Speed | 1980 | 134 | 107 | 138 | Kondorsturz (Strike, 3,1) | Bird |
| DireBear | Kurznasenbär | Episch | Damage | 1900 | 150 | 127 | 99 | Prankenschlag (Stun 1,3 s, 2,6) | Mammal |
| Megatherium | Riesenfaultier | Episch | Tank (Koloss) | 2870 | 119 | 130 | 86 | Faultierkralle (ArmorPierce 0,5, 2,8) | Mammal |
| Gigantopithecus | Gigantopithecus | Episch | Balanced | 1980 | 136 | 135 | 112 | Riesenkraft (Buff Angriff 29 %, 2,6) | Mammal |
| WoollyRhino | Wollnashorn | Selten | Tank (Panzer) | 1960 | 116 | 145 | 92 | Hornstoss (Stun 1,2 s, 2,3) | Mammal |
| Megaloceros | Riesenhirsch | Selten | Balanced | 1860 | 125 | 116 | 102 | Geweihstoss (ArmorPierce 0,45, 2,5) | Mammal |
| Direwolf | Schreckenswolf | Selten | Speed | 1820 | 117 | 106 | 133 | Rudelangriff (MultiHit 3, 2,8) | Mammal |
| Thylacoleo | Beutellöwe | Selten | Damage | 1580 | 144 | 113 | 96 | Knochenbrecher (Strike, 2,8) | Mammal |
| Andrewsarchus | Andrewsarchus | Selten | Balanced | 1780 | 126 | 117 | 107 | Kieferknacker (Weaken Verteidigung 25 %, 2,4) | Mammal |
| Beelzebufo (Kreide) | Riesenfrosch | Selten | Damage | 1730 | 137 | 110 | 95 | Teufelssprung (Strike, 2,8) | Other |
| Doedicurus | Riesengürteltier | Ungewöhnlich | Tank (Panzer) | 1740 | 104 | 124 | 91 | Stachelkeule (Stun 1,1 s, 2,0) | Mammal |
| Daeodon | Höllenschwein | Ungewöhnlich | Balanced | 1650 | 108 | 111 | 100 | Höllenbiss (ArmorPierce 0,4, 2,2) | Mammal |
| Megalania | Megalania | Ungewöhnlich | Damage | 1330 | 131 | 103 | 95 | Waranbiss (Bleed/Gift 4,5 s, 2,2) | Other |
| Chalicotherium | Chalicotherium | Ungewöhnlich | Tank (Koloss) | 2110 | 98 | 109 | 85 | Krallenwehr (Shield 38 %, 2,0) | Mammal |
| Dodo | Dodo | Gewöhnlich | Balanced | 1430 | 97 | 97 | 101 | Fruchtsnack (Heal 10 %, 1,6) | Bird |
| Castoroides | Riesenbiber | Gewöhnlich | Tank (Panzer) | 1630 | 89 | 117 | 84 | Biberburg (Shield 35 %, 1,7) | Mammal |
| Procoptodon | Riesenkänguru | Gewöhnlich | Speed | 1290 | 101 | 82 | 124 | Känguru-Tritt (Strike, 2,2) | Mammal |
| Kairuku | Riesenpinguin | Gewöhnlich | Speed | 1340 | 99 | 81 | 124 | Tauchjagd (MultiHit 2, 2,2) | Bird |

Wie gerechnet (Skript, gleiche Regeln wie für die 100 Dinos):
- Rollen-Vorlage (Abschnitt 3) × Seltenheitsfaktor A/V, Tempo +3 je Stufe, HP-Vorlage × Faktor × HP-Faktor (Abschnitt 2).
- Jedes Tier weicht fest (aus der Id abgeleitet) um bis zu ±5 % bei Angriff/Verteidigung und ±4 Tempo ab. Die HP gleichen den Kampfwert wieder auf die Vorlage aus (Modell: Kampfwert ∝ HP × A²/(A+D_ref) × (A_ref+D) × Tempo-Anteil 0,555). Das Modell trifft die 100 bestehenden Dinos auf ±3 % genau.
- `power` = Grundstärke der Seltenheit minus Effektkosten. Die Effekt-Parameter sind (anders als bei den 15 hochgestuften Dinos) für die richtige Stufe gerechnet (Abschnitt 2).
- Rollen nach dem Tier: Pflanzenfresser-Kolosse (Mammut, Paraceratherium, Riesenfaultier, Chalicotherium) sind Koloss-Tanks, gepanzerte bzw. gedrungene Tiere (Wollnashorn, Riesengürteltier, Riesenbiber) Panzer-Tanks, Raubtiere mit starkem Biss Damage, Jäger im Rudel, Schwimmer und Flieger Speed.
- Megalodon liegt mit Angriff 215 einen Punkt über dem alten Secret-Bereich (Streuung +5 %); im Kampfwert ist er gleich stark wie T. rex.

Fakten: auf Deutsch, vorsichtig formuliert, Zahlen nur wo gut belegt (z. B. Titanoboa ca. 13 m, Wollmammut bis vor ca. 4000 Jahren auf der Wrangelinsel, Riesenhirsch-Geweih bis 3,6 m, Kairuku ca. 1,3 m, Andrewsarchus-Schädel über 80 cm, La-Brea-Funde: über 2000 Sabertooth, über 3600 Schreckenswölfe). Wo Forscher uneins sind, steht „wohl“ oder „vielleicht“ (Argentavis-Spannweite 5–7 m, Beelzebufo frass vielleicht junge Dinos, Titanoboa frass wohl Fische).

Begründung der Seltenheiten: Die bekanntesten Tiere (Megalodon, Wollmammut, Säbelzahnkatze) sind am seltensten, kleine oder exotische (Dodo, Riesenbiber, Riesenkänguru, Riesenpinguin) gewöhnlich. Das Portal ist kleiner als Kreide und hat oben mehr Plätze (4 Episch, 3 Legendär, 2 Mythisch); jede Stufe ist besetzt, also fällt kein Zug auf eine andere Stufe zurück.

Zeitliche Einordnung: Das Portal heisst Eiszeit, das Zeitalter im Lexikon ist „Känozoikum“ (Erdneuzeit). Einige Tiere lebten lange vor der Eiszeit (Titanoboa vor ca. 60 Mio. Jahren, Basilosaurus, Andrewsarchus, Paraceratherium, Kairuku, Daeodon, Megalodon bis ca. 3,6 Mio. Jahre). Der Tag heisst trotzdem für alle `Eiszeit`, damit Team- und Arena-Regeln ein Portal = ein Zeitalter-Tag behalten.

## 5. bodyPlan-Gruppen (für die 10 Modell-Pakete)

| bodyPlan | Anzahl | IDs |
|---|---|---|
| BigTheropod | 15 | Allosaurus, Torvosaurus, TyrannosaurusRex, Spinosaurus, Giganotosaurus, Baryonyx, Suchomimus, Albertosaurus, Tarbosaurus, Acrocanthosaurus, Carcharodontosaurus, Yutyrannus, Daspletosaurus, Gorgosaurus, Mapusaurus |
| Raptor | 15 | Dilophosaurus, Ceratosaurus, Compsognathus, Megalosaurus, Monolophosaurus, Guanlong, Cryolophosaurus, Yangchuanosaurus, Sinraptor, Velociraptor, Carnotaurus, Deinonychus, Utahraptor, Troodon, Majungasaurus |
| Sauropod | 15 | Plateosaurus, Mussaurus, Melanorosaurus, Brachiosaurus, Diplodocus, Apatosaurus, Brontosaurus, Camarasaurus, Mamenchisaurus, Supersaurus, Barosaurus, Argentinosaurus, Dreadnoughtus, Saltasaurus, Amargasaurus |
| Ceratopsian | 7 | Triceratops, Styracosaurus, Pachyrhinosaurus, Protoceratops, Psittacosaurus, Torosaurus, Kosmoceratops |
| Armored | 8 | Stegosaurus, Kentrosaurus, Gigantspinosaurus, Scelidosaurus, Huayangosaurus, Ankylosaurus, Euoplocephalus, Nodosaurus |
| Ornithopod | 8 | Parasaurolophus, Pachycephalosaurus, Iguanodon, Edmontosaurus, Maiasaura, Corythosaurus, Ouranosaurus, Stygimoloch |
| Pterosaur | 7 | Eudimorphodon, Dimorphodon, Rhamphorhynchus, Pterodactylus, Pteranodon, Quetzalcoatlus, Tapejara |
| MarineReptile | 10 | Nothosaurus, Shonisaurus, Plesiosaurus, Liopleurodon, Ichthyosaurus, Mosasaurus, Elasmosaurus, Kronosaurus, Megalodon, Basilosaurus |
| Triassic | 9 | Coelophysis, Herrerasaurus, Eoraptor, Liliensternus, Staurikosaurus, Postosuchus, Desmatosuchus, Tanystropheus, Dimetrodon |
| Other | 11 | Archaeopteryx, Therizinosaurus, Gallimimus, Oviraptor, Microraptor, Deinocheirus, Sarcosuchus, Deinosuchus, Titanoboa, Megalania, Beelzebufo |
| Mammal (neu) | 16 | Mammoth, Paraceratherium, Sabertooth, DireBear, Megatherium, Gigantopithecus, WoollyRhino, Megaloceros, Direwolf, Thylacoleo, Andrewsarchus, Doedicurus, Daeodon, Chalicotherium, Castoroides, Procoptodon |
| Bird (neu) | 3 | Argentavis, Dodo, Kairuku |

Grenzfälle, auch im Kopf von `DinoStats.luau` erklärt:
- Die Liste hat rund 40 Theropoden. Damit keine Gruppe über 15 kommt:
  - Schwere Arten ab ca. 8–9 m gehören zu BigTheropod, die Spinosauriden eingeschlossen (Rex-Bauplan plus Segel bzw. Krokodilschnauze).
  - Schlanke oder mittelgrosse Jäger bis ca. 8 m gehören zu Raptor, zum Beispiel Carnotaurus, Ceratosaurus, Dilophosaurus und Megalosaurus.
  - Die frühen Trias-Theropoden gehören zum Trias-Paket.
- Die Prosauropoden Plateosaurus, Mussaurus und Melanorosaurus gehören zu Sauropod, weil sie dieselben Bauteile haben: langer Hals und kleiner Kopf.
- Psittacosaurus ist zweibeinig, wird aber als früher Ceratopsier mit Schnabel und Wangenhörnern geführt. Scelidosaurus gehört als früher Panzer-Dino zu Armored.
- Nothosaurus und Shonisaurus gehören zu MarineReptile, nicht zu Triassic, weil sie Flossen haben.
- Eiszeit (07.12.2026): `bodyPlan` ist ein freier Text (`Types.DinoStat`), deshalb gibt es zwei neue Gruppen. Mammal umfasst alle Land-Säugetiere (16, eine mehr als die sonstige Obergrenze 15; bei Bedarf teilbar in Rüssel-/Huftiere und Raubtiere). Bird umfasst Argentavis, Dodo und Kairuku. Megalodon (Hai) und Basilosaurus (Wal) gehören wegen des Flossen-Bauplans zu MarineReptile, obwohl sie keine Reptilien sind. Titanoboa, Megalania und Beelzebufo gehören als Sonderformen zu Other. Die Modelle (`ModelData`) haben eigene Baupläne; die Gruppe hier ist nur die Daten-Gruppe.
- Krokodile (Sarcosuchus, Deinosuchus) gehören wie vorgegeben zu Other. Postosuchus und Desmatosuchus sind ebenfalls Krokodil-Verwandte und könnten im Notfall Bauteile mit ihnen teilen.

## 6. Hybride

Regeln:
- **Seltenheit** = die des selteneren Elternteils, **seit fast-paced 07.12.2026 auch Mythisch und Secret** (Designer-Entscheid a, Abschnitt 15.5; bis dahin höchstens Legendär). Stand jetzt: 20 Secret, 8 Mythisch, 1 Legendär, 17 Episch, 2 Selten, 2 Gewöhnlich. Der folgende Satz ist der alte Stand: Stand der 50 Hybride (Agent 36, 07.12.2026): 17 haben den T. rex als Elternteil; 29 legendär, 17 episch, 2 selten, 2 gewöhnlich. Dreadnokylus ist seit der Hochstufung von Dreadnoughtus legendär (Abschnitt 13). Achtung: 28 der 50 brauchen einen Mythisch- oder Secret-Elternteil und sind dann schwächer als dieser (Abschnitt 13, Befund 2).
- **Basiswerte** = Durchschnitt der Eltern-Vorlagen, auf die Hybrid-Seltenheit hochgerechnet. Merkmale aus dem Prompt wie „sehr schnell“, „aber langsam“ oder „wenig HP“ formen die Werte (`shape`).
- **Kampfwert-Ziel (fast-paced 07.12.2026, gilt jetzt):** Vorlage wie unten, dann HP, Angriff und Verteidigung × `Balance.HybridStatFactor` = 1,165 (Tempo bleibt). Ein Hybrid ist auf gleichem Level ×1,56 bis ×1,85 so stark wie sein stärkerer Elternteil (Median ×1,71, `audit.py`, Abschnitt 15.5). Die Punkte darunter sind der alte Stand (Vorlage):
  - Hybride mit `StatBonus`-Passiv haben den Bonus eingerechnet und landen bei 1,10 × eines normalen Dinos gleicher Seltenheit.
  - Hybride mit Mechanik-Passiv landen bei 1,05 × (ohne das Passiv).
  - Die nächste Seltenheitsstufe liegt bei ca. 1,12–1,19 ×. Ein Hybrid ist also besser als seine Eltern, schlägt aber nicht die nächste Stufe. Damit ist er nicht übermächtig.
- **„In seinem Bereich stärker als beide Eltern“:**
  - Mechanik-Passive (Erstschlag, Rückschaden, Ausweichen usw.) haben die Eltern nicht.
  - Bei `StatBonus` wurde geprüft, dass jeder erhöhte Wert inklusive Bonus über dem höheren Elternwert liegt.
  - Einzige Ausnahme ist Eoraptorex („alle Werte leicht erhöht“): +8 % auf alle eigenen Werte, Kampfwert 1,10 über dem T. rex. Angriff und Verteidigung bleiben aber knapp unter dem T. rex, denn alle vier Werte über beiden Eltern wären übermächtig.
- **„Im Spiel“-Aussagen**, geprüft gegen alle 211 Einträge, Passiv eingerechnet (Stand der 100 Hybride; Argentibrachio und Gigaspinus gehören nicht zu den 50 ausgewählten, Ankylotops und Ichthyoraptor gelten weiter):
  - Argentibrachio hat die meisten HP (4137 effektiv).
  - Gigaspinus hat den höchsten Angriff (222 effektiv).
  - Ankylotops hat die höchste Verteidigung (215 effektiv).
  - Ichthyoraptor ist der schnellste Wasser-Dino (Tempo 177 effektiv).
- **Passive** sind maschinenlesbar: `passive.id` = `passive.type` = Schlüssel in `SpecialTypes.luau`, mit Parametern. Häufigste Typen: StatBonus (21), Reflect (10), MultiHit (6), Stun (5). Insgesamt werden 27 Passiv-Typen genutzt.
- **Tags** für Team- und Arena-Regeln:
  - Lebensraum: `Land`, `Wasser`, `Luft`. Zeitalter: `Trias`, `Jura`, `Kreide`, `Eiszeit` (neu, für alle Tiere des Eiszeit-Portals; Beelzebufo hat `Kreide`).
  - `Fleischfresser` bei Ernährung Fleisch oder Fisch. `Riese` bei sehr grossen Arten.
  - Hybride erben die Tags beider Eltern. Mischt ein Hybrid Fleisch- und Pflanzenfresser, ist er `Allesfresser`.

## 7. Fantasy-Dinos (entfernt)

Die 11 Fantasy-Dinos mit Namenszusatz (Lava-Dimetrodon, Geister-Herrerasaurus, Morgenrot-Eoraptor, Kristall-Stegosaurus, Frost-Cryolophosaurus, Gewitter-Brachiosaurus, Zeitriss-Allosaurus, Meteor-Rex, Sturm-Quetzalcoatlus, Tiefsee-Mosasaurus, Polarlicht-Spinosaurus) sind am 07.12.2026 auf Wunsch des Designers entfernt worden. Seit der Fehler-Runde C sind auch die Reste im Code entfernt (`Data/FantasyDinos.luau`, Typ `FantasyDino`, `Data.getFantasyPool`, `Portals.fantasyDinoIds`; `docs/ABGLEICH.md` V4). Spätere Event-Dinos sind normale Einträge in `DinoStats` mit Zeitraum in `Config/Limited.luau`. Mythisch und Secret siehe Abschnitt 4.

## 8. Level-Skalierung bis 999

Empfohlene Formel (in `Balance.statsAtLevel`):

```
Wert(Level) = Basiswert × (1 + 0,005 × (Level − 1))     für HP, Angriff, Verteidigung
Tempo(Level) = Basis-Tempo                               (skaliert nicht)
```

**Geändert am 07.12.2026 (Fehler-Runde):** `Balance.Level.perLevel` 0,02 → 0,005 (Befund 6 in 13.2). Bei 0,02 wirkte das Level bis ×20,96, die Seltenheit nur bis ×2,18; ein neuer Legendär brauchte beim Normalspieler Level 193, bis er mithielt (jetzt Level 132, Abschnitt 14).

| Level | 1 | 10 | 50 | 100 | 250 | 500 | 999 |
|---|---|---|---|---|---|---|---|
| Faktor (0,005, aktuell) | 1,00 | 1,045 | 1,245 | 1,495 | 2,245 | 3,495 | 5,99 |
| Faktor (0,02, bis 07.12.2026) | 1,00 | 1,18 | 1,98 | 2,98 | 5,98 | 10,98 | 20,96 |

Begründung:
- **Linear und leicht verständlich:** Jedes Level bringt +0,5 % des Startwerts (bis 07.12.2026: +2 %). Die XP-Kurve von Agent 19 sorgt dafür, dass hohe Level teuer werden. Die Werte selbst müssen dafür nicht abflachen.
- **Die Kampfdauer bleibt gleich:** Angriff, Verteidigung und HP wachsen gleich, und die Schadensformel A²/(A+D) ist skalenfrei. Zwei Teams auf Level 500 kämpfen also genauso lange wie zwei auf Level 1.
- **Das Tempo skaliert nicht.** Sonst würde der Angriffstakt bei hohen Leveln unter die Untergrenze von 0,8 s fallen, und die Kreise wären nicht mehr lesbar.
- **Seltenheit gegen Level** (Duell-Gleichwert, `Balance.RarityStrength`): Ein Dino der jeweiligen Seltenheit auf Level 1 ist im Duell etwa so stark wie ein Gewöhnlich-Dino auf diesem Level:

  | Seltenheit | Ungewöhnlich | Selten | Episch | Legendär | Mythisch | Secret |
  |---|---|---|---|---|---|---|
  | entspricht Gewöhnlich Level (0,005, aktuell) | 31 | 65 | 96 | 137 | 189 | 238 |
  | entspricht Gewöhnlich Level (0,02, bis 07.12.2026) | 9 | 17 | 25 | 35 | 48 | 60 |

  Leveln lohnt sich also, und Seltenheit bleibt auf gleichem Level spürbar.
- **Stärkewert für das Matchmaking (Vorschlag, `Balance.strengthValue`):** 100 × Seltenheits-Gleichwert (1,00 / 1,15 / 1,32 / 1,47 / 1,68 / 1,94 / 2,18) × Level-Faktor × (1 + Variantenbonus) × Hybrid-Faktor (bis 07.12.2026 fest 1,04; seit fast-paced pro Hybrid `Balance.hybridStrengthFactor(id)` = (Kampfwert / Median der Seltenheit)^(1/3), 1,170 bis 1,226, Ersatz 1,2). Die Team-Stärke ist die Summe der 3 Dinos. Der Wert ist proportional zur echten Kampfstärke, 500 gegen 501 bedeutet also wirklich nur 0,2 % Unterschied.
- **Hinweis zur Config:** `Config/Matchmaking.luau` rechnet additiv (Level × 1 + Seltenheitspunkte 10 … 1500). Das passt nicht zu den multiplikativen Werten. Beispiele:
  - Ein Gewöhnlich-Dino auf Level 290 bekommt dort denselben Stärkewert wie ein Legendär-Dino auf Level 1. Im Duell ist er aber etwa viermal so stark (Level-Faktor 6,78 gegen Gleichwert 1,68).
  - Auf hohen Leveln spielt die Seltenheit dort kaum noch eine Rolle.

  Empfehlung an Agent 24: den multiplikativen Vorschlag nutzen oder die Config-Formel darauf umstellen.

## 9. Kampfdauer und Können

Simulation mit Erwartungswerten: 2000 zufällige 3-gegen-3-Kämpfe pro Seltenheit, gleiche Seltenheit und gleiches Level, Kombo-Faktor 0,7, die Hälfte der Blocks gelingt, Super anteilig.

| Seltenheit | Median | 10 %–90 % | Minimum–Maximum |
|---|---|---|---|
| Gewöhnlich | 84 s | 70–102 s | 59–136 s |
| Ungewöhnlich | 80 s | 71–91 s | 62–123 s |
| Selten | 84 s | 72–101 s | 61–143 s |
| Episch | 79 s | 65–95 s | 59–122 s |
| Legendär | 79 s | 67–95 s | 53–124 s |

Fast alle Kämpfe liegen also im Ziel von 1–2 Minuten (`Config.Battle.targetDurationSeconds`). Nur Teams aus drei Tanks gegen drei Tanks dauern etwas über 2 Minuten.

**Können gegen Stärke:** Ein guter Spieler hat einen Kombo-Faktor von 0,95 und blockt jeden Spezial. Ein durchschnittlicher Spieler hat einen Kombo-Faktor von 0,7 und blockt 30 %. Der gute Spieler gewinnt im Modell sicher, auch wenn der Gegner bis zu etwa 10 % stärkere Werte hat. Ab etwa 15 % gewinnt er kaum noch.

Grund: Spezial und Super machen rund die Hälfte des Schadens aus, und Kombo und Blocken wirken direkt darauf. Zufall (Krits, zufällige Kreis-Muster) macht knappe Duelle wie 500 gegen 501 offen. Das entspricht dem Prompt: Ein besserer Spieler schlägt einen leicht stärkeren Gegner.

## 10. Gesetzte offene Werte

| Wert | Standard | Wo |
|---|---|---|
| Referenz-HP Gewöhnlich (ausgewogen) | 1350 | `Balance.ReferenceHp` |
| Seltenheitsfaktor A/V | 1,00 / 1,10 / 1,21 / 1,33 / 1,46 / 1,61 / 1,77 | `Balance.StatMultiplier` |
| HP-Zusatzfaktor | 1,000 bis 1,371 | `Balance.HpRarityFactor` |
| Tempo pro Seltenheitsstufe | +3 | `Balance.SpeedPerRarityStep` |
| Spezial-Grundstärke | 2,2 bis 4,2 | `Balance.Special.basePower` |
| Spezial-Effekt-Kosten | 0 bis 0,6 power | `Balance.Special.typeCost` |
| Angriffstakt-Grenzen | 0,8–3,0 s (Grundtakt 1,8 s aus der Config) | `Balance.Battle` |
| Krit | 5 % Grundchance, ×1,5 | `Balance.Battle` |
| Betäubungs-Immunität | 3 s | `Balance.Battle.stunImmunitySec` |
| Arena-Typen | Land, Wasser, Luft (ein Typ pro Kampf) | `Balance.Battle.arenaTypes` |
| Level-Skalierung | +0,5 % pro Level (bis 07.12.2026: +2 %), Tempo fest | `Balance.Level` |
| Varianten-Bonus auf Werte | Gold 2 % … Rainbow 12 % (oder 0, wenn rein optisch) | `Balance.VariantStatBonus` |
| Hybrid-Kampfwert | Vorlage 1,05 (Mechanik) / 1,10 (StatBonus), darauf HP/A/V × 1,165 (fast-paced 07.12.2026) | `Balance.HybridRatingTarget`, `Balance.HybridStatFactor` |
| Hybrid-Stärkewert | pro Hybrid (Kampfwert / Median)^(1/3) = 1,170–1,226; Ersatz ×1,2 (bis 07.12.2026 fest ×1,04) | `Balance.hybridStrengthFactor`, `Balance.HybridStrengthFactor` |
| Seltenheits-Gleichwert (Stärkewert) | 1,00 / 1,15 / 1,32 / 1,47 / 1,68 / 1,94 / 2,18 | `Balance.RarityStrength` |
| Anzahl Fantasy-Dinos | 0 (entfernt 07.12.2026); Mythisch 6, Secret 3 echte Dinos | `DinoStats.luau` |

## 11. Hinweise für andere Agenten

- **Agent 1 (Config):** Mythisch/Secret kommen aus `dinoIds` über die Seltenheit in `DinoStats` (`fantasyDinoIds` seit Fehler-Runde C entfernt). Hybrid-Seltenheiten stehen hier und nicht in der Config.
- **Agent 15 (Ziehen):** Alle Stufen kommen aus `DinoStats` (Mythisch/Secret sind echte Dinos).
- **Agent 16 (Kampf):** Der Katalog `SpecialTypes.luau` ist die vollständige Liste der Effekte. Jeder `special.type` und jeder `passive.id` ist dort enthalten, auch ihre Parameter. `ArenaBonus` und `Regen` mit `arenas` brauchen einen Arena-Typ pro Kampf (offener Wert: Land, Wasser oder Luft, zufällig).
- **Agent 24 (Matchmaking):** Vorschlag `Balance.strengthValue`. Die additive Config-Formel passt nicht zu den Kampfwerten (siehe Abschnitt 8).
- **Modell-Pakete:** Die Gruppen stehen in Abschnitt 5. Fantasy-Modelle gibt es derzeit keine; Grösse pro Dino über `Config/ModelSizes.luau`.

## 12. Unsicherheiten

- **Die Kampfmodell-Annahmen** (Schadensformel A²/(A+D), Kombo-Faktor im Mittel 0,7, Super anteilig) sind Empfehlungen. Takt, Ladezeiten, Kreise und Block stammen aus der Config von Agent 1. Weicht Agent 16 stark ab, etwa mit einer anderen Schadensformel, stimmen Kampfdauer und Rollen-Gleichgewicht nicht mehr genau. Die Daten bleiben trotzdem in sich konsistent.
- **Die Fakten** wurden bewusst allgemein und vorsichtig formuliert, ohne erfundene Zahlen. Zahlen stehen nur dort, wo sie gut belegt sind (z. B. Megalosaurus 1824, Brontosaurus 2015, Kosmoceratops 15 Hörner, Elasmosaurus über 70 Halswirbel). Wo die Forschung uneins ist, steht das im Text (z. B. Pachycephalosaurus-Kopfstösse, Amargasaurus-Segel, Stygimoloch als Jungtier von Pachycephalosaurus). Dimetrodon steht im Trias-Portal, deshalb erklärt sein Fakt ausdrücklich, dass er kein Dinosaurier war und lange vor den ersten Dinos lebte.
- **Ernährung:** Bei Tapejara, Troodon und Gallimimus ist die Ernährung umstritten. Gewählt wurde die übliche Einordnung (Allesfresser, Fleisch, Allesfresser).
- **Viele legendäre Hybride:** Das ist eine Folge der Hybrid-Liste im Prompt, weil der T. rex sehr oft Elternteil ist. Das Labor wird dadurch zum Weg zu legendären Karten, sobald man einen T. rex hat. Falls das zu stark wirkt, könnte man die Fusionskosten nach Seltenheit staffeln (offen, Agent 18). **Umgesetzt fast-paced 07.12.2026:** Kosten nach Seltenheit des selteneren Elternteils (Abschnitt 15).
- **Varianten-Bonus:** Ob Varianten die Werte verändern, ist im Prompt nicht eindeutig. Der Stärkewert nennt die Variante, das Aussehen ändert sich aber „nur Farbe und Material“. Der Vorschlag ist klein und lässt sich auf 0 setzen.

## 13. Balancing-Review Welle 4 (Agent 36, 07.12.2026)

Grundlage: Werte direkt aus den Luau-Dateien gelesen (`tools/sim/luau_values.py`), Prüfung der Kampfwerte mit
`python -I tools/sim/audit.py`, Fortschritt mit `python -I tools/sim/progression.py` (Ergebnis in Abschnitt 14).
Nichts in Studio getestet. Die Zieh-Chancen bis 1 zu 3 Mrd. sind Designer-Vorgabe und wurden nicht verändert.

### 13.1 Geänderte Werte

| Datei | Wert | vorher | neu | Grund |
|---|---|---|---|---|
| `Data/DinoStats.luau` | Shonisaurus Stun-Dauer | 1,4 s | 1,6 s | Secret-Stufe (1,0 + 0,1 × 6); bisher Wert der alten Stufe |
| `Data/DinoStats.luau` | Brachiosaurus Stun-Dauer | 1,4 s | 1,6 s | wie oben |
| `Data/DinoStats.luau` | Tyrannosaurus rex ArmorPierce | 0,55 | 0,65 | Secret (0,35 + 0,05 × 6) |
| `Data/DinoStats.luau` | Dimetrodon Buff Angriff | 0,29 | 0,35 | Mythisch (0,20 + 0,03 × 5) |
| `Data/DinoStats.luau` | Stegosaurus Blutung | 6 s | 6,5 s | Mythisch (4 + 0,5 × 5) |
| `Data/DinoStats.luau` | Allosaurus ArmorPierce | 0,55 | 0,60 | Mythisch |
| `Data/DinoStats.luau` | Liopleurodon ArmorPierce | 0,50 | 0,55 | Legendär (0,35 + 0,05 × 4) |
| `Data/DinoStats.luau` | Carcharodontosaurus Blutung | 5,5 s | 6 s | Legendär (4 + 0,5 × 4) |
| `Data/DinoStats.luau` | Dreadnoughtus Buff Verteidigung | 0,29 | 0,32 | Legendär (0,20 + 0,03 × 4) |
| `Data/DinoStats.luau` | Herrerasaurus Blutung | 5 s | 5,5 s | Episch (4 + 0,5 × 3) |
| `Data/HybridStats.luau` | Dreadnokylus | Episch, HP 2400, A 111, V 142, T 93, power 2,7, Shield 0,44 | Legendär, HP 2790, A 122, V 156, T 96, power 3,0, Shield 0,47 | Regel „Seltenheit des selteneren Elternteils“: Dreadnoughtus ist seit 07.12.2026 Legendär. Vorher war der Hybrid schwächer als Dreadnoughtus (auch mit +20 % HP unter dessen HP); jetzt liegt er wie die anderen StatBonus-Hybride über beiden Eltern. Umrechnung wie bei den hochgestuften Dinos |

Die übrigen 5 der 15 hochgestuften Dinos haben keine stufenabhängigen Parameter (Giganotosaurus, Mosasaurus, Postosuchus, Torvosaurus: Strike; Spinosaurus: MultiHit mit 2 Treffern, die Trefferzahl skaliert nicht). `power` stimmte bei allen 15 schon. `audit.py` prüft jetzt alle 124 Dinos und 50 Hybride auf power und Parameter: keine Abweichung mehr.

Geprüft und **nicht** geändert:
- **Shonisaurus 4110 HP:** Koloss-Vorlage × Secret ergibt 1722 × 1,77 × 1,371 ≈ 4180 HP. Wenig Angriff (161), viel HP. Kampfwert +0,2 % zum Secret-Median, also gleich stark wie T. rex (−0,2 %), Brachiosaurus (+0,8 %) und Megalodon (−0,4 %).
- **Megalodon Angriff 215:** Damage-Vorlage 116 × 1,77 × 1,05 (Streuung). Im Kampfwert gleich stark wie T. rex. Kein Ausreisser.
- **Rollen-Streuung:** Im Modell von `audit.py` liegen Speed-Dinos bis +8 %, Tanks bis −8 % vom Median ihrer Seltenheit (das Modell von Agent 2 sagt ±3 %; der Unterschied kommt von der Gewichtung des Tempos). Erst nach einem Kampftest in Studio anpassen.

### 13.2 Befunde nach Schwere

**Hoch**

1. **Fossilien-Wirtschaft kippt durch Verkaufen.** 99 % der Fossilien kommen aus dem Verkauf, nicht aus Siegen (Normal-Spieler Tag 30: rund 4'400 pro Tag aus Verkauf, 24 aus Siegen). Ab Glück ca. 200 ist Selten am Deckel (25 %) und jede vierte Karte bringt 10 Fossilien. Kontostand ohne Ausgaben: Normal 115'000 nach 30 Tagen, Hardcore 1,2 Mio. nach 90 Tagen. Folgen: „pro Sieg sehr wenig“ (Prompt) ist wirkungslos; Fusion (250) kostet 3–4 Minuten Ziehen; die Robux-Pakete sind fast nichts wert (Fossilien-Päckchen 1'500 für 49 Robux = etwa 20 Minuten Ziehen eines Normal-Spielers). Ursache in `Economy.sellPrice` (Gewöhnlich 1, Ungewöhnlich 3, Selten 10) und in `Economy.getSellPrice` (mindestens 1 Fossil pro Karte, darum lässt sich Verkaufen nicht per Wert auf 0 setzen). **Vorschlag an den Designer (Entscheid 3/4):** Gewöhnlich bis Selten ohne Fossilien „freigeben“ (Mindestpreis 0 statt 1 in `Economy.getSellPrice`), Episch und seltener behalten kleine Preise. Dann kommen die Fossilien wieder vor allem aus Siegen, Saison-Pass und Robux. Erst danach Pack-Preise und Fusionskosten festlegen. **Umgesetzt 07.12.2026 (13.4):** Mindestpreis 0, Gewöhnlich bis Selten 0. Rest siehe 13.4: Episch-Doppelte bringen jetzt 97 % der Fossilien.
2. **28 von 50 Hybriden sind praktisch unerreichbar und wären ein Verlust.** Sie brauchen einen Mythisch- oder Secret-Elternteil (T. rex allein in 17). Ein Normal-Spieler hat im Median nach 1,1 Jahren den ersten Mythisch und nach 14 Jahren den ersten Secret. Weil Hybride höchstens Legendär sind, ist der Hybrid zudem schwächer als dieser Elternteil (Duell-Kampfwert 0,47–0,53 gegen Secret-Eltern, 0,66–0,70 gegen Mythisch-Eltern, `audit.py`). Niemand fusioniert einen Secret T. rex zu einem schwächeren Rexatops. Erreichbar sind 22 Hybride, ein Normal-Spieler hat alle 22 nach etwa 30 Tagen. **Vorschlag an den Designer:** (a) Hybrid-Seltenheit = seltenerer Elternteil auch bei Mythisch/Secret (Werte hochrechnen wie bei Dreadnokylus); oder (b) bei diesen 28 den Mythisch-/Secret-Elternteil durch einen verwandten, häufigeren Dino ersetzen (z. B. T. rex durch Tarbosaurus oder Daspletosaurus); oder (c) bewusst als Secret-Projekte stehen lassen, dann aber mit Werten über dem Elternteil. **Gelöst fast-paced 07.12.2026 (Abschnitt 15.5):** Variante (a), dazu ×1,165 auf HP/A/V; jeder Hybrid ist ×1,56–1,85 so stark wie sein stärkerer Elternteil, und Mythisch/Secret fallen jetzt nach Stunden statt Jahren.
3. **Lexikon-100 % ist unmöglich.** Das Lexikon zählt 174 Einträge × 7 Varianten = 1218 Plätze. Hybride entstehen immer ohne Variante (`Lab.result.variant = "None"`, Designregel). 300 Plätze bleiben für immer leer, erreichbar sind höchstens 918 (75 %). Ursache in der Server-Logik (`LexiconService/Catalog.luau`, `closeCategory` zählt jede Kategorie × Variantenzahl). Nicht geändert (nicht mein Bereich): Hybride sollten nur einen Platz haben. **Umgesetzt 07.12.2026 (13.4):** Hybride 1 Platz, 918 Plätze, 100 % erreichbar.
4. **Begleiter-Deckel 10 macht die Slot-Gamepässe wertlos.** Der Deckel ist bei allen Spielertypen ab Tag 1 erreicht (2 seltene Begleiter genügen). Ohne Deckel hätten die 3 Gratis-Begleiter am Tag 30 schon 57–131 Glück. Die Gamepässe für 5/10/20 Slots (99–499 Robux) bringen dann kein zusätzliches Glück. Das ist gegenüber zahlenden Spielern nicht fair. **Empfehlung (Designer-Entscheid 2): Deckel 1'000.** Wirkung im Modell: erster Legendär Tag 8 statt Tag 10, Glück Tag 90 +11 % (Abschnitt 14, Sensitivität). Wert nicht geändert, nur der veraltete Kommentar in `Companions.luau`. **Umgesetzt 07.12.2026 (13.4):** Deckel 1'000.
5. **Packs sind fast wertlos.** Ein Kleines Pack (600) bringt so viele Legendär-Chancen wie 14 Sekunden Gratis-Ziehen, ein Mega-Pack (10'000) wie 2 Minuten. Grund: Der Glücksfaktor (×1,5 / ×2,5 / ×4) wirkt über den Exponenten nur ×1,34 / ×1,94 / ×2,71 pro Karte, und das Pack hat 3–10 Karten gegen 1'050 Gratis-Karten pro Stunde. Wegen der Deckel pro Karte (Legendär 2 %) kann ein Pack gegen viel Gratis-Ziehen auch mit grossen Faktoren nicht gewinnen. **Vorschlag an den Designer (Entscheid 4):** Packs auf Mythisch/Secret ausrichten (Faktor ×100 bis ×1'000; ein Mega-Pack mit ×1'000 entspricht bei Glück 1'000 rund 2,4 Stunden Ziehen für Mythisch) und die Preise erst nach Befund 1 festlegen. **Umgesetzt 07.12.2026 (13.4):** Glück ×100 / ×400 / ×1'000. Preise offen. **fast-paced 07.12.2026:** Preise 250 / 1'200 / 5'000; mit den neuen Chancen liegen Pack-Karten meist an den Deckeln (Abschnitt 15.4).

**Mittel**

6. **Neue seltene Dinos fühlen sich schwach an.** Das Level wirkt bis ×20,96, die Seltenheit nur bis ×2,18 (Legendär Level 1 = Gewöhnlich Level 35). Ein Normal-Spieler hat am Tag 30 ein Team auf Level 358. Sein erster Legendär braucht Level 193 (ca. 205 Kämpfe, gut 8 Tage), bis er mithält. Das Matchmaking nach Stärkewert verhindert, dass er dadurch Siege verliert. Der Moment „ich habe einen Legendär gezogen“ verpufft trotzdem im Kampf. Vorschlag: `Balance.Level.perLevel` von 0,02 auf etwa 0,005 (Level 999 = ×6, Legendär Level 1 = Gewöhnlich Level 137). Das ist eine grundlegende Entscheidung, deshalb nicht geändert. **Umgesetzt 07.12.2026 (13.4):** `perLevel` 0,005.
7. **Saison-Pass für Gelegenheitsspieler nicht schaffbar.** Mit 30 Min./Tag erreicht man Stufe 38 von 50. Wer Premium kauft, verpasst Stufe 40–50 (2 Grosse Packs, 5 Tränke, Mega-Pack). Normal ist am Tag 23 von 56 fertig, Hardcore am Tag 8. Vorschlag: `SeasonPass.xpPerTier.growth` 10 → 4 (9'900 Pass-XP, Gelegenheit fertig um Tag 51) oder die Premium-Höhepunkte vor Stufe 38 legen. **Umgesetzt 07.12.2026 (13.4):** growth 4, Gelegenheit fertig am Tag 51.
8. **Boss-Raid schlägt 1v1 bei allen Belohnungen ausser der Serie.** Raid: 10 Fossilien, 150 XP, 100 Pass-XP pro Sieg, zählt für Glück. 1v1: 2 / 120 / 50. Die Serie bringt bei 50 % Siegquote im Mittel nur ×1,035 Glück. Liegt die Raid-Siegquote bei 50 % oder höher, lohnt sich PvP kaum noch. Vorschlag nach dem ersten Studio-Test: Raid-Pass-XP 100 → 60, XP 150 → 120. **Umgesetzt 07.12.2026 (13.4):** Pass-XP 60, XP 120.
9. **Inventar 50 Plätze.** Beim Dauerziehen ist es alle 1,8 Minuten voll. 124 Arten und 50 Hybride passen nie gleichzeitig hinein, auch mit Gamepass nicht (150). Für den Park (Stolz der Sammlung) fehlt Platz. Vorschlag: `Draw.inventory.startSlots` 100, Gamepass +150. **Umgesetzt 07.12.2026 (13.4):** 100 Plätze, Gamepass +150.

**Niedrig / passt**

10. **Glück-Wirtschaft:** Der Deckel von 5'000 erspieltem Glück ist ein echtes Langzeitziel (Hardcore Tag 139, Normal 1,1 Jahre, Gelegenheit 4,6 Jahre). Der 2×-Glück-Pass verkürzt die Zeit bis Legendär um etwa ein Viertel und bis Mythisch um etwa ein Drittel. Er wirkt nur auf die Seltenheit, nie auf Varianten. Kein Pay-to-win-Ausreisser.
11. **Level-Kurve:** Normal Level 100 am Tag 3, Level 500 am Tag 62, Level 999 am Tag 282; Hardcore Level 999 am Tag 94; Gelegenheit rund 3 Jahre. Das passt zu „Langzeitziel für sehr aktive Spieler“.
12. **Varianten:** Den ersten Rainbow hat ein Normal-Spieler im Median am Tag 17, ein Gelegenheitsspieler am Tag 67. Die Varianten-Plätze im Lexikon füllen sich langsam (Normal nach 90 Tagen 457 von 868). Gut als Langzeitjagd.
13. **Mythisch / Secret:** Ohne Käufe hat ein Normal-Spieler den ersten Mythisch im Median nach 1,1 Jahren (45 % nach einem Jahr), den ersten Secret nach 14 Jahren (2,7 % nach einem Jahr). Ein Hardcore-Spieler braucht 132 Tage bzw. 4,7 Jahre. Das entspricht der Designer-Vorgabe „Server-Ereignis“. Die Folgen stehen in Befund 2 (Hybride) und in Abschnitt 13.3 (Langeweile).

### 13.3 Droht nach 2–3 Monaten Langeweile? (für ein mögliches Rebirth-System)

Ja, beim Normal- und Hardcore-Spieler ist die Gefahr gross:
- **Normal (2 h/Tag):** Nach etwa 30 Tagen sind alle Gewöhnlich- bis Episch-Arten und alle 22 erreichbaren Hybride gesammelt, und der Saison-Pass ist fertig (Tag 23). Nach 90 Tagen fehlen nur noch die letzten Legendär-Arten und die 12 Mythisch-/Secret-Arten. Fossilien gibt es im Überfluss und kaum etwas Sinnvolles zu kaufen (Befunde 1 und 5). Die Team-Dinos sind auf Level 600 und brauchen noch 6 Monate bis 999. Glück wächst linear, die Mythisch-Chance steigt jeden Tag nur wenig, ohne sichtbare Etappen.
- **Hardcore (6 h/Tag):** Dasselbe schon nach 2–4 Wochen. Glücks-Deckel am Tag 139, Team auf 999 am Tag 94.
- **Gelegenheit (30 Min./Tag):** Fortschritt bleibt etwa 3–4 Monate sichtbar (erster Legendär Tag 38, Lexikon langsam), danach dasselbe Bild.

Wo ein Rebirth ansetzen könnte (nicht gebaut):
1. **Pro Dino über das Fossilisieren:** Den Schalter gibt es schon (`Leveling.fossilize.resetsLevel`). Mit `true` setzt Fossilisieren den Dino auf Level 1 zurück und gibt +10 % dauerhaft. Für mehrfaches Fossilisieren mit wachsendem Bonus bräuchte `LevelingService` einen Zähler pro Dino.
2. **Konto-Rebirth über das Glück:** Auslöser, wenn der Deckel von 5'000 Glücks-Siegen erreicht ist oder das Team Level 999 hat. Zurückgesetzt werden `profile.battle.luckWins` (und auf Wunsch die Team-Level). Dafür gibt es einen dauerhaften Glücksfaktor. Er passt als weiterer Multiplikator in `Luck.compute`, neben Gamepass, Trank und Event, und erscheint in der Aufschlüsselung (`DrawService.getLuckBreakdown`).
3. **Fossilien als Rebirth-Preis:** Das bindet den Überschuss aus Befund 1.
4. **Bestenliste „Rebirths“** und eine Trophäe pro Stufe (`Data.grantTrophy` gibt es schon).

### 13.4 Fehler-Runde Teil A (07.12.2026)

Umgesetzt nach Auftrag (Befunde 1 und 3 bis 9 aus 13.2, dazu Sicherheit S1, S2, S4, S6). Simulation neu gerechnet
(`python -I tools/sim/progression.py --write-doc`, Abschnitt 14). Nichts in Studio getestet.

| Datei | Wert | vorher | neu | Grund |
|---|---|---|---|---|
| `Data/Balance.luau` | `Level.perLevel` | 0,02 | 0,005 | Befund 6: Level 999 = ×5,99 statt ×20,96; Legendär Level 1 = Gewöhnlich Level 137 statt 35 |
| `Config/Economy.luau` | `sellPrice` Gewöhnlich / Ungewöhnlich / Selten | 1 / 3 / 10 | 0 / 0 / 0 | Befund 1: Verkaufen nur noch "freigeben" (Platz frei, keine Fossilien) |
| `Config/Economy.luau` | `getSellPrice` Mindestpreis | 1 | 0 | Befund 1: sonst lässt sich der Erlös nicht abschalten |
| `Config/Economy.luau` | Pack-Glück Klein / Gross / Mega | ×1,5 / ×2,5 / ×4 | ×100 / ×400 / ×1'000 | Befund 5: Packs zielen auf Mythisch/Secret; der Wert pro Fossil steigt mit der Pack-Grösse (Mythisch-Wert pro 1'000 Fossilien bei Normal Tag 30: 10 / 13 / 13 Min.) |
| `Config/SeasonPass.luau` | `xpPerTier.growth` | 10 | 4 | Befund 7: 9'900 statt 17'250 Pass-XP, Gelegenheit schafft Stufe 50 (Tag 51) |
| `Config/Battle.luau` | `bossRaid.rewards.seasonPassXp` / `xpPerDino` | 100 / 150 | 60 / 120 | Befund 8: Raid nicht mehr klar besser als 1v1 |
| `Config/Companions.luau` | `maxLuckBonus` | 10 | 1'000 | Befund 4: Slot-Gamepässe bringen wieder Glück |
| `Config/Draw.luau` | `inventory.startSlots` / `gamepassExtraSlots` | 50 / 100 | 100 / 150 | Befund 9: Sammlung (174) passt mit Gamepass (250) hinein |
| `LexiconService/Catalog.luau` | Plätze pro Hybrid | 7 | 1 | Befund 3: 918 statt 1218 Plätze, 100 % erreichbar |
| `Config/Battle.luau` | `forfeitGivesFullReward` | true | false | Sicherheit S2: Sieg durch Aufgabe nur mit `forfeitReward` (20 s UND Schaden) belohnt |
| `Config/Battle.luau` | `forfeitReward`, `afk`, `dailyLimits` | – | 20 s / 1 Schaden; AFK < 1 Eingabe ab 20 s; 5 pro Gegner, 80 Bot, 30 Raid pro Tag | Sicherheit S2/S4 (neu) |
| `Config/Battle.luau` | `friendInvite.repeatBlockSeconds` | Konstante 30 im Dienst | 30 in der Config | Sicherheit S6 |
| `Config/Monetization.luau` | `ownershipCheck.purchaseVerifyDelays` | – | 3, 15, 60, 180 s | Sicherheit S1 (neu) |
| Client-UI (`DrawUIController/Settings`, `BattleUIController/Settings`, `LobbyController`, `Config/Tutorial.luau`) | DisplayOrder der ScreenGuis | Zieh-UI 20/40/50/60/65, Kampf 20/30/45, Lobby-Hinweis 60, Tutorial-Kampftipp 35 | Zieh-UI 20/22/24/26/28, Kampf 30/32/35, Lobby-Hinweis 12, Tutorial-Kampftipp 34 | Regel Menüs 10–19, Zieh-UI 20–29, Kampf-UI 30–39 (vorher lagen Zieh-Show, Ansagen und Hinweise über dem Kampf) |

Ergebnisse der neuen Simulation (Abschnitt 14):

- **Level 999:** Normal Tag 282, Hardcore Tag 94 (≥ 60 Tage), Gelegenheit ≈ 3,1 Jahre. Unverändert, denn
  `perLevel` ändert nur die Stärke, nicht die XP-Kurve.
- **Erster Mythisch (Median):** Normal ≈ 1 Jahr (≥ 2 Monate), Hardcore Tag 123, Gelegenheit ≈ 4,1 Jahre.
  **Erster Secret:** Normal ≈ 12,7 Jahre, Hardcore ≈ 4,1 Jahre. Die Simulation kauft keine Packs; ein Mega-Pack
  ist bei Normal Tag 30 rund 2,2 Std. Gratis-Ziehen für Mythisch wert.
- **Fossilien Tag 30:** Gelegenheit 0, Normal 10'673, Hardcore 79'990 (vorher Normal rund 115'000).
- **Tagesgrenzen:** Hardcore spielt im Modell 72 Kämpfe pro Tag, unter der Bot-Grenze von 80. Die Simulation
  rechnet keine Raids und keine Aufgaben, die neuen Regeln ändern ihre Zahlen also nicht.

Neue Befunde (offen, Designer-Entscheid):

- **Episch-Doppelte tragen jetzt die Wirtschaft.** Die Simulation verkauft Episch-Doppelte (40 Fossilien). Sie
  bringen 97 % der Fossilien (Normal Tag 30: 765 pro Tag aus Verkauf, 24 aus Siegen). Behält der Spieler sie,
  hat er am Tag 30 null Fossilien (Sensitivität). Vorschlag: `sellPrice.Epic` auf etwa 10 senken oder bewusst so
  lassen. Erst danach Pack-Preise und Fusionskosten festlegen.
- **Pack-Preise passen nicht mehr zu den Einnahmen.** Ein Mega-Pack (10'000) kostet einen Normal-Spieler
  25,4 Std. Fossilien-Verdienst und ist 2,2 Std. Gratis-Ziehen (Mythisch) wert. Preise etwa durch 5 bis 10
  teilen, nachdem der Episch-Preis feststeht.
- **Fusion kommt später.** Gelegenheitsspieler haben bis Tag 30 keine 250 Fossilien und fusionieren erst danach.

## 14. Fortschritts-Simulation

Erzeugt mit `python -I tools/sim/progression.py --write-doc` (Agent 36). Das Skript liest alle Werte aus den Luau-Dateien. Nach einer Wertänderung neu laufen lassen, dann wird der Teil zwischen den Markern ersetzt. Weitere Varianten: `--companion-cap 1000`, `--draw-share 0.7`, `--win-rate 0.6`.

<!-- SIM:START (automatisch erzeugt von tools/sim/progression.py, nicht von Hand ändern) -->

### Annahmen der Simulation

- Spielertypen: Kurz (30 Min./Tag, Roblox-typisch), Normal (2 Std./Tag), Hardcore (6 Std./Tag). Haupttyp ist Kurz. Eine Sitzung pro Tag; davon 50 % am Portal, der Rest 1v1-Kämpfe (gleichmässig gemischt). Die ersten 3 Tage in 1-Minuten-Schritten, danach 5-Minuten-Schritte.
- Ziehen ohne Gamepässe: alle 3 s eine Karte (Fast Open 1 s), Inventar 100 Plätze, davon 15 dauerhaft belegt. Alle 4,2 Min. ist das Inventar voll, Verkaufen kostet 15 s. Ergibt 1'133 Karten pro Stunde am Portal.
- Kampf: 150 s pro 1v1 samt Suche, Siegquote 50 % (faires Matchmaking). Glück = Basis + Glücks-Siege × 1'000 (Deckel `Luck.capFor(0)` = 1'500) + Züge × 10; Welle E: Pet-Glück als Faktor (beste 3 Pets, höchstens +100 %, Faktor höchstens ×2), nicht für die Etappen; Serie als Erwartungswert über die Serienlänge. Glück wächst im Modell als Erwartungswert schon während des ersten Kampfes (etwas optimistisch für die ersten 2–3 Minuten).
- Spielzeit-Belohnungen (`Config/PlaytimeRewards.luau`, Welle E: pro Sitzung, eine Sitzung pro Tag), sofort abgeholt: 5 Min. Münzen, 10 Min. Glückstrank (5 Min.), 15 Min. 50 Fossilien, 20 Min. Mehr Münzen, 25 Min. Glückstrank (10 Min.), 30 Min. Auto Open gratis (30 Min.), 60 Min. Zufälliger Gamepass (bis du den Server verlässt). Trank und Zeit-Boost laufen ab dem Abholen in Echtzeit; was nach dem Sitzungsende übrig ist, verfällt. Münzen = max(Menge, petSeconds × Pet-Münzen/s). Gamepass der Sitzung als Erwartungswert über den Pool ohne eigene Pässe (wirkt im Modell: 2×/3× Glück, Fast Open, Triple Open, 2× Fossilien, 2× XP; Auto Open und Rebirth-Rabatt nicht).
- Verkauft werden Doppelte bis Episch (Erlös in Münzen; keine ohne Erlös, nur Platz frei), seltener wird behalten. Fusion, sobald beide Eltern da sind und die Fossilien reichen (Kosten nach Seltenheit des selteneren Elternteils, Gewöhnlich … Secret: 25 / 50 / 100 / 200 / 400 / 1'000 / 2'500; billigste zuerst). Keine Packs gekauft (ausser im Abschnitt „Packs (Welle B)“); „Pack leistbar ab“ = Einnahmen seit Spielbeginn decken den Preis (wer dafür spart). Gratis-Spur des Saison-Passes eingerechnet (Fossilien, Trank).
- Deterministisch, ohne Würfeln: Erwartungswerte (Poisson). „Erste Karte“ = Median, also der Zeitpunkt, an dem die Hälfte der Spieler dieses Typs mindestens eine gezogen hat. Zeiten = reine Spielzeit, Kalendertag in Klammern. Tage über 1 Jahr sind hochgerechnet.
- Glück (mega fast-paced 08.12.2026): erspielt = Glücks-Siege × 1'000 + Züge × 10 (Deckel `Luck.capFor(r)` = 1'500 × min(1,2^r, 5)), Rebirth-Faktor F = 1,25^r nur im Produkt.
- Etappen (`Config/Worlds.luau`, 12 = 4 Welten × I/II/III): nacheinander über das Welten-Glück ((Basis + erspielt) × F; ohne Serie, Trank und Gamepass). Schwelle = Anteil × Deckel × F der Stufe, ohne Rebirth: Trias I 0, Trias II 90, Trias III 180, Jura I 300, Jura II 420, Jura III 540, Kreide I 680, Kreide II 830, Kreide III 980, Eiszeit I 1'100, Eiszeit II 1'300, Eiszeit III 1'400. Gezogen wird in der offenen Etappe mit den meisten neuen Arten pro Zug, Geschenke kommen aus offenen Etappen. Alle Tabellen ausser „Rebirth und Etappen“ rechnen OHNE Rebirth (Spieler, der nie rebirthet).

### Ziel-Kurve (Designer-Vorgabe fast-paced, ohne Käufe)

| Ziel | Vorgabe (Kurz) | Kurz | Normal | Hardcore |
|---|---|---|---|---|
| Episch gezogen | 2–3 Min. | 1 Min. (Tag 1) | 1 Min. (Tag 1) | 1 Min. (Tag 1) |
| Legendär gezogen | 10–15 Min. | 10 Min. (Tag 1) | 10 Min. (Tag 1) | 10 Min. (Tag 1) |
| Mythisch gezogen | in Reichweite nach 1 Std. | 1,5 Std. (Tag 3) | 1,3 Std. (Tag 1) | 1,3 Std. (Tag 1) |
| Secret gezogen | 5–10 Std. mit Rebirth (unten); hier ohne | 45,1 Std. (Tag 91) | 36,9 Std. (Tag 19) | 31,9 Std. (Tag 6) |
| Rainbow gezogen | 5–10 Std. | 7,3 Std. (Tag 15) | 5,9 Std. (Tag 3) | 5,2 Std. (Tag 1) |
| Level 10 | – | 6 Min. (Tag 1) | 6 Min. (Tag 1) | 6 Min. (Tag 1) |
| Level 100 | ca. 1 Woche | 3,6 Std. (Tag 8) | 3,4 Std. (Tag 2) | 3,2 Std. (Tag 1) |
| Level 999 | bleibt Langzeitziel | nie | 534 Std. (Tag 267) | 514 Std. (Tag 86) |
| Glück-Deckel 1'500 | vor dem 1. Rebirth | 8 Min. (Tag 1) | 8 Min. (Tag 1) | 8 Min. (Tag 1) |
| erster Hybrid | 1.–2. Sitzung | 6 Min. (Tag 1) | 6 Min. (Tag 1) | 6 Min. (Tag 1) |
| Jura I offen (300 Glück) | ca. 2–3 Min. | 2 Min. (Tag 1) | 2 Min. (Tag 1) | 2 Min. (Tag 1) |
| Kreide I offen (680 Glück) | ca. 5–7 Min. | 4 Min. (Tag 1) | 4 Min. (Tag 1) | 4 Min. (Tag 1) |
| Eiszeit I offen (1'100 Glück) | ca. 9–11 Min. | 6 Min. (Tag 1) | 6 Min. (Tag 1) | 6 Min. (Tag 1) |
| Eiszeit III offen (1'400 Glück) | Min. 11–13 | 8 Min. (Tag 1) | 8 Min. (Tag 1) | 8 Min. (Tag 1) |
| Kleines Fossil-Pack (250) leistbar | nach 1–2 Sitzungen | 16 Min. (Tag 1) | 16 Min. (Tag 1) | 16 Min. (Tag 1) |
| Grosses Fossil-Pack (1'200) leistbar | – | 1,4 Std. (Tag 3) | 1,4 Std. (Tag 1) | 1,4 Std. (Tag 1) |
| Mega-Fossil-Pack (5'000) leistbar | ca. 1 Woche | 5,6 Std. (Tag 12) | 5,8 Std. (Tag 3) | 5,8 Std. (Tag 1) |
| erster Rebirth (Rebirth-Lauf) | höchstens 15 Min. | 12 Min. (Tag 1) | 12 Min. (Tag 1) | 12 Min. (Tag 1) |

Level-Ups im ersten Kampf: ein Sieg (120 XP) bringt einen neuen Dino von Level 1 auf Level 12, eine Niederlage (40 XP) auf Level 5.

Erster Hybrid je Stufe (Seltenheit des selteneren Elternteils = Seltenheit des Hybrids, mit Fusionskosten):

| Spielertyp | Gewöhnlich (25) | Selten (100) | Episch (200) | Legendär (400) | Mythisch (1'000) | Secret (2'500) |
|---|---|---|---|---|---|---|
| Kurz | 8 Min. (Tag 1) | 12 Min. (Tag 1) | 15 Min. (Tag 1) | 3,6 Std. (Tag 8) | 4,5 Std. (Tag 9) | 43,8 Std. (Tag 88) |
| Normal | 8 Min. (Tag 1) | 12 Min. (Tag 1) | 15 Min. (Tag 1) | 4 Std. (Tag 3) | 4,9 Std. (Tag 3) | 28,2 Std. (Tag 15) |
| Hardcore | 8 Min. (Tag 1) | 12 Min. (Tag 1) | 15 Min. (Tag 1) | 4,2 Std. (Tag 1) | 5,1 Std. (Tag 1) | 21,8 Std. (Tag 4) |

### Zeit bis zur ersten gezogenen Karte jeder Seltenheit (Median)

Spielzeit, Kalendertag in Klammern.

| Spielertyp | Ungewöhnlich | Selten | Episch | Legendär | Mythisch | Secret |
|---|---|---|---|---|---|---|
| Kurz | < 1 Min. (Tag 1) | < 1 Min. (Tag 1) | 1 Min. (Tag 1) | 10 Min. (Tag 1) | 1,5 Std. (Tag 3) | 45,1 Std. (Tag 91) |
| Kurz + 2× Glück | < 1 Min. (Tag 1) | < 1 Min. (Tag 1) | 1 Min. (Tag 1) | 10 Min. (Tag 1) | 47 Min. (Tag 2) | 23 Std. (Tag 46) |
| Normal | < 1 Min. (Tag 1) | < 1 Min. (Tag 1) | 1 Min. (Tag 1) | 10 Min. (Tag 1) | 1,3 Std. (Tag 1) | 36,9 Std. (Tag 19) |
| Normal + 2× Glück | < 1 Min. (Tag 1) | < 1 Min. (Tag 1) | 1 Min. (Tag 1) | 10 Min. (Tag 1) | 47 Min. (Tag 1) | 20,7 Std. (Tag 11) |
| Hardcore | < 1 Min. (Tag 1) | < 1 Min. (Tag 1) | 1 Min. (Tag 1) | 10 Min. (Tag 1) | 1,3 Std. (Tag 1) | 31,9 Std. (Tag 6) |
| Hardcore + 2× Glück | < 1 Min. (Tag 1) | < 1 Min. (Tag 1) | 1 Min. (Tag 1) | 10 Min. (Tag 1) | 47 Min. (Tag 1) | 19 Std. (Tag 4) |

Anteil der Spieler mit mindestens einer gezogenen Karte dieser Seltenheit:

| Spielertyp | Mythisch nach 7 / 30 / 90 Tagen | Secret nach 30 / 90 / 365 Tagen |
|---|---|---|
| Kurz | 85 % / 100 % / 100 % | 20 % / 50 % / 94 % |
| Kurz + 2× Glück | 98 % / 100 % / 100 % | 36 % / 75 % / 100 % |
| Normal | 100 % / 100 % / 100 % | 68 % / 97 % / 100 % |
| Normal + 2× Glück | 100 % / 100 % / 100 % | 87 % / 100 % / 100 % |
| Hardcore | 100 % / 100 % / 100 % | 98 % / 100 % / 100 % |
| Hardcore + 2× Glück | 100 % / 100 % / 100 % | 100 % / 100 % / 100 % |

Varianten (feste Chancen, Glück wirkt nicht): erste Karte mit Variante (Median, ohne Käufe; der Glück-Pass ändert nichts).

| Spielertyp | Gold (1 zu 10) | Diamond (1 zu 30) | Shadow (1 zu 100) | Neon (1 zu 400) | Galaxy (1 zu 1'500) | Rainbow (1 zu 6'000) |
|---|---|---|---|---|---|---|
| Kurz | < 1 Min. (Tag 1) | 2 Min. (Tag 1) | 7 Min. (Tag 1) | 29 Min. (Tag 1) | 1,8 Std. (Tag 4) | 7,3 Std. (Tag 15) |
| Normal | < 1 Min. (Tag 1) | 2 Min. (Tag 1) | 7 Min. (Tag 1) | 29 Min. (Tag 1) | 1,6 Std. (Tag 1) | 5,9 Std. (Tag 3) |
| Hardcore | < 1 Min. (Tag 1) | 2 Min. (Tag 1) | 7 Min. (Tag 1) | 29 Min. (Tag 1) | 1,6 Std. (Tag 1) | 5,2 Std. (Tag 1) |

### Sammelfortschritt im Lexikon

Arten = verschiedene Tiere (von 124), Plätze = Tier × Variante (von 868), Hybride (von 50). „Anzeige“ = Prozent, die das Lexikon zeigt (von 918 Plätzen; Hybride haben nur den Platz None).

| Spielertyp | Tag | Arten | davon Gew./Ung./Selt./Ep./Leg./Myth./Secret | Plätze | Hybride | Anzeige |
|---|---|---|---|---|---|---|
| Kurz | 1 | 94 | 33/27/23/8,1/1,8/0,2/0 | 127 | 4,7 | 14,4 % |
| Kurz | 7 | 111 | 35/29/25/13/7,5/1,7/0 | 262 | 17,8 | 30,4 % |
| Kurz | 30 | 118 | 35/29/25/13/10/5,9/0,2 | 390 | 26,1 | 45,4 % |
| Kurz | 90 | 121 | 35/29/25/13/10/7,9/0,6 | 479 | 29,7 | 55,4 % |
| Normal | 1 | 109 | 35/29/25/13/6,3/1,2/0 | 235 | 11,3 | 26,8 % |
| Normal | 7 | 119 | 35/29/25/13/10/6,3/0,2 | 404 | 26,6 | 46,9 % |
| Normal | 30 | 121 | 35/29/25/13/10/8/1 | 523 | 30,8 | 60,3 % |
| Normal | 90 | 122 | 35/29/25/13/10/8/2,3 | 598 | 32,3 | 68,7 % |
| Hardcore | 1 | 116 | 35/29/25/13/9,6/3,9/0,1 | 342 | 23 | 39,8 % |
| Hardcore | 7 | 121 | 35/29/25/13/10/8/0,8 | 506 | 30,5 | 58,5 % |
| Hardcore | 30 | 123 | 35/29/25/13/10/8/2,5 | 615 | 32,6 | 70,5 % |
| Hardcore | 90 | 124 | 35/29/25/13/10/8/3,8 | 692 | 36,5 | 79,3 % |

Zum Vergleich die Pool-Grössen: Gewöhnlich 35, Ungewöhnlich 29, Selten 25, Episch 13, Legendär 10, Mythisch 8, Secret 4.

### Level-Verlauf der Team-Dinos

Ein Team aus 3 Dinos, das immer kämpft (je Kampf Ø 80 XP pro Dino). XP-Kurve 10 + 0,12 × n^1,34 pro Level: Level 1→2 10 XP, 10→11 12, 100→101 67, 500→501 506, 998→999 1263. Gesamt-XP bis Level 100: 3'365, bis 999: 544'597. Der Glück-Pass ändert hier nichts.

| Spielertyp | Tag 1 | Tag 7 | Tag 30 | Tag 90 | Tag 180 | Tag 365 | L10 ab | L50 ab | L100 ab | L250 ab | L500 ab | L999 ab |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Kurz | 33 | 99 | 201 | 330 | 448 | 611 | Tag 1 | Tag 2 | Tag 8 | Tag 49 | Tag 231 | ≈ 3,1 Jahre |
| Normal | 77 | 200 | 385 | 623 | 842 | 999 | Tag 1 | Tag 1 | Tag 2 | Tag 12 | Tag 55 | Tag 267 |
| Hardcore | 136 | 334 | 634 | 999 | 999 | 999 | Tag 1 | Tag 1 | Tag 1 | Tag 4 | Tag 18 | Tag 86 |

Kampfwert-Faktor durch das Level: 1 + 0,005 × (Level − 1). Ein neu gezogener Dino startet auf Level 1. So viele Level braucht er, bis er so stark ist wie der alte Gewöhnlich-Dino des Teams:

| Spielertyp (ohne Käufe) | Team-Level Tag 30 | neu Episch braucht | neu Legendär braucht | Kämpfe dafür (Legendär) |
|---|---|---|---|---|
| Kurz | 201 | Level 73 | Level 39 | 8 |
| Normal | 385 | Level 198 | Level 148 | 94 |
| Hardcore | 634 | Level 367 | Level 296 | 422 |

### Kontostand (Fossilien)

Stand nach Fusionen, ohne Pack-Käufe. Einnahmen pro Tag am Tag 1 und am Tag 30: Siege / Verkauf / Spielzeit-Belohnungen / Saison-Pass.

| Spielertyp | Tag 1 | Tag 7 | Tag 30 | Tag 90 | Einnahmen Tag 1 | Einnahmen/Tag (Tag 30) | Anteil Verkauf (Tag 30) |
|---|---|---|---|---|---|---|---|
| Kurz | 0 | 40 | 5'054 | 27'853 | 390 / 0 / 50 / 0 | 390 / 0 / 50 / 0 | 0 % |
| Kurz + 2× Glück | 0 | 40 | 2'525 | 25'972 | 390 / 0 / 50 / 0 | 390 / 0 / 50 / 0 | 0 % |
| Normal | 25 | 3'113 | 37'533 | 136'953 | 1'658 / 0 / 50 / 25 | 1'658 / 0 / 50 / 0 | 0 % |
| Normal + 2× Glück | 25 | 625 | 36'274 | 134'443 | 1'671 / 0 / 50 / 25 | 1'671 / 0 / 50 / 0 | 0 % |
| Hardcore | 105 | 23'203 | 138'463 | 442'159 | 5'168 / 0 / 50 / 105 | 5'168 / 0 / 50 / 0 | 0 % |
| Hardcore + 2× Glück | 105 | 22'465 | 137'085 | 443'514 | 5'237 / 0 / 50 / 105 | 5'237 / 0 / 50 / 0 | 0 % |

### Münzen und Glück aus Kämpfen (Münzen-Wirtschaft)

Glück pro Spielminute (ohne Rebirth-Faktor, vor dem Deckel): nur Ziehen 189 (18,9 Züge × 10), nur Kämpfen 200 (0,4 Kämpfe × 50 % Siege × 1'000). Ein Kampf bringt im Schnitt 500 Glück, Ziehen in derselben Zeit 472 (Kampf ×1,06). Münzen pro Kampf: Sieg 2'000, Niederlage 500, mindestens aber 180 / 45 s Pet-Einkommen (`battlePetSeconds`); Fossilien pro Kampf: Sieg 100, Niederlage 30.

Münzen pro Spielminute im Rebirth-Lauf (Mix wie oben, ohne Käufe; Verkauf = Doppelte bis Episch, Pets = beste 3 Dinos mit `Economy.coins.petIncome`, Level wie das Team, nur aktive Zeit). Kontostand = Münzen in diesem Moment (der Rebirth setzt sie auf 0), verloren = Summe aller Rebirths bis dahin.

| Spielertyp | nach | Kampf / Min. | Verkauf / Min. | Pets / Min. | Kontostand | durch Rebirths verloren |
|---|---|---|---|---|---|---|
| Kurz | 15 Min. | 1'833 | 446 | 4'888 | 18'634 | 44'615 |
| Kurz | 1 Std. | 11'067 | 511 | 29'513 | 482'928 | 1'184'754 |
| Kurz | 3 Std. | 49'377 | 540 | 131'673 | 3'836'910 | 30'808'956 |
| Kurz | 10 Std. | 218'300 | 541 | 582'134 | 58'377'663 | 482'021'767 |
| Normal | 15 Min. | 1'833 | 446 | 4'888 | 18'634 | 44'615 |
| Normal | 1 Std. | 8'912 | 514 | 23'766 | 268'975 | 728'429 |
| Normal | 3 Std. | 48'063 | 540 | 128'168 | 2'644'282 | 18'222'939 |
| Normal | 10 Std. | 232'545 | 820 | 620'121 | 18'472'742 | 311'968'183 |
| Hardcore | 15 Min. | 1'833 | 446 | 4'888 | 18'634 | 44'615 |
| Hardcore | 1 Std. | 8'912 | 514 | 23'766 | 268'975 | 728'429 |
| Hardcore | 3 Std. | 53'981 | 819 | 143'951 | 2'750'053 | 13'776'462 |
| Hardcore | 10 Std. | 260'170 | 820 | 693'788 | 22'955'969 | 291'288'432 |

Ohne Rebirth (Haupttabellen-Läufe): Münzen am Tagesende und Einnahmen pro Tag (Kampf / Verkauf / Pets, dazu die Pet-Offline-Gutschrift beim Beitritt). Münzen werden für Münzen-Packs ausgegeben (Welle B); dieser Lauf kauft keine (siehe „Packs (Welle B)“).

| Spielertyp | Tag 1 | Tag 7 | Tag 30 | Tag 90 | Einnahmen Tag 1 | Einnahmen/Tag (Tag 30) |
|---|---|---|---|---|---|---|
| Kurz | 327'237 | 41'986'384 | 874'354'425 | 7'314'351'364 | 74'155 / 9'099 / 197'081 | 5'710'205 / 16'239 / 15'227'212 (+30'088'998 offline) |
| Normal | 5'896'205 | 451'928'532 | 8'245'057'889 | 81'522'215'891 | 1'575'765 / 72'164 / 4'201'374 | 110'096'955 / 81'701 / 293'591'881 (+144'442'097 offline) |
| Hardcore | 70'614'705 | 3'510'987'468 | 72'382'686'213 | 476'649'924'644 | 19'172'584 / 268'995 / 51'126'224 | 1'109'853'527 / 278'595 / 2'959'609'405 (+488'250'784 offline) |

Pet-Offline-Einkommen (Designer-Entscheid 08.12.2026): beim Beitritt Pet-Münzen/s beim Verlassen × min(Offline-Zeit, 3'600 s) × 1. Im Modell: eine Sitzung pro Tag, offline ist immer länger als der Deckel. Anteil an den Münzen-Einnahmen am Tag 30:

- Kurz 30'088'998 von 54'593'627 (55 %; = 2 × aktive Pet-Zeit der Sitzung); Normal 144'442'097 von 565'123'587 (26 %; = 0,5 × aktive Pet-Zeit der Sitzung); Hardcore 488'250'784 von 4'614'954'902 (11 %; = 0,2 × aktive Pet-Zeit der Sitzung).

### Glück

Gesamtglück ohne Serie, Trank und Zeit-Boost (Basis + Siege + Züge, × Gamepass) und Zeitpunkt, an dem der Deckel für erspieltes Glück erreicht ist.

| Spielertyp | Tag 1 | Tag 7 | Tag 30 | Tag 90 | Tag 365 | Glücks-Deckel ab |
|---|---|---|---|---|---|---|
| Kurz | 1'855 | 2'428 | 3'002 | 3'002 | 3'002 | 8 Min. (Tag 1) |
| Kurz + 2× Glück | 3'781 | 5'245 | 6'004 | 6'004 | 6'004 | 8 Min. (Tag 1) |
| Normal | 2'235 | 3'002 | 3'002 | 3'002 | 3'002 | 8 Min. (Tag 1) |
| Normal + 2× Glück | 4'756 | 6'004 | 6'004 | 6'004 | 6'004 | 8 Min. (Tag 1) |
| Hardcore | 2'890 | 3'002 | 3'002 | 3'002 | 3'002 | 8 Min. (Tag 1) |
| Hardcore + 2× Glück | 5'884 | 6'004 | 6'004 | 6'004 | 6'004 | 8 Min. (Tag 1) |

### Rebirth und Etappen (mega fast-paced)

Rebirth-Läufe: Der Spieler macht den Rebirth, sobald die Bedingungs-Etappe offen, der Glück-Deckel der Stufe erreicht und der Preis bezahlbar ist (ein Druck). Welle E 08.12.2026: Danach sind Münzen, Level (alle Dinos auf 1), erspieltes Glück und Etappen weg; ALLE Dinos und Hybride bleiben (Pets, Lexikon, Verkauf von Doppelten), das erspielte Glück beginnt mit dem Start-Glück (Rebirth.luckBonus). Pet-Glück als Faktor im Produkt (beste Pets, Profil-Mittel je Seltenheit). Vor dem Rebirth spart er: Fusionen nur aus Fossilien über dem nächsten Preis. Ohne Käufe. Spielzeit insgesamt seit Spielbeginn, Kalendertag in Klammern.

| Rebirths r | Faktor F | Glück-Deckel | Start-Glück | Siege bis Deckel (nur Siege) | Züge bis Deckel (nur Züge) | Schwelle Eiszeit III | Preis (Fossilien) |
|---|---|---|---|---|---|---|---|
| 0 | ×1 | 1'500 | 0 | 2 | 150 | 1'400 | 150 |
| 1 | ×1,25 | 1'800 | 180 | 2 | 162 | 2'100 | 230 |
| 2 | ×1,56 | 2'160 | 220 | 2 | 194 | 3'200 | 310 |
| 3 | ×1,95 | 2'592 | 260 | 3 | 234 | 4'800 | 420 |
| 4 | ×2,44 | 3'110 | 310 | 3 | 280 | 7'200 | 530 |
| 5 | ×3,05 | 3'732 | 370 | 4 | 337 | 11'000 | 660 |
| 6 | ×3,81 | 4'479 | 450 | 5 | 403 | 16'000 | 810 |
| 8 | ×5,96 | 6'450 | 650 | 6 | 580 | 37'000 | 1'170 |
| 10 | ×9,31 | 7'500 | 750 | 7 | 675 | 66'000 | 1'620 |
| 15 | ×28,42 | 7'500 | 750 | 7 | 675 | 200'000 | 3'330 |
| 20 | ×86,74 | 7'500 | 750 | 7 | 675 | 620'000 | 6'290 |

Rebirth 1–10 je Spielertyp: Spielzeit insgesamt bis zum Rebirth / Dauer des Durchgangs / Fossilien direkt vor dem Bezahlen.

| Rebirth | Kurz | Normal | Hardcore |
|---|---|---|---|
| 1 | 12 Min. / 12 Min. / 150 | 12 Min. / 12 Min. / 150 | 12 Min. / 12 Min. / 150 |
| 2 | 26 Min. / 14 Min. / 230 | 26 Min. / 14 Min. / 230 | 26 Min. / 14 Min. / 230 |
| 3 | 46 Min. / 20 Min. / 310 | 50 Min. / 24 Min. / 310 | 50 Min. / 24 Min. / 310 |
| 4 | 1,2 Std. / 29 Min. / 420 | 1,3 Std. / 30 Min. / 420 | 1,3 Std. / 30 Min. / 420 |
| 5 | 1,8 Std. / 35 Min. / 530 | 1,9 Std. / 37 Min. / 530 | 1,9 Std. / 37 Min. / 530 |
| 6 | 2,6 Std. / 47 Min. / 660 | 2,7 Std. / 45 Min. / 660 | 2,7 Std. / 46 Min. / 660 |
| 7 | 3,5 Std. / 54 Min. / 810 | 3,7 Std. / 58 Min. / 810 | 3,6 Std. / 56 Min. / 810 |
| 8 | 4,7 Std. / 1,1 Std. / 980 | 4,8 Std. / 1,1 Std. / 980 | 4,8 Std. / 1,1 Std. / 980 |
| 9 | 5,9 Std. / 1,3 Std. / 1'170 | 6,1 Std. / 1,3 Std. / 1'170 | 6 Std. / 1,2 Std. / 1'170 |
| 10 | 7,5 Std. / 1,6 Std. / 1'380 | 7,7 Std. / 1,6 Std. / 1'380 | 7,7 Std. / 1,6 Std. / 1'380 |

Rebirths bis Kalendertag 1 / 7 / 30 / 90: Kurz 2 / 6 / 13 / 20, Normal 5 / 12 / 21 / 30, Hardcore 8 / 19 / 30 / 39.

Welle E 08.12.2026, Ziele (NEUBAU_ENTSCHEIDE.md): 1. Rebirth nach höchstens 15 Min.; jeder weitere Durchgang länger; nach 1 Std. gute Sachen, aber noch viel offen; Secret etwas erreichbar.

| Spielertyp | 1. Rebirth | Durchgänge 1–6 (Min.) | wachsend | nach 1 Std.: Rebirths / Arten / Legendär P(≥1) / Mythisch P(≥1) / Secret P(≥1) | Secret P(≥1) nach 3 / 10 Std. |
|---|---|---|---|---|---|
| Kurz | 12 Min. ✓ | 12 / 14 / 20 / 29 / 35 / 47 | ja ✓ | 3 / 104 von 124 / 98 % / 52 % / 1,4 % | 13 % / 73 % |
| Normal | 12 Min. ✓ | 12 / 14 / 24 / 30 / 37 / 45 | ja ✓ | 3 / 103 von 124 / 98 % / 44 % / 1,2 % | 14 % / 81 % |
| Hardcore | 12 Min. ✓ | 12 / 14 / 24 / 30 / 37 / 46 | ja ✓ | 3 / 103 von 124 / 98 % / 44 % / 1,2 % | 17 % / 85 % |

Vergleich Kurz: neue Regel (Dinos bleiben, Level 1, Start-Glück, Pet-Glück) gegen alte Regel (alle Dinos weg, sonst gleich). Spalten: Rebirths / Arten im Inventar (erwartet, ohne frühere Durchgänge) / Pet-Glück / Pet-Münzen pro Min.

| Spielzeit | neu | alt |
|---|---|---|
| 15 Min. | 1 / 66 / 15,1 % / 4'888 | 1 / 16 / 9,5 % / 1'681 |
| 1 Std. | 3 / 104 / 28 % / 29'513 | 3 / 69 / 19 % / 11'868 |
| 3 Std. | 6 / 113 / 50,4 % / 131'673 | 6 / 88 / 31,5 % / 46'756 |
| 10 Std. | 11 / 121 / 68,2 % / 582'134 | 11 / 103 / 53,6 % / 144'986 |

Lesart: Das Tempo der Rebirths bestimmt der Preis in Fossilien (Fossilien nur aus Kämpfen und Spielzeit), nicht das Glück; darum sind die Zeiten in beiden Regeln fast gleich. Die neue Regel macht jeden Durchgang reicher (Pets, Verkauf, Lexikon).

Etappen-Öffnung je Durchgang (Minuten Spielzeit ab Durchgangsbeginn; „–“ = im Durchgang nicht geöffnet):

| Spielertyp | Durchgang | Trias II | Trias III | Jura I | Jura II | Jura III | Kreide I | Kreide II | Kreide III | Eiszeit I | Eiszeit II | Eiszeit III |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Kurz | 1 | 1 | 1 | 2 | 3 | 3 | 4 | 5 | 6 | 6 | 7 | 8 |
| Kurz | 2 | 1 | 1 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 7 | 8 |
| Kurz | 3 | 1 | 1 | 2 | 2 | 3 | 4 | 6 | 7 | 8 | 9 | 10 |
| Kurz | 5 | 1 | 1 | 2 | 3 | 5 | 6 | 8 | 9 | 11 | 13 | 14 |
| Kurz | 10 | 1 | 1 | 4 | 8 | 10 | 14 | 18 | 21 | 26 | 30 | 33 |
| Normal | 1 | 1 | 1 | 2 | 3 | 3 | 4 | 5 | 6 | 6 | 7 | 8 |
| Normal | 2 | 1 | 1 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 7 | 8 |
| Normal | 3 | 1 | 1 | 2 | 2 | 3 | 4 | 6 | 7 | 8 | 9 | 10 |
| Normal | 5 | 1 | 1 | 2 | 3 | 4 | 6 | 7 | 8 | 10 | 11 | 13 |
| Normal | 10 | 1 | 1 | 4 | 8 | 10 | 14 | 18 | 21 | 26 | 30 | 33 |
| Hardcore | 1 | 1 | 1 | 2 | 3 | 3 | 4 | 5 | 6 | 6 | 7 | 8 |
| Hardcore | 2 | 1 | 1 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 7 | 8 |
| Hardcore | 3 | 1 | 1 | 2 | 2 | 3 | 4 | 6 | 7 | 8 | 9 | 10 |
| Hardcore | 5 | 1 | 1 | 2 | 3 | 4 | 6 | 7 | 8 | 10 | 11 | 13 |
| Hardcore | 10 | 1 | 1 | 4 | 8 | 10 | 14 | 18 | 21 | 26 | 30 | 33 |

Erste gezogene Karte im Durchgang (Median, Spielzeit ab Durchgangsbeginn; „–“ = im Durchgang nicht erreicht). Rechts: erstes Mal überhaupt mit Rebirth-Lauf (Spielzeit seit Spielbeginn) gegen den Lauf ohne Rebirth.

| Spielertyp | Durchgang | Legendär | Mythisch | Secret | Durchgang dauert |
|---|---|---|---|---|---|
| Kurz | 1 | 10 Min. | – | – | 12 Min. |
| Kurz | 2 | 10 Min. | – | – | 14 Min. |
| Kurz | 3 | 10 Min. | – | – | 20 Min. |
| Kurz | 5 | 10 Min. | 23 Min. | – | 35 Min. |
| Normal | 1 | 10 Min. | – | – | 12 Min. |
| Normal | 2 | 10 Min. | – | – | 14 Min. |
| Normal | 3 | 10 Min. | – | – | 24 Min. |
| Normal | 5 | 7 Min. | 16 Min. | – | 37 Min. |
| Hardcore | 1 | 10 Min. | – | – | 12 Min. |
| Hardcore | 2 | 10 Min. | – | – | 14 Min. |
| Hardcore | 3 | 10 Min. | – | – | 24 Min. |
| Hardcore | 5 | 7 Min. | 16 Min. | – | 37 Min. |

| Spielertyp | erstes Legendär | erstes Mythisch | erstes Secret | erster Hybrid | erstes Secret ohne Rebirth |
|---|---|---|---|---|---|
| Kurz | 10 Min. (Tag 1) | 59 Min. (Tag 2) | 6,6 Std. (Tag 14) | 1,2 Std. (Tag 3) | 45,1 Std. (Tag 91) |
| Normal | 10 Min. (Tag 1) | 1 Std. (Tag 1) | 5,8 Std. (Tag 3) | 1,3 Std. (Tag 1) | 36,9 Std. (Tag 19) |
| Hardcore | 10 Min. (Tag 1) | 1 Std. (Tag 1) | 5,4 Std. (Tag 1) | 1,3 Std. (Tag 1) | 31,9 Std. (Tag 6) |

Was hat man nach 15 Min. / 1 Std. / 3 Std. / 10 Std. Spielzeit (Rebirth-Lauf)? Legendär/Mythisch/Secret = erwartete Anzahl gezogen (+ geschenkt), „P(≥1)“ = Chance, mindestens eine zu besitzen. Arten = Lexikon-Einträge (alle Durchgänge).

| Spielertyp | Spielzeit | Rebirths | offene Etappe | Glück | Pet-Glück | Legendär | Mythisch P(≥1) | Secret P(≥1) | Hybride | Fossilien | Arten |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Kurz | 15 Min. (Tag 1) | 1 | Jura III | 955 | 15,1 % | 1 | 6,7 % | 0,14 % | 0,2 | 89 | 66 |
| Kurz | 1 Std. (Tag 2) | 3 | Eiszeit III | 5'064 | 28 % | 4 | 52 % | 1,4 % | 0,3 | 182 | 104 |
| Kurz | 3 Std. (Tag 6) | 6 | Eiszeit III | 17'090 | 50,4 % | 11,9 | 100 % | 13 % | 0,8 | 350 | 113 |
| Kurz | 10 Std. (Tag 20) | 11 | Eiszeit III | 87'323 | 68,2 % | 39,8 | 100 % | 73 % | 2,4 | 638 | 121 |
| Normal | 15 Min. (Tag 1) | 1 | Jura III | 955 | 15,1 % | 1 | 6,7 % | 0,14 % | 0,2 | 89 | 66 |
| Normal | 1 Std. (Tag 1) | 3 | Eiszeit I | 4'308 | 25,9 % | 4 | 44 % | 1,2 % | 0,4 | 130 | 103 |
| Normal | 3 Std. (Tag 2) | 6 | Eiszeit II | 15'072 | 49 % | 14 | 100 % | 14 % | 1,3 | 235 | 114 |
| Normal | 10 Std. (Tag 5) | 11 | Eiszeit II | 76'169 | 66,5 % | 50,1 | 100 % | 81 % | 2,2 | 397 | 121 |
| Hardcore | 15 Min. (Tag 1) | 1 | Jura III | 955 | 15,1 % | 1 | 6,7 % | 0,14 % | 0,2 | 89 | 66 |
| Hardcore | 1 Std. (Tag 1) | 3 | Eiszeit I | 4'308 | 25,9 % | 4 | 44 % | 1,2 % | 0,4 | 130 | 103 |
| Hardcore | 3 Std. (Tag 1) | 6 | Eiszeit II | 15'632 | 50 % | 16 | 100 % | 17 % | 1,6 | 249 | 115 |
| Hardcore | 10 Std. (Tag 2) | 11 | Eiszeit III | 83'661 | 69,1 % | 56,2 | 100 % | 85 % | 2,6 | 441 | 121 |

Etappen-Aufteilung (Prüfung gegen den Kampfwert aus `tools/sim/audit.py`, Level 1, ohne Etappen-Bonus; je Seltenheit schwächste Arten in I, stärkste in III; fehlende Seltenheiten geliehen von der nächstliegenden Etappe):

| Etappe | Heim-Arten | geliehen | Seltenheiten | Kampfwert Heim-Arten | Etappen-Bonus |
|---|---|---|---|---|---|
| Trias I | 9 | 0 | 7 von 7 | 1'079–11'959 | ×1 |
| Trias II | 3 | 6 | 7 von 7 | 1'156–1'864 | ×1,1 |
| Trias III | 3 | 4 | 7 von 7 | 1'247–2'803 | ×1,25 |
| Jura I | 13 | 0 | 7 von 7 | 1'065–12'035 | ×1 |
| Jura II | 8 | 7 | 7 von 7 | 1'218–2'761 | ×1,1 |
| Jura III | 10 | 1 | 7 von 7 | 1'249–8'668 | ×1,25 |
| Kreide I | 21 | 0 | 7 von 7 | 1'065–11'916 | ×1 |
| Kreide II | 17 | 1 | 7 von 7 | 1'110–8'716 | ×1,1 |
| Kreide III | 17 | 1 | 7 von 7 | 1'180–8'810 | ×1,25 |
| Eiszeit I | 11 | 0 | 7 von 7 | 1'093–11'895 | ×1 |
| Eiszeit II | 6 | 3 | 7 von 7 | 1'240–5'555 | ×1,1 |
| Eiszeit III | 6 | 1 | 7 von 7 | 1'244–8'821 | ×1,25 |

Aufteilung stimmt mit der Regel überein (keine Abweichung).

### Rebirth-Traits (Welle D)

Bei jedem Rebirth 3 Karten (`Config/Traits.luau`, Seltenheit Gewöhnlich 60 / Selten 25 / Episch 12 / Legendär 3), der Spieler wählt 1. Pro Angebot mindestens eine Episch- oder Legendär-Karte: 39 %, eine Legendär-Karte: 8,7 %. Modell: Angebot exakt wie `Traits.rollOffer` aufgezählt, Stapel als Erwartungswert. „Zufall“ = eine der Karten (gleich wahrscheinlich), „beste Wahl“ = erste Karte nach dieser Reihenfolge: FossilsPerWin, LuckSecret, LuckMythic, LuckLegendary, XpBoost, PetCoins, FusionDiscount, LuckGold, LuckShadow, PackDiscount. Kampf-Traits (Werte, Schaden, Krit, Fenster, Heilung) wirken im Modell nicht, weil die Siegquote fest ist (faires Matchmaking); sie zählen nur als Wahl. Die Rebirth-Läufe oben rechnen mit „Zufall“.

| Spielertyp | Wahl | Rebirths nach 1 / 3 / 10 Std. | Spielzeit bis Rebirth 5 / 10 / 20 | Secret P(≥1) nach 10 Std. | Hybride nach 10 Std. | Pet-Münzen/s nach 10 Std. | Rebirths Tag 365 |
|---|---|---|---|---|---|---|---|
| Kurz | ohne | 3 / 6 / 11 | 1,8 Std. / 7,5 Std. / 44,6 Std. | 73 % | 2,2 | 9'614 | 30 |
| Kurz | Zufall | 3 / 6 / 11 | 1,8 Std. / 7,5 Std. / 44,4 Std. | 73 % | 2,4 | 9'702 | 30 |
| Kurz | beste Wahl | 3 / 6 / 11 | 1,8 Std. / 7,5 Std. / 44,1 Std. | 73 % | 2,9 | 9'963 | 30 |
| Normal | ohne | 3 / 6 / 11 | 1,9 Std. / 7,7 Std. / 46,2 Std. | 81 % | 1,9 | 10'241 | 42 |
| Normal | Zufall | 3 / 6 / 11 | 1,9 Std. / 7,7 Std. / 46 Std. | 81 % | 2,2 | 10'335 | 42 |
| Normal | beste Wahl | 3 / 6 / 11 | 1,9 Std. / 7,7 Std. / 45,4 Std. | 81 % | 2,3 | 10'754 | 42 |
| Hardcore | ohne | 3 / 6 / 11 | 1,9 Std. / 7,7 Std. / 45,5 Std. | 85 % | 2,4 | 11'457 | 53 |
| Hardcore | Zufall | 3 / 6 / 11 | 1,9 Std. / 7,7 Std. / 45,1 Std. | 85 % | 2,6 | 11'563 | 53 |
| Hardcore | beste Wahl | 3 / 6 / 11 | 1,9 Std. / 7,6 Std. / 44,5 Std. | 85 % | 2,9 | 12'034 | 53 |

Erwartete Trait-Boni (Kurz; im Spiel hat jeder Spieler ganze Stapel, hier der Durchschnitt). Fusion und Pack = Rabatt, Legendär … Shadow = Chance relativ.

| Wahl | nach | Rebirths | Fossilien/Sieg | XP | Pet-Münzen | Fusion | Pack | Legendär | Mythisch | Secret | Gold | Shadow |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Zufall | 15 Min. | 1 | +0,1 % | +0,1 % | +0,1 % | +0,1 % | +0,1 % | +0 % | +0 % | +0 % | +0,1 % | +0,1 % |
| Zufall | 1 Std. | 3 | +0,2 % | +0,2 % | +0,2 % | +0,2 % | +0,2 % | +0,1 % | +0,1 % | +0 % | +0,4 % | +0,2 % |
| Zufall | 3 Std. | 6 | +0,4 % | +0,4 % | +0,5 % | +0,4 % | +0,5 % | +0,3 % | +0,2 % | +0,1 % | +0,7 % | +0,5 % |
| Zufall | 10 Std. | 11 | +0,7 % | +0,7 % | +0,8 % | +0,7 % | +0,8 % | +0,5 % | +0,3 % | +0,2 % | +1,3 % | +0,8 % |
| Zufall | Tag 365 | 30 | +1,8 % | +1,8 % | +2,3 % | +1,8 % | +2,3 % | +1,4 % | +0,9 % | +0,5 % | +3,6 % | +2,3 % |
| beste Wahl | 15 Min. | 1 | +0,2 % | +0,2 % | +0,2 % | +0,2 % | +0,2 % | +0,1 % | +0,1 % | +0 % | +0,3 % | +0,2 % |
| beste Wahl | 1 Std. | 3 | +0,5 % | +0,5 % | +0,6 % | +0,5 % | +0,5 % | +0,4 % | +0,3 % | +0,1 % | +0,9 % | +0,5 % |
| beste Wahl | 3 Std. | 6 | +1,1 % | +1 % | +1,2 % | +0,9 % | +1 % | +0,7 % | +0,5 % | +0,3 % | +1,8 % | +1,1 % |
| beste Wahl | 10 Std. | 11 | +2 % | +1,8 % | +2,2 % | +1,7 % | +1,9 % | +1,4 % | +0,9 % | +0,5 % | +3,3 % | +2 % |
| beste Wahl | Tag 365 | 30 | +5,4 % | +4,8 % | +5,9 % | +4,6 % | +5,2 % | +3,7 % | +2,6 % | +1,3 % | +9 % | +5,4 % |

Ziele (Designer): Kurz: erster Rebirth nach 12 Min. (erfüllt: Ziel ≤ 15 Min.), nach 1 Std. 3 Rebirths = 3 Traits, mindestens ein Episch+-Angebot gesehen 77 %, Legendär 24 %; Normal: erster Rebirth nach 12 Min. (erfüllt: Ziel ≤ 15 Min.), nach 1 Std. 3 Rebirths = 3 Traits, mindestens ein Episch+-Angebot gesehen 77 %, Legendär 24 %; Hardcore: erster Rebirth nach 12 Min. (erfüllt: Ziel ≤ 15 Min.), nach 1 Std. 3 Rebirths = 3 Traits, mindestens ein Episch+-Angebot gesehen 77 %, Legendär 24 %. Der erste Trait kommt erst mit dem ersten Rebirth; Traits ändern den ersten Rebirth nicht.

### Wert der Packs

Spezial-Packs gegen Fossilien (Münzen-Packs: Abschnitt „Packs (Welle B)“). Wert = so lange müsste man gratis ziehen, um gleich viele Mythisch- bzw. Secret-Karten zu erwarten wie aus dem Pack (Pack-Karten mit eigenem Deckel: Legendär/Mythisch/Secret × `capMultiplier`). Fossilien verdienen: Spielzeit des Haupttyps am Tag 30 (880 Fossilien pro Stunde, gemischt).

| Pack | Preis | Karten | Glück × | Fossilien verdienen (Kurz) | Wert Mythisch (neu, Glück 1) | Wert Mythisch (Kurz Tag 7) | Wert Mythisch (Glück-Deckel) | Wert Secret (neu, Glück 1) | Wert Secret (Kurz Tag 7) | Wert Secret (Glück-Deckel) |
|---|---|---|---|---|---|---|---|---|---|---|
| Kleines Fossil-Pack | 250 | 3 | 100 | 17 Min. | 16 Min. | 4 Min. | 6 Min. | 16 Min. | 7 Min. | 11 Min. |
| Grosses Fossil-Pack | 1'200 | 5 | 400 | 1,4 Std. | 1,8 Std. | 10 Min. | 16 Min. | 1,8 Std. | 16 Min. | 26 Min. |
| Mega-Fossil-Pack | 5'000 | 10 | 1'000 | 5,7 Std. | 8,8 Std. | 33 Min. | 53 Min. | 8,8 Std. | 55 Min. | 1,5 Std. |

### Packs (Welle B)

Münzen-Packs (Stufe 1–7): Pool = alle Etappen bis „Pool bis“ (unabhängig von den eigenen Etappen), Glück beim Öffnen = Grundglück × Rebirth-Faktor × Gamepass × `luckMultiplier`; Legendär/Mythisch/Secret mit Deckel × `capMultiplier`. Spezial-Packs (Fossilien): Etappe frei wählbar (nur offene). „Leistbar ab“ = Kurz mit Rebirth, ohne Pack-Käufe: erster Moment, in dem der Kontostand im Durchgang den Preis deckt (Durchgang, Minuten seit Durchgangsbeginn). „Erster Kauf“ = gleicher Typ, kauft Packs nach folgender Regel: Ziel-Stufe = teuerste Stufe bis 25 % der Einnahmen des letzten Durchgangs; sobald die Münzen dafür reichen, das teuerste leistbare Pack (höchstens 6 pro Minute). Doppelte bis Episch werden verkauft, Öffnungszeit nicht eingerechnet.

| Stufe | Pack | Preis | Karten | Glück × | Deckel × | Pool bis | Arten | leistbar ab (ohne Kauf) | erster Kauf (mit Packs) |
|---|---|---|---|---|---|---|---|---|---|
| 1 | Knochen-Pack | 7'500 Münzen | 3 | 3 | 1 | Trias III | 15 | Durchgang 1, Min. 5 | Durchgang 1, Min. 5 (5 Min.) |
| 2 | Stein-Pack | 40'000 Münzen | 4 | 5 | 1 | Jura II | 39 | Durchgang 1, Min. 12 | Durchgang 2, Min. 9 (21 Min.) |
| 3 | Bronze-Pack | 150'000 Münzen | 5 | 8 | 1,5 | Kreide I | 67 | Durchgang 2, Min. 14 | Durchgang 3, Min. 5 (31 Min.) |
| 4 | Silber-Pack | 500'000 Münzen | 6 | 12 | 2 | Kreide III | 101 | Durchgang 3, Min. 5 | Durchgang 3, Min. 5 (31 Min.) |
| 5 | Kristall-Pack | 2'000'000 Münzen | 8 | 20 | 3 | Eiszeit I | 112 | Durchgang 4, Min. 15 | Durchgang 4, Min. 15 (1 Std.) |
| 6 | Vulkan-Pack | 4'000'000 Münzen | 10 | 30 | 4 | Eiszeit II | 119 | Durchgang 5, Min. 16 | Durchgang 5, Min. 16 (1,5 Std.) |
| 7 | Meteor-Pack | 12'000'000 Münzen | 12 | 50 | 5 | Eiszeit III | 124 | Durchgang 6, Min. 41 | Durchgang 6, Min. 41 (2,5 Std.) |
| Spezial | Kleines Fossil-Pack | 250 Fossilien | 3 | 100 | 2 | wählbar | – | – | – |
| Spezial | Grosses Fossil-Pack | 1'200 Fossilien | 5 | 400 | 3 | wählbar | – | – | – |
| Spezial | Mega-Fossil-Pack | 5'000 Fossilien | 10 | 1'000 | 5 | wählbar | – | – | – |

Mit und ohne Pack-Käufe (Kurz, Rebirth, sonst gleich). Mythisch/Secret = Wahrscheinlichkeit, mindestens eine Karte gezogen oder aus Packs zu haben. Die Siegquote im Modell ist fest: Packs verkürzen die Durchgänge hier nicht.

| nach | Packs geöffnet | Rebirths ohne / mit | Pet-Münzen/s ohne / mit | Mythisch ohne / mit | Secret ohne / mit |
|---|---|---|---|---|---|
| 15 Min. | 8 | 1 / 1 | 81 / 98 | 7 % / 9 % | 0 % / 0 % |
| 1 Std. | 58 | 3 / 3 | 492 / 921 | 52 % / 81 % | 1 % / 3 % |
| 3 Std. | 99 | 6 / 6 | 2'195 / 3'349 | 100 % / 100 % | 13 % / 30 % |
| 10 Std. | 171 | 11 / 11 | 9'702 / 16'369 | 100 % / 100 % | 73 % / 95 % |

Münzen für Packs insgesamt im Lauf: 86'268'035'054.

### Saison-Pass

50 Stufen, 9'900 Pass-XP, Saison 56 Tage, Ø 32,5 Pass-XP pro Kampf (also 305 Kämpfe für Stufe 50).

| Spielertyp | Stufe am Saisonende | Stufe 50 erreicht nach |
|---|---|---|
| Kurz | 50 von 50 | Tag 51 |
| Normal | 50 von 50 | Tag 13 |
| Hardcore | 50 von 50 | Tag 5 |

### Engpässe und Hinweise (automatisch erkannt)

- **Inventar:** 100 Plätze reichen beim Dauerziehen für 4,2 Min.; 124 Arten plus 50 Hybride (174) passen nur mit Gamepass (250 Plätze) gleichzeitig hinein.
- **Kurz:** Lexikon nach 90 Tagen 121 von 124 Arten, Hybride 29,7 von 50.
- **Normal:** Lexikon nach 90 Tagen 122 von 124 Arten, Hybride 32,3 von 50.
- **Hardcore:** Lexikon nach 90 Tagen 124 von 124 Arten, Hybride 36,5 von 50.
- **Lexikon:** Hybride haben nie eine Variante (Labor setzt `None`) und zählen darum nur einen Platz. 124 × 7 + 50 = 918 Plätze, 100 % ist erreichbar.
- **Nachtrag 14.12.2026 (Hybride 51–100):** Die Zahlen dieses Abschnitts sind vom Stand mit 50 Hybriden. Jetzt 124 × 7 + 100 = 968 Plätze; 124 Arten plus 100 Hybride (224) passen mit Gamepass (250 Plätze) knapp gleichzeitig hinein. Die Simulation ist nicht neu gelaufen.

Chancen bei typischen Glückswerten (ohne Serie, Pack-Faktor 1):

- Glück 1: Episch 1 zu 50, Legendär 1 zu 5'000, Mythisch 1 zu 3'000'000, Secret 1 zu 150'000'000
- Glück 1 + 1 Sieg (1'001): Episch 1 zu 20, Legendär 1 zu 143, Mythisch 1 zu 2'997, Secret 1 zu 149'850
- Glück 100: Episch 1 zu 20, Legendär 1 zu 143, Mythisch 1 zu 30'000, Secret 1 zu 1'500'000
- Deckel 1'501: Episch 1 zu 20, Legendär 1 zu 143, Mythisch 1 zu 1'999, Secret 1 zu 99'933
- Deckel × Trank × 2× Glück: Episch 1 zu 20, Legendär 1 zu 143, Mythisch 1 zu 500, Secret 1 zu 24'983

### Sensitivität (Kurz, ohne Käufe)

| Variante | Episch | Legendär | Mythisch | Secret | Rainbow | Glück-Deckel | erster Hybrid | Mega-Pack leistbar |
|---|---|---|---|---|---|---|---|---|
| Standard (wie oben) | 1 Min. (Tag 1) | 10 Min. (Tag 1) | 1,5 Std. (Tag 3) | 45,1 Std. (Tag 91) | 7,3 Std. (Tag 15) | 8 Min. (Tag 1) | 6 Min. (Tag 1) | 5,6 Std. (Tag 12) |
| ohne Spielzeit-Belohnungen | 1 Min. (Tag 1) | 10 Min. (Tag 1) | 1,9 Std. (Tag 4) | 59,8 Std. (Tag 120) | 7,3 Std. (Tag 15) | 8 Min. (Tag 1) | 6 Min. (Tag 1) | 6,3 Std. (Tag 13) |
| 30 % Ziehen, 70 % Kämpfen | 2 Min. (Tag 1) | 17 Min. (Tag 1) | 2,3 Std. (Tag 5) | 74,3 Std. (Tag 149) | 12,2 Std. (Tag 25) | 8 Min. (Tag 1) | 8 Min. (Tag 1) | 4,2 Std. (Tag 9) |
| 70 % Ziehen, 30 % Kämpfen | 1 Min. (Tag 1) | 7 Min. (Tag 1) | 1,1 Std. (Tag 3) | 33,1 Std. (Tag 67) | 5,2 Std. (Tag 11) | 8 Min. (Tag 1) | 6 Min. (Tag 1) | 8,7 Std. (Tag 18) |
| Siegquote 40 % (schwächerer Spieler) | 1 Min. (Tag 1) | 10 Min. (Tag 1) | 1,5 Std. (Tag 3) | 46 Std. (Tag 92) | 7,3 Std. (Tag 15) | 9 Min. (Tag 1) | 5 Min. (Tag 1) | 6,2 Std. (Tag 13) |
| Legendär-Doppelte auch verkaufen | 1 Min. (Tag 1) | 10 Min. (Tag 1) | 1,5 Std. (Tag 3) | 45,1 Std. (Tag 91) | 7,3 Std. (Tag 15) | 8 Min. (Tag 1) | 6 Min. (Tag 1) | 5,6 Std. (Tag 12) |

<!-- SIM:END -->

## 15. Fast-paced (Designer-Entscheid 07.12.2026)

Auftrag: Das Spiel soll sich für einen typischen Roblox-Spieler mit **30 Min. pro Tag** schnell anfühlen. Der Spielertyp
„Kurz (30 Min./Tag, Roblox-typisch)" ist jetzt der Haupttyp der Simulation (Abschnitt 14). Alle Zahlen hier stammen aus
`python -I tools/sim/progression.py` (ohne Käufe, mit Spielzeit-Belohnungen) und `python -I tools/sim/audit.py`.
Nichts davon ist in Studio getestet.

### 15.1 Ziel-Kurve und Ergebnis

| Ziel | Vorgabe (Kurz) | Kurz | Normal (2 Std.) | Hardcore (6 Std.) |
|---|---|---|---|---|
| Episch gezogen | 2–3 Min. | 2 Min. | 2 Min. | 2 Min. |
| Legendär gezogen | 10–15 Min. | 12 Min. | 12 Min. | 12 Min. |
| Mythisch gezogen | 2–4 Std. | 2,7 Std. (Tag 6) | 3,6 Std. (Tag 2) | 4,3 Std. (Tag 1) |
| Secret gezogen | 20–40 Std. | 36,8 Std. (Tag 74) | 59,9 Std. (Tag 30) | 76,4 Std. (Tag 13) |
| Rainbow gezogen | 5–10 Std. | 7,3 Std. (Tag 15) | 7,3 Std. (Tag 4) | 7,3 Std. (Tag 2) |
| Level-Ups im ersten Kampf | mehrere | Sieg: Level 1 → 12, Niederlage: → 5 | gleich | gleich |
| Level 100 | ca. 1 Woche | 3,6 Std. (Tag 8) | Tag 2 | Tag 1 |
| Level 999 | Grenze bleibt | nie (≈ 3 Jahre) | Tag 284 | Tag 95 |
| Glück-Deckel 1'500 | 1–2 Wochen | Tag 11 | Tag 3 | Tag 1 |
| erster Hybrid | 1. Sitzung | 7 Min. (mit Welten-Sperre seit Rebirth 07.12.2026: 18 Min., Abschnitt 16.4) | 7 Min. | 7 Min. |
| Kleines Pack (250) leistbar | 1–2 Sitzungen | 21 Min. (Tag 1) | Tag 1 | Tag 1 |
| Mega-Pack (5'000) leistbar | ca. 1 Woche | Tag 5 (wer spart), ca. Tag 10 mit Fusionen | Tag 2 | Tag 1 |

Normal und Hardcore brauchen für Mythisch und Secret **mehr Spielstunden** als Kurz, weil die Spielzeit-Belohnungen
(Trank, Zeit-Boost, Gratis-Dinos) pro Tag kommen und bei 30 Min. einen grösseren Anteil der Spielzeit abdecken.
In Kalendertagen sind sie trotzdem schneller.

### 15.2 Geänderte Werte

| Datei | Wert | vorher | neu |
|---|---|---|---|
| `Config/Rarities.luau` | `oneIn` Ungewöhnlich / Selten / Episch / Legendär / Mythisch / Secret | 10 / 100 / 5'000 / 300'000 / 300 Mio. / 3 Mrd. | 5 / 20 / 50 / 5'000 / 3 Mio. / 150 Mio. |
| `Config/Luck.luau` | `rarityExponent` Legendär / Mythisch / Secret | 0,72 / 0,8 / 0,7 | 1 / 1 / 1 (Ungewöhnlich 0,5, Selten 0,6, Episch 0,7 unverändert) |
| `Config/Luck.luau` | `rarityMaxProbability` Episch / Legendär / Mythisch / Secret | 0,10 / 0,02 / 0,001 / 0,0001 | 0,05 / 0,007 / 0,01 / 0,001 (Summe aller Deckel 0,618) |
| `Config/Luck.luau` | `luckPerWin` | 1 | 50 |
| `Config/Luck.luau` | `maxEarnedLuck` (= `Luck.capFor(0)`) | 5'000 | 1'500 |
| `Config/Luck.luau` | `Luck.capFor(rebirths)`, `capPerRebirth` | – | neu: Deckel = maxEarnedLuck × (1 + capPerRebirth × Rebirths), capPerRebirth 1 (Haken, kein Rebirth-System gebaut); Rebirth 07.12.2026: 0,25 (Abschnitt 16) |
| `Config/Variants.luau` | `oneIn` Gold / Diamant / Schatten / Neon / Galaxie / Rainbow | 25 / 100 / 400 / 1'500 / 6'000 / 25'000 | 10 / 30 / 100 / 400 / 1'500 / 6'000 |
| `Config/Leveling.luau` | `xpCurve` base / growth / exponent | 25 / 0,15 / 1,3 | 10 / 0,12 / 1,34 (bis Level 100: 3'365 statt 4'990 XP; bis 999: 544'597 statt 540'702 XP) |
| `Config/Economy.luau` | Pack-Preise Klein / Gross / Mega | 600 / 2'500 / 10'000 | 250 / 1'200 / 5'000 (Glück ×100 / ×400 / ×1'000 unverändert) |
| `Config/Economy.luau` | Fusionskosten | `fusionCost` = 250 für alles | `fusionCostByRarity` nach dem selteneren Elternteil: 25 / 50 / 100 / 200 / 400 / 1'000 / 2'500 |
| `Config/Lab.luau` | `Lab.getCost` | `getCost()` | `getCost(rarityA, rarityB)` × `costMultiplier` (Event-Haken bleibt), neu `getCostTable()` |
| `Config/PlaytimeRewards.luau` | Spielzeit-Belohnungen | – | neu: 3 Min. Seltener Dino, 5 Min. Glückstrank 30 Min., 10 Min. Epischer Dino, 15 Min. 100 Fossilien, 20 Min. 2× Glück 15 Min., 25 Min. 300 Fossilien, 30 Min. Legendärer Dino (Doku `docs/systeme/PlaytimeRewards.md`) |
| `Data/Balance.luau` | `HybridStatFactor` | – | neu 1,165 (HP/A/V aller Hybride) |
| `Data/Balance.luau` | `HybridStrengthFactor` (Ersatzwert) | 1,04 | 1,2; normal rechnet `Balance.hybridStrengthFactor(id)` pro Hybrid |
| `Config/Matchmaking.luau` | `bot.maxSlotDeviation` | – | neu 0,03 |
| `Data/HybridStats.luau` | Seltenheit, Werte, power und Parameter der Hybride | höchstens Legendär | seltenerer Elternteil, hochgerechnet (Abschnitt 15.5) |

Nicht geändert: Verkaufspreise (`Economy.sellPrice`, Vorgabe), Fossilien und XP pro Kampf, Serien-Glück,
Trank-Faktor, Begleiter-Glück und -Deckel, Pack-Glück.

### 15.3 Begründung der Hebel

- **Exponent 1 für Legendär, Mythisch, Secret.** „Doppeltes Glück = doppelte Chance" ist für Spieler lesbar, und
  `oneIn` legt die Zeiten direkt fest. Mit Exponent < 1 hätten die Basis-Chancen viel kleiner bleiben müssen, und
  Glück hätte kaum gewirkt.
- **Episch und Legendär über die Deckel.** Ab dem ersten Sieg (Glück 51) liegen Episch (1 zu 20) und Legendär
  (1 zu 143) an ihren Deckeln. Die Deckel bestimmen also die Zeiten (2 bzw. 12 Min.). Vor dem ersten Sieg gelten 1 zu 50
  und 1 zu 5'000. Darum **lohnt sich der erste Kampf sofort**: ohne Sieg wäre Legendär 35-mal seltener.
- **Mythisch 1 zu 3 Mio. und Secret 1 zu 150 Mio.** wirken mit dem Glück. Bei Glück 1'300–2'000 (Kurz Tag 7–30) ist
  Mythisch 1 zu 1'500–2'300 pro Karte, Secret 1 zu 75'000–115'000. Dazu kommen täglich 30 Min. Trank (×2) und 15 Min.
  2× Glück (×2) aus den Spielzeit-Belohnungen. Ohne diese Belohnungen: Mythisch 4,4 Std., Secret 87,5 Std.
  (Sensitivität in Abschnitt 14). Sie sind also Teil der Ziel-Kurve.
- **Glück pro Sieg 50, Deckel 1'500.** Kurz spielt etwa 6 Kämpfe pro Tag, gewinnt 3 und bekommt so 150 Glück pro Tag.
  Den Deckel erreicht er an Tag 11 (Ziel 1–2 Wochen). Wer mehr kämpft (30 % Ziehen, 70 % Kämpfen), erreicht ihn an
  Tag 8; wer fast nur zieht (70 / 30), an Tag 17. **Der Deckel bleibt** und wird immer über `Luck.capFor(rebirths)`
  gelesen (`Luck.getEarnedLuck`, `Luck.compute`, Anzeige in `DrawService`). Ein späteres Rebirth-System übergibt die
  Anzahl Rebirths; jeder Rebirth hebt den Deckel um 1'500 (`capPerRebirth` = 1). Rebirth-System 07.12.2026: +375 pro
  Rebirth (`capPerRebirth` = 0,25) und Faktor 1 + 0,5 × Rebirths auf Siege und Begleiter (Abschnitt 16).
- **Varianten** sind vom Glück unabhängig. Rainbow 1 zu 6'000 ergibt bei 1'133 Karten pro Stunde am Portal 7,3 Std.
  (Ziel 5–10 Std.). Die anderen Varianten sind im gleichen Verhältnis billiger geworden.
- **XP-Kurve.** Kleinere Grund-XP (10 statt 25) machen die ersten Level sehr schnell: Ein Sieg (120 XP) bringt einen
  neuen Dino von Level 1 auf Level 12. Level 100 nach 42 Kämpfen (Kurz: Tag 8). Der grössere Exponent hält die
  Gesamt-XP bis 999 etwa gleich (544'597), Level 999 bleibt ein Langzeitziel.
- **Packs.** Die Preise sind auf die Ziele gesetzt: Das Kleine Pack ist dank der Spielzeit-Fossilien (100 nach 15 Min.,
  300 nach 25 Min.) in der ersten Sitzung leistbar. Das Mega-Pack kostet etwa 5 Tage Fossilien eines Kurz-Spielers
  (Einnahmen Tag 1: 6 aus Siegen, 294 aus Verkauf, 400 aus Spielzeit; Tag 30: 6 / 756 / 400).
- **Fusion.** „Ein bisschen" Zweitwährung: Die Kosten bremsen nie. Der erste Hybrid je Stufe kommt bei Kurz mit
  Gewöhnlich nach 7 Min., Selten 15 Min., Episch 25 Min., Legendär Tag 7, Mythisch Tag 7, Secret Tag 72. Ab Legendär
  begrenzt das Ziehen der passenden Eltern, nicht der Preis (Kurz hat an Tag 7 rund 3'500 Fossilien).
- **Simulation.** Neu: Spielertyp Kurz, Spielzeit-Belohnungen (Trank, Zeit-Boost, Gratis-Dinos, Fossilien),
  Fusionskosten nach Seltenheit, Zeiten in Minuten/Stunden, Tabelle „Ziel-Kurve". Verkauft werden jetzt nur Doppelte
  (vorher jede gezogene Episch-Karte); dadurch sind die Verkaufs-Einnahmen der ersten Tage realistischer.

### 15.4 Offene Punkte (Designer)

1. **Packs an den Deckeln.** Ab Glück ca. 300 (Kurz Tag 1) liegt jede Pack-Karte am Mythisch-Deckel (1 %), ab Glück
   1'500 (Kurz ca. Tag 8) auch am Secret-Deckel (0,1 %). Dann zählt nur noch der Preis pro Karte: 83 / 240 / 500 Fossilien. Das Kleine Pack ist pro Fossil das beste.
   Ein Mega-Pack ist am Deckel so viel wert wie 11 Min. (Mythisch) bzw. 53 Min. (Secret) Gratis-Ziehen und kostet
   2,2 Std. Fossilien-Verdienst. Möglichkeiten: (a) so lassen (kleines Pack = Alltags-Pack); (b) mehr Karten im Mega-Pack;
   (c) eigener, höherer Deckel für Pack-Karten (z. B. Faktor pro Pack in `Luck.rarityProbabilities`).
   **Gelöst 08.12.2026 (Welle B):** Variante (c), `capMultiplier` je Pack (Klein ×2, Gross ×3, Mega ×5), Abschnitt 19.1.
2. **Legendär wird häufig.** Am Deckel (1 zu 143) zieht ein Spieler am Portal etwa 8 Legendäre pro Stunde.
   `Rarities.serverAnnouncement` ist für Legendär an: Auf einem vollen Server gibt es dann etwa jede Minute eine
   Ansage. STUDIO-TEST; eventuell Ansage erst ab Mythisch.
3. **Fossilien-Überschuss später.** Ohne Käufe hat Kurz am Tag 30 rund 25'600 Fossilien, am Tag 90 rund 91'400.
   Weitere Ausgaben (z. B. Rebirth, Abschnitt 13.3) fehlen noch. **Gelöst 07.12.2026:** Der Rebirth-Preis bindet den
   Überschuss (Kurz mit Rebirth Tag 90: rund 1'550 Fossilien, Abschnitt 16.3).
4. **Hybrid gegen hochgelevelten Elternteil.** Ein neuer Hybrid (Level 1) ist etwa so stark wie sein stärkerer
   Elternteil auf Level 33–47. Die Labor-Vorschau warnt, wenn ein Elternteil jetzt stärker ist (Abschnitt 15.5).
5. **Zahlende Spieler.** Mit Glück-Deckel, vollen Begleitern, 2× Glück, Trank sowie Triple und Fast Open (G ≈ 10'000,
   10'800 Karten/Std.) kommt Secret rechnerisch nach 1,4 Std. Dauerziehen, Mythisch alle 1,7 Min. (`docs/systeme/Draw.md` 3).
   Das ist etwa 40-mal schneller als ein Kurz-Spieler ohne Käufe. Designer-Entscheid, ob das so gewollt ist.
6. **Modell-Annahmen.** Erwartungswerte, eine Sitzung pro Tag, Spielzeit-Belohnungen sofort abgeholt, 50 % Siege.
   Glück wächst im Modell schon während des ersten Kampfes; die ersten 2–3 Minuten sind daher etwas optimistisch.

### 15.5 Hybride viel stärker (Designer-Präzisierung)

Vorgabe: „zahlt ein bisschen von der Zweitwährung und kriegt einen stärkeren – der sollte natürlich viel stärker sein",
Ziel ×1,5 bis ×2 gegen den stärkeren Elternteil auf gleichem Level.

- **Regel:** Seltenheit = seltenerer Elternteil, auch Mythisch und Secret. Vorlage wie bisher (Durchschnitt der
  Eltern-Vorlagen mit `shape`, auf die neue Seltenheit hochgerechnet wie Dreadnokylus), dann HP, Angriff und
  Verteidigung × `Balance.HybridStatFactor` = 1,165. Tempo bleibt (Taktgrenzen). `power` = Grundstärke der neuen
  Stufe − Effekt-Kosten + 0,1; Spezial-Parameter nach der Stufenformel.
- **Ergebnis (`audit.py`, Abschnitt „Hybride gegen ihre Eltern"):** Faktor Kampfwert Hybrid / stärkerer Elternteil
  min ×1,56 (Troodactyl), Median ×1,71, max ×1,85 (Dreadnokylus). Kein Hybrid ist schwächer als ein Elternteil.
  Kampfdauer Hybrid gegen Hybrid: Episch 29,7 s, Mythisch 23,4 s, Secret 23,8 s pro Duell (normale Dinos 30,4 / 27,1 /
  30,6 s); 3 gegen 3 bleibt bei 62–80 s.
- **Matchmaking fair:** Der Stärkewert rechnet pro Hybrid `Balance.hybridStrengthFactor(id)` = (Kampfwert / Median
  der normalen Dinos gleicher Seltenheit)^(1/3) = 1,170–1,226 (Median 1,195; Ersatzwert 1,2). Bots bauen ihr Team
  slotweise mit derselben Formel (`MatchmakingService/BotTeam.luau`, Abweichung pro Slot höchstens 3 %,
  `bot.maxSlotDeviation`). Details `docs/systeme/Matchmaking.md`.
- **Labor:** In der Lobby steht das DNA-Labor als Zone (`Config/Lobby.luau`, Zone `Lab`, „DNA-Labor"); Betreten öffnet
  das Fenster (`MenuController`, `ZONE_HANDLERS.Lab`), dazu der HUD-Knopf. Das Fenster zeigt oben die Kosten je
  Seltenheit. Die Vorschau zeigt vor dem Fusionieren Kosten, Kampfwert beider Eltern (so wie sie sind) und des
  Hybrids sowie den Faktor („Der Hybrid ist ×1,7 so stark wie …"). Ist ein Elternteil durch sein Level jetzt stärker,
  steht dort eine Warnung und der Faktor auf gleichem Level. Derselbe Satz steht im Bestätigungs-Dialog.

## 16. Rebirth und Welten (Designer-Entscheid 07.12.2026)

**Überholt durch Abschnitt 17 (mega fast-paced 08.12.2026):** Schwellen, Faktor, Deckel, Preis und Bestätigung.
Der Abschnitt bleibt als Begründung des ersten Entwurfs.

Auftrag: Ein Rebirth für das ganze Konto, Welten (Portale) öffnen sich nacheinander über Glück, die Belohnung ist
NUR Glück. Regeln, Ablauf, Netzwerk und Datenverlust-Schutz: `docs/systeme/Rebirth.md`. Konfiguration:
`Config/Rebirth.luau`, `Config/Worlds.luau`, `Config/Luck.luau` (`capPerRebirth`, `getRebirthMultiplier`,
`winsForCap`). Alle Zahlen aus `python -I tools/sim/progression.py` (Abschnitt 14, Tabellen „Ziel-Kurve" und
„Rebirth und Welten"). Nichts davon ist in Studio getestet.

### 16.1 Glück-Modell (Auslegung des Designer-Entscheids)

- **Rebirth-Faktor F = 1 + 0,5 × Rebirths** wirkt dauerhaft auf das **Glück aus Siegen** (jeder Sieg zählt
  50 × F) und auf das **Begleiter-Glück** (× F). Die Basis (1) und die Zeit-Boni (Serie, Gamepass, Trank, Event)
  bleiben ohne Faktor. Formel: `erspielt = min(Glücks-Siege × 50 × F, Luck.capFor(r))`,
  `Gesamtglück = (1 + erspielt + Begleiter × F) × Serie × Gamepass × Trank × Event`.
- **Deckel** `Luck.capFor(r) = 1'500 × (1 + 0,25 × r)`: 1'500 / 1'875 / 2'250 / 2'625 / 3'000 ...
  (`capPerRebirth` 1 → 0,25).
- **Warum so und nicht „F × Gesamtglück":** Die Rebirth-Bedingung ist „Deckel erreicht". Der Deckel wird in Siegen
  gemessen (`capFor / 50`). Ein Faktor nur auf dem Gesamtglück würde die Ziehchancen verbessern, aber keinen
  Durchgang verkürzen; mit steigendem Deckel würde jeder Durchgang sogar länger. Mit F auf den Siegen braucht ein
  Durchgang `capFor(r) / (50 × F)` Siege: **30 / 25 / 23 / 21 / 20 / 20 ... → 15**. Darum muss `capPerRebirth`
  kleiner als 0,5 bleiben.
- **Alternative für den Designer:** `capPerRebirth` = 0,5. Dann ist das Glück am Deckel genau F-mal so hoch wie im
  ersten Durchgang, aber jeder Durchgang braucht wieder 30 Siege (nicht schneller).
- **Shop-Ausbau 08.12.2026 (Designer-Vorgabe "prozentual stapeln"):** F ist zusätzlich ein Faktor im Produkt:
  `Gesamtglück = (1 + erspielt + Begleiter) × Serie × F × Pass × Gratis-Boost × Trank × Max-Glück × Server × Event`
  (`Luck.stacking`). Das Tempo bis zum Deckel bleibt `50 × F` pro Sieg; vor dem Deckel wirkt F dadurch doppelt
  (offen für die Umstellung von F). Die Simulation rechnet so (Tabellen unten neu erzeugt).
- **Welten-Glück** = das dauerhafte Glück (`Luck.compute(...).permanent`, seit 08.12.2026 = (1 + erspielt + Begleiter) × F), ohne Serie,
  Gamepass, Trank, Zeit-Boost und Event (`Worlds.countTemporaryBoosts = false`). Eine Welt soll nicht durch einen
  15-Minuten-Boost oder einen Kauf aufgehen.

### 16.2 Gewählte Werte

| Datei | Wert | neu |
|---|---|---|
| `Config/Worlds.luau` | `thresholds` (Welten-Glück) | Trias 0, Jura 150, Kreide 550, Eiszeit 1'100 |
| `Config/Luck.luau` | `capPerRebirth` | 1 (ohne Wirkung) → 0,25 |
| `Config/Rebirth.luau` | `luckFactorPerRebirth` | 0,5 (Designer) |
| `Config/Rebirth.luau` | `price` (Fossilien) | 5'000 × (1 + 0,1 × r): 5'000 / 5'500 / 6'000 / 6'500 / 7'000 ... (+500 pro Rebirth, gerundet auf 500) |
| `Config/Rebirth.luau` | `requiredWorld` | Eiszeit |
| `Config/Rebirth.luau` | `trophyCounts` | 1–10, 15, 20, 25, 30, 40, 50, 75, 100, 150, 200, 250, 500, 999 (`Rebirth_<n>`) |
| `Config/Rebirth.luau` | `confirm` | Halten 2 s, Token 30 s, Mindestabstand 5 s |
| `Config/Leaderboards.luau` | neue Liste | „Meiste Rebirths", `DinoLB_Rebirths_v1` |

### 16.3 Ergebnis (Simulation, ohne Käufe)

| Ziel | Vorgabe (Kurz) | Kurz | Normal | Hardcore |
|---|---|---|---|---|
| Jura offen (1. Durchgang) | nach ca. der 1. Sitzung | 16 Min. (Tag 1) | 16 Min. | 16 Min. |
| Kreide offen | Tag 2–3 | 1,4 Std. (Tag 3) | Tag 1 | Tag 1 |
| Eiszeit offen | Tag 5–7 | 3 Std. (Tag 6) | Tag 2 | Tag 1 |
| 1. Rebirth | 1–2 Wochen | 5 Std. (Tag 10) | Tag 3 | Tag 1 |
| 2. / 3. / 5. Rebirth | schneller | Tag 19 / 26 / 40 | Tag 5 / 7 / 11 | Tag 2 / 3 / 4 |
| Dauer Durchgang 1 / 2 / 3 / 5 | jeder kürzer | 10 / 8,3 / 7,5 / 6,7 Tage | 2,5 / 2,1 / 1,9 / 2,4 Tage | 0,8 / 0,7 / 0,7 / 0,8 Tage |
| Eiszeit offen im 2. / 3. / 5. Durchgang | – | 1,9 / 1,3 / 0,75 Std. | 1,9 / 1,3 / 0,9 Std. | 1,9 / 1,4 / 0,8 Std. |
| Rebirths bis Tag 30 / 90 / 365 | – | 3 / 11 / 31 | 11 / 25 / 60 | 23 / 46 / 104 |
| Fossilien Tag 90 mit / ohne Rebirth | Überschuss binden | 1'554 / 91'453 | 5'615 / 294'511 | 19'374 / 838'485 |
| Legendär im Durchgang 1 / 3 | – | 12 / 10 Min. | 12 / 12 Min. | 12 / 11 Min. |
| Mythisch im Durchgang 1 / 3 | – | 2,7 / 1,7 Std. | 3,6 / 2,1 Std. | 4,3 / 2,9 Std. |
| Secret im Durchgang 1 / 3 | – | nicht im Durchgang (5 / 3,8 Std. lang) | nicht im Durchgang | nicht im Durchgang |
| erstes Secret überhaupt mit / ohne Rebirth | – | 32,6 / 36,8 Std. | 42,3 / 59,9 Std. | 48,5 / 76,4 Std. |

- **Kurz** ist bis zum 5. Rebirth durch den Deckel begrenzt: Jeder Durchgang ist kürzer. Danach bindet der steigende
  Preis (Kurz verdient etwa 1'000 Fossilien pro Tag): Durchgang 6–8 dauern 7 / 7,3 / 8 Tage.
- **Normal und Hardcore** sind fast nur durch den Deckel begrenzt (5 Std. Spielzeit für den ersten Durchgang,
  danach 4 Std. und weniger). Hardcore macht etwa einen Rebirth pro Tag.
- **Secret** fällt in keinem Durchgang vor dem nächsten Rebirth (Median); der Rebirth bringt das erste Secret über
  alle Durchgänge aber früher (höheres Glück im Schnitt).
- **Preis-Varianten** (Kurz, Rebirth-Tage): +1'000 pro Rebirth (linear 0,2): Durchgang 5 dauert 8,3 Tage (länger als 4);
  Wachstum ×1,1 pro Rebirth: ähnlich, Hardcore nur 44 statt 104 Rebirths im ersten Jahr. Gewählt: +500, damit Kurz
  bis zum 5. Rebirth spürbar schneller wird.

### 16.4 Auswirkungen auf bestehende Ziele (Abschnitt 14)

- Die Haupttabellen in Abschnitt 14 rechnen jetzt mit Welten-Sperre, aber ohne Rebirth. Seltenheiten sind vom Portal
  unabhängig: Episch, Legendär, Mythisch, Secret und Varianten bleiben gleich.
- **Erster Hybrid** jetzt 18 Min. statt 7 Min. (nur Trias-Eltern bis Jura offen ist; Ziel „1.–2. Sitzung" erfüllt).
- Lexikon nach 30/90 Tagen praktisch unverändert (bei Kurz sind ab Tag 6 alle Welten offen).
- Nach einem Rebirth fällt die Bestenliste „Seltenste Sammlung" (zählt nur Karten im Besitz). „Höchstes Dino-Level"
  bleibt (`stats.highestLevel`), „Meiste Siege" bleibt.

### 16.5 Offene Punkte (Designer)

1. **Hardcore-Rebirths.** Rund 1 Rebirth pro Tag, 104 im ersten Jahr (Faktor ×53, Deckel 40'500). Die
   Seltenheits-Deckel (Mythisch 1 %, Secret 0,1 %) begrenzen die Wirkung, aber die Bestenliste „Rebirths" wird von
   Vielspielern dominiert. Möglichkeit: Preis mit `growth` > 1 (z. B. 1,03) oder ein Mindestabstand in Tagen.
2. **Kurz ab dem 6. Rebirth.** Der Preis bindet wieder, Durchgänge werden langsam länger (Durchgang 6 / 8 / 10 / 12: 7 / 8 / 8,7 / 9,7 Tage).
   Gewollt (Überschuss binden) oder Preis flacher?
3. **Handel über Welten.** Ein Spieler in Trias kann Eiszeit-Dinos ertauschen (der Handel prüft keine Welten).
   Absichtlich nicht gesperrt; Designer-Entscheid.
4. **Bot-Teams** nutzen weiter alle Dinos (Stärke-Abgleich über den Kampfwert, nicht über Welten).
5. **Begleiter × Faktor.** Mit vielen Rebirths wächst das Begleiter-Glück über den Begleiter-Deckel (1'000) hinaus
   (Deckel gilt vor dem Faktor). Gewollt, weil „dauerhafter Faktor auf das Glück"; sonst Faktor nur auf Siege.
6. **Bestehende Spielstände:** Beim ersten Laden öffnen sich alle Welten, deren Schwelle das Welten-Glück erreicht.
   Wer weniger als 150 Welten-Glück hat, verliert den Zugang zu Jura bis Eiszeit, bis er sie neu erreicht.

## 17. Mega fast-paced (Designer-Vorgabe 08.12.2026)

Vorgabe (Kurz = 30 Min./Tag, ohne Käufe): Jura ca. Min. 2–3, Kreide ca. 5–7, Eiszeit ca. 9–11, 1. Rebirth nach
höchstens 15 Min., 2. nach weiteren ~15–20, 3. nach weiteren ~20–25, danach langsam länger (+5 Min. pro Rebirth) bis
ca. 60–90 Min.; nach 1 Std. 3 Rebirths, mehrere Legendär, Mythisch in Reichweite, erste Hybride; erstes Secret nach
ca. 5–10 Std.; 12 Etappen (4 Welten × I/II/III), Eiszeit III ca. Min. 11–13. Simulation: Abschnitt 14
(„Rebirth und Etappen (mega fast-paced)“), erzeugt mit `python -I tools/sim/progression.py --write-doc`.

### 17.1 Glück stapelt prozentual, F wirkt genau einmal

- `Rebirth.getLuckFactor(r) = 1,25^r` (`luckFactorPerRebirth` 0,25; Vorgabe „Start 0,5, lieber kleiner“). 0,5 hätte
  nach 10 Rebirths ×58 ergeben und Secret schon nach wenigen Stunden an den Deckel gebracht; 0,25 gibt ×9,3 nach 10
  und ×87 nach 20.
- Vorher wirkte F zweimal: als Tempo der Siege (`50 × F` pro Sieg in `getEarnedLuck`) und als Faktor im Produkt.
  Jetzt zählt `Luck.getEarnedLuck` ohne F; F steht nur noch im Produkt von `Luck.compute`. Das Tempo bis zum Deckel
  ist darum in jedem Durchgang gleich (Glück pro Spielminute), die Länge eines Durchgangs folgt nur dem Deckel.
- `Luck.capFor(r) = 1'500 × min(1,2^r, 5)`: wächst prozentual (+20 % pro Rebirth) und hört bei ×5 (7'500, ab
  Rebirth 9) auf. Damit wachsen die Durchgänge von 15 auf ca. 63 Min. und bleiben dann gleich (Vorgabe 60–90).
- Der Deckel pro Karte (`rarityMaxProbability`) bleibt das Werkzeug gegen unendliches Glück. Secret 0,001 ->
  0,00025: ohne Senkung läge Secret nach ~15 Rebirths bei 1 zu 1'000 pro Zug (rund 1 Secret pro 2 Std. Spielzeit);
  jetzt höchstens 1 zu 4'000 (rund 1 pro 7 Std.). Die Anzeige hängt bei Seltenheiten am Deckel „(Höchstwert)“ an
  (`Luck.formatOneIn(p, capped)`, Feld `capped` in den Chancen).

### 17.2 Glück aus Siegen UND Zügen, Schwellen relativ zum Deckel

- In 15 Min. gibt es nur etwa 3 Kämpfe (150 s pro Kampf, halbe Zeit am Portal). Darum zählt jetzt auch jeder Zug:
  `luckPerDraw` = 10 (ca. 9,4 Züge pro Spielminute bei halber Zeit am Portal = ~94 Glück/Min.) und `luckPerWin` =
  250 (0,1 Siege/Min. = ~25 Glück/Min.). Zusammen ~120 Welten-Glück pro Minute: Deckel 1'500 nach ~12,5 Min.
  Packs zählen nicht (sonst kauft man sich durch die Welten), Triple Open zählt einmal pro Zug.
- Ziehtempo unverändert (3 s, Fast Open 1 s): es ist schon an der Grenze dessen, was man mitliest.
- Etappen-Schwelle = Anteil × Deckel(r) × F(r) (`Worlds.getThreshold(id, r)`), auf 2 gültige Stellen gerundet. Weil
  Welten-Glück und Schwelle beide mit F und dem Deckel skalieren, öffnen die Etappen in jedem Durchgang in derselben
  Reihenfolge und zum gleichen Anteil des Durchgangs. Anteile 0,06 … 0,95 aus der Simulation (Tabelle in
  `Config/Worlds.luau`). Eiszeit III bei 0,95 heisst: kurz vor dem Deckel, der Rebirth folgt dann über den Preis.

### 17.3 Etappen: Aufteilung, Leihen, Bonus

- Aufteilung je Welt und Seltenheit nach dem Grund-Kampfwert (Level 1, `tools/sim/audit.py` = `Data.getCombatRating`):
  3 und mehr Arten in Drittel (Rest in die unteren Etappen), 2 Arten in I und III, 1 Art in I. So ist Etappe I immer
  die schwächste, III die stärkste.
- **Entscheid Leihen:** Fehlt einer Etappe eine Seltenheit (Trias hat z. B. nur einen Secret), leiht sie die Art(en)
  der nächstliegenden Etappe derselben Welt (bei gleichem Abstand beide). Gewählt statt „Seltenheit weglassen“, weil
  sonst die Chancen pro Etappe springen würden (leere Stufe fällt auf die nächsthäufigere) und Secret in den meisten
  Etappen unmöglich wäre. Geliehene Arten behalten den Bonus ihrer Heim-Etappe. Keine neuen Tiere oder Modelle.
- Hybride zählen zur höchsten Etappe ihrer Eltern (`Worlds.getHomeStage(id, parents)`).
- **Bonus** II ×1,1, III ×1,25 auf den Kampfwert (Werte HP/Angriff/Verteidigung × Bonus^(1/3) = +3,2 % bzw. +7,7 %,
  etwa 6 bzw. 15 Level). Begründung: Etappe III kommt im Durchgang nur 3–4 Min. nach Etappe I; der Bonus macht den
  Aufstieg im Kampf spürbar, ohne eine Seltenheit zu überholen (nächste Seltenheit ≈ +15 % Werte,
  `Balance.RarityStrength`). Wirkt in `Leveling.getStats`, `BattleService/Fighters` und im Matchmaking-Stärkewert;
  `Data.getCombatRating` bleibt der Grund-Kampfwert (Sortierung, Hybrid-Vergleich, audit.py gleich).
- Prüfung: die Simulation vergleicht die Listen in `Config/Worlds.luau` mit der Regel (Tabelle „Etappen-Aufteilung“
  in Abschnitt 14, Stand: keine Abweichung).

### 17.4 Rebirth-Preis und Fossilien

- Quellen in den ersten 15 Min.: Verkauf doppelter Episch (40), Siege (2), Spielzeit-Belohnung 100 nach 15 Min. Der
  1. Rebirth (150) ist genau nach 15 Min. bezahlbar. Danach `150 × (1 + 0,3·r) × 1,08^r`: 210 / 280 / 360 / 450 /
  550 … 1'300 nach 10. Er bindet den Überschuss (vorher wuchs das Konto ohne Rebirth auf 90'000 bis Tag 90), ist aber
  für Kurz-Spieler fast nie der Engpass (Spielzeit-Fossilien jeden Tag). Vielspieler bekommen die 400 Spielzeit-Fossilien
  nur in der ersten halben Stunde; ihre Durchgänge 3–5 hängen am Preis (25–32 statt 19–27 Min.).
- Rebirth −50 % (Gamepass) und Rebirth-Skip (Produkt) wirken weiter nur auf den Preis.

### 17.5 Ein Druck, Sperren, HUD

- Kein Halten, kein zweiter Dialog: Remote `Rebirth.Request` führt sofort aus. Das Fenster zeigt vorher weiter in Rot,
  was verloren geht. Server-Schutz: Rate-Limit 1/s, Sperre pro Spieler, 5 s Abstand nach einem Rebirth,
  `expectedCount` im Profil-Schritt. Gesperrt bei Kampf, Handel und Ziehung/Auto Open (mit Meldung).
- HUD-Knopf „Rebirth bereit!“ leuchtet, sobald die Bedingungen erfüllt sind (Attribut `RebirthReady`).

### 17.6 Spielzeit-Belohnungen und Gratis-Dinos

- Die Belohnungen (3 / 5 / 10 / 15 / 20 / 25 / 30 Min.) passen zum Tempo: Selten nach 3 Min., Trank nach 5, Episch nach
  10, 100 Fossilien nach 15 (bezahlen den 1. Rebirth), 2× Glück nach 20, 300 Fossilien nach 25, Legendär nach 30.
  Keine Änderung.
- Gratis-Dinos gehen beim Rebirth nicht verloren: noch vorhandene kommen einmal zurück in den Briefkasten und werden
  sofort neu ausgeliefert (Trias-I-Art, Level 1). Sie überleben genau einen Rebirth, sonst würden sich die täglichen
  Gratis-Dinos über Wochen aufstapeln. Dinos, die schon im Briefkasten lagen, bleiben immer (Regeln
  `docs/systeme/Rebirth.md` 1a).

### 17.7 Ergebnis (Simulation, Auszug aus Abschnitt 14)

| Ziel (Kurz, ohne Käufe) | Vorgabe | Ergebnis |
|---|---|---|
| Jura I / Kreide I / Eiszeit I offen | 2–3 / 5–7 / 9–11 Min. | 3 / 6 / 9 Min. |
| Eiszeit III offen | Min. 11–13 | Min. 12 |
| 1. Rebirth | ≤ 15 Min. | 15 Min. (Preis 150, Deckel bei 13 Min.) |
| 2. / 3. Rebirth (Dauer des Durchgangs) | +15–20 / +20–25 Min. | +16 / +19 Min. (Normal +16 / +25) |
| Durchgänge 4–10 | langsam länger bis 60–90 Min. | 22 / 27 / 32 / 38 / 45 / 54 / 60 Min., danach ca. 63 |
| nach 1 Std. | 3 Rebirths, mehrere Legendär, Mythisch in Reichweite, erste Hybride | 3 Rebirths (50 Min.), 4 Legendär gezogen + 3 geschenkt, Mythisch 51 %, 6,8 Hybride |
| erstes Secret | 5–10 Std. | 7,8 Std. (Normal 8,9, Hardcore 9,3; ohne Rebirth 35–73 Std.) |
| nach 10 Std. | noch viel zu tun | 14 Rebirths, Secret zu 63 %, 121 von 124 Arten, 66 Hybride (Kurz) |

Was hat man nach 15 Min. / 1 Std. / 3 Std. / 10 Std. (Kurz): 1 / 3 / 7 / 14 Rebirths; Legendär gezogen 1 / 4 / 12 / 40
(+ geschenkt 0 / 3 / 11 / 39); Mythisch mindestens einer 8 % / 51 % / 100 % / 100 %; Secret 0,2 % / 1,4 % / 12 % / 63 %;
Arten im Lexikon 73 / 104 / 114 / 121. Tabellen für Normal und Hardcore in Abschnitt 14.

## 18. Münzen und Pets (Designer-Entscheid 08.12.2026, Welle A)

Neue Hauptwährung „Münzen“ (Verkauf, Kämpfe, Pets; Rebirth setzt sie auf 0), Fossilien bleiben Zweitwährung. Die
Münzen-Wirtschaft (Verkauf, Kampf, Glück pro Sieg, Auto-Öffner) beschreibt A1 in 18.1–18.5. Die Pets (vorher
„Begleiter“) beschreibt A2 ab 18.6. Werte in `Config/Economy.luau` (`Economy.coins`), Pets zusätzlich
`Config/Companions.luau`, Doku `docs/systeme/Companions.md`.

### 18.1 Münzen: Quellen und Regeln (A1)

- **Quellen:** Verkauf (`InventoryService`), Kämpfe (`BattleService`), Pets (`CompanionService`, A2). **Senke:** in
  Welle A keine (Packs für Münzen kommen in Welle B). Der Rebirth setzt die Münzen auf 0 (`ProfileOps.rebirth`,
  `coinsLost` im Ergebnis), Fossilien, Lexikon und Freischaltungen bleiben.
- **Server-autoritativ:** Münzen ändern sich nur über `Data.addCoins`, `Data.spendCoins` und `Data.exchange`
  (`earnCoins`/`spendCoins`). Der Client bekommt nur Stände (Remote `Inventory.Coins`, Client-State `coins`).
  Profilfeld `coins`: ganze Zahl 0 bis 1e15 (`DataConfig.MaxCoins`, `Migrations.sanitize`).
- **Event-Haken:** `Economy.coins.eventMultiplier` (Verkauf und Kampf) und `Config.Battle.eventRewardMultipliers.coins`
  (nur Kampf). Beide 1 = aus.

### 18.2 Verkaufspreise in Münzen (A1)

| Seltenheit | Gewöhnlich | Ungewöhnlich | Selten | Episch | Legendär | Mythisch | Secret |
|---|---|---|---|---|---|---|---|
| Münzen (`Economy.coins.sellPrice`) | 5 | 20 | 80 | 300 | 2'500 | 50'000 | 1'000'000 |
| vorher Fossilien | 0 | 0 | 0 | 40 | 200 | 1'200 | 8'000 |

- Variante Gold ×2, Diamond ×4, Shadow ×8, Neon ×15, Galaxy ×30, Rainbow ×60 (wie vorher), Hybrid ×2.
- **Stark gestaffelt** (Vorgabe): je Stufe ×4 bis ×20. Unten klein, damit das Dauerziehen nicht die Wirtschaft trägt
  (Verkauf der Doppelten bis Episch: ca. 250–550 Münzen pro Minute). Oben gross, damit eine verkaufte seltene Karte
  ein Ereignis ist (ein Mythisch = 25 Siege). Gewöhnlich bis Selten bringen jetzt wieder etwas (vorher 0, „freigeben“).
- Der Gamepass „Doppelte Fossilien“ wirkt nicht mehr auf den Verkauf (der Verkauf gibt keine Fossilien mehr), nur
  noch auf die Kampf-Fossilien.

### 18.3 Kämpfe: Glück, Fossilien, Münzen (A1)

„Mehr Glück aus Kampf, Siege führen schneller zum Rebirth, Kämpfen soll sich klar lohnen.“

- **Glück pro Sieg 250 -> 1'000** (`Luck.luckPerWin`). Ein Kampf (ca. 150 s, 50 % Siege) bringt im Schnitt 500 Glück,
  Ziehen in derselben Zeit ca. 470. Der Deckel 1'500 (r = 0) ist nach 2 Siegen voll. Etappen öffnen schneller:
  Jura I / Kreide I / Eiszeit I / Eiszeit III nach 2 / 4 / 6 / 8 Min. (vorher 3 / 6 / 9 / 12), Glück-Deckel nach 8
  statt 13 Min.
- **Fossilien pro Kampf 2 / 0 -> 100 / 30** (`Economy.currencyPerWin` / `currencyPerLoss`). Vorher kamen 97 % der
  Fossilien aus dem Verkauf der Episch-Doppelten; diese Menge kommt jetzt aus den Kämpfen (ca. 13 Fossilien pro Minute
  im Mix). Rebirth-Durchgänge (Kurz): 12 / 10 / 12 / 20 / 16 / 20 / 25 / 31 / 42 / 44 Min. (vorher 15 / 16 / 19 / 22 /
  27 / 32 / 38 / 45 / 54 / 60). Getestet: 30 / 10 verlängert die Durchgänge 3–10 auf 30–68 Min. (Normal bis 3 Std.),
  zu langsam; 120 / 40 ist kaum schneller als 100 / 30.
- **Münzen pro Kampf:** `Economy.coins.battleReward` Sieg 2'000, Niederlage 500, Raid gewonnen 5'000, Raid verloren
  1'000, **mindestens aber** `battlePetSeconds` 180 / 45 / 450 / 90 Sekunden Pet-Einkommen
  (`Economy.getBattleCoins(kind, petCoinsPerSecond)`, die Rate liest BattleService serverseitig aus
  `CompanionService.getCoinsPerSecond`). Am Anfang (3 Pets ca. 4 Münzen/s) gilt der feste Wert: ein Sieg = ca. 8 Min.
  Pet-Einkommen. Später wächst der Kampf mit den Pets: ein Sieg = 3 Min. Pet-Einkommen bei 2,5 Min. Kampfdauer.
  Ohne diese Kopplung wären Kampf-Münzen nach 1 Std. nur noch 4 % der Pet-Münzen (250 gegen 5'600 pro Minute).
- Nur belohnte Kämpfe zählen (gleiche Sperren wie Fossilien und XP). Ergebnis-Nachricht: `rewards.coins`, `rewards.luck`.

### 18.4 Auto-Ziehen gratis nach 60 Min. Spielzeit (A1)

- `PlaytimeRewards.milestones`: `AutoOpen` nach 60 Min. Gezählt wird `playtime.total` (aktive Sekunden über alle
  Tage, AFK zählt nicht). Beim Erreichen setzt der Server `profile.unlocks.AutoOpen = true` (Profil-Flag, kein
  Gamepass-Besitz), schickt eine Nachricht und schaltet das Auto-Ziehen frei (`DrawService` behandelt das Flag wie den
  Gamepass). Kein Abholen nötig. Bleibt beim Rebirth.
- Kurz-Spieler (30 Min./Tag) erreichen es am Tag 2, Normal und Hardcore am Tag 1.
- Bestehende Spielstände: `playtime.total` startet mit den heutigen Sekunden (Migration), ältere Spielzeit wurde nie
  gespeichert und zählt darum nicht.

### 18.5 Simulation und offene Punkte (A1)

Münzen pro Spielminute im Rebirth-Lauf (Kampf / Verkauf / Pets, Abschnitt 14): Kurz nach 1 Std. 2'233 / 316 / 5'955,
nach 10 Std. 34'657 / 459 / 92'419. Ohne Rebirth und ohne Senke wachsen die Münzen schnell (Kurz Tag 30: 291 Mio.).
Rebirth 10 kommt jetzt nach 3,9 Std. (Kurz), vorher 5,5 Std. (wichtig für den Pet-Platz in 18.8).

Offen:

1. Keine Münzen-Senke in Welle A. Die Pack-Preise in Welle B müssen mit der Etappe oder dem Einkommen wachsen.
   **Welle B 08.12.2026:** Münzen-Packs Stufe 1–7 (×3–×5 je Stufe), Abschnitt 19.
2. Glück pro Sieg 1'000: ein Sieg bei r = 0 bringt 2/3 des Deckels, Etappen öffnen in Sprüngen. Falls das zu schnell
   wirkt: `luckPerWin` 500–700.
3. Gamepass „Doppelte Fossilien“ wirkt nur noch auf Kampf-Fossilien (Shop-Text prüfen).
4. UI: Auto-Ziehen-Gamepass nicht mehr zum Kauf anbieten, wenn `Draw.State.autoOpenUnlocked` gilt. Verkaufspreise
   im Client noch mit Fossil-Zeichen (Inventar-Snapshot `sellCurrency = "Coins"`).
5. Pet-Werte (18.6) unverändert gelassen: mit der Kampf-Kopplung passen Pets, Verkauf und Sieg-Münzen zusammen.

### 18.6 Pets: Münzen pro Sekunde

Formel: `baseByRarity × min(1 + 0,02 × (Level − 1), 25) × Variante × (Hybrid ×2)`, gutgeschrieben alle 5 s.

| Seltenheit | Gewöhnlich | Ungewöhnlich | Selten | Episch | Legendär | Mythisch | Secret |
|---|---|---|---|---|---|---|---|
| Münzen/s (Level 1) | 0,5 | 1 | 2,5 | 6 | 25 | 250 | 2'500 |
| Verkaufspreis (A1) | 5 | 20 | 80 | 300 | 2'500 | 50'000 | 1'000'000 |
| Pet verdient den Verkaufspreis in | 10 s | 20 s | 32 s | 50 s | 100 s | 200 s | 400 s |

- **Staffel wie beim Verkauf** („Dinos bringen je nach Seltenheit mehr Münzen“): jede Stufe ×2–×10. Die Rückzahlzeit
  steigt mit der Seltenheit (10 s bis 400 s), damit ein einzelnes Secret-Pet (2'500/s) die Wirtschaft nicht sprengt,
  aber jedes seltenere Pet klar mehr bringt.
- **Level** +2 % je Level: Level 10 ×1,18, 50 ×1,98, 100 ×2,98. In einem Durchgang (15–60 Min.) erreichen Team-Dinos
  etwa Level 15–50, das Level ist also ein spürbarer, aber kleiner Hebel. Schutz `maxLevelFactor` 25 (greift erst
  über Level 999 nicht mehr, nur gegen Konfig-Fehler).
- **Variante** Gold ×1,5, Diamond ×2, Shadow ×3, Neon ×5, Galaxy ×8, Rainbow ×12: sanfter als beim Verkauf (×2 bis ×60),
  weil ein Pet dauerhaft läuft; die seltenen Varianten (1 zu 1'500 / 6'000) sind trotzdem ein klarer Sprung.
- **Hybrid** ×2 (gleich wie beim Verkauf): Hybride geben mehr, und ihre Seltenheit ist schon die des selteneren
  Elternteils.

Beispiele (3 Plätze, ohne Gamepass): Start eines Durchgangs mit Selten + Ungewöhnlich + Gewöhnlich, Level 5 = 4,3/s
(260/Min.). Mitte mit 3 × Episch Level 20 = 25/s (1'500/Min.). Mit einem Legendär-Gold Level 30 und 2 × Episch Level 20
= 76/s. Zum Vergleich (A1): Sieg 2'000, Niederlage 500 Münzen, ein Kampf dauert ca. 150 s.

**Kämpfen bleibt klar besser:** Pets zahlen passiv und auch während Kampf und Ziehen. Am Anfang eines Durchgangs bringt
ein Sieg so viel wie 7–8 Min. Pet-Einkommen. Erst mit Legendär/Mythisch-Pets oder vielen Gamepass-Plätzen wird das
Pet-Einkommen gross; dann ist es die Belohnung für Sammeln, Leveln und den Kauf.

**Gamepässe „Pet-Plätze“ 5 / 10 / 20** (Preise unverändert 99 / 249 / 499 Robux): bringen jetzt Münzen statt Glück,
etwa ×1,7 / ×3,3 / ×6,7 des gratis Pet-Einkommens (bei gleich guten Pets; in der Praxis weniger, weil die
zusätzlichen Pets schwächer sind). Die Chancen ändern sie nicht (Chancen-Anzeige: Hinweis + Münzen/s je Seltenheit).

### 18.7 Pets: nur aktive Spielzeit, Offline-Entscheid

- Münzen nur, wenn der Spieler nicht AFK ist (`PlaytimeService`, 5 Min. ohne Eingabe/Bewegung). AFK-Zeit wird
  verworfen, nicht nachgeholt. Server-Zeit, höchstens 15 s pro Gutschrift, Summe pro Spieler höchstens 10 Mio./s.
- ~~**Offline: nichts** (`offlineCap = 0`).~~ **Ersetzt durch Designer-Entscheid 08.12.2026 (Welle D):** Pets
  verdienen offline, höchstens für 1 Std.: beim Beitritt Pet-Münzen/s beim Verlassen × min(Offline-Zeit, 3'600 s)
  (`Economy.coins.petIncome.offlineMaxSeconds` = 3600, `offlineFactor` 1, `offlineCap` 0 = kein Münzen-Deckel).
  Einzelheiten und Zahlen: Abschnitt 21.6. Die frühere Begründung (AFK-Farmen, Durchgang verkürzen) bleibt als
  Risiko bestehen; die Stunde begrenzt es.

### 18.8 Pets: Rebirth-Platz

Ab Rebirth 10 +1 Pet-Platz (3 -> 4), auch zusätzlich zur Pass-Stufe (5 -> 6, 10 -> 11), höchstens 20. Rebirth 10
erreicht ein Kurz-Spieler nach ca. 5,5 Std. Spielzeit (Stand 17.7 vor Welle A; mehr Glück pro Sieg macht es früher; Durchgänge 15 / 16 / 19 / 22 / 27 / 32 / 38 / 45 / 54 / 60 Min.,
Abschnitt 17.7). Ein 4. Platz bringt ca. +33 % Pet-Einkommen.

### 18.9 Begleiter-Glück entfällt

Vorher gab jeder Begleiter Glück (Gewöhnlich 1 … Secret 500, additiv, Deckel 1'000). Jetzt: `Luck.compute` rechnet
nur noch Basis + Siege + Züge als Grundglück; `Luck.companionLuck` = 0, `Luck.maxCompanionLuck` = 0,
`Companions.maxLuckBonus` = 0. Auswirkung auf die Kurve aus 17: gering, die Simulation rechnete Begleiter-Glück nur
als kleinen Zusatz (Deckel 1'000 gegen 1'500–7'500 erspieltes Glück); das Glück aus Kämpfen stellt A1 neu ein (18.1 ff.).

## 19. Packs (Welle B 08.12.2026, B1)

Erste Münzen-Senke. 7 Münzen-Packs als Stufen-Leiter plus 3 Spezial-Packs gegen Fossilien. Werte in
`Config/Economy.luau` (`Economy.packs`, `Economy.packCapRarities`), Texte und Hebel in `Config/Packs.luau`, Server in
`DrawService` (Remote `Draw.GetPacks`, Kauf `Draw.BuyPack`), UI-Spec `docs/systeme/Draw.md` 6. Simulation:
Abschnitt 14, „Packs (Welle B)“.

### 19.1 Werte

| ID | Name | Preis | Karten | Glück × | Deckel × | Pool |
|---|---|---|---|---|---|---|
| `CoinPack1` | Knochen-Pack | 7'500 Münzen | 3 | 3 | 1 | Trias I – Trias III (15 Arten) |
| `CoinPack2` | Stein-Pack | 40'000 Münzen | 4 | 5 | 1 | bis Jura II (39) |
| `CoinPack3` | Bronze-Pack | 150'000 Münzen | 5 | 8 | 1,5 | bis Kreide I (67) |
| `CoinPack4` | Silber-Pack | 500'000 Münzen | 6 | 12 | 2 | bis Kreide III (101) |
| `CoinPack5` | Kristall-Pack | 2 Mio. Münzen | 8 | 20 | 3 | bis Eiszeit I (112) |
| `CoinPack6` | Vulkan-Pack | 4 Mio. Münzen (C2, vorher 6 Mio.) | 10 | 30 | 4 | bis Eiszeit II (119) |
| `CoinPack7` | Meteor-Pack | 12 Mio. Münzen (C2, vorher 20 Mio.) | 12 | 50 | 5 | alle 12 Etappen (124) |
| `SmallPack` | Kleines Fossil-Pack | 250 Fossilien | 3 | 100 | 2 | 1 offene Etappe nach Wahl |
| `BigPack` | Grosses Fossil-Pack | 1'200 Fossilien | 5 | 400 | 3 | 1 offene Etappe nach Wahl |
| `MegaPack` | Mega-Fossil-Pack | 5'000 Fossilien | 10 | 1'000 | 5 | 1 offene Etappe nach Wahl |

- **Glück** beim Öffnen = eigenes Gesamtglück × `luckMultiplier` (Obergrenze `Luck.maxTotalLuck` × 100), wirkt nur auf
  die Seltenheit. Packs zählen nicht als Glücks-Zug.
- **Deckel-Faktor** (`capMultiplier`): hebt im Pack die Deckel von Legendär, Mythisch, Secret (`packCapRarities`).
  Mythisch 1 % → bis 5 %, Secret 0,025 % → bis 0,125 % (C2: 0,033 % → bis 0,167 %), Legendär 0,7 % → bis 3,5 %. Summe aller Deckel
  (Ungewöhnlich bis Secret) bei ×5: 68,6 % (unter `maxNonCommonShare` 0,9). Grund: Mythisch und Secret liegen ab ca. 30'000–40'000 Glück am
  Deckel; späte Durchgänge haben so viel Glück ohnehin. Ohne eigenen Deckel wären die Stufen 4–7 nur „mehr Karten“.
  Löst auch 15.4 Punkt 1 (Kleines Fossil-Pack war pro Fossil das beste).
- IDs `SmallPack` / `BigPack` / `MegaPack` bleiben (Saison-Pass, `grantPack`, Odds). Münzen-Packs haben
  `priceCurrency = 0`; der Saison-Pass rechnet Pack-Belohnungen über `priceCurrency` in Fossilien um, darf also nur
  Spezial-Packs vergeben.

### 19.2 Entscheid: Pool hängt an der Pack-Stufe

Der Pool eines Münzen-Packs ist kumulativ: Stufe n enthält alle Etappen von Trias I bis `maxStage` (je Stufe gut
eine Welt-Drittel weiter). Nicht an die eigenen Etappen gekoppelt, weil

1. die Etappen-Kopplung den Kauf entwertet: wer die Etappe schon offen hat, zieht dort gratis aus genau diesem Pool;
2. die Stufe so ein klares Versprechen hat („Stufe 5 = bis Eiszeit I“), das in der UI ohne Profil-Abfrage stimmt;
3. die Bremse ohnehin da ist: Preis (×3–×5 je Stufe) und Münzen-Reset beim Rebirth. Eine Stufe ist nur im
   laufenden Durchgang bezahlbar.

Spezial-Packs (Fossilien) behalten die Etappen-Wahl, nur offene Etappen: Fossilien überleben den Rebirth, ein
Fossil-Pack darf darum nicht in gesperrte Etappen springen.

### 19.3 Entscheid: Etappen-Sperre gilt für Münzen-Packs NICHT (Abkürzung)

Packs sind die gewollte Abkürzung zu Arten späterer Etappen (Lexikon, Pets, Hybride). Die Welten-Sperre regelt das
Gratis-Ziehen; Packs kosten Münzen, die mit jedem Rebirth verfallen. Hebel `Packs.requireStageUnlocked = true`
sperrt eine Stufe, bis ihre `maxStage` im Durchgang offen ist (Notice `portalLocked`, Shop `locked`/`lockedText`).

### 19.4 Preisregel und Simulation (Kurz, 30 Min./Tag, mit Rebirth)

Stand Welle B (Stufe 6/7 noch 6 / 20 Mio., Rebirth `linear` 0,3, Secret-Deckel 1 zu 4'000). Neue Zahlen: Abschnitt 20.

Regel: die nächste Stufe wird etwa zur Halbzeit eines Durchgangs leistbar; die oberste erst nach vielen Rebirths oder
mit hochseltenen Pets. Münzen zur Halbzeit eines Durchgangs (ohne Pack-Käufe):

| Durchgang | 1 | 4 | 8 | 10 | 13 | 18 | 24 |
|---|---|---|---|---|---|---|---|
| Dauer | 12 Min. | 20 Min. | 31 Min. | 44 Min. | 73 Min. | 130 Min. | 270 Min. |
| Münzen zur Halbzeit | 9'896 | 52'482 | 174'379 | 630'303 | 2,07 Mio. | 7,09 Mio. | 26 Mio. |
| neu zur Halbzeit leistbar | Stufe 1 | Stufe 2 | Stufe 3 | Stufe 4 | Stufe 5 | Stufe 6 | Stufe 7 |

Einmal am Ende eines Durchgangs leistbar sind die Stufen schon früher (Durchgang 1 / 3 / 4 / 7 / 9 / 13 / 18, Tabelle
in 14). Mit Pets: ein Secret-Pet (2'500 Münzen/s, Level 1) bringt 20 Mio. in gut 2 Std., ein Mythisch-Pet (250/s)
in 22 Std. Die oberste Stufe kommt also mit sehr seltenen Pets deutlich früher.

Kaufender Kurz-Spieler (Regel in 14: Ziel-Stufe = teuerste bis 25 % der Einnahmen des letzten Durchgangs):
erster Kauf Stufe 1–7 in Durchgang 1 / 4 / 8 / 10 / 14 / 19 / 25 (6 Min., 53 Min., 2,2 / 3,5 / 7,3 / 16,2 / 37,4 Std.
Spielzeit). Geöffnet nach 15 Min. / 1 / 3 / 10 Std.: 5 / 51 / 131 / 190 Packs. Mythisch nach 1 Std. 80 % statt 64 %,
Secret nach 10 Std. 76 % statt 68 %. Pet-Münzen nach 3 Std. +18 %, nach 10 Std. +4 %: keine Explosion.

**Keine Gelddruckmaschine:** Erwartungswert, wenn man ALLE Karten eines Münzen-Packs verkauft, bei vollem Glück
(Deckel erreicht): 32 % (Stufe 1), 8 % (Stufe 2), dann 4 % bis 0,2 % des Preises. Der Wert liegt im Sammeln und in
seltenen Pets. Spezial-Packs liefern verkauft 19 / 10 / 8 Münzen pro Fossil (Fossilien sind knapp, ca. 13 pro Min.).

### 19.5 Robux-Pack-Bündel: offen (nicht gebaut)

`ProcessReceipt` darf nicht warten. Ein Pack öffnen wartet (Gamepass-Abfrage für das Glück) und kann an vollem
Inventar scheitern; eine Gutschrift wäre dann nicht sicher. Entwurf für später: „Pack-Guthaben“. Der Receipt
schreibt nur einen Zähler (`profile.extra.packCredits[packId] += n`, synchron über `Data.update`), der Spieler öffnet
das Guthaben später über den Shop (`Draw.BuyPack` mit Guthaben statt Währung, gleiche Prüfungen). Braucht Feld,
Migration, Produkt-IDs und UI; Designer-Entscheid, welche Packs als Bündel.

### 19.6 Offene Punkte

1. Client: `Shop.luau` zeigt alle Packs mit Fossilien-Stand und -Zeichen. Umbau nach `docs/systeme/Draw.md` 6.
2. `stats.packsOpened` zählt auch geschenkte Packs (Saison-Pass, Belohnungen). Falls die Bestenliste nur Käufe
   zählen soll: Zählung in `performPackOpen` auf `not free` beschränken.
3. Simulation: Siegquote fest, Packs verkürzen die Durchgänge dort nicht. Öffnungszeit der Packs nicht eingerechnet.
4. Saison-Pass darf keine Münzen-Packs vergeben (würde 0 Fossilien gutschreiben).
5. Preise sind OFFEN (`Config/OPEN_VALUES.md`). Hebel: Preis-Faktor je Stufe, `capMultiplier`, `luckMultiplier`.

## 20. Welle C: Balancing-Prüfung (Agent C2, 08.12.2026)

Simulation `python -I tools/sim/progression.py --write-doc` (Abschnitt 14) nach den Änderungen unten. Vergleich mit
dem Lauf vom Vormittag (Welle B). Varianten einzeln gerechnet (Kopie des Projekts, nur Config geändert): Rebirth-Preis
`linear` 0,4 und 0,5, Secret `oneIn` 100 Mio., Secret-Deckel 1 zu 3'000, Packs 4/12 Mio. und Kombinationen.

### 20.1 Designer-Ziele gegen die Simulation (Kurz = Haupttyp, mit Rebirth)

| Ziel | Ergebnis | Urteil |
|---|---|---|
| Erster Rebirth nach höchstens 15 Min. | 12 Min. (alle Typen) | erfüllt |
| Die nächsten zunehmend länger | Durchgang 1–10 (Kurz): 12 / 10 / 12 / 21 / 30 / 30 / 32 / 45 / 43 / 60 Min. (vorher 12 / 10 / 12 / 20 / 16 / 20 / 25 / 31 / 42 / 44) | weitgehend erfüllt, siehe 20.4 |
| Nach 1 Std. gute Sachen, aber noch viel zu tun | 4 Rebirths, offene Etappe Jura II, 4 Legendär (+3 geschenkt), Mythisch 65 %, Secret 2 %, 5,3 Hybride, 104 von 124 Arten; mit Packs Mythisch 82 % | erfüllt |
| Secret „ein wenig mehr accessible“ | erstes Secret mit Rebirth: Kurz 6,9 → 6,2 Std., Normal 8 → 7,7 Std., Hardcore 8,5 → 8,2 Std.; Secret nach 10 Std. (Kurz) 68 % → 75 %, mit Packs 76 % → 84 % | erfüllt (Ziel 5–10 Std.) |
| Packs: Stufe 7 zu spät | leistbar (wer spart) 15,1 → 10 Std. Spielzeit (Durchgang 18 → 14); erster Kauf (wer laufend Packs kauft) 37,4 → 20,8 Std. | 4 / 12 Mio. übernommen |
| Pets gegen Pack-Preise, keine Gelddruckmaschine | Verkaufswert aller Karten höchstens 48 % des Pack-Preises; Pets amortisieren teure Packs nicht (20.5) | erfüllt |

### 20.2 Entscheid Packs: Stufe 6/7 = 4 Mio. / 12 Mio. (Vorschlag B1)

Übernommen (`Config/Economy.luau`, `CoinPack6`/`CoinPack7`). Begründung aus der Simulation:

1. Die Leiter war oben zu steil: Stufe 6 → 7 kostete ×3,3, die Münzen pro Durchgang wachsen aber nur um ×1,25 bis
   ×1,3 pro Rebirth (19.4: Durchgang 13 → 18 → 24). Ein kaufender Kurz-Spieler sah Stufe 7 erst nach 37,4 Std. Spielzeit (Kalendertag 75), also praktisch nie.
2. Mit 4 / 12 Mio. bleibt der Faktor ×2 / ×3 (Stufe 5 → 6 → 7) im Rahmen der Leiter (×3–×5 unten, oben flacher, weil
   die Pets dort die Münzen liefern). Stufe 7 kommt nach 20,8 Std. (Durchgang 19), Stufe 6 nach 11 statt 16,2 Std.
3. Keine Nebenwirkung früh: bis 3 Std. Spielzeit gleiche Käufe; die Stufen 1–5 sind unverändert. Nach 10 Std. 176
   statt 190 geöffnete Packs (der Spieler steigt früher auf die teuren, grösseren Packs um).
4. Packs bleiben ein Münzen-Grab: Verkaufswert Stufe 6/7 bei vollem Glück 1,1 % bzw. 0,6 % des Preises.

### 20.3 Secret: Deckel 1 zu 4'000 → 1 zu 3'000

`Luck.rarityMaxProbability.Secret` 0,00025 → `1 / 3000`. Verglichen mit `Rarities` Secret `oneIn` 150 Mio. → 100 Mio.:

| Variante | erstes Secret ohne Rebirth (Kurz) | erstes Secret mit Rebirth (Kurz / Normal / Hardcore) | Secret nach 10 Std. (Kurz) |
|---|---|---|---|
| vorher | 46,9 Std. | 6,9 / 8 / 8,5 Std. | 68 % |
| `oneIn` 100 Mio. | 31,4 Std. | 6,5 / 7,3 / 7,6 Std. | 69 % |
| Deckel 1 zu 3'000 (gewählt) | 46,9 Std. | 6,0 / 7,3 / 7,8 Std. (mit linear 0,4: 6,2 / 7,7 / 8,2) | 76 % (75 %) |

Gewählt ist der Deckel, weil er auf dem Hauptweg (Rebirth, hohes Glück, Packs) wirkt und Secret dort spürbar, aber
moderat häufiger macht. `oneIn` würde vor allem Spieler ohne Rebirth beschleunigen (−33 %) und verschiebt alle Chancen
bei kleinem Glück. Am Deckel gibt Gratis-Ziehen etwa 1 Secret pro 5 statt 7 Std. Spielzeit. Packs heben den Deckel
mit `capMultiplier` mit an (Meteor-Pack 1 zu 600 statt 1 zu 800 pro Karte). Summe der Deckel bleibt weit unter
`maxNonCommonShare`.

### 20.4 Rebirth-Preis: linear 0,3 → 0,4

`Config/Rebirth.luau` `price.linear`. Preise 150 / 230 / 310 / 420 / 530 / 660 / 810 / 980 / 1'170 / 1'380 (vorher
150 / 210 / 280 / 360 / 450 / 550 / 670 / 800 / 940 / 1'110). Durchgänge (Minuten):

| Variante | Kurz 1–10 | Normal 1–10 | Hardcore 1–10 | Rebirths Tag 1 / 7 / 30 / 90 (Kurz) |
|---|---|---|---|---|
| linear 0,3 (vorher) | 12 / 10 / 12 / 20 / 16 / 20 / 25 / 31 / 42 / 44 | 12 / 10 / 12 / 28 / 35 / 38 / 29 / 60 / 39 / 84 | 12 / 10 / 12 / 28 / 35 / 43 / 52 / 60 / 72 / 58 | 2 / 9 / 17 / 25 |
| linear 0,4 (gewählt) | 12 / 10 / 12 / 21 / 30 / 30 / 32 / 45 / 43 / 60 | 12 / 10 / 12 / 33 / 41 / 37 / 66 / 57 / 90 / 72 | 12 / 10 / 12 / 33 / 41 / 51 / 66 / 78 / 78 / 84 | 2 / 8 / 16 / 23 |
| linear 0,5 | 12 / 11 / 12 / 20 / 30 / 30 / 43 / 47 / 60 / 60 | 12 / 11 / 12 / 37 / 47 / 27 / 72 / 56 / 102 / 102 | 12 / 11 / 12 / 37 / 47 / 60 / 72 / 90 / 72 / 126 | 2 / 8 / 15 / 22 |

0,4 beseitigt die grosse Delle beim Haupttyp (Durchgang 5: 16 Min. nach 20) und glättet Hardcore; 0,5 glättet Kurz
noch etwas mehr, macht Normal aber unruhiger und kostet mehr Rebirths. Kleine Korrektur (ein Wert, Preise +10 % bis
+25 %), darum direkt gesetzt.

Bleibt (kein Preis-Thema, nicht geändert):

- **Durchgang 2 ist kürzer als Durchgang 1** (10 statt 12 Min.). Grund: die Spielzeit-Belohnungen nach 15 und 25 Min.
  (100 und 300 Fossilien, Gratis-Dinos) fallen in den 2. Durchgang, und das Lexikon bleibt. Auch linear 0,5 ändert das
  kaum (11 Min.). Hebel, falls gewünscht: Belohnung 15 Min. später oder kleiner (Designer-Entscheid, Spielzeit-Plan).
- **Normal und Hardcore springen** (z. B. 66 → 57 → 90 Min.). Vermutlicher Grund: Sitzungsgrenze (2 bzw. 6 Std. pro
  Tag) und die Spielzeit-Belohnungen am Tagesanfang; im Spiel mit echten Sitzungen verwischt das.

### 20.5 Pets gegen Pack-Preise

Verkaufswert aller Karten eines Münzen-Packs bei vollem Glück (Erwartungswert, Varianten-Faktor im Mittel ×1,33 eingerechnet;
19.4 nennt die Werte ohne Varianten):

| Stufe | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|---|---|---|---|---|---|---|
| Preis | 7'500 | 40'000 | 150'000 | 500'000 | 2 Mio. | 4 Mio. | 12 Mio. |
| Verkaufswert | 3'577 | 4'770 | 8'800 | 13'965 | 27'700 | 45'975 | 68'791 |
| Anteil am Preis | 48 % | 12 % | 5,9 % | 2,8 % | 1,4 % | 1,1 % | 0,6 % |

- Kein Kreislauf Münzen → Pack → Münzen: jedes Pack verliert mehr als die Hälfte, ab Stufe 2 fast alles.
- Pets aus Packs: Meteor-Pack 12 Karten × 1 zu 600 = 2 % Secret pro Pack, also im Mittel 600 Mio. Münzen pro Secret.
  Ein Secret-Pet (2'500 Münzen/s, Level 1) verdient im Durchgang (ca. 1,5 Std.) gut 13 Mio. und verfällt beim
  Rebirth mit dem Dino. Mythisch: 0,6 pro Meteor-Pack, also 20 Mio. pro Mythisch-Pet (250/s = 0,9 Mio. pro Std.).
  Pets zahlen teure Packs nicht zurück; sie beschleunigen nur das Sparen auf die nächste Stufe.
- Münzen-Fluss (Kurz nach 10 Std.): ca. 270'000 Münzen pro Spielminute, davon 72 % Pets (3'300/s). Ein Meteor-Pack
  alle 45 Min. Spielzeit, im späten Spiel gewollt. Risiko AFK-Makro: `docs/systeme/Sicherheit.md` S15 (offen).

### 20.6 Geänderte Werte

| Wert | vorher | neu | Datei |
|---|---|---|---|
| Secret-Deckel pro Karte | 0,00025 (1 zu 4'000) | 1 / 3000 (1 zu 3'000) | `Config/Luck.luau` (`rarityMaxProbability`) |
| Vulkan-Pack (Stufe 6) | 6'000'000 Münzen | 4'000'000 Münzen | `Config/Economy.luau` (`CoinPack6`) |
| Meteor-Pack (Stufe 7) | 20'000'000 Münzen | 12'000'000 Münzen | `Config/Economy.luau` (`CoinPack7`) |
| Rebirth-Preis `linear` | 0,3 | 0,4 | `Config/Rebirth.luau` (`price`) |

### 20.7 Offene Punkte

1. Durchgang 2 kürzer als Durchgang 1 (20.4): Spielzeit-Plan, Designer-Entscheid.
2. Glück pro Sieg 1'000 bleibt offene Designer-Frage (nicht geändert).
3. Pet-Münzen bei AFK-Makro (Sicherheit S15): Entscheid offen; der Vorschlag „Spielhandlung in den letzten 10 Min.“
   ändert die Simulation nicht (sie rechnet nur aktive Spielzeit).
4. Simulation: Siegquote fest, Pack-Öffnungszeit nicht eingerechnet (wie 19.6).

## 21. Rebirth-Traits (Welle D, Designer-Entscheid 08.12.2026)

Bei jedem Rebirth 3 Karten, der Spieler wählt 1, der Trait bleibt für immer und stapelt additiv. System, Ablauf und
Remotes: `docs/systeme/Traits.md`. Werte: `src/shared/Config/Traits.luau`. Simulation: Abschnitt 14
(„Rebirth-Traits (Welle D)“, `python -I tools/sim/progression.py --write-doc`, Rebirth-Läufe mit „Zufall“).

### 21.1 Dino-Bonus (Gewöhnlich, Wert vom Designer offen)

Vorschlag: Wert nach Seltenheit der Art, auf die Werte ihrer Rolle (`DinoStats.role`), höchstens 3 Stapel pro Art.

| Seltenheit der Art | Gewöhnlich | Ungewöhnlich | Selten | Episch | Legendär | Mythisch | Secret |
|---|---|---|---|---|---|---|---|
| Tank (HP), Damage (Angriff), Speed (Tempo) | +12 % | +11 % | +10 % | +9 % | +8 % | +7 % | +6 % |
| Balanced (HP, Angriff, Verteidigung, Anteil 0,4) | +5 % | +4 % | +4 % | +4 % | +3 % | +3 % | +2 % |

Begründung: Seltene Arten sind schon stärker (Stat-Bereiche, Abschnitt 2); ein grösserer Bonus für Gewöhnliche hält
Lieblings-Dinos spielbar. Ausgewogene Arten teilen ihn auf 3 Werte, damit der Kampfwert etwa gleich steigt. 3 Stapel
(bis +36 %) bleiben unter dem Deckel je Kampfwert (+50 %). Die Art kommt aus dem eigenen Lexikon (ab 5 Arten).

### 21.2 Gewichte der Seltenheit: 60 / 25 / 12 / 3

| Kennzahl | Wert |
|---|---|
| Angebot mit mindestens einer Episch- oder Legendär-Karte | 39 % |
| Angebot mit einer Legendär-Karte | 8,7 % |
| nach 4 Rebirths (Kurz nach ca. 1 Std.): mindestens einmal Episch+ gesehen | 86 % |
| nach 4 Rebirths: mindestens einmal Legendär gesehen | 31 % |
| ein bestimmter Legendär-Trait pro Angebot (5 Legendär-Traits) | ca. 1,8 % |

Begründung: Gewöhnliche Karten (7 Kampf-Traits plus Dino-Bonus) sind die Regel und machen das Team stärker; eine
Episch-Karte kommt in mehr als jedem dritten Angebot, damit „nach 1 Std. gute Sachen“ stimmt (Designer-Ziel). Legendär
bleibt selten (3 %): diese Traits wirken auf jeden Kampf (Kombo, Block) oder auf die ganze Wirtschaft (Fossilien, XP,
Fusion). Ein Kurz-Spieler macht im ersten Jahr ca. 35 Rebirths (Simulation), sieht also im Schnitt ca. 3 Legendär-Karten.

### 21.3 Deckel pro Trait und pro Wirkung

Jeder Trait hat einen eigenen Deckel (`max`, meist 3–5 Stapel), damit Wiederholungen nicht ewig stapeln und die
Karte aus dem Angebot verschwindet. Dazu ein Deckel pro Wirkung über alle Traits (`Traits.caps`), falls später
weitere Traits dieselbe Wirkung bekommen:

| Wirkung | Deckel | Grund |
|---|---|---|
| Kampfwert (HP, Angriff, Verteidigung, Tempo) je Dino | +50 % | so viel wie 1–2 Seltenheits-Stufen; ein Gewöhnlicher bleibt hinter einem Legendären |
| Schaden | +50 % | wie Kampfwerte |
| Krit-Chance | +12 Punkte | Grund 5 % -> 17 %, Krit bleibt Ausnahme |
| Spezial-Ladung | +25 % | Spezial etwa alle 4 statt 5 Angriffe |
| Heilung nach gegnerischem K.O. | 15 % max. HP | Comeback-Hilfe, kein Durchheilen |
| Kombo-Fenster | +0,4 s | Gut-Fenster Gewöhnlich ±0,30 s -> ±0,50 s (Perfekt wächst anteilig mit); Treffen bleibt Können |
| Block-Fenster | +0,2 s | 0,45 s -> 0,65 s (75 % vor dem Aufprall), Vorwarnung 1 s bleibt |
| Chance je Seltenheit / Variante (relativ) | +40 % | wirkt nach dem Glück-Deckel; Secret höchstens +5 % (Trait-Deckel) |
| Pack-Rabatt | 15 % | Verkaufswert eines Packs liegt bei höchstens 48 % des Preises (20.5), kein Gewinn durch Kauf und Verkauf |
| Pet-Münzen | +25 % | Pets sind schon die grösste Münzen-Quelle (20.5) |
| Fossilien pro Sieg | +50 % | Rebirth-Preis wächst mit `linear` 0,4; +50 % verkürzt das Sparen, ersetzt es nicht |
| Fusion | 30 % | Hybride bleiben ein Ziel (Hybride 50, unverändert) |
| XP | +50 % | Level bis 999 bleibt lang |

### 21.4 Simulation: „Zufall“ gegen „beste Wahl“

Modell (Abschnitt 14): Angebot exakt wie `Traits.rollOffer` aufgezählt, Stapel als Erwartungswert. „Beste Wahl“ =
Fossilien pro Sieg, dann Secret/Mythisch/Legendär, XP, Pets, Fusion, Gold, Shadow, Pack. Kampf-Traits wirken im Modell
nicht (Siegquote fest).

| Kurz | Rebirths nach 1 / 3 / 10 Std. | Rebirth 20 nach | Secret P(≥1) nach 10 Std. | Hybride nach 10 Std. | Pet-Münzen/s nach 10 Std. |
|---|---|---|---|---|---|
| ohne Traits | 4 / 7 / 13 | 26,2 Std. | 75 % | 22 | 3'261 |
| Zufall | 4 / 7 / 13 | 26 Std. | 75 % | 22,1 | 3'344 |
| beste Wahl | 4 / 7 / 13 | 25,8 Std. | 75 % | 22,9 | 3'450 |

Erwartete Boni (Kurz, beste Wahl): nach 10 Std. je Wirtschafts-Trait ca. +2 % (Gold +3,9 %), nach 1 Jahr (35 Rebirths)
ca. +6 % (Gold +10,5 %, Secret +1,6 %). Mit „Zufall“ etwa ein Drittel davon.

Urteil: Die Traits verschieben die Fortschritts-Kurve kaum (Rebirth 20 höchstens 1–2 % früher). Das ist gewollt: Rebirth
bleibt die Haupt-Belohnung (Glück 1,25^r), die Traits sind ein kleiner, dauerhafter Zusatz, der vor allem im Kampf
spürbar ist (Werte, Kombo, Block). Ziele: erster Rebirth 12 Min. (≤ 15 Min., Traits ändern ihn nicht, der erste Trait
kommt erst mit dem ersten Rebirth); nach 1 Std. 4 Traits, 86 % haben mindestens eine Episch-Karte gesehen.

### 21.5 Sicherheit (Kurzfassung)

Angebot nur vom Server, im selben Profil-Schritt wie der Rebirth gespeichert (kein Neu-Würfeln durch Rejoin). Die Wahl
schickt nur Index + gesehene ID; der Server prüft Angebot, ID und Deckel. Nächster Rebirth gesperrt, solange ein
Angebot offen ist. Details: `docs/systeme/Traits.md` 7.

### 21.6 Pet-Offline-Einkommen (Designer-Entscheid 08.12.2026)

- Beim Beitritt: Pet-Münzen/s beim Verlassen × min(Offline-Zeit, `offlineMaxSeconds` 3'600 s) × `offlineFactor` 1.
  Rate mit allen Faktoren (Level, Variante, Hybrid, Trait „Pet-Fleiss“). Es zählt die kleinere von gespeicherter und
  aktueller Rate (nach einem Rebirth ohne Pets: 0, nichts über den Rebirth gerettet).
- Keine 10-Min.-Aktivitätspflicht; S15 (AFK-Makro) bleibt, wie es ist (`docs/systeme/Sicherheit.md`).
- Simulation (eine Sitzung pro Tag, offline also immer länger als 1 Std.), Anteil an den Münzen-Einnahmen am Tag 30:
  Kurz 59 % (1 Std. offline = doppelt so viel wie die 30 Min. aktive Pet-Zeit), Normal 26 %, Hardcore 11 %.
- Folge: Kurz-Spieler haben pro Tag etwa 2,4× so viele Münzen wie vorher; Packs kommen früher. Weil der Rebirth die
  Münzen auf 0 setzt und die Gutschrift nur den laufenden Durchgang füllt, verkürzt sie vor allem den ersten
  Durchgang des Tages. Hebel, falls zu viel: `offlineFactor` (z. B. 0,5) oder `offlineMaxSeconds`.

## 22. Regel-Umbau Rebirth, Pets, Spielzeit (Welle E, Designer-Entscheide 08.12.2026)

Quelle der Regeln: NEUBAU_ENTSCHEIDE.md. Code: `ProfileOps.rebirth`, `RebirthService`, `CompanionService`,
`PlaytimeService`, `Config/Rebirth.luau` (`luckBonus`), `Config/Companions.luau` (`petProfiles`, `petLuck`),
`Config/PlaytimeRewards.luau`. Zahlen: Simulation `tools/sim/progression.py --write-doc` (Abschnitt 14, Tabellen
„Rebirth und Etappen“ mit den Zeilen „Welle E“). Nichts in Studio getestet.

### 22.1 Neue Regeln (Kurzfassung)

- Rebirth: Münzen 0, Fossilien bleiben (minus Preis), alle Dinos bleiben und fallen auf Level 1 / XP 0, Glück
  zurück mit **Start-Glück**, Traits bleiben, Zonen zurück auf Trias I.
- Pets geben Münzen UND Glück, verteilt nach Pet-Profil (Summe der Faktoren immer 2). Pet-Glück wirkt als Faktor
  `1 + p/100` im Glück-Produkt, höchstens ×2, nicht für die Zonen.
- Spielzeit pro Server-Sitzung: 5 Min. Münzen, 10 Trank 5 Min., 15 Fossilien, 20 Münzen, 25 Trank 10 Min., 30 Auto
  Open 30 Min., 60 zufälliger Gamepass bis zum Verlassen.

### 22.2 Start-Glück: Begründung und Werte

    Start-Glück(r) = startShare × Luck.capFor(r), gerundet auf 10, startShare = 0,1 (höchstens 0,5), r = 0: 0

| Rebirths r | 1 | 2 | 3 | 4 | 5 | 6 | 8 | ≥ 9 |
|---|---|---|---|---|---|---|---|---|
| Deckel `capFor(r)` | 1'800 | 2'160 | 2'592 | 3'110 | 3'732 | 4'479 | 6'450 | 7'500 |
| Start-Glück | 180 | 220 | 260 | 310 | 370 | 450 | 650 | 750 |

Warum so:

- Die Dinos bleiben jetzt. Ein Neustart bei Glück 1 würde jeden Durchgang mit denselben 2–3 Min. „Trias I leer
  ziehen“ beginnen und die gesammelten Karten im ersten Moment entwerten. Mit 10 % ist Trias II (Schwelle 6 % des
  Deckels × F) sofort wieder offen, Trias III nach wenigen Zügen (Tabelle „Etappen-Öffnung“: beide in Minute 1).
- Ein Anteil am Deckel wächst mit dem Deckel mit. 90 % müssen neu erspielt werden, darum bleibt „jeder Durchgang
  etwas länger“ erhalten.
- Eine Zahl, gut lesbar in der Vorschau („Start-Glück 0 → 180“). Bewusst kein zweiter Rebirth-Faktor: F wächst
  schon mit ×1,25 pro Rebirth.
- Das Tempo der Rebirths hängt fast nur am **Fossilien-Preis** (Fossilien nur aus Kämpfen, ca. 13 pro Spielminute,
  und der Spielzeit). Der Glück-Deckel ist nach ca. 8–10 Min. pro Durchgang erreicht, der Preis später. Darum
  verändert das Start-Glück die Rebirth-Zeiten kaum, wohl aber das Gefühl am Anfang jedes Durchgangs.

### 22.3 Spielzeit-Werte

- 15 Min.: **50 Fossilien** statt 100. Mit 100 war der 2. Durchgang kürzer als der 1. (Simulation 12 → 10 Min.),
  weil 100 Fossilien fast den halben Preis des 2. Rebirths (230) decken. Mit 50: 12 → 14 Min. (wachsend).
- Münzen 5 / 20 Min.: 2'500 bzw. 7'500 oder 120 bzw. 300 s Pet-Einkommen, der grössere Wert. Am Anfang zählt die
  feste Menge (2'500 ≈ ein Sieg), später das Pet-Einkommen, damit die Belohnung spürbar bleibt.
- Tränke 5 und 10 Min., Auto Open 30 Min.: Zeit-Belohnungen, die ab dem Abholen laufen (kein Stapeln über Sitzungen).
- 60 Min. Sitzungs-Gamepass: gleich wahrscheinlich aus dem Pool ohne eigene Pässe. Im Modell als Erwartungswert
  (2×/3× Glück, Fast Open, Triple Open, 2× Fossilien, 2× XP wirken; Auto Open und Rebirth-Rabatt nicht).

### 22.4 Pet-Glück und Pet-Profile

- Profile Schatzsucher 1,5/0,5, Jäger 1,2/0,8, Allrounder 1/1, Glücksbringer 0,6/1,4 (Münzen/Glück). Rollen sind
  etwa gleich häufig (31 Balanced, 29 Damage, 31 Speed, 33 Tank), also kein Profil im Vorteil.
- Glück je Pet (Prozent, Level 1, ohne Profil): Gewöhnlich 0,5 … Episch 4, Legendär 8, Mythisch 15, Secret 30.
  3 frühe Pets (Selten/Episch) ca. +6–12 %, 3 Legendäre ca. +25 %, 3 Mythische ca. +45 %. Der Deckel +100 % (×2, so
  viel wie der Gamepass „2× Glück“) braucht viele Pet-Plätze oder Secret/Varianten.
- Simulation (Kurz, beste 3 Pets): Pet-Glück nach 15 Min. 15 %, nach 1 Std. 28 %, nach 3 Std. 50 %, nach 10 Std. 68 %.
  Nicht für die Zonen, damit das Etappen-Tempo nicht von den Pets abhängt.

### 22.5 Ergebnis gegen die Ziele (Simulation 08.12.2026, ohne Käufe)

| Ziel (NEUBAU_ENTSCHEIDE.md) | Kurz | Normal | Hardcore | Urteil |
|---|---|---|---|---|
| 1. Rebirth ≤ 15 Min. | 12 Min. | 12 Min. | 12 Min. | erfüllt |
| spätere Durchgänge länger | 12 / 14 / 20 / 29 / 35 / 47 Min. | 12 / 14 / 24 / 30 / 37 / 45 | 12 / 14 / 24 / 30 / 37 / 46 | erfüllt (wachsend) |
| nach 1 Std. gute Sachen, aber viel offen | 3 Rebirths, 104 von 124 Arten, Legendär 98 %, Mythisch 52 %, Secret 1,4 % | 3, 103 Arten, Mythisch 44 %, Secret 1,2 % | wie Normal | erfüllt (Secret, Varianten, Hybride, Rebirth 4+ offen) |
| Secret etwas erreichbar | P(≥1) nach 3 Std. 13 %, nach 10 Std. 73 %; erstes Secret Median 6,6 Std. | 14 % / 81 %, 5,8 Std. | 17 % / 85 %, 5,4 Std. | erfüllt (ohne Rebirth erst nach 32–45 Std.) |

Neue gegen alte Regel (Kurz, gleiche Annahmen, nur „Dinos bleiben, Level 1, Start-Glück, Pet-Glück“ anders):

| Spielzeit | Rebirths neu / alt | Arten im Inventar neu / alt | Pet-Glück neu / alt | Pet-Münzen pro Min. neu / alt |
|---|---|---|---|---|
| 15 Min. | 1 / 1 | 66 / 16 | 15 % / 10 % | 4'888 / 1'681 |
| 1 Std. | 3 / 3 | 104 / 69 | 28 % / 19 % | 29'513 / 11'868 |
| 3 Std. | 6 / 6 | 113 / 88 | 50 % / 32 % | 131'673 / 46'756 |
| 10 Std. | 11 / 11 | 121 / 103 | 68 % / 54 % | 582'134 / 144'986 |

Lesart: Die Rebirth-Zeiten sind in beiden Regeln gleich (Fossilien-Preis bestimmt das Tempo). Die neue Regel macht
jeden Durchgang reicher: mehr Karten, stärkere Pets, rund das 2,5- bis 4-Fache an Pet-Münzen. Münzen sind
Durchgangs-Währung (Rebirth setzt sie auf 0), darum füllt das vor allem Packs und Fusionen im laufenden Durchgang.

### 22.6 Weitere Werte

- **Mehr Platz** (Fossilien, 10 Stufen à +25): 40 / 80 / 150 / 250 / 400 / 600 / 900 / 1'300 / 1'800 / 2'500. Die
  ersten Stufen kosten weniger als ein früher Rebirth-Preis (150–310), damit volle Inventare nach dem 2.–3. Rebirth
  nicht blockieren; die späten Stufen binden Fossilien neben dem Rebirth-Preis. In der Simulation nicht gekauft
  (das Modell verkauft Doppelte bis Episch und hat genug Platz).
- **Überspringen** (99 R$) füllt nur das Glück; der Fossilien-Preis bleibt, darum verkürzt es einen Durchgang um
  höchstens die Zeit bis zum Deckel (ca. 8–10 Min.), nicht den ganzen Durchgang.
- **Alle überspringen** (149 R$): alle Spielzeit-Stufen der Sitzung sofort, inklusive Sitzungs-Pass.
- **Trait neu würfeln** (40 R$): ändert nur die Auswahl, nicht die Wirkung oder Deckel.

### 22.7 Offen

- Alle Werte oben OFFEN (`Config/OPEN_VALUES.md` „Welle E“).
- Die Simulation rechnet eine Sitzung pro Tag; wer mehrmals am Tag mit 30+ Min. Pause spielt, bekommt die Stufen
  mehrmals (gewollt: pro Sitzung).
- „Mehr Platz“ und die Robux-Angebote sind nicht im Modell.
