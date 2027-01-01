# Foto-Look: so entstehen die Bilder

Teststück auf einem eigenen Branch (`foto/`), nicht Teil des normalen Spiels.
Es spielt sich wie das echte Spiel (gleiche Skripte für Bewegung, Kampf, Gegner),
nur das Aussehen kommt aus gerenderten Bildern.

## Ablauf

1. Python 3.13 mit `pip install bpy==5.3.1 numpy scipy pillow`. Arbeitsordner in `FOTO_WORK`.
2. Zwei npm-Pakete laden und entpacken, es wird nichts daraus ausgeführt:
   `npm pack ara3d-data@1.4.0` nach `$FOTO_WORK/ara`, `npm pack aframe-enviropacks@0.10.0` nach `$FOTO_WORK/env`.
3. Figuren: `python3 anim.py hero <ordner>` und `python3 anim.py foe <ordner>`, danach
   `python3 packat.py <ordner> hero ../../foto/art` (bzw. `foe`).
   Klingenbahn für den Schwertschweif: `python3 anim.py hero ../../foto/art/blade.gd atk1 atk2 atk3 --blade --quick`.
4. Landschaft: `land.py main|mid|far x0 x1 pixel_pro_meter bild.png samples`, danach `layers.py`
   (Farbe, Dunst, Himmel, `layers.gd`). Der Himmel ist das HDRI als Zahlenfeld (`sky.npy`, oberste Zeile zuerst).
5. Feuer: `python3 fire.py ../../foto/art/fire.webp` (kleine Strömungssimulation). Hilfsbilder: `textures.py`.
6. Nach neuen Bildern einmal importieren, dann `sh imports.sh` (verlustbehaftete Kompression, kleiner Download).

Prüfen: `drive.gd` spielt Abläufe durch und macht Bilder.
Veröffentlicht wird es mit jedem Web-Build von main unter `/foto/` (web-deploy.yml); ein Push hier allein veröffentlicht nichts.

Maßstab: 49 Spielpixel = 1 m. Figuren 160 px/m, Bodenebene 100 px/m.

## Quellen und Lizenzen

Alles darf kommerziell genutzt und weitergegeben werden. Gekauft wurde nichts.

| Was | Quelle | Lizenz |
|---|---|---|
| Körper, Kleidung, Haare, Haut- und Stofftexturen | MakeHuman, über npm `ara3d-data` 1.4.0 | CC0 1.0 (Lizenzdatei im Paket) |
| Gehen, Laufen, Springen (`mocap.json`, umgerechneter Auszug) | CMU Graphics Lab Motion Capture Database, über npm `ara3d` 0.34.0 | frei nutzbar, auch kommerziell; Nennung siehe unten |
| Himmel `the_sky_is_on_fire` | Poly Haven, über npm `aframe-enviropacks` 0.10.0 | CC0 1.0 |
| Fotos `rock_05`, `forrest_ground_03`, `sandstone_cracks` | Poly Haven, über dasselbe Paket | CC0 1.0 |
| Holzfoto `Wood027` | ambientCG, über dasselbe Paket | CC0 1.0 |
| Modelle der Landschaft, Maske, Schwert, Rüstteile, Posen, Feuer, Effekte | selbst gemacht | gehört zum Spiel |

Laut Readme von `aframe-enviropacks` stammen die HDRIs von HDRI Haven und die Texturen
von Texture Haven (beides heute Poly Haven) und CC0 Textures (heute ambientCG), alle CC0.

CMU: The data used in this project was obtained from mocap.cs.cmu.edu.
The database was created with funding from NSF EIA-0196217.
