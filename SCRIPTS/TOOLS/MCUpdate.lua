-- MC Update Center v1.3 for EdgeTX (Flysky Paladin PL18 / PL18EV)
-- Installs and updates all MisterCreators Custom MOCs projects from GitHub
-- (Brick Connect, LightPad, ModelShare, PortFinder, ... and the MC Brick Bridge
-- firmware). The MC Brick Bridge (2.8 or newer) connects to the home WLAN,
-- downloads the files and sends them over CRSF; this tool writes them to the
-- SD card. Files are written as <name>.mcu first and only replace the old file
-- when they arrived completely.
--
-- WLAN screen: search networks, connect with password, saved networks
-- (connect / delete). Installed versions: /SCRIPTS/TOOLS/MCUpdate/installed.txt
--
-- by MisterCreators Custom MOCs - mistercreator.de
--
-- Install: /SCRIPTS/TOOLS/MCUpdate.lua

local toolName = "TNS|MC Update Center|TNE"

local APP_NAME = "MC Update Center"
local VERSION  = "v1.3"

local FRAME       = 0x8C
local ADDR_MODULE = 0xEE
local ADDR_RADIO  = 0xEA
local REG_DIR     = "/SCRIPTS/TOOLS/MCUpdate"
local REG_FILE    = REG_DIR .. "/installed.txt"
local LANG_FILE   = "/SCRIPTS/mclang.txt"                       -- language of all MisterCreators programs
local CFG_FILE    = "/SCRIPTS/TOOLS/BrickConnect/config.txt"   -- older place (Brick Connect up to 2.5)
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
    sub = "Updates von GitHub über die MC Brick Bridge",
    wlan = "WLAN", noWlan = "Kein WLAN verbunden", connecting = "Verbinde mit %s …",
    connected = "Verbunden: %s", wrongPw = "Falsches Passwort für %s", notFound = "%s nicht in Reichweite",
    failed = "Verbindung zu %s fehlgeschlagen", scanning = "Suche Netzwerke …", wlanOff = "WLAN startet …",
    check = "Suchen", checking = "Suche nach Updates …", updateAll = "Alle aktualisieren",
    needWlan = "Erst mit einem WLAN verbinden.", needWlan2 = "Oben auf WLAN tippen.",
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
    note = "Hinweis", restartTool = "Update Center neu starten, um die neue Version zu nutzen.",
    noConn = "keine Verbindung", brokeOff = "abgebrochen", file = "Datei",
    E1 = "kein WLAN", E2 = "GitHub nicht erreichbar", E3 = "Datei fehlerhaft", E4 = "zu groß",
    E5 = "Download beschädigt", E6 = "Flash-Fehler", E7 = "Bridge beschäftigt", E8 = "zu wenig Speicher",
    E9 = "abgebrochen",
  },
  en = {
    sub = "Updates from GitHub through the MC Brick Bridge",
    wlan = "WLAN", noWlan = "No WLAN connected", connecting = "Connecting to %s …",
    connected = "Connected: %s", wrongPw = "Wrong password for %s", notFound = "%s not in range",
    failed = "Connection to %s failed", scanning = "Searching networks …", wlanOff = "WLAN starting …",
    check = "Search", checking = "Looking for updates …", updateAll = "Update all",
    needWlan = "Connect to a WLAN first.", needWlan2 = "Tap WLAN at the top.",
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
    note = "Note", restartTool = "Restart the Update Center to use the new version.",
    noConn = "no connection", brokeOff = "broke off", file = "file",
    E1 = "no WLAN", E2 = "GitHub not reachable", E3 = "file damaged", E4 = "too big",
    E5 = "download damaged", E6 = "flash error", E7 = "bridge busy", E8 = "not enough memory",
    E9 = "cancelled",
  },
}

---------------------------------------------------------------------
-- State
---------------------------------------------------------------------
local W, H
local C = {}
local lang = "de"
local screen = "main"      -- main | wifi | scan | kbd | work | bridgeq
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

local function errTxt(e) return T("E" .. tostring(e)) end

local handleData   -- file data (installation)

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
    if handleData then handleData(d) end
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
      if w == 0 then p.detect = cstr(d, 6) elseif w == 1 then p.note = cstr(d, 6) else p.radio = cstr(d, 6) end
    end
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
  local streaming = job and job.phase == "data"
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

local function fileDone()
  closeFile()
  local fi = job.fileInfo
  local tmp = fi.dst .. ".mcu"
  if exists(fi.dst) then del(fi.dst) end
  rename(tmp, fi.dst)
  job.file = job.file + 1
  if job.file >= job.nfiles then
    local p = job.pkg
    registry[p.id] = p.version
    saveRegistry()
    if p.id == "updatecenter" then job.selfUpdated = true end
    job.lastName = p.name
    nextPackage()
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
  -- before everything else: data requests are the bottleneck
  table.insert(queue, 1, { ADDR_MODULE, ADDR_RADIO, 0x67, unpack(a) })
  job.reqAt = getTime()
  job.reqEnd = job.off + job.chunks * 48
end

