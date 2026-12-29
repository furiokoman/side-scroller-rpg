# Versus

Spieler gegen Spieler, bis zu 12, mit Bots für freie Plätze. Erreichbar im Titel über „Mit Freunden spielen“ → „Versus“ (nicht in der Demo).
Dabei öffnet sich gleich ein Raum, Freunde kommen über „Join“ mit der Raumnummer oder über den Link dazu. Ohne
Verbindung geht es mit Bots trotzdem.

## Modi (`VersusData.MODES`)

| Modus | Spieler | Maps | Ende |
|---|---|---|---|
| Duell | 2 | klein, mittel | drei gewonnene Runden, eine Runde dauert höchstens 90 s |
| Alle gegen alle | 3 bis 12 | alle | fünf Minuten, die meisten Siege |
| Wachfeuer | 4 bis 12, zwei Teams | mittel, groß | 400 Punkte oder acht Minuten |
| Letzte Wacht | 4 bis 12 | mittel, groß | ein Leben, der Riss frisst die Map von außen |

`harm` je Modus senkt den Schaden dort, wo viele auf einen losgehen.

## Regeln

- **Gleiche Kräfte:** Alle haben 1.000 Leben. Der Schaden ist ein Anteil davon (`HITS`: je Treffer und
  höchstens je Angriff in 1,5 s) und hat mit den Werten der Story nichts zu tun.
- **Kräfte in Prozent:** Der Gastgeber stellt jeden Skill, jede Verwandlung, Sprung und Energie von 0 bis 200 %
  ein. 100 % ist Meisterung 100, 0 % schaltet die Kraft ab. Grundlagen wie Schwert, Faust und Sprung bleiben
  auch bei 0 % benutzbar. Glücksfähigkeiten sind aus (`OFF_PERKS`).
- **Klone:** Jeder hat höchstens zwei, und sie können nur, was der allererste Klon in der Story kann: laufen und
  einzelne Schläge (`CLONES_ROOM`). Der Gastgeber kann bis zu vier erlauben und das Können auf „Geübt“ oder
  „Meister“ stellen (`CLONE_LEVELS`, Klonmeisterung 0, 50, 100). Code fragt dafür `GameState.clone_level()`, nicht
  `prof_level("clones")`. Der Prozentwert der Schattenwacht ändert nur den Schaden der Klone.
- **Kämpfer:** Jeder wählt Stil, Verwandlung, eine Fusion und zwei Wachten.
- **Fortschritt:** Für die Dauer eines Kampfs leiht sich `Versus.begin` die Felder aus `BORROWED` von GameState,
  `Versus.end` legt sie zurück. Gespeichert und trainiert wird im Kampf nichts.

## Verteidigung (`guard.gd`, Aktion `guard`)

- **Halten:** Blocken von vorn, 30 % kommen durch. Jeder Treffer kostet Haltung. Ist sie leer, steht man 1,2 s offen.
- **Im letzten Moment drücken:** Parade, kein Schaden, Energie, und der Angreifer taumelt bei Nahkampf.
- **Wachten:** zwei von fünf, jede macht den Block gegen einen Skill vollkommen. Zeichen und Farben sind die der
  Gegner (`WardSign`). Wer am Boden liegt, kann sie wechseln.
- **Losreißen:** im Treffer drücken, kostet 50 Overdrive und stößt alle weg.
- **Story und Koop:** Blocken und Parade gibt es dort auch, mit denselben Zahlen (`scripts/player/block.gd`, der Treffer
  kommt über `take_hit`). Eine Parade betäubt den Angreifer kurz und wirft Geschosse zurück, die sich umdrehen lassen.
  Wachten und Losreißen gibt es nur im Versus. Griffe ohne Rückstoß lassen sich nicht blocken.
- Betäubt wird man höchstens 0,6 s am Stück, danach 1,5 s gar nicht.

## Wer entscheidet was (`match.gd`)

