# Mapgenerator

Jede Stage hat ihre eigene Map. Die Stage-Nummer ist der Startwert des Generators: Stage 7 ist
immer dieselbe Map, aber eine andere als Stage 2. Im Koop bauen alle Spieler dieselbe Map aus
derselben Nummer.

Code: `data/map_gen.gd` (Generator), `scripts/world/stage.gd` (Kollision und Grafik).

## Aufbau einer Map

Eine Map ist eine Kette aus **Arenen** und **Übergängen**.

- **Arena:** ebener Boden, auf dem eine Welle gekämpft wird, gefüllt mit den Bauten der
  Region. Die Bauten sind die Plattformen: Man steht auf dem Dach, dem Deck, der Zinne oder
  dem Ast. Von unten springt man hindurch.
- **Übergang:** verändert die Höhe des Bodens oder unterbricht ihn.
- **Boss-Arena:** immer am Ende, breit und eben.

Der Boden liegt nicht mehr überall auf derselben Höhe. Er steigt und fällt um bis zu etwa
260 Pixel.

### Übergänge

| Baustein | Was er ist |
|---|---|
| Weg | ein kurzes ebenes Stück |
| Treppe | zwei bis vier Stufen nach oben oder unten |
| Klippe | eine Wand von 170 bis 250 Pixeln, nach oben mit Simsen zum Klettern |
| Grube | eine Lücke im Boden, breite Gruben haben einen Trittstein |
| Brücke | eine lange Grube mit einer zerbrochenen Brücke aus einzelnen Planken |
| Inseln | gar kein Boden, nur schwebende Inseln in wechselnder Höhe |
| Himmelsturm | Plattformen im Zickzack weit nach oben, oben ein Leerenkristall |

### Arena-Bauten

| Vorlage | Was sie ist |
|---|---|
| offen | zwei, drei einzelne Bauten, viel Boden |
| verstreut | viele Bauten nebeneinander, manche mit zwei oder drei Etagen |
| Etage | ein oberes Stockwerk über die ganze Arena mit Lücken, darüber einzelne Stücke |
| Stapel | ein hoher Bau in der Mitte mit drei Etagen |
| Aufgang | große Stufen hinauf zu einer langen Galerie |

## Baukasten pro Region

Jede Region bevorzugt andere Bausteine und baut sie in anderen Maßen (`MapGen.KITS`).

| Region | Übergänge | Arenen | Die Plattformen sind |
|---|---|---|---|
| Ascheheim | Treppen, zerbrochene Brücken | Etagen, verstreute Häuser | Hausdächer mit Fenstern und Türen darunter |
| Nebelhafen | Wasser zwischen den Schiffen, Stege | lange Decks, Masten | Schiffsdecks mit Rumpf, Krähennester am Mast |
| Sonnenfeste | Treppen und Klippen | Aufgänge, Stapel | Zinnen auf Sandsteinmauern mit Torbögen |
| Waldtempel | Hängebrücken, Schluchten | viele kleine Bauten | Äste an dicken Stämmen |
| Himmelsriss | Inselketten über dem Abgrund | verstreut, Stapel | Platten auf zerbrochenen Säulen, schwebende Felsen |

Dieselbe Vorlage und derselbe Übergang kommen nie zweimal hintereinander.

## Regeln im Spiel

- **Absturz:** Wer in eine Grube fällt, verliert 8 % seines Lebens und steht wieder am
  letzten festen Boden. Ein Absturz tötet nie.
- **Arenen:** Die Arena-Wände stehen auf dem ebenen Boden der Arena. Gegner können eine Arena
  nicht verlassen und deshalb auch nicht in Gruben fallen.
- **Boss-Arena:** liegt immer auf Höhe 0.
- **Akte:** In Akt III stehen weniger Bauten in den Arenen. In Akt IV sind es mehr, und die
  Himmelstürme sind eine Etage höher.

## Prüfung

Ein Skript baut die Maps für Stage 1 bis 45 und prüft: Jedes Stück Boden und jede Plattform
ist vom Start aus erreichbar, jede Arena ist eben, der Boss steht auf Höhe 0, der Boden
bleibt im erlaubten Band, und jede Map hat mindestens einen Leerenkristall.

