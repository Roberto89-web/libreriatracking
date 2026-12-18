-- LibreriaTracker / UI.lua
-- Finestra con la lista dei libri in colonne:
--   #  ·  icona libro  ·  nome  ·  zona  ·  coordinate  ·  stato
-- con filtri e tooltip. Niente dipendenze esterne: solo API base del client.
--
-- Click sinistro sulla riga: apre la mappa della zona con il pin sul libro
-- (o fallback in chat se mapID/coordinate/API mancano).
-- Click destro: segnato/annulla consegna manuale.

LibreriaTracker.UI = LibreriaTracker.UI or {}
local UI = LibreriaTracker.UI

local books = LibreriaTracker_Books or {}
local ROW_HEIGHT = 22
local FRAME_W = 480
local FRAME_H = 470
local ROW_W = FRAME_W - 24

-- Layout colonne (offset x dentro la riga)
local COL = {
  idx =    { x = 4,   w = 20 },
  icon =   { x = 28,  size = 16 },
  name =   { x = 50,  w = 186 },
  zone =   { x = 240, w = 106 },
  coord =  { x = 350, w = 64 },
  status = { right = 4 },
}

local frame
local titleFS
local progressFS
local filterRow
local scroll
local content
local rowFrames = {}
local filter = "all"   -- "all" | "pending" | "done"

-- ------------------------------------------------------- Costruzione

local function MakeLabel(parent, text, fsName)
  local fs = parent:CreateFontString(nil, "OVERLAY", fsName or "GameFontNormal")
  return fs
end

