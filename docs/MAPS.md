# Mapgenerator

Jede der 20 Story-Stages ist nach einer **eigenen Idee** gebaut. Ab Stage 21 und in der täglichen
Stage mischt der Generator drei verschiedene Ideen. Das ergibt 20 × 19 × 18 = 6.840 Reihenfolgen,
in fünf Regionen also 34.200 Grundkarten, dazu die Würfel in jeder Idee. Die Stage-Nummer ist der
Startwert: Im Koop bauen alle Spieler dieselbe Map aus derselben Nummer.

Code: `data/map_gen.gd` (Generator, Beschreibung der Daten), `data/map_builder.gd` (Bausteine),
`data/ideas/*.gd` (eine Datei pro Idee), `scripts/world/stage.gd` (Kollision und Grafik).

## Die 20 Ideen

| Stage | Datei | Idee |
|---|---|---|
| 1 | `village` | durch brennende Häuser, über Dächer und Keller |
| 2 | `fleet` | von Schiff zu Schiff, jedes sinkt hinter dem Spieler |
| 3 | `ascent` | Terrasse über Terrasse hinauf, Tore und rollende Felsen |
| 4 | `doors` | ein Tempel voller Türen, Reihenfolge der Räume frei |
| 5 | `plunge` | Felsplatten im Riss, die wegbrechen, wenn ihre Gruppe besiegt ist |
| 6 | `chase` | von rechts nach links, die Maske jagt hinterher |
| 7 | `flood` | ein Turm, in dem das Wasser steigt und den Spieler hinaufträgt |
| 8 | `sands` | Dünen und Kammern unter dem Sand, ein Wurm |
| 9 | `lanterns` | hinab durch die Dunkelheit, Lampen öffnen die Tore |
| 10 | `hall` | ein einziger Saal, der sich nach jeder Gruppe verwandelt |
| 11 | `trials` | eine Pagode, jedes Stockwerk mit eigener Prüfung |
| 12 | `lift` | ein Aufzug in die Tiefe mit Halt an Seitenhöhlen |
| 13 | `helix` | eine Treppe um den Turm, Glas lenkt Licht auf die Tore |
| 14 | `memories` | Stücke aus allen Regionen, die Bauten springen zwischen zwei Tagen |
| 15 | `two_worlds` | zwei Welten am selben Ort, Kristalle schalten um |
| 16 | `upside_down` | Tore stellen die Welt auf den Kopf |
| 17 | `voyage` | fliegende Schiffe, das nächste legt an, sobald man auf dem davor steht |
| 18 | `black_sun` | ihr Auge verbrennt alles, was nicht im Schatten steht |
| 19 | `vanishing` | Boden gibt es nur in der Nähe des Spielers, Glühwürmchen zeigen den Weg |
| 20 | `last_climb` | der Berg durch alle fünf Regionen, ein Wachfeuer auf jeder Terrasse |

## Eine Idee schreiben

Eine Idee erweitert `MapBuilder` und baut in `lay()` von (`x`, `y`) aus ihre Strecke mit `n` Gruppen:

- `begin()` am Anfang, `end_right()` am Ende (oder `leave`, `out_dir`, `door_out` selbst setzen).
- Genau `n` mal `arena()`: der Kampfplatz einer Gegnergruppe. `bare` heißt: keine Zufallsobjekte darin,
  `tight`: niemand steht verstreut auf dem Weg dorthin.
- Man darf an allen Gruppen vorbeilaufen. Nur wo der Weg den Sieg braucht (Tor, Tür, Fels, der wegbricht),
  setzt die Idee `must = true`. `late` heißt: die Gruppe kommt erst, wenn die davor besiegt ist (Saal, Aufzug).
- `mark()` setzt Punkte entlang des Wegs, in der Reihenfolge, in der man sie geht. Hinweispfeile,
  Rettung nach einem Sturz und der Testläufer folgen ihnen.
- Alles mit eigener Regel ist ein `place()` mit einem Skript in `scripts/world/places/`
  (eingetragen in `stage.gd`). `after` und `until` zählen besiegte Gruppen der Idee, `MapGen.compose`
  rechnet sie um. Wo es ohne Sieg weitergehen soll, fragt der Ort `MapGen.reached` oder die Position des Spielers.
