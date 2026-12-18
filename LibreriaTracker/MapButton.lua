-- LibreriaTracker / MapButton.lua  (0.1.36, 0.1.43, 0.1.44)
-- ---------------------------------------------------------------------------
-- Pulsante "Libri" VICINO ALLA MINIMAPPA (richiesta utente 0.1.36):
-- sempre visibile come i pulsanti minimappa standard; click = TOGGLE
-- (apre/chiude la finestra, come /libri vuoto).
--
-- 0.1.43: DRAG-ROTATE (richiesta utente: "come gli altri addon, il bottone
-- ruota attorno alla minimappa e salva la posizione"):
--   * click semplice (sinistro, senza muovere > 6px) = TOGGLE (invariato);
--   * trascina = il bottone RUOTA attorno alla minimappa (resta a 1px dal
--     bordo: raggio = meta' minimappa + 16); rilascio = angolo salvato in
--     LibreriaTrackerDB.settings.mapButtonAngle (resiste a /reload E
--     riavvio) + toast "posizione salvata";
--   * default (mai trascinato): a SINISTRA, come in 0.1.36-0.1.42 (180 gradi);
--   * SOLO Livello A (minimappa): il Livello B resta fisso (fallback);
--   * SOLO se GetCursorPosition esiste (altrimenti: toggle su mousedown,
--     comportamento pre-0.1.43); rilascio anche FUORI dal bottone (tick +
--     IsMouseButtonDown) + cap di 4s; watchdog Sync ri-ancora all'angolo
--     SALVATO (auto-guarigione coerente).
--
-- 0.1.44: SENSIBILITA' DI ROTAZIONE (feedback utente: "ruota
-- correttamente ma ... mi va velocemente nella posizione in alto e in
-- basso, non riesce a calibrare correttamente"):
--   * PRIMA: angolo = atan2 del mouse rispetto al centro stime ->
--     sensibilita' variabile (amplificazione ai "poli" alto/basso +
--     errore di stima del centro al mousedown) = scatti incontrollati;
--   * ORA: rotazione TANGENZIALE (vedi DragTick) — 1px di mouse = 1px di
--     arco sulla circonferenza, in OGNI punto: sensibilita' UNIFORME,
--     movimento radiale = nessuna rotazione (calibrabile ovunque).
--
-- CATENA DI FALLBACK (tutto dentro pcall, stile del progetto):
--   LIVELLO A — MinimapFrame presente: pulsante figlio della minimappa
--               (a sinistra, 30x30, icona + tooltip), mostra/nasconde
--               insieme alla minimappa.  <-- preferito da 0.1.36
--   LIVELLO B — MinimapFrame assente: pulsante accanto alla mappa
--               (MapFrame/WorldMapFrame), visibile solo con la mappa
--               aperta (comportamento 0.1.35).
--   LIVELLO C — nessuna API mappa: nessun pulsante; il diag lo dichiara.
--
-- PROTEZIONE "nascosto ma cliccabile" (requisito utente 0.1.35, valido):
--   * GUARD nel handler: pulsante non visibile OPPURE frame di riferimento
--     (minimappa/mappa) chiuso -> click INERTE.
--   * SYNC attivo su eventi + watchdog OnUpdate throttled: se il pulsante
--     "dovrebbe" essere visibile ma lo e' stato nascosto/mosso, Hide() +
--     EnableMouse(false); ripristino quando il frame di riferimento e'
--     visibile. Il ri-ancoraggio a ogni Sync ripulisce gli spostamenti.
--
-- Dipendenze: Core.lua (Print, DB) e UI.lua (UI.Toggle, SetStatusText) —
-- entrambi gia' caricati prima di questo file nel TOC.
-- ---------------------------------------------------------------------------

LibreriaTracker.MapButton = LibreriaTracker.MapButton or {}
local MB = LibreriaTracker.MapButton

local btn          -- frame pulsante (o nil in Livello C)
local anchorFrame  -- MinimapFrame/Minimap (A) | MapFrame/WorldMapFrame (B) | nil
local anchorName   -- nome globale del frame di riferimento (per il diag)
local mode         -- "A" | "B" | "C"
local lastPress    = 0 -- guard anti-doppio-toggle (GetTime)
local tip          -- GameTooltip dedicato

local ICON_PATH = "Interface\\Icons\\inv_misc_book_01"

-- ------------------------------------------------------------- 0.1.43: DRAG-ROTATE

local DEFAULT_ANGLE = 180  -- a sinistra (come pre-0.1.43: LEFT, -16)

-- Angolo corrente (gradi: 0=destra, 90=alto, 180=sinistra, 270=basso;
-- y della schermata WoW cresce verso l'alto, verificato 0.1.39).
local currentAngle = DEFAULT_ANGLE

local function LoadAngle()
  local db = LibreriaTrackerDB
  local a = db and db.settings and db.settings.mapButtonAngle
  if type(a) == "number" and a >= 0 and a < 360 then return a end
  return DEFAULT_ANGLE
end

local function SaveAngle(a)
  if LibreriaTrackerDB then
    LibreriaTrackerDB.settings = LibreriaTrackerDB.settings or {}
    LibreriaTrackerDB.settings.mapButtonAngle = a
  end
end

-- Raggio di rotazione: meta' della minimappa + 16 (stesso offset -16 di
-- 0.1.36, il bottone resta 1px fuori dal bordo). GetWidth/GetHeight sono
-- CONFIRMED nel client 12.x; fallback 96 se non leggibili.
local function Radius()
  if anchorFrame and type(anchorFrame.GetWidth) == "function" then
    local ok, w, h = pcall(function()
      return anchorFrame:GetWidth(), anchorFrame:GetHeight()
    end)
    if ok and type(w) == "number" and type(h) == "number" and w > 0 and h > 0 then
      return math.min(w, h) / 2 + 16
    end
  end
  return 96
end

-- Ancoramento all'angolo: CENTER del bottone = CENTER minimappa + raggio.
local function AnchorAt(angleDeg)
  currentAngle = angleDeg
  if not (btn and btn.SetPoint and anchorFrame) then return end
  local r = Radius()
  local rad = math.rad(angleDeg)
  pcall(function()
    btn:SetPoint("CENTER", anchorFrame, "CENTER",
      r * math.cos(rad), r * math.sin(rad))
  end)
end

-- Cursore (GetCursorPosition: CONFIRMED in gioco dal 0.1.39, drag finestra).
local function CursorXY()
  if type(GetCursorPosition) ~= "function" then return nil, nil end
  local ok, x, y = pcall(GetCursorPosition)
  if ok and type(x) == "number" and type(y) == "number" then return x, y end
  return nil, nil
end

-- Sinistro premuto? true/false (risoluto) | nil (API non risolutiva ->
-- il rilascio resta coperto da OnMouseUp/OnClick + cap 4s).
local function LeftHeld()
  if type(IsMouseButtonDown) ~= "function" then return nil end
  local ok, r = pcall(IsMouseButtonDown, 1)
  if ok and type(r) == "boolean" then return r end
  local ok2, r2 = pcall(IsMouseButtonDown, "LeftButton")
  if ok2 and type(r2) == "boolean" then return r2 end
  return nil
end

-- Stato drag: nil (idle) | { state = "pending"|"dragging", ... }
local drag = nil

-- Toast (canale affidabile in questo client; export 0.1.43 di Core.lua).
local function BtnToast(text)
  if LibreriaTracker and LibreriaTracker.Toast then
    pcall(LibreriaTracker.Toast, text)
  end
end

local function Now()
  if type(GetTime) == "function" then
    local ok, v = pcall(GetTime)
    if ok and type(v) == "number" then return v end
  end
  return 0
end

-- ------------------------------------------------------------- Utility

local function IsEnabled()
  local db = LibreriaTrackerDB
  if not (db and db.settings) then return true end
  -- default ON: disabilitato solo se esplicitamente false
  return db.settings.mapButton ~= false
end

-- Il frame di riferimento e' "aperto"? true = si', false = no, nil = sconosciuto
local function AnchorVisible()
  if anchorFrame and anchorFrame.IsShown then
    local ok, v = pcall(function() return anchorFrame:IsShown() end)
    if ok then return v == true end
  end
  return nil
end

-- Re-ancoraggio (auto-guarigione se un altro addon ha spostato i frame).
-- 0.1.43: Livello A = angolo SALVATO (non piu' fisso a sinistra), cosi'
-- l'auto-guarigione e' coerente con la posizione scelta dall'utente.
local function ReAnchor(b)
  if not (anchorFrame and b.SetPoint) then return end
  if mode == "A" then
    local r = Radius()
    local rad = math.rad(currentAngle)
    pcall(function()
      b:SetPoint("CENTER", anchorFrame, "CENTER",
        r * math.cos(rad), r * math.sin(rad))
    end)
  else
    -- mappa: a destra del frame, in alto
    pcall(function() b:SetPoint("TOPLEFT", anchorFrame, "TOPRIGHT", 10, 0) end)
  end
end

-- ----------------------------------------------------- Visibilita' (SYNC)

-- Allinea la visibilita' del pulsante allo stato (abilitato x frame
-- di riferimento aperto). Chiamata dagli eventi e dal watchdog. Idempotente.
local function Sync()
  if not btn then return end
  local on = IsEnabled()
  local av = AnchorVisible()
  local show
  if not on then
    show = false
  elseif av == false then
    show = false
  elseif mode == "B" and av == nil then
    -- Livello B senza mapFrame verificabile: piu' sicuro tenerlo nascosto.
    show = false
  else
    show = true
  end
  if show then
    btn:Show()
    if btn.EnableMouse then pcall(function() btn:EnableMouse(true) end) end
    ReAnchor(btn)
  else
    btn:Hide()
    if btn.EnableMouse then pcall(function() btn:EnableMouse(false) end) end
  end
end

-- ------------------------------------------------------------- Click / Drag

-- Toggle della finestra (come /libri vuoto) con le guard complete.
-- Usato per: click semplice (finale di press), bottoni non-sinistri e
-- client senza GetCursorPosition (degrado = comportamento pre-0.1.43).
local function DoToggle(self, button)
  -- GUARD 1: disabilitato da configurazione -> inerte
  if not IsEnabled() then return end
  -- GUARD 2: pulsante NON visibile (nascosto da addon esterno) -> click
  --          INERTE (requisito 0.1.35).
  if self and self.IsShown then
    local ok, v = pcall(function() return self:IsShown() end)
    if ok and v ~= true then
      if LibreriaTracker and LibreriaTracker.DebugPrint then
        LibreriaTracker.DebugPrint("MapBtn: click su pulsante nascosto -> inerte")
      end
      return
    end
  end
  -- GUARD 3: frame di riferimento (minimappa/mappa) chiuso -> inerte
  local av = AnchorVisible()
  if av == false then
    if LibreriaTracker and LibreriaTracker.DebugPrint then
      LibreriaTracker.DebugPrint("MapBtn: click con frame mappa/minimappa chiuso -> inerte")
    end
    return
  end
  -- GUARD 4: anti-doppio-toggle (stessa press, due eventi)
  local now = Now()
  if now > 0 then
    if now - lastPress < 0.5 then return end
    lastPress = now
  end
  -- Feedback VISIBLE nella finestra (canale affidabile, 0.1.17+)
  if LibreriaTracker.UI and LibreriaTracker.UI.SetStatusText then
    pcall(function()
      LibreriaTracker.UI.SetStatusText(LT.t("mapbtn_probe", tostring(button)), true)
    end)
  end
  -- Azione: TOGGLE della finestra (come /libri vuoto)
  if LibreriaTracker.UI and LibreriaTracker.UI.Toggle then
    pcall(function() LibreriaTracker.UI.Toggle() end)
  end
end

-- 0.1.43: FINALIZE del press:
--   * drag attivo  -> salva l'angolo (già salvato a ogni tick) + toast;
--   * solo press   -> era un CLICK semplice: toggle della finestra.
local function Finalize()
  local d = drag
  drag = nil
  if not d then return end
  if d.state == "dragging" then
    SaveAngle(currentAngle)
    if LibreriaTracker and LibreriaTracker.DebugPrint then
      LibreriaTracker.DebugPrint("MapBtn: posizione salvata ("
        .. string.format("%.1f", currentAngle) .. " gradi)")
    end
    BtnToast(LT.t("toast_mapbtn_saved"))
  else
    -- "pending": nessun movimento oltre la soglia -> click
    DoToggle(btn, "LeftButton")
  end
end

-- OnMouseDown (sinistro): avvia il press (non ancora click: il toggle
-- succede al RILASCIO, cosi' il trascinamento non apre la finestra).
local function OnDown(self, button)
  -- Guadagni di 0.1.35/36: non visibile / minimappa chiusa -> inerte
  if not IsEnabled() then return end
  if self and self.IsShown then
    local ok, v = pcall(function() return self:IsShown() end)
    if ok and v ~= true then return end
  end
  if AnchorVisible() == false then return end
  -- Bottoni non-sinistri: comportamento pre-0.1.43 (toggle immediato).
  if button ~= "LeftButton" and button ~= "Left" then
    DoToggle(self, button)
    return
  end
  -- 0.1.43: la rotazione esiste SOLO sul Livello A (minimappa).
  -- Livello B (bottone accanto alla grande mappa) resta fisso, come oggi.
  if mode ~= "A" then
    DoToggle(self, button)
    return
  end
  local sx, sy = CursorXY()
  if not (sx and sy) then
    -- Nessun cursore leggibile: drag impossibile -> toggle immediato
    -- (comportamento 0.1.36-0.1.42, nessun regresso).
    DoToggle(self, button)
    return
  end
  -- px/py = posizione del cursore all'ultimo tick: la rotazione usa il
  -- DELTA tra tick (niente centro stimate, niente atan: veda' DragTick).
  drag = {
    state = "pending",
    sx = sx, sy = sy, -- posizione iniziale (soglia click/drag)
    px = sx, py = sy, -- ultimo tick (delta di rotazione)
    acc = 0,
  }
end

-- OnMouseUp (sinistro): rilascia (click o fine-drag).
local function OnUp(self, button)
  if drag and (button == "LeftButton" or button == "Left") then
    Finalize()
  end
end

-- OnClick: nel client standard arriva DOPO OnMouseUp -> se il press e'
-- gia' stato finalizzato, il guard anti-doppio-toggle (0.5s) lo scarta;
-- se invece questo client NON consegna OnMouseUp, OnClick e' il segnale
-- di rilascio (finalizza il press pendente).
local function OnClick(self, button)
  if drag then
    Finalize()
    return
  end
  -- Press gia' finalizzata (stessa press): scartata dal guard 4.
  -- Oppure: client che consegna SOLO OnClick -> click normale.
  DoToggle(self, button)
end

-- Tick del drag (dedicato, senza throttle: rotazione fluida).
-- Chiamato da OnUpdate; no-op immediato se non c'e' press/drag attivo.
local DRAG_THRESHOLD_PX = 6  -- sotto questa soglia = click, non drag
local DRAG_MAX_SECONDS = 4  -- cap di sicurezza (pattern watchdog 0.1.39)

local function DragTick(elapsed)
  local d = drag
  if not d then return end
  d.acc = d.acc + (elapsed or 0)
  if d.acc >= DRAG_MAX_SECONDS then
    Finalize()
    return
  end
  local held = LeftHeld()
  if held == false then
    Finalize()
    return
  end
  local cx, cy = CursorXY()
  if not (cx and cy) then return end
  if d.state == "pending" then
    local dx, dy = cx - d.sx, cy - d.sy
    if (dx * dx + dy * dy) < (DRAG_THRESHOLD_PX * DRAG_THRESHOLD_PX) then
      d.px, d.py = cx, cy  -- segue il mouse: il delta resta "piccolo"
      return  -- ancora sotto la soglia: resta un potenziale click
    end
    d.state = "dragging"
  end
  -- ROTAZIONE TANGENZIALE (sensibilita' UNIFORME: 1px di mouse = 1px di
  -- arco sulla circonferenza, in OGNI punto):
  --   * solo la componente del movimento PERPENDICOLARE al raggio ruota
  --     il bottone (t = (-sin, cos) dell'angolo corrente);
  --   * la componente radiale non fa niente (niente "scatti");
  --   * niente atan/centro stimate => nessuna sensibilita' variabile:
  --     il difetto "veloce in alto/basso" (angolo assoluto) e' eliminato.
  -- (y del cursore in questo client cresce verso l'ALTO, verificato 0.1.39
  --  col drag finestra: i delta sono gia' in coordinate UI, nessuna inversione.)
  local dfx, dfy = cx - d.px, cy - d.py
  d.px, d.py = cx, cy
  local t = math.rad(currentAngle)
  local s = dfx * (-math.sin(t)) + dfy * math.cos(t)
  if s == 0 then return end
  local a = (currentAngle + math.deg(s / Radius())) % 360
  AnchorAt(a)
  SaveAngle(a)  -- salvataggio live: resiste anche a un crash a meta' drag
end

-- ------------------------------------------------------- Costruzione

-- Texture robusta (stesso pattern di UI.lua: SafeCreateTexture).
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

-- Icona. Se il template fornisce .Icon la usa; altrimenti crea la texture.
local function SetupIcon(b, size)
  local icon = rawget(b, "Icon")
  if icon and icon.SetTexture then
    pcall(function() icon:SetTexture(ICON_PATH) end)
    return
  end
  local tex = SafeCreateTexture(b)
  if tex then
    pcall(function() tex:SetSize(size, size) end)
    pcall(function() tex:SetPoint("CENTER", b, "CENTER", 0, 0) end)
    if tex.SetTexture then pcall(function() tex:SetTexture(ICON_PATH) end) end
  end
end

-- Label (solo Livello B: il bottone minimappa e' icon-only, come gli
-- standard). Se il template fornisce .Text la usa; altrimenti FontString.
local function SetupLabel(b)
  local label = LT.t("mapbtn_label")
  local text = rawget(b, "Text")
  if text and text.SetText then
    pcall(function() text:SetText(label) end)
    return
  end
  if b.CreateFontString then
    local fs
    local ok, f = pcall(function()
      return b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    end)
    if ok and type(f) == "table" then fs = f end
    if fs and fs.SetText then
      pcall(function() fs:SetPoint("LEFT", b, "LEFT", 28, 0) end)
      pcall(function() fs:SetText(label) end)
    end
  end
end

-- Tooltip (stesso pattern delle righe in UI.lua: GameTooltip dedicato).
local function AttachTip(b)
  local t
  local ok, f = pcall(function()
    return CreateFrame("GameTooltip", "LibreriaTrackerMapBtnTip", UIParent, "GameTooltipTemplate")
  end)
  if ok and type(f) == "table" then t = f end
  tip = t
  if not t then return end
  b:SetScript("OnEnter", function(self)
    if not tip then return end
    pcall(function()
      tip:SetOwner(self, "ANCHOR_RIGHT")
      tip:AddLine(LT.t("mapbtn_tooltip"))
      tip:Show()
    end)
  end)
  -- OnLeave: in questa build il nome "OnMouseLeave" e' RIFIUTATO; "OnLeave"
  -- e' quello standard delle righe — se rifiutata, pcall scarta senza crash.
  pcall(function()
    b:SetScript("OnLeave", function()
      if tip then pcall(function() tip:Hide() end) end
    end)
  end)
end

-- Script di click + drag (0.1.43).
local function AttachScripts(b)
  b:SetScript("OnMouseDown", function(self, button) OnDown(self, button) end)
  b:SetScript("OnMouseUp",   function(self, button) OnUp(self, button) end)
  b:SetScript("OnClick",     function(self, button) OnClick(self, button) end)
end

local function FindMinimap()
  -- 0.1.37: piu' nomi possibili del frame minimappa (varia per client):
  -- MinimapFrame (old/classic), Minimap (retail moderna), MinimapCluster.
  for _, name in ipairs({ "MinimapFrame", "Minimap", "MinimapCluster" }) do
    local f = _G[name]
    if type(f) == "table" and f.IsShown then return f, name end
  end
  return nil, nil
end

local function FindMapFrame()
  for _, name in ipairs({ "MapFrame", "WorldMapFrame" }) do
    local f = _G[name]
    if type(f) == "table" and f.IsShown then return f, name end
  end
  return nil, nil
end

-- Costruisce il pulsante seguendo la catena A -> B -> C.
local function Build()
  -- LIVELLO A (preferito 0.1.36): minimappa
  local mm, mmName = FindMinimap()
  if mm then
    local ok, b = pcall(CreateFrame, "Button", "LibreriaTrackerMapButton", mm)
    if ok and type(b) == "table" then
      mode = "A"
      anchorFrame = mm
      anchorName = mmName
      pcall(function() b:SetSize(30, 30) end)
      if b.SetFrameLevel then
        local lv = 0
        if mm.GetFrameLevel then
          local okL, v = pcall(function() return mm:GetFrameLevel() end)
          if okL and type(v) == "number" then lv = v end
        end
        pcall(function() b:SetFrameLevel(lv + 1) end)
      end
      SetupIcon(b, 26)
      AttachScripts(b)
      AttachTip(b)
      ReAnchor(b)
      return b
    end
  end
  -- LIVELLO B (0.1.35): accanto alla mappa
  local mf, mfName = FindMapFrame()
  if mf then
    local ok, b = pcall(CreateFrame, "Button", "LibreriaTrackerMapButton", UIParent)
    if ok and type(b) == "table" then
      mode = "B"
      anchorFrame = mf
      anchorName = mfName
      pcall(function() b:SetSize(64, 26) end)
      if b.SetFrameLevel then pcall(function() b:SetFrameLevel(80) end) end
      SetupIcon(b, 24)
      SetupLabel(b)
      AttachScripts(b)
      AttachTip(b)
      return b
    end
  end
  -- LIVELLO C: nessuna API mappa
  mode = "C"
  anchorName = nil
  return nil
end

-- ------------------------------------------------------------ Init

-- 0.1.43: angolo salvato (resiste a /reload e riavvio); default 180.
currentAngle = LoadAngle()

-- "gia' costruito" (dopo /reload la finestra esiste gia' nella UI):
-- se il frame nominato esiste, lo riuso e gli ri-attacco gli script.
local existing = _G["LibreriaTrackerMapButton"]
if type(existing) == "table" then
  btn = existing
  if not mode then mode = "A" end
  anchorFrame = anchorFrame or FindMinimap() or FindMapFrame()
  AttachScripts(existing)
  AttachTip(existing)
else
  btn = Build()
  if not mode then mode = "C" end
end

-- Eventi mappa (Livello B; in A il watchdog basta): MAP_UPDATE e simili.
local evtFrame
local okEvt, ef = pcall(function()
  return CreateFrame("Frame", "LibreriaTrackerMapBtnEvt")
end)
if okEvt and type(ef) == "table" then
  evtFrame = ef
  ef:SetScript("OnEvent", function() Sync() end)
  for _, e in ipairs({ "MAP_UPDATE", "MAP_OPEN", "MAP_CLOSED" }) do
    pcall(function() ef:RegisterEvent(e) end)
  end
end

-- Watchdog OnUpdate throttled (0.25s): tiene sincronizzata la visibilita'
-- e il re-ancoraggio anche se un altro addon muove/nasconde i frame
-- (stesso pattern del DragWatch di UI.lua).
local watcher
local okW, wf = pcall(function()
  return CreateFrame("Frame", "LibreriaTrackerMapBtnWatch")
end)
if okW and type(wf) == "table" then
  watcher = wf
  local acc = 0
  wf:SetScript("OnUpdate", function(self, elapsed)
    acc = acc + (elapsed or 0)
    if acc < 0.25 then return end
    acc = 0
    pcall(Sync)
  end)
end

-- 0.1.43: tick del drag-rotate (dedicato, NO throttle: rotazione fluida).
-- No-op immediato quando non c'e' press/drag attivo (costo ~0).
-- Rilascio anche FUORI dal bottone: OnUpdate legge IsMouseButtonDown(1)
-- (stesso meccanismo del drag finestra, validato in gioco 0.1.39) + cap 4s.
local dragTicker
local okD, df = pcall(function()
  return CreateFrame("Frame", "LibreriaTrackerMapBtnDragTick")
end)
if okD and type(df) == "table" then
  dragTicker = df
  df:SetScript("OnUpdate", function(self, elapsed)
    pcall(DragTick, elapsed or 0)
  end)
end

-- Stato iniziale
pcall(Sync)

-- -------------------------------------------------------- API pubblica

MB.btn          = btn
MB.mode         = mode
MB.AnchorName   = function() return anchorName end
MB.IsEnabled    = IsEnabled
MB.Sync         = Sync
MB.AnchorVisible = AnchorVisible

-- 0.1.43: drag-rotate (per /libri diag + suite di test).
MB.Angle    = function() return currentAngle end
MB.Radius   = function() return Radius() end
MB.DragState = function()
  if not drag then return nil end
  return drag.state
end
MB.SetAngle = function(a)
  if type(a) ~= "number" or a < 0 or a >= 360 then return false end
  if mode ~= "A" then return false end  -- solo Livello A e' ruotabile
  AnchorAt(a)
  SaveAngle(a)
  return true
end

MB.SetEnabled = function(on)
  on = (on == true)
  if LibreriaTrackerDB then
    LibreriaTrackerDB.settings = LibreriaTrackerDB.settings or {}
    LibreriaTrackerDB.settings.mapButton = on
  end
  pcall(Sync)
  if LibreriaTracker and LibreriaTracker.Print then
    LibreriaTracker.Print(LT.t(on and "mapbtn_on" or "mapbtn_off"), 0.55, 0.85, 0.55)
  end
end

-- Sonde per /libri diag (esposte per il self-test di Commands.lua).
MB.Mode        = function() return mode end
MB.BtnIsShown  = function()
  if not btn then return nil end
  local ok, v = pcall(function() return btn:IsShown() end)
  if not ok then return nil end
  return v == true
end
MB.MapVisible  = AnchorVisible -- alias di compatibilita' (0.1.35)
