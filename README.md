# Side Scroller RPG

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
| Neustart | R | – |

## Projektstruktur

```
data/player_data.gd        Alle Spieler-Werte + Kombo-Daten (Balancing hier)
scenes/                    main, player, training_dummy
scripts/core/              Autoloads: GameInput (Tastenbelegung), GameFeel (Hitstop, Shake, FX)
scripts/player/player.gd   Bewegung, Sprung, Dash, Kombo, Zeichnen der Figur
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
3. Level-up & Evolutionen (4 Pfade, Karten-Auswahl, Evolutionen, Fusionen)
4. Feinschliff (Grafik, Sound, Menüs)