- `story` ist wahr in der Story-Stage. Sonst gehört Abwechslung aus `rng` dazu, und die Idee muss mit
  1 bis 9 Gruppen, in jeder Region und gespiegelt funktionieren (`turns = false`, wenn nicht).
- Fallen und Gefahren kosten Leben, töten aber nie. Regeln gelten möglichst auch für Gegner.

Durch Türen und Risse (`scripts/world/places/portal.gd`) geht man nur auf Knopfdruck (Aktion `use`: V,
Steuerkreuz rechts, Handy GEHEN), nie durch bloßes Vorbeilaufen (Wunsch von Marcel).
Im Mix verbindet ein Riss in der Luft zwei Strecken (`portal`, Aussehen `rift`). Die Boss-Arena liegt
immer auf Höhe 0. Plattformen mit `groups` kommen und gehen zusammen (`platform_group.gd`).

### Arena-Bauten

Was in den Arenen steht (`MapBuilder.fill`):

| Vorlage | Was sie ist |
|---|---|
| offen | zwei, drei einzelne Bauten, viel Boden |
| verstreut | viele Bauten nebeneinander, manche mit zwei oder drei Etagen |
| Etage | ein oberes Stockwerk über die ganze Arena mit Lücken, darüber einzelne Stücke |
| Stapel | ein hoher Bau in der Mitte mit drei Etagen |
| Aufgang | große Stufen hinauf zu einer langen Galerie |

## Baukasten pro Region

Jede Region baut dieselben Vorlagen in anderen Maßen und Häufigkeiten (`MapGen.KITS`).

| Region | Arenen | Die Plattformen sind |
|---|---|---|
| Ascheheim | Etagen, verstreute Häuser | Hausdächer mit Fenstern und Türen darunter |
| Nebelhafen | lange Decks, Masten | Schiffsdecks mit Rumpf, Krähennester am Mast |
| Sonnenfeste | Aufgänge, Stapel | Zinnen auf Sandsteinmauern mit Torbögen |
| Waldtempel | viele kleine Bauten | Äste an dicken Stämmen |
| Himmelsriss | verstreut, Stapel | Platten auf zerbrochenen Säulen, schwebende Felsen |

Dieselbe Vorlage kommt nie zweimal hintereinander.

## Regeln im Spiel

- **Absturz:** Wer in eine Grube fällt, verliert 8 % seines Lebens und steht wieder am
  letzten festen Boden. Ein Absturz tötet nie.
- **Arenen:** ebener Boden für eine Gruppe, ohne Wände.
- **Boss-Arena:** liegt immer auf Höhe 0 und ist als einzige zu, solange gekämpft wird.
- **Wach** kämpft ein Gegner auf dem zusammenhängenden Boden, auf dem er steht (`MapGen.stretch`). Ist der
  Spieler woanders, folgt er ihm entlang des Wegs (`MapGen.route`) über Gruben, Stufen und Portale.

## Prüfung

- `tests/smoke.gd`, Einheit `_mixes`: jede Idee mit 1, 2, 5 und 9 Gruppen und 60 Mischungen. Unter jedem
  Punkt des Wegs ist etwas zum Stehen, nirgends steckt er im Fels, jede Arena hat Boden.
- `tests/walker.gd` läuft Karten wirklich durch, nur mit Laufen und Springen:
  `WALK=1,2,21 godot --headless --fixed-fps 60 --script res://tests/walker.gd`, mit `MIX=5,9,2` eine
  bestimmte Mischung.

## Besonderheiten der Regionen

Diese Regeln stecken in einzelnen Ideen (Flut in `fleet`, Wind in `plunge`, Sand in `sands`) und
gelten für Spieler und Gegner.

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

In Stage 18 teilt sich der Weg vor einer Gruppe (`MapBuilder._fork`, Liste
`forks`, Skript `scripts/world/places/fork.gd`). Zwei Schilder zeigen nach oben und unten.

| Weg | Was dort ist |
|---|---|
| Oben | Lichttore geben für eine Sekunde Tempo, ein Sprung trägt dann bis zum nächsten Dach. Schnellster Weg, alle Lichter = "Perfekter Lauf!" (XP) |
| Mitte | der normale Weg, über das Loch springen oder hineinfallen |
| Unten | Tunnel mit Düsen (5 % Leben, nie tödlich), Lichter geben Energie, am Rand eine zugemauerte Schatzkammer |

