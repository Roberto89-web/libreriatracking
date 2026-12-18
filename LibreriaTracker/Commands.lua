-- LibreriaTracker / Commands.lua
-- Slash command /libri (italiano) e /books (inglese) — 0.1.34:
-- stesso engine Parse, la lingua e' STICKY: l'ultimo comando usato decide
-- quella degli output successivi (LT.cur, definito in Lang.lua).
-- Usa ChatCommands (API moderna) con fallback su SlashCmdList.

local books = LibreriaTracker_Books or {}

-- Nome comando "corretto" per la lingua corrente (per help e messaggi Uso:).
local function CmdName()
  return LT.cur == "en" and "books" or "libri"
end

local function Help()
  local c = CmdName()
  local lines = {
    LT.t("help_header"),
    LT.t("help_open", c),
    LT.t("help_btn", c),
    LT.t("help_notice", c),
    LT.t("help_status", c),
    LT.t("help_done", c),
    LT.t("help_undo", c),
    LT.t("help_ok", c),
    LT.t("help_go", c),
    LT.t("help_set", c, c),
    LT.t("help_zona", c),
    LT.t("help_zona_n", c),
    LT.t("help_reset", c),
    LT.t("help_reset_conf", c),
    LT.t("help_debug", c),
    LT.t("help_diag", c),
    LT.t("help_scan", c),
    LT.t("help_test", c),
  }
  for _, l in ipairs(lines) do
    LibreriaTracker.Print(l, 0.8, 0.8, 0.8)
  end
end