## Besonderheiten der Regionen

Jede Region bekommt eine eigene Regel (`mechanic` im Baukasten). Sie gilt für Spieler und Gegner.

- **Ascheheim, brüchige Dächer** (`scripts/world/crumble_platform.gd`): Ein Teil der oberen
  Stockwerke und der Brückenplanken hat Risse. Wer gut eine halbe Sekunde darauf steht, bricht
  ein; nach etwa drei Sekunden ist das Stück wieder da. Das erste Stockwerk über dem Boden ist
  immer fest, und nie sind zwei Planken hintereinander brüchig. Stage 1 hat keine brüchigen
  Stücke. In Akt II sind es mehr.
- **Nebelhafen, Flut** (`scripts/world/tide.gd`): Alle 26 Sekunden steigt das Wasser für rund
  zehn Sekunden über den Boden. Vorher läutet eine Warnung ("DIE FLUT KOMMT"). Im Wasser sind
  Spieler und laufende Gegner langsamer, Spieler verlieren 1,5 % Leben pro Sekunde (nie
  tödlich). Die Decks bleiben trocken, die Boss-Arena auch.
- **Nebelhafen, Kranplattformen** (`scripts/world/moving_platform.gd`, Liste `movers` in der
  Karte): Breite Wasserstellen ab Stage 7 überquert man auf einer Plattform an Ketten.

- **Sonnenfeste, Treibsand und Sonnenstrahl** (`scripts/world/map_zone.gd`, Liste `zones`):
  Helle Sandflächen in den Arenen bremsen alle, die hindurchlaufen. Ab der zweiten Arena
  wandert ein Sonnenstrahl hin und her. Er kostet Spieler 3 % Leben pro Sekunde (nie tödlich)
  und blendet Gegner, die dann langsamer sind. Unter jeder Plattform ist Schatten.
- **Waldtempel, Dunkelheit und Hängebrücken:** Manche Arenen liegen im Dunkeln, nie die erste
  und nie zwei hintereinander. Hell ist nur der Umkreis der Spieler. Brücken hängen an Seilen.
- **Himmelsriss, Risswind** (`scripts/world/rift_wind.gd`): Alle 21 Sekunden weht für
  viereinhalb Sekunden eine Böe, abwechselnd nach rechts und links, und schiebt Spieler und
  Gegner mit. Die Boss-Arena bleibt windstill. Manche Inseln brechen weg (`crumble_island`),
  und je Inselstrecke kann eine Insel auf und ab treiben (`movers` mit `look: island`).

Flut, Kräne, Sonnenstrahl und Wind laufen nach `MapClock`: solo nach Spielzeit, im Koop nach
der Uhrzeit, damit alle dasselbe sehen, ohne dass Daten geschickt werden. Brüchige Stücke
rechnet jedes Gerät für sich.

## Drei Wege (Gabelungen)

Einmal pro Karte (ab 6 Wellen zweimal) teilt sich der Weg vor einer Welle (`MapGen._fork`, Liste
`forks`, Skript `scripts/world/places/fork.gd`). Zwei Schilder zeigen nach oben und unten.

| Weg | Was dort ist |
|---|---|
| Oben | Lichttore geben für eine Sekunde Tempo, ein Sprung trägt dann bis zum nächsten Dach. Schnellster Weg, alle Lichter = "Perfekter Lauf!" (XP) |
| Mitte | der normale Weg, über das Loch springen oder hineinfallen |
| Unten | Tunnel mit Düsen (5 % Leben, nie tödlich), Lichter geben Energie, am Rand eine zugemauerte Schatzkammer |

- Die Wellen bleiben auf dem Hauptweg, alle drei Wege treffen sich davor wieder. Im Koop verpasst
  deshalb niemand einen Kampf, egal wer wo läuft.
- Tunnel sind Bodenstücke mit `lid` (Höhe des Wegs darüber) wie die Keller; `ground_at()` nennt den
  Weg, `hollow_at()` ist wahr.
