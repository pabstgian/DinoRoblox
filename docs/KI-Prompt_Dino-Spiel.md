# Auftrag

Baue in Roblox Studio ein vollständiges, spielbares Roblox-Spiel: ein Dino-Sammelkartenspiel. Spieler ziehen Dino-Karten, leveln ihre Dinos, kombinieren sie zu Hybriden und kämpfen mit einem Team aus 3 Dinos gegen andere Spieler. Siege bringen Glück, und Glück bringt seltenere Karten. Das ist der Motor des ganzen Spiels.

Die Zielgruppe sind Roblox-Spieler, viele davon jung und viele auf dem Handy. Alles muss mit Touch, Maus und Controller gleich gut funktionieren. Die Texte im Spiel sind auf Deutsch.

Alle Entscheidungen unten sind vom Designer festgelegt. Übernimm sie genau so. Füge keine grossen Systeme hinzu, die hier nicht stehen (zum Beispiel kein Pity-System, keinen Kartenfuser, keine Mutationen, kein freiwilliges Wechseln im Kampf). Wo etwas als offen markiert ist, nimm den angegebenen Standardwert, mache ihn leicht änderbar und liste ihn am Ende auf.

# Das Gefühl, das das Spiel erzeugen soll

- Ziehen fühlt sich an wie ein Glücksspiel-Moment ohne echtes Geld: Jede Karte könnte die eine sein. Je seltener, desto spektakulärer die Show. Der ganze Server soll mitbekommen, wenn jemand etwas extrem Seltenes zieht.
- Kämpfe sind schnell, laut und lesbar. Man schaut nicht nur zu, sondern trifft Kombo-Muster und blockt im richtigen Moment. Ein besserer Spieler kann einen leicht stärkeren Gegner schlagen.
- Die Sammlung ist der Stolz des Spielers: im eigenen Dino-Park ausgestellt, im Lexikon abgehakt, als Begleiter hinter sich herlaufend.
- Fortschritt ist immer sichtbar: Dinos wachsen beim Leveln sichtbar, Siegesserien vervielfachen das Glück, Bestenlisten zeigen, wer vorne ist.

# Art Style: Blocky Low-Poly (Voxel-Look)

- Alles besteht aus Quadern, keine Rundungen. Grosse Körperteile sind wenige grosse Blöcke, Details kleine Blöcke.
- Wenige flache Farben pro Dino: Hauptfarbe, helle Muskelflächen, dunkle Streifen und Platten, sehr dunkle Schuppen und Hörner, cremefarbener Bauch.
- Muster wie Streifen sind aufgesetzte dünne Blöcke, keine gemalten Texturen.
- Seltene Dinos sind übertrieben gross und tragen ein Grössenschild über dem Kopf (zum Beispiel GROSS, RIESIG, GIGANTISCH), dazu Name, Seltenheit und Variante.
- Eigene Designs: Der Klotz-Stil ist verbreitet, aber Modelle, Sättel und Menüs aus bestehenden Roblox-Spielen werden nicht nachgebaut.

## Die Rex-Vorlage: Massstab für alle Dinos

Der Tyrannosaurus rex ist fertig modelliert und ist die Vorlage für jeden anderen Dino: gleicher Bauplan, gleiche Detailtiefe (etwa 150 bis 250 Teile), gleiche Farblogik. Wenn die Datei rex7.glb oder das Generator-Skript mitgeliefert ist, untersuche sie und nutze sie als Referenz und als Startpunkt.