handleData = nil
local function onData(d)
  if not job or job.phase ~= "data" or d[4] ~= job.file then return end
  local off = u32(d, 5)
  if off ~= job.off then
    if off > job.off then job.gap = true end -- a frame got lost: ask again from job.off
    return
  end
  local n = #d - 8
  if n <= 0 then return end
  io.write(job.fh, string.char(unpack(d, 9, #d)))
  job.off = job.off + n
  job.bytes = job.bytes + n
  if job.off >= job.fileInfo.size then fileDone() end
end

local function jobFrame(cmd, d)
  if not job then return end
  if cmd == 0x64 then
    if s8(d[4]) < 0 then finishJob(errTxt(7)) end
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
        registry[job.pkg.id] = job.pkg.version
        saveRegistry()
        job.lastName = job.pkg.name
        nextPackage()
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
  job = { list = list, pos = 0, bytes = 0, onFrame = jobFrame }
  screen = "work"
  nextPackage()
end

local function cancelJob()
  if job then
    closeFile()
    if job.fileInfo then del(job.fileInfo.dst .. ".mcu") end
    send(0x69)
    handleData = nil
  end
  job = nil
  screen = "main"
end

local function jobTick()
  if not job then return end
  local t = getTime()
  if job.phase == "prep" and t - job.lastAsk > 40 and not queueHas(0x65) then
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

local function drawMain()
  titleBar(APP_NAME, nil, T("sub") .. "  " .. VERSION)
  -- language switch DE / EN, shared with the other MisterCreators programs
  button(W - 48 - 62, 4, 56, 30, string.upper(lang), function()
    lang = (lang == "de") and "en" or "de"
    saveLang()
  end)
  if not hasUpdater() then
    drawNoBridge()
    return
  end
  -- WLAN row
  local wt, wc = wifiText()
  rect(6, 44, W - 12, 34, C.bar)
  rect(6, 44, 5, 34, wc)
  text(20, 52, wt, C.white)
  if wifi.state == 3 then rssiBars(W - 130, 52, wifi.rssi) end
  button(W - 104, 48, 92, 26, T("wlan"), openWifi, nil, true)

  local by = bottomBar()
  local y0 = 84
  if wifi.state ~= 3 then
    text(W / 2, 130, T("needWlan"), CENTER + C.white)
    text(W / 2, 156, T("needWlan2"), CENTER + SMLSIZE + C.text)
  else
    if not check.asked then startCheck() end
    if check.state == 1 then
      text(W / 2, 140, T("checking"), CENTER + C.white)
    elseif check.state == 3 then
      text(W / 2, 140, string.format(T("errCheck"), errTxt(check.err)), CENTER + C.danger)
    elseif check.state == 2 then
      if pkgCount < 0 and not fetchPkgsPending then
        fetchPkgs()
        fetchPkgsPending = true
      end
      local list = {}
      for i = 1, check.count do
        local p = pkgs[i]
        -- packages for another radio (e.g. firmware for the PL18 on a PL18EV) are hidden
        if p and p.id and p.radio and (p.radio == "" or p.radio == radioName) then list[#list + 1] = p end
      end
      if check.count == 0 then
        text(W / 2, 140, T("none"), CENTER + C.text)
      end
      local first = page * PER_PAGE
      for k = 1, PER_PAGE do
        local p = list[first + k]
        if not p then break end
        local y = y0 + (k - 1) * 40
        rect(6, y, W - 12, 36, C.bar)
        local st = pkgState(p)
        text(14, y + 2, p.name, C.white)
        local iv = installed(p)
        local info
        if st == 2 then info = T("notInst") .. "  ·  " .. p.version
        elseif st == 3 then info = T("unknown") .. "  →  " .. p.version
        elseif st == 1 then info = iv .. "  →  " .. p.version
        else info = p.version .. "  ·  " .. T("current") end
        text(14, y + 19, info .. "  ·  " .. kb(p.size), SMLSIZE + (st == 1 and C.accent or C.text))
        local label, style = T("again"), nil
        if st == 1 or st == 3 then label, style = T("upd"), "primary"
        elseif st == 2 then label, style = T("inst"), "on" end
        local pp = p
        button(W - 118, y + 5, 106, 26, label, function() startJob({ pp }) end, style, true)
      end
      pager(#list, by - 30)
      -- update all: radio files first, bridge firmware last (it restarts)
      local todo, bridgeP = {}, nil
      for i = 1, #list do
        local st = pkgState(list[i])
        if st == 1 or st == 3 then
          if bit32.band(list[i].flags, 1) ~= 0 then bridgeP = list[i] else todo[#todo + 1] = list[i] end
        end
      end
      if bridgeP then todo[#todo + 1] = bridgeP end
      local bw = (W - 18) / 2
      button(6, by + 7, bw, 40, T("check"), startCheck)
      button(12 + bw, by + 7, bw, 40, T("updateAll") .. (#todo > 0 and (" (" .. #todo .. ")") or ""),
             function() startJob(todo) end, #todo > 0 and "primary" or "off")
      drawToast(by - 64)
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
    button(6, by + 7, bw, 40, T("later"), function() job = nil screen = "main" end)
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
      job = nil
      screen = "main"
    end, "primary")
    return
  end
  button(6, by + 7, W - 12, 40, T("cancel"), cancelJob, "danger")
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
  loadLang()
  loadRegistry()
  local _, radio = getVersion()
  radioName = radio or ""
  send(0x0F)
end

local function run(event, touchState)
  if event == EVT_VIRTUAL_EXIT then
    if job and job.phase ~= "done" then
      cancelJob()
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
    -- home WLAN of the bridge off
    local avail = crossfireTelemetryPush()
    if avail then crossfireTelemetryPush(FRAME, { ADDR_MODULE, ADDR_RADIO, 0x58 }) end
    return 1
  end

  commRx()
  jobTick()
  commTx()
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
  end
  return 0
end

return { init = init, run = run }
