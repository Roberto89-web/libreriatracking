-- LibreriaTracker / Core.lua
-- Inizializzazione, database, eventi e logica di tracciamento.
-- API: target = WoW Forever (Interface 16001, famiglia Mainline 12.x).
-- Ogni chiamata ad API nuove e' protetta con un controllo di presenza.

LibreriaTracker = LibreriaTracker or {}

local books = LibreriaTracker_Books or {}

-- ---------------------------------------------------------------- DB

local function InitDB()
  LibreriaTrackerCharDB = LibreriaTrackerCharDB or {}
  LibreriaTrackerCharDB.delivered = LibreriaTrackerCharDB.delivered or {}

  LibreriaTrackerDB = LibreriaTrackerDB or {}
  LibreriaTrackerDB.settings = LibreriaTrackerDB.settings or {}
  if LibreriaTrackerDB.settings.debug == nil then LibreriaTrackerDB.settings.debug = false end
  -- 0.1.35: pulsante mappa (default ON; /libri pulsante off per disattivare)
  if LibreriaTrackerDB.settings.mapButton == nil then LibreriaTrackerDB.settings.mapButton = true end
  LibreriaTrackerDB.ids = LibreriaTrackerDB.ids or {}        -- [key] = { item = N, quest = N }
  LibreriaTrackerDB.overrides = LibreriaTrackerDB.overrides or {} -- [key] = { verified = true }
end

-- ------------------------------------------------------------- Utility

local function Print(msg, r, g, b)
  local text = "|cff9fc2ff[LibreriaTracker]|r " .. msg
  -- 0.1.16: catena di canali con pcall su ognuno, cosi' se una API chat e'
  -- cambiata/assente in questa build il messaggio esce comunque da un
  -- canale secondario (in 0.1.9 C_ChatInfo funzionava; da qui in poi e'
  -- garantito almeno un tentativo su 3 canali).
  local sent = false
  if not sent and C_ChatInfo and C_ChatInfo.AddMessage then
    local ok = pcall(C_ChatInfo.AddMessage, text, r or 1, g or 1, b or 1)
    if ok then sent = true end
  end
  if not sent and ChatFrameAddMessage then
    local ok = pcall(ChatFrameAddMessage, text)
    if ok then sent = true end
  end
  if not sent and DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
    pcall(DEFAULT_CHAT_FRAME.AddMessage, text)
  end
  -- 0.1.18: in questo client la chat e' un canale MORTO per i messaggi
  -- dell'addon (l'utente non li vede MAI, dal 0.1.12 in poi). Specchio
  -- quindi ogni messaggio ANCHE nella finestra (label sotto il titolo).
  -- La label torna al riepilogo progressi alla prossima UI.Refresh.
  local U = LibreriaTracker and LibreriaTracker.UI
  if U and U.SetStatusText then
    -- r=1 (rossi) = errore -> rosso; r<1 = informativo/positivo -> verde
    U.SetStatusText(msg, (r or 1) < 1)
  end
end

local function normalize(s)
  if type(s) ~= "string" then return "" end
  s = s:lower()
  s = s:gsub("[^%a%d]", "")
  return s
end

-- Trova un libro per chiave, numero (1-40) o prefisso del nome.
local function FindBook(arg)
  if not arg or arg == "" then return nil end
  local n = tonumber(arg)
  if n then
    n = math.floor(n)
    for i, book in ipairs(books) do
      if i == n then return book end
    end
    return nil
  end
  local key = arg
  for _, book in ipairs(books) do
    if book.key == key then return book end
  end
  local q = normalize(arg)
  if #q >= 3 then
    for _, book in ipairs(books) do
      local bn = normalize(book.name)
      if bn:find(q, 1, true) then return book end
    end
  end
  return nil
end

local function GetBookIDs(book)
  local idtable = LibreriaTrackerDB.ids[book.key] or {}
  local item = idtable.item or book.itemID
  local quest = idtable.quest or book.questID
  return item, quest
end

local function IsDone(book)
  local rec = LibreriaTrackerCharDB.delivered[book.key]
  return rec ~= nil and rec.done == true
end

local function IsVerified(book)
  if book.verified then return true end
  local o = LibreriaTrackerDB.overrides[book.key]
  return o ~= nil and o.verified == true
end

local function CountDone()
  local count = 0
  for _, book in ipairs(books) do
    if IsDone(book) then count = count + 1 end
  end
  return count