So ist der Rex aufgebaut:
- Wirbelsäule aus 10 Quader-Segmenten vom Schwanzende bis zum Hals, entlang einer leicht gebogenen Linie gekippt. Der Schwanz wird über 6 Segmente dünner.
- Auf jedem Segment ein dunkler Rückenstreifen, 2 dunkle Seitenstreifen und 2 Rückenschuppen, die zum Schwanz hin kleiner werden. Unten ein heller Bauchstreifen mit dunkleren Schuppenlinien. Am Rumpf hellere Muskelflächen.
- Kopf aus Schädel, Schnauze und Schnauzenspitze. Dunkle Platte oben, 3 Höcker auf der Schnauze, Augenbrauen mit kleinen Hörnern, Wangen, Nasenlöcher mit Nasenkante, seitliche Schuppenleiste.
- Augen: dunkle Augenhöhle, gelbes Auge, schwarze Schlitzpupille, weisser Glanzpunkt.
- Maul weit offen: Unterkiefer am Gelenk um 20 Grad nach unten gedreht (das Gelenk eignet sich für eine Brüll-Animation). Gaumen und Zunge rosa, Kiefer innen dunkelrot, helle Lippenkanten, helle Kehle.
- Zähne zackig: spitze Pyramiden mit unregelmässigen Längen (kurz, lang, Reisszähne), jeder leicht schräg gekippt. Oben 11 pro Seite plus 4 vorne, unten 9 pro Seite plus 3 vorne.
- Arme: Oberarm, Unterarm, Hand, 2 weisse Klauen.
- Beine in Laufpose, bewusst kräftig und breit: Oberschenkel aus 2 Teilen (oben ein breiter, kurzer Hüftmuskel, unten schmaler zum Knie), dunkle Kniescheibe, Unterschenkel, Mittelfuss mit Schuppenplatte, Fuss, 3 Zehen mit weissen Krallen, Afterkralle.
- Farbrollen (RGB 0 bis 1): Hauptfarbe 0.40/0.64/0.47, Hell 0.52/0.76/0.58, Dunkel 0.24/0.43/0.31, Sehr dunkel 0.16/0.30/0.22, Bauch 0.93/0.87/0.74, Bauch dunkel 0.80/0.73/0.60, Maul rosa 0.82/0.38/0.45, Maul dunkel 0.55/0.20/0.27, Zähne und Krallen 0.97/0.96/0.92, Pupille 0.06/0.06/0.08, Auge 0.98/0.74/0.18.

Regeln für alle anderen Dinos:
- Jeder Dino nutzt die gleichen 11 Farbrollen mit eigenen Farbtönen.
- Arttypische Merkmale kommen als zusätzliche Blöcke dazu: Hörner und Nackenschild (Triceratops), Rückenplatten und Schwanzstacheln (Stegosaurus), Rückensegel (Spinosaurus), Keulenschwanz und Panzerplatten (Ankylosaurus), langer Hals (Brachiosaurus), Flügel (Pteranodon), Flossen (Mosasaurus).
- Fleischfresser bekommen zackige Pyramiden-Zähne wie der Rex, Pflanzenfresser Schnäbel oder stumpfe Zähne.
- Vierbeiner bekommen 4 Beine nach demselben Prinzip.
- Varianten ändern nur Farbe und Material, nie die Form.
- Jeder Dino braucht Animationen: Laufen (Begleiter in der Lobby), Stehen, Angriff, Spezialfähigkeit, Treffer, K.O., Siegesanimation. Kiefer, Kopf, Beine und Schwanz sind getrennte Teile, damit sie animiert werden können.

# Kernablauf

Karten ziehen → Dinos leveln → Team aus 3 Dinos bauen → gegen Spieler kämpfen → Glück, Zweitwährung, Saison-Pass-Fortschritt → bessere Karten ziehen.

Die Lobby verbindet alles. Dort sind die drei Zeitportale zum Ziehen, der Zugang zum Kampf (1v1, Freundeskampf, Boss-Raids), das DNA-Labor für Hybride, der eigene Dino-Park, der Handel, die Bestenlisten-Tafeln, der Shop und die VIP-Lounge. Die Begleiter-Dinos laufen dem Spieler überall in der Lobby nach.

# Karten ziehen

- Ein Spieler kann jederzeit alle 3 Sekunden gratis eine Karte ziehen.
- Wer Pech hat, bekommt nur schlechte Karten. Glück verdient man durch gewonnene Kämpfe. Das ist so gewollt.
- Es gibt drei Zeitportale mit eigenem Kartenpool: Trias, Jura, Kreide (Dino-Listen unten).

## Seltenheiten

Jede Seltenheit hat eine eigene Zieh-Animation. Je seltener, desto krasser:

| Seltenheit | Chance (Standard, offen) | Animation |
| --- | --- | --- |
| Gewöhnlich | 1 zu 2 | Die Karte dreht sich |
| Ungewöhnlich | 1 zu 8 | Grünes Leuchten |
| Selten | 1 zu 40 | Blauer Strahl mit Sound |
| Episch | 1 zu 250 | Bildschirm wird dunkel, lila Blitze |
| Legendär | 1 zu 2'000 | Goldstrahl, Kamerawackeln, Zeitlupe, Brüllen |
| Mythisch | 1 zu 25'000 | Himmel wird rot, ein Meteor schlägt ein, der Dino steigt aus dem Krater |
| Secret | 1 zu 500'000 | Die Musik stoppt, der ganze Server sieht einen Regenbogenstrahl |

