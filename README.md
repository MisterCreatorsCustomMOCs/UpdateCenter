# MC Update Center

**Author:** MisterCreators Custom MOCs · **Version:** 1.3

Installs and updates all MisterCreators Custom MOCs projects on an EdgeTX radio straight from GitHub – without a PC. The MC Brick Bridge (firmware 2.8 or newer) connects to your home WLAN, downloads the files and sends them to the radio; the tool writes them to the SD card. The bridge firmware updates itself directly over WLAN.

| Project | Package id |
|---|---|
| MC Update Center | `updatecenter` |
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

- EdgeTX 2.12 with the MC custom firmware (internal module = CRSF on the Bluetooth port) and an **MC Brick Bridge 2.8** or newer. Update the bridge once with Brick Connect.
- A WLAN with internet access in range of the radio (2.4 GHz).

## Installation

Copy `SCRIPTS/TOOLS/MCUpdate.lua` to `/SCRIPTS/TOOLS/` on the SD card. After that the Update Center updates itself.

## Use

1. *Tools → MC Update Center*.
2. **WLAN** → **Search networks** → tap your network → enter the password → **OK**. The network is saved on the bridge (up to 5). Next time the bridge connects by itself to the best saved network in range. Saved networks can be connected or deleted in the WLAN screen.
3. The list shows every project with the installed and the newest version:
   - **Update** – a newer version is available (or the installed version is unknown),
   - **Install** – not installed yet,
   - **Again** – installs the current version again.
4. **Update all** installs all updates; the bridge firmware comes last because the bridge restarts afterwards.

While files are downloaded, the bridge disconnects all Bluetooth devices (memory for the HTTPS connection). The transfer to the radio runs at about 2–4 KB/s: scripts take seconds, a radio firmware (1.6 MB) about 7–12 minutes. A radio firmware is only copied to `/FIRMWARE` – flash it in the EdgeTX bootloader as usual.

Files are written as `<name>.mcu` first and only replace the old file when they arrived completely. Your own settings (e.g. `configs.lua` of LightPad) are only written when they don't exist yet. Extra widget copies (e.g. `LightPad2`) are only updated when they exist on the radio.

Installed versions: `/SCRIPTS/TOOLS/MCUpdate/installed.txt`.

## How it works

```
GitHub (raw.githubusercontent.com)
  catalog.json  ── lists all projects (repo / branch / folder)
  <repo>/update.json ── version + file list with size and SHA-256
        │ HTTPS (home WLAN)
MC Brick Bridge ── checks SHA-256, keeps the files in its spare firmware slot (1.8 MB)
        │ CRSF (frame 0x8C, commands 0x50-0x6A)
MC Update Center (Lua) ── writes the files to the SD card
```

The catalog is read from `https://raw.githubusercontent.com/MisterCreatorsCustomMOCs/UpdateCenter/main/catalog.json`.

## Publishing a new version

See [VEROEFFENTLICHEN.md](VEROEFFENTLICHEN.md) (German). In short: raise `version` in `update.src.json`, run `tools/make_update_json.py`, commit and push `update.json` together with the files. No GitHub release is needed.

## Version history

- **v1.3**: About 7 times faster transfer to the radio: requests only as many data frames as EdgeTX keeps for Lua between two runs (4), the next request goes out in the same run, lost frames are asked again after 0.25 s instead of 0.6 s.
- **v1.2**: A failed download shows why (HTTP status or no connection), which file and the free RAM of the bridge (needs bridge 2.9.1).
- **v1.1**: Language button **DE** / **EN**, shared with all MisterCreators programs (`/SCRIPTS/mclang.txt`).
- **v1.0**: first version (needs MC Brick Bridge 2.8).
