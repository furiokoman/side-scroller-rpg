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
| Spezial 1 (Projektil/Strahl, Kamehameha: halten) | K | K |
| Spezial 2 (AoE/Klone/Haki) | L | L |
| Evolution (bei vollem Overdrive) | U | U |
| Level-up-Karte wählen | 1 / 2 / 3 oder A/D + J | Karte antippen |
| Pause | Esc / P | II oben rechts |
| Ton an/aus | M | im Pausemenü |
| Neustart | R | im Pausemenü |

## Projektstruktur

```
data/player_data.gd        Alle Spieler-Werte + Kombo-Daten (Balancing hier)
data/skill_data.gd         Pfade, Skills, Upgrade-Karten, Evolutionen, Fusionen (neue Fähigkeiten hier eintragen)
scenes/                    main, player, training_dummy
scripts/core/              Autoloads: GameInput (Tasten), GameFeel (Hitstop, Shake, FX), GameState, Sfx (Sounds per Code)
scripts/player/player.gd   Bewegung, Sprung, Dash, Kombo, Schadensformel, Zeichnen der Figur
scripts/player/skills.gd   K / L / U, Evolutions-Modi, passive Auren
scripts/core/game_state.gd Stage, Level, XP, Build (bleibt über Stages erhalten)
data/enemy_data.gd         Gegnerwerte + Stage-Ablauf (Wellen, Boss)
scripts/enemies/           Gegner, Boss, Projektile (Schnittstelle: take_hit(damage, knockback, crit))
scripts/fx/                Schadenszahlen, Treffer-Funken, Afterimages, Kamera-Shake
scripts/ui/                HUD und Touch-Steuerung
scripts/world/             Stage-Geometrie, Wellen-Director (Arena-Lock), Parallax-Hintergrund
.github/workflows/         Web-Export + Deploy auf GitHub Pages
```

## Fahrplan

1. ✅ Grundgerüst & Kampf (Bewegung, Sprung, Dash, Kombo, Game Feel, Touch, Web-Deploy)
2. ✅ Gegner & Stage (3 Gegnertypen, Wellen, Boss, HP/Energy/Overdrive)
3. ✅ Level-up & Evolutionen (4 Pfade, Karten-Auswahl, Evolutionen, Fusionen)
4. ✅ Feinschliff (Titelmenü, Pause, synthetische Sounds, Stage-Farbpaletten, Statistik)

## Level-up-System

Gegner lassen grüne Essenz-Orbs fallen. Bei jedem Level-up pausiert das Spiel und du wählst 1 von 3 Karten.
Karten gehören zu 4 Pfaden (Schwert/Bleach, Energie/Dragon Ball, Technik/Naruto, Kraft/One Piece):

- **Passiv**: Werte-Boni (bis Stufe 3)
- **Aktiv**: belegt K oder L (Getsuga Tensho, Kamehameha, Rasengan, Aura-Schub, Schattendoppelgänger, Königshaki)
- **Technik**: Shunpo (Dash schneidet), Rüstungshaki (3. Kombo-Treffer doppelt)
- **Evolution** (ab 3 Karten in einem Pfad): Bankai, Super-Saiyajin, Sage-Modus, Gear-Modus, per U aktivieren
- **Fusion** (zwei Pfade auf Stufe 2, seltene Karte): Getsuga-Kamehameha, Haki-Doppelgänger, Shunpo-Rasengan, Super-Gear