end

-- ------------------------------------------------------------ Mutazioni

local function RefreshUI()
  if LibreriaTracker.UI and LibreriaTracker.UI.Refresh then
    LibreriaTracker.UI.Refresh()
  end
  -- 0.1.40: notifica zona — refresh immediato a ogni fatto/annulla/scan
  -- (a 0 mancanti in zona la finestra si chiude da sola). ZoneNotice si
  -- carica DOPO Core (TOC), quindi al load la guard e' fissa: la chiama
  -- solo a run-time, quando esiste.
  if LibreriaTracker.ZoneNotice and LibreriaTracker.ZoneNotice.Refresh then
    pcall(function() LibreriaTracker.ZoneNotice.Refresh() end)
  end
end

-- GetDate() e' rimossa nella famiglia 11/12.x, TimeUtil e C_DateAndTime sono
-- ASSENTI in questo client 12.x (diag 0.1.18 in-game). os non esiste in WoW.
-- Catena di fallback sicura, con time()/GetServerTime() (vecchi API globali)
-- come ultime fonti plausibili.
local function GetNow()
  if TimeUtil and TimeUtil.GetTime then
    local ok, t = pcall(TimeUtil.GetTime)
    if ok and t then return t end
  end
  if C_DateAndTime and C_DateAndTime.GetTime then
    local ok, t = pcall(C_DateAndTime.GetTime)
    if ok and t then return t end
  end
  if GetDate then
    local ok, t = pcall(GetDate)
    if ok and t then return t end
  end
  if type(time) == "function" then
    local ok, t = pcall(time)
    if ok and t then return t end
  end
  if GetServerTime then
    local ok, t = pcall(GetServerTime)
    if ok and t then return t end
  end
  return 0
end

local function MarkDone(book, method)
  if IsDone(book) then return false end
  local now = GetNow()
  LibreriaTrackerCharDB.delivered[book.key] = {
    done = true,
    date = now,
    method = method or "manual",
  }
  Print(LT.t("delivered", method or "manual", book.name), 0.55, 0.85, 0.55)
  RefreshUI()
  return true
end

local function Unmark(book)
  if not IsDone(book) then return false end
  LibreriaTrackerCharDB.delivered[book.key] = nil
  Print(LT.t("unmarked", book.name), 0.9, 0.9, 0.5)
  RefreshUI()
  return true
end

local function ResetAll()
  LibreriaTrackerCharDB.delivered = {}
  Print(LT.t("reset_done"), 0.9, 0.9, 0.5)
  RefreshUI()
end

-- ------------------------------------------------------------ Debug

local function DebugEnabled()
  return LibreriaTrackerDB.settings and LibreriaTrackerDB.settings.debug == true
end

local function DebugPrint(msg)
  if DebugEnabled() then
    Print("[DEBUG] " .. msg, 0.7, 0.7, 0.7)
  end
end

-- --------------------------------------------- Rilevamento automatico