-- Creazione texture robusta: in 12.x la firma di CreateTexture e' cambiata
-- (il client indica "Usage: self:CreateTexture(params)"); su alcune
-- sottoclassi (es. Button) la vecchia forma (name, layer) non e' piu' valida.
-- Provo le varianti: senza argomenti (layer di default = ART, quello che
-- serve per l'icona) prima, poi la forma a tabella, poi la legacy.
local function SafeCreateTexture(parent)
  local variants = {
    function() return parent:CreateTexture() end,
    function() return parent:CreateTexture({}) end,
    function() return parent:CreateTexture(nil, "ART") end,
  }
  for _, v in ipairs(variants) do
    local ok, tex = pcall(v)
    if ok and tex then return tex end
  end
  return nil
end

-- Assicura che la texture sia su un layer visibile (ART). In caso la
-- creazione con parametri di default l'avesse messa in BACKGROUND, l'icona
-- esisterebbe ma non si vedrebbe; questa chiamata la risolve, se l'API c'e'.
local function ForceVisibleLayer(tex)
  if tex and tex.SetDrawLayer then
    for _, L in ipairs({ "ART", "OVERLAY" }) do
      local ok = pcall(function() tex:SetDrawLayer(L) end)
      if ok then return end
    end
  end
end

-- Trova il path dell'icona di un itemID. In questa build C_Item.GetItemIcon
-- e' probabilmente assente (tutte le icone cadevano sul fallback generico):
-- la fonte affidabile e' C_Item.GetItemInfo(itemID), la cui 11a restituzione
-- e' il path della texture. Provo in ordine, ognuna dietro pcall.
local function ResolveIconPath(itemID)
  if not itemID then return nil end
  if C_Item then
    if C_Item.GetItemIcon then
      local ok, p = pcall(C_Item.GetItemIcon, itemID)
      if ok and p and p ~= "" then return p end
    end
    if C_Item.GetItemIconByID then
      local ok, p = pcall(C_Item.GetItemIconByID, itemID)
      if ok and p and p ~= "" then return p end
    end
    if C_Item.GetItemInfo then
      -- 11 restituzioni: nome, qualita', livell*i, skill, stack, equip loc,
      -- e alla fine il path della texture. pcall restituisce ok + TUTTE le
      -- restituzioni, quindi le catturo tutte qui.
      local ok, n1, n2, n3, n4, n5, n6, n7, n8, n9, n10, texture =
        pcall(C_Item.GetItemInfo, itemID)
      if ok and type(texture) == "string" and texture ~= "" then
        return texture
      end
    end
  end
  return nil
end

-- Icona del libro dall'itemID (40/40 noti), con fallback icona libro generica.
local function SetupBookIcon(row, book)
  local iconTex = SafeCreateTexture(row)
  if not iconTex then return end
  ForceVisibleLayer(iconTex)
  iconTex:SetSize(COL.icon.size, COL.icon.size)
  iconTex:SetPoint("LEFT", row, "LEFT", COL.icon.x, (ROW_HEIGHT - COL.icon.size) / 2)
  local item = LibreriaTracker.GetBookIDs and LibreriaTracker.GetBookIDs(book)
  local iconPath = ResolveIconPath(item)
  if not iconPath then
    iconPath = "Interface\\Icons\\inv_misc_book_01"
  end
  if iconTex.SetTexture then
    iconTex:SetTexture(iconPath)
  end
end

local function BuildUI()
  frame = CreateFrame("Frame", "LibreriaTrackerFrame", UIParent)
  frame:SetFrameLevel(8)
  frame:SetSize(FRAME_W, FRAME_H)
  frame:SetPoint("CENTER", UIParent, "CENTER", 100, 0)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  -- Nota: SetClampRect/IsClampedToScreen non esistono nel client Forever (12.x):
  -- la finestra e' trascinabile senza clamping.
  --
  -- Trascinamento sulla sola BARRA DEL TITOLO (titlebar): nel client 12.x
  -- UnlockMovement e' assente (crash "attempt to call a nil value") e, piu'
  -- importante, se la finestra entra in modalita' trascinamento sopra un
  -- Button, il click sul Button non arriva. Con il drag confinato alla barra
  -- del titolo i click sulle righe restano intatti e non servono le API di
  -- movimento bloccato.
  local titlebar = CreateFrame("Frame", "LibreriaTrackerTitlebar", frame)
  -- 0.1.21: la barra non copre piu' gli ultimi 30px a destra: il pulsante X
  -- (angolo TOPRIGHT) era coperto e non riceveva mai il click (segnalato 0.1.20).
  titlebar:SetSize(math.max(FRAME_W - 30, 50), 26)
  titlebar:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
  -- 0.1.22: l'ancora TOPRIGHT a offset 0 RIMETTEVA la barra a tutta larghezza
  -- (due ancore orizzontali vincono su SetSize): l'offset -30 e' obbligatorio
  -- per lasciare libera la zona della X.
  titlebar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -30, 0)
  titlebar:EnableMouse(true)
  -- SetCursor come metodo del frame e' ASSENTE in questa build (crash 0.1.10);
  -- lo provo solo se esiste (il cursore e' decorativo, non bloccante).
  if titlebar.SetCursor then
    titlebar:SetCursor("GAME_WINDOW_MOVING")
  end
  -- DRAG: stato gestito da NOI (UI.dragging). Non ci si puo' fidare di
  -- IsMoving(): non e' mai stata verificata in questa build, e se e' assente
  -- il "stop" dell'OnMouseUp non scatta MAI -> finestra inceppata in modalita'
  -- trascinamento, che inghiotte TUTTI i click (righe, X) = bug 0.1.13/0.1.14.
  -- Con la nostra flag lo stop dipende solo da StartMoving/StopMovingOrSizing
  -- (verificato funzionanti in 0.1.10) + OnMouseUp.
  UI.dragging = false
  UI.dragStart = 0
  UI.dragStrategy = nil -- "manual" | "startdrag" | "moving"
  UI.dragX, UI.dragY = nil, nil  -- offset corrente della finestra (manual)
  UI.lastCX, UI.lastCY = nil, nil
  local function stopDrag()
    if UI.dragging ~= true then return end
    UI.dragging = false
    UI.dragStrategy = nil
    if frame and frame.StopMovingOrSizing then
      local ok, err = pcall(function() frame:StopMovingOrSizing() end)
      if not ok and frame.StopMoving then
        pcall(function() frame:StopMoving() end)
      end
    end
  end
  UI.StopDrag = stopDrag
  -- 0.1.38: legge l'offset corrente della finestra (riprendere un drag).
  -- GetPoint(1) restituisce (point, relativeTo, relativePoint, x, y)
  -- -> con pcall: (ok, point, relativeTo, relativePoint, x, y).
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
  -- 0.1.38: "il sinistro e' ancora premuto?" — la firma di
  -- IsMouseButtonDown varia tra build: numerica (1) o a stringa
  -- ("LeftButton"). Proviamo entrambe e restituiamo nil se nessuna
  -- risponde con un booleano (in quel caso il rilascio lo rileva
  -- OnMouseUp / il watchdog dei 4s).
  local function leftHeld()
    if type(IsMouseButtonDown) ~= "function" then return nil end
    local ok, r = pcall(IsMouseButtonDown, 1)
    if ok and type(r) == "boolean" then return r end
    local ok2, r2 = pcall(IsMouseButtonDown, "LeftButton")
    if ok2 and type(r2) == "boolean" then return r2 end
    return nil
  end
  -- 0.1.38: DRAG MANUALE — a ogni tick sposta la finestra DEL DELTA del
  -- cursore. 0.1.39: NEL CLIENT REALE (verificato in gioco) GetCursorPosition
  -- ha y che cresce VERSO L'ALTO, come i punti SetPoint => delta Y con lo
  -- STESSO segno (nessuna inversione).
  local function manualTick()
    local held = leftHeld()
    if held == false then stopDrag(); return end
    -- held == nil: API non risolutiva -> prosegue (rilascio coperto da
    -- OnMouseUp / watchdog).
    if type(GetCursorPosition) ~= "function" then stopDrag(); return end
    local okC, cx, cy = pcall(GetCursorPosition)
    if not (okC and type(cx) == "number" and type(cy) == "number") then return end
    if UI.lastCX == nil then UI.lastCX, UI.lastCY = cx, cy; return end
    local dx = cx - UI.lastCX
    local dy = cy - UI.lastCY
    UI.lastCX, UI.lastCY = cx, cy
    if dx == 0 and dy == 0 then return end
    local ox = UI.dragX or 100 -- ancora iniziale (CENTER UIParent +100, 0)
    local oy = (UI.dragY ~= nil) and UI.dragY or 0
    ox = ox + dx
    oy = oy + dy -- 0.1.39: stesso segno (questo client: y cursore verso l'alto)
    -- Clamp dentro lo schermo (solo se le API esistono e rispondono)
    local sw, sh, fw, fh
    if UIParent and UIParent.GetWidth and UIParent.GetHeight then
      local okW, w = pcall(function() return UIParent:GetWidth() end)
      local okH, h = pcall(function() return UIParent:GetHeight() end)
      if okW and type(w) == "number" and okH and type(h) == "number" then
        sw, sh = w, h
      end
    end
    if frame.GetWidth and frame.GetHeight then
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
    UI.dragX, UI.dragY = ox, oy
    if frame.SetPoint then
      pcall(function()
        frame:SetPoint("CENTER", UIParent, "CENTER", ox, oy)
      end)
    end
  end
  -- 0.1.32 (mantenuto): WATCHDOG anti-inceppamento del drag. In questo
  -- client OnMouseLeave e' RIFIUTATO (crash 0.1.12/13) e l'OnMouseUp della
  -- titlebar scatta SOLO se il mouse viene rilasciato sopra la titlebar:
  -- se l'utente rilascia SULLE RIGHE (o fuori dalla finestra), senza il
  -- watchdog la finestra resterebbe in modalita' trascinamento e
  -- INGHIOTTEREbbe tutti i click (sintomo 0.1.31). Fermato a 4s.
  -- 0.1.38: qui gira anche il tick del DRAG MANUALE.
  UI.DragWatch = function()
    if UI.dragging ~= true then
      UI.dragStart = 0
      return
    end
    local okG, t = pcall(GetTime)
    if okG and type(t) == "number" then
      if UI.dragStart == 0 then UI.dragStart = t end
      if (t - UI.dragStart) >= 4 then
        stopDrag()
        return
      end
    end
    if UI.dragStrategy == "manual" then
      manualTick()
    end
  end
  pcall(function()
    frame:SetScript("OnUpdate", function() UI.DragWatch() end)
  end)
  titlebar:SetScript("OnMouseDown", function(self, button)
    -- 0.1.38: il sinistro arriva come "LeftButton" in questo client
    -- (confermato 0.1.28 sulle righe); prima si accettava solo "Left"
    -- => la finestra NON era draggable (segnalato dall'utente).
    if button ~= "Left" and button ~= "LeftButton" then return end
    if UI.dragging == true or not frame then return end
    -- L'evento OnMouseDown stesso certifica che il sinistro e' premuto:
    -- se IsMouseButtonDown risponde, deve confermarlo (held ~= false).
    local held = leftHeld()
    if held == false then return end
    -- Strategia 1 (autonoma): MANUALE — OnUpdate + cursore.
    if type(GetCursorPosition) == "function" then
      local okC, cx, cy = pcall(GetCursorPosition)
      if okC and type(cx) == "number" and type(cy) == "number" then
        local ox, oy = readOffset()
        UI.dragging = true
        UI.dragStart = 0
        UI.dragStrategy = "manual"
        UI.dragX = ox or 100
        UI.dragY = oy or 0
        UI.lastCX, UI.lastCY = cx, cy
        return
      end
    end
    -- Strategia 2: NATIVE StartDrag (WoW moderna; si ferma da sola al
    -- rilascio del mouse).
    if frame.StartDrag then
      UI.dragging = true
      UI.dragStart = 0
      UI.dragStrategy = "startdrag"
      pcall(function() frame:StartDrag() end)
      return
    end
    -- Strategia 3: LEGACY StartMoving (verificato in 0.1.10).
    if frame.StartMoving then
      UI.dragging = true
      UI.dragStart = 0
      UI.dragStrategy = "moving"
      pcall(function() frame:StartMoving() end)
    end
  end)
  titlebar:SetScript("OnMouseUp", stopDrag)
  -- OnMouseLeave: questa build 12.x la rifiuta (crash 0.1.12/13:
  -- "bad argument #2 to '?' (Usage: self:SetScript(scriptTypeName [, script]))").
  -- Lo proviamo comunque in pcall: se il client lo supporta va bene,
  -- altrimenti il drag termina con OnMouseUp (che usa la nostra flag).
  pcall(function()
    titlebar:SetScript("OnMouseLeave", stopDrag)
  end)
  -- Nota: lo script "OnEscape" non esiste piu' nel client moderno.
  -- Il client chiude gia' con ESC la finestra in primo piano; in alternativa c'e' il pulsante X.
  frame:Hide()

  -- Sfondo
  local bg = frame:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(true)
  if bg.SetTexture then
    bg:SetTexture("Interface\\Tooltips\\UI-Tooltip-Background")
  end
  bg:SetVertexColor(0.06, 0.06, 0.08, 0.95)

  -- Titolo
  -- 0.1.34: etichette dalla tabella lingue (LT, Lang.lua); lingua corrente al
  -- momento della costruzione (default IT). Tooltip e feedback a run-time
  -- seguono sempre la lingua STICKY corrente (ultimo comando usato).
  titleFS = MakeLabel(frame, LT.t("ui_title"), "GameFontNormalLarge")
  titleFS:SetPoint("TOP", frame, "TOP", 0, -8)

  -- Pulsante chiudi
  local close = CreateFrame("Button", nil, frame)
  close:SetSize(20, 18)
  close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -6)
  close:SetText("X")
  close:SetNormalFontObject("GameFontNormalSmall")
  close:SetHighlightFontObject("GameFontNormalSmall")
  -- 0.1.20: OnMouseDown al posto di OnClick — in gioco (0.1.19) il click
  -- sulle righe NON veniva consegnato; OnMouseDown e' gia' confermato
  -- funzionante in questo client (drag della titlebar).
  close:SetScript("OnMouseDown", function()
    -- 0.1.21: diagnostica — se la label mostra "X:MouseDown" il Button
    -- funziona (era coperto dalla titlebar); se non cambia nulla, in
    -- questo client OnMouseDown sui Button non arriva.
    if LibreriaTracker.UI and LibreriaTracker.UI.SetStatusText then
      LibreriaTracker.UI.SetStatusText(LT.t("x_diag"), true)
    end
    frame:Hide()
  end)

  -- Progressi
  progressFS = MakeLabel(frame, "", "GameFontHighlightSmall")
  progressFS:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -30)

  -- Filtri
  filterRow = CreateFrame("Frame", nil, frame)
  filterRow:SetSize(FRAME_W - 20, 20)
  filterRow:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -48)

  local filterDefs = {
    { id = "all",     label = LT.t("filter_all") },
    { id = "pending", label = LT.t("filter_pending") },
    { id = "done",    label = LT.t("filter_done") },
  }
  local spacing = 0
  for _, def in ipairs(filterDefs) do
    local b = CreateFrame("Button", nil, filterRow)
    b:SetSize(80, 18)
    b:SetPoint("LEFT", filterRow, "LEFT", spacing, 0)
    spacing = spacing + 84
    b:SetText(def.label)
    b:SetNormalFontObject("GameFontHighlightSmall")
    b:SetHighlightFontObject("GameFontNormalSmall")
    b:SetScript("OnMouseDown", function()
      filter = def.id
      UI.Refresh()
    end)
  end

  -- Intestazione colonne
  local header = CreateFrame("Frame", nil, frame)
  header:SetSize(FRAME_W - 20, 16)
  header:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -68)
  local hbg = header:CreateTexture(nil, "BACKGROUND")
  hbg:SetAllPoints(true)
  if hbg.SetColorTexture then
    hbg:SetColorTexture(0.16, 0.16, 0.2, 0.9)
  end
  local function headerLabel(text, x, w)
    local fs = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetWidth(w)
    fs:SetWordWrap(false)
    fs:SetPoint("LEFT", header, "LEFT", x, 0)
    fs:SetText(text)
  end
  headerLabel("#", COL.idx.x, COL.idx.w)
  headerLabel(LT.t("h_book"), COL.name.x, COL.name.w)
  headerLabel(LT.t("h_zone"), COL.zone.x, COL.zone.w)
  headerLabel(LT.t("h_coord"), COL.coord.x, COL.coord.w)
  local statusHeader = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  statusHeader:SetJustifyH("RIGHT")
  statusHeader:SetPoint("RIGHT", header, "RIGHT", -COL.status.right, 0)
  statusHeader:SetText(LT.t("h_status"))

  -- Scroll
  scroll = CreateFrame("ScrollFrame", nil, frame)
  scroll:EnableMouse(true)
  scroll:SetSize(FRAME_W - 20, FRAME_H - 88 - 26)
  scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -88)
  -- API scroll del client moderno (12.x): SetVerticalScroll + UpdateScrollChildRect
  -- (come usa la UI ufficiale in HybridScrollFrame.lua). SetScrollData/VerticalScroll
  -- non esistono piu' in questa build.
  local function ScrollBy(delta)
    local maxScroll = math.max(content:GetHeight() - scroll:GetHeight(), 0)
    local cur = (scroll.GetVerticalScroll and scroll:GetVerticalScroll()) or 0
    local next = cur - delta * 30
    if next < 0 then next = 0 elseif next > maxScroll then next = maxScroll end
    scroll:SetVerticalScroll(next)
  end
  scroll.ScrollBy = ScrollBy
  scroll:SetScript("OnMouseWheel", function(self, delta)
    if self:IsShown() then
      ScrollBy(delta)
    end
  end)

  content = CreateFrame("Frame", nil, scroll)
  content:SetPoint("TOPLEFT", scroll, "TOPLEFT")
  content:SetWidth(FRAME_W - 20)
  scroll:SetScrollChild(content)

  -- Riga di aiuto in fondo
  local helpFS = MakeLabel(frame, LT.t("ui_help"), "GameFontHighlightSmall")
  helpFS:SetPoint("BOTTOM", frame, "BOTTOM", 0, 6)
  helpFS:SetTextColor(0.6, 0.6, 0.6)
