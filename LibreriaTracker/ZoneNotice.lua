-- LibreriaTracker / ZoneNotice.lua  (0.1.40)
-- ---------------------------------------------------------------------------
-- NOTIFICA ZONA (richiesta utente 0.1.40): quando il giocatore sta in una
-- zona che contiene libri ancora da consegnare, mostra una finestra
-- compatta con UNA RIGA PER LIBRO MANCANTE:
--   * anteprima (icona reale, UI.ResolveIconPath),
--   * nome del libro,
--   * coordinate — click SINISTRO sulla riga = pin sulla mappa,
--     esattamente come il click sinistro sulla riga della lista
--     (LibreriaTracker.OpenBookMap: waypoint nativo + SuperTrack).
--
-- Interazioni (stessi pattern GIA' CONFERMATI in gioco di UI.lua):
--   * barra alta = DRAG (OnMouseDown "LeftButton" + GetCursorPosition
--     delta via OnUpdate, watchdog anti-inceppamento 4s, clamp schermo);
--   * X = chiudi (OnMouseDown, pattern 0.1.20). La zona resta "ignorarata"
--     FINCHE' non si cambia zona o non si ri-login (sessione).
--   * la posizione della finestra persiste in LibreriaTrackerDB
--     (settings.zoneNoticePos, account), come il resto.
--
-- Rilevamento zona (solo API GIA' CONFERMATE in gioco):
--   * watchdog OnUpdate (throttle 1s): confronta la catena mappe attuale
--     (GetCurrentMapChain) con l'ultima valutata e rivaluta;
--   * ZONE_CHANGED_NEW_AREA / PLAYER_ENTERING_WORLD in pcall (bonus se
--     consegnati; il watchdog copre il caso in cui non lo fossero);
--   * Core.RefreshUI -> Refresh() a ogni fatto/annulla/scan/ok/set
--     (refresh immediato; a 0 mancanti la finestra si chiude da sola).
--
-- ON/OFF (default ON): /libri notifiche on|off | /books notice on|off.
-- La notifica stessa lo dice nell'ultima riga (lingua sticky corrente).
--
-- Dipendenze: Core.lua (DB, IsDone, ZoneNameMatches, GetCurrentMapChain,
-- OpenBookMap, Print), UI.lua (ResolveIconPath). Caricamento TOC:
--   ... UI.lua, MapButton.lua, ZoneNotice.lua, Commands.lua
-- ---------------------------------------------------------------------------

LibreriaTracker.ZoneNotice = LibreriaTracker.ZoneNotice or {}
local ZN = LibreriaTracker.ZoneNotice

local frame        -- LibreriaTrackerZoneNotice
local titlebar     -- LibreriaTrackerZoneNoticeBar
local closeBtn     -- LibreriaTrackerZoneNoticeX
local xFS          -- 0.1.42: FontString "X" esplicita sul pulsante (visibilita')
local titleFS      -- FontString titolo
local hintFS       -- FontString hint (riga di comando)
local dismissed = {}  -- [zoneKey] = true, solo per la SESSIONE
local pool = {}       -- righe create (non si eliminano: Delete() assente)
local rowState = {}   -- [i] = { frame=, icon=, nameFS=, coordFS= }
local shown = false   -- finestra visibile?

-- Dimensioni (layout calcolato sulle righe).
-- 0.1.41: W 290->300 + nome 170->200px (screenshot utente: i nomi lunghi
-- andavano a CAPO su 2-3 righe e la finestra risultava "disordinata";
-- l'offset Y dell'hint era DENTRO le righe -> "sovrapposto").
local W = 300
local TITLE_H = 24
local ROW_H = 24
local HINT_H = 20
local PAD = 4
local NAME_W = 200      -- larghezza testo nome (una riga sola)
local NAME_MAX = 30     -- max caratteri nome (tronca con "...")
local DEFAULT_X, DEFAULT_Y = 260, -150

-- stato drag (locale al file, esposto via ZN.dragging)
local dragging = false
local dragStart = 0
local dragX, dragY = DEFAULT_X, DEFAULT_Y
local lastCX, lastCY = nil, nil

-- ---------------------------------------------------------------- utility

local function IsEnabled()
  local db = LibreriaTrackerDB
  if not (db and db.settings) then return true end
  -- default ON: disabilitato solo se esplicitamente false (stile MapButton)
  return db.settings.zoneNotice ~= false
end

local function CmdName()
  return LT and LT.cur == "en" and "books" or "libri"
end

-- Chiave della catena attuale: mapID separati da "_" (zona + padri).
-- Due distretti diversi -> due chiavi; stessi nomi -> chiave identica.
local function ChainOf()
  if LibreriaTracker and LibreriaTracker.GetCurrentMapChain then
    local ok, c = pcall(function() return LibreriaTracker.GetCurrentMapChain() end)
    if ok and type(c) == "table" then return c end
  end
  return {}
end

local function ZoneKeyOf(chain)
  if type(chain) ~= "table" or #chain == 0 then return nil end
  local parts = {}
  for i, e in ipairs(chain) do parts[i] = tostring(e.mapID) end
  return table.concat(parts, "_")
end

-- Libri MANCANTI della zona: stessa logica di Core.LearnZoneMapID
-- (catena completa + ZoneNameMatches), con questi filtri in piu':
--   * non consegnato (IsDone),
--   * coordinate note (book.x e book.y) — altrimenti la riga non
--     avrebbe un pin da cliccare e verrebbe comunque trattata come
--     "fuori zona" dal click (fallback di OpenBookMap).
local function PendingBooks(chain)
  local books = LibreriaTracker_Books or {}
  local out = {}
  local matches = LibreriaTracker and LibreriaTracker.ZoneNameMatches
  local isdone = LibreriaTracker and LibreriaTracker.IsDone
  for _, book in ipairs(books) do
    if type(book) == "table" and type(book.zone) == "string"
      and book.x ~= nil and book.y ~= nil then
      if not (isdone and isdone(book)) then
        for _, entry in ipairs(chain) do
          if type(entry) == "table" and entry.name
            and matches and matches(entry.name, book.zone) then
            out[#out + 1] = book
            break
          end
        end
      end
    end
  end
  return out
end

-- ------------------------------------------------------------------- build

local function SafeCreateTexture(parent)
  local variants = {
    function() return parent:CreateTexture() end,
    function() return parent:CreateTexture({}) end,
    function() return parent:CreateTexture(nil, "ART") end,
  }
  for _, v in ipairs(variants) do
    local ok, tex = pcall(v)
    if ok and type(tex) == "table" then return tex end
  end
  return nil
end

local function MakeLabel(parent, text, font)
  local fs
  local ok, f = pcall(function()
    return parent:CreateFontString(nil, "OVERLAY", font or "GameFontNormal")
  end)
  if ok and type(f) == "table" then fs = f end
  if fs and fs.SetText then
    pcall(function() fs:SetText(text) end)
  end
  return fs
end

-- Icona del libro (UI.ResolveIconPath, confermata in gioco 0.1.18),
-- fallback icona libro generica.
local function IconPathFor(book)
  local item
  if LibreriaTracker and LibreriaTracker.GetBookIDs then
    local ok, i = pcall(LibreriaTracker.GetBookIDs, book)
    if ok then item = i end
  end
  local path
  if LibreriaTracker and LibreriaTracker.UI and LibreriaTracker.UI.ResolveIconPath then
    local ok, p = pcall(LibreriaTracker.UI.ResolveIconPath, item)
    if ok and type(p) == "string" and p ~= "" then path = p end
  end
  if not path then path = "Interface\\Icons\\inv_misc_book_01" end
  return path
end

-- Righe: pool (Delete() e' ASSENTE in questo client — niente eliminazione,
-- solo Show/Hide + ri-attaccatura dei contenuti).
local function GetRow(i)
  local st = rowState[i]
  if st and st.frame then return st end
  local name = "LibreriaTrackerZoneNoticeRow" .. i
  local r
  -- dopo /reload la frame esiste gia' nella UI: la si riusa (stile MapButton)
  local ex = rawget(_G, name)
  if type(ex) == "table" then
    r = ex
  else
    local ok, f = pcall(function()
      return CreateFrame("Frame", name, frame)
    end)
    if not ok or type(f) ~= "table" then return nil end
    r = f
  end
  -- contenuti (una volta per frame, poi solo aggiorno i testi)
  local icon = nil
  local nameFS = MakeLabel(r, "", "GameFontNormal")
  local coordFS = MakeLabel(r, "", "GameFontHighlightSmall")
  local tex = SafeCreateTexture(r)
  if tex then
    pcall(function() tex:SetSize(18, 18) end)
    pcall(function() tex:SetPoint("LEFT", r, "LEFT", 2, 3) end)
    if tex.SetTexture then pcall(function() tex:SetTexture("Interface\\Icons\\inv_misc_book_01") end) end
    icon = tex
  end
  if nameFS and nameFS.SetPoint then
    pcall(function() nameFS:SetPoint("LEFT", r, "LEFT", 24, 0) end)
    if nameFS.SetWidth then pcall(function() nameFS:SetWidth(NAME_W) end) end
  end
  if coordFS and coordFS.SetPoint then
    pcall(function() coordFS:SetPoint("RIGHT", r, "RIGHT", -2, 0) end)
    if coordFS.SetWidth then pcall(function() coordFS:SetWidth(56) end) end
    if coordFS.SetJustifyH then pcall(function() coordFS:SetJustifyH("RIGHT") end) end
  end
  st = { frame = r, icon = icon, nameFS = nameFS, coordFS = coordFS }
  rowState[i] = st
  pool[i] = r
  return st
end

-- 0.1.41: nome su UNA riga sola: SetWidth strettissimo fa andare il testo
-- a capo nel client (screenshot utente 0.1.40). Larghezza generosa (200px)
-- + troncamento manuale oltre NAME_MAX caratteri: nessun dipendenza dal
-- comportamento di wrapping del client.
local function ShortenName(s)
  s = tostring(s or "")
  if #s > NAME_MAX then
    return s:sub(1, NAME_MAX - 3) .. "..."
  end
  return s
end

local function FillRow(i, book)
  local st = GetRow(i)
  if not st then return end
  local r = st.frame
  r:EnableMouse(true)
  pcall(function() r:SetSize(W - 16, ROW_H) end)
  if st.icon and st.icon.SetTexture then
    pcall(function() st.icon:SetTexture(IconPathFor(book)) end)
  end
  if st.nameFS and st.nameFS.SetText then
    pcall(function() st.nameFS:SetText(ShortenName(book.name)) end)
  end
  if st.coordFS and st.coordFS.SetText then
    pcall(function()
      st.coordFS:SetText(("%s, %s"):format(tostring(book.x), tostring(book.y)))
    end)
  end
  -- Click SINISTRO = pin sulla mappa (stesso flusso del click sinistro
  -- sulla lista: Core.OpenBookMap). Il DESTRO NON fa nulla qui:
  -- segnare/consegnare da una notifica sarebbe troppo facile da
  -- sbagliare; per quello ci sono la lista e i comandi.
  r:SetScript("OnMouseDown", function(self, button)
    if not (button == "Left" or button == "LeftButton") then return end
    if LibreriaTracker and LibreriaTracker.OpenBookMap then
      local ok, err = pcall(LibreriaTracker.OpenBookMap, book)
      if not ok and LibreriaTracker and LibreriaTracker.DebugPrint then
        LibreriaTracker.DebugPrint("ZoneNotice riga: " .. tostring(err))
      end
    end
  end)
  r:Show()
end

-- ---------------------------------------------------------------- layout

local function FrameHeight(n)
  return PAD + TITLE_H + n * ROW_H + HINT_H + PAD
end

local function HideNotice()
  for i = 1, #pool do
    pcall(function() pool[i]:Hide() end)
  end
  if frame then
    pcall(function() frame:Hide() end)
    shown = false
  end
end

local function Rebuild(pending)
  if not frame then return end
  pcall(function() frame:SetSize(W, FrameHeight(#pending)) end)
  -- testi che dipendono dalla lingua sticky corrente
  if titleFS and titleFS.SetText then
    pcall(function() titleFS:SetText(LT.t("notice_title")) end)
  end
  if hintFS and hintFS.SetText then
    pcall(function() hintFS:SetText(LT.t("notice_hint", CmdName())) end)
  end
  -- righe in eccesso (da una lista precedente piu' lunga): si nascondono
  -- (Delete() e' assente in questo client)
  for i = #pending + 1, #pool do
    pcall(function() pool[i]:Hide() end)
  end
  local y = -(PAD + TITLE_H)
  for i = 1, #pending do
    FillRow(i, pending[i])
    local st = rowState[i]
    if st and st.frame and st.frame.SetPoint then
      pcall(function()
        st.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, y)
      end)
    end
    y = y - ROW_H
  end
  -- 0.1.41: l'hint sta SOTTO l'ultima riga (y = fondo dell'ultima riga).
  -- Nella 0.1.40 era "y + 14" = DENTRO la riga -> testo sovrapposto al
  -- nome del libro (screenshot utente).
  if hintFS and hintFS.SetPoint then
    pcall(function()
      hintFS:SetPoint("LEFT", frame, "TOPLEFT", 8, y + 2)
    end)
  end
  if frame.Show then pcall(function() frame:Show() end) end
  shown = true
end

-- ------------------------------------------------------------------ logica

-- Valutazione completa (idempotente): mostra/nasconde e ricalcola le righe.
local function Evaluate()
  if not frame then return end
  if not IsEnabled() then
    HideNotice()
    return
  end
  local chain = ChainOf()
  local key = ZoneKeyOf(chain)
  if key == nil then
    HideNotice()
    return
  end
  if dismissed[key] then
    HideNotice()
    return
  end
  local pending = PendingBooks(chain)
  if #pending == 0 then
    HideNotice()
    return
  end
  Rebuild(pending)
end

local function Dismiss()
  local key = ZoneKeyOf(ChainOf())
  if key then dismissed[key] = true end
  HideNotice()
end

-- --------------------------------------------------------------- drag (UI.lua)

local function readOffset()
  if frame and frame.GetPoint then
    local ok, pt, rel, relPoint, xo, yo =
      pcall(function() return frame:GetPoint(1) end)
    if ok and type(xo) == "number" and type(yo) == "number" then
      return xo, yo
    end
  end
  return nil, nil
end

local function leftHeld()
  if type(IsMouseButtonDown) ~= "function" then return nil end
  local ok, r = pcall(IsMouseButtonDown, 1)
  if ok and type(r) == "boolean" then return r end
  local ok2, r2 = pcall(IsMouseButtonDown, "LeftButton")
  if ok2 and type(r2) == "boolean" then return r2 end
  return nil
end

local function stopDrag()
  if dragging ~= true then return end
  dragging = false
  ZN.dragging = false
  -- persiste la posizione (account, LibreriaTrackerDB)
  if LibreriaTrackerDB then
    LibreriaTrackerDB.settings = LibreriaTrackerDB.settings or {}
    LibreriaTrackerDB.settings.zoneNoticePos = { x = dragX, y = dragY }
  end
  if frame and frame.StopMovingOrSizing then
    pcall(function() frame:StopMovingOrSizing() end)
  end
end

-- DRAG MANUALE (0.1.38/39, confermato in gioco): a ogni tick sposta la
-- finestra DEL DELTA del cursore (y verso l'alto = stesso segno).
local function manualTick()
  local held = leftHeld()
  if held == false then stopDrag(); return end
  if type(GetCursorPosition) ~= "function" then stopDrag(); return end
  local okC, cx, cy = pcall(GetCursorPosition)
  if not (okC and type(cx) == "number" and type(cy) == "number") then return end
  if lastCX == nil then lastCX, lastCY = cx, cy; return end
  local dx = cx - lastCX
  local dy = cy - lastCY
  lastCX, lastCY = cx, cy
  if dx == 0 and dy == 0 then return end
  local ox = dragX + dx
  local oy = dragY + dy -- 0.1.39: stesso segno (client: y verso l'alto)
  -- Clamp dentro lo schermo (solo se le API esistono e rispondono)
  local sw, sh, fw, fh
  if UIParent and UIParent.GetWidth and UIParent.GetHeight then
    local okW, w = pcall(function() return UIParent:GetWidth() end)
    local okH, h = pcall(function() return UIParent:GetHeight() end)
    if okW and type(w) == "number" and okH and type(h) == "number" then
      sw, sh = w, h
    end
  end
  if frame and frame.GetWidth and frame.GetHeight then
    local okW, w = pcall(function() return frame:GetWidth() end)
    local okH, h = pcall(function() return frame:GetHeight() end)
    if okW and type(w) == "number" and okH and type(h) == "number" then
      fw, fh = w, h
    end
  end
  if sw and sh and fw and fh then
    local limX = sw / 2 - fw / 2
    local limY = sh / 2 - fh / 2
    if limX > 0 then ox = math.max(-limX, math.min(limX, ox)) end
    if limY > 0 then oy = math.max(-limY, math.min(limY, oy)) end
  end
  dragX, dragY = ox, oy
  if frame and frame.SetPoint then
    pcall(function()
      frame:SetPoint("TOP", UIParent, "TOP", ox, oy)
    end)
  end
end

-- WATCHDOG (pattern UI.lua 0.1.32): ferma il drag dopo 4s anche se
-- OnMouseUp non arriva (rilascio fuori dalla titlebar).
ZN.Watch = function()
  if dragging ~= true then
    dragStart = 0
    return
  end
  local okG, t = pcall(GetTime)
  if okG and type(t) == "number" then
    if dragStart == 0 then dragStart = t end
    if (t - dragStart) >= 4 then
      stopDrag()
      return
    end
  end
  manualTick()
end

-- ------------------------------------------------------------ costruzione

local function Build()
  -- finestra (dopo /reload esiste gia': la si riusa, stile MapButton)
  local ex = rawget(_G, "LibreriaTrackerZoneNotice")
  if type(ex) == "table" then frame = ex end
  if not frame then
    local ok, f = pcall(function()
      return CreateFrame("Frame", "LibreriaTrackerZoneNotice", UIParent)
    end)
    if not ok or type(f) ~= "table" then return end
    frame = f
  end
  if frame.EnableMouse then pcall(function() frame:EnableMouse(true) end) end
  if frame.SetMovable then pcall(function() frame:SetMovable(true) end) end
  if frame.SetFrameLevel then pcall(function() frame:SetFrameLevel(80) end) end
  pcall(function() frame:SetSize(W, FrameHeight(1)) end)
  -- posizione: DB account (se salvata) altrimenti default
  local pos = nil
  if LibreriaTrackerDB and LibreriaTrackerDB.settings then
    pos = LibreriaTrackerDB.settings.zoneNoticePos
  end
  dragX = (pos and type(pos.x) == "number") and pos.x or DEFAULT_X
  dragY = (pos and type(pos.y) == "number") and pos.y or DEFAULT_Y
  pcall(function()
    frame:SetPoint("TOP", UIParent, "TOP", dragX, dragY)
  end)
  -- sfondo (stesso pattern di UI.lua)
  local bg = frame:CreateTexture(nil, "BACKGROUND")
  if bg then
    pcall(function() bg:SetAllPoints(true) end)
    if bg.SetColorTexture then
      pcall(function() bg:SetColorTexture(0.1, 0.14, 0.1, 0.95) end)
    end
  end
  -- barra del titolo (drag) — lascia 26px a destra per la X
  local exBar = rawget(_G, "LibreriaTrackerZoneNoticeBar")
  if type(exBar) == "table" then titlebar = exBar end
  if not titlebar then
    local ok, b = pcall(function()
      return CreateFrame("Frame", "LibreriaTrackerZoneNoticeBar", frame)
    end)
    if ok and type(b) == "table" then titlebar = b end
  end
  if titlebar then
    pcall(function() titlebar:SetSize(W - 26, TITLE_H) end)
    pcall(function() titlebar:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0) end)
    if titlebar.EnableMouse then pcall(function() titlebar:EnableMouse(true) end) end
    titleFS = MakeLabel(titlebar, LT.t("notice_title"), "GameFontHighlightSmall")
    if titleFS and titleFS.SetPoint then
      pcall(function() titleFS:SetPoint("LEFT", titlebar, "LEFT", 8, 0) end)
    end
    -- DRAG sulla barra (stesso pattern di UI.lua 0.1.38/39)
    titlebar:SetScript("OnMouseDown", function(self, button)
      -- 0.1.38: il sinistro arriva come "LeftButton" (confermato in gioco)
      if button ~= "Left" and button ~= "LeftButton" then return end
      if dragging == true then return end
      local held = leftHeld()
      if held == false then return end
      if type(GetCursorPosition) ~= "function" then return end
      local okC, cx, cy = pcall(GetCursorPosition)
      if okC and type(cx) == "number" and type(cy) == "number" then
        local ox, oy = readOffset()
        dragging = true
        ZN.dragging = true
        dragStart = 0
        dragX = ox or dragX
        dragY = oy or dragY
        lastCX, lastCY = cx, cy
      end
    end)
    titlebar:SetScript("OnMouseUp", stopDrag)
    -- OnMouseLeave: RIFIUTATO in questa build (crash 0.1.12/13) — pcall.
    pcall(function()
      titlebar:SetScript("OnMouseLeave", stopDrag)
    end)
  end
  -- pulsante X (chiudi) — pattern UI.lua 0.1.20 (OnMouseDown confermato)
  local exX = rawget(_G, "LibreriaTrackerZoneNoticeX")
  if type(exX) == "table" then closeBtn = exX end
  if not closeBtn then
    local ok, b = pcall(function()
      return CreateFrame("Button", "LibreriaTrackerZoneNoticeX", frame)
    end)
    if ok and type(b) == "table" then closeBtn = b end
  end
  if closeBtn then
    pcall(function() closeBtn:SetSize(20, 18) end)
    pcall(function() closeBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -5) end)
    -- 0.1.42: LA X NON SI VEDEVA IN GIOCO (screenshot utente). La X della
    -- finestra PRINCIPALE (UI.lua, visibile e funzionante) fa due cose che
    -- qui mancavano: font object ESPPLICITI. Copio quel pattern.
    if closeBtn.SetNormalFontObject then
      pcall(function() closeBtn:SetNormalFontObject("GameFontNormalSmall") end)
    end
    if closeBtn.SetHighlightFontObject then
      pcall(function() closeBtn:SetHighlightFontObject("GameFontNormalSmall") end)
    end
    if closeBtn.SetText then pcall(function() closeBtn:SetText("X") end) end
    -- 0.1.42: DOPPIA VIA di rendering: FontString "X" esplicita sul pulsante.
    -- Le FontString in questo client sono SEMPRE visibili (titolo, hint e
    -- nomi delle righe si vedono), quindi anche se il meccanismo di testo
    -- del Button si comportasse diversamente, la X resta visibile.
    -- Nominata -> riusata dopo /reload (stesso pattern di toast/ZoneNotice).
    local exFS = rawget(_G, "LibreriaTrackerZoneNoticeXFS")
    if type(exFS) == "table" then xFS = exFS end
    if not xFS then
      local okF, f = pcall(function()
        return closeBtn:CreateFontString("LibreriaTrackerZoneNoticeXFS", "OVERLAY", "GameFontHighlightSmall")
      end)
      if okF and type(f) == "table" then xFS = f end
    end
    if xFS then
      pcall(function() xFS:SetPoint("CENTER", closeBtn, "CENTER", 0, 0) end)
      pcall(function() xFS:SetText("X") end)
      if xFS.SetTextColor then
        pcall(function() xFS:SetTextColor(1, 0.85, 0.35) end)
      end
    end
    closeBtn:SetScript("OnMouseDown", function()
      Dismiss()
      if LibreriaTracker and LibreriaTracker.UI
        and LibreriaTracker.UI.SetStatusText then
        pcall(function()
          LibreriaTracker.UI.SetStatusText(LT.t("notice_dismissed"), true)
        end)
      end
    end)
  end
  -- hint in fondo (comando on/off), lingua sticky al momento del rebuild
  hintFS = MakeLabel(frame, LT.t("notice_hint", CmdName()), "GameFontHighlightSmall")
  -- watchdog drag sulla finestra (pattern UI.lua)
  pcall(function()
    frame:SetScript("OnUpdate", function() ZN.Watch() end)
  end)
  frame:Hide()
end

-- ---------------------------------------------------------------- eventi

-- ZONE_CHANGED_NEW_AREA / PLAYER_ENTERING_WORLD: bonus se il client li
-- consegna; in pcall (stilo MapButton 0.1.36). Il watchdog sotto copre
-- comunque il cambio di zona anche se l'evento non arriva.
local evtFrame
local okEvt, ef = pcall(function()
  return CreateFrame("Frame", "LibreriaTrackerZoneNoticeEvt")
end)
if okEvt and type(ef) == "table" then
  evtFrame = ef
  ef:SetScript("OnEvent", function(self, event)
    if event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_ENTERING_WORLD" then
      pcall(Evaluate)
    end
  end)
  for _, e in ipairs({ "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }) do
    pcall(function() ef:RegisterEvent(e) end)
  end
end

-- WATCHDOG ZONA: OnUpdate throttled (1s via GetTime). A ogni cambio di
-- catena (chiamata mappe) rivaluta; stesso meccanismo del watchdog del
-- pulsante minimappa (solo API gia' confermate).
local lastKey = nil
local zoneAcc = nil
local zoneWatch
local okZW, zw = pcall(function()
  return CreateFrame("Frame", "LibreriaTrackerZoneNoticeZw")
end)
if okZW and type(zw) == "table" then
  zoneWatch = zw
  zw:SetScript("OnUpdate", function(self, elapsed)
    local now = 0
    if type(GetTime) == "function" then
      local okT, t = pcall(GetTime)
      if okT and type(t) == "number" then now = t end
    end
    if zoneAcc ~= nil and (now - zoneAcc) < 1 then return end
    zoneAcc = now
    local key = ZoneKeyOf(ChainOf())
    if key and key ~= lastKey then
      lastKey = key
      pcall(Evaluate)
    end
  end)
end

-- ------------------------------------------------------------------- init

Build()
HideNotice()

-- -------------------------------------------------------- API pubblica

ZN.frame      = frame
ZN.titlebar   = titlebar
ZN.closeBtn   = closeBtn
ZN.xFS        = xFS      -- 0.1.42: per suite/diag (la X e' VISIBLE)
ZN.hintFS     = hintFS    -- 0.1.41: per la suite (verifica layout hint sotto le righe)
ZN.rows       = rowState  -- 0.1.41: per la suite (verifica testo righe, nome troncato)
ZN.dragging   = false
ZN.dismissed  = dismissed
ZN.IsEnabled  = IsEnabled
ZN.Evaluate   = function() pcall(Evaluate) end
ZN.Refresh    = function() pcall(Evaluate) end
ZN.Dismiss    = function() pcall(Dismiss) end
ZN.ZoneKey    = function() return ZoneKeyOf(ChainOf()) end
ZN.PendingBooks = function() return PendingBooks(ChainOf()) end

ZN.SetEnabled = function(on)
  on = (on == true)
  if LibreriaTrackerDB then
    LibreriaTrackerDB.settings = LibreriaTrackerDB.settings or {}
    LibreriaTrackerDB.settings.zoneNotice = on
  end
  pcall(Evaluate)
  if LibreriaTracker and LibreriaTracker.Print then
    LibreriaTracker.Print(
      LT.t(on and "notice_on" or "notice_off"), 0.55, 0.85, 0.55)
  end
end
