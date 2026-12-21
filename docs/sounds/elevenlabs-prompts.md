# ElevenLabs-Prompts: Dino-Sounds (16.12.2026)

Die Nummern entsprechen dem Sound-Vorhörer (Test-Konsole → „Sounds anhören“).
Die Prompts sind auf Englisch, weil ElevenLabs damit die besten Ergebnisse liefert.

**So vorgehen:**
- Soundeffekte im Werkzeug **Sound Effects** erzeugen. Die Länge in Sekunden steht bei jedem Prompt.
- „Prompt influence“ auf etwa 0,5 setzen.
- Pro Prompt 4 Varianten erzeugen und die beste nehmen.
- Die Kampfmusik (Nr. 2) im Werkzeug **Music** erzeugen.

**Stil für alle (passt zum Spiel):** Comic-Steinzeit, kurz und knackig, Holz, Knochen, Stein, Schuppen, Dino-Laute; hell und freundlich wie ein Roblox-Spiel. Keine Stimmen, keine realistische Gewalt, keine langen Musik-Stücke.

Wo ein Prompt nicht genau trifft, hilft es, diesen Satz anzuhängen:
`cartoony prehistoric dinosaur game, punchy, clean, no voice, no music`

---

## Musik

### Nr. 2 – Kampfmusik (battleMusic) · Werkzeug „Music“, 60–90 s, nahtlos loopbar
```
Upbeat, energetic battle loop for a colorful cartoon dinosaur card-battle game. Tribal drums and big taiko hits, wooden marimba and bone xylophone riffs, plucky strings, short brass stabs, a playful jungle vibe with tension but not dark. 140 BPM, driving rhythm, no vocals, no long intro, seamless loop.
```

---

## Menü

### Nr. 3 – Klick (click) · 0,2 s · *nur ausprobieren, sonst bleibt der alte*
```
Short satisfying UI click, a small wooden knock on a hollow bamboo stick with a soft bubbly pop, cartoony, very short and clean
```

---

## Spielzeit

### Nr. 9 – Spielzeit-Belohnung bereit (playtimeReady) · 1,0 s
```
Cheerful notification chime for a reward that is ready, two bright marimba notes going up with a tiny sparkle, friendly prehistoric cartoon style, short
```

---

## Rebirth und Welten

### Nr. 14 – Neue Welt freigeschaltet (worldUnlock) · 2,5 s
```
Epic but short unlock sound, a heavy stone gate rumbles open, then a triumphant tribal drum hit and a bright magical shimmer, a distant friendly dinosaur call at the end, cartoony adventure game
```

### Nr. 15 – Gesperrtes Portal (portalLocked) · 0,8 s
```
Short denied sound, a dull thud of a stone slab that will not move plus a low wooden bonk, a magical portal fizzles out, cartoony, not harsh
```

---

## Shop und Events

### Nr. 16 – Shop öffnet sich (shopOpen) · 0,8 s
```
Shop window opening, a wooden shutter swings open with a cheerful coin jingle and a soft whoosh, cartoony prehistoric market stall
```

### Nr. 23 – Boost abgelaufen (boostEnd) · 1,0 s
```
Power-up ending, a magical shimmer fades down with a soft descending wooden flute note and a little puff, gentle, not sad, cartoony
```

---

## Kampf

### Nr. 24 – Normaler Treffer (hit) · 0,3 s
```
Punchy cartoon impact, a dinosaur tail whacks a scaly body, a thick thump with a small wooden crack, satisfying game hit, no blood
```

### Nr. 25 – Spezial-/Super-Einschlag (hitSpecial) · 0,8 s
```
Big special attack impact, a heavy dinosaur stomp slams down, deep boom with rock debris crumbling and a quick magical whoosh, powerful but cartoony
```

### Nr. 26 – Dino K.O. (ko) · 1,2 s
```
Cartoon dinosaur knocked out, a heavy body thud on the ground, a dizzy descending wobble sound and a small tired dinosaur groan, funny not violent
```

### Nr. 27 – Block gelungen (block) · 0,4 s
```
A dinosaur blocks an attack with its armored shield of bone, solid hollow clack of bone on bone with a short metallic-free ring, clean game block sound
```