end

-- ----------------------------------------------------------- Righe

local function BuildRows()
  for i, book in ipairs(books) do
    local row = CreateFrame("Button", "LibreriaTrackerRow" .. i, content)
    row:SetSize(ROW_W, ROW_HEIGHT)
    -- Nel client moderno i Button non hanno piu' fontstring automatica: le creo esplicite.
    row.book = book
    row.index = i
    -- 0.1.26: campi del guard anti-doppio-toggle. Inizializzati qui
    -- (false/0): in questo client i campi NON inizializzati di un Button
    -- possono restituire valori truthy (metatable), quindi mai fidarsi
    -- di una lettura "nil": il confronto e' sempre "==" esplicito.
    row.__ltDown = false
    row.__ltDownTime = 0

    -- Numero
    row.idxFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.idxFS:SetPoint("LEFT", row, "LEFT", COL.idx.x, 0)
    row.idxFS:SetText(i)

    -- Icona
    SetupBookIcon(row, book)

    -- Nome
    row.nameFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.nameFS:SetPoint("LEFT", row, "LEFT", COL.name.x, 0)
    row.nameFS:SetWidth(COL.name.w)
    row.nameFS:SetWordWrap(false)
    row.nameFS:SetText(book.name)

    -- Zona
    row.zoneFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.zoneFS:SetPoint("LEFT", row, "LEFT", COL.zone.x, 0)
    row.zoneFS:SetWidth(COL.zone.w)
    row.zoneFS:SetWordWrap(false)
    row.zoneFS:SetText(book.zone or "?")

    -- Coordinate (riempite in Refresh per il colore)
    row.coordFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.coordFS:SetPoint("LEFT", row, "LEFT", COL.coord.x, 0)
    row.coordFS:SetWidth(COL.coord.w)

    -- Stato (riempito in Refresh)
    row.statusFS = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.statusFS:SetJustifyH("RIGHT")
    row.statusFS:SetPoint("RIGHT", row, "RIGHT", -COL.status.right, 0)

    local tip = CreateFrame("GameTooltip", "LibreriaTrackerTip" .. i, UIParent, "GameTooltipTemplate")
    tip.owner = row
    row.tooltip = tip

    row:SetScript("OnEnter", function(self)
      local t = self.tooltip
      t:SetOwner(self, "ANCHOR_CURSOR")
      t:AddLine(("|cff9fc2ff%d. %s|r"):format(self.index, self.book.name))
      t:AddLine(LT.t("tip_zone", self.book.zone or "?"))
      if self.book.x and self.book.y then
        t:AddLine(LT.t("tip_coord", self.book.x, self.book.y))
      end
      if self.book.x2 and self.book.y2 then
        t:AddLine(LT.t("tip_coord_alt", self.book.x2, self.book.y2))
      end
      local mapID = LibreriaTracker.GetBookMapID and LibreriaTracker.GetBookMapID(self.book)
      if mapID then
        t:AddLine(LT.t("tip_mapid", mapID))
      else
        t:AddLine(LT.t("tip_mapid_new", LT.cur == "en" and "books" or "libri"), 1, 0.85, 0.4)
      end
      if self.book.faction then
        t:AddLine(LT.t("tip_faction", self.book.faction))
      end
      t:AddLine(self.book.source or "")
      if self.book.notes and self.book.notes ~= "" then
        t:AddLine(self.book.notes)
      end
      local item, quest = LibreriaTracker.GetBookIDs(self.book)
      if item then t:AddLine(LT.t("tip_itemid", item)) end
      if quest then t:AddLine(LT.t("tip_questid", quest)) end
      t:AddLine(LibreriaTracker.IsDone(self.book) and LT.t("tip_done") or LT.t("tip_notdone"), 0.55, 0.85, 0.55)
      if not LibreriaTracker.IsVerified(self.book) then
        t:AddLine(LT.t("tip_unverified"), 1, 0.85, 0.4)
      end
      t:AddLine("")
      t:AddLine(LT.t("tip_lclick"), 0.7, 0.7, 0.7)
      t:AddLine(LT.t("tip_rclick"), 0.7, 0.7, 0.7)
      t:Show()
    end)
    row:SetScript("OnLeave", function(self)
      self.tooltip:Hide()
    end)
    -- 0.1.26: MAPPA DEL CLICK in questo client (evidenze in gioco 0.1.19-0.1.25):
    --   * OnClick: NON consegnato sui Button (0.1.19).
    --   * OnMouseDown: consegnato per il SINISTRO (click mappa ok) E MPA-
    --     RIMENTE PER IL DESTRO con un valore NON "Right"/"RighButton"
    --     (0.1.25: il click destro ha prodotto il messaggio "mapID ..."
    --     del fallback SINISTRO, quindi down e' scattato con un button
    --     non-right, probabilmente nil).
    --   * OnMouseUp: visto UNA volta con "RighButton" (diag 0.1.21), ma
    --     potrebbe essere stato un sinistro letto male: nessuna mappa
    --     dei tasti e' affidabile.
    -- Strategia a prova di consegna (funziona con QUALSIASI combinazione):
    --   OnMouseDown: sinistro (Left/LighButton) -> mappa;
    --                qualsiasi altro valore (nil/Right/RighButton) -> toggle + flag.
    --   OnMouseUp:   destro (Right/RighButton) -> toggle SOLO se la press
    --                non e' gia' stata gestita da OnMouseDown (guard 0.5s).
    -- Ogni toggle scrive la diagnosi (valore button + esito) nella label:
    -- anche un fallimento in silenzio del toggle diventa visibile, e il
    -- valore di button ci dice esattamente come il client consegna i tasti.
    local function isLeftButton(b)
      local s = type(b) == "string" and b:lower() or nil
      if not s then return false end
      -- 0.1.28: il valore REALE del sinistro in questo client e' "LeftButton"
      -- (evidenza: la label 0.1.27 ha mostrato "DESTRO (button=LeftButton):
      -- annullato" su un click SINISTRO). Matching per sottostringa: copre
      -- "left", "leftbutton", "lighbutton" e qualsiasi altra variante.
      return s:find("left", 1, true) ~= nil or s:find("ligh", 1, true) ~= nil
    end
    local function isRightButton(b)
      local s = type(b) == "string" and b:lower() or nil
      if not s then return false end
      -- "right", "rightbutton", e la variante gia' vista "righbutton"
      -- (contiene "righ", NON "right" — per questo i due pattern).
      return s:find("right", 1, true) ~= nil or s:find("righ", 1, true) ~= nil
    end
    local function setLabel(text, ok)
      if LibreriaTracker.UI and LibreriaTracker.UI.SetStatusText then
        LibreriaTracker.UI.SetStatusText(text, ok)
      end
    end
    local function toggleBook(self, button)
      local okT, first = pcall(function()
        local done = LibreriaTracker.IsDone(self.book)
        if done then
          LibreriaTracker.Unmark(self.book)
        else
          LibreriaTracker.MarkDone(self.book, "manual")
        end
        return not done -- true = ora e' segnato
      end)
      if not okT then
        setLabel(LT.t("toggle_err", tostring(button), tostring(first)))
        return
      end
      local nowDone = first
      setLabel((nowDone and LT.t("toggle_done") or LT.t("toggle_undone"))
        .. " " .. self.book.name, nowDone)
    end
    row:SetScript("OnMouseDown", function(self, button)
      -- 0.1.32: SONDA di consegna — PRIMA di qualsiasi logica, la label
      -- registra che il click e' ARRIVATO alla riga e con quale valore
      -- di button il client lo consegna (canale affidabile = label,
      -- 0.1.17+). Se dopo un click la label NON cambia, l'evento non e'
      -- arrivato (finestra inceppata in drag o riga coperta): il
      -- watchdog sopra sblocca il primo caso, e il diag 0.1.32 riporta
      -- lo stato del secondo.
      setLabel(LT.t("click_probe", tostring(button), self.book.name), true)
      self.__ltDown = false
      self.__ltDownTime = 0
      if isLeftButton(button) then
        if LibreriaTracker.OpenBookMap then
          LibreriaTracker.OpenBookMap(self.book)
        end
        return
      end
      -- Qualsiasi altro valore (nil/Right/RighButton): in questa build il
      -- destro arriva qui (0.1.25). Lo trattiamo come toggle.
      self.__ltDown = true
      local okG, t = pcall(GetTime)
      if okG and type(t) == "number" then self.__ltDownTime = t end
      toggleBook(self, button)
    end)
    row:SetScript("OnMouseUp", function(self, button)
      if not isRightButton(button) then return end
      -- Guard: se OnMouseDown di questa press ha gia' fatto il toggle,
      -- NON rifarlo (doppio toggle = nessun effetto visibile).
      if self.__ltDown == true then
        local stale = true
        local dt = self.__ltDownTime
        if type(dt) == "number" and GetTime then
          local okG, t = pcall(GetTime)
          if okG and type(t) == "number" then
            stale = (t - dt) >= 0.5
          end
        end
        if not stale then
          self.__ltDown = false
          return
        end
      end
      self.__ltDown = false
      toggleBook(self, button)
    end)

    rowFrames[i] = row
  end
end

-- --------------------------------------------------------- Aggiornamenti

local function Refresh()
  if not frame then return end
  local done = 0
  for _, book in ipairs(books) do
    if LibreriaTracker.IsDone(book) then done = done + 1 end
  end
  progressFS:SetText(LT.t("progress", done, #books))

  local visibleIndex = 1
  for i, book in ipairs(books) do
    local row = rowFrames[i]
    local isDone = LibreriaTracker.IsDone(book)
    local isVerified = LibreriaTracker.IsVerified(book)
    local show = true
    if filter == "pending" then show = not isDone
    elseif filter == "done" then show = isDone
    end

    if show then
      -- Stato
      row.statusFS:SetText(isDone and "[OK]" or "[--]")
      if isDone then
        row.statusFS:SetTextColor(0.55, 0.85, 0.55)
      else
        row.statusFS:SetTextColor(0.5, 0.5, 0.5)
      end
      -- Nome
      if isDone then
        row.nameFS:SetTextColor(0.55, 0.85, 0.55)
      else
        row.nameFS:SetTextColor(0.9, 0.9, 0.9)
      end
      -- Zona
      row.zoneFS:SetTextColor(0.7, 0.7, 0.7)
      -- Coordinate (ambra se posizione non verificata)
      if book.x and book.y then
        row.coordFS:SetText(("%s, %s"):format(book.x, book.y))
        if isVerified then
          row.coordFS:SetTextColor(0.85, 0.85, 0.85)
        else
          row.coordFS:SetTextColor(1, 0.85, 0.4)
        end
      else
        row.coordFS:SetText(LT.t("nodata"))
        row.coordFS:SetTextColor(0.55, 0.55, 0.55)
      end
      row:SetPoint("TOPLEFT", content, "TOPLEFT", 2, -(visibleIndex - 1) * ROW_HEIGHT)
      row:Show()
      visibleIndex = visibleIndex + 1
    else
      row:Hide()
    end
  end

  content:SetHeight(math.max(visibleIndex * ROW_HEIGHT, 10))
  -- API scroll del client moderno (12.x): SetVerticalScroll + UpdateScrollChildRect
  -- (come usa la UI ufficiale in HybridScrollFrame.lua). SetScrollData e' rimossa.
  local maxScroll = math.max(content:GetHeight() - scroll:GetHeight(), 0)
  local cur = (scroll.GetVerticalScroll and scroll:GetVerticalScroll()) or 0
  if cur > maxScroll then cur = maxScroll elseif cur < 0 then cur = 0 end
  scroll:SetVerticalScroll(cur)
  if scroll.UpdateScrollChildRect then
    scroll:UpdateScrollChildRect()
  end
end

local function Show()
  -- sblocco eventuale drag inceppato (flag locale: no-op se non in drag)
  if UI.StopDrag then UI.StopDrag() end
  frame:Show()
  Refresh()
end

local function Hide()
  if UI.StopDrag then UI.StopDrag() end
  frame:Hide()
end

local function Toggle()
  -- Toggle (anche da /libri vuoto) = via di scatto per una finestra inceppata
  -- in modalita' trascinamento: ferma il drag PRIMA di mostrare/nascondere.
  if UI.StopDrag then UI.StopDrag() end
  if frame:IsShown() then
    Hide()
  else
    Show()
  end
end

-- ------------------------------------------------------------ Init

if frame then
  -- gia' costruito (dopo /reload la finestra esiste gia' nella UI)
else
  BuildUI()
  BuildRows()
end

UI.ResolveIconPath = ResolveIconPath
UI.Refresh = Refresh
UI.Show = Show
UI.Hide = Hide
UI.Toggle = Toggle

-- 0.1.17: feedback VISIBILE nella finestra (la label sotto il titolo).
-- La chat in questo client potrebbe non consegnare i messaggi dell'addon:
-- il testo in finestra e' l'alternativa affidabile per i risultati /libri test.
UI.SetStatusText = function(text, ok)
  if progressFS then
    if type(text) == "string" and #text > 140 then
      text = text:sub(1, 139) .. "…"
    end
    progressFS:SetText(text)
    progressFS:SetTextColor(ok and 0.55 or 1, ok and 0.85 or 0.5, ok and 0.55 or 0.5)
  end
end
