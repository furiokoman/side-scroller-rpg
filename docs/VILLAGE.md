# Das Dorf und die Wirtschaft

Ascheheim ist ein begehbares Dorf ohne Gegner. Es wächst mit der Geschichte. Hinein geht es nach einer
geschafften Stage, nach einem Game Over und über die Weltkarte, hinaus durch das Tor oder im Pausenmenü.
Wer nicht will, spielt einfach weiter. In einem Koop-Raum ist es zu, weil dort die Stage des Gastgebers gilt.

Zahlen und Texte: `data/economy_data.gd`, `data/village_data.gd`. Regeln: `scripts/core/economy.gd`.
Dorf: `scripts/world/village.gd`, Gespräche und Läden: `scripts/ui/village_screen.gd`.

## Was man sammelt

- **Glutsplitter** lassen alle Gegner fallen. Sie sind die Währung.
- **Material** gibt es je Region eine Sorte: von starken Gegnern, Bossen und Schätzen.
- Beim Tod bleibt alles erhalten. Die Eule **Mira** holt die Wacht und alles, was noch herumliegt, ab.

## Wer etwas anbietet

| Wer | ab Stage | Was |
|---|---|---|
| Ilka, Heilerin | 1 | Heiltränke und einen größeren Gürtel (Platz 2 bis 5 ab Stage 4, 8, 12, 16) |
| Jorun, Splittermühle | 1 | macht Glutsplitter, 5 Stufen |
| Pim, Schmelzofen | 2 | einfache Waffen, 3 Stufen |
| Brann, Schmied | 4 | bessere Waffen mit einer Eigenschaft, verfeinert alle |
| Sefa, Echospeicher | 6 | sammelt Meisterungs-EP für eine Meisterung nach Wahl, 5 Stufen |

## Regeln

- Maschinen arbeiten **pro besiegter Gruppe**, ein Boss zählt doppelt. Nichts hängt an der Uhrzeit.
- Ein neuer Run beginnt mit vollem Gürtel. Bei „Gnadenlos“ gibt es einen einzigen Trank pro Run.
- Es gibt nur Waffen für Schwert und Faust, je eine in Benutzung: einfache geben +10 % Schaden,
  die besten voll verfeinert +60 %.
- Der Echospeicher legt einen Teil (6 bis 15 %) der erspielten Meisterungs-EP zusätzlich zurück. Üben bringt
  also immer mehr. Eine Grenze nach Level gibt es nicht, der Speicher fasst mit jedem Akt mehr.
- Koop: jeder hat sein eigenes Dorf und seinen eigenen Vorrat. Versus: Waffen und Tränke zählen nicht.

## Etwas hinzufügen

- **Bewohner:** ein Eintrag in `VillageData.PEOPLE`. Antworten stehen je Akt in einer Liste, die letzte gilt weiter.
- **Waffe:** ein Eintrag in `EconomyData.WEAPONS`. Eine neue Eigenschaft braucht auch Code in `player_body.gd`.
- Alle Texte brauchen die vier Übersetzungen in `locale/`.
- Tests: `_economy`, `_village` und `_menu_ways` in `tests/smoke.gd`.