- Geheimnisse = Keller und Schatzkammern (`ObjectData.secrets`). Gefundene stehen je Stage als Bits in
  `GameState.secrets` und werden gespeichert. Die Kammer gibt beim ersten Mal eine Erinnerung oder
  Meisterungs-Erfahrung, danach nur noch Leben, Energie und XP. Die tägliche Stage zählt nicht.

## Weltkarte

`scripts/ui/world_map.gd` (Bild: `map_art.gd`) ist die Stageauswahl: Titel (Taste M), Pausenmenü und
Game Over. Eine Seite pro Akt, ein Punkt pro Stage. Unter Wolken liegt, was noch nicht erreicht ist
(ohne Namen, nichts wird verraten). Rechts steht, was in der Stage noch fehlt: Boss, Geheimnisse,
Herausforderungen, Erinnerungen, Bestzeit. Ab Akt IV zeigt die Karte die Wachfeuer.

Die Insel ist ein Bild (`assets/map/aurem.webp`). `tools/map/make_world_map.py` malt es aus einem
Höhenfeld mit Licht und Schatten, dazu die Wolke (`cloud.webp`). Umrisse und Marker (`LANDS`, `SPOTS`)
stehen dort und in `map_art.gd`, beide müssen gleich bleiben. Straße, Wolken, Rauch, Leuchtturm und das
Licht des Akts legt `map_art.gd` darüber. Bei „Blitze verringern“ steht alles still.

## Große Orte

Jede Karte hat in der zweiten Hälfte einen großen Ort (`MapGen` Liste `places`, Skripte in
`scripts/world/places/`). Welcher, bestimmt die Region:

| Region | Ort | Was passiert |
|---|---|---|
| Ascheheim | Glockenturm | innen hinauf, das Feuer steigt hinterher, am Ende stürzt die Glocke ab |
| Nebelhafen | Schiff im Sturm | eine Welle an Deck, Brecher fegen über alle, die unten stehen |
| Sonnenfeste | Spiegelsaal | eine Welle, Treffer drehen die Spiegel und lenken den Strahl auf Gegner |
| Waldtempel | Riesenbaum | durch den hohlen Stamm, Pilze schleudern nach oben |
| Himmelsriss | Freier Fall | Sekunden im Sturz zwischen Trümmern, eine Lichtspur zeigt den Weg |

- Feuer, Brecher und Felsen kosten nur etwas Leben und töten nie. Kein Ort kann versperrt sein.
- Mauern stehen in `solids`, Bodenstücke mit `look` malt der Ort selbst.
- `extra` ist die Zeit in Sekunden, die der Ort beim Eilmarsch zusätzlich gibt.

**Arenen** sind 1120, 1400 oder 1760 Pixel breit (`half`), dazu kommt die Vorlage „Terrassen“ mit
Stufen im Boden. In den breiten folgt die Kamera, und Pfeile zeigen auf Gegner außerhalb des
Bildes. Gegner springen Stufen hinauf (`enemy_body._step_up`).

## Interaktive Objekte

`data/object_data.gd` stellt sie auf die fertige Karte (Liste `objects`), die Skripte liegen in
`scripts/world/objects/`. Alles, was auf einen Treffer reagiert, schimmert golden.

| Objekt | Wirkung | Wo vor allem |
|---|---|---|
| Glocke | betäubt alle Gegner in der Nähe | Ascheheim, als Ersatz auch anderswo |
| Kranlast | Schlag auf die Winde lässt die Kiste fallen | Nebelhafen |
| Sonnenspiegel | wirft einen Lichtstrahl in Schlagrichtung | Sonnenfeste |
| Stamm an Seilen | schwingt und räumt eine Reihe Gegner ab | Waldtempel |
| Schwerkraftkristall | hebt Gegner hoch und schmettert sie zu Boden | Himmelsriss |
| Sprengfrucht, Fass, Glutkrug, Rissblase | explodiert und zündet die Nachbarn | überall |
| Ranke, Seil | im Sprung greifen, schwingen, mit Sprung loslassen | über Gruben |
| Rissiger Boden | drei Treffer oder ein starker öffnen einen Keller mit Truhe | zwei pro Karte |

- Objekte schaden nur Gegnern. Der Schaden ist ein Anteil am vollen Leben des Gegners
  (`ObjectData.SHARE`), Bosse bekommen davon nur 6 Prozent, Elite 60 Prozent.
