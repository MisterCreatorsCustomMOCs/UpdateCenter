local toolName = "TNS|MC Functions Hub|TNE"   -- first line: EdgeTX only reads the first 1024 bytes for the name
-- MC Functions Hub (formerly MC Update Center) v2.4 for EdgeTX (Flysky Paladin PL18 / PL18EV)
-- App store for all MisterCreators Custom MOCs projects on GitHub
-- (Brick Connect, LightPad, ModelShare, PortFinder, ... and the MC Brick Bridge
-- firmware). The MC Brick Bridge (2.8 or newer) connects to the home WLAN,
-- downloads the files and sends them over CRSF; this tool writes them to the
-- SD card. Files are written as <name>.mcu first and only replace the old file
-- when they arrived completely.
--
-- "My apps": installed apps, update, uninstall. "Library": all apps.
-- App page: README of the repository with its pictures (bridge 2.10), install /
-- update / uninstall. Pictures are cached on the SD card while the page is open.
--
-- WLAN screen: search networks, connect with password, saved networks
-- (connect / delete). Installed versions: /SCRIPTS/TOOLS/MCUpdate/installed.txt,
-- installed files per app: /SCRIPTS/TOOLS/MCUpdate/files/<id>.txt
--
-- by MisterCreators Custom MOCs - mistercreator.de
--
-- Install: /SCRIPTS/TOOLS/MCUpdate.lua

local APP_NAME = "MC Functions Hub"
local VERSION  = "v2.4"

local FRAME       = 0x8C
local ADDR_MODULE = 0xEE
local ADDR_RADIO  = 0xEA
local REG_DIR     = "/SCRIPTS/TOOLS/MCUpdate"
local REG_FILE    = REG_DIR .. "/installed.txt"
local LANG_FILE   = "/SCRIPTS/mclang.txt"                       -- language of all MisterCreators programs
local CFG_FILE    = "/SCRIPTS/TOOLS/BrickConnect/config.txt"   -- older place (Brick Connect up to 2.5)
local FILES_DIR   = REG_DIR .. "/files"
local CACHE_DIR   = REG_DIR .. "/cache"
local DESC_FILE   = REG_DIR .. "/desc.txt"
local VIEW_F      = 0xFE     -- "file" number of README text / pictures on the bridge
local PER_PAGE    = 4
-- Data frames per request. EdgeTX keeps only 256 bytes of CRSF frames for Lua between
-- two runs of the script: 4 frames of 48 data bytes (58 bytes each) fit, a 5th is dropped.
-- (1.2 asked for 8-16 frames: the tail got lost and every block waited for the timeout.)
local CHUNKS_MAX  = 4
local CHUNKS_MIN  = 2
local DATA_RETRY  = 25       -- ask again after 0.25 s without the rest of a block
local unpack      = table.unpack or unpack

---------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------
local TXT = {
  de = {
    sub = "Apps & Updates",
    wlan = "WLAN", noWlan = "Kein WLAN verbunden", connecting = "Verbinde mit %s …",
    connected = "Verbunden: %s", wrongPw = "Falsches Passwort für %s", notFound = "%s nicht in Reichweite",
    failed = "Verbindung zu %s fehlgeschlagen", scanning = "Suche Netzwerke …", wlanOff = "WLAN startet …",
    check = "Suchen", checking = "Suche nach Updates …", updateAll = "Alle aktualisieren",
    needWlan = "Erst mit einem WLAN verbinden.", needWlan2 = "Oben rechts auf das WLAN-Symbol tippen.", wlanSetup = "WLAN einrichten",
    imgBig = "zu groß (%d×%d)", imgBad = "lässt sich nicht öffnen",
    none = "Keine Projekte gefunden.", errCheck = "Fehler beim Suchen: %s",
    inst = "Installieren", upd = "Update", again = "Neu", current = "aktuell",
    notInst = "nicht installiert", unknown = "installiert (Version ?)",
    saved = "Gespeicherte Netzwerke", noSaved = "Noch keine Netzwerke gespeichert.",
    connect = "Verbinden", forget = "Löschen", search = "Netzwerke suchen",
    found = "Gefundene Netzwerke", nothing = "Keine Netzwerke gefunden.", again2 = "Nochmal suchen",
    pwTitle = "Passwort für %s", show = "Zeigen", hide = "Verbergen", ok = "OK", space = "Leer",
    loading = "Lade %s herunter …", transfer = "Übertrage %s", file = "Datei %d / %d",
    done = "%s ist installiert.", doneAll = "Alles aktuell.", cancel = "Abbrechen", close = "Schließen",
    bridgeQ = "Neue Bridge-Firmware %s ist geladen.", bridgeQ2 = "Jetzt installieren? Die Bridge startet neu.",
    install = "Installieren", restarting = "Bridge startet neu …", later = "Später",
    noBridge1 = "Keine MC Brick Bridge gefunden.", noBridge2 = "Internes Modul auf CRSF stellen.",
    oldBridge = "Die Bridge braucht Firmware 2.8 oder neuer.", oldBridge2 = "Einmal mit Brick Connect updaten.",
    skipped = "übersprungen (Ordner fehlt)", writeErr = "Kann %s nicht schreiben",
    note = "Hinweis", restartTool = "MC Functions Hub neu starten, um die neue Version zu nutzen.",
    noConn = "keine Verbindung", brokeOff = "abgebrochen", file = "Datei", noAnswer = "Bridge antwortet nicht",
    E1 = "kein WLAN", E2 = "GitHub nicht erreichbar", E3 = "Datei fehlerhaft", E4 = "zu groß",
    E5 = "Download beschädigt", E6 = "Flash-Fehler", E7 = "Bridge beschäftigt", E8 = "zu wenig Speicher",
    E9 = "abgebrochen",
    myApps = "Meine Apps", store = "Bibliothek", isInst = "Installiert", toApp = "Zur App", remove = "Entfernen",
    uninstall = "Deinstallieren", reinstall = "Neu installieren",
    noApps = "Noch keine Apps installiert. Schau in die Bibliothek.", allInstalled = "Alle Apps sind installiert.",
    readmeLoad = "Lade Beschreibung …", readmeErr = "Beschreibung nicht verfügbar (%s)",
    needStore = "Beschreibung und Bilder brauchen Bridge 2.10.",
    uninstQ = "%s deinstallieren?", uninstQ2 = "%d Dateien werden gelöscht.",
    uninstQ3 = "Eigene Einstellungen (z. B. configs.lua) bleiben.",
    uninstDone = "%s ist deinstalliert.", filesLoad = "Lade Dateiliste …",
    installedV = "installiert %s", size = "Größe", picture = "Bild",
    imgAsk = "fragt die Bridge", imgFetch = "Bridge lädt von GitHub", imgWait = "wartet", imgTime = "Zeitüberschreitung", imgRetry = "antippen: neu laden",
    noUninst = "Nicht deinstallierbar", yes = "Ja, löschen",
  },
  en = {
    sub = "Apps & updates",
    wlan = "WLAN", noWlan = "No WLAN connected", connecting = "Connecting to %s …",
    connected = "Connected: %s", wrongPw = "Wrong password for %s", notFound = "%s not in range",
    failed = "Connection to %s failed", scanning = "Searching networks …", wlanOff = "WLAN starting …",
    check = "Search", checking = "Looking for updates …", updateAll = "Update all",
    needWlan = "Connect to a WLAN first.", needWlan2 = "Tap the WLAN symbol at the top right.", wlanSetup = "Set up WLAN",
    imgBig = "too large (%d×%d)", imgBad = "cannot be opened",
    none = "No projects found.", errCheck = "Search failed: %s",
    inst = "Install", upd = "Update", again = "Again", current = "up to date",
    notInst = "not installed", unknown = "installed (version ?)",
    saved = "Saved networks", noSaved = "No networks saved yet.",
    connect = "Connect", forget = "Delete", search = "Search networks",
    found = "Networks found", nothing = "No networks found.", again2 = "Search again",
    pwTitle = "Password for %s", show = "Show", hide = "Hide", ok = "OK", space = "Space",
    loading = "Downloading %s …", transfer = "Transferring %s", file = "File %d / %d",
    done = "%s is installed.", doneAll = "Everything is up to date.", cancel = "Cancel", close = "Close",
    bridgeQ = "New bridge firmware %s is downloaded.", bridgeQ2 = "Install now? The bridge restarts.",
    install = "Install", restarting = "Bridge is restarting …", later = "Later",
    noBridge1 = "No MC Brick Bridge found.", noBridge2 = "Set the internal module to CRSF.",
    oldBridge = "The bridge needs firmware 2.8 or newer.", oldBridge2 = "Update it once with Brick Connect.",
    skipped = "skipped (folder missing)", writeErr = "Can't write %s",
    note = "Note", restartTool = "Restart the MC Functions Hub to use the new version.",
    noConn = "no connection", brokeOff = "broke off", file = "file", noAnswer = "bridge does not answer",
    E1 = "no WLAN", E2 = "GitHub not reachable", E3 = "file damaged", E4 = "too big",
    E5 = "download damaged", E6 = "flash error", E7 = "bridge busy", E8 = "not enough memory",
    E9 = "cancelled",
    myApps = "My apps", store = "Library", isInst = "Installed", toApp = "Open", remove = "Remove",
    uninstall = "Uninstall", reinstall = "Reinstall",
    noApps = "No apps installed yet. Have a look in the library.", allInstalled = "All apps are installed.",
    readmeLoad = "Loading description …", readmeErr = "Description not available (%s)",
    needStore = "Description and pictures need bridge 2.10.",
    uninstQ = "Uninstall %s?", uninstQ2 = "%d files will be deleted.",
    uninstQ3 = "Your own settings (e.g. configs.lua) stay.",
    uninstDone = "%s is uninstalled.", filesLoad = "Loading file list …",
    installedV = "installed %s", size = "Size", picture = "Picture",
    imgAsk = "asking the bridge", imgFetch = "bridge loads from GitHub", imgWait = "waiting", imgTime = "timeout", imgRetry = "tap: load again",
    noUninst = "Can't be uninstalled", yes = "Yes, delete",
  },
}

---------------------------------------------------------------------
-- State
---------------------------------------------------------------------
local W, H
local C = {}
local lang = "de"
local screen = "main"      -- main | wifi | scan | kbd | work | app | uninst
local buttons = {}
local exitReq = false
local page = 0
local toast, toastUntil = nil, 0
local queue = {}

local bridge = { ok = false, lastRx = 0, fw = nil, features = 0, info = false }
local wifi = { state = 0, rssi = 0, ssid = "", saved = 0, busy = 0 }
local saved = {}           -- [i] = ssid
local refreshSaved
local scanList = {}        -- [i] = { ssid, rssi, auth }
local scanCount = 0
local pkgs = {}            -- [i] = { idx, id, version, name, flags, nfiles, size, detect, note }
local pkgCount = -1
local check = { state = 0, err = 0, count = 0, asked = false }
local registry = {}        -- id -> version
local kbd = { text = "", shift = false, sym = false, show = false, ssid = "" }
local lastPoll = 0
local radioName = ""       -- "pl18ev", "pl18", ...
local tab = "mine"         -- main screen: "mine" (installed apps) or "store"
local listScroll = { mine = 0, store = 0 }
local app = nil            -- open app page
local view = nil           -- running store request on the bridge (README / picture / file list)
local vdl = nil            -- running data transfer of README text / picture
local uninst = nil         -- uninstall dialog
local descCache = {}       -- id -> short description (kept between sessions)
local descDirty = false
local viewCancel           -- (store section)

