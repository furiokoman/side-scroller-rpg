# Foto-Look: so entstehen die Bilder

Das ganze Spiel im gerenderten Look, Figuren mit Anime-Touch. Lebt nur auf diesem
Branch und wird nie nach main gemischt. Bewegung, Kampf, Karten und Texte sind die
Skripte des echten Spiels, nur das Aussehen kommt aus Bildern.

## Was wo ist

- `foto/bank.gd` lädt Figuren, `enemy_look.gd` und `hero_look.gd` zeichnen sie, `hero.gdshader` färbt die Formen.
- `foto/world_look.gd` und `world.gdshader`: Oberflächen für alles, was MeshBrush malt. `region_kit.gd` (Boden, Plattformen,
  Häuser), `rooms.gd` (Innenräume), `things.gd` (Objekte) setzen Bilder aus `art/kit` ein. Fehlt ein Bild, wird wie früher gemalt.
- `foto/glow.gd` und `glow.gdshader`: Licht der Fähigkeiten.
- `foto/foto.tscn` ist nur ein Merkzeichen: web-deploy.yml baut den Branch nur, wenn es die Datei gibt.

## Ablauf

1. Python 3.13 mit `pip install bpy==5.3.1 numpy scipy pillow OpenEXR`. Arbeitsordner in `FOTO_WORK`.
2. Zwei npm-Pakete laden und entpacken, es wird nichts daraus ausgeführt:
   `npm pack ara3d-data@1.4.0` nach `$FOTO_WORK/ara`, `npm pack aframe-enviropacks@0.10.0` nach `$FOTO_WORK/env`.
3. Figuren: `python3 figs.py <ordner> <name> ...` (Menschen: `figures.py`, Bosse und Dorf: `bosses.py`),
   `python3 creatures.py <ordner> <name> ...` (alles andere). Spielfigur `hero hero_f` mit `--px=150`.
   Danach `packfig.py <ordner> ../../foto/art/fig <name> ... --to=80` (große Gegner 100, Bosse ohne, Spielfigur `--px=150 --to=90`).
4. Landschaft: `python3 kit.py <region> <ordner>/<region> [teile] --spp=40` für roofs, masts, towers, pines, ruins,
   things, rooms. Danach `packkit.py <ordner> <region> ../../foto/art/kit [landordner]`.
   Die Ferne von roofs kommt aus `land.py mid|far ...`.
5. Himmel `skies.py` (der Himmel von roofs ist der aus dem Teststück, nicht überschreiben), Oberflächen `details.py`.
6. Nach neuen Bildern importieren, dann `sh imports.sh` (verlustbehaftete Kompression, kleiner Download), noch einmal importieren.

Prüfen: `play.gd` spielt Abläufe durch und macht Bilder, `tour.gd` macht Bilder aller Orte einer Stage.
Veröffentlicht wird es mit jedem Web-Build von main unter `/foto/` (web-deploy.yml); ein Push hier allein veröffentlicht nichts.
`hero.py`, `pack.py`, `packat.py`, `layers.py`, `fire.py` und `textures.py` sind noch vom ersten Teststück.

Maßstab: 49 Spielpixel = 1 m.

## Quellen und Lizenzen

Alles darf kommerziell genutzt und weitergegeben werden. Gekauft wurde nichts.

| Was | Quelle | Lizenz |
|---|---|---|
| Körper, Kleidung, Haare, Haut- und Stofftexturen | MakeHuman, über npm `ara3d-data` 1.4.0 | CC0 1.0 (Lizenzdatei im Paket) |
| Gehen, Laufen, Springen (`mocap.json`, umgerechneter Auszug) | CMU Graphics Lab Motion Capture Database, über npm `ara3d` 0.34.0 | frei nutzbar, auch kommerziell; Nennung siehe unten |
| HDRIs `the_sky_is_on_fire`, `dikhololo_night_edit`, `winter_lake_01`, `autumn_hockey` | Poly Haven, über npm `aframe-enviropacks` 0.10.0 | CC0 1.0 |
| Fotos `rock_05`, `forrest_ground_03`, `sandstone_cracks`, `mossy_rock`, `bark_brown_02`, `brown_planks_04`, `aerial_grass_rock` | Poly Haven, über dasselbe Paket | CC0 1.0 |
| Fotos `Wood027`, `Fabric026`, `Metal035` | ambientCG, über dasselbe Paket | CC0 1.0 |
| Modelle der Landschaft, Gebäude, Objekte, Tiere, Kleidung, Haare, Masken, Waffen, Posen, Effekte | selbst gemacht | gehört zum Spiel |

Laut Readme von `aframe-enviropacks` stammen die HDRIs von HDRI Haven und die Texturen
von Texture Haven (beides heute Poly Haven) und CC0 Textures (heute ambientCG), alle CC0.

CMU: The data used in this project was obtained from mocap.cs.cmu.edu.
The database was created with funding from NSF EIA-0196217.