Bei seltenen Zügen kommt eine Server-Ansage, zum Beispiel: «Spieler X hat einen MYTHISCHEN Meteor-Rex gezogen!»

## Varianten

Zusätzlich zur Seltenheit kann jede gezogene Karte zufällig eine Variante haben. In dieser Reihenfolge, von häufig zu selten:

| Variante | Chance (Standard, offen) | Aussehen |
| --- | --- | --- |
| Gold | 1 zu 25 | Gold-Material, glitzert |
| Diamond | 1 zu 100 | Funkelnd, leicht durchsichtig |
| Shadow | 1 zu 400 | Schwarz mit Rauch |
| Neon | 1 zu 1'500 | Pulsierende Leuchtlinien |
| Galaxy | 1 zu 6'000 | Sterne im Körper |
| Rainbow | 1 zu 25'000 | Ständiger Farbwechsel |

Wichtig:
- Varianten bekommt man nur durch Ziehen. Es gibt keinen Kartenfuser.
- Die Varianten-Chancen sind fest. Glück, Glück-Upgrades, Gamepasses und Tränke verändern sie nicht. Glück wirkt nur auf die Seltenheit.
- Die Variante kommt als zusätzlicher Effekt auf die Zieh-Animation obendrauf.

## Glück

- Glück erhöht die Chancen auf seltenere Seltenheiten.
- Man bekommt Glück durch gewonnene Kämpfe.
- Serien-Glück: 3 Siege in Folge ×1,2, 5 Siege ×1,5, 10 Siege ×2, 20 Siege ×3. Eine Niederlage setzt die Serie zurück.
- Begleiter in der Lobby geben passiv Glück.
- Die aktuelle Glückszahl, der Serien-Multiplikator und alle aktiven Boni sind jederzeit sichtbar.

## Robux beim Ziehen

- Triple Open: 3 Karten pro Zug
- Auto Open: zieht automatisch weiter, auch wenn der Spieler nichts tut
- Fast Open: 1 statt 3 Sekunden pro Zug
- 2× Glück (Gamepass)
- Glückstrank (Einzelkauf, 30 Minuten)
- Roblox-Regel: Bei bezahlten Zufallsitems müssen die Chancen vor dem Kauf sichtbar sein. Zeige die Chancen jedes Portals immer gut erreichbar an.

# Dinos

100 Dinos, verteilt auf die drei Portale. Mit * markiert: kein echter Dinosaurier (Flugsaurier, Meeresreptil usw.), passt aber zum Thema. Verteile die Seltenheiten sinnvoll: bekannte, ikonische Dinos (T-Rex, Spinosaurus, Giganotosaurus, Mosasaurus, Quetzalcoatlus) sind eher selten, kleine und unbekannte eher gewöhnlich. Für Mythisch und Secret gibt es besondere Fantasy-Versionen, zum Beispiel einen Meteor-Rex.