Jedes Gerät spielt seine eigene Figur, der Gastgeber dazu die Bots. Der Angreifer stellt fest, dass er trifft, und
schickt den Treffer an das Gerät des Getroffenen. Dort entscheidet `guard.gd`, was daraus wird. Blocken und Parieren
fühlt sich deshalb auch mit Verzögerung richtig an. Der Gastgeber zählt, führt die Uhr und sagt dreimal pro Sekunde
allen den Stand. Geht er, zählt der nächste weiter, nur die Bots verschwinden.

| Nachricht | Inhalt |
|---|---|
| `vhi`, `vlobby`, `vstart` | eigener Kämpfer, Einstellungen des Raums, Start |
| `vp` | Figuren als kurze Listen, 20-mal pro Sekunde |
| `vh`, `ve`, `vres` | Treffer, Wirkung ohne Schaden, Antwort darauf |
| `vd`, `vs` | jemand ist gefallen, Stand |

Skills sehen einen Gegenspieler wie einen Gegner (`rival.gd`). Wer einen neuen Skill schreibt, fragt deshalb
`player.foes()` statt der Gruppe `enemies` und setzt `hit_tag`, wenn der Treffer in `HITS` einen eigenen Wert haben soll.

## Direkte Verbindung (`scripts/net/direct.gd`)

Im Browser verbinden sich je zwei Spieler zusätzlich direkt miteinander (WebRTC). Der Relay-Server stellt sie nur
einander vor (`rtc`), danach laufen alle Nachrichten eines Kampfs ohne Umweg. Klappt es zwischen zweien nicht, geht es
zwischen ihnen über den Relay weiter. Im Raum steht unter jedem Namen die Zeit für hin und zurück, mit „direkt“, wenn
die Abkürzung steht. Die eigene Adresse erfährt jedes Gerät von öffentlichen STUN-Servern (Google, Cloudflare), und
Spieler im selben Raum sehen gegenseitig ihre IP-Adresse. Android-App und PC-Version haben kein WebRTC und bleiben
beim Relay.

## Maps (`data/versus_maps.gd`)

Neun Maps mit festem Aufbau und je einer Besonderheit. Was sich bewegt, rechnet `arena.gd` aus der Uhr des Kampfs und
dem Startwert aus, darum sehen es alle gleich, ohne Nachricht. Eine Map braucht genug `spawns`, von links nach rechts.

## Tempo

Zwölf Kämpfer sind für Handys viel, gebremst hat vor allem das Zeichnen. Darum:

- Was sich bewegt, zeichnet mit `Ink` (`scripts/fx/ink.gd`) statt mit `draw_circle`, `draw_line` oder
  `draw_colored_polygon`: So gehen viele Formen zusammen an die Grafikkarte.
- Was außerhalb des Bildes ist, wird nicht neu gezeichnet (`GameFeel.on_screen`).
- Bots teilen sich die Listen der Gegner und der Geschosse (`_rivals_of`, `threats`), sie gelten für ein Bild.
- Schafft ein Gerät 2 Sekunden lang keine 45 Bilder pro Sekunde, spart es bis zum Ende des Kampfs an Effekten
  und zeichnet höchstens 720 Zeilen (`GameFeel.light`, `Settings.save_pixels`).

## Testen

```
MODE=all MAP=each BOTS=7 SECONDS=60 godot --headless --fixed-fps 60 --script res://tests/versus_bench.gd
```

spielt Kämpfe nur mit Bots und zeigt Schaden je Angriff, Stürze und Bots, die hängen bleiben. `tests/versus_net.gd`
ist ein Mitspieler über einen Relay-Server (`SPIRIT_RELAY`): mehrmals starten, am Ende müssen alle dieselbe Tabelle
haben. Im Smoke-Test sind es die Teile `_versus_room`, `_versus_defence`, `_versus_modes` und `_versus_maps`.