-- Un libro corrisponde alla quest appena consegnata se:
-- 1) gli ID coincidono (quando noti), oppure
-- 2) il titolo della quest contiene il nome del libro o viceversa.
local function BookMatchesQuest(book, questID, questTitle)
  local _, quest = GetBookIDs(book)
  if quest and questID and quest == questID then
    return true
  end
  if type(questTitle) ~= "string" then return false end
  local qt = normalize(questTitle)
  local bn = normalize(book.name)
  if qt == "" or bn == "" then return false end
  if (qt:find(bn, 1, true) or bn:find(qt, 1, true)) and (#bn >= 5 or #qt >= 8) then
    return true
  end
  return false
end

-- Conteggio borse per i libri con itemID noto. Se un libro passa da
-- "in borsa" a "non in borsa" lo segnaliamo come consegnato.
-- ATTENZIONE: vendere/distruggere il libro darebbe lo stesso segnale;
-- per rimettere in pari usare /libri annulla.
local lastBagCounts = {}

local function GetItemCountSafe(id)
  if not id then return 0 end
  if C_Item and C_Item.GetItemCount then
    return C_Item.GetItemCount(id)
  elseif GetItemCount then
    return GetItemCount(id)
  end
  return 0
end

local function SnapshotBag()
  lastBagCounts = {}
  for _, book in ipairs(books) do
    local item = GetBookIDs(book)
    if item then
      lastBagCounts[item] = GetItemCountSafe(item)
    end
  end
end

local function CheckBag()
  for _, book in ipairs(books) do
    local item = GetBookIDs(book)
    if item then
      local count = GetItemCountSafe(item)
      local prev = lastBagCounts[item]
      if prev ~= nil and prev > 0 and count == 0 and not IsDone(book) then
        MarkDone(book, "auto-borsa")
      end
      lastBagCounts[item] = count
    end
  end
end

-- --------------------------------- Flag di quest completate (catch-up)
--
-- C_QuestLog.IsQuestFlaggedCompleted(questID) restituisce true se il
-- personaggio ha gia' consegnato quella quest. Serve per:
--   * catch-up al login (PLAYER_ENTERING_WORLD): segna come consegnati i
--     libri gia' consegnati prima di installare l'addon;
--   * /libri scan: scansione manuale on-demand (es. dopo aver consegnato
--     un libro per cui QUEST_TURNED_IN non ha dato l'abbinamento).
-- I libri senza questID noto (book_024, book_040) sono saltati qui e
-- coperti dal matching per titolo + auto-apprendimento.

local function IsQuestCompletedSafe(questID)
  if not questID then return false end
  if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
    local ok, res = pcall(C_QuestLog.IsQuestFlaggedCompleted, questID)
    if ok then return res == true end
  end
  return false
end

local function ScanQuestFlags()
  if not (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) then
    DebugPrint(LT.t("scan_skipped"))
    return 0
  end
  local marked = 0
  for _, book in ipairs(books) do
    if not IsDone(book) then
      local _, quest = GetBookIDs(book)
      if quest and IsQuestCompletedSafe(quest) then
        MarkDone(book, "auto-quest")
        marked = marked + 1
      end
    end
  end
  if marked > 0 then
    Print(LT.t("scan_marked", marked), 0.55, 0.85, 0.55)
  end
  return marked
end

-- ------------------------------------------------ Mappa e zone (v0.1.10)
--
-- I mapID NON sono inventati: vengono imparati in gioco con /libri zona
-- (C_Map.GetPlayerMapID mentre si e' nella zona) e salvati nel DB account
-- (LibreriaTrackerDB.overrides[key].mapID). Fino a che non sono imparati,
-- il click sulla riga mostra zona+coordinate in chat (fallback).

-- 0.1.33: lookup statica zona -> UiMapID (MapIDs.lua: dump MapDumper
-- 25-11-2026, ID strilciati dal client = stesso spazio di
-- UiMapPoint.CreateFromCoordinates). Una zona "Westfall / Loch Modan"
-- viene provata per parti (separate da "/"), nell'ordine.
local function ZoneMapID(zone)
  if type(zone) ~= "string" then return nil end
  local mapIDs = LibreriaTracker_MapIDs
  if type(mapIDs) ~= "table" then return nil end
  local function lookup(name)
    local key = normalize(name)
    if key == "" then return nil end
    return mapIDs[key]
  end
  local direct = lookup(zone)
  if direct then return direct end
  for part in zone:gmatch("[^/]+") do
    local v = lookup(part)
    if v then return v end
  end
  return nil
end

-- 0.1.33: mapID della zona del libro, a PRIORITA' crescente:
--   1) override imparato in gioco (/libri zona) — LibreriaTrackerDB
--      (verita' del client, sempre vincente);
--   2) book.mapID (Data.lua, se mai popolato);
--   3) MapIDs.lua (dump statico, per nome zona).
-- Se tutte e tre sono nil: nil -> OpenBookMap fa il fallback a catena
-- (apprendimento "in-zona"), che resta la via di guarigione finale.
local function GetBookMapID(book)
  local o = LibreriaTrackerDB.overrides[book.key]
  if o and o.mapID then return o.mapID end
  if book.mapID then return book.mapID end
  if book.zone then
    return ZoneMapID(book.zone)
  end
  return nil
end

-- 0.1.30: il nome della mappa. CONFIRMATO in gioco (diag 0.1.30):
-- GetMapInfo ha i campi [flags, mapID, mapType, name, parentMapID] —
-- il nome sta sotto "name" (NO "mapName"). I nomi zona del client sono
-- IN INGLESE (es. [The Barrens] > [Kalimdor] > [Azeroth]); anche Data.lua
-- usa ora zone in inglese canonico (0.1.31). Qui proviamo comunque i
-- candidati in ordine: robustezza gratuita verso altre build.
local function mapNameOf(info)
  if type(info) ~= "table" then return nil end
  if type(info.mapName) == "string" then return info.mapName end
  for _, cand in ipairs({ "name", "zoneName", "mapTitle", "title", "label" }) do
    if type(info[cand]) == "string" then return info[cand] end
  end
  return nil
end

-- 0.1.29: CATENA DELLE MAPPE (distretto -> zona -> ...).
-- GetMapInfo restituisce parentMapID: un giocatore dentro un distretto
-- (es. Porto Paranco) ha come "best map" il DISTRETTO, ma il libro puo'
-- stare nella zona PADRE (es. Savane de Stranglethorn). Camminiamo la
-- catena dal piu' specifico al piu' ampio: la mappa da usare e' quella
-- il cui nome corrisponde alla zona del libro (le coordinate di Data.lua
-- sono nello spazio di quella mappa).
local function GetCurrentMapChain()
  local chain = {}
  local curMapID
  if C_Map and C_Map.GetBestMapForUnit then
    local ok, r = pcall(C_Map.GetBestMapForUnit, "player")
    if ok and r then curMapID = r end
  end
  if not curMapID and C_Map and C_Map.GetPlayerMapID then
    local ok, r = pcall(C_Map.GetPlayerMapID)
    if ok and r then curMapID = r end
  end
  if not curMapID then return chain end
  local seen = {}
  for _ = 1, 4 do
    if seen[curMapID] then break end
    seen[curMapID] = true
    local name, parent
    if C_Map and C_Map.GetMapInfo then
      local okInfo, info = pcall(C_Map.GetMapInfo, curMapID)
      if okInfo and type(info) == "table" then
        name = mapNameOf(info)
        parent = info.parentMapID
      end
    end
    chain[#chain + 1] = { mapID = curMapID, name = name }
    if not parent then break end
    curMapID = parent
  end
  return chain
end

-- Compatibilita': mapID+nome della mappa "best" attuale (prima voce).
local function GetCurrentMapInfo()
  local chain = GetCurrentMapChain()
  if #chain == 0 then
    return nil, nil, LT.t("mapid_unavailable")
  end
  return chain[1].mapID, chain[1].name, nil
end

local function SaveBookMapID(book, mapID)
  local o = LibreriaTrackerDB.overrides[book.key] or {}
  o.mapID = mapID
  LibreriaTrackerDB.overrides[book.key] = o
end

-- 0.1.27: matching tra nome zona (client, GetMapInfo) e zona in Data.lua.
-- Regole (in ordine): uguaglianza normalizzata, contenimento, oppure
-- almeno 2 parole significative in comune (>= 4 caratteri).
-- Deliberatamente permissivo: un falso positivo darebbe il mapID della
-- mappa in cui l'utente sta letteralmente in piedi (e puo' correggere
-- con /libri zona <n>). Il caso rigido (1 sola parola comune, nomi
-- diversi) non deve mai corrispondere.
local function ZoneNameMatches(a, b)
  if type(a) ~= "string" or type(b) ~= "string" then return false end
  local na, nb = normalize(a), normalize(b)
  if na == "" or nb == "" then return false end
  if na == nb or na:find(nb, 1, true) or nb:find(na, 1, true) then return true end
  local function sigWords(s)
    local w = {}
    for tok in s:lower():gmatch("%a+") do
      if #tok >= 4 then w[#w + 1] = tok end
    end
    return w
  end
  local wa, wb = sigWords(a), sigWords(b)
  local seen, shared = {}, 0
  for _, tok in ipairs(wa) do
    if not seen[tok] then
      seen[tok] = true
      for _, t2 in ipairs(wb) do
        if tok == t2 then shared = shared + 1 break end
      end
    end
  end
  return shared >= 2
end

-- Bulk: tutti i libri la cui zona (Data.lua) corrisponde alla catena attuale.
-- 0.1.29: la "zona attuale" e' la CATENA completa (distretto -> padre -> ...):
-- ogni libro e' confrontato con TUTTI i nomi della catena e gli si salva il
-- mapID della VOCE che corrisponde (es. libro nella Savane + giocatore nel
-- distretto Porto Paranco -> mapID della Savane, NON del distretto).
local function LearnZoneMapID()
  local chain = GetCurrentMapChain()
  if #chain == 0 then
    Print(LT.t("mapid_unavailable"), 1, 0.5, 0.5)
    return
  end
  local names = {}
  for _, e in ipairs(chain) do
    names[#names + 1] = e.name or ("mapID " .. tostring(e.mapID))
  end
  local nameList = table.concat(names, " > ")
  local matches = {}
  for _, book in ipairs(books) do
    for _, entry in ipairs(chain) do
      if entry.name and ZoneNameMatches(entry.name, book.zone) then
        matches[#matches + 1] = { book = book, entry = entry }
        break
      end
    end
  end
  if #matches == 0 then
    Print(LT.t("zone_no_match", nameList, LT.cur == "en" and "books" or "libri"), 1, 0.85, 0.4)
    return
  end
  for _, m in ipairs(matches) do
    SaveBookMapID(m.book, m.entry.mapID)
  end
  Print(LT.t("zone_saved", #matches, nameList), 0.55, 0.85, 0.55)
  for _, m in ipairs(matches) do
    Print(LT.t("zone_saved_item", m.book.name, tostring(m.entry.mapID), tostring(m.entry.name)), 0.8, 0.8, 0.8)
  end
end

-- Singolo: /libri zona <n>
-- 0.1.29: con la catena: se una voce corrisponde per nome alla zona del
-- libro, si salva il mapID DI QUELLA VOCE (es. giocatore nel distretto,
-- libro nella zona padre); altrimenti la voce PIU' SPECIFICA (chain[1]),
-- senza confronto nomi: /libri zona <n> deve SEMPRE salvare un mapID.
local function LearnBookMapID(book)
  local chain = GetCurrentMapChain()
  if #chain == 0 then
    Print(LT.t("mapid_unavailable"), 1, 0.5, 0.5)
    return
  end
  local entry = chain[1]
  if book.zone then
    for _, e in ipairs(chain) do
      if e.name and ZoneNameMatches(e.name, book.zone) then
        entry = e
        break
      end
    end
  end
  SaveBookMapID(book, entry.mapID)
  Print(LT.t("book_saved", tostring(entry.mapID), tostring(entry.name or "?"), book.name), 0.55, 0.85, 0.55)
end

-- 0.1.24: WAYPOINT NATIVO — stesso set di API di WaypointsNative
-- (riferimento del progetto, /way x y, confermato dall'utente come
-- funzionante in questo client):
--   UiMapPoint.CreateFromCoordinates(mapID, x/100, y/100, 0)
--   C_Map.SetUserWaypoint(mapPoint)
--   C_SuperTrack.SetSuperTrackedUserWaypoint(true)   (pin permanente)
-- Le nostre coordinate (Data.lua) sono gia' nella convenzione 0-100,
-- identica a quella di /way: qui dividiamo per 100 come fa WaypointsNative.
-- Ritorna (ok, err): err e' testo leggibile per la label di feedback.
local function SetBookWaypoint(book, mapID)
  if not (UiMapPoint and UiMapPoint.CreateFromCoordinates
    and C_Map and C_Map.SetUserWaypoint) then
    return false, LT.t("wp_api_missing")
  end
  if C_Map.CanSetUserWaypointOnMap then
    local okC, can = pcall(C_Map.CanSetUserWaypointOnMap, mapID)
    if okC and can == false then
      return false, LT.t("wp_cannot")
    end
  end
  local ok, mp = pcall(UiMapPoint.CreateFromCoordinates, mapID, book.x / 100, book.y / 100, 0)
  if not ok or not mp then
    return false, "UiMapPoint.CreateFromCoordinates: " .. tostring(mp)
  end
  local ok2, err2 = pcall(C_Map.SetUserWaypoint, mp)
  if not ok2 then
    return false, "C_Map.SetUserWaypoint: " .. tostring(err2)
  end
  if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
    pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
  end
  return true, nil
end

-- Click sinistro sulla riga: pin sulla mappa della zona sul libro.
-- 0.1.24: prima il waypoint nativo (set API di WaypointsNative); se le API
-- non esistono si resta sulla via vecchia (OpenMapFrame+MapPins, se mai
-- presenti); ultimo ripiego: zona+coordinate nella label (stesso
-- contenuto di /libri vai).
-- 0.1.27: la mossa di WaypointsNative (/way x y, che NON ha il limite
-- "zona non registrata"): se il mapID del libro non e' ancora imparato
-- MA il giocatore e' dentro una zona il cui nome corrisponde alla zona
-- del libro, la mappa attuale E' la mappa del libro: la si usa e si
-- impara in automatico (equivalente a /libri zona <n>).
-- 0.1.29: il confronto non e' piu' solo con la "best map" ma con la
-- 0.1.41: TOAST visibile (in alto a centro, ~4s). Motivo: in questo client
-- la chat e' un canale MORTO per i messaggi addon (l'utente non li ha mai
-- visti, dal 0.1.12 in poi) — quindi la conferma "pin impostato" non la
-- leggeva. Il toast non dipende dalla chat: stesso pattern del banner di
-- carico 0.1.17 (visto dall'utente in gioco: CreateFrame su UIParent,
-- SetFrameLevel(100), OnUpdate che auto-occulta).
-- Il FontString ha un NOME globale: dopo /reload il frame puo' esistere
-- gia' -> lo si riusa senza duplicare i contenuti.
local function ShowToast(text)
  local ok, err = pcall(function()
    local t = rawget(_G, "LibreriaTrackerToast")
    if type(t) ~= "table" then
      t = CreateFrame("Frame", "LibreriaTrackerToast", UIParent)
      t:SetSize(600, 26)
      t:SetPoint("TOP", UIParent, "TOP", 0, -90)
      t:SetFrameLevel(100)
      local bg = t:CreateTexture(nil, "BACKGROUND")
      bg:SetAllPoints(true)
      bg:SetColorTexture(0.1, 0.16, 0.12, 0.95)
    end
    local fs = rawget(_G, "LibreriaTrackerToastFS")
    if type(fs) ~= "table" then
      fs = t:CreateFontString("LibreriaTrackerToastFS", "OVERLAY", "GameFontNormal")
      fs:SetPoint("CENTER", t, "CENTER", 0, 0)
      fs:SetJustifyH("CENTER")
    end
    fs:SetText(text)
    fs:SetTextColor(0.45, 1, 0.45)
    t:Show()
    local el = 0
    t:SetScript("OnUpdate", function(self, e)
      el = el + e
      if el >= 4 then
        self:SetScript("OnUpdate", nil)
        t:Hide()
      end
    end)
  end)
  if not ok and DebugPrint then
    DebugPrint("Toast: " .. tostring(err))
  end
end

-- CATENA (distretto -> zona padre -> ...): cosi' un libro nella zona
-- PADRE (es. Savane) e' trovato anche se il giocatore sta nel distretto
-- (es. Porto Paranco), e il mapID salvato e' quello della mappa corretta.
local function OpenBookMap(book)
  local mapID = GetBookMapID(book)
  local learnedNow, curName = false, nil
  if not mapID and book.zone then
    -- 0.1.29: CATENA delle mappe: se il giocatore e' in un distretto
    -- (es. Porto Paranco), la "best map" e' il DISTRETTO, ma il libro
    -- puo' stare nella zona PADRE (es. Savane). Camminiamo la catena
    -- dal piu' specifico al piu' ampio e usiamo la PRIMA voce il cui
    -- nome corrisponde alla zona del libro: le coordinate di Data.lua
    -- sono nello spazio di quella mappa.
    local chain = GetCurrentMapChain()
    for _, entry in ipairs(chain) do
      if entry.name and ZoneNameMatches(entry.name, book.zone) then
        SaveBookMapID(book, entry.mapID)
        mapID = entry.mapID
        learnedNow = true
        curName = entry.name
        break
      end
    end
  end
  if not (mapID and book.x and book.y) then
    Print(book.name .. " — " .. (book.zone or LT.t("zone_q")), 1, 1, 1)
    if book.x and book.y then
      Print(LT.t("coordinates", tostring(book.x), tostring(book.y)))
    end
    if book.x2 and book.y2 then
      Print(LT.t("pos_alt", tostring(book.x2), tostring(book.y2)), 0.8, 0.8, 0.8)
    end
    if not mapID then
      Print(LT.t("mapid_unknown", LT.cur == "en" and "books" or "libri"), 1, 0.85, 0.4)
    end
    return
  end
  local wp, wpErr = SetBookWaypoint(book, mapID)
  if wp then
    -- C_Map.ShowUI/OpenMapFrame sono assenti in questo client (diag 0.1.24):
    -- la finestra mappa non si apre da sola; SuperTrack tiene il pin
    -- visibile, l'utente apre la mappa col tasto M.
    if learnedNow then
      Print(LT.t("waypoint_zone", book.name, tostring(curName or "?"), tostring(mapID)), 0.55, 0.85, 0.55)
    else
      Print(LT.t("waypoint_set", book.name, book.zone or "?", tostring(book.x), tostring(book.y)), 0.55, 0.85, 0.55)
    end
    -- 0.1.41: conferma VISIBILE (la chat e' morta in questo client):
    -- "Pin posizionato correttamente" + nome libro + apri la mappa.
    ShowToast(LT.t("toast_pin", book.name or ""))
    return
  end
  DebugPrint("Waypoint: " .. tostring(wpErr))
  -- Via vecchia (client con OpenMapFrame/MapPins; in questo client assenti).
  local opened = false
  if C_Map and C_Map.OpenMapFrame then
    local ok = pcall(C_Map.OpenMapFrame)
    opened = (ok == true)
    if opened and C_Map.SetMapToMap then
      pcall(C_Map.SetMapToMap, mapID)
    end
  end
  if MapPins and MapPins.AddMapPin then
    local okPin, pinErr = pcall(MapPins.AddMapPin, {
      mapID = mapID,
      x = book.x,
      y = book.y,
      label = book.name,
    })
    if not okPin then
      DebugPrint("MapPins.AddMapPin fallita: " .. tostring(pinErr))
    end
  end
  if not opened then
    Print(LT.t("pin_fail", book.name, book.zone or "?", tostring(book.x), tostring(book.y), tostring(wpErr)))
  end
end

-- ------------------------------------------------------------- Eventi

local eventFrame = CreateFrame("Frame", "LibreriaTrackerEventFrame")

eventFrame:SetScript("OnEvent", function(self, event, ...)
  local arg1, arg2 = select(1, ...), select(2, ...)
  if DebugEnabled() then
    local extra = {}
    for i = 1, select("#", ...) do
      local v = select(i, ...)
      table.insert(extra, tostring(v))
    end
    DebugPrint(("%s: %s"):format(event, table.concat(extra, ", ")))
  end

  if event == "QUEST_TURNED_IN" then
    local questID, questTitle = arg1, arg2
    DebugPrint(("Quest consegnata ID=%s titolo=%q"):format(tostring(questID), tostring(questTitle)))
    for _, book in ipairs(books) do
      if not IsDone(book) and BookMatchesQuest(book, questID, questTitle) then
        MarkDone(book, "auto")
        -- Auto-apprendimento: se il libro non aveva il questID e l'abbinamento
        -- e' avvenuto per titolo, memorizza l'ID per il futuro (copre
        -- book_024 e book_040, non indicizzati su Wowhead).
        local _, known = GetBookIDs(book)
        if not known and questID and tonumber(questID) then
          local ids = LibreriaTrackerDB.ids[book.key] or {}
          ids.quest = tonumber(questID)
          LibreriaTrackerDB.ids[book.key] = ids
          DebugPrint(("Auto-apprendimento: %s -> questID %s"):format(book.name, tostring(questID)))
          Print(LT.t("remembered", book.name, questID), 0.7, 0.7, 0.7)
        end
      end
    end
  elseif event == "BAG_UPDATE" then
    CheckBag()
  elseif event == "PLAYER_ENTERING_WORLD" then
    SnapshotBag()
    ScanQuestFlags()
    RefreshUI()
  end
end)

eventFrame:RegisterEvent("QUEST_TURNED_IN")
eventFrame:RegisterEvent("BAG_UPDATE")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")

-- ------------------------------------------------------- API pubblica

LibreriaTracker.Print = Print
LibreriaTracker.DebugPrint = DebugPrint
-- 0.1.43: toast esposto per MapButton.lua (conferma "posizione salvata"):
-- la chat e' un canale morto in questo client, il toast no (validato 0.1.41).
LibreriaTracker.Toast = ShowToast
LibreriaTracker.FindBook = FindBook
LibreriaTracker.IsDone = IsDone
LibreriaTracker.IsVerified = IsVerified
LibreriaTracker.CountDone = CountDone
LibreriaTracker.MarkDone = MarkDone
LibreriaTracker.Unmark = Unmark
LibreriaTracker.ResetAll = ResetAll
LibreriaTracker.DebugEnabled = DebugEnabled
LibreriaTracker.ToggleDebug = function()
  LibreriaTrackerDB.settings.debug = not DebugEnabled()
  Print(DebugEnabled() and LT.t("debug_on") or LT.t("debug_off"), 0.7, 0.7, 0.7)
  if DebugEnabled() then
    Print(LT.t("debug_events"), 0.7, 0.7, 0.7)
  end
end
LibreriaTracker.GetBookIDs = GetBookIDs
LibreriaTracker.IsQuestCompletedSafe = IsQuestCompletedSafe
LibreriaTracker.ScanQuestFlags = ScanQuestFlags
LibreriaTracker.GetBookMapID = GetBookMapID
-- 0.1.33: lookup statica zona->UiMapID (MapIDs.lua), esposto per test/diag.
LibreriaTracker.ZoneMapID = ZoneMapID
LibreriaTracker.OpenBookMap = OpenBookMap
LibreriaTracker.LearnZoneMapID = LearnZoneMapID
LibreriaTracker.LearnBookMapID = LearnBookMapID
-- 0.1.27: matcher di nomi zona (esposto anche per test/diagnostica).
LibreriaTracker.ZoneNameMatches = ZoneNameMatches
LibreriaTracker.GetCurrentMapInfo = GetCurrentMapInfo
-- 0.1.29: catena mappe (distretto -> padre -> ...), per test/diagnostica.
LibreriaTracker.GetCurrentMapChain = GetCurrentMapChain
LibreriaTracker.SetBookID = function(book, kind, value)
  local ids = LibreriaTrackerDB.ids[book.key] or {}
  ids[kind] = value
  LibreriaTrackerDB.ids[book.key] = ids
  if kind == "item" then SnapshotBag() end
  Print(LT.t("id_saved", kind, book.name, tostring(value)), 0.55, 0.85, 0.55)
end
LibreriaTracker.SetVerified = function(book)
  LibreriaTrackerDB.overrides[book.key] = { verified = true }
  Print(LT.t("verified", book.name), 0.55, 0.85, 0.55)
  RefreshUI()
end

-- Stato iniziale
InitDB()
SnapshotBag()

-- Build marker (0.1.16+): stampo la versione al carico per confermare in chat
-- che e' attiva questa build (evita confusione con codice vecchio ancora in RAM).
-- 0.1.34: riga di carico SOLO INGLESE (decisione utente).
Print("LibreriaTracker 0.1.44 loaded — OK. Commands: /libri (IT), /books (EN), diag: /libri diag.", 0.55, 0.85, 0.55)

-- 0.1.17: banner VISIBILE al load (in alto a centro, ~8 secondi).
-- Motivo: in questo client i messaggi chat dell'addon NON sono mai arrivati
-- (l'utente non ha MAI visto il marker in chat, dal 0.1.12 in poi) —
-- probabilmente C_ChatInfo.AddMessage(errora/inghiotte). Il banner non
-- dipende dalla chat: e' la prova inequivocabile che la build e' attiva.
do
  local okBanner, errBanner = pcall(function()
    local banner = CreateFrame("Frame", "LibreriaTrackerBanner", UIParent)
    banner:SetSize(460, 28)
    banner:SetPoint("TOP", UIParent, "TOP", 0, -90)
    banner:SetFrameLevel(100)
    local bg = banner:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(true)
    if bg.SetColorTexture then
      bg:SetColorTexture(0.1, 0.16, 0.12, 0.95)
    end
    local fs = banner:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetPoint("CENTER", banner, "CENTER", 0, 0)
    fs:SetJustifyH("CENTER")
    fs:SetText("LibreriaTracker 0.1.44 loaded — OK")
    fs:SetTextColor(0.45, 1, 0.45)
    banner:Show()
    local t = 0
    banner:SetScript("OnUpdate", function(self, elapsed)
      t = t + elapsed
      if t >= 8 then
        self:SetScript("OnUpdate", nil)
        banner:Hide()
      end
    end)
  end)
  if not okBanner then
    -- Ultima risorsa: la finestra d'errore (visibile in questo client per
    -- definizione) spiega perche' la build non e' attiva.
    error(LT.t("banner_fail", tostring(errBanner)), 0)
  end
end