- Trias-Portal (15): Coelophysis, Herrerasaurus, Plateosaurus, Eoraptor, Liliensternus, Mussaurus, Staurikosaurus, Melanorosaurus, Postosuchus*, Nothosaurus*, Shonisaurus*, Eudimorphodon*, Desmatosuchus*, Tanystropheus*, Dimetrodon*
- Jura-Portal (31): Brachiosaurus, Stegosaurus, Allosaurus, Diplodocus, Apatosaurus, Brontosaurus, Dilophosaurus, Ceratosaurus, Compsognathus, Archaeopteryx, Megalosaurus, Torvosaurus, Kentrosaurus, Camarasaurus, Mamenchisaurus, Monolophosaurus, Guanlong, Gigantspinosaurus, Scelidosaurus, Cryolophosaurus, Supersaurus, Barosaurus, Yangchuanosaurus, Sinraptor, Huayangosaurus, Dimorphodon*, Rhamphorhynchus*, Pterodactylus*, Plesiosaurus*, Liopleurodon*, Ichthyosaurus*
- Kreide-Portal (54): Tyrannosaurus rex, Triceratops, Velociraptor, Spinosaurus, Ankylosaurus, Parasaurolophus, Pachycephalosaurus, Giganotosaurus, Carnotaurus, Iguanodon, Deinonychus, Utahraptor, Therizinosaurus, Argentinosaurus, Gallimimus, Oviraptor, Troodon, Baryonyx, Suchomimus, Albertosaurus, Tarbosaurus, Acrocanthosaurus, Carcharodontosaurus, Edmontosaurus, Maiasaura, Corythosaurus, Styracosaurus, Pachyrhinosaurus, Protoceratops, Psittacosaurus, Euoplocephalus, Microraptor, Dreadnoughtus, Saltasaurus, Majungasaurus, Ouranosaurus, Amargasaurus, Stygimoloch, Deinocheirus, Yutyrannus, Nodosaurus, Torosaurus, Daspletosaurus, Gorgosaurus, Mapusaurus, Kosmoceratops, Pteranodon*, Quetzalcoatlus*, Tapejara*, Mosasaurus*, Elasmosaurus*, Kronosaurus*, Sarcosuchus*, Deinosuchus*

Jeder Dino zeigt seine Stats sichtbar: HP, Angriff, Verteidigung, Tempo, Spezialfähigkeit, Level, Seltenheit, Variante. Der Stärkewert für das Matchmaking bleibt versteckt.

Jede Dino-Karte zeigt: 3D-Vorschau im Klotz-Stil, Name, Zeitalter, Seltenheit (Farbe und Rahmen), Variante, Level, Stats und Spezialfähigkeit. Bei jeder Karte gibt es einen kurzen echten Fakt zur Art.

# Hybride (DNA-Labor)

Im DNA-Labor kombiniert der Spieler 2 Dinos zu einem Hybriden. Der Hybrid sieht aus wie eine Mischung beider Eltern (Körperteile und Merkmale beider Arten, im Klotz-Stil) und ist in einem Bereich stärker als seine Eltern. Die Namen sind vorläufig und müssen zentral änderbar sein.

