# Spirit Clash (Side Scroller RPG)

Lineares 2D-Side-Scrolling-Action-RPG (inspiriert von *Bleach Training*),
das Kräfte aus Bleach, Dragon Ball, Naruto und One Piece mischt.
Gebaut mit **Godot 4.8**, komplett prozedurale Grafik (keine Bilddateien).

## Spielen

- **Browser / Handy:** nach jedem Push auf `main` baut GitHub Actions eine
  Web-Version und veröffentlicht sie auf GitHub Pages (Link im Tab *Actions*
  bzw. unter *Settings → Pages*). Handy quer halten.
- **Lokal:** Projekt in Godot 4.8 öffnen (`project.godot`) und F5 drücken.

## Steuerung

| Aktion | Tastatur | Touch |
|---|---|---|
| Laufen | A / D oder Pfeiltasten | ◀ ▶ |
| Springen (Doppelsprung) | W / ↑ / Leertaste | JUMP |
| Dash (mit i-Frames) | Shift | DASH |
| 3-Hit-Kombo | J / Linksklick | ATK |
| Skills (sobald gelernt): 1 Getsuga · 2 Kamehameha (halten = Strahl) · 3 Aura-Schub · 4 Rasengan · 5 Klone · 6 Königshaki | 1–6 (K = 1, L = 2) | eigener Button pro Skill |
| Evolution (bei vollem Overdrive) | U | U |
| Skillbaum öffnen / schließen | Tab / B | BAUM oben rechts |
| Im Skillbaum | Pfeile, Enter/J = lernen, E = Evolution auf U | Knoten antippen, nochmal tippen oder „Lernen“ |
| Pause | Esc / P | II oben rechts |
| Ton an/aus | M | im Pausemenü |
| Neuer Run (Baum bleibt) | R | im Pausemenü |

## Projektstruktur

```
data/player_data.gd        Alle Spieler-Werte + Kombo-Daten (Balancing hier)
data/skill_data.gd         Pfade, Skills, Skillbaum-Knoten, Evolutionen, Fusionen (neue Fähigkeiten hier eintragen)
scenes/                    main, player, training_dummy
scripts/core/              Autoloads: GameInput (Tasten), GameFeel (Hitstop, Shake, FX), GameState, Sfx (Sounds per Code)
scripts/player/player.gd   Bewegung, Sprung, Dash, Kombo, Schadensformel, Zeichnen der Figur
scripts/player/skills.gd   Skills 1–6 / U, Evolutions-Modi, passive Auren
scripts/core/game_state.gd Stage, Level, XP, Skillpunkte, gelernte Knoten (bleiben über Stages erhalten)
data/enemy_data.gd         Gegnerwerte + Stage-Ablauf (Wellen, Boss)
scripts/enemies/           Gegner, Boss, Projektile (Schnittstelle: take_hit(damage, knockback, crit))
scripts/fx/                Schadenszahlen, Treffer-Funken, Afterimages, Kamera-Shake
scripts/ui/                HUD, Skillbaum, Menüs, Touch-Steuerung
scripts/world/             Stage-Geometrie, Wellen-Director (Arena-Lock), Parallax-Hintergrund
.github/workflows/         Web-Export + Deploy auf GitHub Pages
```

## Fahrplan

1. ✅ Grundgerüst & Kampf (Bewegung, Sprung, Dash, Kombo, Game Feel, Touch, Web-Deploy)
2. ✅ Gegner & Stage (3 Gegnertypen, Wellen, Boss, HP/Energy/Overdrive)
3. ✅ Level-up & Evolutionen (4 Skillbäume, Evolutionen, Fusionen)
4. ✅ Feinschliff (Titelmenü, Pause, synthetische Sounds, Stage-Farbpaletten, Statistik)

## Stages

Stage 1 ist handgebaut. Ab Stage 2 wird jede Stage aus ihrer Nummer erzeugt
(`EnemyData.layout`): länger, mehr Wellen, mehr und härtere Gegner, eigene Plattformen.
Vier Kulissen wechseln sich ab, jede mit eigenem Boss und eigenem Angriffs-Set (`EnemyData.THEMES`):

| Kulisse | Boss | Besonderer Angriff |
|---|---|---|
| Nachtdorf | Arrancar-Kommandant | Cero: große Energiekugel am Boden (drüberspringen) |
| Hafen im Nebel | Marine-Vizeadmiral | springt oft und schickt Schockwellen (springen) |
| Wüstenfestung | Saiyajin-Krieger | Ki-Salven und Cero |
| Waldtempel | Akatsuki-Ninja | teleportiert sich hinter dich und schlägt zu (wegdashen) |

Gegner erscheinen immer innerhalb der Arena und können sie nicht verlassen.

## Fortschritt

Level, Skillpunkte und Skillbaum bleiben erhalten, wenn du stirbst: du bist im nächsten Run
stärker und kommst weiter. **Checkpoints:** Stage 4, 7, 10 … werden freigeschaltet, sobald du sie
erreichst. Nach dem Tod wählst du „Ab Stage N“ (letzter Checkpoint) oder „Ab Stage 1“.
Auch die aktuelle Stage wird gespeichert: Tab schließen oder Handy sperren beendet den Run nicht. Gespeichert wird lokal
(`user://save.cfg`, im Browser im Speicher der Seite), also auch nach dem Neuladen.
Im Pausemenü löscht „Fortschritt löschen“ (zweimal tippen) alles.

## Skillbäume

Gegner lassen grüne Essenz-Orbs fallen (spätere Stages geben mehr). Jedes Level gibt
2 Skillpunkte, jedes 5. Level einen Bonuspunkt. Leveln ist endlos.
Den Skillbaum kannst du jederzeit öffnen, das Spiel pausiert solange.

4 Bäume (Schwert/Bleach, Energie/Dragon Ball, Technik/Naruto, Kraft/One Piece) mit je 4 Stufen:

| Stufe | frei ab (Punkte im Baum) | Inhalt |
|---|---|---|
| 1 | 0 | erster aktiver Skill + Passiv |
| 2 | 3 | zwei Passive (bis Rang 5) |
| 3 | 8 | zweiter aktiver Skill oder Technik (Shunpo, Rüstungshaki) |
| 4 | 15 | Evolution (Bankai, Super-Saiyajin, Sage-Modus, Gear-Modus) |

- **Fusionen** brauchen je 10 Punkte in zwei Bäumen: Getsuga-Kamehameha, Haki-Doppelgänger, Shunpo-Rasengan, Super-Gear.
- Mehrere Evolutionen gelernt? Im Baum wählen, welche U auslöst.
- XP pro Level steigt quadratisch (`SkillData.xp_for_level`): Stage 1 bringt etwa Level 6,
  der ganze Baum ist in einem durchgehenden Run etwa ab Stage 15 voll.
- Alles gelernt (96 Ränge): jedes weitere Level gibt **Meisterschaft** (+2 % Schaden, +4 max HP).
