# Neue Versionen veröffentlichen (MC Functions Hub)

Der Functions Hub braucht **keine GitHub-Releases**. Es liest direkt aus dem Repo (Branch `main`):

1. `catalog.json` im Repo **UpdateCenter** – welche Projekte es gibt und in welchem Repo/Ordner sie liegen.
2. `update.json` im Projekt – Version und Dateiliste mit Größe und Prüfsumme (SHA-256).

## Ein Update veröffentlichen

1. Dateien des Projekts ändern wie bisher.
2. In `update.src.json` des Projekts die `version` hochzählen (z. B. `1.7` → `1.8`).
3. `update.json` neu erzeugen – Doppelklick auf `tools/update-json-erstellen.bat` (macht alle Projekte) oder:
   ```
   python tools/make_update_json.py "Y:\MisterCreators Custom MOCs\Projekte\EdgeTX\LightPad"
   ```
4. Dateien, `update.json` **und** den Ordner `.mcstore` (kleine Bilder für die App-Seite, braucht einmalig `pip install pillow`) committen und pushen.

Fertig. Auf der Funke im MC Functions Hub auf **Suchen** tippen. GitHub liefert geänderte Dateien bis zu etwa 5 Minuten verzögert aus (Cache).

Wichtig: `update.json` immer nach der letzten Dateiänderung neu erzeugen. Passt die Prüfsumme nicht, lädt die Bridge die Datei nicht („Download beschädigt“).

## Neue Bridge-Firmware

Die Firmware der MC Brick Bridge liegt im Repo **BrickConnect-for-EdgeTX** im Ordner `BRICKBRIDGE` (eigenes Paket, im Katalog mit `"path": "BRICKBRIDGE"`). Der Quellcode bleibt privat.

1. Neue `mc-brick-bridge-<Version>-esp32s3-ota.bin` in `BRICKBRIDGE` legen.
2. In `BRICKBRIDGE/update.src.json` die `version` anpassen.
3. `update-json-erstellen.bat` starten (nimmt automatisch die neueste `-ota.bin`), dann pushen.

## update.src.json

```json
{
 "id": "lightpad",
 "name": "LightPad",
 "version": "1.7",
 "detect": "/WIDGETS/LightPad/main.lua",
 "note": "Funke neu starten, damit das Widget neu lädt.",
 "files": [
  {"src": "LightPad/*.lua", "dst": "/WIDGETS/LightPad/", "exclude": ["configs.lua"]},
  {"src": "LightPad/configs.lua", "dst": "/WIDGETS/LightPad/configs.lua", "opt": 2},
  {"src": "LightPad2/*.lua", "dst": "/WIDGETS/LightPad2/", "exclude": ["configs.lua"], "opt": 1}
 ]
}
```

| Feld | Bedeutung |
|---|---|
| `id` | kurze Kennung, nie mehr ändern (steht in `installed.txt` auf der Funke) |
| `name` | Name in der Liste (max. 20 Zeichen) |
| `description` | Kurzbeschreibung in der Bibliothek (optional, max. 99 Zeichen; sonst der GitHub-„About“-Text) |
| `readme` | README für die App-Seite (optional, Standard `README.md`) |
| `version` | Versionsnummer; Vergleich Zahl für Zahl (`2.10` > `2.9`, `MC1.6` > `MC1.5`) |
| `detect` | Datei, an der man erkennt, dass das Projekt schon installiert ist (optional) |
| `note` | Hinweis nach der Installation (optional, max. 60 Zeichen) |
| `radio` | nur für diese Funke, z. B. `pl18ev` (optional, für Firmware) |
| `files[].src` | Pfad im Repo, `*` und `?` erlaubt |
| `files[].dst` | Ziel auf der SD-Karte, endet mit `/` = Ordner (Dateiname bleibt), max. 50 Zeichen |
| `files[].opt` | `1` = nur wenn der Ordner auf der Funke schon existiert (zweite Widget-Kopie), `2` = nur wenn die Datei fehlt (Einstellungen des Nutzers bleiben) |
| `files[].exclude` | Dateinamen, die das `*` nicht erfassen soll |
| `files[].latest` | bei mehreren Treffern nur die mit der höchsten Versionsnummer |
| `bridge` | Firmware der Bridge selbst (`src`, `chip`, `latest`), keine weiteren Dateien im selben Paket |

Grenzen der Bridge: 48 Dateien und 1,8 MB pro Paket.

## catalog.json

```json
{
 "v": 1,
 "owner": "MisterCreatorsCustomMOCs",
 "packages": [
  {"repo": "LightPad", "branch": "main", "path": ""},
  {"repo": "EdgeTX-Tools", "branch": "main", "path": "RxTxBatt"}
 ]
}
```

`path` ist der Ordner im Repo, in dem `update.json` liegt (leer = oberste Ebene). So können auch mehrere Projekte in einem gemeinsamen Repo liegen. Ein neues Projekt kommt dazu, indem man es hier einträgt – ohne neue Bridge-Firmware.

**Die Repo-Namen in der mitgelieferten `catalog.json` sind geschätzt** (= Ordnernamen). Bitte an deine echten Repos anpassen. Für die Paladin-Firmware gibt es noch kein Repo – `EdgeTX-PL18EV-Firmware` ist ein Platzhalter.