Die 100 Hybride (Name = Eltern: Stärke):
1. Rexatops = Tyrannosaurus rex + Triceratops: erster Angriff doppelt, starker Biss
2. Raptorex = Velociraptor + Tyrannosaurus rex: schnell und hoher Biss-Schaden
3. Spinorex = Spinosaurus + Tyrannosaurus rex: hoher Angriff, Bonus in Wasser-Arenen
4. Ankyrex = Ankylosaurus + Tyrannosaurus rex: hohe Verteidigung und hoher Angriff
5. Raptoryx = Velociraptor + Pteranodon: fliegt, sehr schnell, weicht oft aus
6. Gigaspinus = Giganotosaurus + Spinosaurus: höchster Rohschaden, aber langsam
7. Allorex = Allosaurus + Tyrannosaurus rex: ausgewogen, höhere Krit-Chance
8. Carnoraptor = Carnotaurus + Velociraptor: greift immer zuerst an
9. Therizorex = Therizinosaurus + Tyrannosaurus rex: zwei Treffer pro Angriff
10. Dilophoraptor = Dilophosaurus + Velociraptor: Giftangriffe mit hohem Tempo
11. Utahspinus = Utahraptor + Spinosaurus: grosser Raptor mit Segel, Wasserbonus
12. Baryraptor = Baryonyx + Velociraptor: stark gegen Wasser-Dinos
13. Carcharex = Carcharodontosaurus + Tyrannosaurus rex: Blutung über Zeit
14. Tarbogiga = Tarbosaurus + Giganotosaurus: viel HP und viel Angriff
15. Albertoraptor = Albertosaurus + Utahraptor: Bonus für jeden Fleischfresser im Team
16. Acrospinus = Acrocanthosaurus + Spinosaurus: Spezial lädt schneller
17. Majungarex = Majungasaurus + Tyrannosaurus rex: wird bei wenig HP stärker
18. Ceratorex = Ceratosaurus + Tyrannosaurus rex: ignoriert einen Teil der Verteidigung
19. Megalosuchus = Megalosaurus + Suchomimus: robuster Allrounder
20. Torvorex = Torvosaurus + Tyrannosaurus rex: schwerer Biss, betäubt manchmal
21. Yutyraptor = Yutyrannus + Velociraptor: gefiedert, kältefest, schnell
22. Daspletogorgo = Daspletosaurus + Gorgosaurus: Chance auf Doppelbiss
23. Mapugiga = Mapusaurus + Giganotosaurus: stärker mit anderen grossen Fleischfressern im Team
24. Sinolophus = Sinraptor + Monolophosaurus: senkt das gegnerische Tempo
25. Cryolophorex = Cryolophosaurus + Tyrannosaurus rex: Eis-Element, verlangsamt
26. Deinoraptor = Deinonychus + Microraptor: Sprungangriff aus der Luft
27. Troodactyl = Troodon + Pterodactylus: sieht gegnerische Spezials früher
28. Guanloraptor = Guanlong + Velociraptor: Kombo-Muster leichter zu treffen
29. Herrerarex = Herrerasaurus + Tyrannosaurus rex: stark gegen Trias-Dinos
30. Coelophoraptor = Coelophysis + Velociraptor: extrem schnell, wenig HP
31. Stegorex = Stegosaurus + Tyrannosaurus rex: Rückschaden
32. Ankyraptor = Ankylosaurus + Velociraptor: schneller Panzer mit Keulenschwanz
33. Spinokylus = Spinosaurus + Ankylosaurus: Panzer-Segel, stark in Wasser-Arenen
34. Triceraptor = Triceratops + Velociraptor: schnelle Hornattacke
35. Pachyraptor = Pachycephalosaurus + Velociraptor: Kopfstoss betäubt
36. Pachyrex = Pachycephalosaurus + Tyrannosaurus rex: Kopfstoss plus Biss
37. Kentrorex = Kentrosaurus + Tyrannosaurus rex: Schulterstacheln, Rückschaden
38. Gigatops = Giganotosaurus + Triceratops: Riesen-Hornangriff
39. Therizitops = Therizinosaurus + Triceratops: hohe Verteidigung
40. Carnotops = Carnotaurus + Triceratops: erster Treffer doppelt
41. Allostego = Allosaurus + Stegosaurus: ausgewogen mit Stachelplatten
42. Nodorex = Nodosaurus + Tyrannosaurus rex: Krits gegen ihn schwächer
43. Euoplorex = Euoplocephalus + Tyrannosaurus rex: gepanzerter Kopf, Keulenschwanz
44. Styracorex = Styracosaurus + Tyrannosaurus rex: Rückschaden bei Bissen
45. Iguanorex = Iguanodon + Tyrannosaurus rex: höhere Krit-Chance
46. Pterorex = Pteranodon + Tyrannosaurus rex: Sturzflug-Spezial
47. Quetzarex = Quetzalcoatlus + Tyrannosaurus rex: riesiger Flieger mit viel HP
48. Mosarex = Mosasaurus + Tyrannosaurus rex: heilt sich in Wasser-Arenen
49. Sarcorex = Sarcosuchus + Tyrannosaurus rex: Biss verlangsamt
50. Deinospinus = Deinosuchus + Spinosaurus: Bonus gegen Wasser-Dinos
51. Liogiga = Liopleurodon + Giganotosaurus: Meeresmonster mit Riesenbiss
52. Kronospinus = Kronosaurus + Spinosaurus: Wasser-Titan mit viel HP
53. Tapejaraptor = Tapejara + Velociraptor: senkt gegnerischen Angriff
54. Dimorphoraptor = Dimorphodon + Velociraptor: schnelle Mehrfachtreffer
55. Rhamphoraptor = Rhamphorhynchus + Utahraptor: hohe Ausweichchance
56. Archaeonychus = Archaeopteryx + Deinonychus: Sprung- und Flugangriff
57. Ichthyoraptor = Ichthyosaurus + Velociraptor: schnellster Schwimmer
58. Postorex = Postosuchus + Tyrannosaurus rex: sehr starker erster Biss
59. Baryosaurus = Baryonyx + Mosasaurus: Spezial trifft doppelt
60. Plesiorex = Plesiosaurus + Tyrannosaurus rex: Fernbiss
61. Stegotops = Stegosaurus + Triceratops: Rückschaden
62. Ankylotops = Ankylosaurus + Triceratops: höchste Verteidigung
63. Brachiodocus = Brachiosaurus + Diplodocus: Riesen-HP, Peitschenschwanz
64. Argentibrachio = Argentinosaurus + Brachiosaurus: meiste HP im Spiel, sehr langsam
65. Dreadnokylus = Dreadnoughtus + Ankylosaurus: gepanzerter Riese
66. Parasauridon = Parasaurolophus + Iguanodon: Ruf stärkt den Angriff des Teams
67. Coryparasaur = Corythosaurus + Parasaurolophus: Team-Angriff und -Verteidigung
68. Pachytops = Pachycephalosaurus + Triceratops: betäubt oft
69. Stygitops = Stygimoloch + Triceratops: Rückschaden
70. Styracokylus = Styracosaurus + Ankylosaurus: Stachelkragen und Keulenschwanz
71. Kosmotops = Kosmoceratops + Triceratops: höhere Krit-Chance
72. Torotops = Torosaurus + Triceratops: Blocken wirkt stärker
73. Pachyrhinokylus = Pachyrhinosaurus + Ankylosaurus: hohe Verteidigung
74. Protoraptor = Protoceratops + Velociraptor: stärker, wenn er angegriffen wird
75. Psittacotops = Psittacosaurus + Triceratops: durchbricht Panzer
76. Amargadocus = Amargasaurus + Diplodocus: Rückschaden
77. Mamenchibrachio = Mamenchisaurus + Brachiosaurus: Fernangriff
78. Supercamarus = Supersaurus + Camarasaurus: regeneriert HP im Kampf
79. Ouranodon = Ouranosaurus + Iguanodon: mehr Tempo
80. Saltakylus = Saltasaurus + Ankylosaurus: gepanzerter Langhals
81. Maiamontus = Maiasaura + Edmontosaurus: heilt das Team bei einem K.O.
82. Gallovi = Gallimimus + Oviraptor: sehr schnell, stiehlt Spezial-Energie
83. Deinotheri = Deinocheirus + Therizinosaurus: Riesenklauen, hoher Schaden
84. Gigantstego = Gigantspinosaurus + Stegosaurus: Schulterstacheln und Rückenplatten
85. Huayangokentrus = Huayangosaurus + Kentrosaurus: Rückschaden
86. Scelidokylus = Scelidosaurus + Ankylosaurus: Verteidigung steigt im Kampf
87. Plateobrachio = Plateosaurus + Brachiosaurus: Bonus mit Trias-Dinos im Team
88. Mussanorus = Mussaurus + Melanorosaurus: HP steigt alle 10 Sekunden
89. Eoraptorex = Eoraptor + Tyrannosaurus rex: alle Werte leicht erhöht
90. Staurikoraptor = Staurikosaurus + Velociraptor: schnell, höhere Krit-Chance
91. Tanyplesio = Tanystropheus + Plesiosaurus: Fernangriff
92. Nothomosa = Nothosaurus + Mosasaurus: Spezial lädt schneller
93. Shonichthys = Shonisaurus + Ichthyosaurus: viel HP
94. Desmatokylus = Desmatosuchus + Ankylosaurus: Rückschaden
95. Dimetrorex = Dimetrodon + Tyrannosaurus rex: Spezial lädt schneller
96. Eudipteryx = Eudimorphodon + Pteranodon: schneller Flieger, Mehrfachbisse
97. Compsorex = Compsognathus + Tyrannosaurus rex: klein, schnell, weicht aus
98. Microspinus = Microraptor + Spinosaurus: fliegender Spino
99. Quetzamosa = Quetzalcoatlus + Mosasaurus: Bonus in Luft und Wasser
100. Brachirex = Brachiosaurus + Tyrannosaurus rex: riesige HP und starker Biss

