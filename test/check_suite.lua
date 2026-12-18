-- check_suite.lua
-- ---------------------------------------------------------------------------
-- Suite di verifica LibreriaTracker. Viene eseguita nello stesso stato Lua
-- del mock del client + i 4 file dell'addon gia' caricati.
--
-- Simula, in ordine:
--   1.  consistenza dati (40 libri, ID, coordinate)
--   2.  costruzione UI (finestra, righe, filtri, tooltip)
--   3.  Show/Refresh
--   4.  PLAYER_ENTERING_WORLD  -> catch-up flag quest (book_001, quest 79092)
--   5.  QUEST_TURNED_IN        -> auto-detection book_002 per titolo
--   6.  click SINISTRO riga 1  -> fallback chat (mapID non ancora imparato)
--   7.  click DESTRO riga 2    -> unmark + rimark (manual) + timestamp
--   8.  BAG_UPDATE             -> nessun crash
--   9.  comandi /libri         -> toggle, fatto, annulla, ok, vai, zona,
--                                 zona <n>, stato, scorciatoia n, debug,
--                                 scan, test, reset conferma
--  10.  happy-path mappa       -> mapID "imparato" + C_Map/MapPins
--                                  funzionanti: OpenBookMap deve chiamare
--                                  OpenMapFrame, SetMapToMap(mapID),
--                                  AddMapPin(mapID, x, y)
--  11.  report API NON confermate (usate dall'addon, da verificare in gioco)
--
-- Ogni check stampa "PASS  ..." o "FAIL  ..."; al fine la riga SUMMARY.
-- ---------------------------------------------------------------------------

local books = LibreriaTracker_Books or {}

local results = { pass = 0, fail = 0, failures = {} }

local function check(name, cond, detail)
  if cond then
    results.pass = results.pass + 1
    print("PASS  " .. name)
  else
    results.fail = results.fail + 1
    local line = "FAIL  " .. name
    if detail and detail ~= "" then line = line .. "  (" .. tostring(detail) .. ")" end
    results.failures[#results.failures + 1] = line
    print(line)
  end
  return cond and true or false
end

-- Esegue fn dentro pcall; se salta un'eccezione la converte in FAIL.
local function ptry(name, fn)
  local ok, err = pcall(fn)
  if not ok then
    check(name, false, err)
  end
  return ok
end

local function chatCount()
  return #Mock.chat
end

local function chatHas(substr)
  for _, m in ipairs(Mock.chat) do
    if type(m) == "string" and m:find(substr, 1, true) then
      return true
    end
  end
  return false
end

-- Come chatHas, ma considera SOLO le righe aggiunte dopo l'indice `since`.
-- Usato nella sezione 9 per evitare falsi positivi da output di sezioni
-- precedenti (es. il fallback del click sinistro che stampa nome+coordinate).
local function chatHasSince(since, substr)
  for i = since + 1, #Mock.chat do
    local m = Mock.chat[i]
    if type(m) == "string" and m:find(substr, 1, true) then
      return true
    end
  end
  return false
end

print("---- 1) DATI ----")

check("Data: 40 libri", #books == 40, tostring(#books))

local withItem, withQuest, withCoords = 0, 0, 0
local badName = nil
for _, b in ipairs(books) do
  if b.itemID then withItem = withItem + 1 end
  if b.questID then withQuest = withQuest + 1 end
  if b.x and b.y then withCoords = withCoords + 1 end
  if type(b.name) ~= "string" or b.name == "" then badName = tostring(b.key) end
end
check("Data: nome per ogni libro", badName == nil, badName)
check("Data: itemID 40/40", withItem == 40, withItem .. "/40")
check("Data: questID >= 38/40 (book_024 e 040 assenti su Wowhead)", withQuest >= 38, withQuest .. "/40")
check("Data: coordinate >= 39/40 (solo book_033 sconosciuto)", withCoords >= 39, withCoords .. "/40")

print("---- 2) CARICAMENTO E UI ----")

check("Core: API pubblica presente",
  LibreriaTracker ~= nil and LibreriaTracker.IsDone ~= nil
  and LibreriaTracker.MarkDone ~= nil and LibreriaTracker.OpenBookMap ~= nil)

check("UI: Refresh/Show/Toggle presenti",
  LibreriaTracker.UI ~= nil and LibreriaTracker.UI.Refresh ~= nil
  and LibreriaTracker.UI.Show ~= nil and LibreriaTracker.UI.Toggle ~= nil)

check("UI: finestra, barra titolo, 40 righe, 40 tooltip",
  Mock.frameByName["LibreriaTrackerFrame"] ~= nil
  and Mock.frameByName["LibreriaTrackerTitlebar"] ~= nil
  and Mock.frameByName["LibreriaTrackerRow1"] ~= nil
  and Mock.frameByName["LibreriaTrackerRow40"] ~= nil
  and Mock.frameByName["LibreriaTrackerTip40"] ~= nil)

check("UI: event frame presente (Core)", Mock.frameByName["LibreriaTrackerEventFrame"] ~= nil)
-- 0.1.17: banner visibile al load (prova build attiva indipendente dalla chat)
check("Core: banner load creato", Mock.frameByName["LibreriaTrackerBanner"] ~= nil)

print("---- 3) SHOW / REFRESH ----")

ptry("UI: Show()+Refresh() senza eccezioni", function()
  LibreriaTracker.UI.Show()
end)
check("UI: finestra visibile dopo Show",
  Mock.frameByName["LibreriaTrackerFrame"]:IsShown() == true)

print("---- 4) LOGIN: PLAYER_ENTERING_WORLD ----")

local ev = Mock.frameByName["LibreriaTrackerEventFrame"]
local onEvent = ev and ev:GetScript("OnEvent")
check("Core: OnEvent registrato", type(onEvent) == "function")

if type(onEvent) == "function" then
  local c0 = chatCount()
  ptry("Evento PLAYER_ENTERING_WORLD senza eccezioni", function()
    onEvent(ev, "PLAYER_ENTERING_WORLD")
  end)
  local rec1 = LibreriaTrackerCharDB and LibreriaTrackerCharDB.delivered[books[1].key]
  check("Rilevamento: book_001 (quest 79092) segnato auto-quest al login",
    LibreriaTracker.IsDone(books[1]) == true and rec1 ~= nil and rec1.method == "auto-quest",
    rec1 and ("method=" .. tostring(rec1.method)) or "non segnato")
  check("Rilevamento: chat aggiornata al login", chatCount() > c0)

  print("---- 5) QUEST TURN-IN: book_002 ----")
  ptry("Evento QUEST_TURNED_IN (titolo book_002) senza eccezioni", function()
    onEvent(ev, "QUEST_TURNED_IN", 999999, books[2].name)
  end)
  local rec2 = LibreriaTrackerCharDB.delivered[books[2].key]
  check("Rilevamento: book_002 segnato 'auto' per titolo",
    LibreriaTracker.IsDone(books[2]) == true and rec2 ~= nil and rec2.method == "auto",
    rec2 and ("method=" .. tostring(rec2.method)) or "non segnato")

  print("---- 6) CLICK SINISTRO riga 1 (giocatore FUORI zona) ----")
  local row1 = Mock.frameByName["LibreriaTrackerRow1"]
  local onClick1 = row1 and row1:GetScript("OnMouseDown")
  check("UI: riga 1 ha gestore OnMouseDown (0.1.20: OnClick non consegnato in gioco)",
    type(onClick1) == "function")
  if type(onClick1) == "function" then
    -- Sposto il giocatore (mock) in una zona DIVERSA da quella di book_001
    -- (Tirisfal Glades), cosi' il percorso "auto-apprendimento in zona"
    -- NON puo' scattare: l'unica fonte di mapID puo' essere la tabella
    -- statica 0.1.33 (Elwynn Forest -> 1429).
    local savedGBM, savedGMI = C_Map.GetBestMapForUnit, C_Map.GetMapInfo
    C_Map.GetBestMapForUnit = function() return 7777 end
    C_Map.GetMapInfo = function(mid) return { mapID = mid, name = "Tirisfal Glades" } end
    local wp6 = Mock.waypointCalls or 0
    local c1 = chatCount()
    ptry("Click sinistro riga 1 senza eccezioni", function()
      onClick1(row1, "Left")
    end)
    C_Map.GetBestMapForUnit, C_Map.GetMapInfo = savedGBM, savedGMI
    -- 0.1.33: da fuori zona il click NON cade piu' nel fallback
    -- "zona+coordinate" (era il comportamento pre-MapIDs): la tabella
    -- statica risolve la mappa e il waypoint viene impostato.
    check("Click sinistro (fuori zona): waypoint comunque impostato (0.1.33: tabella statica)",
      (Mock.waypointCalls or 0) > wp6, "waypointCalls=" .. tostring(Mock.waypointCalls))
    check("Click sinistro (fuori zona): il pin e' sulla mappa 1429 del dump (Elwynn)",
      Mock.lastWaypoint ~= nil and Mock.lastWaypoint.mapID == 1429,
      "mapID=" .. tostring(Mock.lastWaypoint and Mock.lastWaypoint.mapID))
    check("Click sinistro (fuori zona): feedback 'Waypoint impostato' (non fallback)",
      chatHasSince(c1, "Waypoint impostato"))
    check("Click sinistro (fuori zona): nessun auto-apprendimento mapID",
      LibreriaTrackerDB.overrides[books[1].key] == nil
      or LibreriaTrackerDB.overrides[books[1].key].mapID == nil)
  end

  print("---- 7) CLICK DESTRO riga 2 (unmark/rimark) ----")
  local row2 = Mock.frameByName["LibreriaTrackerRow2"]
  -- 0.1.23: il click destro si gestisce su OnMouseUp (in questa build
  -- OnMouseDown non e' consegnato per il destro; confermato in gioco).
  local onUp2 = row2 and row2:GetScript("OnMouseUp")
  if type(onUp2) == "function" then
    ptry("Click destro riga 2 (annulla) senza eccezioni", function()
      onUp2(row2, "RighButton")
    end)
    check("Click destro: book_002 rimosso", LibreriaTracker.IsDone(books[2]) == false)

    ptry("Click destro riga 2 (rimarca) senza eccezioni", function()
      onUp2(row2, "RighButton")
    end)
    rec2 = LibreriaTrackerCharDB.delivered[books[2].key]
    check("Click destro: book_002 rimarcato 'manual'",
      LibreriaTracker.IsDone(books[2]) == true and rec2 ~= nil and rec2.method == "manual",
      rec2 and ("method=" .. tostring(rec2.method)) or "non segnato")
    -- Diag in-game 0.1.19: time() e' la fonte che funziona nel client
    -- (TimeUtil/C_DateAndTime/GetDate assenti). Mock allineato: time()=1764057000.
    check("Timestamp: date salvata da time() (fonte in-game 0.1.19)",
      rec2 ~= nil and rec2.date == 1764057000,
      rec2 and ("date=" .. tostring(rec2.date)) or "non segnato")
  end

  -- 0.1.26: il client consegna il destro ANCHE su OnMouseDown con un
  -- valore NON "Right"/"RighButton" (evidenza 0.1.25: messaggio "mapID ..."
  -- del fallback sinistro). I nuovi handler devono:
  --   (a) toggle su down con button non-sinistro (nil/Right/RighButton);
  --   (b) NON ritoglare se up "RighButton" della stessa press segue il down
  --       (guard anti-doppio-toggle);
  --   (c) sinistro continua = mappa (sez. 6), e down-left non deve toggare.
  local onDown2 = row2 and row2:GetScript("OnMouseDown")
  if type(onDown2) == "function" then
    local stA = LibreriaTracker.IsDone(books[2])
    ptry("Down destro (button=nil) senza eccezioni", function()
      onDown2(row2, nil)
    end)
    check("Down nil: toggle scattato (stato invertito)",
      LibreriaTracker.IsDone(books[2]) == (not stA))

    -- Press successiva: down ha gia' toggolato; l'up "RighButton" della
    -- STESSA press (guard fresco, < 0.5s) NON deve ritoglare.
    local stB = LibreriaTracker.IsDone(books[2])
    ptry("Down destro (button=RighButton) senza eccezioni", function()
      onDown2(row2, "RighButton")
    end)
    check("Down RighButton: toggle scattato (stato invertito)",
      LibreriaTracker.IsDone(books[2]) == (not stB))
    if type(onUp2) == "function" then
      ptry("Up RighButton dopo down (stessa press) senza eccezioni", function()
        onUp2(row2, "RighButton")
      end)
      check("Guard: up dopo down della stessa press non ritogla",
        LibreriaTracker.IsDone(books[2]) == (not stB))
    end

    -- Sinistro su down: mappa, MAI toggle.
    local stC = LibreriaTracker.IsDone(books[2])
    ptry("Down sinistro (button=Left) senza eccezioni", function()
      onDown2(row2, "Left")
    end)
    check("Down Left: mappa (non toggle)", LibreriaTracker.IsDone(books[2]) == stC)

    -- 0.1.28: i valori REALI del client. Evidenza 0.1.27 (label): il
    -- SINISTRO arriva come "LeftButton" -> deve aprire la mappa, MAI toggare.
    local stD = LibreriaTracker.IsDone(books[2])
    ptry("Down sinistro (button=LeftButton) senza eccezioni", function()
      onDown2(row2, "LeftButton")
    end)
    check("Down LeftButton: mappa (non toggle)", LibreriaTracker.IsDone(books[2]) == stD)
    -- Il DESTRO e' probabilmente "RightButton" (simmetrico) -> deve toggare.
    local stE = LibreriaTracker.IsDone(books[2])
    ptry("Down destro (button=RightButton) senza eccezioni", function()
      onDown2(row2, "RightButton")
    end)
    check("Down RightButton: toggle scattato (stato invertito)",
      LibreriaTracker.IsDone(books[2]) == (not stE))
  end

  print("---- 8) BAG_UPDATE ----")
  ptry("Evento BAG_UPDATE senza eccezioni (mock: C_Item senza GetItemInfo)", function()
    onEvent(ev, "BAG_UPDATE")
  end)
end

print("---- 9) COMANDI /libri ----")

check("Comandi: SlashCmdList['LIBRI'] registrato", type(SlashCmdList["LIBRI"]) == "function")
local libri = SlashCmdList["LIBRI"]

if type(libri) == "function" then
  -- Esegue il comando dentro ptry e restituisce il numero di righe chat
  -- PRIMA del comando: le verifiche successive guardano solo le righe NUOVE.
  local function run(cmd)
    local c = chatCount()
    ptry("/libri '" .. cmd .. "' senza eccezioni", function()
      libri(cmd)
    end)
    return c
  end

  local c0 = run("")
  check("/libri (vuoto): finestra chiusa (era aperta)",
    Mock.frameByName["LibreriaTrackerFrame"]:IsShown() == false)

  local c1 = run("fatto 3")
  check("/libri fatto 3: book_003 consegnato (manual)", LibreriaTracker.IsDone(books[3]) == true)
  check("/libri fatto 3: conferma in chat",
    chatHasSince(c1, "Consegnato") and chatHasSince(c1, books[3].name))

  local c2 = run("annulla 3")
  check("/libri annulla 3: segno rimosso", LibreriaTracker.IsDone(books[3]) == false)
  check("/libri annulla 3: conferma in chat", chatHasSince(c2, "Segno rimosso"))

  local c3 = run("ok 3")
  check("/libri ok 3: posizione marcata verificata", LibreriaTracker.IsVerified(books[3]) == true)
  check("/libri ok 3: conferma in chat", chatHasSince(c3, "verificata"))

  local c4 = run("vai 3")
  check("/libri vai 3: posizione stampata (nome + coordinate)",
    chatHasSince(c4, books[3].name) and chatHasSince(c4, "75.7, 10.5"))

  local c5 = run("zona")
  -- 0.1.24: GetBestMapForUnit e' CONFERMATA in gioco (diag 0.1.24) -> il
  -- comando funziona. Il mock simula il giocatore in Elwynn Forest
  -- (zona che corrisponde a book_001, unico libro di quella zona):
  -- atteso mapID 3510 salvato nell'override.
  check("/libri zona: mapID imparato per i libri della zona attuale",
    chatHasSince(c5, "salvato per")
    and LibreriaTrackerDB.overrides[books[1].key] ~= nil
    and LibreriaTrackerDB.overrides[books[1].key].mapID == 3510,
    tostring(LibreriaTrackerDB.overrides[books[1].key]
      and LibreriaTrackerDB.overrides[books[1].key].mapID))

  local c6 = run("zona 3")
  check("/libri zona 3: mapID imparato per il singolo libro",
    chatHasSince(c6, "salvato per")
    and LibreriaTrackerDB.overrides[books[3].key] ~= nil
    and LibreriaTrackerDB.overrides[books[3].key].mapID == 3510,
    tostring(LibreriaTrackerDB.overrides[books[3].key]
      and LibreriaTrackerDB.overrides[books[3].key].mapID))

  local c7 = run("stato")
  check("/libri stato: riepilogo stampato", chatHasSince(c7, "libri consegnati"))

  local c8 = run("3")
  -- Scorciatoia /libri <n> -> posizione del LIBRO <n> (qui libro 3, 75.7/10.5)
  check("/libri 3 (scorciatoia): posizione del LIBRO 3 stampata",
    chatHasSince(c8, books[3].name) and chatHasSince(c8, "75.7, 10.5"))

  -- 0.1.16: doppia firma. I client nuovi (ChatCommands/Blizzard_ChatFrameBase)
  -- possono passare Parse(info, args) con args = tabella di token, invece
  -- della stringa SlashCmdList. Simuliamo entrambe le forme: book_003 segnato.
  local c8b = chatCount()
  ptry("/libri (firma ChatCommands: tabella) senza eccezioni", function()
    libri({ command = "libri", help = "test" }, { "fatto", "3" })
  end)
  check("/libri fatto 3 (firma tabella ChatCommands): book_003 segnato",
    LibreriaTracker.IsDone(books[3]) == true)
  check("/libri fatto 3 (firma tabella ChatCommands): conferma in chat",
    chatHasSince(c8b, "Consegnato") and chatHasSince(c8b, books[3].name))

  local c9 = run("debug")
  check("/libri debug: debug attivato", LibreriaTracker.DebugEnabled() == true)

  local c10 = run("scan")
  check("/libri scan: book_001 resta consegnato, nessun doppio segno",
    LibreriaTracker.IsDone(books[1]) == true and LibreriaTracker.CountDone() >= 2)

  local c11 = run("reset conferma")
  check("/libri reset: progressi cancellati", LibreriaTracker.CountDone() == 0)
  check("/libri reset: conferma in chat", chatHasSince(c11, "Progressi cancellati"))

  local c12 = run("test")
  check("/libri test: report completo stampato in chat",
    chatHasSince(c12, "Fine test:") and chatHasSince(c12, "[PASS] Core: API pubblica presente"))
  -- 0.1.17: riepilogo disponibile ANCHE in finestra (canale affidabile)
  check("/libri test: UI.SetStatusText presente (feedback finestra)",
    LibreriaTracker.UI and LibreriaTracker.UI.SetStatusText ~= nil)
  -- Il /libri test include ora anche la verifica della tokenizzazione (fix 0.1.12)
  check("/libri test: tokenizzazione PASS in chat", chatHasSince(c12, "tokenizzazione"))

  -- 0.1.18: /libri diag = report completo consegnato come ERRORE
  -- (canale copiabile in questo client: il dialogo d'errore si puo' copiare).
  local okd, errd = pcall(function() libri("diag") end)
  check("/libri diag: solleva errore con report completo (copiabile dal dialogo)",
    okd == false
    and tostring(errd):find("DIAG", 1, true) ~= nil
    and tostring(errd):find("Icone", 1, true) ~= nil)
  check("/libri diag: le FAIL portano il dettaglio",
    tostring(errd):find("F ScrollFrame: Delete() (metodo):", 1, true) ~= nil)
  check("/libri diag: icone reali nel mock (come in-game 0.1.18)",
    tostring(errd):find("P Icone: 2 libri diversi", 1, true) ~= nil)
end

print("---- 10) WAYPOINT NATIVO (percorso principale; diag 0.1.24: tutte P) ----")
-- 0.1.24: il set di API di WaypointsNative e' CONFERMATO in gioco:
--   UiMapPoint.CreateFromCoordinates(mapID, x/100, y/100, 0)
--   C_Map.SetUserWaypoint(mapPoint)
--   C_SuperTrack.SetSuperTrackedUserWaypoint(true)
-- GetBestMapForUnit/GetMapInfo/CanSetUserWaypointOnMap coprono /libri zona.
-- Il mock registra gli argomenti: qui verifichiamo che OpenBookMap passi
-- la mapID giusta e le coordinate gia' 0-100 -> /100 (come WaypointsNative).
LibreriaTrackerDB.overrides[books[1].key] = { mapID = 3510 }

local c2 = chatCount()
ptry("OpenBookMap (waypoint nativo) senza eccezioni", function()
  LibreriaTracker.OpenBookMap(books[1])
end)
check("Waypoint: SetUserWaypoint chiamata", (Mock.waypointCalls or 0) >= 1,
  "chiamate=" .. tostring(Mock.waypointCalls))
local wp10 = Mock.lastWaypoint
check("Waypoint: mapPoint con mapID=3510 e coordinate /100",
  wp10 ~= nil and wp10.__mapPoint == true and wp10.mapID == 3510
  and wp10.x == books[1].x / 100 and wp10.y == books[1].y / 100,
  wp10 and (string.format("%s %s,%s", tostring(wp10.mapID),
    tostring(wp10.x), tostring(wp10.y))) or "nessun waypoint")
check("Waypoint: SuperTrack.SetSuperTrackedUserWaypoint attivato",
  (Mock.superTrackCalls or 0) >= 1, "chiamate=" .. tostring(Mock.superTrackCalls))
check("Waypoint: feedback 'Waypoint impostato' emesso",
  chatHasSince(c2, "Waypoint impostato"))
check("Waypoint: NON stampa il fallback '[pin non impostabile]'",
  not chatHas("pin non impostabile"))

-- Click sinistro ora che il mapID e' imparato: stessa happy path (waypoint).
local row1b = Mock.frameByName["LibreriaTrackerRow1"]
local wpBefore = Mock.waypointCalls or 0
local onClick1b = row1b and row1b:GetScript("OnMouseDown")
if type(onClick1b) == "function" then
  ptry("Click sinistro riga 1 con mapID imparato senza eccezioni", function()
    onClick1b(row1b, "Left")
  end)
  check("Click sinistro: waypoint impostato (mapID imparato)",
    (Mock.waypointCalls or 0) > wpBefore,
    "waypointCalls=" .. tostring(Mock.waypointCalls))
end

print("---- 10b) VIA LEGACY (client vecchio simulato: set nuovo spento) ----")
-- Compatibilita' col set vecchio (OpenMapFrame/SetMapToMap/MapPins.AddMapPin,
-- oggi ASSENTE in 12.x): simulo un client che ce l'ha (e il set nuovo NON
-- ce l'ha), verificando che il ripiego di OpenBookMap resti corretto.
local savedNew = {
  UiMapPoint = UiMapPoint, C_SuperTrack = C_SuperTrack,
  canSet = C_Map.CanSetUserWaypointOnMap, setWP = C_Map.SetUserWaypoint,
}
UiMapPoint = nil
C_SuperTrack = nil
C_Map.CanSetUserWaypointOnMap = nil
C_Map.SetUserWaypoint = nil
MapPins = {
  AddMapPin = function(params)
    Mock.pinCalls = Mock.pinCalls + 1
    Mock.lastPin = params
    return true
  end,
}
C_Map.OpenMapFrame = function()
  Mock.mapOpened = (Mock.mapOpened or 0) + 1
  return true
end
C_Map.SetMapToMap = function(mid)
  Mock.mapID = mid
end

ptry("OpenBookMap (via legacy) senza eccezioni", function()
  LibreriaTracker.OpenBookMap(books[1])
end)
check("Legacy: OpenMapFrame chiamata", (Mock.mapOpened or 0) >= 1)
check("Legacy: SetMapToMap(3510) chiamata", Mock.mapID == 3510, tostring(Mock.mapID))
check("Legacy: AddMapPin con mapID+coordinate del libro",
  Mock.pinCalls >= 1 and Mock.lastPin ~= nil
  and Mock.lastPin.mapID == 3510
  and Mock.lastPin.x == books[1].x and Mock.lastPin.y == books[1].y
  and Mock.lastPin.label == books[1].name,
  Mock.lastPin and (string.format("%s %s,%s", tostring(Mock.lastPin.mapID),
    tostring(Mock.lastPin.x), tostring(Mock.lastPin.y))) or "nessun pin")
check("Legacy: non stampa il fallback '[pin non impostabile]'",
  not chatHas("pin non impostabile"))
-- Ripristino del set confermato (per le sezioni successive e il diag).
UiMapPoint = savedNew.UiMapPoint
C_SuperTrack = savedNew.C_SuperTrack
C_Map.CanSetUserWaypointOnMap = savedNew.canSet
C_Map.SetUserWaypoint = savedNew.setWP

-- 0.1.33: MapIDs.lua fornisce gli UiMapID statici (Elwynn=1429, Barrens=1413...).
-- Le sezioni 10c e 10d testano il percorso APPRENDIMENTO A CATENA (motivo
-- d'essere del 0.1.27-0.1.29): qui si DISABILITA la tabella statica e la si
-- ripristina a fine 10d. (La priorità override > dump e' coperta in 10e.)
local savedMapIDs = LibreriaTracker_MapIDs
LibreriaTracker_MapIDs = {}

print("---- 10c) WAYPOINT IN-ZONA (0.1.27: la mossa di WaypointsNative) ----")
-- Il giocatore (mock) e' nella Elwynn Forest (3510): la zona di
-- book_001 e' proprio "Elwynn Forest". Con il mapID NON ancora
-- imparato, il click sinistro deve riconoscere la zona, imparare il
-- mapID (override) e impostare il waypoint — come /way di WaypointsNative,
-- che non ha il limite "zona non registrata".
LibreriaTrackerDB.overrides[books[1].key] = nil
local wpC0 = Mock.waypointCalls or 0
local cC = chatCount()
ptry("OpenBookMap (zona attuale riconosciuta) senza eccezioni", function()
  LibreriaTracker.OpenBookMap(books[1])
end)
check("In-zona: mapID 3510 auto-appreso (override salvato)",
  LibreriaTrackerDB.overrides[books[1].key] ~= nil
  and LibreriaTrackerDB.overrides[books[1].key].mapID == 3510,
  tostring(LibreriaTrackerDB.overrides[books[1].key]
    and LibreriaTrackerDB.overrides[books[1].key].mapID))
check("In-zona: waypoint impostato", (Mock.waypointCalls or 0) > wpC0,
  "waypointCalls=" .. tostring(Mock.waypointCalls))
check("In-zona: feedback 'zona attuale' emesso", chatHasSince(cC, "zona attuale"))

-- book_002 (Tirisfal Glades) NON e' nella zona attuale: nessun
-- waypoint, nessun apprendimento, fallback nel messaggio.
local wpC1 = Mock.waypointCalls or 0
local cD = chatCount()
ptry("OpenBookMap (zona diversa) senza eccezioni", function()
  LibreriaTracker.OpenBookMap(books[2])
end)
check("Fuori-zona: nessun waypoint", (Mock.waypointCalls or 0) == wpC1)
check("Fuori-zona: fallback 'mapID zona sconosciuto'",
  chatHasSince(cD, "mapID zona sconosciuto"))
check("Fuori-zona: book_002 NON impara il mapID",
  LibreriaTrackerDB.overrides[books[2].key] == nil
  or LibreriaTrackerDB.overrides[books[2].key].mapID == nil)

-- ZoneNameMatches: unit test del matcher (esposto in 0.1.27).
local zm = LibreriaTracker.ZoneNameMatches
check("Matcher: uguali (case-insensibile)",
  zm("Elwynn Forest", "elwynn forest") == true)
check("Matcher: contenuta ('Feralas' in 'Vilferale (Feralas)')",
  zm("Feralas", "Vilferale (Feralas)") == true)
check("Matcher: 2 parole comuni (Stranglethorn / Vale)",
  zm("Stranglethorn Vale", "Vale of Stranglethorn") == true)
check("Matcher: nomi diversi -> false",
  zm("Tirisfal Glades", "Elwynn Forest") == false)
check("Matcher: input non stringa -> false (no crash)",
  zm(nil, "Elwynn Forest") == false)

-- 0.1.30: il mock NON espone "mapName" (come il client reale, diag 0.1.29):
-- il nome va risolto dal campo "name" tramite mapNameOf. Verifichiamo che
-- GetCurrentMapChain restituisca il nome corretto nonostante l'assenza di mapName.
local chain0 = LibreriaTracker.GetCurrentMapChain and LibreriaTracker.GetCurrentMapChain() or {}
check("0.1.30: nome mappa risolto da campo 'name' (mock senza 'mapName')",
  #chain0 >= 1 and chain0[1].name == "Elwynn Forest",
  "catena[1].name=" .. tostring(chain0[1] and chain0[1].name))

print("---- 10d) CATENA MAPPE (0.1.29: distretto -> zona padre) ----")
-- 0.1.31: mock in stile classic, nomi INGLISI (come il client reale,
-- diag 0.1.30): giocatore nel DISTRETTO 8888 ("Badlands"), parentMapID
-- -> 7777 ("Eastern Plaguelands"), parentMapID -> 7776 ("Azeroth").
-- book_035 (A Study of the Light) ha zona "Eastern Plaguelands" = la
-- zona PADRE: 0.1.29 cammina la catena e deve salvare il mapID 7777
-- (la mappa PADRE, non il distretto), poi impostare il waypoint.
-- book_022 (Mummies) ha zona "Badlands" = la best map stessa (8888).
local bookBadlands = books[22]
local bookEPL = books[35]
check("Premessa 10d: book_022 zona 'Badlands', book_035 zona 'Eastern Plaguelands' (0.1.31)",
  bookBadlands.zone == "Badlands" and bookEPL.zone == "Eastern Plaguelands",
  tostring(bookBadlands.zone) .. " / " .. tostring(bookEPL.zone))
check("Premessa 10d: mock catena Badlands(8888) -> EPL(7777) -> Azeroth(7776)",
  Mock.maps[8888] ~= nil and Mock.maps[8888].parentMapID == 7777
  and Mock.maps[7777].parentMapID == 7776,
  "Mock.maps")
LibreriaTrackerDB.overrides[bookBadlands.key] = nil
LibreriaTrackerDB.overrides[bookEPL.key] = nil
Mock.bestMap = 8888
local wpD0 = Mock.waypointCalls or 0
local cE = chatCount()
ptry("OpenBookMap (giocatore nel distretto, libro nella zona padre)", function()
  LibreriaTracker.OpenBookMap(bookEPL)
end)
check("Catena: mapID 7777 (PADRE) auto-appreso, non il distretto 8888",
  LibreriaTrackerDB.overrides[bookEPL.key] ~= nil
  and LibreriaTrackerDB.overrides[bookEPL.key].mapID == 7777,
  tostring(LibreriaTrackerDB.overrides[bookEPL.key]
    and LibreriaTrackerDB.overrides[bookEPL.key].mapID))
check("Catena: waypoint impostato", (Mock.waypointCalls or 0) > wpD0,
  "waypointCalls=" .. tostring(Mock.waypointCalls))
check("Catena: feedback 'zona attuale' emesso", chatHasSince(cE, "zona attuale"))
if Mock.lastWaypoint then
  check("Catena: il waypoint e' sulla mappa 7777 (spazio coordinate corretto)",
    Mock.lastWaypoint.mapID == 7777,
    "mapID waypoint=" .. tostring(Mock.lastWaypoint.mapID))
end

-- /libri zona <n> NEL DISTRETTO: deve scegliere la voce della catena che
-- corrisponde per nome (7777), NON la best map (8888).
LibreriaTrackerDB.overrides[bookEPL.key] = nil
local cF = chatCount()
ptry("/libri zona (giocatore nel distretto) senza eccezioni", function()
  LibreriaTracker.LearnBookMapID(bookEPL)
end)
check("Zona singolo: mapID 7777 scelto dalla catena (non il distretto)",
  LibreriaTrackerDB.overrides[bookEPL.key] ~= nil
  and LibreriaTrackerDB.overrides[bookEPL.key].mapID == 7777,
  tostring(LibreriaTrackerDB.overrides[bookEPL.key]
    and LibreriaTrackerDB.overrides[bookEPL.key].mapID))

-- 0.1.31: zona del libro = la BEST MAP stessa (8888 "Badlands"):
-- match sulla prima voce della catena, waypoint su 8888.
LibreriaTrackerDB.overrides[bookBadlands.key] = nil
local wpD1 = Mock.waypointCalls or 0
local cE2 = chatCount()
ptry("OpenBookMap (libro nella best map, 8888)", function()
  LibreriaTracker.OpenBookMap(bookBadlands)
end)
check("Catena: mapID 8888 (best map) auto-appreso per zona 'Badlands'",
  LibreriaTrackerDB.overrides[bookBadlands.key] ~= nil
  and LibreriaTrackerDB.overrides[bookBadlands.key].mapID == 8888,
  tostring(LibreriaTrackerDB.overrides[bookBadlands.key]
    and LibreriaTrackerDB.overrides[bookBadlands.key].mapID))
check("Catena: waypoint impostato (best map)", (Mock.waypointCalls or 0) > wpD1,
  "waypointCalls=" .. tostring(Mock.waypointCalls))
check("Catena: feedback 'zona attuale' emesso (best map)", chatHasSince(cE2, "zona attuale"))

-- Zona del libro NON presente in nessuna voce della catena:
-- /libri zona <n> salva comunque la best map (8888) — deve SEMPRE imparare.
local book002 = books[2]
LibreriaTrackerDB.overrides[book002.key] = nil
local cG = chatCount()
ptry("/libri zona (zona non in catena) senza eccezioni", function()
  LibreriaTracker.LearnBookMapID(book002)
end)
check("Zona singolo: nessuna voce in catena -> best map (8888) salvata",
  LibreriaTrackerDB.overrides[book002.key] ~= nil
  and LibreriaTrackerDB.overrides[book002.key].mapID == 8888,
  tostring(LibreriaTrackerDB.overrides[book002.key]
    and LibreriaTrackerDB.overrides[book002.key].mapID))
check("Zona singolo: feedback 'salvato' emesso", chatHasSince(cG, "salvato"))
Mock.bestMap = 3510
LibreriaTracker_MapIDs = savedMapIDs -- ripristino (0.1.33)

print("---- 10e) MAPIDs.LUA (0.1.33: dump statico zona->UiMapID) ----")
-- Tabella dal dump MapDumper 25-11-2026 (ID strilciati dal client: stesso
-- spazio di UiMapPoint.CreateFromCoordinates). Verifiche:
--   * API esposta + risoluzioni dirette (inclusa "Westfall / Loch Modan");
--   * copertura 40/40 delle zone di Data.lua;
--   * priorità: override imparato > book.mapID > dump;
--   * WAYPOINT "DA QUALSIASI POSIZIONE": giocatore su una mappa ignota al
--     mock (99999, non nella catena di nessun libro) -> il pin esce lo
--     stesso, grazie alla sola tabella statica.
check("MapIDs: tabella globale caricata (non vuota)",
  type(LibreriaTracker_MapIDs) == "table" and next(LibreriaTracker_MapIDs) ~= nil,
  "type=" .. tostring(LibreriaTracker_MapIDs))
check("MapIDs: API ZoneMapID esposta",
  LibreriaTracker ~= nil and type(LibreriaTracker.ZoneMapID) == "function")
check("MapIDs: Elwynn Forest -> 1429",
  LibreriaTracker.ZoneMapID and LibreriaTracker.ZoneMapID("Elwynn Forest") == 1429,
  tostring(LibreriaTracker and LibreriaTracker.ZoneMapID and LibreriaTracker.ZoneMapID("Elwynn Forest")))
check("MapIDs: The Barrens -> 1413",
  LibreriaTracker.ZoneMapID("The Barrens") == 1413,
  tostring(LibreriaTracker.ZoneMapID("The Barrens")))
check("MapIDs: 'Westfall / Loch Modan' -> 1436 (prima parte)",
  LibreriaTracker.ZoneMapID("Westfall / Loch Modan") == 1436,
  tostring(LibreriaTracker.ZoneMapID("Westfall / Loch Modan")))
check("MapIDs: case-insensibile ('elwynn forest')",
  LibreriaTracker.ZoneMapID("elwynn forest") == 1429)
check("MapIDs: input non stringa -> nil (no crash)",
  LibreriaTracker.ZoneMapID(nil) == nil)
local resolvedE = 0
for _, b in ipairs(books) do
  local m = b.mapID
  if not m then m = LibreriaTracker.ZoneMapID(b.zone) end
  if m then resolvedE = resolvedE + 1 end
end
check(("MapIDs: copertura zone libri (%d/%d)"):format(resolvedE, #books),
  resolvedE == #books and #books > 0, tostring(resolvedE))
-- Priorità: senza override e senza book.mapID -> il dump decide.
LibreriaTrackerDB.overrides[books[1].key] = nil
check("MapIDs: book_001 GetBookMapID -> 1429 (dal dump)",
  LibreriaTracker.GetBookMapID(books[1]) == 1429,
  tostring(LibreriaTracker.GetBookMapID(books[1])))
LibreriaTrackerDB.overrides[books[1].key] = { mapID = 3510 }
check("MapIDs: override (3510) VINCE sul dump (1429)",
  LibreriaTracker.GetBookMapID(books[1]) == 3510,
  tostring(LibreriaTracker.GetBookMapID(books[1])))
LibreriaTrackerDB.overrides[books[1].key] = nil
check("MapIDs: book_013 (The Barrens) GetBookMapID -> 1413",
  LibreriaTracker.GetBookMapID(books[13]) == 1413,
  tostring(LibreriaTracker.GetBookMapID(books[13])))
-- Waypoint da una posizione NON correlata ad alcun libro: 99999 e' ignota
-- al mock (catena di 1 voce senza nome) -> nessuna via di apprendimento,
-- solo la tabella statica puo' produrre il pin.
Mock.bestMap = 99999
local wpE0 = Mock.waypointCalls or 0
local cH = chatCount()
ptry("OpenBookMap book_001 da posizione ignota senza eccezioni", function()
  LibreriaTracker.OpenBookMap(books[1])
end)
check("MapIDs: waypoint impostato 'da qualsiasi posizione'",
  (Mock.waypointCalls or 0) > wpE0, "waypointCalls=" .. tostring(Mock.waypointCalls))
if Mock.lastWaypoint then
  check("MapIDs: il waypoint e' sulla mappa 1429 (spazio ID del dump)",
    Mock.lastWaypoint.mapID == 1429, "mapID=" .. tostring(Mock.lastWaypoint.mapID))
end
check("MapIDs: nessun apprendimento nell'override (bastava la tabella)",
  LibreriaTrackerDB.overrides[books[1].key] == nil,
  "override=" .. tostring(LibreriaTrackerDB.overrides[books[1].key]
    and LibreriaTrackerDB.overrides[books[1].key].mapID))
Mock.bestMap = 3510

print("---- 12) WATCHDOG anti-drag-inceppato (0.1.32: 'click morti') ----")
local uiX = LibreriaTracker and LibreriaTracker.UI
check("UI: StopDrag esposto (0.1.32)", uiX ~= nil and type(uiX.StopDrag) == "function")
check("UI: DragWatch esposto (0.1.32)", uiX ~= nil and type(uiX.DragWatch) == "function")
if uiX and type(uiX.DragWatch) == "function" then
  -- Scenaria 0.1.31: l'utente trascina la finestra e rilascia SULLE RIGHE
  -- (o fuori dalla finestra): l'OnMouseUp della titlebar NON scatta
  -- (OnMouseLeave rifiutato dal client) -> UI.dragging resta true e la
  -- finestra inghiotte TUTTI i click (sinistro E destro). Il watchdog
  -- (OnUpdate + GetTime) deve fermare il drag dopo 4 secondi.
  uiX.dragging = true
  uiX.dragStart = 0
  local t0 = GetTime()
  ptry("DragWatch a t+0 (dentro i 4s)", function() uiX.DragWatch() end)
  check("Watchdog: t+0 — drag ancora attivo (trascinamento reale)",
    uiX.dragging == true)
  Mock.clock = t0 + 5 -- oltre la finestra di 4s
  ptry("DragWatch a t+5 (oltre i 4s)", function() uiX.DragWatch() end)
  check("Watchdog: dopo 4s il drag si ferma da solo (finestra sbloccata)",
    uiX.dragging == false)
  -- Un click sulla riga (probe 0.1.32) non deve piu' trovare la finestra
  -- bloccata: il handler OnMouseDown della riga 1 e' ancora intatto.
  local rowP = Mock.frameByName["LibreriaTrackerRow1"]
  check("Click: riga 1 ha OnMouseDown (probe 0.1.32)",
    rowP ~= nil and type(rowP:GetScript("OnMouseDown")) == "function")
end

print("---- 13) I18N 0.1.34 (/libri IT + /books EN, lingua STICKY) ----")
-- 0.1.34: nuovo file Lang.lua (LT it/en + LT.t) e doppio slash command:
--   /libri = italiano, /books = inglese, STESO engine Parse.
-- STICKY: l'ultimo comando usato decide la lingua degli output successivi
-- (LT.cur). Il mock NON ha ChatCommands -> entrambi stanno in SlashCmdList.
-- Le zone/nomi/coordinate dei libri restano invariati in entrambe le lingue.
check("i18n: LT presente con tavole it/en",
  type(LT) == "table" and type(LT.it) == "table" and type(LT.en) == "table")
local books_cmd = SlashCmdList["BOOKS"]
check("i18n: SlashCmdList['BOOKS'] registrato (wrapper EN)",
  type(books_cmd) == "function")

if type(books_cmd) == "function" then
  local cB0 = chatCount()
  books_cmd("fatto 3")
  check("i18n: /books fatto 3 -> book_003 consegnato",
    LibreriaTracker.IsDone(books[3]) == true)
  check("i18n: /books fatto 3 -> conferma IN INGLESE (Delivered)",
    chatHasSince(cB0, "Delivered") and chatHasSince(cB0, books[3].name))
  check("i18n: lingua STICKY su 'en' dopo /books", LT.cur == "en")

  local cB1 = chatCount()
  books_cmd("undo 3")
  check("i18n: /books undo 3 -> segno rimosso",
    LibreriaTracker.IsDone(books[3]) == false)
  check("i18n: /books undo 3 -> conferma IN INGLESE (Mark removed)",
    chatHasSince(cB1, "Mark removed") and chatHasSince(cB1, books[3].name))

  local cB2 = chatCount()
  books_cmd("help")
  check("i18n: /books help -> intestazione INGLESE (Commands:)",
    chatHasSince(cB2, "Commands:"))
  check("i18n: /books help -> riga EN 'done <n|name>'",
    chatHasSince(cB2, "/books done <n|name>"))

  -- diag EN: stesso report del diag IT, ma con i NOMI dei check in inglese.
  local okE, errE = pcall(function() books_cmd("diag") end)
  check("i18n: /books diag -> errore con report EN (copiabile dal dialogo)",
    okE == false
    and tostring(errE):find("DIAG", 1, true) ~= nil
    and tostring(errE):find("Icons: 2 different books", 1, true) ~= nil
    and tostring(errE):find("MapIDs: book zones resolved (40/40)", 1, true) ~= nil)

  -- sticky torna su IT con /libri (stesso comando, lingua diversa)
  local cI0 = chatCount()
  libri("fatto 3")
  check("i18n: /libri fatto 3 (dopo EN) -> conferma IN ITALIANO (Consegnato)",
    chatHasSince(cI0, "Consegnato") and chatHasSince(cI0, books[3].name))
  check("i18n: lingua STICKY torna su 'it' dopo /libri", LT.cur == "it")
  check("i18n: book_003 di nuovo consegnato",
    LibreriaTracker.IsDone(books[3]) == true)
  -- cleanup: rimetto book_003 a non-consegnato (stato finale pulito)
  libri("annulla 3")
  check("i18n: cleanup book_003 (annulla 3) -> segno rimosso",
    LibreriaTracker.IsDone(books[3]) == false)
end

print("---- 14) PULSANTE 'LIBRI' (0.1.36: accanto alla minimappa) ----")
-- Livello nel mock: A (MinimapFrame presente e visibile).
-- Requisito chiave (0.1.35, ancora valido): pulsante nascosto = click INERTE.
local mb = LibreriaTracker and LibreriaTracker.MapButton
check("MapBtn: modulo MapButton esposto", mb ~= nil)
check("MapBtn: pulsante creato (Livello A: minimappa, nel mock)",
  mb ~= nil and mb.btn ~= nil and mb.mode == "A",
  mb and ("mode=" .. tostring(mb.mode) .. " btn=" .. tostring(mb.btn ~= nil)) or "mb=nil")
local mbBtn = mb and mb.btn
local win = Mock.frameByName["LibreriaTrackerFrame"]
local miniF = Mock.frameByName["MinimapFrame"]
-- 0.1.43: tick del drag-rotate (frame dedicato creato da MapButton.lua):
-- serve a simulare il RILASCIO, che dal 0.1.43 finalizza il click.
local dragFrame = Mock.frameByName["LibreriaTrackerMapBtnDragTick"]
local dragTick = dragFrame and dragFrame:GetScript("OnUpdate")

if mb and mbBtn and miniF then
  -- Stato iniziale: minimappa visibile -> pulsante VISIBILE (sempre, non
  -- solo con la mappa aperta: e' un pulsante minimappa).
  check("MapBtn: minimappa visibile -> pulsante visibile (sempre)",
    mbBtn:IsShown() == true)
  local w0 = win:IsShown()
  ptry("MapBtn: click sinistro (LeftButton) senza eccezioni", function()
    mbBtn:GetScript("OnMouseDown")(mbBtn, "LeftButton")
  end)
  -- 0.1.43: il toggle e' al RILASCIO (il mousedown e' l'inizio del press,
  -- cosi' il trascinamento non apre la finestra); OnMouseUp finalizza.
  ptry("MapBtn: rilascio (OnMouseUp) senza eccezioni", function()
    mbBtn:GetScript("OnMouseUp")(mbBtn, "LeftButton")
  end)
  check("MapBtn: click toglia la finestra (apri/chiudi)", win:IsShown() == (not w0))

  -- OnClick secondario della stessa press: anti-doppio-toggle lo blocca.
  local w1 = win:IsShown()
  ptry("MapBtn: OnClick immediato (stessa press) senza eccezioni", function()
    mbBtn:GetScript("OnClick")(mbBtn, "LeftButton")
  end)
  check("MapBtn: anti-doppio-toggle blocca il secondo evento (< 0.5s)",
    win:IsShown() == w1)

  -- Minimappa NASCOSTA (es. addon che la nasconde): pulsante nascosto,
  -- click INERTE (requisito 0.1.35).
  miniF:Hide()
  ptry("MapBtn: Sync dopo minimappa nascosta", function() mb.Sync() end)
  check("MapBtn: minimappa nascosta -> pulsante nascosto",
    mbBtn:IsShown() == false)
  local w2 = win:IsShown()
  Mock.clock = Mock.clock + 10 -- oltre la finestra anti-doppio-toggle
  ptry("MapBtn: click con minimappa nascosta senza eccezioni", function()
    mbBtn:GetScript("OnMouseDown")(mbBtn, "LeftButton")
  end)
  check("MapBtn: minimappa nascosta -> click inerte (finestra invariata)",
    win:IsShown() == w2)

  -- Pulsante nascosto A MANO (da un altro addon): click INERTE; Sync
  -- (watchdog) ripristina la visibilita' quando la minimappa e' aperta.
  miniF:Show()
  ptry("MapBtn: Sync dopo minimappa ri-visibile", function() mb.Sync() end)
  check("MapBtn: minimappa ri-visibile -> pulsante visibile",
    mbBtn:IsShown() == true)
  mbBtn:Hide() -- simulazione: un altro addon lo nasconde
  local w3 = win:IsShown()
  Mock.clock = Mock.clock + 10
  ptry("MapBtn: click su pulsante nascosto a mano senza eccezioni", function()
    mbBtn:GetScript("OnMouseDown")(mbBtn, "LeftButton")
  end)
  check("MapBtn: pulsante nascosto a mano -> click inerte", win:IsShown() == w3)
  ptry("MapBtn: Sync di ripristino", function() mb.Sync() end)
  check("MapBtn: Sync ripristina la visibilita' (auto-guarigione)",
    mbBtn:IsShown() == true)

  -- /libri pulsante off|on: setting salvato + visibilita' + click inerte.
  ptry("/libri pulsante off senza eccezioni", function() libri("pulsante off") end)
  check("/libri pulsante off: salvato false + pulsante nascosto",
    LibreriaTrackerDB.settings.mapButton == false and mbBtn:IsShown() == false)
  Mock.clock = Mock.clock + 10
  local w4 = win:IsShown()
  ptry("MapBtn: click con setting OFF senza eccezioni", function()
    mbBtn:GetScript("OnMouseDown")(mbBtn, "LeftButton")
  end)
  check("MapBtn: setting off -> click inerte (finestra invariata)", win:IsShown() == w4)
  ptry("/libri pulsante on senza eccezioni", function() libri("pulsante on") end)
  check("/libri pulsante on: salvato true + pulsante visibile",
    LibreriaTrackerDB.settings.mapButton == true and mbBtn:IsShown() == true)
end

print("---- 15) TRASCINAMENTO finestra (0.1.38: draggable dalla titlebar) ----")
-- Causa storica: questo client consegna il sinistro come "LeftButton"
-- (0.1.28), ma la titlebar accettava solo "Left" -> finestra non draggable.
-- 0.1.38: drag MANUALE (OnUpdate + GetCursorPosition + IsMouseButtonDown),
-- che sposta davvero la finestra via SetPoint.
local uiM = LibreriaTracker and LibreriaTracker.UI
local winM = Mock.frameByName["LibreriaTrackerFrame"]
local barM = Mock.frameByName["LibreriaTrackerTitlebar"]
if uiM and winM and barM then
  local down = barM:GetScript("OnMouseDown")
  local tick = winM:GetScript("OnUpdate")
  check("Trascinamento: titlebar ha OnMouseDown", down ~= nil)
  check("Trascinamento: finestra ha OnUpdate (guida il drag)", tick ~= nil)

  -- Click "LeftButton" (valore REALE del client) -> drag parte.
  Mock.mouseDown[1] = true
  Mock.mouse = { x = 2000, y = 400 }
  ptry("Trascinamento: OnMouseDown LeftButton senza eccezioni", function()
    down(barM, "LeftButton")
  end)
  check("Trascinamento: 'LeftButton' accettato -> drag attivo",
    uiM.dragging == true)
  check("Trascinamento: strategia manuale selezionata",
    uiM.dragStrategy == "manual")

  -- Il cursore si muove (dx=+50, dy=-20) -> tick -> finestra si sposta.
  -- Attenzione clamp: la finestra resta dentro lo schermo.
  -- GetPoint(1) restituisce (point, relativeTo, relativePoint, x, y).
  local _, _, _, x0, y0 = winM:GetPoint(1)
  Mock.mouse = { x = 2050, y = 380 }
  ptry("Trascinamento: tick dopo movimento cursore", function() tick() end)
  local _, _, _, x1, y1 = winM:GetPoint(1)
  check("Trascinamento: finestra segue il cursore (x)",
    type(x1) == "number" and x1 ~= x0)
  check("Trascinamento: finestra segue il cursore (y, stesso segno del cursore)",
    type(y1) == "number" and y1 ~= y0 and (y1 - y0) == (-20))

  -- Rilascio del mouse FUORI titlebar (nessun OnMouseUp): il tick
  -- successivo deve fermare il drag (IsMouseButtonDown(1) = false).
  Mock.mouseDown[1] = false
  ptry("Trascinamento: tick dopo rilascio", function() tick() end)
  check("Trascinamento: rilascio -> drag fermato (nessun inceppamento)",
    uiM.dragging == false)

  -- Anche il valore standard "Left" deve essere accettato.
  Mock.mouseDown[1] = true
  ptry("Trascinamento: OnMouseDown Left (standard) senza eccezioni", function()
    down(barM, "Left")
  end)
  check("Trascinamento: 'Left' (client standard) accettato",
    uiM.dragging == true)
  ptry("Trascinamento: OnMouseUp senza eccezioni", function()
    barM:GetScript("OnMouseUp")(barM, "Left")
  end)
  check("Trascinamento: OnMouseUp ferma il drag", uiM.dragging == false)

  -- Click DESTRO sulla titlebar: non deve mai partire il drag.
  ptry("Trascinamento: OnMouseDown RightButton senza eccezioni", function()
    down(barM, "RightButton")
  end)
  check("Trascinamento: destro non parte il drag", uiM.dragging == false)
  ptry("Trascinamento: OnMouseDown RighButton (valore 0.1.28) senza eccezioni", function()
    down(barM, "RighButton")
  end)
  check("Trascinamento: 'RighButton' non parte il drag", uiM.dragging == false)

  -- La finestra deve restare spostata (posizione persiste dopo il drag).
  local _, _, _, x2 = winM:GetPoint(1)
  check("Trascinamento: posizione finale != posizione iniziale", x2 ~= x0)
end

print("---- 16) NOTIFICA ZONA (0.1.40: libri mancanti nella zona) ----")
local zn = LibreriaTracker and LibreriaTracker.ZoneNotice
check("ZNotifica: modulo esposto (ZoneNotice)", zn ~= nil)
check("ZNotifica: frame + barra + X costruiti",
  zn ~= nil and zn.frame ~= nil and zn.titlebar ~= nil and zn.closeBtn ~= nil,
  zn and ("frame=" .. tostring(zn.frame ~= nil)
    .. " bar=" .. tostring(zn.titlebar ~= nil)
    .. " X=" .. tostring(zn.closeBtn ~= nil)) or "zn=nil")
check("ZNotifica: abilitata di default (default ON)",
  zn ~= nil and zn.IsEnabled() == true)

if zn and zn.frame then
  -- 1) Elwynn (3510, default del mock): book_001 mancante -> 1 riga.
  --    (Se una sezione precedente ha fatto fatto/annulla, Core.RefreshUI
  --    ha gia' valutato la zona e la notifica e' gia' aperta: corretto.)
  Mock.bestMap = 3510
  ptry("ZNotifica: Evaluate in Elwynn senza eccezioni", function() zn.Evaluate() end)
  local pendA = zn.PendingBooks()
  check("ZNotifica: Elwynn -> 1 libro mancante (book_001)",
    type(pendA) == "table" and #pendA == 1 and pendA[1].key == "book_001",
    "pending=" .. (type(pendA) == "table" and tostring(#pendA) or "?"))
  check("ZNotifica: notifica VISIBILE in Elwynn", zn.frame:IsShown() == true)

  local rowA = Mock.frameByName["LibreriaTrackerZoneNoticeRow1"]
  check("ZNotifica: riga 1 costruita con OnMouseDown",
    rowA ~= nil and rowA:GetScript("OnMouseDown") ~= nil)
  local wpA0 = Mock.waypointCalls or 0
  local cA = chatCount()
  ptry("ZNotifica: click sinistro riga (LeftButton) senza eccezioni", function()
    rowA:GetScript("OnMouseDown")(rowA, "LeftButton")
  end)
  check("ZNotifica: click riga -> WAYPOINT impostato (come la lista)",
    (Mock.waypointCalls or 0) > wpA0,
    "waypointCalls=" .. tostring(Mock.waypointCalls))
  check("ZNotifica: feedback 'Waypoint impostato' emesso",
    chatHasSince(cA, "Waypoint impostato"))
  -- Destro sulla riga: NON fa nulla (niente consegna accidentale).
  local wpA1 = Mock.waypointCalls or 0
  ptry("ZNotifica: click destro riga (RightButton) senza eccezioni", function()
    rowA:GetScript("OnMouseDown")(rowA, "RightButton")
  end)
  check("ZNotifica: click destro NON imposta il waypoint",
    (Mock.waypointCalls or 0) == wpA1)

  -- 2) Badlands (8888) + catena padre: 4 libri mancanti (book_022 Badlands
  --    + book_035/036/037 Eastern Plaguelands = zona PADRE della catena).
  Mock.bestMap = 8888
  ptry("ZNotifica: Evaluate in Badlands senza eccezioni", function() zn.Evaluate() end)
  local pendB = zn.PendingBooks()
  check("ZNotifica: Badlands+catena -> 4 libri (022, 035, 036, 037)",
    type(pendB) == "table" and #pendB == 4,
    "pending=" .. (type(pendB) == "table" and tostring(#pendB) or "?"))
  local allShown = true
  for i = 1, 4 do
    local r = Mock.frameByName["LibreriaTrackerZoneNoticeRow" .. i]
    if not (r and r:IsShown()) then allShown = false end
  end
  check("ZNotifica: 4 righe visibili (zona multipla)",
    allShown and zn.frame:IsShown() == true)

  -- 3) Refresh IMMEDIATO: consegna book_022 -> la riga sparisce subito.
  local cB = chatCount()
  ptry("/libri fatto 22 (in zona) senza eccezioni", function() libri("fatto 22") end)
  check("ZNotifica: fatto 22 -> book_022 consegnato",
    LibreriaTracker.IsDone(books[22]) == true)
  check("ZNotifica: fatto 22 -> refresh immediato, 3 libri rimasti",
    type(zn.PendingBooks()) == "table" and #zn.PendingBooks() == 3,
    "pending=" .. tostring(zn.PendingBooks() and #zn.PendingBooks() or "?"))
  check("ZNotifica: finestra ancora visibile (restano libri)",
    zn.frame:IsShown() == true)
  local rowB4 = Mock.frameByName["LibreriaTrackerZoneNoticeRow4"]
  check("ZNotifica: riga 4 (in piu') ora nascosta",
    rowB4 == nil or rowB4:IsShown() == false)
  ptry("cleanup: /libri annulla 22", function() libri("annulla 22") end)
  check("ZNotifica: annulla 22 -> 4 libri di nuovo in zona",
    type(zn.PendingBooks()) == "table" and #zn.PendingBooks() == 4)

  -- 4) X = chiudi: la zona resta ignorata fino a zona nuova/login.
  local cC = chatCount()
  ptry("ZNotifica: click X (OnMouseDown) senza eccezioni", function()
    zn.closeBtn:GetScript("OnMouseDown")(zn.closeBtn, "LeftButton")
  end)
  check("ZNotifica: X -> finestra chiusa", zn.frame:IsShown() == false)
  ptry("ZNotifica: Evaluate dopo X (stessa zona) senza eccezioni", function()
    zn.Evaluate()
  end)
  check("ZNotifica: X -> non riappare nella STESSA zona",
    zn.frame:IsShown() == false)

  -- Nuova zona (7777 Eastern Plaguelands diretta) -> riappare.
  Mock.bestMap = 7777
  ptry("ZNotifica: Evaluate in Eastern Plaguelands senza eccezioni", function()
    zn.Evaluate()
  end)
  check("ZNotifica: nuova zona -> riappare (035/036/037)",
    zn.frame:IsShown() == true
    and type(zn.PendingBooks()) == "table" and #zn.PendingBooks() == 3)

  -- 5) /libri notifiche off|on (default ON) + /books notice (EN, sticky).
  local cD = chatCount()
  ptry("/libri notifiche off senza eccezioni", function() libri("notifiche off") end)
  check("ZNotifica: off -> salvato false + finestra chiusa subito",
    LibreriaTrackerDB.settings.zoneNotice == false and zn.frame:IsShown() == false)
  check("ZNotifica: off -> conferma in chat",
    chatHasSince(cD, "Notifica zona disattivata"))
  ptry("ZNotifica: Evaluate con setting off senza eccezioni", function()
    zn.Evaluate()
  end)
  check("ZNotifica: off -> non riappare in zona", zn.frame:IsShown() == false)
  local cE = chatCount()
  ptry("/libri notifiche on senza eccezioni", function() libri("notifiche on") end)
  check("ZNotifica: on -> salvato true + riappare SUBITO",
    LibreriaTrackerDB.settings.zoneNotice == true and zn.frame:IsShown() == true)
  check("ZNotifica: on -> conferma in chat",
    chatHasSince(cE, "Notifica zona ATTIVA"))
  local cF = chatCount()
  ptry("/books notice off (EN) senza eccezioni", function() books_cmd("notice off") end)
  check("ZNotifica: /books notice off -> conferma EN + salvato false",
    chatHasSince(cF, "Zone notice disabled")
    and LibreriaTrackerDB.settings.zoneNotice == false)
  ptry("/books notice on (EN) senza eccezioni", function() books_cmd("notice on") end)
  check("ZNotifica: /books notice on -> riattivata",
    LibreriaTrackerDB.settings.zoneNotice == true)

  -- 6) WATCHDOG zona: cambio zona rilevato al tick (anche senza evento).
  local zwFrame = Mock.frameByName["LibreriaTrackerZoneNoticeZw"]
  local zwtick = zwFrame and zwFrame:GetScript("OnUpdate")
  check("ZNotifica: watchdog zona presente (frame con OnUpdate)", zwtick ~= nil)
  if zwtick then
    Mock.bestMap = 7776 -- Azeroth: nessun libro -> niente notifica
    Mock.clock = Mock.clock + 5 -- oltre il throttle di 1s
    ptry("ZNotifica: watchdog tick senza eccezioni", function() zwtick() end)
    check("ZNotifica: watchdog -> zona senza libri -> niente notifica",
      zn.frame:IsShown() == false)
  end

  -- 7) DRAG dalla barra alta (pattern UI.lua 0.1.38/39).
  local zbar = zn.titlebar
  local zdown = zbar and zbar:GetScript("OnMouseDown")
  local zup = zbar and zbar:GetScript("OnMouseUp")
  local ztick = zn.frame and zn.frame:GetScript("OnUpdate")
  check("ZNotifica: barra con OnMouseDown + finestra con OnUpdate",
    zdown ~= nil and zup ~= nil and ztick ~= nil)
  if zdown and zup and ztick then
    Mock.mouseDown[1] = true
    Mock.mouse = { x = 1000, y = 800 }
    ptry("ZNotifica: OnMouseDown RightButton senza eccezioni", function()
      zdown(zbar, "RightButton")
    end)
    check("ZNotifica: destro NON parte il drag", zn.dragging == false)
    ptry("ZNotifica: OnMouseDown LeftButton senza eccezioni", function()
      zdown(zbar, "LeftButton")
    end)
    check("ZNotifica: 'LeftButton' -> drag attivo", zn.dragging == true)
    local _, _, _, zx0, zy0 = zn.frame:GetPoint(1)
    ptry("ZNotifica: tick 1 (acquisizione cursore) senza eccezioni", function()
      ztick()
    end)
    Mock.mouse = { x = 1050, y = 780 }
    ptry("ZNotifica: tick 2 (movimento) senza eccezioni", function() ztick() end)
    local _, _, _, zx1, zy1 = zn.frame:GetPoint(1)
    check("ZNotifica: finestra segue il cursore (x)",
      type(zx1) == "number" and zx1 ~= zx0)
    check("ZNotifica: delta y = -20 (stesso segno del cursore)",
      type(zy1) == "number" and (zy1 - zy0) == -20)
    -- Rilascio FUORI dalla barra: il watchdog (OnUpdate) lo ferma.
    Mock.mouseDown[1] = false
    ptry("ZNotifica: tick dopo rilascio senza eccezioni", function() ztick() end)
    check("ZNotifica: rilascio -> drag fermato (niente inceppamento)",
      zn.dragging == false)
    check("ZNotifica: posizione persistita (settings.zoneNoticePos)",
      LibreriaTrackerDB.settings.zoneNoticePos ~= nil
      and type(LibreriaTrackerDB.settings.zoneNoticePos.x) == "number")
    -- Rilascio SOPRA la barra: OnMouseUp diretto ferma il drag.
    Mock.mouseDown[1] = true
    ptry("ZNotifica: OnMouseDown Left (standard) senza eccezioni", function()
      zdown(zbar, "Left")
    end)
    check("ZNotifica: 'Left' (standard) accettato", zn.dragging == true)
    ptry("ZNotifica: OnMouseUp senza eccezioni", function() zup(zbar, "Left") end)
    check("ZNotifica: OnMouseUp ferma il drag", zn.dragging == false)
  end

  -- Stato finale: Elwynn, notifica ignorata (pulizia del test).
  Mock.bestMap = 3510
  ptry("ZNotifica: Evaluate finale senza eccezioni", function() zn.Evaluate() end)
  ptry("ZNotifica: Dismiss finale senza eccezioni", function() zn.Dismiss() end)
  check("ZNotifica: finale -> finestra chiusa", zn.frame:IsShown() == false)
end

-- ---------------------------------------------------------------------------
-- 17. TOAST PIN + LAYOUT NOTIFICA (v0.1.41)
--     a) click riga -> toast VISIBLE "Pin posizionato correttamente" (IT/EN)
--     b) 2a chiamata: frame riusato (niente duplicati), testo aggiornato
--     c) layout: hint SOTTO l'ultima riga (bug 0.1.40: dentro la riga)
--     d) nome riga su UNA riga: troncamento oltre 30 caratteri
-- ---------------------------------------------------------------------------

print("---- 17) TOAST PIN + LAYOUT NOTIFICA (v0.1.41) ----")

do
  local zn = LibreriaTracker.ZoneNotice

  -- Stato deterministico: la sezione 16 finisce con LT.cur="en" (sticky)
  -- e Elwynn DISMISSED (X finale). Pulisco entrambi prima dei check.
  LT.cur = "it"
  if type(zn.dismissed) == "table" then
    for k in pairs(zn.dismissed) do zn.dismissed[k] = nil end
  end
  LibreriaTrackerDB.settings.zoneNotice = true
  Mock.bestMap = 3510
  ptry("17: Evaluate Elwynn senza eccezioni", function() zn.Evaluate() end)
  check("17.0: notifica visibile in Elwynn (1 libro: book_001)",
    zn.frame:IsShown() == true
    and type(zn.PendingBooks()) == "table" and #zn.PendingBooks() == 1)

  -- a) click sinistro riga 1 (book_001) -> toast IT
  local book001 = nil
  for _, b in ipairs(LibreriaTracker_Books) do
    if b.key == "book_001" then book001 = b break end
  end
  local rowA = Mock.frameByName["LibreriaTrackerZoneNoticeRow1"]
  check("17.1a: riga 1 presente (Elwynn)", rowA ~= nil and rowA:GetScript("OnMouseDown") ~= nil)
  if rowA and book001 then
    local wpA0 = Mock.waypointCalls or 0
    ptry("17.1b: click sinistro riga 1", function()
      rowA:GetScript("OnMouseDown")(rowA, "LeftButton")
    end)
    check("17.1c: click riga -> waypoint (comportamento invariato)",
      (Mock.waypointCalls or 0) > wpA0)
    local toast = rawget(_G, "LibreriaTrackerToast")
    local toastFS = rawget(_G, "LibreriaTrackerToastFS")
    check("17.1d: toast: frame creato (nome globale)", type(toast) == "table")
    check("17.1e: toast: FS nominata (riusabile dopo /reload)", type(toastFS) == "table")
    check("17.1f: toast: testo IT con nome libro",
      type(toastFS) == "table"
      and toastFS:GetText()
        == ("Pin posizionato correttamente: %s — apri la mappa (M)"):format(book001.name),
      "atteso=" .. ("Pin posizionato correttamente: %s — apri la mappa (M)"):format(book001.name)
      .. " ottenuto=" .. tostring(toastFS and toastFS:GetText()))
    check("17.1g: toast: finestra mostrata", toast:IsShown() == true)
  end

  -- b) seconda chiamata in EP: frame RIUSATO, testo aggiornato
  Mock.bestMap = 7777
  ptry("17.2: Evaluate EP senza eccezioni", function() zn.Evaluate() end)
  local pendB = zn.PendingBooks()
  check("17.2a: EP: 3 libri mancanti", type(pendB) == "table" and #pendB == 3)
  local firstB = pendB and pendB[1] and pendB[1].name
  local rowB1 = Mock.frameByName["LibreriaTrackerZoneNoticeRow1"]
  local toastBefore = rawget(_G, "LibreriaTrackerToast")
  if rowB1 then
    ptry("17.2b: click sinistro riga 1 EP", function()
      rowB1:GetScript("OnMouseDown")(rowB1, "LeftButton")
    end)
    check("17.2c: toast: frame RIUSATO (stesso oggetto, niente duplicati)",
      type(toastBefore) == "table" and rawget(_G, "LibreriaTrackerToast") == toastBefore)
    check("17.2d: toast: testo aggiornato al nuovo libro",
      type(firstB) == "string"
      and rawget(_G, "LibreriaTrackerToastFS"):GetText()
        == ("Pin posizionato correttamente: %s — apri la mappa (M)"):format(firstB))
  end

  -- b2) lingua EN sticky
  LT.cur = "en"
  if rowB1 then
    ptry("17.3: click sinistro riga 1 EP (EN)", function()
      rowB1:GetScript("OnMouseDown")(rowB1, "LeftButton")
    end)
    check("17.3: toast: testo EN (sticky)",
      type(firstB) == "string"
      and rawget(_G, "LibreriaTrackerToastFS"):GetText()
        == ("Pin set correctly: %s — press M to open the map"):format(firstB))
  end
  LT.cur = "it"

  -- c) layout: hint SOTTO l'ultima riga (bug 0.1.40: "y+14" dentro la riga)
  local hintFS = zn.hintFS
  local rows = zn.rows
  check("17.4a: hintFS e righe esposte per la suite",
    type(hintFS) == "table" and type(rows) == "table" and #rows >= 1)
  if hintFS and rows and #zn.PendingBooks() >= 1 then
    -- GetPoint(1) -> (point, rel, relPoint, x, y): y e' l'indice 5.
    -- Ancoraggio TOPLEFT con y NEGATIVO: piu' in basso = piu' negativo.
    -- Corretto: hint 2px SOTTO il fondo dell'ultima riga (y_hint < y_riga,
    -- distanza ~ROW_H). Errato (0.1.40): hint a +14 DENTRO la riga.
    local _, _, _, _, hy = hintFS:GetPoint(1)
    local _, _, _, _, ry = rows[#zn.PendingBooks()].frame:GetPoint(1)
    check("17.4b: hint SOTTO l'ultima riga (non dentro)",
      type(hy) == "number" and type(ry) == "number" and hy < ry and (ry - hy) >= 20,
      "y_hint=" .. tostring(hy) .. " y_riga=" .. tostring(ry))
  end
  if rows and rows[1] and rows[1].nameFS then
    check("17.5: nome riga su UNA riga (testo pieno, senza capo)",
      type(firstB) == "string" and rows[1].nameFS:GetText() == firstB)
  end

  -- d) nome lungo -> troncamento (niente wrapping su 2-3 righe).
  --    Nota: anche book_037 (41 caratteri) va in troncamento: verifico
  --    quindi che TUTTI i nomi siano <= 30 caratteri e che il nome del
  --    libro finto compaia TRONCATO (primi 27 + "...").
  local fakeName = "Il Grandissimo Manuale della Magia Antichissima dei Re"
  local fakeBook = { key = "book_999", name = fakeName,
                     zone = "Eastern Plaguelands", x = 10.0, y = 10.0 }
  LibreriaTracker_Books[#LibreriaTracker_Books + 1] = fakeBook
  ptry("17.6: Evaluate con libro lungo senza eccezioni", function() zn.Evaluate() end)
  check("17.6a: 4 libri mancanti (3 EP + finto)",
    type(zn.PendingBooks()) == "table" and #zn.PendingBooks() == 4)
  local expected = fakeName:sub(1, 27) .. "..."
  local found, allShort = false, true
  for i = 1, #(zn.rows or {}) do
    local r = zn.rows[i]
    if r and r.nameFS then
      local t = r.nameFS:GetText()
      if type(t) == "string" then
        if #t > 30 then allShort = false end
        if t == expected then found = true end
      end
    end
  end
  check("17.6b: TUTTI i nomi riga <= 30 caratteri (niente wrapping)",
    allShort == true)
  check("17.6c: nome finto TRONCATO = primi 27 caratteri + '...'",
    found == true, "atteso=" .. expected)
  -- rimozione del libro finto (pulizia)
  LibreriaTracker_Books[#LibreriaTracker_Books] = nil
  ptry("17.7: Evaluate dopo rimozione libro finto", function() zn.Evaluate() end)
  check("17.7: libro finto rimosso -> 3 di nuovo",
    type(zn.PendingBooks()) == "table" and #zn.PendingBooks() == 3)
end

-- ---------------------------------------------------------------------------
-- 18. NOTIFICA X VISIBLE (v0.1.42)
--     in gioco la X della notifica NON si vedeva (screenshot utente),
--     mentre quella della finestra principale si: la differenza e' il font
--     object esplicito. Fix: font object + FontString "X" esplicita (le
--     FontString in questo client sono sempre visibili).
-- ---------------------------------------------------------------------------

print("---- 18) NOTIFICA X VISIBLE (v0.1.42) ----")

do
  local zn = LibreriaTracker.ZoneNotice
  check("18.1: pulsante X presente", type(zn.closeBtn) == "table")
  check("18.2: FontString 'X' esplicita presente", type(zn.xFS) == "table")
  check("18.3: testo della FS = 'X'",
    type(zn.xFS) == "table" and zn.xFS:GetText() == "X",
    "ottenuto=" .. tostring(zn.xFS and zn.xFS:GetText()))
  check("18.4: FS ancorata al pulsante (punto impostato)",
    type(zn.xFS) == "table" and zn.xFS:GetPoint(1) ~= nil)
  check("18.5: precondizione - notifica mostrata (EP da sez.17)",
    zn.frame:IsShown() == true)
  ptry("18.6: click sul pulsante X", function()
    zn.closeBtn:GetScript("OnMouseDown")(zn.closeBtn, "LeftButton")
  end)
  check("18.7: click X -> notifica chiusa (comportamento invariato)",
    zn.frame:IsShown() == false)
end

-- ---------------------------------------------------------------------------
-- 19. PULSANTE 'LIBRI' — DRAG-ROTATE (v0.1.43, sensibilita' 0.1.44)
--     richiesta utente: "come gli altri addon, il bottone ruota attorno alla
--     minimappa e salva la posizione". click semplice (senza muovere) =
--     TOGGLE (invariato da 0.1.36); trascina = rotazione; rilascio =
--     angolo salvato in LibreriaTrackerDB.settings.mapButtonAngle.
--     Mock: MinimapFrame 100x100 -> raggio 66; y cresce verso l'alto.
-- ---------------------------------------------------------------------------

print("---- 19) PULSANTE 'LIBRI' — DRAG-ROTATE (v0.1.43, sensibilita' 0.1.44) ----")

do
  local mb = LibreriaTracker and LibreriaTracker.MapButton
  local mbBtn = mb and mb.btn
  local win = Mock.frameByName["LibreriaTrackerFrame"]
  local dragFrame = Mock.frameByName["LibreriaTrackerMapBtnDragTick"]
  local dragTick = dragFrame and dragFrame:GetScript("OnUpdate")
  check("19.1: tick frame del drag esiste (MapBtnDragTick)",
    type(dragTick) == "function")
  check("19.2: API esposte (Angle/Radius/SetAngle/DragState)",
    mb ~= nil and type(mb.Angle) == "function"
      and type(mb.Radius) == "function"
      and type(mb.SetAngle) == "function"
      and type(mb.DragState) == "function")

  -- Default (DB fresco): 180 gradi = a SINISTRA, come 0.1.36-0.1.42.
  check("19.3: default angolo = 180 (sinistra, comportamento storico)",
    type(mb.Angle()) == "number" and math.abs(mb.Angle() - 180) < 0.001)
  local r = mb.Radius()
  check("19.4: raggio = meta' minimappa + 16 (mock 100x100 -> 66)",
    type(r) == "number" and math.abs(r - 66) < 0.001)
  local _, _, _, ax, ay = mbBtn:GetPoint(1)
  check("19.5: default ancorato a sinistra (x=-66, y=0)",
    math.abs(ax - (-66)) < 0.001 and math.abs(ay) < 0.001)

  -- CLICK semplice (senza movimento) = TOGGLE, come 0.1.36.
  Mock.clock = Mock.clock + 10  -- oltre la finestra anti-doppio-toggle
  local w0 = win:IsShown()
  Mock.mouse = { x = 3000, y = 400 }
  ptry("19.6: mousedown LeftButton senza eccezioni", function()
    mbBtn:GetScript("OnMouseDown")(mbBtn, "LeftButton")
  end)
  ptry("19.7: rilascio (OnMouseUp) senza eccezioni", function()
    mbBtn:GetScript("OnMouseUp")(mbBtn, "LeftButton")
  end)
  check("19.8: click senza movimento = TOGGLE (comportamento 0.1.36 ok)",
    win:IsShown() == (not w0))
  check("19.9: click senza movimento NON cambia l'angolo",
    math.abs(mb.Angle() - 180) < 0.001)
  check("19.10: drag terminato (stato idle)", mb.DragState() == nil)

  -- DRAG (0.1.44): ROTAZIONE TANGENZIALE — 1px di mouse = 1px di arco
  -- (sensibilita' UNIFORME: non piu' "veloce" in alto/basso; il movimento
  -- radiale non ruota). Mock: r=66 -> 90 gradi = 66*pi/2 = 103.67px.
  -- y del mock = y UI (cresce verso l'alto, verificato 0.1.39).
  local function angDist(a, b)
    local d = math.abs(a - b) % 360
    if d > 180 then d = 360 - d end
    return d
  end
  Mock.clock = Mock.clock + 10
  local w1 = win:IsShown()
  Mock.mouseDown[1] = true
  Mock.mouse = { x = 3000, y = 400 }
  ptry("19.11: mousedown (hold) senza eccezioni", function()
    mbBtn:GetScript("OnMouseDown")(mbBtn, "LeftButton")
  end)
  check("19.12: mousedown -> stato 'pending' (non ancora click)",
    mb.DragState() == "pending")
  -- micro-movimento (< 6px): resta click, non rotazione
  Mock.mouse = { x = 3002, y = 400 }
  ptry("19.13: tick con micro-movimento (< 6px)", function()
    dragTick(dragFrame, 0.1)
  end)
  check("19.14: micro-movimento < 6px non avvia la rotazione",
    mb.DragState() == "pending")
  -- Segmento 1: da sinistra, 103.67px verso l'ALTO -> 90 gradi (alto).
  Mock.mouse = { x = 3000, y = 503.67 }
  ptry("19.15: tick con movimento tangenziale", function()
    dragTick(dragFrame, 0.1)
  end)
  check("19.16: movimento > 6px -> rotazione avviata",
    mb.DragState() == "dragging")
  check("19.17: 103.67px di arco -> 90 gradi (angolo = 90, alto)",
    angDist(mb.Angle(), 90) < 1)
  local _, _, _, dx, dy = mbBtn:GetPoint(1)
  check("19.18: bottone sul bordo (x~0, y~+66)",
    math.abs(dx) < 1 and math.abs(dy - 66) < 1)
  check("19.19: DURANTE il drag la finestra NON si apre",
    win:IsShown() == w1)
  -- Segmento 2: dall'alto, 103.67px verso DESTRA -> altri 90 gradi.
  Mock.mouse = { x = 3103.67, y = 503.67 }
  ptry("19.19b: tick con 2o movimento tangenziale", function()
    dragTick(dragFrame, 0.1)
  end)
  check("19.19c: dopo 180 gradi di arco -> angolo = 0 (destra)",
    angDist(mb.Angle(), 0) < 1)
  -- rilascio FUORI dal bottone (nessun OnMouseUp): il tick rileva
  -- IsMouseButtonDown(1) = false e finalizza (pattern drag 0.1.39).
  Mock.mouseDown[1] = false
  ptry("19.20: tick dopo rilascio", function()
    dragTick(dragFrame, 0.1)
  end)
  check("19.21: rilascio -> drag terminato", mb.DragState() == nil)
  check("19.22: angolo salvato nel DB (resiste a /reload e riavvio)",
    type(LibreriaTrackerDB.settings.mapButtonAngle) == "number"
      and angDist(LibreriaTrackerDB.settings.mapButtonAngle, 0) < 1)
  check("19.23: toast 'posizione salvata' (canale visibile)",
    rawget(_G, "LibreriaTrackerToastFS") ~= nil
      and rawget(_G, "LibreriaTrackerToastFS"):GetText()
      == "Pulsante 'Libri': posizione salvata")
  check("19.24: rilascio dopo DRAG non apre/chiude la finestra",
    win:IsShown() == w1)
  -- Movimento RADIALE (bottone a destra: radiale = asse x): supera la
  -- soglia (drag) ma NON ruota (sensibilita' uniforme, niente scatti).
  Mock.clock = Mock.clock + 10
  Mock.mouseDown[1] = true
  Mock.mouse = { x = 2500, y = 300 }
  ptry("19.24b: mousedown (hold) c", function()
    mbBtn:GetScript("OnMouseDown")(mbBtn, "LeftButton")
  end)
  Mock.mouse = { x = 2470, y = 300 }
  ptry("19.24c: tick con movimento radiale", function()
    dragTick(dragFrame, 0.1)
  end)
  check("19.24d: radiale > 6px -> drag avviato",
    mb.DragState() == "dragging")
  check("19.24e: ...ma NON ruota (sensibilita' uniforme)",
    angDist(mb.Angle(), 0) < 0.5)
  ptry("19.24f: OnMouseUp (rilascio)", function()
    mbBtn:GetScript("OnMouseUp")(mbBtn, "LeftButton")
  end)
  check("19.24g: OnMouseUp rilascia il drag (salva, senza toggle)",
    mb.DragState() == nil and win:IsShown() == w1)
  -- Sync (watchdog) ri-ancora all'angolo SALVATO, non al default.
  ptry("19.25: Sync (watchdog)", function() mb.Sync() end)
  local _, _, _, sx, sy = mbBtn:GetPoint(1)
  check("19.26: dopo Sync l'angolo e' quello salvato (auto-guarigione)",
    math.abs(sx - 66) < 1 and math.abs(sy) < 1)

  -- SetAngle (API per test/diag)
  ptry("19.27: SetAngle(270)", function() mb.SetAngle(270) end)
  check("19.28: SetAngle(270) -> angolo 270 (basso)",
    math.abs(mb.Angle() - 270) < 0.001)
  local _, _, _, bx, by = mbBtn:GetPoint(1)
  check("19.29: ancoraggio in basso (x~0, y~-66)",
    math.abs(bx) < 1 and math.abs(by + 66) < 1)

  -- Rotazione in verso opposto: dal basso (270), 11.5px verso SX
  -- (tangente a 270 = (1,0)) -> circa 10 gradi (270 -> 260).
  Mock.clock = Mock.clock + 10
  Mock.mouseDown[1] = true
  Mock.mouse = { x = 2000, y = 300 }
  ptry("19.30: mousedown (hold) b", function()
    mbBtn:GetScript("OnMouseDown")(mbBtn, "LeftButton")
  end)
  Mock.mouse = { x = 1988.5, y = 300 }
  ptry("19.31: tick -> drag", function()
    dragTick(dragFrame, 0.1)
  end)
  check("19.32: drag avviato da OnMouseDown+tick",
    mb.DragState() == "dragging")
  check("19.32b: 11.5px di arco -> ~10 gradi (270 -> 260)",
    angDist(mb.Angle(), 260) < 1)
  ptry("19.33: OnMouseUp (rilascio)", function()
    mbBtn:GetScript("OnMouseUp")(mbBtn, "LeftButton")
  end)
  check("19.34: OnMouseUp rilascia il drag (e salva, senza toggle)",
    mb.DragState() == nil and win:IsShown() == w1)

  -- stato finale: ritorno al default storico (sinistra)
  ptry("19.35: SetAngle(180)", function() mb.SetAngle(180) end)
  check("19.36: stato finale: angolo 180 (sinistra)",
    math.abs(mb.Angle() - 180) < 0.001
      and math.abs(LibreriaTrackerDB.settings.mapButtonAngle - 180) < 0.001)
end

print("---- 11) API NON CONFERMATE USATE DALL'ADDON ----")

local seen = {}
local uniq = {}
for _, u in ipairs(Mock.unconfirmed) do
  if not seen[u] then
    seen[u] = true
    uniq[#uniq + 1] = u
  end
end
if #uniq == 0 then
  print("PASS  Nessuna API non confermata e' stata chiamata")
else
  for _, u in ipairs(uniq) do
    print("UNCONFIRMED " .. u)
  end
  print(("%d API non confermate: da verificare in gioco (poi aggiornare CONFIRMED/MISSING in wow_mock.lua)"):format(#uniq))
end

print(("SUMMARY pass=%d fail=%d unconfirmed=%d"):format(results.pass, results.fail, #uniq))
