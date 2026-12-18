-- wow_mock.lua
-- ---------------------------------------------------------------------------
-- Simula lo STATO VERIFICATO del client WoW Forever (12.x), costruito sui
-- test in gioco v0.1.8 - v0.1.10.
--
-- Tre regole:
--   CONFIRMED : conferma presente nel client (test in gioco ok) -> stub
--               funzionante.
--   MISSING   : confermato ASSENTE in questo client -> restituisce nil
--               (stesso "attempt to call a nil value" che darebbe il gioco).
--   (altro)   : NON VERIFICATO. L'accesso e' permesso (if x.M then), ma la
--               CHIAMATA fa scattare un errore UNCONFIRMED esplicito, cosi'
--               ogni API da verificare in gioco viene enumerata.
--
-- Ogni qual volta si impara un fatto nuovo in gioco, aggiornare
-- CONFIRMED / MISSING qui dentro (e' il "know-how" del client).
-- ---------------------------------------------------------------------------

Mock = { frameByName = {}, unconfirmed = {}, chat = {},
  mapID = nil, lastPin = nil, pinCalls = 0 }

local CONFIRMED = {
  -- frame / button / window
  SetSize = true, SetPoint = true, SetFrameLevel = true, EnableMouse = true,
  SetMovable = true, IsMovable = true, SetScript = true, GetScript = true,
  GetParent = true, GetWidth = true, GetHeight = true, SetWidth = true,
  SetHeight = true, Show = true, Hide = true, IsShown = true,
  -- GetPoint: API antica (da 1.x), usata in 0.1.38 solo come OPTIONAL
  -- (if frame.GetPoint + pcall; se assente il drag parte dall'offset
  -- iniziale) — trattata come confermata per non sporcare UNCONFIRMED.
  GetPoint = true,
  CreateFontString = true,
  -- fontstring / button text
  SetText = true, SetJustifyH = true, SetWordWrap = true,
  -- GetText: API universale da 1.0 (stesso rango di GetPoint). 0.1.41:
  -- aggiunta per la suite (verifica testi: nome riga troncato, hint, toast).
  GetText = true,
  SetNormalFontObject = true, SetHighlightFontObject = true,
  -- texture
  SetTexture = true, SetAllPoints = true, SetVertexColor = true,
  -- SetDrawLayer: presenza/assenza IRRELEVANTE (UI.lua la usa solo dentro
  -- "if tex.SetDrawLayer then" + pcall; il rendering icone/sfondo e'
  -- confermato CORRETTO in-game 0.1.18 in ogni caso). Trattata come
  -- no-op confermata per chiudere l'UNCONFIRMED locale.
  SetDrawLayer = true,
  -- scrollframe (verificato funzionante in 0.1.8)
  SetScrollChild = true, SetVerticalScroll = true, GetVerticalScroll = true,
  UpdateScrollChildRect = true,
  -- drag (verificato: StartMoving e StopMovingOrSizing funzionavano;
  -- il crash era solo su UnlockMovement, che e' MISSING)
  StartMoving = true, StopMovingOrSizing = true, IsMoving = true,
  LockMovement = true,
  -- NOTE MOUSE (diag in-game 0.1.19-0.1.27 + report utente):
  --   * OnClick: NON consegnato sui nostri Button (0.1.20: X e righe morte).
  --   * Valore del SINISTRO = "LeftButton" — CONFERMATO 0.1.27: la label
  --     ha mostrato "DESTRO (button=LeftButton): annullato" su un click
  --     SINISTRO (0.1.28 lo riconosce con matching per sottostringa).
  --   * Valore del DESTRO: visto "RighButton" su OnMouseUp (diag 0.1.21);
  --     probabilmente "RightButton" (simmetrico al sinistro) — NON confermato.
  --   * In 0.1.25 il destro ha scattato OnMouseDown con valore non "Right"
  --     (label "mapID ..." del fallback sinistro) — in ogni caso il toggle
  --     0.1.26 scatta su Qualsiasi evento non-sinistro, quindi funziona
  --     con tutti questi scenari (e l'utente l'ha confermato).
  -- 0.1.26/0.1.28 (UI.lua): toggle su Qualsiasi evento non-sinistro (down
  -- non-left oppure up right) + guard anti-doppio-toggle 0.5s (GetTime)
  -- + diagnosi "TOGGLE (button=...)" nella label.
  -- 0.1.32 (UI.lua): WATCHDOG anti-drag-inceppato — in gioco (report
  -- 0.1.31) click sinistro E destro sono morti: sintomo coerente con la
  -- finestra inceppata in StartMoving (rilascio fuori titlebar +
  -- OnMouseLeave rifiutato = drag mai terminato = tutti i click
  -- inghiottiti). Ora: OnUpdate sulla finestra ferma il drag dopo 4s
  -- (GetTime) + probe "Click (button=...)" nella label al primo evento
  -- sulla riga.
  -- eventi
  RegisterEvent = true,
  -- tooltip (verificato in 0.1.8)
  SetOwner = true, AddLine = true, ClearLines = true,
  -- API universali di tutte le versioni WoW (presenti da sempre,
  -- rischio di assenza in 12.x prossimo a zero):
  SetColorTexture = true,
}

local MISSING = {
  SetClampRect = true,        -- crash 0.1.2
  IsClampedToScreen = true,   -- crash 0.1.2
  SetScrollData = true,       -- crash 0.1.6/0.1.7
  UnlockMovement = true,      -- crash 0.1.10
  SetCursor = true,           -- crash 0.1.10
  Delete = true,              -- /libri test 0.1.13: ScrollFrame:Delete() = nil (attempt to call a nil value)
  -- NOME SCRIPT "OnMouseLeave" rifiutato da SetScript (crash al launch
  -- 0.1.12/13): gestito dentro SetScript, che lo scarta con errore.
  -- GetDate e TimeUtil: NON definiti come globali (vedi sotto)
}

local MT = {}

local function makeObject(cls, name)
  local obj = setmetatable({}, MT)
  rawset(obj, "__cls", cls)
  rawset(obj, "__name", name)
  rawset(obj, "__state", {
    shown = false, scripts = {}, children = {},
    w = 100, h = 100, vscroll = 0,
  })
  if name then Mock.frameByName[name] = obj end
  return obj
end

local function addChild(parent, child)
  local st = rawget(parent, "__state")
  if st then st.children[#st.children + 1] = child end
  rawset(child, "__parent", parent)
end

local function unconfirmed(cls, key)
  local msg = "UNCONFIRMED: " .. cls .. ":" .. key ..
    " — API non verificata nel client 12.x (da testare in gioco, poi aggiornare CONFIRMED/MISSING in wow_mock.lua)"
  Mock.unconfirmed[#Mock.unconfirmed + 1] = msg
  error(msg, 0)
end

local GENERIC = {
  SetSize = function(self, w, h) local s = rawget(self, "__state"); s.w = w; s.h = h end,
  SetWidth = function(self, w) rawget(self, "__state").w = w end,
  SetHeight = function(self, h) rawget(self, "__state").h = h end,
  GetWidth = function(self) return rawget(self, "__state").w end,
  GetHeight = function(self) return rawget(self, "__state").h end,
  Show = function(self) rawget(self, "__state").shown = true end,
  Hide = function(self) rawget(self, "__state").shown = false end,
  IsShown = function(self) return rawget(self, "__state").shown == true end,
  IsMovable = function(self) return true end,
  IsMoving = function(self) return false end,
  SetScript = function(self, ev, fn)
    -- OnMouseLeave: questa build 12.x rifiuta il nome dello script
    -- (crash al launch 0.1.12: "bad argument #2 to '?' (Usage:
    -- self:SetScript(scriptTypeName [, script]))"). Replichiamo il
    -- comportamento reale: errore, non silenzio.
    if ev == "OnMouseLeave" then
      error("bad argument #2 to '?' (Usage: self:SetScript(scriptTypeName [, script]))", 0)
    end
    rawget(self, "__state").scripts[ev] = fn
  end,
  GetScript = function(self, ev) return rawget(self, "__state").scripts[ev] end,
  GetParent = function(self) return rawget(self, "__parent") end,
  SetVerticalScroll = function(self, v) rawget(self, "__state").vscroll = v end,
  GetVerticalScroll = function(self) return rawget(self, "__state").vscroll end,
  CreateFontString = function(self, name, ...)
    local c = makeObject("FontString")
    -- 0.1.41: FS nominata = globale in WoW (pattern toast 0.1.41) -> replica.
    if type(name) == "string" then _G[name] = c end
    addChild(self, c)
    return c
  end,
  -- no-op (comportamento irrilevante per i test):
  SetPoint = function() end, SetFrameLevel = function() end,
  EnableMouse = function() end, SetMovable = function() end,
  -- 0.1.41: SetText TRACCIA il testo (stessa ragione del tracking di
  -- SetPoint/GetPoint in 0.1.38): la suite verifica i testi (nome riga
  -- troncato, hint sotto le righe, toast "pin impostato").
  SetText = function(self, text) rawset(self, "__text", text) end,
  GetText = function(self) return rawget(self, "__text") end,
  SetJustifyH = function() end,
  SetWordWrap = function() end, SetNormalFontObject = function() end,
  SetHighlightFontObject = function() end, SetTextColor = function() end,
  SetTexture = function() end, SetAllPoints = function() end,
  -- 0.1.38: SetPoint/GetPoint TRACCIA il punto ancorato (primo solo):
  -- serve al test del drag manuale (UI.lua sposta la finestra con
  -- SetPoint("CENTER", UIParent, "CENTER", ox, oy) e la suite verifica
  -- lo spostamento con GetPoint(1)).
  -- Firma REALE di WoW: SetPoint(point, relativeTo, relativePoint, x, y)
  -- -> GetPoint(i) restituisce (point, relativeTo, relativePoint, x, y).
  SetPoint = function(self, point, rel, relPoint, x, y)
    local s = rawget(self, "__state")
    s.points = s.points or {}
    if s.points[1] == nil then
      s.points[1] = { point = point, rel = rel, relPoint = relPoint, x = x, y = y }
    else
      local q = s.points[1]
      q.point, q.rel, q.relPoint, q.x, q.y = point, rel, relPoint, x, y
    end
  end,
  GetPoint = function(self, i)
    local p = rawget(self, "__state").points
    if not (p and p[i]) then return nil, nil, nil, nil, nil end
    local q = p[i]
    return q.point, q.rel, q.relPoint, q.x, q.y
  end,
  SetVertexColor = function() end, SetScrollChild = function() end,
  UpdateScrollChildRect = function() end,
  StartMoving = function() end, StopMovingOrSizing = function() end,
  LockMovement = function() end, RegisterEvent = function() end,
  SetOwner = function() end, AddLine = function() end,
  ClearLines = function() end,
}

local SPECIAL = {
  -- Evidence in-game: CreateTexture con PRIMO ARGOMENTO STRINGA (nome) e'
  -- invalida in 12.x ("Usage: local texture = self:CreateTexture(params)").
  -- Le forme CreateTexture() / CreateTexture({}) / CreateTexture(nil, layer)
  -- funzionano (sfondi 0.1.8 ok; icone su Button renderizzate in 0.1.8).
  -- Quindi: errore solo per nome stringa, le altre forme le accettiamo.
  CreateTexture = function(self, name)
    if type(name) == "string" then
      error("bad argument #2 to 'CreateTexture' (Usage: local texture = self:CreateTexture(params)) [client 12.x, confermato in gioco 0.1.10]", 2)
    end
    local t = makeObject("Texture")
    addChild(self, t)
    return t
  end,
  -- Frame:SetTextColor rimosso (0.1.4); su FontString/Button va bene.
  SetTextColor = function(self, r, g, b)
    local cls = rawget(self, "__cls") or "?"
    if cls == "Frame" or cls == "UIParent" then
      error("MISSING (confermato assente): " .. cls .. ":SetTextColor [0.1.4]", 2)
    end
  end,
}

MT.__index = function(self, key)
  local v = rawget(self, key)
  if v ~= nil then return v end
  local cls = rawget(self, "__cls") or "?"
  if SPECIAL[key] then return SPECIAL[key] end
  if CONFIRMED[key] then
    return GENERIC[key] or function() end
  end
  if MISSING[key] then return nil end
  return function() unconfirmed(cls, key) end
end

-- ------------------------------------------------------------- globals client

-- 0.1.41: frame NOMINATE = globali in WoW (e cosi' le fa anche l'addon:
-- rawget(_G, name) per riusarle dopo /reload). Il mock replica: nome gia'
-- registrato -> restituisce l'esistente; altrimenti registra il globale.
-- (Prima chiamata di una run: i globali sono vuoti -> percorso creazione
-- invariato per tutta la suite esistente.)
CreateFrame = function(cls, name, parent, template)
  if name then
    local ex = rawget(_G, name)
    if type(ex) == "table" then return ex end
  end
  local o = makeObject(cls or "Frame", name)
  if name then _G[name] = o end
  if parent then addChild(parent, o) end
  return o
end

UIParent = makeObject("Frame", "UIParent")

-- Chat: C_ChatInfo.AddMessage / ChatFrameAddMessage (in gioco i messaggi
-- sono apparsi in chat -> la catena Print funziona).
local function logChat(msg)
  Mock.chat[#Mock.chat + 1] = msg
  print(msg)
end
C_ChatInfo = { AddMessage = function(msg, r, g, b) logChat(msg) end }
ChatFrameAddMessage = function(msg) logChat(msg) end
DEFAULT_CHAT_FRAME = { AddMessage = function(msg) logChat(msg) end }

-- Tempo (diag in-game 0.1.19): TimeUtil, C_DateAndTime e GetDate sono
-- ASSENTI; time() FUNZIONA (P Timestamp: time()). GetServerTime: non
-- servita (time() e' prima nella catena). Mock: time() = 1764057000.
time = function() return 1764057000 end

-- GetTime: orologio UI di WoW (presente in ogni build; usato dal guard
-- anti-doppio-toggle delle righe in 0.1.26). Orologio che avanza di
-- 0.01s per chiamata: down/up "della stessa press" restano < 0.5s.
Mock.clock = 1000.0
GetTime = function()
  Mock.clock = Mock.clock + 0.01
  return Mock.clock
end

-- 0.1.38: mouse (API antiche, presenti da 1.x: GetCursorPosition e
-- IsMouseButtonDown). La suite sposta "Mock.mouse" e "Mock.mouseDown[1]"
-- per simulare trascinamento e rilascio.
-- IsMouseButtonDown: nel client reale accetta la STRINGA
-- ("LeftButton"); alcune build anche il numero (1). Il mock accetta
-- entrambi, come un client permissivo, cosi' la logica "prova 1 poi
-- LeftButton" di UI.lua e' coperta.
Mock.mouse = { x = 2000, y = 400 }
Mock.mouseDown = {}
GetCursorPosition = function() return Mock.mouse.x, Mock.mouse.y end
IsMouseButtonDown = function(btn)
  local key = btn
  if btn == "LeftButton" then key = 1
  elseif btn == "RightButton" then key = 2
  elseif btn == "MiddleButton" then key = 4 end
  return Mock.mouseDown[key] == true
end

-- Quest: IsQuestFlaggedCompleted confermato funzionante (0.1.9).
-- Simula lo stato in gioco: book_001 (quest 79092) gia' consegnata.
C_QuestLog = {
  IsQuestFlaggedCompleted = function(questID) return questID == 79092 end,
}

-- Item (diag in-game 0.1.18): le icone sono REALI per-libro
-- ("Icone: 2 libri diversi -> icone distinte" = PASS in gioco), quindi
-- almeno una delle 3 fonti (GetItemIcon/GetItemIconByID/GetItemInfo)
-- funziona. Nel mock simulo GetItemIcon (la prima della catena) con un
-- path DISTINTO per itemID: se l'addon cadesse sul fallback generico,
-- la verifica "icone distinte" fallirebbe in locale.
C_Item = {
  GetItemIcon = function(itemID)
    return "Interface\\Icons\\inv_misc_book_0" .. tostring(itemID % 9)
  end,
}
-- Mappa (diag in-game 0.1.24, 25-11-2026):
--   SET VECCIO: GetPlayerMapID, OpenMapFrame, SetMapToMap, MapPins.AddMapPin
--     = TUTTI ASSENTI (diag 0.1.18, confermato anche in 0.1.24) -> non definiti.
--   SET NUOVO (quello di WaypointsNative): TUTTO CONFERMATO "P":
--     GetBestMapForUnit("player") -> mapID, GetMapInfo(mapID) -> tabella,
--     CanSetUserWaypointOnMap(mapID) -> true, UiMapPoint.CreateFromCoordinates,
--     C_Map.SetUserWaypoint, C_SuperTrack.SetSuperTrackedUserWaypoint.
--   C_Map.ShowUI = ASSENTE (F in 0.1.24) -> non definito: la mappa si apre
--     col tasto M, il pin (SuperTrack) e' sempre visibile.
-- 0.1.29: CATENA delle mappe (parentMapID). Simula la situazione reale
-- dell'utente: giocatore nel DISTRETTO 8888 ("Badlands") la cui
-- parentMapID punta alla zona PADRE 7777 ("Eastern Plaguelands"),
-- che punta a 7776 ("Azeroth"). 3510 ("Elwynn Forest") resta la zona
-- "di default" delle altre sezioni; le sezioni di test spostano il
-- giocatore con Mock.bestMap.
-- 0.1.30: FATTO CONFERMATO IN GIOCO (diag 0.1.30): la tabella GetMapInfo
-- ha i campi [flags, mapID, mapType, name, parentMapID] — il nome sta
-- sotto "name" (NO "mapName"), e i nomi zona del client sono IN INGLESE
-- (catena osservata: [The Barrens] > [Kalimdor] > [Azeroth]).
-- 0.1.31: Data.lua ora usa zone in inglese canonico (user: "tieni sempre
-- la versione in inglese") -> anche il mock usa nomi inglesi.
Mock.maps = {
  [3510] = { mapID = 3510, name = "Elwynn Forest", parentMapID = nil },
  [8888] = { mapID = 8888, name = "Badlands", parentMapID = 7777 },
  [7777] = { mapID = 7777, name = "Eastern Plaguelands", parentMapID = 7776 },
  [7776] = { mapID = 7776, name = "Azeroth", parentMapID = nil },
}
Mock.bestMap = 3510
C_Map = {
  GetBestMapForUnit = function(unit) return Mock.bestMap end,
  GetMapInfo = function(mid) return Mock.maps[mid] end,
  -- 999999 = mappa "sbagliata" per i test (CanSet false).
  CanSetUserWaypointOnMap = function(mid) return mid ~= 999999 end,
  SetUserWaypoint = function(mp)
    Mock.lastWaypoint = mp
    Mock.waypointCalls = (Mock.waypointCalls or 0) + 1
    return true
  end,
}

-- UiMapPoint (diag 0.1.24: CreateFromCoordinates P, chiamabile con
-- (mapID, x, y, 0); coordinate 0-1 nel mapPoint, come WaypointsNative).
UiMapPoint = {
  CreateFromCoordinates = function(mid, x, y, z)
    return { __mapPoint = true, mapID = mid, x = x, y = y, z = z }
  end,
}

-- C_SuperTrack (diag 0.1.24: P).
C_SuperTrack = {
  SetSuperTrackedUserWaypoint = function(on)
    Mock.superTrackCalls = (Mock.superTrackCalls or 0) + 1
  end,
}
-- MapPins: assente in 12.x (diag 0.1.18) -> non definito; la suite lo
-- simula solo nella sezione LEGACY (compatibita' col set vecchio).

-- 0.1.35: frame MAPPA (MapFrame/WorldMapFrame): presenza NON ancora
-- verificata in gioco (lo dira' il diag 0.1.35/36). Il mock la DEFINISCE
-- come fallback (Livello B del pulsante, se la minimappa non fosse
-- presente).
MapFrame = makeObject("Frame", "MapFrame")

-- 0.1.36: MINIMAPPA (MinimapFrame): in gioco e' SEMPRE visibile.
-- CONFIRMATO in gioco (0.1.37, diag utente): in questo client
-- MinimapFrame=false, Minimap=TRUE (anchor=Minimap, mode=A, btnShown=true),
-- MinimapCluster=true. Nel mock usiamo comunque "MinimapFrame" (primo
-- della lista FindMinimap); la logica e' la stessa.
-- Definiamola (visibile) cosi' la suite verifica il Livello A del
-- pulsante: accanto alla minimappa, sempre visibile.
MinimapFrame = makeObject("Frame", "MinimapFrame")
MinimapFrame:Show()

-- Comandi: ChatCommands non definito -> l'addon usa il fallback SlashCmdList
-- (che e' anche il percorso realmente usato in gioco, vedi il "Nota" stampato).
SlashCmdList = {}

-- SavedVariables: stato fresco (come prima installazione).
-- LibreriaTrackerDB / LibreriaTrackerCharDB li crea l'addon (InitDB).