Bei einer Fusion werden beide Eltern-Dinos verbraucht, und sie kostet Zweitwährung (Betrag offen). Wer einen Hybriden zum ersten Mal erschafft, bekommt eine kurze Enthüllungs-Animation, und der Hybrid wird im Lexikon eingetragen. Nicht gelistete Kombinationen ergeben keinen Hybriden, und das Labor zeigt das vor dem Bestätigen an.

# Leveln und Prestige

- Dinos bekommen XP aus Kämpfen.
- Beim Level-Up wächst das Modell sichtbar.
- Prestige «Fossilisieren»: Ein Dino auf Max-Level wird fossilisiert. Dafür gibt es eine permanente Trophäe und einen dauerhaften Bonus.
- Max-Level ist 999. Offen: XP pro Kampf. Standard: Die ersten Level gehen schnell, höhere Level brauchen deutlich mehr XP, sodass Level 999 ein Langzeitziel für sehr aktive Spieler ist. Zentral einstellbar machen.

# Kampfsystem

Auto-Battler wie ein Pokémon-Kampf:
1. Beide Spieler haben 3 Dinos ausgewählt. Einer steht auf dem Feld.
2. Normale Angriffe laufen automatisch.
3. Die Spezialfähigkeit lädt sich je nach Seltenheit auf, etwa alle 5 Sekunden.
4. Ist sie geladen, erscheinen leuchtende Kreise auf dem Bildschirm, die man der Reihe nach im richtigen Moment antippt. Je genauer getroffen, desto mehr Schaden.
5. Gelungene Kombos laden eine Super-Fähigkeit mit noch mehr Schaden und einer eigenen, spektakulären Animation.
6. Nach einem K.O. kommt der nächste Dino aufs Feld.
7. Wer keinen Dino mehr hat, verliert.

