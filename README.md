# Aurem: Watch of the Five Paths (Side Scroller RPG)

Lineares 2D-Side-Scrolling-Action-RPG im Reich Aurem: fünf Pfade, eigene
Verwandlungen, frei verschmelzbare Skills, solo oder im Online-Koop.
Gebaut mit **Godot 4.8**. Figuren und Landschaft sind in 3D selbst modelliert und als Bilder gerendert,
Effekte und Menüs zeichnet der Code.

## Spielen

- **Browser / Handy:** nach jedem Push auf `main` baut GitHub Actions eine
  Web-Version und veröffentlicht sie auf GitHub Pages (Link im Tab *Actions*
  bzw. unter *Settings → Pages*). Handy quer halten.
- **Lokal:** Projekt in Godot 4.8 öffnen (`project.godot`) und F5 drücken.

**PC und Steam Deck:** Der neueste Build liegt im Release
[pc-latest](https://github.com/furiokoman/side-scroller-rpg/releases/tag/pc-latest) (Windows und Linux). Es startet im
Vollbild, F11 oder Alt+Enter wechselt zum Fenster. Neue Versionen lädt es im Hintergrund und
installiert sie beim Beenden. Alles für Steam steht in [docs/STEAM.md](docs/STEAM.md).

## Steuerung

| Aktion | Tastatur | Touch |
|---|---|---|
| Laufen | A / D oder Pfeiltasten | ◀ ▶ |
| Springen (Doppelsprung; mit Meisterung höher, mehr Luftsprünge, mehr dazu unten) | Leertaste | JUMP |
| Von einer Plattform herunterfallen | S / ↓ | ↓ (erscheint auf Plattformen) |
| Fliegen (ab Sprung-Stufe 40) | W / S oder ↑ / ↓ | ↑ ↓ |
| Dash (mit i-Frames) | Shift | DASH |
| Kombo (Schwert 3 Hiebe, Faust 4 Schläge) | J | ATK |
| Kampfstil wechseln: Schwert / Faust | Q | STIL oben rechts |
| Skills (sobald gelernt): Leerenschnitt (halten = aufladen) · Sonnenlanze (halten = Strahl, lädt endlos) · Mahlstrom (halten = aufladen) · Klone · Wille der Wacht | K / L / I / O / P | eigene Buttons 1–5 |
| Heiltrank (Vorrat am Gürtel, mehr im Dorf) | F | TRANK |
| Durch eine offene Tür oder einen Riss gehen | V | GEHEN (erscheint an der Tür) |
| Blocken: halten fängt Treffer von vorn ab, im letzten Moment drücken = Parade | E | BLOCK |
| Alle Klone auflösen | X | AUF oben rechts (nur wenn Klone da sind) |
| Evolution (bei vollem Overdrive). Sonnenform: U halten = Stufe wählen, im Modus U = nächste Stufe, U halten = abschalten | U | U |
| Skilltree öffnen / schließen | Tab | BAUM oben rechts |
| Im Skilltree | Pfeile oder Mausrad, Enter/J = auswählen, U = Auswahl auf diese Taste, E = Element an/aus, 1/2/3 = Skills / Evolutionen / Überblick | wischen, Symbole antippen, rechts auf eine Taste legen |
| Pause | Esc | II oben rechts |
| Ton an/aus | T | im Pausemenü |
| Neuer Run (Skilltree bleibt, fragt vorher nach) | R | im Pausemenü |

### Tutorial

Ein neues Spiel beginnt mit dem **Prolog**: Vael bringt der Wacht im Waldtempel die Steuerung und die
fünf Grundskills bei (Szenen und Texte in `data/prologue_data.gd`, Ablauf in `scripts/world/prologue.gd`).
Er lässt sich jederzeit im Pausenmenü überspringen, die Skills gibt es trotzdem. Noch einmal spielen:
Pause, dann Chronik. Den Prolog spielt man allein; wer ohne ihn in einen Koop-Raum geht, bekommt die
Skills auch so. Alte Spielstände gehen direkt weiter.

Skilltree und Meisterungen werden danach beim Spielen erklärt. Jeder Hinweis verschwindet, sobald man es
gemacht hat. Überspringen oder wiederholen: Pause, dann Steuerung. Die Texte stehen in
`data/tutorial_data.gd`, die Anzeige in `scripts/ui/tutorial.gd`.

### Controller

Xbox, PlayStation, Switch und Steam Deck, auch im Browser und am Handy. Das Spiel merkt, welches
Gerät zuletzt benutzt wurde, und zeigt überall die passenden Tastennamen (hier: Xbox).

| Taste | Im Kampf | In Menüs |
|---|---|---|
| Linker Stick | Laufen, fliegen, Skills zielen (auch schräg), ↓ = durch Plattform fallen | Auswählen |
| A / B / X / Y | Springen / Dash / Kombo / Evolution | OK / Zurück / – / Evolution oder Element einsetzen |
| RB / RT / LB / LT | Leerenschnitt / Sonnenlanze / Mahlstrom (alle drei halten = aufladen) / Blocken | LB, RB = Reiter wechseln |
| Linken Stick drücken | Wille der Wacht | |
| Steuerkreuz ↑ / ↓ | Klone / Klone auflösen | Auswählen |
| Steuerkreuz ← / → | Heiltrank / durch eine Tür gehen | Auswählen |
| Rechten Stick drücken | Schwert / Faust | |
| View / Menu | Skilltree / Pause | Schließen |

„Steuerung“ und die Optionen zeigen Maus & Tastatur und Gamepad in zwei Tabs. Das Steam Deck ist ein Gamepad mit
derselben Belegung. Schickt Steam dort Tasten statt Knöpfe (Tastatur-Vorlage), sieht das Spiel keinen Controller und
zeigt, wie man auf die Vorlage „Gamepad“ umstellt.

Wird der Controller im Kampf getrennt, pausiert das Spiel. Belegung und Namen: `scripts/core/gamepad.gd`.

### Optionen und Barrierefreiheit

Im Titelbild (O) und im Pausenmenü. Alles bleibt in `user://settings.cfg` gespeichert, auch wenn der
Fortschritt gelöscht wird.

| Reiter | Einstellungen |
|---|---|
| Allgemein | Sprache. Am PC: Vollbild (auch F11 / Alt + Enter), Auflösung (Fenstergröße, im Vollbild die Render-Auflösung), VSync |
| Ton | Gesamt, Musik, Effekte, stumm |
| Tasten / Knöpfe | Jede Taste und jeder Controller-Knopf frei belegbar. Eine schon benutzte Taste wird getauscht, so bleibt nichts ohne Taste. Fest sind Esc, View und Menu. Am Handy: Größe, Sichtbarkeit und Seite der Knöpfe |
| Barrierefreiheit | Farbenblind-Modus (Rot-, Grün-, Blauschwäche), Schriftgröße (PC), Bildschirm-Wackeln, weniger Blitzen, dunkler Hintergrund, Kombo durch Halten, Texte länger zeigen, Vibration |

Neue Einstellung: Variable in `scripts/core/settings.gd`, Zeile in `scripts/ui/options_screen.gd`.

## Projektstruktur

```
data/player_data.gd        Alle Spieler-Werte + Kombo-Daten (Balancing hier)
data/skill_data.gd         Pfade, Skills, Mahlstrom-Elemente, Evolutionen
data/mastery_data.gd       Meisterungen: was sie freischalten, die XP-Kurve und was jede Stufe bewirkt
data/weave_data.gd         Skilltree: Stränge, Kreuzungen, Aufbau des Geflechts, Symbole
data/enemy_data.gd         Gegnerwerte, welche Gegner in welcher Stage auftreten, Aufbau der Gruppen
data/stage_data.gd         Regionen, Titel und Aufbau einer Stage (Map plus Gegnergruppen)
data/boss_data.gd          Die 25 Bosse: Körper, Verhalten, Lebensleisten, Angriffe
data/story_data.gd         Alle Story-Texte (Kapitelkarten, Zeilen der Gegnergruppen, Erinnerungssplitter)
data/ending_data.gd        Schlussszenen und Abspann
data/map_gen.gd            Map-Generator: baut jede Stage aus ihrer Nummer (siehe docs/MAPS.md)
scenes/                    main, player
scripts/core/              Autoloads: Settings (Optionen), GameInput (Tasten), Gamepad (Controller), GameFeel (Hitstop, Shake, FX), GameState (Fortschritt, Speichern), Sfx, Music, Net (Koop-Verbindung), Updater, CrashLog (Fehlerberichte)
scripts/player/            Spielfigur, Skills, Klone, Projektile
  player_body.gd           Was die Figur tut: Bewegung, Sprung, Flug, Dash, Kombo, Schadensformel, Koop
  player.gd                Auren, Formen und Effekte um die Spielfigur
  skills_base.gd           Was alle Skills teilen: Kosten, Cooldowns, Zielen, Projektile, Strahlen, Explosionen
  skills_forms.gd          Was die Stufen von Schwarzglut, Wurzelwacht, Flutform und Zwielicht können
  skills_links.gd          Was die Kreuzungen im Skilltree bewirken
  skills_evolution.gd      U: Evolutionen, Sonnenform, passive Auren
  skills_kamehameha.gd     Aufladen und Dauerstrahl
  skills.gd                Liest die Tasten; Leerenschnitt, Mahlstrom, Wille der Wacht, Klone
scripts/enemies/           Gegner und Bosse (Schnittstelle: take_hit(damage, knockback, crit)), Projektile
  enemy_body.gd            Was jeder Gegner kann: Treffer, Brennen, Bluten, Sterben, Bewegung, Koop
  enemy_basic_types.gd     Verhalten der Gegnertypen aus Stage 1 bis 4
  enemy_special_types.gd   Verhalten der Gegnertypen ab Stage 5
  enemy.gd                 Klasse Enemy: wählt das Verhalten, zeichnet
  boss_core.gd             Was jeder Boss kann: Lebensleisten, Regeln einer Leiste, Entscheidungen
  boss.gd                  Klasse Boss: die 41 Angriffe
foto/                      Aussehen: Bilder (foto/art) und die Skripte, die sie zeichnen: Spielfigur, Gegner und Bosse, Regionen, Räume, Objekte, Licht
scripts/net/               Koop: Abgleich zwischen Gastgeber und Gästen
scripts/versus/            Versus: Kampf, Verteidigung, Bots, Maps in Bewegung, Anzeige (siehe docs/VERSUS.md)
scripts/fx/                Schadenszahlen, Treffer-Funken, Afterimages, Kamera-Shake
scripts/ui/                HUD, Skilltree, Menüs, Optionen, Touch-Steuerung
scripts/world/             Stage-Geometrie, Gegnergruppen, Boss-Arena, Parallax-Hintergrund, Besonderheiten der Regionen
assets/music/              Soundtrack als OGG-Loops (erzeugt von tools/music/generate_music.py)
assets/fonts/              Symbol-Schrift (Pfeile, Haken) und chinesische Schrift, weil die Web-Version keine Systemschriften hat (chinesisch: tools/fonts/make_chinese_font.py)
locale/                    Übersetzungen: Englisch, Spanisch, Portugiesisch (Brasilien), Chinesisch (vereinfacht)
tools/foto/                Rendert alle Bilder in Blender neu (Ablauf, Quellen und Lizenzen: tools/foto/README.md)
tools/trailer/             Filmt die Szenen des Steam-Trailers im Spiel und schneidet ihn, macht auch die Screenshots für den Shop (make_trailer.py)
tests/                     Automatischer Test, der das ganze Spiel einmal durchspielt
.github/workflows/         Test, Web-Export + Deploy auf GitHub Pages, Android-APK, PC-Builds (Windows, Linux)
```

## Sprachen

Alle Texte stehen auf Deutsch im Code und in `data/`; der deutsche Text ist zugleich der Schlüssel in
`locale/<sprache>.po`. Umgeschaltet wird im Titel und im Pausenmenü, beim ersten Start gilt die Sprache
des Geräts (sonst Englisch). Wie neue Texte geschrieben werden, steht oben in `scripts/core/lang.gd`.
`python3 tests/check_translations.py` findet fehlende und veraltete Übersetzungen und läuft bei jedem
Push mit; `--missing` druckt die fehlenden Einträge zum Ausfüllen.

## Test

`tests/run_smoke.sh <Pfad zu Godot>` spielt das Spiel per Skript durch: neuer Spielstand, Prolog, Tutorial, Tod und
neuer Run, alle Gegnertypen (normal und als Elite), alle Skills mit allen Evolutionen,
alle Menüs, alle 25 Bosse durch alle Lebensleisten und ein paar endlose Stages. Der Test schlägt beim
ersten Skriptfehler fehl. Er läuft bei jedem Push und jedem Pull Request automatisch und dauert
etwa zwei Minuten. Der echte Spielstand wird dabei nicht angefasst.

`tests/run_playtest.sh <Pfad zu Godot>` ist für das Balancing: Bots spielen ab einem neuen Spielstand
Stage für Stage durch, sterben, leveln und versuchen es wieder. Danach steht pro Stage da, wie viele
Versuche es brauchte, wie lange der Boss hielt und wie viel Schaden genommen wurde. Einstellungen
(`BUILDS`, `SKILLS`, `SEEDS`, `BOT_FROM`, `BOT_TO`) stehen oben im Skript.

`tests/coop_net.gd` lässt zwei Spieler über einen Relay-Server durch eine Stage laufen (Aufruf in der Datei).

`tests/bench.gd` misst, wie viel Rechenzeit ein Bild in einem großen Kampf kostet (Aufruf und
Schalter stehen oben in der Datei). Vor und nach einer Änderung laufen lassen und vergleichen.

## Fehlerberichte

Tritt im Spiel ein Fehler auf oder stürzt es ab, speichert `scripts/core/crash_log.gd` einen Bericht:
was passiert ist, an welcher Stelle, in welcher Stage und Version, auf welchem Gerät. Die Berichte
bleiben auf dem Gerät, verschickt wird nichts. Ansehen, kopieren und löschen: Pausenmenü →
„Fehlerberichte“ (der Knopf erscheint erst, wenn es einen gibt), nach einem Absturz auch auf dem
Titelbildschirm. Die veröffentlichten Versionen melden nur Abstürze des ganzen Spiels. Einzelne
Skriptfehler bemerkt nur ein Export mit `--export-debug`: gut zum Testen, aber langsamer.

## Story und Stages

Zwischen den Stages liegt das Dorf Ascheheim mit Händlern, Maschinen und Schmied: [docs/VILLAGE.md](docs/VILLAGE.md).

Die Story steht in [docs/STORY.md](docs/STORY.md): Ein Riss im Himmel lässt die Leere ins Reich
Aurem sickern, die Vier Masken halten die Siegelsteine, und dahinter wartet Nihil, der Leere
Kaiser. Jede Stage ist ein Kapitel. Die Geschichte hat vier Akte mit je fünf Kapiteln (Stage 1
bis 20), danach folgt ein Epilog ohne Ende. Die fünf Regionen wiederholen sich alle fünf Stages,
jeder Durchgang erzählt einen neuen Akt. Alle Maps baut der Map-Generator aus der Stage-Nummer
(siehe [docs/MAPS.md](docs/MAPS.md)): länger, mehr Gruppen, mehr und härtere Gegner.

| Region | Stages | Boss in Akt I |
|---|---|---|
| Ascheheim | 1, 6, 11, 16, … | Vael, die Klinge der Leere |
| Nebelhafen | 2, 7, 12, 17, … | Korrag, Admiral der Flut |
| Sonnenfeste | 3, 8, 13, 18, … | Sarukh, der Sonnenbrecher |
| Waldtempel | 4, 9, 14, 19, … | Ren, Herr der roten Schatten |
| Himmelsriss | 5, 10, 15, 20, … | Nihil, der Leere Kaiser |

Jede Stage beginnt mit einer Kapitelkarte, jede Gegnergruppe hat eine eigene Zeile. Nach dem Tod
(oder über Pause → Neuer Run) wählst du, ab welcher erreichten Stage der nächste Run startet.
Alle Gegner stehen vom Betreten an auf der Map, ein Zähler unter dem Titel sagt, wie viele noch leben.
Du kannst an ihnen vorbei gleich zum Endgegner laufen, dann verfolgen sie dich bis dorthin. Nur wo die Map
es braucht (Stage 3, 4, 5, 10, 11 und 12: Tore, Türen, Prüfungen, Aufzug), musst du sie vorher besiegen.

Jede Stage hat **Himmelstürme**: Plattform-Treppen im Zickzack, die bis etwa 1000 px nach
oben führen (ab Stage 1 sechs Stufen, später bis zu acht). Oben schwebt ein Leerenkristall:
Essenz und 25 % HP. Im Koop hat jeder Spieler seine eigenen Kristalle. Die Kamera folgt nach
oben, der Hintergrund sinkt mit Parallaxe ab, Flieger steigen mit. Jede Region hat eigene
Requisiten (Laternen, Kisten und Fässer, Urnen und Banner, Steinlaternen und Bambus,
Säulenreste und Leerenkristalle), Gras am Boden, Wurzeln, Ketten oder Kristalle unter
schwebenden Plattformen und eigene Partikel (Glut, Nieselregen, Staub, Blätter, Leerenfunken).

## Spielstand

`scripts/core/save_file.gd` schreibt den Spielstand mit Prüfsumme erst neben den alten und
behält den vorigen als `save.cfg.bak`. Ist die Datei beschädigt, lädt das Spiel die Sicherung
und sagt es im Titelbild. Über „Spielstand mitnehmen“ (Titelbild und Pausenmenü) lässt sich
der Stand als Code kopieren und auf einem anderen Gerät einfügen. Neue Werte in
`GameState.to_config()` wandern von selbst mit.

**Speicherslots:** „Spielstände“ (Titelbild und Pausenmenü) zeigt vier Plätze, jeder mit eigenem
Fortschritt (`scripts/core/save_slots.gd`). Platz 1 ist die Datei `save.cfg` von früher, die anderen heißen
`save_2.cfg` bis `save_4.cfg`. Errungenschaften und Optionen gelten für alle. Die Demo hat einen Platz.

## Schwierigkeitsgrade

Leicht, Mittel, Schwer, Gnadenlos: vor dem ersten Start eines Spielstands gewählt, danach fest. Alle Zahlen
stehen in `data/difficulty_data.gd`. „Mittel“ ist die Balance, auf die alles andere abgestimmt ist, ältere
Spielstände laufen darauf weiter. Im Koop gilt der Grad des Gastgebers für alle.

## Grafik

Alles, was neu ins Spiel kommt (Gegner, Boss, Region, Objekt), braucht ein gerendertes Bild, sonst ist es
unsichtbar; der Test meldet fehlende Bilder. Wie sie entstehen, steht in [tools/foto/README.md](tools/foto/README.md), dort
stehen auch alle Quellen mit Lizenz (CC0, Bewegungen von mocap.cs.cmu.edu).

## Soundeffekte

Fast alle Effekte entstehen per Code (`scripts/core/sfx.gd`). Der Verwandlungsschrei der
Sonnenform ist eine echte Aufnahme (CC0), Quelle und Lizenz stehen in `assets/sfx/CREDITS.md`.

## Musik

Jede Kulisse hat einen eigenen Stage-Track und eine Boss-Version, dazu ein
Titel-Track. Beim Boss-Alarm blendet die Musik zum Boss-Track über, in Pause
und Skilltree wird sie leiser, die Ton-Taste (T) schaltet sie mit aus.

| Track | Stil |
|---|---|
| Titel | ruhige Pads und Glocken, C-Moll |
| Nachtdorf / Boss | düsterer Rock mit Gitarren-Chugs, D-Moll |
| Hafen im Nebel / Boss | Seemannslied im 6/8-Takt mit Akkordeon und Fiedel / Marsch mit Bläsern |
| Wüstenfestung / Boss | orientalisches Ostinato, dann heroische Bläser / schnelle Power-Synths |
| Waldtempel / Boss | Koto, Shakuhachi-Flöte und Taiko / dunkle "In"-Tonleiter |

Alles ist per Code synthetisiert (`tools/music/generate_music.py`, braucht
numpy, scipy und ffmpeg) und als fertige OGG-Loops im Repo, damit das Handy
zur Laufzeit nichts berechnen muss. Neue Kulisse: Funktion im Skript ergänzen,
Namen in `Music.STAGE_TRACKS` eintragen.

## Koop online (bis 8 Spieler)

Titel → **Mit Freunden spielen** (Taste C) → **Koop** öffnet einen Raum. Freunde wählen dort **Join** und geben die
Raumnummer ein (Koop oder Versus erkennt das Spiel selbst), oder sie öffnen den geteilten Link (`...?raum=CODE`). Läuft über einen kleinen Relay-Server
(`wss://spiel.tail2d6d06.ts.net/ws?v=2`, Protokoll 2, akzeptiert nur Seiten von furiokoman.github.io).

- Jeder steuert seine eigene Figur lokal; die anderen werden interpoliert angezeigt (eigene Haarfarbe pro Spielernummer, Namensschild).
- Der Gastgeber (laut Server: wer am längsten im Raum ist) simuliert die Gegner und schickt 15 Snapshots pro Sekunde.
  Treffer der Gäste gehen als Nachricht an den Gastgeber. Geht der Gastgeber, bestimmt der Server einen neuen und die Stage startet für alle neu.
- Jeder behält seinen eigenen Fortschritt (Level, Skilltree, Speicherstand). XP gibt es für jeden Kill.
- Wer fällt, bleibt K.O., bis die anderen eine Gruppe (oder den Boss) besiegen, und steht dann mit halben HP neben ihnen auf. Sind alle K.O., startet die Stage neu.
- Die Kamera zoomt im Koop pro Spieler etwas weiter raus. Gegnerzahl skaliert nur mit der Stage, nicht mit der Spielerzahl.
- Code: `scripts/core/net.gd` (Autoload `Net`), `scripts/net/coop.gd` (Sync pro Stage).

## Versus (bis 12 Spieler)

Spieler gegen Spieler, im Titel über „Mit Freunden spielen“ → „Versus“: Duell, Alle gegen alle, Wachfeuer und Letzte Wacht auf
neun eigenen Maps in drei Größen. Alle sind gleich stark, der Gastgeber stellt jede Kraft von 0 bis 200 % ein.
Freie Plätze füllen Bots, man kann also auch allein üben. Verteidigt wird wie in der Story durch
Blocken und Parieren, dazu kommen zwei von fünf Wachten gegen einzelne Skills.
Der eigene Fortschritt bleibt unberührt. Alles Weitere in [docs/VERSUS.md](docs/VERSUS.md).

## Fortschritt

Level und Skilltree bleiben erhalten, wenn du stirbst: du bist im nächsten Run
stärker und kommst weiter. **Checkpoints:** Stage 4, 7, 10 … werden freigeschaltet, sobald du sie
erreichst. Nach dem Tod wählst du „Ab Stage N“ (letzter Checkpoint) oder „Ab Stage 1“.
Auch die aktuelle Stage wird gespeichert: Tab schließen oder Handy sperren beendet den Run nicht. Gespeichert wird lokal
(`user://save.cfg`, im Browser im Speicher der Seite), also auch nach dem Neuladen.
Löschen geht unter „Spielstände“ (zweimal tippen).

## Demo

Die kostenlose Demo ist dasselbe Spiel mit einem Ende (`scripts/core/demo.gd`, dort stehen alle Grenzen):
Stage 1 bis 3 mit ihren Bossen, Level bis 15, jede Meisterung bis Stufe 20, kein Koop. Alle fünf Skills
sind erreichbar, die Evolutionen nicht. Sie ist aktiv, wenn das Export-Preset das Feature `demo` hat, zum
Ausprobieren auch in der Web-Version mit `?demo=1` am Link oder lokal mit `SPIRIT_DEMO=1`. Die Demo
speichert in `user://demo_save.cfg`. Die Vollversion übernimmt diesen Stand beim ersten Start, wenn sie
selbst noch keinen hat, und macht nach der Demo bei Stage 4 weiter.

## Herausforderungen und Tagesstage

Bildschirm „Herausforderungen“ im Titel (H) und im Pausenmenü. Beides nur allein, nicht im Koop.

- **Herausforderungen:** Jede Stage hat dieselben vier, je einmal gegen XP: Boss ohne Schaden,
  Boss nur mit der Kombo, Zeitlimit, alle Leerenkristalle.
- **Tagesstage:** ab dem ersten besiegten Boss jeden Tag eine neue Zufallsstage mit fünf Gegnergruppen und
  zwei Sonderregeln. Region, Gegner und Boss kommen aus schon geschafften Stages, die Stärke
  richtet sich nach der letzten davon. Der erste Sieg des Tages gibt viel XP, mehr für Tage in
  Folge. Die Story-Stage bleibt, wo sie ist.
- **Gesperrte Attacken:** Auf manchen Stages wirken bestimmte Attacken nicht: in der Story passend
  zur Geschichte, in der Ewigen Wacht für jede neue Stage ausgelost, in der Tagesstage als Sonderregel
  „Siegel“. Regeln: `data/seal_data.gd`, Hintergrund: `docs/STORY.md`.

Texte, Regeln und Zahlen: `data/challenge_data.gd`. Zählen und Speichern:
`scripts/core/challenges.gd`. Eine Sonderregel wirkt über `StageData.mod(...)`.

## Errungenschaften

46 Errungenschaften für Story, Kampf, Skills, Meisterungen, Herausforderungen und Koop, in jeder Version des Spiels. Übersicht im
Pausenmenü, neue kommen als Eintrag in `data/achievement_data.gd` dazu.

## Meisterung (Proficiency)

Schwertkampf, Faustkampf und jeder Skill werden durch Benutzen stärker: jeder Treffer bzw.
jeder Einsatz gibt Meisterungs-XP, jede Stufe +1 % Schaden, ohne Obergrenze
(`SkillData.PROF_*`). Alle Meisterungen sind auf **Stufe 100** gestreckt: bis dahin kommt alle 5 bis 15
Stufen eine neue Fähigkeit oder Form, bei 100 ist alles freigeschaltet, danach wachsen die Werte endlos
weiter. Stufe L kostet 12 + 2L XP (`prof_xp_for`, bis 100 zusammen 11100), jeder XP-Gewinn zählt
x1,3 (`PROF_XP_GAIN`): an diesen beiden Werten dreht man das Tempo. Die Fähigkeiten stehen in
`data/mastery_data.gd` (`MasteryData.PERKS`), im Code fragt man sie mit
`GameState.has_perk(meisterung, schlüssel)` ab. Wachstumswerte zählen in **Schritten** zu 5 Stufen
(`MasteryData.steps`): „+4 % pro Schritt“ = +0,8 % pro Stufe. Alte Spielstände (Version 1) werden beim
Laden umgerechnet: eine alte Stufe = fünf neue, nichts Freigeschaltetes geht verloren.
Schwertkampf macht Schwerthiebe pro Schritt 5 % schneller (bis +100 %, `MasteryData.sword_speed_bonus`).
Wie alles zusammenhängt, zeigt der Skilltree (siehe unten).

**Energieniveau** (`energy_mastery`) wächst mit verbrauchter Energie (1 XP pro 10 Energie, nicht
in der Sonnenform, wo Skills nichts kosten): +10 max. Energie und +10 % Regeneration pro Schritt, jeder Energieverbrauch
x0,98 pro Schritt (`SkillData.energy_*`).

## Mahlstrom

- **Verhalten** (`scripts/player/rasengan_ball.gd`): die Kugel geht nicht mehr durch Gegner. Der
  erste Gegner wird zurückgeschoben und dauerhaft gemahlen (Schaden alle 0,1 s), alle dahinter
  werden mitgeschoben, ohne Schaden. Stirbt der vorderste, trifft es den nächsten. Schwere Gegner
  bremsen den Schub, Bosse und Arenawände halten die Kugel auf (sie mahlt dann auf der Stelle).
  Zielen wie Leerenschnitt: W / S (↑ / ↓) = nach oben / unten, mit Richtung = schräg. Schräg nach unten rollt sie am Boden weiter.
- **Meisterung:** +4 % Tempo (bis x2,5), +6 % Reichweite (unbegrenzt), +4 % Größe (bis x2,5) pro
  Schritt. Ab Stufe 30 explodiert die Kugel am Ende, ab Stufe 55 **Großer Mahlstrom**
  (x1,5 Größe und Schaden), ab 100 **Auge des Sturms** (x2 Größe, x3 Schaden). Formeln: `SkillData.ras_*`.
- **Elemente:** die Meisterung bringt fünf Elemente (Stufe 5 bis 25), die Farbe und Wirkung ändern
  (`SkillData.RAS_ELEMENTS`) und selbst noch zweimal stärker werden. Mit zwei Elementen +25 % Schaden:
  Wind (Schnitt + Blutung, größer, schneller), Feuer (neue Schadensart Feuer, Nachbrennen),
  Blitz (neue Schadensart Blitz, springt auf alle mitgeschobenen Gegner über, Betäubung am Ende),
  Wasser (neue Schadensart Wasser, schiebt Schwere voll, weiter, verlangsamt am Ende),
  Erde (Schlag, bricht Blocks, schiebt sogar Bosse). Schwächen/Resistenzen der Gegner gegen
  Feuer/Blitz/Wasser: `EnemyData.ELEMENT_TYPES`. Alle Elemente können gleichzeitig
  im Mahlstrom sein (im Skilltree einzeln an und aus): alle Effekte wirken, die Treffer
  wechseln der Reihe nach durch die Schadensarten.

## Wille der Wacht, Aufladen, Fliegen

- **Wille der Wacht** (Taste P, Aura-Schub und Lihins Wille in einem): Druckwelle ohne Schaden, wirft
  Geschosse zurück. Die Wirkung hängt am Levelunterschied: Vorsprung = eigenes Level + 0,3 pro
  Wille-Stufe − Gegner-Level. Ab +30 sofort ausgeschaltet, +5 bis +30 betäubt mit linear steigender
  Chance auf Ausschalten, −5 bis +5 voll betäubt, −5 bis −30 linear kürzer betäubt, ab −30 keine
  Wirkung. Bosse werden nur betäubt. Gegner-Level = 4 pro Stage (ab Stage 26: 2,5), Elite +3, Boss +10
  (`EnemyData.enemy_level`), steht am Lebensbalken. Meisterung ohne Obergrenze: Radius 150 + 28/Schritt,
  Betäubung 0,6 s + 0,1 s/Schritt. Formeln: `SkillData.haki_*`.
- **Leerenschnitt und Mahlstrom aufladen:** Antippen = klein und schwach (Schaden wie ein Lichtpfeil der Sonnenlanze, ohne die stärkeren Formen),
  halten = größer und stärker, gleichmäßig vom Antippen aus und ohne Obergrenze: pro Sekunde kommt immer gleich viel dazu
  (`SkillData.SHOT_POWER_RATE`, `SHOT_SIZE_RATE`, Größe `Skills._shot_scale`). Ein Treffer unterbricht das Aufladen. Die Meisterungen ändern daran
  nichts, sie kommen obendrauf. Im Versus höchstens x2,2 Schaden und x1,5 Größe (`VersusData.CHARGE_*`).
- **Skills zielen (Sonnenlanze, Leerenschnitt, Mahlstrom):** W / S (oder ↑ / ↓) halten = senkrecht nach
  oben / unten, mit links/rechts = schräg, sonst geradeaus. Beim Laden kannst du dich mit
  links/rechts umdrehen, eine Ziellinie zeigt die Richtung. Am Handy erscheinen ↑ und ↓, sobald ein
  zielbarer Skill gelernt ist; Daumen darauf zur Seite schieben = schräg. Auf Plattformen fällst du
  bei gehaltenem S erst nach 0,15 s: ein Skill in dieser Zeit geht nach unten und du bleibst stehen.
- **Sonnenlanze:** antippen = Lichtpfeil, halten lädt ohne Zeitlimit, loslassen feuert den Strahl
  (kurz, 0,45 s). Taste sofort wieder drücken und halten = Dauerstrahl, bis du loslässt oder die
  Energie leer ist (keine Regeneration dabei). Länger geladen = mehr Schaden pro Sekunde, längerer
  Strahl (mind. 900 px, ohne Obergrenze) und mehr Verbrauch pro Sekunde. Auch Dicke und
  Ladekugel wachsen ohne Obergrenze. Schadenstyp **Energie** (`EnemyData.DAMAGE_TYPES[3]`: Panzer/Golem schwach,
  Irrlichter/Schamanen/Sarukh resistent). Treffer oder Dash beenden Laden und Strahl.
  Meisterung: +4 %/Schritt schneller laden (unbegrenzt), Energieverbrauch x0,97 pro Schritt, ab Stufe 20
  **Gleißende Lanze** (x1,5, heller, Lichtspitzen), ab 60 **Zenitlanze** (x10, weißglühend,
  Sonnenstrahlen), ab 100 **Urlicht** (x20, rosé-weiß). Formeln: `SkillData.kame_*`.
- **Sprung & Flug:** jede Sprung gibt Meisterung. +4 % Sprungkraft pro Schritt (bis x2), Stufe 10, 25 und 70
  je ein Extra-Luftsprung, ab Stufe 40 fliegen: W / S oder ↑/↓ (am Handy eigene Tasten, die erst dann erscheinen), ohne
  Eingabe schwebst du, Landen beendet den Flug. Springen bleibt Springen. Im Spiel bleibt die
  Stufe-40-Belohnung bis dahin geheim, die Meisterung heißt so lange nur „Sprung“ (`SkillData.flight_*`).
- **Schnitt und Schlag:** Schwert (und Leerenschnitt) macht Schnittschaden, die Faust Schlagschaden.
  Jeder Gegnertyp reagiert anders (`EnemyData.DAMAGE_TYPES`): Schildwache und Sandkoloss stecken
  Schnitte weg, brechen aber unter Schlägen; Flatterer, Schützen und Schattenklingen sind
  schnittanfällig; Irrlichter lassen Fäuste durch. Schnitte lassen Gegner bluten (Schaden über
  Zeit, nicht bei Rüstung, Stein und Licht), Schläge brechen Poise und schleudern weiter.
  Die Faust-Reichweite wächst mit der Faustkampf-Meisterung (+3,5 % pro Schritt, bis x2,5,
  die Faust fliegt an einer Kette).
- **Schattenwacht (Taste O, ab Energieniveau 15)**: Klone sind echte Kopien der Spielfigur mit deinen Fähigkeiten,
  gesteuert von einer KI (`scripts/player/clone_brain.gd`). Sie bleiben, bis sie sterben, ihre
  Energie leer ist oder du sie mit X auflöst (neu rufen: alle 45 s), und Gegner greifen sie an. Ihre Treffer trainieren die Klon-Meisterung:
  1 Klon, alle 10 Stufen einer mehr (höchstens 8); Leben und Schaden wachsen von 25 % auf 100 %
  bei Stufe 100. Was sie können, schaltet die Meisterung frei (Sprung 10, Kombo 20, Dash 30,
  Skills ab 40, alle Skills 70, Fliegen und 30 % schnellere Skills 80, Explosion 90, Evolution 100 = exakte Kopie); mit der
  Stufe reagieren sie schneller, verteilen sich auf die Gegner, helfen dir, weichen aus und
  zielen. Im Koop sehen alle die Klone (`"pc"`-Nachrichten). Gegner und Bosse
  machen an Klonen mehr Schaden als an dir: 1,5-fach am Anfang, 5-fach bei Stufe 100. Regeln: `MasteryData.CLONE_*`.
- **Lebenshunger:** Lebensraub, aber höchstens 4 % der max. HP pro Sekunde.

## Evolutionen

- **Evolutionen verbinden:** zwei bis fünf Evolutionen, deren Kreuzungen offen sind, laufen auf U
  gleichzeitig mit allen Effekten. Ohne Evolution macht U nichts.
- Evolutionen haben eigene Effekte: Schwarzglut (Wellen pro Hieb, Dash ohne Cooldown, der schneidet),
  Sonnenform (siehe unten), Wurzelwacht (verlangsamt Gegner, heilt),
  Flutform (nachladender Schild, Schockwellen, Dreifachsprung), Zwielicht (die Klone verschmelzen mit
  dir und wiederholen jeden deiner Angriffe). Jede hat eine eigene Meisterung, die nur in der Verwandlung
  wächst, mit neuen Stufen bei 25, 60 und 100 (`skills_forms.gd`).
- Jede Stufe sieht stärker aus (`player.gd`, `_stage_of`): Funken, Flammen und Glutkrone, Blüten und Lichtbaum,
  Mond hinter den Schatten, Wellen und Schaumkrone.
- **Sonnenform**: Skills kosten keine Energie. Eigene Meisterung,
  die mit jeder Sekunde im Modus wächst: +1 s Dauer pro Schritt (Start 12 s), größere Aura, mehr und
  größere Lichtfunken. Jede Stufe hat einen Lichtring mehr hinter dem Rücken, die letzte eine schwarze Sonne. Zenit ab 25 (+100 % Schaden, schneller), Finsternis ab 100 (+260 %), Korona ab 60 (+180 %,
  die Zeit läuft aber 2,5-mal so schnell ab). U antippen = verwandeln mit Schrei; U halten = aufladen
  und bei der gewünschten Stufe loslassen; im Modus U = nächste Stufe, U halten = abschalten (der Rest
  des Balkens bleibt). Klone werden von der Sonnenform nicht verstärkt.

## Gegner und Bosse

Dreißig Gegnertypen mit eigenem Verhalten. Die ersten dreizehn kommen in Stage 1 bis 4 dazu:
Maskenkrieger, Schattenschütze (zielt voraus),
Panzerhüne, Leerenflatterer (fliegt, stößt herab), Schildwache (blockt von vorn; von hinten
angreifen, mit dem Schwert-Finisher, dem Uppercut oder Eisenwille durchbrechen), Flutpirat
(wirft Bomben), Schattenklinge (teleportiert hinter dich), Leerenpriester (heilt andere),
Kampfbulle (rammt quer durch die Arena), Speerträger (lange Reichweite, springt nach dem
Stoß zurück), Rissspringer (hüpft herum und springt dich in hohem Bogen an), Sandkoloss
(Faustschlag oder Schockwellen am Boden, drüberspringen), Irrlichter (kommen zu dritt,
kreisen und stürzen sich explodierend auf dich).

Ab Stage 5 bringt jede Story-Stage bis Stage 20 einen eigenen neuen Typ mit, der im Rest seines
Akts und in seiner Region wiederkommt: vom Thronwächter über Standartenträger, Sandläufer und
Sonnenspiegel bis zum Leerenritter. Die ganze Liste mit Stage und Verhalten steht in
[docs/STORY.md](docs/STORY.md) („Level und Gegner folgen der Story“), die Werte in
`data/enemy_data.gd`. Jeder Gegner hat ein Level, das an seiner Lebensleiste steht.

Gegner springen auf Plattformen hinterher und lassen sich durch sie fallen, verteilen sich
links und rechts um dich, greifen nur zu wenigen gleichzeitig an, lesen deine Hiebe und
springen weg. Das wird mit jeder Stage häufiger (`Enemy.smart()`). Jeder Gegner tritt aus
einem kleinen Riss der Leere. Ab Stage 2 gibt es Elite-Gegner (schnell, gepanzert,
explosiv oder Vampir). Jede Region bevorzugt eigene Typen. Eine Gruppe hat höchstens
2 Gegner desselben Typs (Maskenkrieger ausgenommen) und höchstens 2 Tanks (Panzerhüne,
Kampfbulle, Sandkoloss), die erste Gruppe keine.

Jede Stage von 1 bis 25 hat ihren eigenen Boss mit eigenem Körper, eigenem Verhalten und eigenen
Angriffen (`data/boss_data.gd`). Ein Boss kämpft über mehrere Lebensleisten (drei bis sechs). Was
eine neue Leiste ändert, ist bei jedem Boss anders: neue Angriffe, ein anderer Körper, eine neue
Regel. Die Stages nach 25 wiederholen die Bosse von 21 bis 25, nur stärker.

Jeder Angriff wird angekündigt (Ausrufezeichen, Leuchten, Warnlinie am Boden):
Leerensäulen brechen nacheinander aus dem Boden (in Bewegung bleiben), der Strahl
füllt die Arena auf Kniehöhe (springen), die Flutwelle rollt über den Boden (springen).

## Skilltree

Gegner lassen grüne Essenz-Orbs fallen (spätere Stages geben mehr). Jedes Level
gibt etwas Schaden und Leben (`SkillData.LEVEL_STATS`), leveln ist endlos. Skillpunkte gibt es nicht:
alles andere kommt aus den Meisterungen. Den Skilltree kannst du jederzeit öffnen, das Spiel pausiert solange.

Der Skilltree ist ein **Geflecht** aus 14 Strängen, einer pro Meisterung (`data/weave_data.gd`,
`scripts/ui/skill_tree_screen.gd`):

- **Unten** die fünf Grundskills, links Sprung und Energie, rechts Faust und Schwert. **Oben** die fünf
  Evolutionen. Jeder Strang leuchtet so weit nach oben, wie seine Meisterung reicht.
- Kreis = Fähigkeit, Kreis mit Ring = Kreuzung zweier Stränge, Raute = Evolution oder eine neue Stufe davon. Namen stehen
  erst da, wenn etwas freigeschaltet ist. Das nächste Symbol jedes Strangs zeigt schon sein Bild und ab
  welcher Stufe es kommt.
- Ein Strang erscheint erst, wenn sein Grundskill gelernt ist, eine Evolution mit Stufe 50 ihres Skills:
  Leerenschnitt = Schwarzglut, Sonnenlanze = Sonnenform, Mahlstrom = Wurzelwacht, Schattenwacht = Zwielicht,
  Wille der Wacht = Flutform.
- **34 Kreuzungen** (`WeaveData.CROSSINGS`) öffnen sich, wenn beide Stränge weit genug sind. Die zehn
  zwischen den Evolutionen erlauben, sie zu verbinden, alle anderen bringen einen eigenen Effekt, der von selbst
  wirkt (`skills_links.gd`, im Code `GameState.linked(schlüssel)`). Ganz oben wartet die Fusion aller Evolutionen.
- **Stufen:** Die fünf Elemente des Mahlstroms haben drei Stufen, 25 Meisterungslevel auseinander
  (`MasteryData.element_levels`), die Evolutionen vier (25, 60, 100). Jede Stufe ist stärker und sieht auch so aus
  (`rasengan_ball.gd`, `draw_element`). Rechts im Skilltree steht, ab wann die nächste kommt.

Grundskills lernt man im Prolog, einen nach dem anderen (`GameState.learn_skill(id)`). Wer ihn überspringt
oder schon einen Spielstand hat, bekommt alle fünf auf einmal (`GameState.learn_all()`).
Spielstände aus der Zeit der Skillpunkte werden beim Laden umgestellt, Gelerntes bleibt (`GameState._from_tree`).