- **Koop:** Wer trifft, schickt `obj` mit der Nummer des Objekts. Alle zeigen die Wirkung,
  Schaden macht nur der Gastgeber. Truhen und Seile hat jeder Spieler für sich.
- **Angriffe** melden sich über `map_object.strike()`: Schlagkombo, Geschosse, Strahl,
  Mahlstrom und alles, was `explode()` benutzt. Doppelgänger lösen nichts aus.
- **Kleinigkeiten** (`scripts/world/small_life.gd`): Gras biegt sich, Laternen schwingen, Krüge
  zerbrechen und geben etwas Energie, Vögel fliegen auf, Explosionen hinterlassen Spuren.

## Gegner und Kulisse

- **Auftritt aus der Kulisse** (`stage_director._scenery_spot`): Schützen, Bomber und
  Schamanen beziehen meist Posten auf Dächern, Decks und Mauern der Arena. Nahkämpfer kommen
  etwa zur Hälfte aus den Türen unter den Bauten, aber nie direkt neben einem Spieler. Alle
  anderen fallen wie bisher am Rand herein. Brüchige Stücke sind nie ein Posten.
- **Boss-Arenen** (`MapGen.BOSS_ARENAS`): Jeder Meister kämpft auf eigenem Boden. Ascheheim
  hat den Dorfplatz mit zwei Dächern und Glockenhaus, der Nebelhafen das Admiralsdeck mit zwei
  Mastkörben, die Sonnenfeste Terrassen bis zur Throngalerie, der Waldtempel Äste auf zwei
  Höhen und der Himmelsriss fünf Inseln. Dort ist nichts brüchig, und ein Boss lässt sich von
  oben fallen, wenn sein Ziel unten steht.

## Akte

Dieselbe Region ist in jedem Akt ein anderer Ort (`_Builder._act_variant`):

- **Akt I:** der Baukasten der Region, wie oben beschrieben.
- **Akt II, Die Echos:** zerstört. Mehr Gruben und Brücken, den Brücken fehlen Planken, mehr
  verstreute Trümmer in den Arenen, in Ascheheim mehr brüchige Dächer.
- **Akt III, Die Erste Wächterin:** Prüfungsgelände der Meister. Geordnet, viele Treppen und
  hohe Bauten, kaum Gruben.
- **Akt IV, Das Namenlose:** Der Boden ist zerrissen, überall Inselstrecken, mehr Trümmer in
  der Luft, höhere Himmelstürme.
- **Ewige Wacht (ab Stage 21):** Jede Karte leiht sich Stücke aus einer zweiten Region.

## Aussehen

- **Hintergrund** (`scripts/world/backdrop_art.gd`): Jede Region hat ihr eigenes gemaltes
  Panorama aus drei bis sechs Schichten: Aschenberg und Nachtdorf, Meer mit Leuchtturm und
  Flotte, Dünen mit Steinkönigen und Festung, tiefer Wald mit Tempel, zerrissene Inseln mit
  Stücken aus ganz Aurem. `parallax_background.gd` verschiebt die Schichten nur noch.
- **Welt** (`scripts/world/region_art.gd`): Boden, Gruben, Häuser, Schiffe, Mauern, Bäume und
  Säulen. Die Oberkante ist immer genau da, wo die Kollision ist.
- **Vordergrund** (`scripts/world/foreground.gd`): dunkle Formen vor der Kamera, nie höher als
  der Boden. Die Option „Dunkler Hintergrund“ schaltet sie ab.
- **Akte:** Akt II ist matt und rußig, Akt III klar und hell, Akt IV violett mit schwarzer
  Sonne (`parallax_background._tone`).
- **Leistung:** Alles, was sich nicht bewegt, wird mit `MeshBrush` zu einem einzigen Netz pro
  Abschnitt. Ein Bild braucht so etwa 35 statt 150 bis 200 Zeichenaufrufe. Neue Kulisse also
  immer mit dem Pinsel zeichnen, nie direkt auf den Knoten.

## Noch offen

Balance der Regeln (Flut, Sonnenstrahl, Wind) nach echtem Spielen, Test am Handy und im Koop.
