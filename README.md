# MC Functions Hub

**Author:** MisterCreators Custom MOCs · **Version:** 2.4 · formerly *MC Update Center*

App store for the EdgeTX radio: install, update and uninstall all MisterCreators Custom MOCs apps straight from GitHub – without a PC. Every app has its own page with the README of its repository, including the pictures. The MC Brick Bridge connects to your home WLAN, downloads the files and sends them to the radio; the tool writes them to the SD card. The bridge firmware updates itself over WLAN.

| Project | Package id |
|---|---|
| MC Functions Hub | `updatecenter` |
| MC Brick Bridge firmware | `brickbridge` |
| Brick Connect + BBData | `brickconnect` |
| LightPad (widget, LightPad Editor, lpout) | `lightpad` |
| PortFinder | `portfinder` |
| ModelShare | `modelshare` |
| RxTxBatt widget | `rxtxbatt` |
| RGB Status | `rgbstatus` |
| btn3p | `btn3p` |
| EdgeTX PL18EV custom firmware | `edgetx-pl18ev` |

## Requirements

- EdgeTX 2.12 with the MC custom firmware (internal module = CRSF on the Bluetooth port) and an **MC Brick Bridge**. Installing and updating needs bridge 2.8 or newer, the app pages (README, pictures, uninstall) need **bridge 2.10.4** or newer – the Functions Hub offers the bridge update itself.
- **Bridge 2.10.2 and "GitHub not reachable":** in this version downloads can break off. Install 2.10.4 once with Brick Connect: copy `mc-brick-bridge-2.10.4-esp32s3-ota.bin` from [BrickConnect-for-EdgeTX/BRICKBRIDGE](https://github.com/MisterCreatorsCustomMOCs/BrickConnect-for-EdgeTX/tree/main/BRICKBRIDGE) to `/BRICKBRIDGE` on the SD card and start the bridge update in Brick Connect.
- A WLAN with internet access in range of the radio (2.4 GHz).

## Installation

Copy `SCRIPTS/TOOLS/MCUpdate.lua` to `/SCRIPTS/TOOLS/` on the SD card. After that the Functions Hub updates itself. In the tools menu it is called *MC Functions Hub*.

## Use

1. *Tools → MC Functions Hub*.
2. **WLAN symbol** (top right): **Search networks** → tap your network → enter the password → **OK**. Up to 5 networks are saved on the bridge; next time it connects by itself to the best one in range. The colour line under the symbol shows the state.
3. **My apps** – the installed apps: **Update**, **To app** (opens the app page) and **Remove**. **Update all** installs all updates; the bridge firmware comes last because the bridge restarts afterwards.
4. **Library** – all apps with their short description: **Install**, **Update** or *Installed*. Tap an app to open its page.
5. **App page** – version, size, short description and the README of the repository. The text appears while it is still loading; the pictures follow one after another. Pictures are cached on the SD card (`/SCRIPTS/TOOLS/MCUpdate/cache`) until the page is closed. A picture that failed can be tapped to load it again.
6. **Remove** deletes the files of the app and empty folders. Your own settings (e.g. `configs.lua` of LightPad) stay.

The list, the tabs and the app pages scroll with a finger or the wheel.

While files are downloaded, the bridge disconnects all Bluetooth devices (memory for the HTTPS connection). The transfer to the radio runs at about 2–4 KB/s: scripts take seconds, a radio firmware (1.6 MB) about 7–12 minutes. A radio firmware is only copied to `/FIRMWARE` – flash it in the EdgeTX bootloader as usual.

Files are written as `<name>.mcu` first and only replace the old file when they arrived completely. Your own settings are only written when they don't exist yet. Extra widget copies (e.g. `LightPad2`) are only updated when they exist on the radio.

Installed versions: `/SCRIPTS/TOOLS/MCUpdate/installed.txt`, installed files per app: `/SCRIPTS/TOOLS/MCUpdate/files/<id>.txt`.

## Pictures on the app page

EdgeTX can only open small pictures in Lua. `tools/make_update_json.py` therefore writes a small JPEG copy (max. 450 px wide) of every README picture to `<repository>/.mcstore/<path>.jpg`; the bridge loads that copy first. Needs Pillow once: `pip install pillow`. Commit the `.mcstore` folder together with `update.json`.

The short description in the library comes from `description` in `update.src.json`, otherwise from the GitHub "About" text of the repository.

## How it works

```
GitHub (raw.githubusercontent.com)
  catalog.json  ── lists all projects (repo / branch / folder)
  <repo>/update.json ── version + file list with size and SHA-256
        │ HTTPS (home WLAN)
MC Brick Bridge ── checks SHA-256, keeps the files in its spare firmware slot (1.8 MB)
        │ CRSF (frame 0x8C, commands 0x50-0x6D)
MC Functions Hub (Lua) ── writes the files to the SD card
```

The catalog is read from `https://raw.githubusercontent.com/MisterCreatorsCustomMOCs/UpdateCenter/main/catalog.json`.

## Publishing a new version

See [VEROEFFENTLICHEN.md](VEROEFFENTLICHEN.md) (German). In short: raise `version` in `update.src.json`, run `tools/make_update_json.py`, commit and push `update.json` together with the files. No GitHub release is needed.

## Version history

- **v2.4**: Safe installation: every data packet has a second checksum (needs bridge 2.10.4), a new file is checked before it replaces the old one. The Functions Hub knows its own version, also when it was copied from the PC. If the Functions Hub does not start after an update: delete `MCUpdate.lua` and `MCUpdate.luac` in `/SCRIPTS/TOOLS` and copy `MCUpdate.lua` from this repository.
- **v2.3**: New name *MC Functions Hub* (also in the EdgeTX tools menu). App store: *My apps* and *Library*, app pages with README and pictures, uninstall, scrolling lists, WLAN symbol in the title bar. Pictures are cached until the page closes. Needs bridge 2.10.2 for the app pages.

- **v1.3**: About 7 times faster transfer to the radio: requests only as many data frames as EdgeTX keeps for Lua between two runs (4), the next request goes out in the same run, lost frames are asked again after 0.25 s instead of 0.6 s.
- **v1.2**: A failed download shows why (HTTP status or no connection), which file and the free RAM of the bridge (needs bridge 2.9.1).
- **v1.1**: Language button **DE** / **EN**, shared with all MisterCreators programs (`/SCRIPTS/mclang.txt`).
- **v1.0**: first version (needs MC Brick Bridge 2.8).