Regeln:
- Seltene Dinos haben stärkere Spezialfähigkeiten, aber längere und schwierigere Kreis-Muster.
- Blocken: Die gegnerische Spezialfähigkeit blitzt 1 Sekunde vorher rot auf. Wer richtig getimt blockt, bekommt 50 % weniger Schaden.
- Die restlichen HP eines Dinos bleiben während des Kampfes erhalten. Nach dem Kampf sind alle Dinos wieder voll.
- Kein freiwilliges Wechseln, kein Konter, keine Begleiter im Kampf.
- Die Kreis-Muster sind zufällig, damit niemand sie auswendig lernt oder ein Makro nutzt.
- Die Steuerung ist Kreise antippen und funktioniert auf Handy, PC und Konsole gleich.
- Siegesanimationen (auswählbar): Brüllen mit Schockwelle, Stampfen mit Staubwolke, Knochen-Feuerwerk, Meteor im Hintergrund, Krone fällt auf den Kopf, Siegestanz.
- Der Kampf ist für beide Spieler klar lesbar: HP-Balken, Spezial-Ladebalken, Super-Leiste, welcher Dino als nächstes kommt, Schadenszahlen, Treffer-Bewertung der Kombo (zum Beispiel Perfekt, Gut, Verpasst).

## Matchmaking

- Jedes Team hat einen versteckten Stärkewert aus Level, Seltenheit, Variante und Hybrid-Status der 3 Dinos.
- Die Suche findet einen ähnlich starken Gegner.
- Leicht stärker heisst nicht automatisch gewinnen: Bei Stärke 500 gegen 501 gewinnt der 501er öfter, aber nicht immer. Können (Kombos und Blocken) entscheidet mit.
- Bots nur, wenn kein Gegner gefunden wird. Der Bot hat einen ähnlichen Stärkewert und spielt glaubwürdig, mit gelegentlichen Fehlern.

## Modi

- 1v1 gegen Spieler
- Freundeskampf
- Boss-Raids: mehrere Spieler kämpfen gemeinsam gegen einen riesigen Boss-Dino (Belohnungen und Spielerzahl offen)

# Belohnungen und Wirtschaft

- Siege bringen Glück (siehe oben), etwas Zweitwährung, XP und Fortschritt im Saison-Pass.
- Zweitwährung: Pro Sieg gibt es sehr wenig davon. Man kann sie auch mit Robux kaufen. Damit kauft man bessere Packs. Der Name ist offen.
- Saison-Pass mit Gratis-Spur und Premium-Spur. Die Gratis-Spur ist bewusst schwach, die guten Belohnungen sind in der Premium-Spur.

# Robux-Angebote

Gamepasses:
- 2× Glück
- Mehr Inventarplätze
- VIP-Lounge
- Triple Open, Auto Open, Fast Open
- Mehr Begleiter-Slots: 5, 10 und 20

Einzelkäufe:
- Glückstrank (30 Minuten)

# Begleiter, Sammeln und Soziales

