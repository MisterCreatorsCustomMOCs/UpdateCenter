#!/usr/bin/env python3
"""
MC Update Center - creates update.json from update.src.json
(c) MisterCreators Custom MOCs - mistercreator.de

Usage:
    python make_update_json.py <project folder> [<project folder> ...]
    python make_update_json.py --all <folder with all projects>

update.src.json (written by hand, lies next to update.json in the project folder):
{
  "id": "lightpad",                     short id, never change it
  "name": "LightPad",                   name in the Update Center
  "version": "1.7",                     raise it for every release
  "detect": "/WIDGETS/LightPad/main.lua",   file that shows the project is installed (optional)
  "note": "...",                        short note after the installation (optional, max 60 chars)
  "radio": "pl18ev",                    only for this radio (optional, e.g. firmware)
  "files": [
    {"src": "LightPad/*.lua", "dst": "/WIDGETS/LightPad/", "exclude": ["configs.lua"]},
    {"src": "LightPad/configs.lua", "dst": "/WIDGETS/LightPad/configs.lua", "opt": 2},
    {"src": "LightPad2/main.lua", "dst": "/WIDGETS/LightPad2/main.lua", "opt": 1},
    {"src": "firmware/EdgeTX-*-PL18EV-MC*.bin", "dst": "/FIRMWARE/", "latest": true}
  ],
  "bridge": {"src": "firmware/mc-brick-bridge-*-esp32s3-ota.bin", "chip": "esp32s3", "latest": true}
}

  src     path in the repo (relative to the project folder), * and ? allowed
  dst     path on the SD card; ending with / = folder, the file name is kept
  opt 1   only installed when the folder already exists on the radio (extra copies)
  opt 2   only installed when the file is missing (settings of the user are kept)
  latest  of all matching files only the one with the highest version number
  bridge  firmware of the MC Brick Bridge itself (no other files in this package)

The script fills in size and SHA-256 and checks the limits of the bridge
(48 files, 1.8 MB per package, destination max 50 characters).
"""
import fnmatch, glob, hashlib, json, os, re, sys

MAX_FILES = 48
MAX_SIZE = 0x1E0000          # firmware slot of the bridge = staging area
MAX_DST = 50


def natural_key(s):
    return [int(t) if t.isdigit() else t.lower() for t in re.split(r"(\d+)", s)]


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for b in iter(lambda: f.read(65536), b""):
            h.update(b)
    return h.hexdigest()


def expand(base, entry):
    pattern = entry["src"].replace("\\", "/")
    hits = sorted(glob.glob(os.path.join(base, pattern)), key=natural_key)
    hits = [h for h in hits if os.path.isfile(h)]
    for ex in entry.get("exclude", []):
        hits = [h for h in hits if not fnmatch.fnmatch(os.path.basename(h), ex)]
    if entry.get("latest") and hits:
        hits = [hits[-1]]
    if not hits:
        raise SystemExit(f"  ERROR: no file for '{pattern}'")
    return hits


def build(folder):
    src_file = os.path.join(folder, "update.src.json")
    with open(src_file, encoding="utf-8") as f:
        src = json.load(f)
    out = {k: src[k] for k in ("id", "name", "version") }
    for k in ("detect", "note", "radio"):
        if src.get(k):
            out[k] = src[k]
    if len(out.get("note", "")) > 60:
        raise SystemExit("  ERROR: note longer than 60 characters")
    total = 0
    if "bridge" in src:
        b = src["bridge"]
        path = expand(folder, b)[0]
        rel = os.path.relpath(path, folder).replace("\\", "/")
        out["bridge"] = {"src": rel, "size": os.path.getsize(path), "sha256": sha256(path),
                         "chip": b.get("chip", "esp32s3")}
        total = out["bridge"]["size"]
        print(f"  bridge firmware {rel} ({total} bytes)")
    files = []
    for e in src.get("files", []):
        for path in expand(folder, e):
            rel = os.path.relpath(path, folder).replace("\\", "/")
            dst = e["dst"]
            if dst.endswith("/"):
                dst += os.path.basename(path)
            if len(dst) > MAX_DST:
                raise SystemExit(f"  ERROR: destination too long (max {MAX_DST}): {dst}")
            f = {"src": rel, "dst": dst, "size": os.path.getsize(path), "sha256": sha256(path)}
            if e.get("opt"):
                f["opt"] = int(e["opt"])
            files.append(f)
            total += f["size"]
            print(f"  {rel} -> {dst} ({f['size']} bytes)")
    if files:
        if "bridge" in out:
            raise SystemExit("  ERROR: a bridge package can't have other files")
        out["files"] = files
    if len(files) > MAX_FILES:
        raise SystemExit(f"  ERROR: more than {MAX_FILES} files")
    if total > MAX_SIZE:
        raise SystemExit(f"  ERROR: package too big ({total} > {MAX_SIZE} bytes)")
    with open(os.path.join(folder, "update.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, indent=1, ensure_ascii=False)
        f.write("\n")
    print(f"  -> update.json: {out['id']} {out['version']}, {len(files)} files, {total} bytes")


def main(args):
    if not args:
        print(__doc__)
        return 1
    folders = args
    if args[0] == "--all":
        root = args[1]
        # project folders and one level below (e.g. "Custom EdgeTX V2.12.5/<repo folder>")
        found = glob.glob(os.path.join(root, "*", "update.src.json")) + \
                glob.glob(os.path.join(root, "*", "*", "update.src.json"))
        folders = sorted(os.path.dirname(p) for p in found)
    errors = 0
    for d in folders:
        print(d)
        try:
            build(d)
        except SystemExit as e:      # one broken project must not stop the others
            print(e)
            errors += 1
    if errors:
        print(f"\n{errors} project(s) with errors, their update.json was NOT changed")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
