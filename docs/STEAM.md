# Steam: Windows, Steam Deck, Cloud

Was für Steam im Spiel steckt und was später in Steamworks eingetragen wird.

## Builds

`.github/workflows/pc-release.yml` baut bei jedem Push auf `main`:

| Build | Datei | Für |
|---|---|---|
| Windows (64 Bit) | `aurem.exe` | Windows 10 und 11 |
| Linux (64 Bit) | `aurem.x86_64` | Linux und Steam Deck |
| Demo Windows | `aurem-demo.exe` | eigene App-ID |
| Demo Linux | `aurem-demo.x86_64` | eigene App-ID |

Alle liegen im Release `pc-latest`. Der Workflow startet jeden Build einmal
(Windows auf einem echten Windows) und prüft dabei den Speicherordner.

Außerhalb von Steam hält sich die PC-Version selbst aktuell (`scripts/core/self_update.gd`).
Liegt das Spiel in einem Steam-Ordner (`steamapps`), ist das aus: Dort aktualisiert Steam.

In Steamworks bekommt jedes System ein eigenes Depot und eine Startoption:
Windows mit `aurem.exe`, Linux + SteamOS mit
`aurem.x86_64`. Das Steam Deck nimmt dann von selbst den
Linux-Build und braucht kein Proton.

## Systemanforderungen für die Shopseite

Zum Übertragen in Steamworks, Shopseite, Systemanforderungen (Stand 26.12.2026):

**Windows**

| Feld | Minimum | Empfohlen |
|---|---|---|
| Betriebssystem | Windows 10 (64 Bit) | Windows 10 oder 11 (64 Bit) |
| Prozessor | Zweikern mit 2,5 GHz und SSE4.2, z. B. Intel Core i3-4130 | Vierkern mit 3 GHz, z. B. Intel Core i5-8400 oder AMD Ryzen 5 2600 |
| Arbeitsspeicher | 4 GB RAM | 8 GB RAM |
| Grafik | Intel HD Graphics 4400 oder besser, OpenGL 3.3 | NVIDIA GeForce GTX 1050 oder AMD Radeon RX 560 |
| DirectX | Version 11 | Version 11 |
| Speicherplatz | 300 MB | 300 MB |
| Netzwerk | nur für den Online-Koop | nur für den Online-Koop |

**Linux und SteamOS:** Ubuntu 22.04 oder SteamOS 3 (64 Bit), sonst dieselben Werte ohne DirectX.

Woher die Werte kommen:

- **Gemessen** (Version vom 23.12.2026, ohne echte Grafikkarte): `aurem.exe` ist 115 MB
  groß, die Linux-Datei 86 MB. Ein voller Kampf in 1920 x 1080 brauchte höchstens
  526 MB Arbeitsspeicher und 87 MB Grafikspeicher. Für Spiellogik und Physik brauchte
  ein Bild auf einem Serverprozessor mit 2,3 GHz im Schnitt 4 bis 6 ms, in den
  langsamsten 5 % ab 10 ms (`tests/bench.gd`). Für 60 Bilder pro Sekunde sind 16,7 ms Zeit.
- **Vorgabe von Godot** für exportierte Spiele mit dem Compatibility-Renderer: mindestens
  OpenGL 3.3 oder Direct3D 11 und 2 GB RAM, empfohlen vier Kerne mit SSE4.2 und 4 GB RAM.
  Kann eine Grafikkarte kein OpenGL 3.3, weicht das Spiel unter Windows auf Direct3D 11 aus.
- **Geschätzt:** die genannten Prozessoren und Grafikkarten, der Aufschlag beim
  Arbeitsspeicher (Windows braucht selbst viel) und beim Speicherplatz (Reserve für
  Updates) sowie die Linux-Versionen. Auf echter Hardware wurde keine davon getestet.

Vor der Veröffentlichung der Shopseite einmal auf einem alten Laptop mit Intel-Grafik
und auf einem Steam Deck gegenprüfen.

## Kostenlose Demo

Umfang und Grenzen stehen in `scripts/core/demo.gd`. In Steamworks:

1. Beim Hauptspiel „Demo hinzufügen“, die Demo bekommt eine eigene App-ID mit eigenen Depots.
2. Die Shopseite des Hauptspiels muss vorher mindestens als „Demnächst“ sichtbar sein.
3. Den Link zur Shopseite in `Demo.STORE_URL` eintragen, dann zeigt das Endbild der Demo einen Knopf dorthin.
4. Die Demo speichert im selben Ordner wie das Spiel als `demo_save.cfg`. Am selben PC übernimmt die
   Vollversion den Stand von selbst. Soll das auch auf einem anderen Gerät gehen, in der Steam Cloud der
   Demo die gemeinsame Nutzung mit der App-ID des Hauptspiels einstellen und bei beiden das Muster
   `demo_save.cfg` ergänzen.

## Speicherstände in der Steam Cloud (Auto-Cloud)

Das Spiel speichert auf dem PC in einem festen Ordner (`project.godot`,
`custom_user_dir_name`). Steam gleicht die Dateien vor dem Start und nach dem
Beenden selbst ab, dafür ist kein eigener Server und kein Code nötig.
**Der Ordnername darf sich nach dem Release nie mehr ändern.**
Er trägt noch den früheren Arbeitstitel, damit bestehende Spielstände erhalten bleiben.

- Windows: `%APPDATA%\Wardens of Aurem\`
- Linux, Steam Deck: `~/.local/share/Wardens of Aurem/`

Einzutragen unter Steamworks, Anwendung, Steam Cloud:

| Feld | Wert |
|---|---|
| Byte-Kontingent pro Nutzer | 1048576 (1 MB) |
| Anzahl Dateien pro Nutzer | 20 |
| Root | `WinAppDataRoaming`, alle Betriebssysteme |
| Unterordner | `Wardens of Aurem` |
| Muster | je ein Eintrag: `save.cfg`, `save.cfg.bak`, `save_2.cfg`, `save_2.cfg.bak`, `save_3.cfg`, `save_3.cfg.bak`, `save_4.cfg`, `save_4.cfg.bak`, `achievements.cfg`, `achievements.cfg.bak` |
| Root-Override | Linux + SteamOS: `LinuxXdgDataHome`, gleicher Unterordner |

Nicht in die Cloud gehören Einstellungen des Geräts (Auflösung, Vollbild),
Logs und `shader_cache`.

`scripts/core/save_file.gd` schreibt jeden Spielstand erst daneben und
behält den vorigen als `save.cfg.bak`. Ist die Datei einmal kaputt, lädt das
Spiel die Kopie.

## Errungenschaften

Alle stehen in `data/achievement_data.gd`, dort steht auch, wie man eine
hinzufügt. Sie funktionieren überall: Das Spiel zeigt sie beim Freischalten
oben am Bildschirm und im Pausenmenü unter „Errungenschaften“. Läuft das Spiel
über Steam, gehen sie zusätzlich dorthin, und Steam zeigt seine eigene Meldung.
In der Demo gibt es keine, sie kommen mit dem Spielstand in der Vollversion.
Einen Spielstand zu löschen lässt sie stehen.

Für Steamworks (Statistiken und Erfolge) gibt
`tools/steam/export_achievements.gd` die Liste mit API-Namen, Namen und Texten
aus und zeichnet auf Wunsch die Symbole.

## Verbindung zu Steam

`scripts/core/steam_bridge.gd` ist die einzige Stelle, die mit Steam spricht.
Sie nutzt das Add-on GodotSteam und bleibt aus, solange `APP_ID` 0 ist. Das
Steam-Overlay pausiert das Spiel.

Sobald es die App-ID gibt:

1. `APP_ID` in `scripts/core/steam_bridge.gd` eintragen.
2. Das Add-on GodotSteam (GDExtension, für Godot 4.8) in die PC-Builds
   aufnehmen, es ist noch nicht drin. Nur in `pc-release.yml` vor dem Export
   nach `addons/` entpacken, nicht ins Repo legen: Web und Android haben
   keine passenden Dateien dafür. Feste Version mit Prüfsumme nehmen und
   `steamInitEx`, `getAchievement` und `overlay_toggled` gegen sie prüfen.
3. Errungenschaften und Steam Cloud in Steamworks anlegen (siehe oben).
4. Depots für Windows und Linux anlegen und die Builds hochladen.
5. Mit einem Steam-Konto testen: Errungenschaft, Overlay, Spielstand vom PC
   auf das Steam Deck und zurück.