- Die Kampfplätze bleiben auf dem Hauptweg, alle drei Wege treffen sich davor wieder. Im Koop verpasst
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

Fünf Orte gibt es nur in je einer Story-Stage (`places`, Skripte in `scripts/world/places/`):

| Stage | Ort | Was passiert |
|---|---|---|
| 1 | Glockenturm | innen hinauf, das Feuer steigt hinterher, am Ende stürzt die Glocke ab |
| 2 | Schiff im Sturm | eine Gruppe an Deck, Brecher fegen über alle, die unten stehen |
| 13 | Spiegelsaal | eine Gruppe, Treffer drehen die Spiegel und lenken den Strahl auf Gegner |
| 19 | Riesenbaum | durch den hohlen Stamm, Pilze schleudern nach oben |
| 5 | Freier Fall | Sekunden im Sturz zwischen Trümmern, eine Lichtspur zeigt den Weg |

- Feuer, Brecher und Felsen kosten nur etwas Leben und töten nie. Kein Ort kann versperrt sein.
- Mauern stehen in `solids`, Bodenstücke mit `look` malt der Ort selbst.
- `extra` ist die Zeit in Sekunden, die der Ort beim Eilmarsch zusätzlich gibt.

**Arenen** sind verschieden breit (`half`). In den breiten folgt die Kamera, und Pfeile zeigen auf
Gegner außerhalb des Bildes. Gegner springen Stufen hinauf (`enemy_body._step_up`).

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
| Rissiger Boden | drei Treffer oder ein starker öffnen einen Keller mit Truhe | wo der Weg flach ist |

- Objekte schaden nur Gegnern. Der Schaden ist ein Anteil am vollen Leben des Gegners
  (`ObjectData.SHARE`), Bosse bekommen davon nur 6 Prozent, Elite 60 Prozent.
- **Koop:** Wer trifft, schickt `obj` mit der Nummer des Objekts. Alle zeigen die Wirkung,
  Schaden macht nur der Gastgeber. Truhen und Seile hat jeder Spieler für sich.
- **Angriffe** melden sich über `map_object.strike()`: Schlagkombo, Geschosse, Strahl,
  Mahlstrom und alles, was `explode()` benutzt. Doppelgänger lösen nichts aus.
- **Kleinigkeiten** (`scripts/world/small_life.gd`): Gras biegt sich, Laternen schwingen, Krüge
  zerbrechen und geben etwas Energie, Vögel fliegen auf, Explosionen hinterlassen Spuren.

## Gegner und Kulisse

- **Alle Gegner stehen von Anfang an da** (`scripts/world/enemy_groups.gd`): Schützen, Bomber und
  Schamanen meist auf Dächern, Decks und Mauern, etwa ein Viertel verstreut auf dem Weg, der Rest auf dem
  Kampfplatz. Brüchige Stücke sind nie ein Posten. Sie wachen auf, wenn ein Spieler nahe kommt, sie
  trifft oder vorbeigelaufen ist, und wecken ihre Nachbarn. Weit weg von allen Spielern kosten sie nichts.
- **Verfolgung** (`scripts/enemies/enemy_roaming.gd`): bis in die Boss-Arena. Nur die nächsten greifen an
  (größte Gruppe + 2, beim Boss die Hälfte), die anderen warten am Rand. Türme und Greifer bleiben, wo
  sie sind. Fällt der Boss, verschwindet der Rest ohne XP.
- **Boss-Arenen** (`MapGen.BOSS_ARENAS`): Jeder Meister kämpft auf eigenem Boden. Ascheheim
  hat den Dorfplatz mit zwei Dächern und Glockenhaus, der Nebelhafen das Admiralsdeck mit zwei
  Mastkörben, die Sonnenfeste Terrassen bis zur Throngalerie, der Waldtempel Äste auf zwei
  Höhen und der Himmelsriss fünf Inseln. Dort ist nichts brüchig, und ein Boss lässt sich von
  oben fallen, wenn sein Ziel unten steht.

## Akte

Der Akt ändert, was in den Arenen steht (`MapBuilder._act_variant`): Akt II verstreute Trümmer, Akt III
geordnete hohe Bauten, Ewige Wacht Stücke aus einer zweiten Region.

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