- Begleiter: Dinos laufen dem Spieler in der Lobby nach wie Pets und geben nur einen passiven Glücksbonus. Sie kämpfen nicht mit. 3 Slots gratis, mit Robux 5, 10 oder 20.
- Dino-Park/Museum: Jeder Spieler stellt Dinos in seinem eigenen Park aus. Andere Spieler können den Park besuchen.
- Dino-Lexikon: Sammelbuch mit allen Dinos, Varianten und Hybriden. Ziel ist die komplette Collection. Nicht gefundene Einträge sind als Silhouette sichtbar.
- Handel: Spieler tauschen Dinos. Jeder Tausch braucht ein Bestätigungsfenster. Beide sehen genau, was sie geben und bekommen. Kurz vor dem Bestätigen kann nichts mehr ausgetauscht werden.
- Bestenlisten: Meiste Siege, seltenste Sammlung (höchster Raritätswert), höchstes Dino-Level.

# Nicht bauen

- Kein Kartenfuser
- Keine Mutationen (ersetzt durch Hybride)
- Keine Begleiter im Kampf
- Keine Verletzungen nach dem Kampf
- Kein Pity-System
- Kein Graben, keine Eier
- Noch nicht: Events (Meteor-Event, Halloween, Weihnachten, Admin-Events, Zeitreise-Event in die Eiszeit), Dino-Rennen, Drachen und mythische Kreaturen. Baue die Systeme aber so, dass Events mit zeitlich limitierten Dinos und Glücks-Multiplikatoren später leicht ergänzt werden können.

# Technische Qualität

- Alles, was Wert hat, entscheidet der Server: Ziehen, Glück, Kampfergebnis, Fusion, Handel, Käufe. Der Client zeigt nur an. Kein Exploit darf Karten, Glück oder Währung erzeugen.
- Spielstände werden zuverlässig gespeichert: Sammlung, Level, Glück, Serie, Währung, Pass-Fortschritt, Park, Lexikon. Nach einem Absturz oder Serverwechsel ist nichts verloren.
- Alle Werte (Chancen, Glück, XP, Preise, Hybrid-Namen, Stats) stehen zentral in Konfigurationstabellen, damit der Designer sie ohne Code-Umbau ändern kann.
- Das Spiel läuft flüssig auf schwachen Handys, auch mit vielen Begleitern und Dinos im Park.

# Situationen, die sauber funktionieren müssen

- Ein neuer Spieler ohne Karten: Er wird zum ersten Portal geführt, zieht seine ersten Karten, stellt ein Team zusammen und landet in einem fairen ersten Kampf.
- Ein Spieler hat weniger als 3 Dinos: Er kann noch nicht kämpfen und sieht, warum.
- Das Inventar ist voll: Der Spieler wird vor dem Ziehen gewarnt und kann Dinos verkaufen oder Plätze kaufen.
- Ein Gegner verlässt den Kampf: Der verbleibende Spieler gewinnt und bekommt die volle Belohnung.
- Die Verbindung bricht während des Ziehens ab: Die Karte ist trotzdem gespeichert.
- Ein Handel wird von einer Seite abgebrochen oder ein Spieler verlässt das Spiel: Nichts wird übertragen.
- Auto Open läuft weiter, wenn das Inventar voll wird: Es stoppt mit Hinweis.
- Server-Ansagen bei vielen seltenen Zügen gleichzeitig stapeln sich lesbar und überdecken nicht den Kampf.

# Woran man ein exzellentes Ergebnis erkennt

- Das Ziehen eines Secret fühlt sich an wie ein Ereignis für den ganzen Server.
- Jeder der 100 Dinos und Hybride ist im Klotz-Stil sofort erkennbar und erreicht die Detailtiefe des Rex.
- Ein Kampf dauert etwa 1 bis 2 Minuten, und gutes Spiel ist spürbar belohnt.
- Die Menüs sind klar, gross genug für Daumen und nie mehr als zwei Tipps vom Ziel entfernt.
- Zahlen, Chancen und Boni sind ehrlich und überall gleich angezeigt.

# Vorgehen und Lieferung

Baue zuerst den spielbaren Kern (Lobby, Ziehen mit allen Seltenheiten, Varianten und Animationen, Team-Auswahl, Kampf mit Kombos und Blocken, Speichern), dann die übrigen Systeme. Liefere am Ende eine Liste aller Standardwerte, die du für offene Punkte gesetzt hast, und aller Stellen, die noch Modelle oder Animationen brauchen.