### Nr. 28 – Block zu früh/zu spät (blockFail) · 0,5 s
```
Failed block, a clumsy wooden clatter as a bone shield slips, short off-key bonk, cartoony mistake sound
```

### Nr. 29 – Warnung: gleich kommt eine Spezial (blockWarning) · 0,8 s
```
Short warning cue before an enemy special attack, a rising tribal drum roll with a sharp dinosaur hiss at the end, tense but cartoony, clear signal
```

### Nr. 31 – Kombo „Gut“ (comboGood) · 0,4 s
```
Positive rhythm hit, a crisp marimba note with a light woodblock tap, cheerful, short and clean
```

### Nr. 32 – Kombo „Verpasst“ (comboMiss) · 0,4 s
```
Missed rhythm hit, a soft hollow wooden thunk with a low descending note, cartoony and gentle, short
```

### Nr. 33 – Super-Leiste voll (superReady) · 1,0 s
```
Super attack charged and ready, a rising magical energy swell with crackling amber sparks and a short powerful dinosaur growl, exciting game cue
```

### Nr. 34 – Super wird ausgelöst (super) · 1,5 s
```
Massive super attack release, a huge dinosaur roar layered with a big whoosh and a deep earth-shaking boom, epic cartoon power move, short
```

### Nr. 35 – Sieg (victory) · 3,0 s · *kurz, kein langes Musikstück*
```
Short victory fanfare for a cartoon dinosaur game, tribal drums and bright marimba play a happy three-note win jingle, a cheerful dinosaur roar on top, ends cleanly, about three seconds
```

---

## Kampf (weitere)

### Nr. 40 – Perfekt geblockt (blockPerfect) · 0,7 s
```
Perfect parry, a crisp bone shield clang followed by a bright sparkly chime and a quick whoosh, very satisfying, cartoony game reward sound
```

### Nr. 47 – Ausholen vor einer Spezial (specialWindup) · 1,0 s
```
A dinosaur winds up a special attack, deep inhale-like whoosh rising in pitch, claws scraping stone and a low rumbling growl building up, cartoony tension
```

### Nr. 48 – Kombo-Kreis erscheint (comboAppear) · 0,3 s
```
Small target circle pops up, a quick bubbly pop with a light woodblock tick, clean UI cue, very short
```

---

## Zieh-UI

### Nr. 56 – Name und Seltenheits-Band poppen auf (bannerPop) · 0,5 s · *nur ausprobieren, sonst bleibt er*
```
Banner pops onto the screen, a snappy cartoon pop with a short sparkly swoosh, cheerful reveal, very short
```
Hinweis: Nr. 56, 17 und 67 benutzen im Moment denselben Sound. Wird Nr. 56 getauscht, muss auch `DrawUIController.EggShow` angepasst werden, dort steht die ID ein zweites Mal.

### Nr. 67 – Server-Ansage (announce) · 0,8 s
```
Short server-wide announcement cue, a bright tribal horn blast made of a hollow bone, with a small drum hit and a sparkle, attention-grabbing but friendly, short
```

---

## Spielfigur

### Nr. 69 – Schritte, je Untergrund eine eigene Art · 0,4 s pro Schritt, je 3–4 Varianten
Einzelne Schritte erzeugen, keine Schrittfolge. Das Spiel spielt sie dann je nach Untergrund ab.
- **Gras / Dschungel**
  ```
  Single footstep on soft jungle grass and leaves, light rustle, cartoony, one step only
  ```
- **Sand / Sandstein**
  ```
  Single footstep on dry sand and sandstone, soft gritty crunch, one step only
  ```
- **Schnee / Eis**
  ```
  Single footstep in fresh snow, crisp soft crunch, one step only
  ```
- **Stein / Fels**
  ```
  Single footstep on hard stone, short dry tap with a little grit, one step only
  ```
- **Holz (Brücken, Plattformen)**
  ```
  Single footstep on a wooden plank bridge, hollow knock, one step only
  ```

### Nr. 71 – Landen nach einem Sprung (charLanding) · 0,4 s
```
Character lands after a jump, soft cartoony thump on the ground with a tiny dust puff, short and light
```