-- installation
local job = nil            -- { list = {pkg idx...}, pos, phase, ... }

local function T(k) return TXT[lang][k] or k end
local function F(v) return math.floor(v + 0.5) end
local function rect(x, y, w, h, c) lcd.drawFilledRectangle(F(x), F(y), F(w), F(h), c) end
local function text(x, y, s, fl) lcd.drawText(F(x), F(y), s, fl or 0) end

local function toastMsg(s)
  toast = s
  toastUntil = getTime() + 300
end

local function addBtn(x, y, w, h, fn)
  buttons[#buttons + 1] = { x = x, y = y, w = w, h = h, fn = fn }
end

local function button(x, y, w, h, label, fn, style, small)
  local bg, fg = C.btn, C.white
  if style == "primary" then bg, fg = C.accent, C.black
  elseif style == "on" then bg, fg = C.on, C.black
  elseif style == "danger" then bg, fg = C.danger, C.white
  elseif style == "off" then bg, fg = C.btnOff, C.text end
  rect(x, y, w, h, bg)
  local th = small and 7 or 9
  text(x + w / 2, y + h / 2 - th, label, CENTER + (small and SMLSIZE or 0) + fg)
  if fn and style ~= "off" then addBtn(x, y, w, h, fn) end
end

local function cstr(d, from)
  local t = {}
  local i = from
  while d[i] and d[i] ~= 0 do
    t[#t + 1] = string.char(d[i])
    i = i + 1
  end
  return table.concat(t), i + 1
end

local function u32(d, i)
  return (d[i] or 0) + (d[i + 1] or 0) * 256 + (d[i + 2] or 0) * 65536 + (d[i + 3] or 0) * 16777216
end

local function s8(b)
  if b and b > 127 then return b - 256 end
  return b or 0
end

local function put32(t, v)
  for _ = 1, 4 do
    t[#t + 1] = v % 256
    v = math.floor(v / 256)
  end
end

-- "2.10.1" > "2.9" ; non numbers compare as text
local function verCmp(a, b)
  local pa, pb = {}, {}
  for n in string.gmatch(a or "", "%d+") do pa[#pa + 1] = tonumber(n) end
  for n in string.gmatch(b or "", "%d+") do pb[#pb + 1] = tonumber(n) end
  for i = 1, math.max(#pa, #pb) do
    local x, y = pa[i] or 0, pb[i] or 0
    if x ~= y then return x < y and -1 or 1 end
  end
  return 0
end

local function kb(n)
  if n >= 1048576 then return string.format("%.1f MB", n / 1048576) end
  return string.format("%d KB", math.floor(n / 1024 + 0.5))
end

-- width of a text in pixels (lcd.sizeText where available)
local function textW(s, fl)
  if lcd.sizeText then
    local w = lcd.sizeText(s, fl or 0)
    if w then return w end
  end
  local cw = 9
  if fl and bit32.band(fl, SMLSIZE) ~= 0 then cw = 7 elseif fl and bit32.band(fl, MIDSIZE) ~= 0 then cw = 13 end
  return #s * cw
end

-- text cut to a width, with "…" (results are kept: called every frame)
local fitCache = {}
local function fit(s, w, fl)
  if not s or s == "" then return "" end
  local key = s .. "\1" .. w .. "\1" .. (fl or 0)
  local r = fitCache[key]
  if r then return r end
  r = s
  if textW(s, fl) > w then
    local n = #s
    while n > 1 do
      n = n - 1
      -- not in the middle of an UTF-8 character
      while n > 1 and bit32.band(string.byte(s, n + 1) or 0, 0xC0) == 0x80 do n = n - 1 end
      r = string.sub(s, 1, n) .. "…"
      if textW(r, fl) <= w then break end
    end
  end
  fitCache[key] = r
  return r
end

---------------------------------------------------------------------
-- Files on the SD card
---------------------------------------------------------------------
local function exists(p) return fstat(p) ~= nil end

local function parentOf(p) return string.match(p, "^(.*)/[^/]*$") or "" end

local function mkdirs(p)
  local cur = ""
  for part in string.gmatch(p, "[^/]+") do
    cur = cur .. "/" .. part
    if not exists(cur) then mkdir(cur) end
  end
end

local function loadRegistry()
  registry = {}
  local f = io.open(REG_FILE, "r")
  if not f then return end
  local txt = io.read(f, 2048) or ""
  io.close(f)
  for line in string.gmatch(txt, "[^\n]+") do
    local k, v = string.match(line, "^([^=]+)=(.*)$")
    if k then registry[k] = v end
  end
end

local function saveRegistry()
  mkdirs(REG_DIR)
  local f = io.open(REG_FILE, "w")
  if not f then return end
  for k, v in pairs(registry) do io.write(f, k, "=", v, "\n") end
  io.close(f)
end

local function loadDesc()
  local f = io.open(DESC_FILE, "r")
  if not f then return end
  local txt = io.read(f, 4096) or ""
  io.close(f)
  for line in string.gmatch(txt, "[^\n]+") do
    local k, v = string.match(line, "^([^=]+)=(.*)$")
    if k then descCache[k] = v end
  end
end

local function saveDesc()
  mkdirs(REG_DIR)
  local f = io.open(DESC_FILE, "w")
  if not f then return end
  for k, v in pairs(descCache) do io.write(f, k, "=", v, "\n") end
  io.close(f)
  descDirty = false
end

-- files an app put on the SD card: "opt|dst" per line
local function saveFileList(id, list)
  mkdirs(FILES_DIR)
  local f = io.open(FILES_DIR .. "/" .. id .. ".txt", "w")
  if not f then return end
  for i = 1, #list do io.write(f, list[i], "\n") end
  io.close(f)
end

local function loadFileList(id)
  local f = io.open(FILES_DIR .. "/" .. id .. ".txt", "r")
  if not f then return nil end
  local txt = ""
  repeat
    local part = io.read(f, 1024)
    if part and #part > 0 then txt = txt .. part end
  until not part or #part == 0
  io.close(f)
  local list = {}
  for line in string.gmatch(txt, "[^\n]+") do
    local o, d = string.match(line, "^(%d)|(.+)$")
    if d then list[#list + 1] = { opt = tonumber(o), dst = d } end
  end
  return list
end

local function loadLang()
  for _, p in ipairs({ LANG_FILE, CFG_FILE }) do
    local f = io.open(p, "r")
    if f then
      local txt = io.read(f, 256) or ""
      io.close(f)
      local l = string.match(txt, "lang=(%a%a)")
      if l and TXT[l] then lang = l; return end
    end
  end
  if getGeneralSettings then
    local ok, gs = pcall(getGeneralSettings)
    if ok and gs and type(gs.language) == "string" and string.lower(string.sub(gs.language, 1, 2)) ~= "de" then
      lang = "en"
    end
  end
end

local function saveLang()
  local f = io.open(LANG_FILE, "w")
  if f then io.write(f, "lang=" .. lang .. "\n"); io.close(f) end
end

---------------------------------------------------------------------
-- Communication
---------------------------------------------------------------------
local function send(cmd, args)
  local d = { ADDR_MODULE, ADDR_RADIO, cmd }
  if args then for i = 1, #args do d[#d + 1] = args[i] end end
  queue[#queue + 1] = d
end

local function queueHas(cmd)
  for i = 1, #queue do if queue[i][3] == cmd then return true end end
  return false
end

local function sendStr(cmd, field, s)
  -- WCRED: pieces of 48 bytes
  local off = 0
  repeat
    local part = string.sub(s, off + 1, off + 48)
    local a = { field, off }
    for i = 1, #part do a[#a + 1] = string.byte(part, i) end
    send(cmd, a)
    off = off + 48
  until off >= #s
end

local function hasUpdater() return bridge.ok and bridge.info and bit32.band(bridge.features or 0, 2) ~= 0 end
local function hasStore() return hasUpdater() and bit32.band(bridge.features or 0, 8) ~= 0 end

local function hasSum() return bit32.band(bridge.features or 0, 16) ~= 0 end   -- 2.10.4+: data with checksum
local function chunkSize() return hasSum() and 46 or 48 end

-- length of the file data in a 0xE7 frame, nil = damaged (the CRC-8 of CRSF lets 1 of 256
-- broken frames pass; then the block is asked for again)
local function dataLen(d)
  if not hasSum() then return #d - 8 end
  local n = #d - 10
  if n < 1 then return nil end
  local a, b = 1, 0
  for i = 4, 8 + n do
    a = (a + d[i]) % 251
    b = (b + a) % 251
  end
  if a ~= d[9 + n] or b ~= d[10 + n] then return nil end
  return n
end

local function errTxt(e) return T("E" .. tostring(e)) end

local handleData   -- file data (installation)
local viewFrame    -- answers to the store requests 0x6B / 0x6C / 0x6D

refreshSaved = function()
  saved = {}
  for i = 0, 4 do send(0x53, { i }) end
end

local function handleFrame(d)
  if d[1] ~= ADDR_RADIO or d[2] ~= ADDR_MODULE then return end
  bridge.ok = true
  bridge.lastRx = getTime()
  local cmd = d[3]
  if cmd == 0xE7 then
    if d[4] == VIEW_F then
      if vdl then vdl.onData(d) end
    elseif handleData then
      handleData(d)
    end
    return
  end
  cmd = cmd - 0x80
  if cmd == 0x0F then
    bridge.info = true
    bridge.fw = string.format("%d.%d.%d", d[4] or 0, d[5] or 0, d[6] or 0)
    bridge.features = d[13] or 0
  elseif cmd == 0x50 then
    local before = wifi.state
    wifi.state = d[4] or 0
    if wifi.state == 3 and before ~= 3 then refreshSaved() end   -- a new network may be saved now
    wifi.rssi = s8(d[5])
    wifi.saved = d[10] or 0
    wifi.busy = d[11] or 0
    wifi.ssid = cstr(d, 12)
  elseif cmd == 0x52 then
    scanCount = d[5] or 0
    local i = d[6]
    if i and d[7] then
      scanList[i + 1] = { rssi = s8(d[7]), auth = d[8], ssid = cstr(d, 9) }
    end
    wifi.busy = d[4] or 0
  elseif cmd == 0x53 then
    local n, i = d[4] or 0, d[5] or 0
    for k = n + 1, 5 do saved[k] = nil end
    if i < n then saved[i + 1] = cstr(d, 6) end
    wifi.saved = n
  elseif cmd == 0x55 or cmd == 0x56 or cmd == 0x57 or cmd == 0x51 then
    if s8(d[4]) < 0 and cmd ~= 0x51 then toastMsg(string.format(T("failed"), "WLAN")) end
    lastPoll = 0
    if cmd == 0x57 then refreshSaved() end
  elseif cmd == 0x61 then
    check.state, check.err, check.count = d[4] or 0, d[5] or 0, d[6] or 0
  elseif cmd == 0x62 then
    pkgCount = d[4] or 0
    local i = d[5]
    if i and d[6] then
      local id, n1 = cstr(d, 12)
      local ver, n2 = cstr(d, n1)
      local name = cstr(d, n2)
      local p = pkgs[i + 1] or {}
      p.idx, p.flags, p.nfiles, p.size = i, d[6], d[7], u32(d, 8)
      p.id, p.version, p.name = id, ver, name
      pkgs[i + 1] = p
    end
  elseif cmd == 0x63 then
    local i, w = d[4], d[5]
    local p = pkgs[(i or 0) + 1]
    if p then
      if w == 0 then p.detect = cstr(d, 6)
      elseif w == 1 then p.note = cstr(d, 6)
      elseif w == 2 then p.radio = cstr(d, 6)
      elseif w == 3 and hasStore() then
        -- short description in pieces of 48 bytes
        p.dparts = p.dparts or {}
        p.dparts[d[6] or 0] = cstr(d, 7)
        local ds = (p.dparts[0] or "") .. (p.dparts[48] or "")
        if ds ~= "" and descCache[p.id] ~= ds then
          descCache[p.id] = ds
          descDirty = true
        end
      end
    end
  elseif cmd == 0x6B or cmd == 0x6C or cmd == 0x6D then
    if viewFrame then viewFrame(cmd, d) end
  elseif job and job.onFrame then
    job.onFrame(cmd, d)
  end
end

-- receive everything that is queued for Lua (run() then lets the job react and sends
-- in the same run, so a new data request goes out without waiting for the next run)
local function commRx()
  for _ = 1, 40 do
    local cmd, data = crossfireTelemetryPop()
    if cmd == nil then break end
    if cmd == FRAME and data then handleFrame(data) end
  end
  local t = getTime()
  if bridge.ok and t - bridge.lastRx > 300 then
    bridge.ok = false
    bridge.info = false
  end
  if not bridge.info and t - lastPoll > 100 and not queueHas(0x0F) then
    send(0x0F)
    lastPoll = t
  end
  -- WLAN state (also keeps the home WLAN of the bridge on)
  -- not while file data flows: the answer would take the room of a data frame (EdgeTX keeps 256 bytes)
  local streaming = (job and job.phase == "data") or vdl ~= nil
  if bridge.info and hasUpdater() and not streaming and t - lastPoll > (job and 150 or 50) and not queueHas(0x50) and #queue < 4 then
    send(0x50)
    if screen == "main" and check.state == 1 then send(0x61) end
    lastPoll = t
  end
end

local function commTx()
  -- one frame per run
  if #queue > 0 then
    local avail = crossfireTelemetryPush()
    if avail then
      crossfireTelemetryPush(FRAME, table.remove(queue, 1))
    elseif avail == nil then
      queue = {}
    end
  end
end

---------------------------------------------------------------------
-- Packages
---------------------------------------------------------------------
local function installed(p)
  if bit32.band(p.flags or 0, 1) ~= 0 then return bridge.fw end
  if registry[p.id] then return registry[p.id] end
  if p.detect and p.detect ~= "" and exists(p.detect) then return "?" end
  return nil
end

-- 0 up to date, 1 update, 2 not installed, 3 installed, version unknown
local function pkgState(p)
  local v = installed(p)
  if v == nil then return 2 end
  if v == "?" then return 3 end
  if verCmp(v, p.version) < 0 then return 1 end
  return 0
end

local fetchPkgsPending = false
local function startCheck()
  fetchPkgsPending = false
  pkgs = {}
  pkgCount = -1
  check.state = 1
  check.asked = true
  page = 0
  send(0x60)
  send(0x61)
end

local function fetchPkgs()
  for i = 0, check.count - 1 do
    send(0x62, { i })
    send(0x63, { i, 0 })
    send(0x63, { i, 1 })
    send(0x63, { i, 2 })
    if hasStore() then
      send(0x63, { i, 3, 0 })
      send(0x63, { i, 3, 48 })
    end
  end
end

---------------------------------------------------------------------
-- Installation
---------------------------------------------------------------------
local function finishJob(msg)
  job.phase = "done"
  job.msg = msg
  handleData = nil
end

local function nextPackage()
  job.pos = job.pos + 1
  local p = job.list[job.pos]
  if not p then
    finishJob(#job.list > 1 and T("doneAll") or string.format(T("done"), job.lastName or ""))
    return
  end
  job.pkg = p
  job.written = {}
  job.phase = "prep"
  job.prepState = 1
  job.file = 0
  job.lastAsk = 0
  send(0x64, { p.idx })
end

local function closeFile()
  if job.fh then io.close(job.fh) job.fh = nil end
end

local function startFile()
  job.fileInfo = nil
  job.phase = "fileinfo"
  job.lastAsk = 0
  send(0x66, { job.file })
end

-- all files of the package are on the SD card
local function pkgDone()
  local p = job.pkg
  registry[p.id] = p.version
  saveRegistry()
  -- what was written, for uninstalling (files of an older version stay in the list)
  local old = loadFileList(p.id) or {}
  local seen, list = {}, {}
  for _, e in ipairs(job.written) do
    if not seen[e] then seen[e] = true; list[#list + 1] = e end
  end
  for _, e in ipairs(old) do
    local line = e.opt .. "|" .. e.dst
    if not seen[line] then seen[line] = true; list[#list + 1] = line end
  end
  saveFileList(p.id, list)
  if p.id == "updatecenter" then job.selfUpdated = true end
  job.lastName = p.name
  nextPackage()
end

local function fileDone()
  closeFile()
  local fi = job.fileInfo
  local tmp = fi.dst .. ".mcu"
  -- the old file is only replaced when the new one is complete, and kept until the new one is in place
  local st = fstat(tmp)
  if not st or st.size ~= fi.size then
    del(tmp)
    finishJob(string.format(T("writeErr"), fi.dst))
    return
  end
  local bak = fi.dst .. ".bak"
  if exists(fi.dst) then
    if exists(bak) then del(bak) end
    rename(fi.dst, bak)
  end
  rename(tmp, fi.dst)
  if not exists(fi.dst) then
    if exists(bak) then rename(bak, fi.dst) end
    finishJob(string.format(T("writeErr"), fi.dst))
    return
  end
  if exists(bak) then del(bak) end
  -- compiled copy of the old version: EdgeTX would keep using it if the clock of the radio is behind
  local luac = string.match(fi.dst, "^(.*%.lua)$")
  if luac and exists(luac .. "c") then del(luac .. "c") end
  job.written[#job.written + 1] = (fi.opt or 0) .. "|" .. fi.dst
  job.file = job.file + 1
  if job.file >= job.nfiles then
    pkgDone()
  else
    startFile()
  end
end

local function requestData()
  local a = { job.file }
  put32(a, job.off)
  -- block size: one less after lost frames, back up while all arrive
  job.chunks = job.chunks or CHUNKS_MAX
  if job.gap or (job.reqEnd and job.off < job.reqEnd) then
    job.chunks = math.max(CHUNKS_MIN, job.chunks - 1)
    job.lost = (job.lost or 0) + 1
  elseif job.reqEnd then
    job.okRuns = (job.okRuns or 0) + 1
    if job.okRuns >= 20 then job.chunks = math.min(CHUNKS_MAX, job.chunks + 1); job.okRuns = 0 end
  end
  job.gap = false
  a[#a + 1] = job.chunks
  a[#a + 1] = hasSum() and 1 or 0
  -- before everything else: data requests are the bottleneck
  table.insert(queue, 1, { ADDR_MODULE, ADDR_RADIO, 0x67, unpack(a) })
  job.reqAt = getTime()
  job.reqEnd = job.off + job.chunks * chunkSize()
end

handleData = nil
local function onData(d)
  if not job or job.phase ~= "data" or d[4] ~= job.file then return end
  local n = dataLen(d)
  if not n then job.gap = true return end
  local off = u32(d, 5)
  if off ~= job.off then
    if off > job.off then job.gap = true end -- a frame got lost: ask again from job.off
    return
  end
  if n <= 0 then return end
  io.write(job.fh, string.char(unpack(d, 9, 8 + n)))
  job.off = job.off + n
  job.bytes = job.bytes + n
  if job.off >= job.fileInfo.size then fileDone() end
end

local function jobFrame(cmd, d)
  if not job then return end
  if cmd == 0x64 then
    if s8(d[4]) < 0 then
      -- bridge still busy (a picture of the store page): ask again for a few seconds
      job.busyTries = (job.busyTries or 0) + 1
      if job.busyTries > 15 then finishJob(errTxt(7)) else job.retryPrep = getTime() + 50 end
    end
  elseif cmd == 0x65 then
    job.prepState, job.prepErr = d[4] or 0, d[5] or 0
    job.dlFile, job.dlNfiles = d[6] or 0, d[7] or 0
    job.dlDone, job.dlTotal = u32(d, 8), u32(d, 12)
    if job.phase == "prep" then
      if job.prepState == 2 then
        job.nfiles = job.dlNfiles
        job.file = 0
        job.t0 = getTime()
        job.bytes = 0
        handleData = onData
        startFile()
      elseif job.prepState == 4 then
        job.phase = "bridgeq"
      elseif job.prepState == 3 then
        local msg = job.pkg.name .. ": " .. errTxt(job.prepErr)
        -- bridge 2.9.1+: why (HTTP status, 0 = no connection, -1 = broke off), which file, free RAM
        if d[19] and (job.prepErr == 2 or job.prepErr == 8) then
          local st = d[16] + d[17] * 256
          if st >= 32768 then st = st - 65536 end
          local why = (st > 0) and ("HTTP " .. st) or ((st == 0) and T("noConn") or T("brokeOff"))
          msg = msg .. string.format(" (%s, %s %d/%d, %d KB)", why, T("file"), (d[6] or 0) + 1,
            math.max(d[7] or 0, (d[6] or 0) + 1), d[18] + d[19] * 256)
        end
        finishJob(msg)
      end
    end
  elseif cmd == 0x66 then
    if job.phase ~= "fileinfo" or d[4] ~= job.file or not d[8] then return end
    local dst = cstr(d, 10)
    job.fileInfo = { size = u32(d, 5), opt = d[9], dst = dst }
    -- opt 1: only when the folder exists (e.g. a second LightPad copy)
    -- opt 2: only when the file is missing (settings of the user are kept)
    if (job.fileInfo.opt == 1 and not exists(parentOf(dst))) or (job.fileInfo.opt == 2 and exists(dst)) then
      job.skipped = (job.skipped or 0) + 1
      job.file = job.file + 1
      if job.file >= job.nfiles then
        pkgDone()
      else
        startFile()
      end
      return
    end
    mkdirs(parentOf(dst))
    job.fh = io.open(dst .. ".mcu", "w")
    if not job.fh then
      finishJob(string.format(T("writeErr"), dst))
      return
    end
    job.off = 0
    job.phase = "data"
    requestData()
  elseif cmd == 0x6A then
    if s8(d[4]) >= 0 then
      job.phase = "restart"
      job.restartAt = getTime()
      registry[job.pkg.id] = job.pkg.version
      saveRegistry()
    else
      finishJob(errTxt(7))
    end
  end
end

local function startJob(list)
  if #list == 0 then return end
  viewCancel()               -- a picture of the store page must not block the download
  job = { list = list, pos = 0, bytes = 0, onFrame = jobFrame, back = (screen == "app") and "app" or "main" }
  screen = "work"
  nextPackage()
end

local function cancelJob()
  local back = job and job.back or "main"
  if job then
    closeFile()
    if job.fileInfo then del(job.fileInfo.dst .. ".mcu") end
    send(0x69)
    handleData = nil
  end
  job = nil
  screen = (back == "app" and app) and "app" or "main"
end

local function jobTick()
  if not job then return end
  local t = getTime()
  if job.phase == "prep" and job.retryPrep and t >= job.retryPrep then
    job.retryPrep = nil
    send(0x64, { job.pkg.idx })
  elseif job.phase == "prep" and not job.retryPrep and t - job.lastAsk > 40 and not queueHas(0x65) then
    send(0x65)
    job.lastAsk = t
  elseif job.phase == "fileinfo" and t - job.lastAsk > 60 and not queueHas(0x66) then
    send(0x66, { job.file })
    job.lastAsk = t
  elseif job.phase == "data" then
    -- next block as soon as this one is in, again after 0.25 s if frames got lost
    if (job.off >= job.reqEnd or job.gap or t - job.reqAt > DATA_RETRY) and not queueHas(0x67) then
      requestData()
    end
  end
end

---------------------------------------------------------------------
-- UI parts
---------------------------------------------------------------------
local function closeButton()
  local bw = 48
  local x = W - bw
  rect(x, 0, bw, 38, C.danger)
  local cx, cy, s = x + bw / 2, 19, 8
  for o = -1, 1 do
    lcd.drawLine(F(cx - s + o), F(cy - s), F(cx + s + o), F(cy + s), SOLID, C.white)
    lcd.drawLine(F(cx - s + o), F(cy + s), F(cx + s + o), F(cy - s), SOLID, C.white)
  end
  addBtn(x, 0, bw, 38, function()
    if job then cancelJob() end
    exitReq = true
  end)
end

local function titleBar(title, backFn, sub)
  rect(0, 0, W, 38, C.bar)
  local tx = 12
  if backFn then
    button(0, 0, 44, 38, "<", backFn)
    tx = 54
  end
  if sub then
    text(tx, 2, title, C.white)
    text(tx, 21, sub, SMLSIZE + C.text)
  else
    text(tx, 9, title, C.white)
  end
  closeButton()
end

local function drawToast(y)
  if toast and getTime() < toastUntil then
    rect(W / 2 - 200, y, 400, 26, C.toast)
    text(W / 2, y + 5, toast, CENTER + C.black)
  end
end

local function bottomBar()
  local by = H - 54
  rect(0, by, W, 54, C.bar)
  return by
end

local function rssiBars(x, y, rssi)
  local q = 0
  if rssi ~= 0 then
    if rssi > -60 then q = 4 elseif rssi > -70 then q = 3 elseif rssi > -80 then q = 2 else q = 1 end
  end
  for i = 1, 4 do
    local bh = 3 + i * 3
    rect(x + (i - 1) * 5, y + 15 - bh, 3, bh, i <= q and C.white or C.btn)
  end
end

local function pager(total, y)
  local pages = math.max(1, math.ceil(total / PER_PAGE))
  if page >= pages then page = pages - 1 end
  if pages <= 1 then return end
  button(W / 2 - 110, y, 60, 26, "<", function() page = (page - 1) % pages end, nil, true)
  text(W / 2, y + 6, (page + 1) .. " / " .. pages, CENTER + SMLSIZE + C.text)
  button(W / 2 + 50, y, 60, 26, ">", function() page = (page + 1) % pages end, nil, true)
end

local function wifiText()
  local s = wifi.state
  if s == 3 then return string.format(T("connected"), wifi.ssid), C.ok end
  if s == 2 then return string.format(T("connecting"), wifi.ssid), C.accent end
  if s == 5 then return string.format(T("wrongPw"), wifi.ssid), C.danger end
  if s == 6 then return string.format(T("notFound"), wifi.ssid ~= "" and wifi.ssid or "WLAN"), C.danger end
  if s == 4 then return string.format(T("failed"), wifi.ssid), C.danger end
  if s == 7 then return T("scanning"), C.accent end
  if s == 0 then return T("wlanOff"), C.text end
  return T("noWlan"), C.text
end

local function openWifi()
  screen = "wifi"
  page = 0
  refreshSaved()
end

local function scrollBar(y0, h, contentH, scroll)
  if contentH <= h then return end
  local bh = math.max(20, h * h / contentH)
  local by = y0 + (h - bh) * scroll / (contentH - h)
  rect(W - 5, y0, 3, h, C.bar)
  rect(W - 5, by, 3, bh, C.text)
end

---------------------------------------------------------------------
-- Store: requests to the bridge (README, pictures, file list)
---------------------------------------------------------------------
-- data of README / picture: blocks of 4 frames like the file data (see CHUNKS_MAX)
local function vdlRequest()
  local a = { VIEW_F }
  put32(a, vdl.off)
  if vdl.gap or (vdl.reqEnd and vdl.off < vdl.reqEnd) then
    vdl.chunks = math.max(CHUNKS_MIN, vdl.chunks - 1)
  elseif vdl.reqEnd then
    vdl.okRuns = vdl.okRuns + 1
    if vdl.okRuns >= 20 then vdl.chunks = math.min(CHUNKS_MAX, vdl.chunks + 1); vdl.okRuns = 0 end
  end
  vdl.gap = false
  a[#a + 1] = vdl.chunks
  a[#a + 1] = hasSum() and 1 or 0
  table.insert(queue, 1, { ADDR_MODULE, ADDR_RADIO, 0x67, unpack(a) })
  vdl.reqAt = getTime()
  vdl.reqEnd = vdl.off + vdl.chunks * chunkSize()
end

local function vdlStart(size, sink, done)
  vdl = { size = size, off = 0, chunks = CHUNKS_MAX, okRuns = 0, sink = sink, done = done }
  vdl.onData = function(d)
    local n = dataLen(d)
    if not n then vdl.gap = true return end
    local off = u32(d, 5)
    if off ~= vdl.off then
      if off > vdl.off then vdl.gap = true end
      return
    end
    if n <= 0 then return end
    vdl.sink(string.char(unpack(d, 9, 8 + n)))
    vdl.off = vdl.off + n
    if vdl.off >= vdl.size then
      local f = vdl.done
      vdl = nil
      f(true)
    end
  end
  if size <= 0 then
    vdl = nil
    done(true)
    return
  end
  vdlRequest()
end

local function vdlTick()
  if vdl and (vdl.off >= vdl.reqEnd or vdl.gap or getTime() - vdl.reqAt > DATA_RETRY) and not queueHas(0x67) then
    vdlRequest()
  end
end

-- one request at a time: what 0 README, 1 picture (path), 2 file list
-- onReady(size, files) when the bridge has it, onError(text)
local function viewStart(p, what, path, onReady, onError)
  local a = { p.idx, what, lang == "de" and 1 or 0 }
  if path then for i = 1, #path do a[#a + 1] = string.byte(path, i) end end
  view = { a = a, stage = "start", at = 0, onReady = onReady, onError = onError, tries = 0 }
end

viewCancel = function()
  if view or vdl then send(0x69) end
  view = nil
  vdl = nil
end

viewFrame = function(cmd, d)
  if not view then return end
  if cmd == 0x6B then
    if s8(d[4]) < 0 then
      -- bridge busy (still searching): ask again in a moment
      view.stage = "start"
      view.at = getTime() + 100
    else
      view.stage = "wait"
      view.at = getTime() + 20
    end
  elseif cmd == 0x6C and view.stage == "wait" then
    local st = d[4] or 0
    if st == 2 then
      local v = view
      view = nil
      v.onReady(u32(d, 6), d[10] or 0)
    elseif st == 3 then
      local http = (d[11] or 0) + (d[12] or 0) * 256
      if http >= 32768 then http = http - 65536 end
      local why = errTxt(d[5] or 0)
      if (d[5] or 0) == 2 then why = (http > 0) and ("HTTP " .. http) or T("noConn") end
      local v = view
      view = nil
      v.onError(why)
    end
  elseif cmd == 0x6D and view.onFile then
    view.onFile(d)
  end
end

local function viewTick()
  if not view then return end
  local t = getTime()
  if view.stage == "start" and t >= view.at and not queueHas(0x6B) then
    send(0x6B, view.a)
    view.stage = "sent"
    view.at = t + 150
  elseif view.stage == "sent" and t >= view.at then
    view.tries = view.tries + 1     -- no answer: again, give up after ~15 s
    if view.tries >= 10 then
      local v = view
      view = nil
      v.onError(T("noAnswer"))
    else
      view.stage = "start"
    end
  elseif view.stage == "wait" and t >= view.at and not queueHas(0x6C) then
    send(0x6C)
    view.at = t + 30
  elseif view.stage == "files" and t >= view.at and uninst and not queueHas(0x6D) then
    -- file list entries that did not come: ask again
    for f = 0, (uninst.need or 0) - 1 do
      if not uninst.list[f + 1] then send(0x6D, { f }) end
    end
    view.at = t + 100
  end
end

---------------------------------------------------------------------
-- App page: README as text with pictures
---------------------------------------------------------------------
local CW         -- width of the text column
local VIEW_Y = 40     -- below the title bar; the head of the page scrolls with the README
local FONT = {}  -- kind -> { flags, line height, indent, color key }

local function setupFonts()
  CW = W - 30
  FONT["1"] = { MIDSIZE, 34, 0, "white" }
  FONT["2"] = { 0, 26, 0, "accent" }
  FONT["3"] = { 0, 24, 0, "white" }
  FONT.p    = { SMLSIZE, 18, 0, "read" }
  FONT.l    = { SMLSIZE, 18, 14, "read" }
  FONT.n    = { SMLSIZE, 18, 6, "read" }
  FONT.q    = { SMLSIZE, 18, 14, "text" }
  FONT.c    = { SMLSIZE, 17, 8, "on" }
  FONT.t    = { SMLSIZE, 18, 0, "text" }
end

local function addItem(it)
  local a = app
  it.y = a.contentH
  a.items[#a.items + 1] = it
  a.contentH = a.contentH + it.h
end

-- word wrap; long words are cut
local function wrapInto(kind, s)
  local f = FONT[kind] or FONT.p
  local fl, lh, ind = f[1], f[2], f[3]
  local maxw = CW - ind
  local first = true
  local line = ""
  local function out(txt)
    local x = ind
    if kind == "l" then txt = (first and "• " or "   ") .. txt end
    addItem({ k = kind, s = txt, h = lh, x = x, fl = fl, col = f[4] })
    first = false
  end
  for word in string.gmatch(s, "%S+") do
    local try = (line == "") and word or (line .. " " .. word)
    if textW(try, fl) <= maxw then
      line = try
    else
      if line ~= "" then out(line) end
      line = word
      while textW(line, fl) > maxw and #line > 1 do
        local n = #line
        while n > 1 and textW(string.sub(line, 1, n), fl) > maxw do n = n - 4 end
        if n < 1 then n = 1 end
        out(string.sub(line, 1, n))
        line = string.sub(line, n + 1)
      end
    end
  end
  if line ~= "" then out(line) end
end

local function flushPara()
  local a = app
  if a.para then
    wrapInto(a.paraKind, a.para)
    a.para = nil
  end
end

-- lines of the converted README (kind byte + text), a few per run (EdgeTX limits the run time)
local function layoutTick()
  local a = app
  if not a or (a.phase ~= "layout" and a.phase ~= "readme") or not a.src then return end
  for _ = 1, 25 do
    local s, e = string.find(a.src, "\n", a.pos, true)
    if not s and #a.parts > 0 then
      -- next received pieces (joined only when needed: no long string copies per frame)
      a.src = string.sub(a.src, a.pos) .. table.concat(a.parts)
      a.parts = {}
      a.pos = 1
      s, e = string.find(a.src, "\n", 1, true)
    end
    if not s then
      if a.phase == "layout" then
        flushPara()
        a.phase = "ready"
        a.src = nil
      end
      return
    end
    local line = string.sub(a.src, a.pos, s - 1)
    a.pos = e + 1
    local k, txt = string.sub(line, 1, 1), string.sub(line, 2)
    if k == "p" and a.para then
      -- next line of the same paragraph or list item
      a.para = a.para .. " " .. txt
    elseif k == "p" or k == "l" or k == "n" or k == "q" then
      flushPara()
      a.para = txt
      a.paraKind = k
    else
      flushPara()
      if k == "b" then
        addItem({ k = "b", h = 8 })
      elseif k == "r" then
        addItem({ k = "r", h = 14 })
      elseif k == "i" then
        a.nimg = a.nimg + 1
        addItem({ k = "i", path = txt, h = 120, n = a.nimg })
      elseif k == "c" then
        local f = FONT.c
        addItem({ k = "c", s = fit(txt, CW - f[3], f[1]), h = f[2], x = f[3], fl = f[1], col = f[4] })
      elseif FONT[k] then
        if k == "1" or k == "2" or k == "3" then addItem({ k = "b", h = 6 }) end
        wrapInto(k, txt)
      end
    end
  end
end

local function imgFile(it)
  local ext = string.match(string.lower(it.path), "%.(%a+)$") or "png"
  if ext == "jpeg" then ext = "jpg" end
  return CACHE_DIR .. "/" .. it.n .. "." .. ext
end

-- a picture changes its height: everything below moves
local function setItemH(it, h)
  local a = app
  local d = h - it.h
  if d == 0 then return end
  it.h = h
  local after = false
  for i = 1, #a.items do
    local x = a.items[i]
    if after then x.y = x.y + d end
    if x == it then after = true end
  end
  a.contentH = a.contentH + d
  -- picture above the visible part: keep the view where it is
  if it.y + (a.headH or 0) < a.scroll then a.scroll = a.scroll + d end
end

-- width and height from the file head (PNG, JPEG, BMP); nil = unknown format
local function imgDims(path)
  local fh = io.open(path, "r")
  if not fh then return nil end
  local d = io.read(fh, 16384) or ""
  io.close(fh)
  local b = function(i) return string.byte(d, i) or 0 end
  if string.sub(d, 2, 4) == "PNG" then
    return b(17) * 16777216 + b(18) * 65536 + b(19) * 256 + b(20),
           b(21) * 16777216 + b(22) * 65536 + b(23) * 256 + b(24)
  elseif b(1) == 0x42 and b(2) == 0x4D then
    local h = b(23) + b(24) * 256 + b(25) * 65536
    if b(26) >= 128 then h = 16777216 - h end    -- negative height = top-down BMP
    return b(19) + b(20) * 256 + b(21) * 65536, h
  elseif b(1) == 0xFF and b(2) == 0xD8 then
    local i = 3
    while i + 8 <= #d do
      if b(i) ~= 0xFF then return nil end
      local m = b(i + 1)
      if m >= 0xC0 and m <= 0xCF and m ~= 0xC4 and m ~= 0xC8 and m ~= 0xCC then
        return b(i + 7) * 256 + b(i + 8), b(i + 5) * 256 + b(i + 6)
      end
      i = i + 2 + b(i + 2) * 256 + b(i + 3)
    end
  end
  return nil
end

-- EdgeTX decodes a picture to 4 bytes per pixel first (plus the PNG data): bigger
-- pictures do not fit into the memory of the radio
local IMG_PIXELS_MAX = 480 * 480

-- Decoded pictures stay in memory until the app page closes. EdgeTX allows Lua 2 MB
-- for bitmaps; above BMP_BUDGET the picture farthest away is freed (its file stays in
-- the cache on the SD card and is opened again when it comes back into view).
local BMP_BUDGET = 1500000
local bmpUsed = 0

local function freeBmp(it)
  if it.bmp then
    it.bmp = nil
    bmpUsed = math.max(0, bmpUsed - (it.mem or 0))
    it.mem = 0
  end
end

-- free pictures (farthest from y first) until "need" bytes fit; keep the visible ones
local function makeRoom(need, y, keep)
  local a = app
  while bmpUsed + need > BMP_BUDGET do
    local far, fd
    for i = 1, #a.items do
      local x = a.items[i]
      if x.bmp and x ~= keep then
        local d = math.abs(x.y - y)
        if not fd or d > fd then far, fd = x, d end
      end
    end
    if not far then return end
    freeBmp(far)
  end
  collectgarbage()
end

-- open the cached picture and scale it to the column width
local function showImg(it)
  if not Bitmap then it.failed = true return end
  local iw, ih = imgDims(imgFile(it))
  if not iw then it.failed = true it.why = T("imgBad") return end
  if iw * ih > IMG_PIXELS_MAX then
    it.failed = true
    it.why = string.format(T("imgBig"), iw, ih)
    return
  end
  makeRoom(iw * ih * 2, it.y, it)
  local bmp = Bitmap.open(imgFile(it))
  local w, h = 0, 0
  if bmp then w, h = Bitmap.getSize(bmp) end
  if not w or w == 0 then
    -- not enough memory? free all others and try once more
    bmp = nil
    makeRoom(BMP_BUDGET, it.y, it)
    bmp = Bitmap.open(imgFile(it))
    if bmp then w, h = Bitmap.getSize(bmp) end
  end
  if not w or w == 0 then
    it.failed = true
    it.why = T("imgBad") .. " (" .. iw .. "×" .. ih .. ")"
    return
  end
  if w > CW then
    local nh = math.floor(h * CW / w)
    local small = Bitmap.resize(bmp, CW, nh)
    bmp = nil
    collectgarbage()
    if not small then it.failed = true return end
    it.bmp, it.bw, it.bh = small, CW, nh
  else
    it.bmp, it.bw, it.bh = bmp, w, h
  end
  it.mem = it.bw * it.bh * 2
  bmpUsed = bmpUsed + it.mem
  setItemH(it, it.bh + 8)
end

local function loadImg(it)
  mkdirs(CACHE_DIR)
  local fh = io.open(imgFile(it) .. ".mcu", "w")
  if not fh then it.failed = true it.why = "SD" return end
  it.loading = true
  it.since, it.got = getTime(), -1
  local function fail(why)
    if fh then io.close(fh) fh = nil end
    del(imgFile(it) .. ".mcu")
    it.loading = false
    it.failed = true
    it.why = why
  end
  it.fail = fail
  viewStart(app.p, 1, it.path, function(size)
    it.size = size
    it.since = getTime()
    vdlStart(size, function(chunk) io.write(fh, chunk) end, function()
      io.close(fh)
      fh = nil
      if exists(imgFile(it)) then del(imgFile(it)) end
      rename(imgFile(it) .. ".mcu", imgFile(it))
      it.loading = false
      it.fail = nil
      it.cached = true
    end)
  end, fail)
end

-- Pictures: all are downloaded into the cache one after another (nearest first) as soon
-- as the text is complete; the ones in view are opened from the cache.
local function imgTick()
  local a = app
  if not a or not a.items then return end
  local viewH = H - VIEW_Y
  local off = a.scroll - (a.headH or 0)       -- README position at the top of the screen
  local top, bot = off - 60, off + viewH + 120
  local busy = view or vdl or a.phase ~= "ready"      -- downloads after the whole text
  local opened = false
  local nextIt, nextD
  local t = getTime()
  for i = 1, #a.items do
    local it = a.items[i]
    if it.k == "i" then
      local near = it.y + it.h >= top and it.y <= bot
      if it.loading then
        -- watchdog: no progress for 20 s (or 45 s while the bridge loads from GitHub)
        local got = vdl and vdl.off or -1
        if got ~= it.got then it.got, it.since = got, t end
        if t - it.since > (vdl and 2000 or 4500) then
          viewCancel()
          if it.fail then it.fail(T("imgTime")) end
          busy = false
        end
      elseif it.cached and not it.bmp and not it.failed then
        if near and not opened then
          showImg(it)              -- also while another picture is downloading
          opened = true
        end
      elseif not it.cached and not it.failed then
        if #it.path > 54 then
          it.failed = true         -- path too long for one request
        else
          local d = near and -1 or math.abs(it.y - off)
          if not nextD or d < nextD then nextIt, nextD = it, d end
        end
      end
    end
  end
  if nextIt and not busy then loadImg(nextIt) end
end

-- tap on a picture that failed: try again
local function retryImg(it)
  it.failed = false
  it.why = nil
  freeBmp(it)
end

local function closeApp()
  viewCancel()
  if app and app.items then
    for i = 1, #app.items do
      local it = app.items[i]
      freeBmp(it)
      if it.k == "i" and it.n then
        del(imgFile(it))
        del(imgFile(it) .. ".mcu")
      end
    end
  end
  app = nil
  bmpUsed = 0
  collectgarbage()
  screen = "main"
end

local openApp = function(p)
  app = { p = p, items = {}, contentH = 0, scroll = 0, nimg = 0, pos = 1 }
  screen = "app"
  if not hasStore() then
    app.phase = "nostore"
    return
  end
  app.phase = "readme"
  app.parts, app.src = {}, ""
  local a = app
  viewStart(p, 0, nil, function(size)
    a.size = size
    -- the lines are laid out while the rest still comes (layoutTick)
    vdlStart(size, function(chunk) a.parts[#a.parts + 1] = chunk end, function()
      a.phase = "layout"
    end)
  end, function(why)
    app.phase = "error"
    app.why = why
  end)
end

---------------------------------------------------------------------
-- Uninstall
---------------------------------------------------------------------
local PROTECTED = { ["/SCRIPTS"] = 1, ["/SCRIPTS/TOOLS"] = 1, ["/SCRIPTS/MIXES"] = 1, ["/SCRIPTS/FUNCTIONS"] = 1,
  ["/SCRIPTS/TELEMETRY"] = 1, ["/SCRIPTS/RGBLED"] = 1, ["/WIDGETS"] = 1, ["/IMAGES"] = 1, ["/MODELS"] = 1,
  ["/FIRMWARE"] = 1, ["/SOUNDS"] = 1, ["/THEMES"] = 1, ["/RADIO"] = 1, ["/LOGS"] = 1, ["/SCREENSHOTS"] = 1 }

local function canUninstall(p)
  return bit32.band(p.flags or 0, 1) == 0 and p.id ~= "updatecenter"
end

local function doUninstall()
  local u = uninst
  local dirs, seen = {}, {}
  for _, e in ipairs(u.list) do
    if e.opt ~= 2 then                -- opt 2: settings of the user stay
      if exists(e.dst) then del(e.dst) end
      local d = parentOf(e.dst)
      while d ~= "" and not PROTECTED[d] and not seen[d] do
        seen[d] = true
        dirs[#dirs + 1] = d
        d = parentOf(d)
      end
    end
  end
  -- empty folders of the app, deepest first (a folder that is not empty stays)
  table.sort(dirs, function(x, y) return #x > #y end)
  for _, d in ipairs(dirs) do pcall(del, d) end
  registry[u.p.id] = nil
  saveRegistry()
  del(FILES_DIR .. "/" .. u.p.id .. ".txt")
  u.phase = "done"
end

local startUninstall = function(p)
  if not canUninstall(p) then
    toastMsg(T("noUninst"))
    return
  end
  uninst = { p = p, back = screen, phase = "files" }
  screen = "uninst"
  local list = loadFileList(p.id)
  if list then
    uninst.list = list
    uninst.phase = "ask"
    return
  end
  if not hasStore() then
    -- older bridge: the files the app is known for (detect file)
    uninst.list = (p.detect and p.detect ~= "") and { { opt = 0, dst = p.detect } } or {}
    uninst.phase = "ask"
    return
  end
  -- installed by an older Update Center: the bridge reads the file list from update.json
  viewStart(p, 2, nil, function(_, n)
    uninst.list = {}
    uninst.need = n
    if n == 0 then uninst.phase = "ask" return end
    view = { stage = "files", at = getTime() + 100, onReady = function() end, onError = function() end }
    view.onFile = function(d)
      local cnt, f = d[4] or 0, d[5] or 0
      if d[6] and not uninst.list[f + 1] then
        uninst.list[f + 1] = { opt = d[6], dst = cstr(d, 7) }
        uninst.got = (uninst.got or 0) + 1
      end
      if (uninst.got or 0) >= cnt then
        view = nil
        uninst.phase = "ask"
      end
    end
    for f = 0, n - 1 do send(0x6D, { f }) end
  end, function(why)
    uninst.phase = "error"
    uninst.why = why
  end)
end

---------------------------------------------------------------------
-- Screens
---------------------------------------------------------------------
local function drawNoBridge()
  if not bridge.ok or not bridge.info then
    text(W / 2, 110, T("noBridge1"), CENTER + C.white)
    text(W / 2, 136, T("noBridge2"), CENTER + SMLSIZE + C.text)
  else
    text(W / 2, 110, T("oldBridge"), CENTER + C.white)
    text(W / 2, 136, T("oldBridge2"), CENTER + SMLSIZE + C.text)
    text(W / 2, 160, "Bridge " .. (bridge.fw or "?"), CENTER + SMLSIZE + C.text)
  end
end

local TOP, HEAD, ROW_H = 38, 44, 56   -- list area below the title bar; the tabs scroll with the list

-- my apps: installed (or found on the SD card); library: all apps
local function appLists()
  local mine, store = {}, {}
  for i = 1, check.count do
    local p = pkgs[i]
    -- packages for another radio (e.g. firmware for the PL18 on a PL18EV) are hidden
    if p and p.id and p.radio and (p.radio == "" or p.radio == radioName) then
      store[#store + 1] = p
      if pkgState(p) ~= 2 then mine[#mine + 1] = p end
    end
  end
  return mine, store
end

local function listMax(list, by)
  return math.max(0, HEAD + #list * ROW_H + 4 - (by - TOP))
end

-- rows of the list; y0 = top of the first row on the screen
local function drawList(list, by, y0)
  for k = 1, #list do
    local p = list[k]
    local y = y0 + (k - 1) * ROW_H
    if y > by then break end
    if y + ROW_H > TOP - ROW_H then
      local pp = p
      local vis = y >= TOP - 10 and y + ROW_H - 4 <= by + 10
      rect(6, y, W - 12, ROW_H - 4, C.bar)
      -- the visible part of the row opens the app page (also a row half under the bottom bar)
      local ty0, ty1 = math.max(y, TOP), math.min(y + ROW_H - 4, by)
      if ty1 - ty0 > 10 then addBtn(6, ty0, W - 12, ty1 - ty0, function() openApp(pp) end) end
      local st = pkgState(p)
      local right = 14
      if tab == "mine" then
        -- buttons: [Update] [Open] [Remove]
        local bx = W - 12
        if canUninstall(p) then
          bx = bx - 86
          if vis then button(bx, y + 11, 80, 30, T("remove"), function() startUninstall(pp) end, "danger", true)
          else rect(bx, y + 11, 80, 30, C.danger) end
        end
        bx = bx - 86
        if vis then button(bx, y + 11, 80, 30, T("toApp"), function() openApp(pp) end, nil, true)
        else rect(bx, y + 11, 80, 30, C.btn) end
        if st == 1 or st == 3 then
          bx = bx - 86
          if vis then button(bx, y + 11, 80, 30, T("upd"), function() startJob({ pp }) end, "primary", true)
          else rect(bx, y + 11, 80, 30, C.accent) end
        end
        right = W - bx + 8
        local iv = installed(p)
        local info
        if st == 3 then info = T("unknown") .. "  →  " .. p.version
        elseif st == 1 then info = iv .. "  →  " .. p.version
        else info = p.version .. "  ·  " .. T("current") end
        text(14, y + 6, fit(p.name, W - right - 14, 0), C.white)
        text(14, y + 28, fit(info, W - right - 14, SMLSIZE), SMLSIZE + (st == 1 and C.accent or C.text))
      else
        -- library: install / update, or "installed"
        local bx = W - 12 - 104
        local lbl, sty, fn = T("isInst"), "off", nil
        if st == 2 then lbl, sty = T("inst"), "on"
        elseif st == 1 or st == 3 then lbl, sty = T("upd"), "primary" end
        if sty ~= "off" then fn = function() startJob({ pp }) end end
        if vis then button(bx, y + 11, 98, 30, lbl, fn, sty, true)
        else rect(bx, y + 11, 98, 30, C.btn) end
        right = W - bx + 8
        text(14, y + 4, fit(p.name, W - right - 14, 0), C.white)
        local ds = descCache[p.id]
        if not ds or ds == "" then ds = p.version .. "  ·  " .. kb(p.size or 0) end
        text(14, y + 28, fit(ds, W - right - 14, SMLSIZE), SMLSIZE + C.text)
      end
    end
  end
end

-- WLAN symbol in the title bar: signal bars, colour line = state; opens the WLAN page
local function wifiButton(x)
  local _, wc = wifiText()
  rect(x, 4, 60, 30, C.btn)
  rect(x, 30, 60, 4, wc)
  if wifi.state == 3 then rssiBars(x + 20, 8, wifi.rssi)
  else text(x + 30, 8, T("wlan"), CENTER + SMLSIZE + C.white) end
  addBtn(x, 0, 60, 38, openWifi)
end

local function drawMain()
  local by = H - 54
  local mine, store = {}, {}
  local ready = hasUpdater() and wifi.state == 3 and check.state == 2
  local todo, nUpd = {}, 0
  if ready then
    if pkgCount < 0 and not fetchPkgsPending then
      fetchPkgs()
      fetchPkgsPending = true
    end
    mine, store = appLists()
    local bridgeP
    for i = 1, #mine do
      local st = pkgState(mine[i])
      if st == 1 or st == 3 then
        nUpd = nUpd + 1
        if bit32.band(mine[i].flags, 1) ~= 0 then bridgeP = mine[i] else todo[#todo + 1] = mine[i] end
      end
    end
    if bridgeP then todo[#todo + 1] = bridgeP end   -- bridge firmware last (it restarts)
    -- tabs and list scroll together; the title bar and the bottom bar are drawn over them
    local list = (tab == "mine") and mine or store
    local mx = listMax(list, by)
    local sc = math.max(0, math.min(listScroll[tab], mx))
    listScroll[tab] = sc
    local ty = TOP + 6 - sc
    if ty + 32 > TOP then
      local tw = (W - 18) / 2
      local tap = ty >= TOP - 12      -- mostly under the title bar: not tappable
      button(6, ty, tw, 32, T("myApps") .. " (" .. #mine .. ")" .. (nUpd > 0 and ("  ·  " .. nUpd .. " " .. T("upd")) or ""),
             tap and function() tab = "mine" end or nil, tab == "mine" and "primary" or nil, true)
      button(12 + tw, ty, tw, 32, T("store") .. " (" .. #store .. ")",
             tap and function() tab = "store" end or nil, tab == "store" and "primary" or nil, true)
    end
    if check.count == 0 then
      text(W / 2, TOP + HEAD + 30 - sc, T("none"), CENTER + C.text)
    elseif tab == "mine" and #mine == 0 then
      text(W / 2, TOP + HEAD + 30 - sc, T("noApps"), CENTER + SMLSIZE + C.text)
    end
    drawList(list, by, TOP + HEAD - sc)
    scrollBar(TOP, by - TOP, HEAD + #list * ROW_H + 4, sc)
  end

  titleBar(APP_NAME, nil, T("sub") .. "  ·  " .. VERSION)
  -- language switch DE / EN, shared with the other MisterCreators programs
  button(W - 48 - 62, 4, 56, 30, string.upper(lang), function()
    lang = (lang == "de") and "en" or "de"
    saveLang()
    fitCache = {}
  end)
  if not hasUpdater() then
    drawNoBridge()
    return
  end
  wifiButton(W - 48 - 62 - 66)

  bottomBar()
  if wifi.state ~= 3 then
    local wt, wc = wifiText()
    text(W / 2, 70, fit(wt, W - 40, 0), CENTER + wc)
    text(W / 2, 110, T("needWlan"), CENTER + C.white)
    text(W / 2, 136, T("needWlan2"), CENTER + SMLSIZE + C.text)
    button(W / 2 - 100, 170, 200, 36, T("wlanSetup"), openWifi, "primary")
  else
    if not check.asked then startCheck() end
    if check.state == 1 then
      text(W / 2, 120, T("checking"), CENTER + C.white)
    elseif check.state == 3 then
      text(W / 2, 120, string.format(T("errCheck"), errTxt(check.err)), CENTER + C.danger)
    elseif check.state == 2 then
      local bw = (W - 18) / 2
      if tab == "mine" then
        button(6, by + 7, bw, 40, T("check"), startCheck)
        button(12 + bw, by + 7, bw, 40, T("updateAll") .. (#todo > 0 and (" (" .. #todo .. ")") or ""),
               function() startJob(todo) end, #todo > 0 and "primary" or "off")
      else
        button(6, by + 7, W - 12, 40, T("check"), startCheck)
      end
      drawToast(by - 34)
      return
    end
  end
  button(6, by + 7, W - 12, 40, T("check"), wifi.state == 3 and startCheck or nil, wifi.state == 3 and nil or "off")
  drawToast(by - 34)
end

local function drawWifi()
  titleBar(T("wlan"), function() screen = "main" end)
  local wt, wc = wifiText()
  rect(6, 44, W - 12, 30, C.bar)
  rect(6, 44, 5, 30, wc)
  text(20, 50, wt, C.white)
  text(14, 82, T("saved"), SMLSIZE + C.text)
  local y = 100
  if wifi.saved == 0 then
    text(14, y + 4, T("noSaved"), SMLSIZE + C.text)
  end
  for i = 1, wifi.saved do
    local ss = saved[i]
    if ss then
      rect(6, y, W - 12, 32, C.bar)
      text(14, y + 7, ss, C.white)
      local idx = i - 1
      local active = wifi.state == 3 and wifi.ssid == ss
      button(W - 200, y + 3, 90, 26, T("connect"), function() send(0x56, { idx }) end, active and "off" or nil, true)
      button(W - 104, y + 3, 92, 26, T("forget"), function() send(0x57, { idx }) end, "danger", true)
      y = y + 36
    end
  end
  local by = bottomBar()
  button(6, by + 7, W - 12, 40, T("search"), function()
    scanList = {}
    scanCount = 0
    page = 0
    screen = "scan"
    send(0x51)
    lastPoll = getTime()
  end, "primary")
  drawToast(by - 34)
end

local lastScanAsk = 0
local function drawScan()
  titleBar(T("found"), function() screen = "wifi" end)
  local by = bottomBar()
  local t = getTime()
  if wifi.busy == 1 or (wifi.state == 7) then
    text(W / 2, 120, T("scanning"), CENTER + C.white)
  else
    -- read the results (one per run)
    if t - lastScanAsk > 10 and #queue < 3 then
      for i = 0, math.min(scanCount, 16) - 1 do
        if not scanList[i + 1] then
          send(0x52, { i })
          break
        end
      end
      if scanCount == 0 and not queueHas(0x52) then send(0x52, { 0 }) end
      lastScanAsk = t
    end
    if scanCount == 0 then text(W / 2, 120, T("nothing"), CENTER + C.text) end
    local first = page * 5
    for k = 1, 5 do
      local n = scanList[first + k]
      if not n then break end
      local y = 44 + (k - 1) * 36
      local nn = n
      button(6, y, W - 12, 32, "", function()
        if nn.auth == 0 then
          send(0x54, { 0, 0 })
          sendStr(0x54, 0, nn.ssid)
          send(0x54, { 1, 0 })
          send(0x55, { 1 })
          screen = "wifi"
        else
          kbd = { text = "", shift = false, sym = false, show = false, ssid = nn.ssid }
          screen = "kbd"
        end
      end)
      text(16, y + 7, nn.ssid, C.white)
      text(W - 70, y + 9, nn.auth == 0 and "" or "WPA", SMLSIZE + C.text)
      rssiBars(W - 36, y + 8, nn.rssi)
    end
    local pages = math.max(1, math.ceil(math.min(scanCount, 16) / 5))
    if page >= pages then page = 0 end
    if pages > 1 then
      button(W / 2 - 110, by - 32, 60, 26, "<", function() page = (page - 1) % pages end, nil, true)
      text(W / 2, by - 26, (page + 1) .. " / " .. pages, CENTER + SMLSIZE + C.text)
      button(W / 2 + 50, by - 32, 60, 26, ">", function() page = (page + 1) % pages end, nil, true)
    end
  end
  button(6, by + 7, W - 12, 40, T("again2"), function()
    scanList = {}
    scanCount = 0
    page = 0
    send(0x51)
  end)
end

-- keyboard for the password (letters, digits, symbols)
local KEYS = { "1234567890", "qwertzuiop", "asdfghjkl-", "yxcvbnm_.@" }
local SYMS = { "!\"#$%&'()*", "+,/:;<=>?[", "]^`{|}~\\  ", "          " }

local function drawKbd()
  titleBar(string.format(T("pwTitle"), kbd.ssid), function() screen = "scan" end)
  rect(6, 44, W - 12, 34, C.bar)
  local shown = kbd.show and kbd.text or string.rep("*", #kbd.text)
  local cursor = (math.floor(getTime() / 50) % 2 == 0) and "_" or " "
  text(16, 52, shown .. cursor, C.white)
  button(W - 100, 48, 88, 26, kbd.show and T("hide") or T("show"), function() kbd.show = not kbd.show end, nil, true)

  local gap = 4
  local kw, kh = (W - 12 - 9 * gap) / 10, 36
  local y = 84
  local rows = kbd.sym and SYMS or KEYS
  for r = 1, #rows do
    local row = rows[r]
    for c = 1, #row do
      local ch = string.sub(row, c, c)
      if ch ~= " " then
        if kbd.shift and not kbd.sym then ch = string.upper(ch) end
        local key = ch
        button(6 + (c - 1) * (kw + gap), y, kw, kh, ch, function()
          if #kbd.text < 63 then kbd.text = kbd.text .. key end
          if kbd.shift == "once" then kbd.shift = false end
        end)
      end
    end
    y = y + kh + gap
  end
  local bw = (W - 12 - 4 * gap) / 5
  button(6, y, bw, kh, "ABC", function()
    if kbd.shift then kbd.shift = false else kbd.shift = true end
  end, kbd.shift and "on" or nil)
  button(6 + (bw + gap), y, bw, kh, kbd.sym and "abc" or "#+=", function() kbd.sym = not kbd.sym end,
         kbd.sym and "on" or nil)
  button(6 + 2 * (bw + gap), y, bw, kh, T("space"), function()
    if #kbd.text < 63 then kbd.text = kbd.text .. " " end
  end)
  button(6 + 3 * (bw + gap), y, bw, kh, "<-", function() kbd.text = string.sub(kbd.text, 1, -2) end)
  button(6 + 4 * (bw + gap), y, bw, kh, T("ok"), function()
    if #kbd.text < 8 then
      toastMsg("min. 8")
      return
    end
    send(0x54, { 0, 0 })
    sendStr(0x54, 0, kbd.ssid)
    send(0x54, { 1, 0 })
    sendStr(0x54, 1, kbd.text)
    send(0x55, { 1 })
    kbd.text = ""
    screen = "wifi"
    lastPoll = 0
  end, "primary")
  drawToast(48)
end

local function progressBar(y, done, total)
  rect(20, y, W - 40, 12, C.btn)
  if total and total > 0 then
    rect(20, y, (W - 40) * math.min(1, done / total), 12, C.accent)
  end
end

local function drawWork()
  titleBar(APP_NAME)
  local by = bottomBar()
  if not job then screen = "main" return end
  local p = job.pkg
  if job.phase == "prep" then
    text(W / 2, 70, string.format(T("loading"), p and p.name or ""), CENTER + C.white)
    progressBar(110, job.dlDone or 0, job.dlTotal or 0)
    text(W / 2, 130, kb(job.dlDone or 0) .. " / " .. kb(job.dlTotal or 0), CENTER + SMLSIZE + C.text)
  elseif job.phase == "fileinfo" or job.phase == "data" then
    text(W / 2, 60, string.format(T("transfer"), p.name), CENTER + C.white)
    text(W / 2, 86, string.format(T("file"), job.file + 1, job.nfiles), CENTER + SMLSIZE + C.text)
    if job.fileInfo then
      text(W / 2, 104, job.fileInfo.dst, CENTER + SMLSIZE + C.text)
      progressBar(130, job.off or 0, job.fileInfo.size)
      local dt = (getTime() - (job.t0 or getTime())) / 100
      local speed = dt > 0 and job.bytes / dt or 0
      text(W / 2, 150, kb(job.off or 0) .. " / " .. kb(job.fileInfo.size) .. "   ·   " ..
           string.format("%.1f KB/s", speed / 1024), CENTER + SMLSIZE + C.text)
    end
    if #job.list > 1 then
      text(W / 2, 180, job.pos .. " / " .. #job.list, CENTER + SMLSIZE + C.text)
    end
  elseif job.phase == "bridgeq" then
    text(W / 2, 80, string.format(T("bridgeQ"), p.version), CENTER + C.white)
    text(W / 2, 108, T("bridgeQ2"), CENTER + SMLSIZE + C.text)
    if p.note and p.note ~= "" then text(W / 2, 132, p.note, CENTER + SMLSIZE + C.text) end
    local bw = (W - 18) / 2
    button(6, by + 7, bw, 40, T("later"), function()
      screen = (job.back == "app" and app) and "app" or "main"
      job = nil
    end)
    button(12 + bw, by + 7, bw, 40, T("install"), function() send(0x6A) end, "primary")
    return
  elseif job.phase == "restart" then
    text(W / 2, 110, T("restarting"), CENTER + C.white)
    if getTime() - job.restartAt > 1500 then
      job = nil
      bridge.info = false
      check.asked = false
      screen = "main"
    end
    return
  elseif job.phase == "done" then
    -- long messages (error with details) in two lines, split at " ("
    local m1, m2 = string.match(job.msg or "", "^(.-)%s(%(.+%))$")
    if m1 and #(job.msg or "") > 40 then
      text(W / 2, 80, m1, CENTER + C.white)
      text(W / 2, 104, m2, CENTER + SMLSIZE + C.text)
    else
      text(W / 2, 90, job.msg or "", CENTER + C.white)
    end
    if job.skipped then text(W / 2, 118, job.skipped .. " " .. T("skipped"), CENTER + SMLSIZE + C.text) end
    if job.selfUpdated then text(W / 2, 140, T("restartTool"), CENTER + SMLSIZE + C.accent) end
    if job.pkg and job.pkg.note and job.pkg.note ~= "" then
      text(W / 2, 164, T("note") .. ": " .. job.pkg.note, CENTER + SMLSIZE + C.text)
    end
    button(6, by + 7, W - 12, 40, T("close"), function()
      screen = (job.back == "app" and app) and "app" or "main"
      job = nil
    end, "primary")
    return
  end
  button(6, by + 7, W - 12, 40, T("cancel"), cancelJob, "danger")
end

---------------------------------------------------------------------
-- Store screens
---------------------------------------------------------------------
local function actionFor(p)
  local st = pkgState(p)
  if st == 2 then return T("inst"), "on" end
  if st == 1 or st == 3 then return T("upd"), "primary" end
  return T("reinstall"), nil
end

-- head of the app page: versions, short description over the whole width, buttons below
local function appHead(a)
  local ds = descCache[a.p.id] or ""
  local key = lang .. "\1" .. ds
  if a.headKey == key then return end
  a.headKey = key
  a.desc = {}
  local line = ""
  for word in string.gmatch(ds, "%S+") do
    local try = (line == "") and word or (line .. " " .. word)
    if textW(try, SMLSIZE) <= W - 40 then
      line = try
    else
      a.desc[#a.desc + 1] = line
      line = word
      if #a.desc == 3 then line = "" break end
    end
  end
  if line ~= "" and #a.desc < 3 then a.desc[#a.desc + 1] = line end
  a.headH = 32 + #a.desc * 18 + 50
end

local function drawApp()
  local a = app
  if not a then screen = "main" return end
  local p = a.p
  appHead(a)
  local viewH = H - VIEW_Y
  local hh = a.headH
  local maxS = math.max(0, hh + a.contentH + ((a.phase == "readme" or a.phase == "error") and 60 or 10) - viewH)
  if a.scroll > maxS then a.scroll = maxS end
  if a.scroll < 0 then a.scroll = 0 end
  local x0 = 14
  local top = VIEW_Y + hh - a.scroll          -- screen y of the README start

  -- head
  local hy = VIEW_Y + 4 - a.scroll
  rect(6, hy, W - 12, hh - 8, C.bar)
  local iv = installed(p)
  local info = "Version " .. p.version .. "  ·  " .. kb(p.size or 0)
  if iv and iv ~= p.version then info = info .. "  ·  " .. string.format(T("installedV"), iv) end
  text(16, hy + 6, fit(info, W - 40, SMLSIZE), SMLSIZE + C.text)
  for i = 1, #a.desc do
    text(16, hy + 8 + i * 18, a.desc[i], SMLSIZE + C.white)
  end
  local byy = hy + 32 + #a.desc * 18
  local label, style = actionFor(p)
  local btnVis = byy >= VIEW_Y and byy + 34 <= H
  if btnVis then
    button(16, byy, 170, 34, label, function() startJob({ p }) end, style, true)
    if iv and canUninstall(p) then
      button(196, byy, 170, 34, T("uninstall"), function() startUninstall(p) end, "danger", true)
    end
  end

  -- README
  local ry = top + (#a.items > 0 and a.contentH + 6 or 20)   -- below the lines shown so far
  if a.phase == "readme" then
    text(W / 2, ry, T("readmeLoad"), CENTER + SMLSIZE + C.text)
    if vdl and vdl.size > 0 then
      progressBar(ry + 24, vdl.off, vdl.size)
    end
  elseif a.phase == "error" then
    text(W / 2, ry, string.format(T("readmeErr"), a.why or "?"), CENTER + C.text)
  elseif a.phase == "nostore" then
    text(W / 2, top + 20, T("needStore"), CENTER + C.text)
  end
  for i = 1, #a.items do
    local it = a.items[i]
    local y = top + it.y
    if y > H then break end
    if y + it.h >= VIEW_Y - 40 then
      if it.k == "i" then
        if it.bmp then
          lcd.drawBitmap(it.bmp, F(x0 + (CW - it.bw) / 2), F(y + 4))
        else
          rect(x0, y + 4, CW, it.h - 8, C.bar)
          local msg = T("picture")
          if it.failed then msg = msg .. ":  " .. (it.why or "×")
          elseif it.loading and vdl and vdl.size > 0 then msg = msg .. "  " .. math.floor(100 * vdl.off / vdl.size) .. " %"
          elseif it.loading and view and view.stage == "wait" then msg = msg .. ":  " .. T("imgFetch")
          elseif it.loading then msg = msg .. ":  " .. T("imgAsk")
          elseif it.cached then msg = msg .. "  …"
          elseif a.phase == "ready" then msg = msg .. ":  " .. T("imgWait") end
          text(x0 + CW / 2, y + it.h / 2 - 8, msg, CENTER + SMLSIZE + C.text)
          if it.failed then
            text(x0 + CW / 2, y + it.h / 2 + 10, T("imgRetry"), CENTER + SMLSIZE + C.accent)
            local ty0, ty1 = math.max(y + 4, VIEW_Y), math.min(y + it.h - 4, H)
            local itt = it
            if ty1 - ty0 > 10 then addBtn(x0, ty0, CW, ty1 - ty0, function() retryImg(itt) end) end
          end
        end
      elseif it.k == "r" then
        rect(x0, y + 6, CW, 1, C.btn)
      elseif it.s then
        if it.k == "q" then rect(x0 + 4, y, 3, it.h, C.btn) end
        if it.k == "c" then rect(x0, y, CW, it.h, C.bar) end
        text(x0 + (it.x or 0), y, it.s, (it.fl or 0) + (C[it.col] or C.white))
      end
    end
  end
  scrollBar(VIEW_Y, viewH, hh + a.contentH + 10, a.scroll)
  -- title bar over everything that scrolled up
  titleBar(p.name, closeApp)
  drawToast(H - 34)
end

local function drawUninst()
  local u = uninst
  if not u then screen = "main" return end
  titleBar(T("uninstall"), function()
    viewCancel()
    screen = u.back
    uninst = nil
  end)
  local by = bottomBar()
  local p = u.p
  if u.phase == "files" then
    text(W / 2, 110, T("filesLoad"), CENTER + C.white)
  elseif u.phase == "error" then
    text(W / 2, 110, string.format(T("readmeErr"), u.why or "?"), CENTER + C.danger)
  elseif u.phase == "ask" then
    local n = 0
    for _, e in ipairs(u.list) do if e.opt ~= 2 then n = n + 1 end end
    text(W / 2, 80, string.format(T("uninstQ"), p.name), CENTER + C.white)
    text(W / 2, 110, string.format(T("uninstQ2"), n), CENTER + SMLSIZE + C.text)
    text(W / 2, 132, T("uninstQ3"), CENTER + SMLSIZE + C.text)
    local bw = (W - 18) / 2
    button(6, by + 7, bw, 40, T("cancel"), function() screen = u.back uninst = nil end)
    button(12 + bw, by + 7, bw, 40, T("yes"), doUninstall, "danger")
    return
  elseif u.phase == "done" then
    text(W / 2, 100, string.format(T("uninstDone"), p.name), CENTER + C.white)
    button(6, by + 7, W - 12, 40, T("close"), function()
      screen = (u.back == "app" and app) and "app" or "main"
      uninst = nil
    end, "primary")
    return
  end
  button(6, by + 7, W - 12, 40, T("cancel"), function()
    viewCancel()
    screen = u.back
    uninst = nil
  end)
end

---------------------------------------------------------------------
-- Tool
---------------------------------------------------------------------
local function init()
  W, H = LCD_W, LCD_H
  C.bg      = lcd.RGB(22, 24, 28)
  C.bar     = lcd.RGB(40, 44, 52)
  C.btn     = lcd.RGB(62, 68, 80)
  C.btnOff  = lcd.RGB(48, 52, 60)
  C.text    = lcd.RGB(170, 176, 188)
  C.white   = lcd.RGB(255, 255, 255)
  C.black   = lcd.RGB(0, 0, 0)
  C.accent  = lcd.RGB(255, 196, 0)
  C.on      = lcd.RGB(120, 210, 255)
  C.danger  = lcd.RGB(200, 50, 50)
  C.toast   = lcd.RGB(255, 220, 120)
  C.ok      = lcd.RGB(90, 200, 120)
  C.read    = lcd.RGB(222, 226, 234)
  loadLang()
  loadRegistry()
  -- this tool knows its own version, also when it was copied from the PC
  local own = string.sub(VERSION, 2)
  if registry.updatecenter ~= own then
    registry.updatecenter = own
    saveRegistry()
  end
  loadDesc()
  setupFonts()
  local _, radio = getVersion()
  radioName = radio or ""
  send(0x0F)
end

-- scrolling: finger (slide) or wheel
local function scrollBy(dy)
  if screen == "app" and app then
    app.scroll = app.scroll + dy
  elseif screen == "main" then
    listScroll[tab] = listScroll[tab] + dy
  end
end

local function run(event, touchState)
  if event == EVT_TOUCH_SLIDE and touchState and touchState.slideY then
    scrollBy(-touchState.slideY)
  elseif event == EVT_VIRTUAL_NEXT or event == EVT_VIRTUAL_NEXT_REPT then
    scrollBy(screen == "app" and 60 or ROW_H)
  elseif event == EVT_VIRTUAL_PREV or event == EVT_VIRTUAL_PREV_REPT then
    scrollBy(screen == "app" and -60 or -ROW_H)
  end
  if event == EVT_VIRTUAL_EXIT then
    if job and job.phase ~= "done" then
      cancelJob()
    elseif screen == "app" then
      closeApp()
    elseif screen == "uninst" then
      if uninst and uninst.phase ~= "done" then viewCancel() end
      screen = (uninst and uninst.back == "app" and app) and "app" or "main"
      uninst = nil
    elseif screen == "main" then
      exitReq = true
    elseif screen == "kbd" then
      screen = "scan"
    elseif screen == "scan" then
      screen = "wifi"
    else
      job = nil
      screen = "main"
    end
  end
  if event == EVT_TOUCH_TAP and touchState then
    local tx, ty = touchState.x, touchState.y
    for i = #buttons, 1, -1 do
      local b = buttons[i]
      if tx >= b.x and tx <= b.x + b.w and ty >= b.y and ty <= b.y + b.h then
        b.fn()
        break
      end
    end
  end
  if exitReq then
    if app then closeApp() end
    if descDirty then saveDesc() end
    -- home WLAN of the bridge off
    local avail = crossfireTelemetryPush()
    if avail then crossfireTelemetryPush(FRAME, { ADDR_MODULE, ADDR_RADIO, 0x58 }) end
    return 1
  end

  commRx()
  jobTick()
  viewTick()
  vdlTick()
  commTx()
  layoutTick()
  if screen == "app" and not job then imgTick() end
  if descDirty and screen == "main" and check.state == 2 and #queue == 0 then saveDesc() end
  if check.state == 2 and pkgCount < 0 and fetchPkgsPending and #queue == 0 then
    fetchPkgsPending = false     -- answers did not come: ask again
  end
  if check.state ~= 2 then fetchPkgsPending = false end

  buttons = {}
  lcd.clear(C.bg)
  if screen == "main" then drawMain()
  elseif screen == "wifi" then drawWifi()
  elseif screen == "scan" then drawScan()
  elseif screen == "kbd" then drawKbd()
  elseif screen == "work" then drawWork()
  elseif screen == "app" then drawApp()
  elseif screen == "uninst" then drawUninst()
  end
  return 0
end

return { init = init, run = run }
