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

## Noch nicht gebaut

Schritt 2 bis 5 des Plans: Besonderheiten der Regionen (brüchige Dächer, Flut, Treibsand und
Sonnenstrahlen, Dunkelzonen, Risswind), bewegte Plattformen, Gegner aus Türen und auf
Dächern, eigene Boss-Arenen, zerstörte Varianten in Akt II.