local function ShowStatus()
  local done = LibreriaTracker.CountDone()
  LibreriaTracker.Print(LT.t("status_line", done, #books), 0.55, 0.85, 0.55)
  if done < #books then
    local nextBooks = {}
    for _, book in ipairs(books) do
      if not LibreriaTracker.IsDone(book) and #nextBooks < 3 then
        table.insert(nextBooks, ("%d. %s - %s"):format(#nextBooks + 1, book.name, book.zone or "?"))
      end
    end
    for _, l in ipairs(nextBooks) do
      LibreriaTracker.Print(l, 0.8, 0.8, 0.8)
    end
  end
end

local function ShowPosition(arg)
  local book = LibreriaTracker.FindBook(arg)
  if not book then
    LibreriaTracker.Print(LT.t("book_notfound", tostring(arg)), 1, 0.5, 0.5)
    return
  end
  if book.x and book.y then
    -- Nomi/zone/coordinate restano invariati in entrambe le lingue.
    LibreriaTracker.Print(("%s - %s (%s, %s)"):format(book.name, book.zone or "?", book.x, book.y))
    if book.x2 and book.y2 then
      LibreriaTracker.Print(LT.t("pos_alt_paren", book.x2, book.y2), 0.8, 0.8, 0.8)
    end
  else
    LibreriaTracker.Print(LT.t("pos_unconfirmed", book.name, book.zone or "?"), 1, 0.85, 0.4)
  end
  if book.notes and book.notes ~= "" then
    LibreriaTracker.Print(book.notes, 0.8, 0.8, 0.8)
  end
end

local function RunSelfTest()
  -- 0.1.15: ogni riga viene stampata APPENA verificata (non solo alla fine),
  -- cosi' anche se una sezione successiva crasha, il report parziale resta
  -- leggibile in chat (nel 0.1.14 un crash a meta' = zero output).
  LibreriaTracker.Print(LT.t("st_start"), 0.8, 0.8, 0.8)
  local results = {}
  local function check(name, ok, detail)
    local tag = ok and "PASS" or "FAIL"
    local line = ("[%s] %s"):format(tag, name)
    if detail and detail ~= "" then line = line .. "  (" .. detail .. ")" end
    results[#results + 1] = { line = line, name = name, ok = ok == true,
      detail = (detail and detail ~= "") and detail or "" }
    if ok then
      LibreriaTracker.Print(line, 0.55, 0.85, 0.55)
    else
      LibreriaTracker.Print(line, 1, 0.5, 0.5)
    end
  end

  -- 1) Dati
  check(LT.t("st_data"), #books > 0, LT.t("st_data_n", #books))

  -- 2) API Core
  check(LT.t("st_core"), LibreriaTracker ~= nil and LibreriaTracker.IsDone ~= nil)

  -- 2b) 0.1.33: MapIDs (dump 25-11-2026) — ogni zona libro deve risolvere
  -- a un UiMapID (book.mapID o tabella statica). Il conteggio va NEL NOME
  -- della riga: in questo client i dettagli appaiono solo sulle FAIL.
  do
    local resolved = 0
    for _, b in ipairs(books) do
      local m = b.mapID
      if not m and LibreriaTracker and LibreriaTracker.ZoneMapID then
        m = LibreriaTracker.ZoneMapID(b.zone)
      end
      if m then resolved = resolved + 1 end
    end
    check(LT.t("st_mapids", resolved, #books),
      resolved == #books and #books > 0,
      "tabella=" .. tostring(LibreriaTracker_MapIDs ~= nil))
  end

  -- 3) DB: mark / unmark round-trip sul libro 1 (stato restaurato)
  if LibreriaTracker and LibreriaTracker.IsDone and books[1] then
    local b = books[1]
    local was = LibreriaTracker.IsDone(b)
    if was then LibreriaTracker.Unmark(b) end
    local marked = LibreriaTracker.MarkDone(b, "test")
    local nowDone = LibreriaTracker.IsDone(b)
    check(LT.t("st_db_mark"), marked == true and nowDone == true)
    local unmarked = LibreriaTracker.Unmark(b)
    check(LT.t("st_db_unmark"), unmarked == true and LibreriaTracker.IsDone(b) == false)
    if was then LibreriaTracker.MarkDone(b, "manual") end
  else
    check(LT.t("st_db_skip"), false, LT.t("st_core_missing"))
  end

  -- 4) UI
  local ui = LibreriaTracker and LibreriaTracker.UI
  check(LT.t("st_ui_refresh"), ui ~= nil and ui.Refresh ~= nil)
  if ui and ui.Refresh then
    local okRefresh = pcall(ui.Refresh)
    check(LT.t("st_ui_run"), okRefresh)
  end

  -- 5) API ScrollFrame: elenco esatto di cosa esiste in questa build
  local f = CreateFrame("ScrollFrame")
  local probes = {
    "SetScrollData", "VerticalScroll", "UpdateScrollData",
    "SetVerticalScroll", "GetVerticalScroll",
    "UpdateScrollChildRect", "SetScrollChild", "SetScrollArea",
    "ScrollToTop", "ScrollToBottom",
  }
  local have, miss = {}, {}
  for _, p in ipairs(probes) do
    if f[p] then have[#have + 1] = p else miss[#miss + 1] = p end
  end
  -- Delete: in questa build il metodo Object:Delete() NON esiste
  -- (crash 0.1.13 /libri test: "attempt to call a nil value" su ScrollFrame:Delete).
  -- Guardato: l'oggetto temporaneo viene rilasciato dal GC.
  local hasDelete = f and f.Delete ~= nil
  if hasDelete then f:Delete() end
  check(LT.t("st_sf_delete"), hasDelete == true,
    hasDelete and LT.t("st_present") or LT.t("st_gc"))
  check(LT.t("st_sf_api"), #have > 0, table.concat(have, ", "))
  if #miss > 0 then
    check(LT.t("st_sf_missing"), false, table.concat(miss, ", "))
  end

  -- 6) Rilevamento: C_QuestLog.IsQuestFlaggedCompleted (presenza + pcall)
  if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
    local firstQuest = books[1] and books[1].questID
    if firstQuest then
      local okCall, res = pcall(C_QuestLog.IsQuestFlaggedCompleted, firstQuest)
      check(LT.t("st_flag", firstQuest), okCall,
        okCall and tostring(res) or LT.t("st_err", tostring(res)))
    else
      check(LT.t("st_flag_present"), true, LT.t("st_noquest"))
    end
  else
    check(LT.t("st_flag_nok"), false, LT.t("st_clog_missing"))
  end

  -- 7) Dati: quanti libri hanno questID (informazione, non fallimento)
  local withQuest = 0
  for _, b in ipairs(books) do
    if b.questID then withQuest = withQuest + 1 end
  end
  check(LT.t("st_questids"), withQuest > 0, withQuest .. "/" .. #books)

  -- 8) Timestamp: quale fonte funziona in questa build (niente os.time in WoW)
  local tSrc, tVal
  if TimeUtil and TimeUtil.GetTime then
    local ok, t = pcall(TimeUtil.GetTime)
    if ok and t then tSrc, tVal = "TimeUtil.GetTime", t end
  end
  if not tSrc and C_DateAndTime and C_DateAndTime.GetTime then
    local ok, t = pcall(C_DateAndTime.GetTime)
    if ok and t then tSrc, tVal = "C_DateAndTime.GetTime", t end
  end
  if not tSrc and GetDate then
    local ok, t = pcall(GetDate)
    if ok and t then tSrc, tVal = "GetDate", t end
  end
  -- 0.1.19: vecchie API globali ancora plausibili in una build custom:
  -- time() e GetServerTime() (il diag 0.1.18 ha mostrato che TimeUtil,
  -- C_DateAndTime e GetDate sono tutti assenti in-game).
  if not tSrc and type(time) == "function" then
    local ok, t = pcall(time)
    if ok and t then tSrc, tVal = "time()", t end
  end
  if not tSrc and GetServerTime then
    local ok, t = pcall(GetServerTime)
    if ok and t then tSrc, tVal = "GetServerTime()", t end
  end
  if tSrc then
    check(LT.t("st_ts", tSrc), true, tostring(tVal))
  else
    check(LT.t("st_ts_none"), false, LT.t("st_ts_none_d"))
  end

  -- 9) Icone e mappa (v0.1.10): sonde API
  local testItem = (books[1] and books[1].itemID) or 203755
  local iconOk = false
  local iconDetail = LT.t("st_icons_none")
  if C_Item and C_Item.GetItemIcon then
    local ok, p = pcall(C_Item.GetItemIcon, testItem)
    if ok and p and p ~= "" then
      iconOk, iconDetail = true, "GetItemIcon: " .. tostring(p)
    end
  end
  if not iconOk and C_Item and C_Item.GetItemIconByID then
    local ok, p = pcall(C_Item.GetItemIconByID, testItem)
    if ok and p and p ~= "" then
      iconOk, iconDetail = true, "GetItemIconByID: " .. tostring(p)
    end
  end
  if not iconOk and C_Item and C_Item.GetItemInfo then
    local ok, n1, n2, n3, n4, n5, n6, n7, n8, n9, n10, texture =
      pcall(C_Item.GetItemInfo, testItem)
    if ok and type(texture) == "string" and texture ~= "" then
      iconOk, iconDetail = true, "GetItemInfo(11a rest.): " .. tostring(texture)
    else
      iconDetail = iconDetail .. " | GetItemInfo: " .. tostring(texture)
    end
  end
  check(LT.t("st_icons", testItem), iconOk, iconDetail)

  -- 0.1.18: distinguere icone REALI da fallback. Se C_Item e' assente,
  -- ogni riga mostra l'icona generica "inv_misc_book_01" e l'utente
  -- direbbe comunque "le icone ci sono e sembrano corrette" (40 libri =
  -- 40 icone di libro). Qui confronto i path risolti di 2 libri diversi:
  -- se sono uguali/nil il fallback e' l'unica fonte.
  local RP = LibreriaTracker and LibreriaTracker.UI and LibreriaTracker.UI.ResolveIconPath
  if RP and books[1] and books[20] then
    local p1, p2 = RP(books[1].itemID), RP(books[20].itemID)
    check(LT.t("st_icons2"),
      p1 ~= nil and p2 ~= nil and p1 ~= p2,
      ("p1=" .. tostring(p1) .. " p2=" .. tostring(p2)))
  end

  check(LT.t("st_map_open"), C_Map ~= nil and C_Map.OpenMapFrame ~= nil)
  check(LT.t("st_map_set"), C_Map ~= nil and C_Map.SetMapToMap ~= nil)
  if C_Map and C_Map.GetPlayerMapID then
    local ok, mid = pcall(C_Map.GetPlayerMapID)
    check(LT.t("st_map_id"), ok == true,
      ok and LT.t("st_map_cur", tostring(mid)) or tostring(mid))
  else
    check(LT.t("st_map_id_nok"), false, LT.t("st_nodisp"))
  end
  check(LT.t("st_map_pins"), MapPins ~= nil and MapPins.AddMapPin ~= nil)
  check(LT.t("st_core_ops"),
    LibreriaTracker.OpenBookMap ~= nil and LibreriaTracker.LearnZoneMapID ~= nil)

  -- 0.1.24: NUOVO SET DI API MAPPA — quello di WaypointsNative
  -- (riferimento del progetto che l'utente sa funzionare in questo client).
  -- Se presente qui: /libri zona torna ad imparare i mapID (GetBestMapForUnit)
  -- e il click sinistro imposta il waypoint nativo (UiMapPoint + SuperTrack).
  -- Nessuna chiamata con effetti collaterali: solo esistenza + chiamate
  -- "in lettura" (mapID attuale, GetMapInfo, CanSetUserWaypoint, creazione
  -- di un mapPoint senza impostarlo).
  do
    local probeMapID = nil
    if C_Map and C_Map.GetBestMapForUnit then
      local okM, midM = pcall(C_Map.GetBestMapForUnit, "player")
      if okM and midM then probeMapID = midM end
      check(LT.t("st_best"), okM == true and midM ~= nil,
        okM and LT.t("st_map_cur", tostring(midM)) or tostring(midM))
    else
      check(LT.t("st_best_nok"), false, LT.t("st_missing"))
    end
    if C_Map and C_Map.GetMapInfo and probeMapID then
      local okI, info = pcall(C_Map.GetMapInfo, probeMapID)
      -- 0.1.30 (confermato in gioco, diag 0.1.30): la tabella ha i campi
      -- [flags, mapID, mapType, name, parentMapID] — il nome e' "name"
      -- (NO "mapName"), nomi zona in INGLESE (es. [The Barrens] >
      -- [Kalimdor] > [Azeroth]). La sonda resta come controllo permanente
      -- dei campi (nel nome del check, sempre visibile).
      if okI and type(info) == "table" then
        local keys = {}
        for k in pairs(info) do keys[#keys + 1] = tostring(k) end
        table.sort(keys)
        check(LT.t("st_getinfo", table.concat(keys, ",")),
          true, LT.t("st_nfields", #keys))
        -- Catena (0.1.29): nome preso da mapName OPPURE, se il client lo
        -- mette altrove, dal primo campo stringa che sembra un nome.
        local function nameOf(t)
          if type(t) ~= "table" then return nil end
          if type(t.mapName) == "string" then return t.mapName end
          for _, cand in ipairs({ "name", "zoneName", "mapTitle", "title", "label" }) do
            if type(t[cand]) == "string" then return t[cand] end
          end
          return nil
        end
        local parts, mid, curOK, curInfo, guard = {}, probeMapID, okI, info, 0
        while mid and guard < 4 do
          guard = guard + 1
          if curOK and type(curInfo) == "table" then
            parts[#parts + 1] = ("[%s]"):format(tostring(nameOf(curInfo) or "?"))
          else
            parts[#parts + 1] = "[?]"
            break
          end
          local parent = curInfo.parentMapID
          if not parent then break end
          local okN, infoN = pcall(C_Map.GetMapInfo, parent)
          if not (okN and type(infoN) == "table") then break end
          mid, curOK, curInfo = parent, true, infoN
        end
        check(LT.t("st_chain", table.concat(parts, " > ")),
          okI and info ~= nil,
          okI and LT.t("st_first", tostring(info and info.mapID)) or tostring(info))
      else
        check(LT.t("st_getinfo_tab"), okI and false, tostring(info))
      end
    end
    check(LT.t("st_canwp"),
      C_Map ~= nil and C_Map.CanSetUserWaypointOnMap ~= nil)
    if C_Map and C_Map.CanSetUserWaypointOnMap and probeMapID then
      local okW, canW = pcall(C_Map.CanSetUserWaypointOnMap, probeMapID)
      check(LT.t("st_canwp_cur"), okW and canW == true,
        okW and LT.t("st_resp", tostring(canW)) or tostring(canW))
    end
    check(LT.t("st_cfc"),
      UiMapPoint ~= nil and UiMapPoint.CreateFromCoordinates ~= nil)
    if UiMapPoint and UiMapPoint.CreateFromCoordinates and probeMapID then
      local okP, mp = pcall(UiMapPoint.CreateFromCoordinates, probeMapID, 0.5, 0.5, 0)
      check(LT.t("st_cfc_run"), okP and mp ~= nil,
        okP and LT.t("st_mp", type(mp)) or tostring(mp))
    end
    check(LT.t("st_setwp"), C_Map ~= nil and C_Map.SetUserWaypoint ~= nil)
    check(LT.t("st_supertrack"),
      C_SuperTrack ~= nil and C_SuperTrack.SetSuperTrackedUserWaypoint ~= nil)
    check(LT.t("st_showui"),
      C_Map ~= nil and C_Map.ShowUI ~= nil)
  end

  -- 10) Parse: tokenizzazione (fix 0.1.12). Verifica che il nuovo split in
  --      token funzioni in QUESTA build, e documenta che il vecchio pattern
  --      "( ... )?" non matcha in Lua reale (pitfall: '?' dopo ')' = letterale).
  do
    local function splitTokens(s)
      local parts = {}
      for tok in (s or ""):gmatch("%S+") do
        parts[#parts + 1] = tok
        if #parts >= 4 then break end
      end
      return parts
    end
    local okSplit, notes = true, {}
    local p1 = splitTokens("fatto 3")
    if p1[1] ~= "fatto" or p1[2] ~= "3" then okSplit = false end
    local p2 = splitTokens("reset conferma")
    if p2[1] ~= "reset" or p2[2] ~= "conferma" then okSplit = false end
    local p3 = splitTokens("set 3 item 12345")
    if p3[1] ~= "set" or p3[2] ~= "3" or p3[3] ~= "item" or p3[4] ~= "12345" then okSplit = false end
    notes[#notes + 1] = "fatto 3 -> "..tostring(p1[1]).." "..tostring(p1[2])
    notes[#notes + 1] = "reset conferma -> "..tostring(p2[1]).." "..tostring(p2[2])
    notes[#notes + 1] = "set 3 item 12345 -> 4o="..tostring(p3[4])
    check(LT.t("st_tok"), okSplit, table.concat(notes, " | "))

    local oldPatMatches = ("fatto 3"):match("^%s*(%S+)%s*(%S+)?%s*(%S+)?%s*(%S+)?%s*$") ~= nil
    check(LT.t("st_oldpat"), not oldPatMatches,
      oldPatMatches and LT.t("st_oldpat_yes") or LT.t("st_oldpat_no"))
  end

  -- 11) SetScript("OnMouseLeave"): crash al launch in 0.1.12. Sondiamo se
  --     questa build rifiuta il nome dello script (il drag resta gestito
  --     da OnMouseDown/OnMouseUp, quindi e' solo una verifica documentale).
  --     0.1.16: l'intera sonda e' in pcall, cosi' un problema di CreateFrame
  --     anonimo (se mai) non ferma il resto del report.
  do
    local ok11, err11 = pcall(function()
      local probe = CreateFrame("Frame", nil, nil)
      local ok, err = pcall(function()
        probe:SetScript("OnMouseLeave", function() end)
      end)
      check(LT.t("st_ml_ok"), ok == true,
        ok and LT.t("st_ml_okd") or LT.t("st_ml_ref", tostring(err))
        .. LT.t("st_ml_note"))
      probe:Hide()
      if probe.Delete then probe:Delete() end
    end)
    if not ok11 then
      check(LT.t("st_ml_err"), false, LT.t("st_err", tostring(err11)))
    end
  end

  -- 12) 0.1.32: STATO UI — il sintomo "click sinistro E destro morti"
  --     del 0.1.31 e' compatibile con una finestra INCEPPATA in modalita'
  --     trascinamento (inghiotte tutti i click, bug gia' visto in
  --     0.1.13/14). Lo stato viene riportato SEMPRE (nome del check),
  --     PASS o FAIL: cosi' il diag dice sempre se il problema e' questo.
  do
    local ui = LibreriaTracker and LibreriaTracker.UI
    local dragging = (ui ~= nil and ui.dragging == true) or false
    local moving = "n/d"
    local fr = LibreriaTrackerFrame -- frame nominato = globale (WoW)
    if fr and fr.IsMoving then
      local okM, resM = pcall(function() return fr:IsMoving() end)
      if okM then moving = tostring(resM) end
    end
    local hasDown = "no"
    local row1 = LibreriaTrackerRow1
    if row1 and row1.GetScript then
      hasDown = (type(row1:GetScript("OnMouseDown")) == "function") and "si" or "no"
    end
    check(LT.t("st_ui_drag"),
      dragging == false,
      ("dragging=" .. tostring(dragging) .. " IsMoving=" .. moving
        .. " riga1.OnMouseDown=" .. hasDown
        .. " DragWatch=" .. tostring(ui ~= nil and ui.DragWatch ~= nil)
        .. (dragging and LT.t("st_unlock") or "")))
  end

  -- 13) 0.1.35: PULSANTE MAPPA — quale livello (A/B/C) e' stato usato e
  --     quali API mappa esistono davvero in questo client. Il dettaglio va
  --     NEL NOME della riga quando e' il nome che conta; sulle FAIL i
  --     dettagli sono sempre mostrati (client 12.x).
  do
    local mb = LibreriaTracker and LibreriaTracker.MapButton
    local detail = "mb=" .. tostring(mb ~= nil)
    if mb then
      detail = detail .. " mode=" .. tostring(mb.mode)
        .. " btn=" .. tostring(mb.btn ~= nil)
      local okS, shown = pcall(function() return mb.BtnIsShown() end)
      if okS then detail = detail .. " btnShown=" .. tostring(shown) end
      local okM, mv = pcall(function() return mb.MapVisible() end)
      if okM then detail = detail .. " mapFrameVis=" .. tostring(mv) end
      local okA, av = pcall(function() return mb.AnchorName and mb.AnchorName() end)
      if okA then detail = detail .. " anchor=" .. tostring(av) end
      -- 0.1.43: drag-rotate: angolo salvato + raggio di rotazione
      if type(mb.Angle) == "function" then
        local okAng, angV = pcall(function() return mb.Angle() end)
        if okAng and type(angV) == "number" then
          detail = detail .. " angle=" .. string.format("%.0f", angV)
        end
        local okR, rV = pcall(function() return mb.Radius() end)
        if okR and type(rV) == "number" then
          detail = detail .. " radius=" .. string.format("%.0f", rV)
        end
      end
    end
    -- Sonde API (presenza come globali del client):
    detail = detail .. " MinimapFrame=" .. tostring(type(MinimapFrame) == "table")
      .. " Minimap=" .. tostring(type(Minimap) == "table")
      .. " MinimapCluster=" .. tostring(type(MinimapCluster) == "table")
      .. " MapButtonFrame=" .. tostring(type(MapButtonFrame) == "table")
      .. " MapButtonTemplate=" .. tostring(type(MapButtonTemplate) == "table")
      .. " MapFrame=" .. tostring(type(MapFrame) == "table")
      .. " WorldMapFrame=" .. tostring(type(WorldMapFrame) == "table")
    check(LT.t("st_mapbtn"), mb ~= nil and mb.btn ~= nil, detail)
  end

  -- 14) 0.1.40: NOTIFICA ZONA — modulo, frame, stato on/off, zona e
  --     libri mancanti della catena attuale.
  do
    local zn = LibreriaTracker and LibreriaTracker.ZoneNotice
    local detail = "zn=" .. tostring(zn ~= nil)
    if zn then
      local okE, en = pcall(function() return zn.IsEnabled() end)
      if okE then detail = detail .. " enabled=" .. tostring(en) end
      detail = detail .. " frame=" .. tostring(zn.frame ~= nil)
      if zn.frame then
        local okS, sv = pcall(function() return zn.frame:IsShown() end)
        if okS then detail = detail .. " shown=" .. tostring(sv) end
      end
      -- 0.1.42: stato del pulsante X (era invisibile in gioco)
      if zn.closeBtn then
        local okX, xv = pcall(function() return zn.closeBtn:IsShown() end)
        if okX then detail = detail .. " Xbtn=" .. tostring(xv) end
      end
      if zn.xFS then
        local okX, xv = pcall(function() return zn.xFS:GetText() end)
        if okX then detail = detail .. " Xfs=" .. tostring(xv) end
      end
      local okK, k = pcall(function() return zn.ZoneKey() end)
      if okK then detail = detail .. " zone=" .. tostring(k) end
      local okP, p = pcall(function()
        local list = zn.PendingBooks()
        return list and #list or 0
      end)
      if okP then detail = detail .. " pending=" .. tostring(p) end
    end
    check(LT.t("st_notice"), zn ~= nil and zn.frame ~= nil, detail)
  end

  -- (le righe sono gia' state stampate mano a mano da check())
  local npass, nfail = 0, 0
  local failNames = {}
  for _, r in ipairs(results) do
    if r.ok then
      npass = npass + 1
    else
      nfail = nfail + 1
      failNames[#failNames + 1] = r.name
    end
  end
  LibreriaTracker.Print(LT.t("st_fine", npass, nfail), 0.8, 0.8, 0.8)
  -- Riepilogo + NOMI delle FAIL nella finestra (canale affidabile, 0.1.17b):
  -- la chat in questo client potrebbe non consegnare i messaggi dell'addon.
  if LibreriaTracker.UI and LibreriaTracker.UI.SetStatusText then
    local summary = LT.t("st_testsum", npass, nfail)
    if #failNames > 0 then
      summary = summary .. " — " .. table.concat(failNames, ", ")
    end
    LibreriaTracker.UI.SetStatusText(summary, nfail == 0)
  end
  return results
end

local function Parse(argstr, arg2)
  -- 0.1.16: doppio tipo di firma.
  --  SlashCmdList: Parse("test 3")            -> stringa.
  --  ChatCommands (client nuovi): Parse(info, args) con args = { "test", "3" }.
  -- In 0.1.13 in gioco e' arrivata una STRINGA (il test e' partito), ma se
  -- questa build passa una tabella vogliamo capire subito: conversione
  -- difensiva + errore esplicito se non e' ne' stringa ne' tabella di token.
  if type(argstr) == "table" then
    local src = (type(arg2) == "table" and arg2) or argstr
    local toks = {}
    for i, v in ipairs(src) do
      toks[i] = tostring(v)
      if #toks >= 4 then break end
    end
    if #toks > 0 then
      argstr = table.concat(toks, " ")
    else
      LibreriaTracker.Print(LT.t("diag_arg", CmdName()), 1, 0.5, 0.5)
      argstr = ""
    end
  else
    argstr = tostring(argstr or "")
  end
  -- Scomposizione in token separati da spazi (fino a 4).
  -- IMPORTANTE: non uso il pattern "^%s*(%S+)%s*(%S+)?%s*(%S+)?%s*(%S+)?%s*$".
  -- In Lua (TUTTE le versioni, incluso WoW) il suffisso '?' NON puo' essere
  -- applicato a un gruppo di capture "(...)": dopo ')' il '?' e' letto come
  -- carattere LITTERALE e la match fallisce sempre. Verificato con Lua 5.4.6,
  -- LuaJIT 2.1 e fengari. gmatch("%S+") e' l'approccio corretto e portabile.
  local parts = {}
  for tok in argstr:gmatch("%S+") do
    parts[#parts + 1] = tok
    if #parts >= 4 then break end
  end
  local sub, a, b, c = parts[1], parts[2], parts[3], parts[4]
  sub = (sub or ""):lower()

  if sub == "" then
    LibreriaTracker.UI.Toggle()
    return
  end

  -- Scorciatoia: /libri 5 -> mostra posizione del libro 5
  if tonumber(sub) then
    ShowPosition(sub)
    return
  end

  if sub == "stato" or sub == "status" or sub == "help" or sub == "?" then
    if sub == "stato" or sub == "status" then
      ShowStatus()
    else
      Help()
    end
    return
  end

  if sub == "fatto" or sub == "done" then
    local book = LibreriaTracker.FindBook(a)
    if not book then
      LibreriaTracker.Print(LT.t("usage_done", CmdName()), 1, 0.5, 0.5)
      return
    end
    LibreriaTracker.MarkDone(book, "manual")
    return
  end

  if sub == "annulla" or sub == "undo" then
    local book = LibreriaTracker.FindBook(a)
    if not book then
      LibreriaTracker.Print(LT.t("usage_undo", CmdName()), 1, 0.5, 0.5)
      return
    end
    LibreriaTracker.Unmark(book)
    return
  end

  if sub == "ok" or sub == "verificato" then
    local book = LibreriaTracker.FindBook(a)
    if not book then
      LibreriaTracker.Print(LT.t("usage_ok", CmdName()), 1, 0.5, 0.5)
      return
    end
    LibreriaTracker.SetVerified(book)
    return
  end

  if sub == "vai" or sub == "waypoint" then
    if not a then
      LibreriaTracker.Print(LT.t("usage_go", CmdName()), 1, 0.5, 0.5)
      return
    end
    ShowPosition(a)
    return
  end

  if sub == "set" then
    local book = LibreriaTracker.FindBook(a)
    local kind = (b or ""):lower()
    local value = tonumber(c and c or "")
    if not book or not kind or not value then
      LibreriaTracker.Print(LT.t("usage_set", CmdName()), 1, 0.5, 0.5)
      return
    end
    if kind ~= "item" and kind ~= "quest" then
      LibreriaTracker.Print(LT.t("kind_err"), 1, 0.5, 0.5)
      return
    end
    LibreriaTracker.SetBookID(book, kind, value)
    return
  end

  if sub == "reset" then
    if a == "conferma" or a == "yes" then
      LibreriaTracker.ResetAll()
    else
      LibreriaTracker.Print(LT.t("reset_confirm", CmdName()), 1, 0.85, 0.4)
    end
    return
  end

  if sub == "zona" then
    if a then
      local book = LibreriaTracker.FindBook(a)
      if not book then
        LibreriaTracker.Print(LT.t("book_notfound", tostring(a)), 1, 0.5, 0.5)
        return
      end
      LibreriaTracker.LearnBookMapID(book)
    else
      LibreriaTracker.LearnZoneMapID()
    end
    return
  end

  if sub == "pulsante" or sub == "button" then
    -- 0.1.35: abilita/disabilita il pulsante mappa (default ON).
    local mb = LibreriaTracker and LibreriaTracker.MapButton
    local v = (a or ""):lower()
    if not mb or not mb.SetEnabled then
      LibreriaTracker.Print(LT.t("usage_btn", CmdName()), 1, 0.5, 0.5)
      return
    end
    if v == "on" or v == "1" or v == "true" or v == "accendi" then
      mb.SetEnabled(true)
    elseif v == "off" or v == "0" or v == "false" or v == "spendi" then
      mb.SetEnabled(false)
    else
      LibreriaTracker.Print(LT.t("usage_btn", CmdName()), 1, 0.5, 0.5)
    end
    return
  end

  if sub == "notifiche" or sub == "notice" then
    -- 0.1.40: abilita/disabilita la notifica zona (default ON),
    -- stessa convenzione di "pulsante" (0.1.35).
    local zn = LibreriaTracker and LibreriaTracker.ZoneNotice
    local v = (a or ""):lower()
    if not zn or not zn.SetEnabled then
      LibreriaTracker.Print(LT.t("usage_notice", CmdName()), 1, 0.5, 0.5)
      return
    end
    if v == "on" or v == "1" or v == "true" or v == "accendi" then
      zn.SetEnabled(true)
    elseif v == "off" or v == "0" or v == "false" or v == "spendi" then
      zn.SetEnabled(false)
    else
      LibreriaTracker.Print(LT.t("usage_notice", CmdName()), 1, 0.5, 0.5)
    end
    return
  end

  if sub == "debug" then
    LibreriaTracker.ToggleDebug()
    return
  end

  if sub == "scan" then
    if LibreriaTracker.ScanQuestFlags then
      local n = LibreriaTracker.ScanQuestFlags()
      if n == 0 then
        LibreriaTracker.Print(LT.t("scan_none"), 0.8, 0.8, 0.8)
      end
    else
      LibreriaTracker.Print(LT.t("api_unavail"), 1, 0.5, 0.5)
    end
    return
  end

  if sub == "diag" then
    -- 0.1.18: report COMPLETO consegnato come errore. In questo client:
    --   - chat morta (i messaggi dell'addon non arrivano MAI),
    --   - il testo della finestra NON si puo' copiare (limite utente),
    --   - ma il testo del DIALOGO D'ERRORE SI puo' copiare (l'utente ha
    --     incollato errori di WoW piu' volte).
    -- Copia tutto il messaggio (fino a "File:") e incollalo al dev.
    local ok, results = pcall(RunSelfTest)
    local parts = { "LibreriaTracker DIAG 0.1.44: " }
    if ok and type(results) == "table" then
      for _, r in ipairs(results) do
        if r.ok then
          -- 0.1.37: anche sulle PASS il dettaglio, se c'e' (serve a leggere
          -- mode/sonde tipo MinimapFrame= che le P in chat portano ma qui no)
          local line = "P " .. r.name
          if r.detail and r.detail ~= "" then line = line .. ": " .. r.detail end
          parts[#parts + 1] = line
        else
          parts[#parts + 1] = ("F %s: %s"):format(r.name, r.detail)
        end
      end
    else
      parts[#parts + 1] = "CRASH: " .. tostring(results)
    end
    error(table.concat(parts, " | "), 0)
    return
  end

  if sub == "test" then
    -- 0.1.16: pcall attorno al self-test: anche se una sezione crasha,
    -- l'errore viene stampato IN CHAT (visibile), non solo nella finestra
    -- d'errore, e il report parziale resta leggibile.
    local ok, err = pcall(RunSelfTest)
    if not ok then
      LibreriaTracker.Print(LT.t("test_crash", tostring(err)), 1, 0.5, 0.5)
      if LibreriaTracker.UI and LibreriaTracker.UI.SetStatusText then
        LibreriaTracker.UI.SetStatusText(LT.t("test_crash_lbl", tostring(err)), false)
      end
    end
    return
  end

  -- Se la riga inizia con un numero, lo trattiamo come "vai" (scorciatoia)
  if tonumber(a) then
    ShowPosition(a)
    return
  end

  Help()
end

-- ----------------------------------------------- Registrazione

local registered = false

-- 0.1.34: wrapper per lingua STICKY. Ogni comando imposta LT.cur PRIMA di
-- eseguire Parse: /libri = italiano, /books = inglese (stesso engine).
-- La doppia firma (stringa | tabella+token) passa invariata a Parse.
local function Wrap(lang)
  return function(argstr, arg2)
    LT.cur = lang
    Parse(argstr, arg2)
  end
end

if ChatCommands and ChatCommands.Register then
  ChatCommands.Register("libri", Wrap("it"), {
    command = "libri",
    help = "Traccia i libri della libreria di WoW Forever (IT)",
    helpUsage = "/libri [stato|fatto|annulla|ok|vai|set|zona|scan|reset|pulsante|notifiche|debug|test]",
  })
  ChatCommands.Register("books", Wrap("en"), {
    command = "books",
    help = "Track WoW Forever library books (EN)",
    helpUsage = "/books [status|done|undo|ok|go|set|zona|scan|reset|button|notice|debug|test]",
  })
  registered = true
else
  LibreriaTracker.Print(LT.t("cmd_note"), 0.8, 0.8, 0.8)
end

if not registered then
  SLASH_LIBRI1 = "/libri"
  SlashCmdList["LIBRI"] = Wrap("it")
  SLASH_BOOKS1 = "/books"
  SlashCmdList["BOOKS"] = Wrap("en")
end
