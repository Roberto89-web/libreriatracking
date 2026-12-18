# Piano di sviluppo: addon "LibreriaTracker" per WoW Forever

> Documento operativo condiviso tra utente e LLM.
> Lingua: italiano. Codice e nomi di variabili in inglese.

**Stato (18-12-2026): v0.1.44 - PULSANTE "LIBRI": SENSIBILITA' DI ROTAZIONE UNIFORME (IMPLEMENTATA, in attesa validazione in gioco).** Validazione in gioco dell'utente (0.1.43): rotazione, salvataggio e toggle OK; UNICO difetto: "ruota correttamente ma sembrerebbe avere una sensibilita' sbagliata sulla rotazione, mi va velocemente nella posizione in alto e in basso, non riesce a calibrare correttamente". Causa: la 0.1.43 usava l'angolo ASSOLUTO del mouse rispetto al centro stime -> sensibilita' 1/raggio variabile (amplificazione ai "poli" alto/basso) + errore di stima del centro al mousedown. Fix 0.1.44 (MapButton.lua, DragTick): ROTAZIONE TANGENZIALE — a ogni tick, s = (mx-px, my-py) · t(θ) con t(θ)=(-sinθ, cosθ); dθ = s / Radius() radianti; θ += dθ (normalizzato 0-360). Risultato: 1px di mouse = 1px di arco in OGNI punto (sensibilita' UNIFORME), il movimento radiale NON ruota, niente atan/centro (eliminazione della dipendenza dal centro stime). Stato drag senza cx/cy: {state, sx, sy, px, py, acc}. Il resto dello stato machine 0.1.43 (soglia 6px, cap 4s, salvataggio LIVE, rilascio via OnUp/OnClick/tick, toggle su click) e' INVARIATO. Versione 0.1.44 in banner/diag/TOC -> **riavvio completo del client**. **Locale 237 PASS / 0 FAIL / 1 UNCONFIRMED** (sez. 19 riscritta in tangenziale: +check radiale-nuon-ruota, 2 segmenti da 103.67px = 180 gradi, 11.5px ~ 10 gradi). DA VALIDARE IN GIOCO: banner "0.1.44 loaded" -> trascina attorno alla minimappa: VELOCITA' ORMAI UNIFORME (stesso movimento = stessa rotazione in ogni punto) + calibrazione fine in alto/basso con movimenti piccoli -> rilascio: resta + toast -> click semplice ancora toggle -> /reload mantiene la posizione -> /libri diag: angle=... radius=...

**Stato (18-12-2026, archiviato): v0.1.43 - PULSANTE "LIBRI" DRAG-ROTATE (VALIDATA IN GIOCO per stato/toggle/salvataggio; sensibilita' corretta in 0.1.44).** Richiesta utente: "ho visto che gli altri addon fanno ruotare il bottone attorno alla minimappa e si salvano la posizione" (approvazione: "procedi"). Implementazione MapButton.lua: angolo (0=destra, 90=alto, 180=sinistra, 270=basso) in LibreriaTrackerDB.settings.mapButtonAngle (account, resiste a /reload + riavvio); raggio = min(minimapW,minimapH)/2 + 16 (GetWidth/GetHeight CONFIRMED); ancoraggio SetPoint CENTER con r*cos/r*sin; TRUCCO centro stime: al mousedown il cursore e' SUL bottone -> centro = mouse - r*(cos,sin)(angoloCorrente) (niente GetFrameCenter, non confermata); stato machine: OnDown (guardie invariate + solo Livello A + solo LeftButton) -> pending -> DragTick (soglia 6px, cap 4s, angolo = atan(y,x) del mouse vs centro stime, salvataggio LIVE, rilascio anche FUORI via IsMouseButtonDown) -> Finalize: drag -> SaveAngle + toast "posizione salvata" (LibreriaTracker.Toast, canale visibile); pending -> DoToggle (il click semplice e' il toggle, invariato). math.atan(y,x) (ATAN2) - math.atan2 e' solo Lua 5.1, il runner e' Lua 5.3. DIAG: +angle/radius alla sonda mapbtn. Versione 0.1.43 in banner/diag/TOC -> **riavvio completo del client**. **Locale 232 PASS / 0 FAIL / 1 UNCONFIRMED** (sez. 14 aggiornata click=down+up; nuova sezione 19: +24 check). DA VALIDARE IN GIOCO: banner "0.1.43 loaded" -> bottone a sinistra (default) -> trascina attorno alla minimappa -> rilascio: resta + toast -> click semplice ancora toggle -> /reload mantiene la posizione -> /libri diag mostra angle=.

**Stato (18-12-2026, archiviato): v0.1.42 - NOTIFICA X VISIBLE (VALIDATA IN GIOCO).** Utente in gioco: 0.1.41 validata (layout notifica OK, toast OK, pin OK), unico difetto: "non si vede la X per chiudere la notifica". Causa: la X della notifica NON aveva i font object espliciti che ha quella della finestra principale (UI.lua, visibile e funzionante in gioco) + meccanismo di testo del Button non affidabile in questo client. Fix 0.1.42: a closeBtn aggiunti SetNormalFontObject/SetHighlightFontObject ("GameFontNormalSmall", pattern esatto di UI.lua) + FontString "X" ESPLICITA nominata LibreriaTrackerZoneNoticeXFS (oro, CENTER, riusata dopo /reload) - le FontString in questo client sono sempre visibili. DIAG: +Xbtn/Xfs alla sonda notifica. Versione 0.1.42 in banner/diag/TOC -> **riavvio completo del client**. **Locale 208 PASS / 0 FAIL / 1 UNCONFIRMED** (nuova sezione 18: +7 check). VALIDAZIONE IN GIOCO (utente, 18-12-2026): banner "0.1.42 loaded" -> X visibile in alto a destra (oro) -> click X -> notifica chiusa. Utente: "si vede e funziona".

**Stato (18-12-2026): v0.1.41 — CONFERMA PIN VISIBLE + LAYOUT NOTIFICA ZONA (fix 0.1.40 dal screenshot utente).** Utente in gioco: "le funzionalità ci sono ma la notifica compare in modo disordinato e sovrapposto" (screenshot: hint sopra la riga libro, nomi a capo su 2-3 righe) + richiesta avviso "Pin posizionato sulla mappa correttamente" (la conferma era solo in chat = canale morto in questo client). Fix 0.1.41: (1) nuovo `ShowToast` in Core.lua (pattern banner 0.1.17, visto dall'utente): in alto a centro ~4s, frame nominata `LibreriaTrackerToast` + FS nominata (riuso post-/reload via rawget _G), chiamata al successo di OpenBookMap: "Pin posizionato correttamente: <nome> — apri la mappa (M)" (EN "Pin set correctly: … press M to open the map"); (2) ZoneNotice: hint SOTTO l'ultima riga (era dentro), nomi su UNA riga (larghezza 200px + troncamento oltre 30 caratteri, W 300). Versione 0.1.41 in banner/diag/TOC → **riavvio completo del client**. **Locale 202 PASS / 0 FAIL / 1 UNCONFIRMED** (suite nuova sezione 17: +18 check; wow_mock: SetText/GetText tracciati + frame/FS nominate = globali, fedele a WoW). DA FARE IN GIOCO: banner "0.1.41 loaded — OK" → Elwynn (nome su una riga + hint sotto) → click sinistro riga → TOAST in alto a centro → M → pin → The Barrens (3 righe ordinate).

**Stato (18-12-2026): v0.1.40 — NOTIFICA ZONA.** (Segue 0.1.39 — trascinamento: nella 0.1.39 l'asse Y era invertito, corretto; 0.1.38 finestra trascinabile; 0.1.36/37 pulsante "Libri" accanto alla minimappa; 0.1.35 pulsante mappa — versioni documentate nel README, qui registrate in blocco per il salto 0.1.34→0.1.40.) Quando il giocatore sta in una zona con libri ancora da consegnare compare una finestra compatta (draggable dalla barra alta, X per chiudere) con UNA RIGA PER LIBRO MANCANTE: icona (UI.ResolveIconPath), nome, coordinate; **click sinistro sulla riga = pin sulla mappa** (stesso flusso del click sinistro della lista, Core.OpenBookMap). Rilevamento: watchdog OnUpdate (throttle 1s) su GetCurrentMapChain + ZoneNameMatches — TUTTE API già confermate in gioco; eventi ZONE_CHANGED_NEW_AREA / PLAYER_ENTERING_WORLD in pcall (bonus se consegnati, il watchdog copre comunque). X = zona ignorata SOLO per la sessione (riappare in zona nuova o al login); refresh immediato su fatto/annulla/scan; a 0 mancanti la finestra si chiude da sola. Default ON, disattivabile con `/libri notifiche on|off` (EN `/books notice on|off`, accetta 1/0/true/false/accendi/spendi, feedback in chat), hint con il comando nella footer della finestra (lingua sticky). Nuovi file/edits: `ZoneNotice.lua` (TOC DOPO MapButton.lua, prima di Commands.lua), hook RefreshUI in Core.lua, 8 chiavi Lang.lua IT+EN, sub-comando + riga help + sonda diag in Commands.lua, banner/diag 0.1.40. **Locale 184 PASS / 0 FAIL / 1 UNCONFIRMED** (il UNCONFIRMED = Frame:GetFrameLevel, PREESISTENTE dalla 0.1.39 in MapButton.lua, già guardato con `if + pcall`; la 0.1.40 usa SetFrameLevel, CONFIRMED nel mock). DA FARE IN GIOCO (serve RIAVVIO COMPLETO, il TOC è cambiato): banner "0.1.40 loaded — OK" → Elwynn (book_001) → notifica con 1 riga (icona/nome/65.4, 70.1) → drag → X (chiusa, stessa zona non riappare) → rientro in zona → click sinistro riga → "Waypoint impostato" → M → pin → consegna → la riga sparisce → The Barrens (3 libri: 012/013/014) → `/libri notifiche off` (non compare più) / `on` (riappare subito).

**Stato (aggiornato 25-11-2026): v0.1.34 — I18N: `/libri` (ITALIANO) + `/books` (INGLESE), lingua STICKY.** Nuovi: file `Lang.lua` (tabella `LT` con `it`/`en` — ~130 chiavi con gli STESSI placeholder %d/%s in entrambe le lingue — + helper `LT.t(key, ...)` con fallback IT→chiave) e doppio slash command: `/libri` = IT, `/books` = EN, STESSO engine Parse. Lingua **STICKY** (decisione utente): l'ultimo comando usato decide la lingua degli output successivi (eventi automatici inclusi). Banner di carico + riga "loaded" = **SOLO INGLESE**: "LibreriaTracker 0.1.34 loaded — OK" (fuori da LT). Nomi LIBRI, ZONE (inglese canonico, requisito), ID e coordinate **invariati** in entrambe le lingue; le `notes` di Data.lua restano in italiano (dati, non UI). Comandi accettati in entrambe le lingue (`fatto|done`, `annulla|undo`, `stato|status`, `vai|waypoint`, `reset conferma|reset yes`). **Locale 122 PASS / 0 FAIL / 0 UNCONFIRMED** (suite +14 check: sezione 13 i18n — `BOOKS` registrato, fatto/undo/help EN, diag EN con nomi check inglesi "Icons: 2 different books" + "MapIDs: book zones resolved (40/40)", sticky EN→IT e cleanup). DA FARE IN GIOCO: /reload → banner "0.1.34 loaded — OK" → `/libri fatto 3` (IT "Consegnato") vs `/books done 3` (EN "Delivered") → `/books help` (righe EN) → `/libri diag` (IT) / `/books diag` (EN) → sticky → riporti il flag [OK] perso.

**Stato (25-11-2026): v0.1.33 — MAPIDs STATICI (dump MapDumper 25-11-2026 INTEGRATO).** Nuovo file `MapIDs.lua`: tabella zona→UiMapID (nomi IN INGLESE, chiave normalizzata) dal dump "MapDumper - Forever" (CurseForge) fornito dall'utente: ID strilciati DAL CLIENT, quindi stesso spazio di `UiMapPoint.CreateFromCoordinates` (set WaypointsNative). MapDumper NON è dipendenza a runtime: fonte one-off. `Core.ZoneMapID(zone)` (split anche su "/", "Westfall / Loch Modan" → 1436) e nuova priorità di `GetBookMapID`: override imparato (`/libri zona`) > `book.mapID` > dump. Copertura verificata **40/40** zone di Data.lua (nuova riga diag "MapIDs: zone libri risolte (40/40)"). Effetto: il click sinistro mette il pin **DA QUALSIASI POSIZIONE**, senza stare in zona e senza apprendimento. **Locale 108 PASS / 0 FAIL / 0 UNCONFIRMED** (suite +16 check: sezione 10e MapIDs; 10c/10d con tabella disabilitata per testare il percorso catena; sezione 6 aggiornata al nuovo comportamento). DA FARE IN GIOCO: /reload → banner 0.1.33 → da ANYWHERE click sinistro riga 1 (Elwynn 65.4/70.1) → "Waypoint impostato" → M → pin su Elwynn (valida anche lo spazio ID del dump vs il 3510 imparato a Ratchet).

**Stato (25-11-2026, 0.1.32 — FIX "CLICK MORTI" + AUDIT ZONE METHOD.GG, confermato "ottimo funziona" in gioco):** Report utente post-0.1.31: "click sx, niente; non funziona anche click destro" — SINTOMO COERENTE CON LA FINESTRA INCEPPATA IN MODALITA' TRASCINAMENTO (bug gia' visto in 0.1.13/14: rilasci il tasto fuori dalla titlebar, OnMouseLeave e' rifiutato dal client, il drag non termina mai e inghiotte TUTTI i click). Fix 0.1.32: watchdog OnUpdate che ferma il drag dopo 4s (GetTime, gia' confermato funzionante) + SONDA di consegna: qualunque click su una riga scrive SUBITO "Click (button=X): nome" nella label — un click "morto" diventa diagnosticabile (se la label non cambia, l'evento non arriva: il diag ora riporta dragging/IsMoving/OnMouseDown). NUOVA RIGA DIAG (sempre visibile): "UI: finestra INCEPPATA in drag?" con sblocco immediato = /libri (chiudi) + /libri (apri). In parallela, AUDIT ZONE CON METHOD.GG (08-11-2026, fonte di verita' scelta dall'utente): 18 zone corrette/risolte in Data.lua (book_003 Ironforge, book_012/013/014 The Barrens, book_017 Stranglethorn Vale, ...); stime da verificare in gioco: book_029 Ashenvale, book_039 Silverpine Forest, book_033/034 Burning Steppes. **Locale 92 PASS / 0 FAIL / 0 UNCONFIRMED.** Da fare in gioco: /reload → banner 0.1.32 → se i click sono morti: /libri + /libri (sblocca) → poi test book_013 da Ratchet; se no: /libri diag.

**FATTI IN-GAME (0.1.17, confermati dall'utente 25-11-2026):**
- **Chat = canale morto**: l'utente NON ha MAI visto un messaggio chat dell'addon (dal 0.1.12 in poi,
  incluso il marker di build 0.1.17). Catena a 3 canali (C_ChatInfo → ChatFrameAddMessage →
  DEFAULT_CHAT_FRAME) tutti inefficaci verso l'utente. → 0.1.18: TUTTI i feedback comando sono
  specchiati ANCHE nella finestra (label sotto il titolo, `UI.SetStatusText` da Core.Print).
- **Finestra**: visibile dall'utente ma il testo NON si può copiare ("non riesco a copiartele").
- **Dialogo d'errore**: il testo SI può copiare (l'utente ha incollato errori WoW più volte) →
  **canale di trasferimento affidabile**. 0.1.18: `/libri diag` = self-test completo consegnato
  come `error()`: copiare dal dialogo (il messaggio, fino a "File:") e incollare al dev.
- **TEST IN-GAME 0.1.18 — DIAG COMPLETO OTTENUTO (25-11-2026, 22 check, 15 P / 7 F)**:
  - **ICONE = REALI**: "P Icone: item 203755" E "P Icone: 2 libri diversi -> icone distinte"
    → almeno una di GetItemIcon/GetItemIconByID/GetItemInfo funziona; NON è il fallback.
  - **ScrollFrame**: "P API disponibili" (il set moderno, incluso SetVerticalScroll/UpdateScrollChildRect
    usati dalla UI) | F: Delete() (assente, GC), SetScrollData+5 sorelle (assenti). Entrambi attesi.
  - **MAPPA = MORTA**: C_Map.OpenMapFrame/SetMapToMap/GetPlayerMapID e MapPins.AddMapPin tutti
    assenti → pin mappa e `/libri zona` (mapID) impossibili in questa build. Fallback = testo in
    finestra (già mirato via 0.1.18).
  - **TIMESTAMP (RISOLTO 0.1.19)**: TimeUtil, C_DateAndTime, GetDate assenti; **time() FUNZIONA**
    (diag 0.1.19: "P Timestamp: time()") → GetNow() la usa; mock allineato.
  - OnMouseLeave rifiutata (attesa, coperto da OnMouseUp+flag).
  - Stack del diag: l'handler ChatCommands riceve (argstr, EditBox) → la doppia firma Parse è OK.

**v0.1.16/0.1.17 (già attive in-game):**
- 0.1.16: `Print` 3 canali pcall; `Parse` doppia firma (stringa SlashCmdList OPPURE tabella token
  ChatCommands); `RunSelfTest` in pcall; sonda sez.11 in pcall.
- 0.1.17: banner load visibile (`LibreriaTrackerBanner`, ~8s, alto centro — VISTO dall'utente);
  riepilogo test nella finestra (`UI.SetStatusText`); nomi FAIL nella riga di stato (tronca 140).

**v0.1.18 (locale 49 PASS / 0 FAIL / 1 UNCONFIRMED):**
- Mirror feedback in finestra (Core.Print → UI.SetStatusText se disponibile).
- `/libri diag`: report come errore copiabile; righe "P nome" / "F nome: dettaglio".
- Check icone distinte + `UI.ResolveIconPath` esposta.
- UNCONFIRMED residuo locale: `Texture:SetDrawLayer`.

---

*(Storico) Stato v0.1.15 — FIX finestra "bloccata" (drag inceppato) + self-test con output progressivo.*

**BUG finestra bloccata (0.1.13/0.1.14, segnalato dall'utente):** click su righe e su X inerti,
finestra non interattiva. Causa più probabile: `IsMoving()` NON verificata mai in questa build;
se assente, l'OnMouseUp della titlebar non chiamava MAI `StopMovingOrSizing` → finestra inceppata
in modalità trascinamento (che in WoW inghiotte tutti i click interni). Fix 0.1.15:
- drag governato da flag nostra (`UI.dragging`): OnMouseDown → `dragging=true` + StartMoving
  (pcall); OnMouseUp/OnMouseLeave → `UI.StopDrag()` se flag, con pcall su StopMovingOrSizing
  (fallback StopMoving). Zero dipendenza da IsMoving.
- `UI.Show/Hide/Toggle` chiamano `UI.StopDrag()` prima → **`/libri` (vuoto) = via di scatto**
  per sbloccare una finestra già inceppata, senza restart.
- `/libri test`: ogni riga ora viene stampata APPENA verificata (non solo a fine test):
  anche con un crash a metà, il report parziale resta in chat + si vede "=== self-test: avvio ===".
- Mock: invariato (StartMoving/StopMovingOrSizing restano CONFIRMED). Suite: 43 PASS / 0 FAIL / 1 UNCONFIRMED.

**CRASH AL LAUNCH (0.1.12, risolto in 0.1.13):**
`bad argument #2 to '?' (Usage: self:SetScript(scriptTypeName [, script]))` a UI.lua:162.
Causa: questa build 12.x **rifiuta il nome dello script "OnMouseLeave"** (OnMouseDown/OnMouseUp
delle righe precedenti funzionavano). Fix 0.1.13: gestore OnMouseLeave avvolto in `pcall`
(il drag resta coperto da OnMouseUp, che WoW consegna alla finestra che ha preso l'OnMouseDown).
Mock `test/wow_mock.lua` replicato: `SetScript("OnMouseLeave")` ora fa lo stesso errore del client
(e il pcall dell'addon lo neutralizza → suite verde). Aggiunta sonda `/libri test` (sez. 11) che
documenta in gioco se OnMouseLeave è accettata o rifiutata.

**CRASH n.2 (trovato in /libri test dopo il restart 0.1.13):**
`Commands.lua:115: attempt to call a nil value` = `ScrollFrame:Delete()` — in 12.x il metodo
`Object:Delete()` NON ESISTE (era nel mock come "universale"; ora in MISSING). Fix 0.1.14:
chiamata guardata (`if f.Delete then f:Delete() end`) + riga informativa nel report
("[FAIL] ScrollFrame: Delete() (metodo) (assente in 12.x: cleanup a GC)" = ATTESA).
Nota positiva: il fatto che /libri test arrivasse a quella riga conferma che 0.1.13 ha
completato BuildUI → la finestra si apre e il fix OnMouseLeave ha tenuto.

**Fix 0.1.12 (precedente, tuttora valido):**

**Trovato e corretto il bug dei comandi.** Il pattern di `Parse`
`"^%s*(%S+)%s*(%S+)?%s*(%S+)?%s*(%S+)?%s*$"` NON funzionava: in Lua (TUTTE le versioni,
incluso WoW) il suffisso `?` NON può essere applicato a un gruppo di capture `(...)`:
dopo `)` il `?` è letto come carattere LITTERALE, quindi ogni /libri <sub> cadeva in Toggle.
VERIFICATO SUI MOTORI REALI (non solo fengari): Lua 5.4.6 e LuaJIT 2.1 (semantica 5.1) →
`("fatto 3"):match(...)` = nil; `("abc"):match("(%a+)?$")` = nil; controllo `("bxc"):match("a?b")` = 'b'.
Fix 0.1.12: `Parse` ora scompone i token con `gmatch("%S+")` (portabile su ogni Lua).
Aggiunta sonda a `/libri test` (sez. 10) che conferma in gioco: tokenizzazione OK + vecchio
pattern "non matcha" (evidenza del pitfall). Build marker in chat al load: "0.1.12 caricata".

**HARNESS LOCALE (fengari) TUTTO VERDE: 43 PASS / 0 FAIL / 1 UNCONFIRMED.**
L'unico UNCONFIRMED è `Texture:SetDrawLayer` (da confermare in gioco con le icone).
Sezione 9 (comandi) ora usa controlli chat "a finestra" (solo righe nuove) e corregge un
falso positivo preesistente (/libri 3 verificava il libro 1 anziché il 3).

**Base v0.1.10:** UI a colonne (numero, icona, nome, zona, coordinate, stato); click sinistro
riga = apri mappa con pin / fallback chat; click destro = toggle consegna manuale; /libri zona
(bulk) + /libri zona <n> (apprendimento mapID via C_Map.GetPlayerMapID, salvato nel DB account).
API da sondare in 12.x (tutte guardate + sondate da /libri test): C_Item.GetItemIcon,
C_Map.OpenMapFrame, C_Map.SetMapToMap, C_Map.GetPlayerMapID, MapPins.AddMapPin.
Storico fix: SetClampRect (0.1.2), OnEscape (0.1.3), Frame:SetTextColor (0.1.4), fontstring
Button (0.1.5), SetScrollData/VerticalScroll (0.1.6-0.1.7), GetDate/os.time (0.1.8-0.1.9),
catena TimeUtil→C_DateAndTime.GetTime→GetDate (0.1.9), SetCursor assente (0.1.11),
tokenizzazione Parse (0.1.12), SetScript "OnMouseLeave" assente (0.1.13), Object:Delete() assente (0.1.14).
TESTATO IN GIOCO (0.1.8-0.1.9): caricamento, finestra, lista, filtri, scroll ok; auto-detection
quest al login (book_001, quest 79092); fix timestamp. 40/40 itemID + 38/40 questID in Data.lua
(Wowhead Forever + WCLBox, 25-11-2026).

**DIAG 0.1.19 (fatto 25-11-2026): "P Timestamp: time()" — mappatura client COMPLETA (per il set di API allora noto).**
FAIL residue (7, tutte note/accettabili, identiche tra locale e in-game):
Delete(), SetScrollData+5 sorelle, C_Map.OpenMapFrame/SetMapToMap/GetPlayerMapID,
MapPins.AddMapPin, OnMouseLeave (rifiutato da SetScript).

**0.1.24 (25-11-2026): WAYPOINT RIPROPPOSTO — WaypointsNative (riferimento, /way x y,
noto funzionante in questo client) usa UN SET DI API DIVERSO, non coperto dal diag 0.1.18:
C_Map.GetBestMapForUnit / CanSetUserWaypointOnMap / SetUserWaypoint,
UiMapPoint.CreateFromCoordinates(mapID, x/100, y/100, 0), C_SuperTrack.SetSuperTrackedUserWaypoint.
Integrato in OpenBookMap (click sinistro) + GetCurrentMapInfo (/libri zona);
9 sonde nuove nel diag. Se il diag 0.1.24 le mostra P → il pin mappa torna (nativo),
e /libri zona ri-impara i mapID con GetBestMapForUnit.**

**DIAG 0.1.24 (fatto 25-11-2026): TUTTE LE SONDE NUOVE = P (pin mappa tornato in vita).**
ShowUI = F (la mappa si apre col tasto M; SuperTrack tiene il pin visibile).
→ Flusso finale click sinistro: /libri zona (nella zona) → mapID imparato
  → click sinistro sulla riga → waypoint nativo + "Waypoint impostato — apri la mappa (M)".

**0.1.26 (25-11-2026): CLICK DESTRO — strategia a prova di consegna.**
Evidenza in gioco 0.1.25: click destro su una riga → label "mapID ..." = OnMouseDown
scattato con un valore NON "Right"/"RighButton" (prob. nil); OnMouseUp("RighButton")
visto solo 1 volta (0.1.21, forse un sinistro letto male). Nessuna mappa dei tasti affidabile:
toggle ora su Qualsiasi evento non-sinistro (down non-left OPPURE up right) + guard
anti-doppio-toggle 0.5s (GetTime) + diagnosi "DESTRO (button=X): segnato/annullato"
nella label. Attenzione client: campi non inizializzati dei Button restituiscono valori
truthy (metatable) → guard campi inizializzati alla creazione, confronto "== true".
→ CONFERMATO IN GIOCO 25-11-2026: "il tasto destro funziona".

**0.1.28 (25-11-2026): VALORE REALE DEL SINISTRO = "LeftButton".**
La diagnosi label 0.1.27 ("DESTRO (button=LeftButton): annullato" su un click
SINISTRO) ha rivelato che 0.1.26/0.1.27 riconoscevano solo "Left"/"LighButton":
il sinistro cadeva nel ramo "qualsiasi altro → toggle" (il destro funzionava
appunto perché cadeva nello stesso ramo). Fix: matching per sottostringa
(sinistro: contiene "left" o "ligh"; destro: contiene "right" o "righ") →
robusto a Left/LeftButton/LighButton/Right/RightButton/RighButton.
Diagnosi rinominata "TOGGLE (button=...)". Suite: +2 check sui valori reali.

**0.1.40 (18-12-2026): NOTIFICA ZONA — richiesta utente, finestra compatta con i libri mancanti della zona.**
Decisioni utente: UNA notifica per zona (lista tutti i mancanti), X = ignorata SOLO per la
sessione (riappare in zona nuova o al login, niente salvataggio in DB), refresh immediato su
fatto/annulla/scan e auto-chiusura a 0 mancanti, click riga = pin esattamente come la lista,
drag + X come la finestra principale, default ON + `/libri notifiche on|off`.
  * NUOVO FILE ZoneNotice.lua (TOC dopo MapButton.lua, prima di Commands.lua — dipende da
    Core: DB/IsDone/ZoneNameMatches/GetCurrentMapChain/OpenBookMap/Print, e da
    UI: ResolveIconPath). Frame `LibreriaTrackerZoneNotice` su UIParent, default (260,-150);
    posizione drag persistita in LibreriaTrackerDB.settings.zoneNoticePos (account).
  * Righe: POOL (Delete() assente in questo client) — `LibreriaTrackerZoneNoticeRow<i>`
    riusate dopo /reload, icone via UI.ResolveIconPath (fallback inv_misc_book_01),
    nome + coordinate. Click SINISTRO (Left|LeftButton) = Core.OpenBookMap(book);
    destro NON fa nulla (niente consegna accidentale).
  * Rilevamento: watchdog OnUpdate (frame Zw) throttle 1s via GetTime — chiave zona =
    concat mapID della catena (GetCurrentMapChain, pcall); cambio chiave → Evaluate().
    Eventi ZONE_CHANGED_NEW_AREA + PLAYER_ENTERING_WORLD su frame Evt (pcall RegisterEvent;
    se il client non li consegna, il watchdog copre lo stesso). Evaluate() idempotente:
    IsEnabled → dismissed[key] → PendingBooks(chain) (stessa logica LearnZoneMapID:
    tutta la catena + ZoneNameMatches, filtri: non IsDone E book.x/y presenti) →
    Rebuild/Hide.
  * Drag: COPIA del pattern UI.lua 0.1.38/39 (OnMouseDown "Left"/"LeftButton",
    readOffset via GetPoint(1), manualTick OnUpdate con delta GetCursorPosition —
    y verso l'alto stesso segno —, clamp UIParentGetWidth/GetHeight, watchdog 4s,
    OnMouseUp, OnMouseLeave in pcall perché rifiutato dal client).
  * Core.lua: RefreshUI → pcall ZoneNotice.Refresh (guarda a run-time, il TOC la carica
    DOPO Core); banner + label load → 0.1.40.
  * Lang.lua: +8 chiavi IT/EN (notice_title/hint/on/off/dismissed, usage_notice,
    help_notice, st_notice) — placeholder %s (nome comando) nello STESSO ORDINE.
  * Commands.lua: sub "notifiche"|"notice" (stesso blocco di "pulsante", accetta
    on/off/1/0/true/false/accendi/spendi) + riga help + sonda DIAG "Notifica zona
    (0.1.40): stato e API" (mod/frame/enabled/shown/zone/pending) + helpUsage +
    header DIAG 0.1.40.
  * TOC: Version 0.1.40 + ZoneNotice.lua → **riavvio completo del client** (non /reload).
  * run_check.js: ZoneNotice.lua in ADDON_FILES.
  * Suite: NUOVA SEZIONE 16 (+30 check): modulo/frame/barra/X costruiti; default ON;
    Elwynn 1 riga (book_001) + click riga = waypoint (Mock.waypointCalls) + destro inerte;
    Badlands+catena 4 righe (022 + 035/036/037 padre); fatto 22 → refresh immediato 3 righe
    + riga 4 nascosta; annulla 22 → 4; X → chiusa, stessa zona non riappare, nuova zona
    (7777) riappare; notifiche off/on + /books notice off/on (EN sticky); watchdog zona
    (7776 Azeroth → niente notifica); drag barra (LeftButton/Left, delta y stesso segno,
    rilascio fuori → watchdog ferma, posizione persistita).
    **184 PASS / 0 FAIL / 1 UNCONFIRMED** (GetFrameLevel = preesistente 0.1.39, guardato).

**0.1.41 (18-12-2026): CONFERMA PIN VISIBLE + LAYOUT NOTIFICA ZONA — fix dal screenshot utente.**
Feedback utente post-0.1.40 in gioco: funzionalità presenti e pin OK, MA (1) la notifica
"compare in modo disordinato e sovrapposto" (screenshot popup-libreria.png); (2) richiesta
un avviso visibile tipo "Pin posizionato sulla mappa correttamente".
Cause lette dallo screenshot: (a) la riga hint (comando on/off) era piazzata a `y + 14`
= DENTRO l'ultima riga libro (non sotto); (b) il nome a SetWidth(170) andava A CAPO su
2-3 righe per i nomi lunghi; (c) la conferma "Waypoint impostato" era SOLO IN CHAT —
canale morto in questo client (noto dal 0.1.17) -> l'utente non l'ha mai vista.
  * Core.lua: nuovo `ShowToast(text)` — pattern del banner di carico 0.1.17 (visto
    dall'utente in gioco): frame Nominato `LibreriaTrackerToast` su UIParent (600x26,
    alto-centro -90, SetFrameLevel 100) + FS nominata `LibreriaTrackerToastFS` (globale;
    riusata dopo /reload via rawget(_G), stesso pattern di ZoneNotice/MapButton),
    testo verde, auto-occultamento 4s via OnUpdate. Chiamato in OpenBookMap al successo
    (dopo i Print, che restano per chi ha la chat): `LT.t("toast_pin", book.name)`.
  * Lang.lua: +2 chiavi IT/EN `toast_pin`: "Pin posizionato correttamente: %s — apri la
    mappa (M)" / "Pin set correctly: %s — press M to open the map".
  * ZoneNotice.lua: W 290→300; nome 170→200px (NAME_W) + `ShortenName` (oltre 30
    caratteri → primi 27 + "..." — niente dipendenza dal wrapping del client); hint a
    `y + 2` dove y = FONDO dell'ultima riga (era `y + 14` dentro la riga). Esposti
    `hintFS` + `rows` per la suite.
  * Versione 0.1.41: banner + riga "loaded" + header DIAG (Commands.lua) + TOC →
    **riavvio completo del client** (la versione TOC cambia).
  * wow_mock.lua: SetText/GetText TRACCATI (la suite verifica i testi reali: nome riga
    troncato, hint, toast); CreateFrame/CreateFontString NOMINATI = globali (fedele a
    WoW: l'addon fa rawget(_G) per riusarli dopo /reload).
  * Suite: NUOVA SEZIONE 17 (+18 check): toast IT (book_001) creato+mostrato; riuso senza
    duplicati alla 2a chiamata + testo aggiornato al nuovo libro; EN sticky; hint SOTTO
    l'ultima riga (y_hint < y_riga, coordinate TOPLEFT negative: più in basso = più
    negativo); TUTTI i nomi riga <= 30 caratteri; libro finto 46 caratteri → presente
    troncato "primi 27 + ..."; cleanup.
    **202 PASS / 0 FAIL / 1 UNCONFIRMED** (GetFrameLevel = preesistente, guardato).
DA FARE IN GIOCO (RIAVVIO COMPLETO): banner "0.1.41 loaded — OK" → Elwynn: nome su una
riga sola + hint sotto (non sovrapposta) → click sinistro riga → TOAST in alto a centro
(~4s) → M → pin → The Barrens: 3 righe ordinate.

**0.1.42 (18-12-2026): NOTIFICA X VISIBLE - feedback utente "tutto corretto, solo non si vede la X".**
Validazione in gioco dell'utente post-0.1.41: layout notifica OK, toast OK, pin OK;
rimane un solo difetto: la X per CHIUDERE la notifica zona NON si vede
(screenshot: angolo alto-de destro vuoto).
Confronto con la X della finestra PRINCIPALE (UI.lua, in gioco VISIBLE e funzionante):
lei usa FONT OBJECT espliciti (SetNormalFontObject/SetHighlightFontObject
"GameFontNormalSmall") che la notifica non aveva; inoltre in questo client il
meccanismo di testo del Button non e' affidabile (la X "a capo" di UI.lua si vede
perche' i font object sono confermati) -> doppia via.
  * ZoneNotice.lua: a closeBtn aggiunti SetNormalFontObject + SetHighlightFontObject
    ("GameFontNormalSmall", guardati) = pattern esatto della X funzionante di UI.lua;
    IN PIU' FontString "X" ESPLICITA sul pulsante (nominata
    LibreriaTrackerZoneNoticeXFS, OVERLAY, GameFontHighlightSmall, colore oro
    1/0.85/0.35, ancorata CENTER) - le FontString in questo client sono SEMPRE
    visibili (titolo, hint e nomi delle righe si vedono); nominata = riusata dopo
    /reload (stesso pattern di toast/ZoneNotice). Esposto ZN.xFS per la suite.
  * Commands.lua: sonda DIAG notifica + "Xbtn=..." (IsShown) + "Xfs=..." (GetText).
  * Versione 0.1.42: banner + riga "loaded" (Core.lua) + header DIAG (Commands.lua)
    + TOC -> **riavvio completo del client** (la versione TOC cambia).
  * Suite: NUOVA SEZIONE 18 (+7 check): pulsante presente, FS "X" presente, testo
    "X", FS ancorata al pulsante, click X -> notifica chiusa (comportamento invariato).
    **208 PASS / 0 FAIL / 1 UNCONFIRMED** (GetFrameLevel = preesistente 0.1.39, guardato).
VALIDAZIONE IN GIOCO (utente, 18-12-2026, riavvio completo): banner "0.1.42 loaded" ->
notifica con X VISIBILE in alto a destra (oro) -> click X -> notifica chiusa.
Utente: "si vede e funziona".

**0.1.43 (18-12-2026): PULSANTE "LIBRI" DRAG-ROTATE — "come gli altri addon".**
Richiesta utente: "ho visto che gli altri addon fanno ruotare il bottone attorno alla
minimappa e si salvano la posizione" (approvazione: "procedi"). Portata: SOLO Livello A
(minimappa); Livello B (fallback accanto alla mappa) resta fisso, come 0.1.35.
Comportamento: click semplice (senza muovere) = TOGGLE (invariato da 0.1.36);
trascina = rotazione attorno alla minimappa (resta a 1 px dal bordo); rilascio =
angolo salvato (resiste a /reload e riavvio) + toast "posizione salvata" (canale
visibile, la chat e' morta).
  * MapButton.lua: angolo in gradi (0=destra, 90=alto, 180=sinistra, 270=basso;
    y WoW cresce verso l'alto, verificato 0.1.39); DEFAULT_ANGLE = 180 (sinistra,
    comportamento storico). Salvataggio: LibreriaTrackerDB.settings.mapButtonAngle
    (account-level).
  * Raggio = min(minimapW, minimapH)/2 + 16 via GetWidth/GetHeight (CONFIRMED),
    fallback 96. Ancoraggio: SetPoint("CENTER", anchor, "CENTER", r*cos, r*sin).
  * CENTRO STIMATE (trucco, evita GetFrameCenter non confermata): al mousedown
    il cursore e' SUL bottone e il bottone e' a raggio r da centro all'angolo
    corrente -> centro = mouse - r*(cos,sin)(angoloCorrente). Tutte le dipendenze
    (GetCursorPosition, IsMouseButtonDown, GetWidth/GetHeight) sono gia' CONFIRMED.
  * Stato machine (sostituisce Press): OnDown (guardie invariate: disabilitato /
    nascosto / anchor chiuso -> inerte; non-LeftButton -> DoToggle immediato;
    manca GetCursorPosition -> DoToggle immediato = fallback pre-0.1.43;
    SOLO Livello A: B/C -> DoToggle) -> drag={state="pending", sx, sy, cx, cy, acc}
    -> DragTick(elapsed): cap 4s; IsMouseButtonDown(1)==false -> Finalize;
    movimento < 6px resta "pending" (= click); oltre 6px -> "dragging",
    angolo = atan(grado)(y,x) del mouse vs centro stime + AnchorAt + SaveAngle LIVE;
    OnUp/OnClick -> Finalize (dragging -> SaveAngle + toast; pending -> DoToggle).
    OnClick copre il caso client senza OnMouseUp; guard anti-doppio-toggle (0.5s
    lastPress) impedisce doppio toggle se entrambi arrivano.
  * math.atan(y, x) = atan2: funziona sia in Lua 5.1 (WoW) sia in Lua 5.3
    (fengari, runner locale); math.atan2 esiste solo in Lua 5.1 -> NO.
  * Frame dedicato del drag-tick: LibreriaTrackerMapBtnDragTick (nominato, riusato
    dopo /reload; OnUpdate -> DragTick; no throttle = rotazione fluida).
  * Core.lua: export LibreriaTracker.Toast = ShowToast (per il toast salvataggio).
  * Lang.lua IT+EN: mapbtn_tooltip aggiornato (suggerimento drag) + nuova chiave
    toast_mapbtn_saved ("Pulsante 'Libri': posizione salvata" / "Books button:
    position saved").
  * Commands.lua: sonda DIAG mapbtn + "angle=..." + "radius=..." (pcall);
    header DIAG 0.1.42 -> 0.1.43.
  * ReAnchor (watchdog Sync): Livello A ora ancora all'angolo SALVATO
    (auto-guarigione coerente); Livello B invariato.
  * Export MB.Angle/MB.Radius/MB.DragState/MB.SetAngle (diag + suite).
  * Versione 0.1.43: banner + riga "loaded" (Core.lua) + header DIAG (Commands.lua)
    + TOC -> **riavvio completo del client** (la versione TOC cambia).
  * Suite: sez. 14 aggiornata (toggle = OnMouseDown + OnMouseUp; i casi inerti
    invariati: OnDown restituisce prima del pending); NUOVA SEZIONE 19 (+24 check):
    tick frame, API esposte, default 180, raggio 66 (mock 100x100), ancoraggio
    x=-66, click senza movimento = toggle + angolo invariato + idle, pending dopo
    mousedown, micro-movimento < 6px resta pending, movimento grande -> dragging,
    angolo segue il mouse (90=alto), bottone sul bordo (y=+66), finestra NON apre
    durante il drag, rilascio FUORI via tick (IsMouseButtonDown), drag terminato,
    angolo salvato nel DB, toast "posizione salvata", rilascio dopo drag non toggle,
    Sync ri-ancora all'angolo salvato, SetAngle(270) -> basso, OnMouseUp = via di
    rilascio valida, stato finale 180.
    **232 PASS / 0 FAIL / 1 UNCONFIRMED** (GetFrameLevel = preesistente, guardato).
DA FARE IN GIOCO (RIAVVIO COMPLETO): banner "0.1.43 loaded — OK" -> bottone a
SINISTRA (default, come 0.1.42) -> trascina il bottone attorno alla minimappa
(segue la traiettoria circolare, a 1 px dal bordo) -> rilascia: il bottone resta
dove l'hai messo + toast "posizione salvata" in alto a centro -> click semplice
apre/chiude la finestra (comportamento 0.1.36 invariato) -> /reload: posizione
MANTENUTA (non torna a sinistra) -> riavvio: posizione mantenuta -> /libri diag:
la riga "Pulsante mappa" riporta "angle=... radius=...".
VALIDAZIONE IN GIOCO (utente, 18-12-2026): rotazione, salvataggio, toast, toggle e
posizione mantenuta OK; UNICO difetto: sensibilita' non uniforme ("mi va velocemente
nella posizione in alto e in basso, non riesce a calibrare correttamente") ->
corretto in 0.1.44.

**0.1.44 (18-12-2026): PULSANTE "LIBRI" — SENSIBILITA' DI ROTAZIONE UNIFORME (tangenziale).**
Feedback utente (0.1.43 in gioco): "ruota correttamente ma sembrerebbe avere una
sensibilita' sbagliata sulla rotazione, mi va velocemente nella posizione in alto e
in basso, non riesce a calibrare correttamente".
Causa (angolo assoluto): angolo = atan2 del mouse rispetto al centro STIMATO al
mousedown -> la sensibilita' effettiva varia lungo la circonferenza (amplificazione
vicino ai "poli" verticale alto/basso) + l'errore di stima del centro (±meta'
bottone) fa variare il raggio effettivo -> "veloce" in alto/basso, non calibrabile.
Fix (rotazione tangenziale, NESSUN centro necessario, NESSUN atan):
  * MapButton.lua DragTick: a ogni tick s = (dfx, dfy) · t(θ) con df = mouse −
    ultimo-tick e t(θ) = (−sinθ, cosθ) (tangente a θ, y UI verso l'alto come
    verificato 0.1.39); dθ = s / Radius() in radianti; θ = (θ + deg(dθ)) % 360;
    AnchorAt + SaveAngle LIVE (come 0.1.43).
  * Proprieta': 1px di movimento tangenziale del mouse = 1px di arco sulla
    circonferenza, in OGNI punto (sensibilita' uniforme per costruzione);
    la componente radiale del movimento NON ruota (niente scatti); niente clamp
    per-tick (mappatura proporzionale).
  * Stato drag: rimossi cx/cy (centro stime); aggiunti px/py (ultimo tick,
    aggiornati a ogni tick anche in pending, cosi' il delta resta piccolo);
    sx/sy (soglia 6px) e acc (cap 4s) invariati. OnDown senza stima del centro.
  * Invariati: stato machine (pending/dragging/Finalize), soglia 6px, cap 4s,
    rilascio via OnMouseUp/OnClick/tick-IsMouseButtonDown, toggle su click
    semplice, toast "posizione salvata", sync auto-guarigione, guard Livello A.
  * Suite sez. 19 riscritta in tangenziale (mock r=66: 90 gradi = π/2·66 =
    103.67px di arco; direzione verificata: da 180 l'alto, da 90 la destra, da 0
    il basso, da 270 la sinistra; NUOVO check: movimento radiale > soglia
    avvia il drag ma NON ruota; 11.5px di arco ≈ 10 gradi).
  * Versione 0.1.44: banner + riga "loaded" (Core.lua) + header DIAG (Commands.lua)
    + TOC -> **riavvio completo del client**.
  * **Locale 237 PASS / 0 FAIL / 1 UNCONFIRMED** (GetFrameLevel = preesistente,
    guardato).
DA FARE IN GIOCO (RIAVVIO COMPLETO): banner "0.1.44 loaded — OK" -> trascina il
bottone attorno alla minimappa: la VELOCITA' deve essere la stessa in ogni punto
(stesso movimento del mouse = stessa rotazione, anche in alto/basso) ->
calibrazione FINE con movimenti piccoli -> rilascio: resta + toast "posizione
salvata" -> click semplice ancora toggle -> /reload: posizione mantenuta ->
/libri diag: "angle=... radius=...".

**0.1.34 (25-11-2026): I18N — /libri (IT) + /books (EN), stessa logica, lingua STICKY.**
Decisioni utente (25-11-2026): due comandi separati (non un flag), lingua STICKY
(l'ultimo comando usato decide la lingua dei messaggi successivi; gli eventi
automatici al login/turn-in usano la lingua corrente), banner di carico SOLO INGLESE,
zone/nomi/coordinate INVIOLATI in entrambe le lingue. Implementazione:
  * NUOVO FILE Lang.lua (caricato dopo MapIDs.lua, prima di Core.lua): `LT = { cur = "it" }`
    + tabelle `LT.it` / `LT.en` con ~130 chiavi (Core, UI, Comandi, nomi dei check del
    self-test) e `LT.t(key, ...)` — formatta con `:format(...)`, fallback IT poi chiave.
    Placeholder %d/%s identici e nello STESSO ORDINE in IT e EN (regola).
  * Core.lua: TUTTI i Print/feedback via LT.t (delivered, unmarked, reset, debug, scan,
    zona, waypoint, pin_fail, id_saved, verified, banner_fail). Riga di carico + banner:
    "LibreriaTracker 0.1.34 loaded — OK" (SOLO INGLESE, fuori da LT — decisione utente).
    Dove il messaggio cita un comando: `LT.cur == "en" and "books" or "libri"`.
  * UI.lua: titolo/filtri/intestazioni/help = lingua al BUILD (default IT); tooltip,
    label, probe click e toggle = lingua STICKY a run-time (LT.t).
  * Commands.lua: `CmdName()` (libri|books) per help + "Uso:"; Help/ShowStatus/
    ShowPosition via LT.t; Nomi dei check del self-test via LT.t (st_*); diag a 0.1.34.
    Registrazione: `Wrap(lang)` = imposta `LT.cur = lang` poi `Parse(argstr, arg2)`
    (doppia firma ChatCommands | SlashCmdList passa invariata). `/libri` = Wrap("it"),
    `/books` = Wrap("en"), sia su ChatCommands che sul fallback SlashCmdList
    (SLASH_LIBRI1/SLASH_BOOKS1).
  * TOC: Version 0.1.34 + Lang.lua nella lista. run_check.js: Lang.lua in ADDON_FILES.
  * Suite: NUOVA SEZIONE 13 (i18n, +14 check): LT presente con it/en; BOOKS registrato;
    /books fatto 3 → "Delivered" + sticky EN; /books undo 3 → "Mark removed";
    /books help → "Commands:" + riga "/books done <n|name>"; /books diag → errore con
    "DIAG" + "Icons: 2 different books" + "MapIDs: book zones resolved (40/40)";
    /libri fatto 3 dopo EN → "Consegnato" + sticky torna IT; cleanup annulla 3.
    **122 PASS / 0 FAIL / 0 UNCONFIRMED.**
  * Nota: la suite resta IT di default (LT.cur="it" + il wrapper /libri forza IT) →
    tutti i 108 check precedenti restano verdi senza modifiche.
  * Documentazione: guida d'uso aggiornata (25-11-2026) in
    `ikidk\GUIDA_USO_LibreriaTracker.md` (IT) e `GUIDA_USO_LibreriaTracker_EN.md` (EN),
    sincronizzate anche nell'addon come `README.md` (IT) + `README_EN.md` (EN) —
    sostituiscono il README v0.1.10. Contenuto: comandi /libri+ /books, flusso,
    cosa mandare in caso di errori (diag completo, dialogo errore), e come
    segnalare coordinate/zona sbagliate (3-4 dati + workaround /libri zona <n>).

**0.1.33 (25-11-2026): MAPIDs STATICI — il dump MapDumper entra in addon, i click mettono il pin da ANYWHERE.**
L'utente ha consegnato il dump JSON "MapDumper - Forever" (CurseForge, eseguito 25-11-2026 in questo
client): tutti gli UiMapIDs strilciati dal client. Verifica: TUTTE le 40 zone di Data.lua hanno un
UiMapID nel dump (Elwynn 1429, The Barrens 1413, Ironforge 1455, Silverpine 1421, Burning Steppes
1428, ...; "Westfall / Loch Modan" → Westfall 1436). Decisione: dump = fonte ONE-OFF, l'addon NON
dipende da MapDumper a runtime. Cosa fa:
  * NUOVO FILE MapIDs.lua: `LibreriaTracker_MapIDs` = zona (chiave normalizzata: minuscola, senza
    spazi/segno, = output di Core.normalize()) → UiMapID. Le 31 zone dei libri + ~20 zone classic
    d'appendice + i 3 continenti/Azeroth. Header cita la fonte e la data del dump.
  * Core.lua: `ZoneMapID(zone)` — lookup normalizzato, con split su "/" (una zona "Westfall /
    Loch Modan" prova le parti nell'ordine → 1436). `GetBookMapID` con priorità:
    1) override imparato in gioco (`/libri zona`, LibreriaTrackerDB — verità del client, VINCENTE),
    2) `book.mapID` (Data.lua, tutti nil oggi), 3) dump. Esposto `LibreriaTracker.ZoneMapID` (test/diag).
  * TOC: `MapIDs.lua` dopo `Data.lua`; Version 0.1.33. Banner + Print + stringa diag a 0.1.33
    (nuovo file → va riletto il TOC: logout/login oppure /reload, che in 12.x rilancia il load).
  * Commands.lua (diag): NUOVA RIGA "MapIDs: zone libri risolte (40/40)" — il conteggio sta NEL NOME
    (in questo client i dettagli appaiono solo sulle FAIL).
  * run_check.js: `MapIDs.lua` in ADDON_FILES (fase sintassi + esecuzione).
  * Suite: +16 check → **108 PASS / 0 FAIL / 0 UNCONFIRMED**.
    - NUOVA SEZIONE 10e (tabella ATTIVA): API esposta; Elwynn→1429, Barrens→1413;
      "Westfall / Loch Modan"→1436; case-insensibile; input non stringa→nil; copertura 40/40;
      book_001 GetBookMapID→1429 dal dump; override 3510 VINCE sul dump; book_013→1413;
      waypoint "da qualsiasi posizione" (giocatore su mappa ignota 99999, catena vuota di nomi) →
      pin su 1429, NIENTE apprendimento nell'override.
    - SEZIONI 10c/10d: tabella DISABILITATA (save/`{}`/restore) perché testano il percorso
      APPRENDIMENTO A CATENA (motivo d'essere del 0.1.27-29): con la tabella attiva quei percorsi
      non si eserciterebbero più.
    - SEZIONE 6 aggiornata al nuovo comportamento: giocatore in zona DIVERSA (mock 7777 "Tirisfal
      Glades") + click sinistro riga 1 → ora atteso WAYPOINT (tabella statica, pin su 1429) e
      feedback "Waypoint impostato" — era il fallback "zona+coordinate" pre-MapIDs.
  * Mock: nessuna modifica necessaria (CanSetUserWaypointOnMap accetta qualsiasi mapID; 99999
    ignota al mock = "da qualsiasi posizione" senza catena di nomi).
PROSSIMO PASSO CRITICO (validazione dello SPAZIO ID): in gioco, da QUALSIASI posizione, click
sinistro riga 1 (Elwynn 65.4/70.1). Se il pin (tasto M) cade nel punto giusto su Elwynn, il dump
conferma l'ID-space di `UiMapPoint.CreateFromCoordinates` — e la catena di apprendimento resta
solo backup di sicurezza.

**0.1.32 (25-11-2026): CLICK MORTI — watchdog anti-drag-inceppato + sonda di consegna + diag stato UI.**
Report utente: dopo /reload su 0.1.31, click sinistro = niente, click destro = niente.
La logica righe non e' cambiata dalla 0.1.26 (destro confermato funzionante in gioco),
quindi il sospetto n.1 e' il vecchio bug 0.1.13/14: finestra inceppata in StartMoving
(rilascio fuori dalla titlebar + OnMouseLeave rifiutato = drag mai terminato = tutti i
click inghiottiti). La 0.1.32 copre il caso e rende diagnosticabile ogni altro:
  * UI.lua: DragWatch — OnUpdate sulla finestra ferma il drag se dura >4s (GetTime,
    confermato funzionante in gioco; OnUpdate su Frame gia' usato dal banner di carico).
    Un trascinamento reale dura molto meno: nessun impatto sull'uso normale.
  * UI.lua: SONDA di consegna — OnMouseDown della riga scrive PRIMA di tutto
    "Click (button=X): nome" nella label (canale affidabile). Se un click NON fa
    cambiare la label, l'evento non arriva alla riga: il problema e' a monte
    (drag-inceppato, risolto dal watchdog, o riga coperta → diag).
  * Commands.lua: NUOVA RIGA DIAG (sempre nel report, PASS o FAIL):
    "UI: finestra INCEPPATA in drag?" → dragging=<bool> IsMoving=<bool>
    riga1.OnMouseDown=<si/no> DragWatch=<bool>; su FAIL suggerisce lo sblocco
    /libri + /libri. (I frame nominati sono globali in WoW.)
  * Suite: sezione 12 (watchdog t+0 attivo → t+5 fermato; riga 1 con OnMouseDown).
    **92 PASS / 0 FAIL / 0 UNCONFIRMED.**
  * Versione: TOC/Core banner/diag string a 0.1.32 (solo Lua → /reload).
SBLOCCO IMMEDIATO (senza attendere il watchdog): /libri (chiudi) + /libri (apri) —
Toggle chiama StopDrag.

**0.1.31 (25-11-2026): ZONE IN INGLESE CANONICO — i fati del client sono chiusi, l'ultimo ostacolo era la lingua.**
Diag 0.1.30 IN GIOCO ha confermato entrambi i fatti mancanti:
  * "Mappa: GetMapInfo CAMPI = [flags,mapID,mapType,name,parentMapID]" → il campo nome
    e' **"name"** (la 0.1.30 lo risolve già col fallback di mapNameOf — nient'altro da fare);
  * "catena zone attuali = [The Barrens] > [Kalimdor] > [Azeroth]" → i nomi zona del
    client sono IN INGLESE, mentre Data.lua era in italiano/francese: il confronto
    NON poteva mai scattare (e durante la prova di book_013 l'utente stava in
    The Barrens, non a Ratchet).
Cosa fa 0.1.31 (decisione utente: "non tradurre, tieni sempre la versione in inglese"):
  * Data.lua: tutte le 34 zone con nome certo → inglese canonico (Elwynn Forest,
    Tirisfal Glades, Blackrock Spire, Westfall, Silverpine Forest, Ashenvale,
    Dustwallow Marsh, Darkshore, Stranglethorn Vale, Stonetalon Mountains, Tanaris,
    Alterac Mountains, Arathi Highlands, Desolace, Wetlands, Badlands, Swamp of Sorrow,
    Silithus, Searing Gorge, Maraudon, Western/Eastern Plaguelands, Winterspring, Feralas).
    NON cambiate: Loch Modan, Orgrimmar, Azshara.
  * RESOLTE POI CON L'AUDIT METHOD.GG (08-11-2026, fonte di verita' scelta
    dall'utente): 18 zone corrette/risolte, tra cui book_003 Ironforge (NON
    Blackrock Spire), book_008 Duskwood, book_012/013/014 The Barrens (NON
    Stranglethorn Vale), book_016 Thousand Needles, book_017 Stranglethorn Vale,
    book_021 Dustwallow Marsh, book_023/024 Swamp of Sorrows, book_025 The
    Hinterlands, book_026 Tanaris, book_030 Felwood, book_033/034 Burning Steppes
    (book_033 riceve anche le coordinate 31.1/30.1 di Method). RIMANEGONO A STIMA
    (verificare in gioco): book_029 Ashenvale (dentro una dungeon, prob. Sunken
    Temple), book_039 Silverpine Forest (WCLBox 43.4/41.2). Nota: la lista Method
    esclude book_024/029/039/040 (i 4 libri extra della nostra lista).
  * Mock (wow_mock.lua): catena inglese stile classic — 8888 "Badlands" (distretto) →
    7777 "Eastern Plaguelands" (padre) → 7776 "Azeroth"; 3510 "Elwynn Forest".
  * Suite (check_suite.lua): sezione 6 (fallback con "Tirisfal Glades", chat "Elwynn
    Forest"), 10c/10d allineate, matcher in coppie inglesi, 10d riscritta:
    book_035 (Eastern Plaguelands) nel distretto 8888 → apprende il PADRE 7777 +
    waypoint su 7777; book_022 (Badlands) → best map 8888; fallback LearnBookMapID
    (book_002, zona non in catena) → 8888. **87 PASS / 0 FAIL / 0 UNCONFIRMED.**
  * Versione: TOC/Core banner/label/diag string tutti a 0.1.31 (solo Lua → /reload).

**0.1.30 (25-11-2026): IL CLIENT NON ESPONE "mapName" — scopriamo il campo giusto.**
Diag 0.1.29 in gioco: riga "Mappa: catena zone attuali = [?] > [?] > [?]" -> parentMapID
FUNZIONA (la struttura distretto->padre esiste, 3 livelli) MA "mapName" e' ASSENTE dalla
tabella GetMapInfo: il nome della zona sta sotto un campo con altro nome. Fin qui
(0.1.27-29) ZoneNameMatches girava su nomi nil -> "non sono in zona" anche davanti a Baxtan.
Cosa fa 0.1.30:
  * mapNameOf(info) in Core.lua: prova "mapName" poi "name"/"zoneName"/"mapTitle"/"title"/
    "label" e prende la prima stringa trovata. Se uno di questi e' il campo reale,
    il riconoscimento zona torna a funzionare SUBITO (nessun altro passo).
  * NUOVA SONDA DIAG (Commands.lua): "Mappa: GetMapInfo CAMPI = [a,b,c,...]" -> dump dei
    NOMI DEI CAMPI della tabella (nel nome del check, sempre visibile, anche su PASS).
    Alla prossima /libri diag sappiamo il campo esatto e lo aggiungiamo a mapNameOf().
  * Suite: 83 PASS / 0 FAIL / 0 UNCONFIRMED. Mock allineato al FATTO (tabella
    senza "mapName", nome sotto "name" = primo candidato): la suite ora verifica
    il percorso REALE di fallback, non il caso ideale.
WORKAROUND (già 0.1.29, non serve la 0.1.30): /libri zona <n> impara il mapID SENZA
confronto nomi -> poi click sinistro = waypoint. Funziona per qualsiasi libro.

**0.1.29 (25-11-2026): CATENA DELLE MAPPE (parentMapID) — il caso "davanti al libro a Ratchet".**
Evidenza in gioco: click sinistro su libro 13 (Baxtan, zona "Savane" in Data.lua) con il
giocatore letteralmente davanti al libro a Ratchet → "non sono in zona". Causa: in questo
client GetBestMapForUnit restituisce il DISTRETTO (Porto Paranco) e 0.1.27 confrontava
solo quel nome con "Savane" → nessun match. Fix: GetCurrentMapChain() cammina
GetMapInfo(mapID).parentMapID (≤4 livelli, seen-set anti-ciclo) e:
  * OpenBookMap: prima voce della catena il cui nome corrisponde alla zona del libro
    → usa e salva il mapID DI QUELLA VOCE (es. Savane, non Porto Paranco);
  * /libri zona (bulk): ogni libro confrontato con TUTTE le voci, salva quella che
    corrisponde; messaggio senza match elenca la catena;
  * /libri zona <n>: voce che corrisponde per nome, altrimenti chain[1] (best map) —
    senza confronto nomi, quindi SEMPRE impara (workaround garantito).
Diag: riga "Mappa: catena zone attuali = [distretto] > [padre] > ..." (i NOMI REALI
del client sono nel nome del check → visibili anche su PASS; il dettaglio solo su FAIL).
Rischio residuo: se i nomi client non somigliano a quelli di Data.lua (es. "Savane"
francese vs "Savana di Stranglethorn" italiano), il match non scatta → il diag lo
rivela e si allinea Data.lua (o si usa /libri zona 13). Suite: +8 check (sezione 10d:
distretto 8888 → padre 7777; waypoint sulla mappa 7777; /libri zona <n> sceglie la
voce corretta; fallback best map).

**0.1.27 (25-11-2026): PARITÀ CON WAYPOINTSNATIVE — nessun più limite "zona non registrata".**
Domanda utente: /way non ha quel limite perché usa la mappa ATTUALE (GetBestMapForUnit)
presumendo che il giocatore ci sia già. Ora OpenBookMap fa lo stesso quando ha senso:
mapID libro sconosciuto + zona attuale (GetMapInfo.mapName) che corrisponde alla zona
del libro (ZoneNameMatches) → usa il mapID attuale e lo auto-salva (equiv. /libri zona <n>).
Matcher: uguaglianza normalizzata, contenimento, o >=2 parole significative (>=4 char).
Fallback aggiornato: "mapID zona sconosciuto: se sei nella zona, /libri zona <n> lo impara
subito (senza confronto nomi)". Diag: riga "Mappa: GetMapInfo nome attuale = [NOME]"
(il report mostra il dettaglio solo sui FAIL, quindi il nome e' dentro il nome del check)
per validare in gioco il confronto nomi.

**PROSSIMI PASSI (post-0.1.44, 18-12-2026):**
- **DA VALIDARE - 0.1.44 (sensibilità uniforme della rotazione):** riavvio completo →
  banner "0.1.44 loaded — OK" → trascina il bottone attorno alla minimappa: la
  VELOCITÀ deve essere la STESSA in ogni punto (anche in alto/basso, prima era
  "veloce") → calibrazione fine con movimenti piccoli → rilascio: resta + toast
  "posizione salvata" → click semplice ancora toggle → /reload mantiene la
  posizione → /libri diag: "angle=... radius=...".
- **FATTO - 0.1.42 validata in gioco dall'utente (18-12-2026):** banner "0.1.42 loaded" →
  X visibile in alto a destra (oro) → click X → notifica chiusa. Utente: "si vede e funziona".
- **FATTO - 0.1.41** (layout notifica, toast, pin) **e 0.1.40** (notifica, click=pin, default ON).
- **Ancora da provare in gioco (se non già fatto):** drag della notifica dalla barra;
  `/libri notifiche off|on` in gioco; watchdog zona (la notifica riappare dopo
  uscita/rientro in zona).
- **Se il drag non parte (o si incecca):** `/libri diag` → la riga "UI: finestra
  INCEPPATA in drag?" riguarda la finestra PRINCIPALE; per la notifica il watchdog
  interno la ferma dopo 4s comunque (stesso pattern 0.1.39).
- **Se qualcosa non torna:** `/libri diag` (la riga "Notifica zona" riporta ora
  "Xbtn=... Xfs=..."), testo COMPLETO del dialogo d'errore, versione del banner.

**PROSSIMI PASSI (post-0.1.34, ancora aperti se non eseguiti):**
1. **In gioco (validazione 0.1.34): `/reload` → banner "LibreriaTracker 0.1.34 loaded — OK"**
   (SOLO INGLESE) → `/libri fatto 3` → conferma IT "Consegnato" → `/libri annulla 3`;
   `/books done 3` → conferma EN "Delivered" → `/books undo 3`; `/books help` → righe EN
   (Commands:, done/undo/status/go); `/libri diag` = report IT; `/books diag` = report EN
   (stesso contenuto, nomi inglesi); sticky: dopo /books, un `/libri` riporta l'IT.
2. **In gioco (da 0.1.33, ancora aperto): da QUALSIASI POSIZIONE click sinistro riga 1
   (Elwynn Forest, 65.4/70.1) → "Waypoint impostato" → M → pin nel punto giusto su Elwynn**
   (valida lo spazio ID del dump 1429 vs la API waypoint).
3. Se un libro NON va (pin fuori posto o zona sbagliata): l'override resta il correttivo
   — `/libri zona <n>` (o `/books zona <n>`) stando nella zona giusta (vince sul dump).
4. Zone A STIMA da verificare in gioco (audit Method.gg): book_029 Ashenvale
   (Sunken Temple?), book_039 Silverpine Forest, book_033/034 Burning Steppes.
   Nota 0.1.33: anche se la zona esatta non è quella, il pin ora parte dal mapID
   della zona nominata → l'errore visibile diventa un indizio per correggere
   Data.lua (zona) più in fretta.
5. Riporta il flag [OK] tolto per errore: click destro sul libro (o `/libri fatto <n>` / `/books done <n>`).
6. Login 2º personaggio → progressi separati (i mapID imparati restano in
   LibreriaTrackerDB = account, condivisi; ora contano poco: li dà il dump).
7. 1.0.0: riordino, note d'installazione (inclusi /libri e /books), eventuale riordino comandi diag.
Step 0a (elenco libri) approvato dall'utente. Step 0b: ID oggetto/quest compilati il
25-11-2026 (fonte Wowhead Forever + WCLBox); correzione in gioco con `/libri set` se necessario.

---

## 1. Obiettivo

Addon per World of Warcraft: **Forever** (client ufficiale Blizzard,
famiglia Mainline, API 12.x) che:

1. Elenca **tutti i 40 libri della libreria**.
2. Mostra **dove si trova ciascun libro** (zona, coordinate, oggetto/luogo).
3. Mostra se ciascun libro è **già consegnato** oppure no (progressi **per personaggio**).
4. Salva i progressi tra sessioni (SavedVariablesPerCharacter).
5. Rileva le consegne in automatico (quest o scomparsa dalla borsa), con fallback manuale.
6. Finestra con la lista + posizione in chat per `/libri vai` (pin minimappa: fase 4).

---

## 2. Regole per l'LLM

- **Non inventare dati.** ID/coordinate mancanti = `nil` + `verified = false`.
- **Non eseguire il gioco.** Mai dichiarare "funziona" senza test: indicare
  cosa va testato e chiedere l'output degli errori all'utente.
- **API**: solo quelle della famiglia Mainline 12.x del client Forever. Ogni
  API non sicura va usata dietro controllo di presenza (`if X then`).
- **Dopo ogni versione**: elencare cosa è testato e cosa no.

---

## 3. Dati di input (COMPILATO)

| # | Dato | Valore | Stato |
|---|------|--------|-------|
| 1 | Versione client | **WoW Forever ufficiale** (build 1.60.1, famiglia Mainline 12.x, non Classic) | ✅ |
| 2 | Numero interfaccia | **16001** (verificabile in gioco: `/run print(GetBuildInfo())`) | ✅ |
| 3 | Nome libreria | Raccolta "Library" di Forever: 40 libri lootabili, milestone 10/20/25/35 con ricompense; quest "Friend of the Library" + 3 "Greater Friend of the Library" | ✅ |
| 4 | Consegna | **Ogni libro ha la propria quest di consegna** al bibliotecario di fazione: Orda = Owen Thadd (Quartiere della Magia, Sepulcra, ~73.4/33.0), Alleanza = Garion Wendell (Torre dei Maghi, Roccavento, ~49.0/86.4). Gli 8 "libri di livello 60" potrebbero essere consegnati dal maestro dei Maghi se il bibliotecario rifiuta (Oran Snakewrithe per Orda) | ✅ (fonte guide, da confermare in gioco) |
| 5 | Lista libri | **40 libri, vedi `LibreriaTracker/Data.lua`** (approvati dall'utente il 25-11-2026) | ✅ |
| 6 | Posizioni | Zone + coordinate da guide pubbliche (Wowhead Forever, Endgame Tools, Method.gg, 60.tools, ott-nov 2026); **nessuna verificata in gioco**; 5 casi incerti (book_020, 024, 033, 037, 039, 040) | ⚠️ da verificare in gioco con `/libri ok <n>` |
| 7 | Rilevamento consegna | Strategia: **`C_QuestLog.IsQuestFlaggedCompleted(questID)`** (catch-up login + `/libri scan`) + `QUEST_TURNED_IN` (abbinamento ID quest o titolo quest ↔ nome libro, con auto-apprendimento questID) + scomparsa oggetto dalla borsa (fallback) + manuale `/libri fatto` | ✅ scelto |
| 8 | UI | **Entrambi**: finestra lista + posizione in chat (pin minimappa = fase 4) | ✅ |
| 9 | Addon usati | **Nessun altro addon** | ✅ |
| 10 | Progressi | **Per personaggio** (SavedVariablesPerCharacter `LibreriaTrackerCharDB`); ID/override condivisi a livello account (`LibreriaTrackerDB`) | ✅ |

Ultime conferme utente (25-11-2026): Orda ma addon utile a entrambe le fazioni;
tutti e 40 i libri inclusi quelli incerti; progressi per personaggio; UI entrambi;
autore `.toc` = `betto_ucci`; comandi `/libri ...` approvati.

---

## 4. Schema dei dati (IMPLEMENTATO in Data.lua)

`LibreriaTracker_Books`: array di 40 tabelle con `key, name, zone, mapID, x, y,
x2, y2, itemID, questID, source, notes, faction, verified`.

SavedVariables:
- **`LibreriaTrackerCharDB`** (per personaggio): `delivered = { [key] = { done, date, method } }`
- **`LibreriaTrackerDB`** (account): `settings = { debug }`, `ids = { [key] = { item, quest } }`, `overrides = { [key] = { verified } }`

---

## 5. Struttura dei file (IMPLEMENTATA)

```
LibreriaTracker/
├── LibreriaTracker.toc     -- Interface 16001, SavedVariables, ordine caricamento
├── Data.lua                -- tabella dei 40 libri (dati modificabili)
├── MapIDs.lua              -- dump statico zona->UiMapID (0.1.33)
├── Lang.lua                -- tabelle lingue it/en + LT.t (0.1.34)
├── Core.lua                -- DB, eventi, rilevamento, API pubblica
├── UI.lua                  -- finestra con lista, filtri, tooltip
├── MapButton.lua           -- pulsante "Libri" accanto alla minimappa (0.1.35/36)
├── ZoneNotice.lua          -- notifica zona con libri mancanti (0.1.40)
├── Commands.lua            -- slash command /libri (IT) + /books (EN)
├── README.md               -- guida d'uso (IT)
└── README_EN.md            -- guida d'uso (EN)
```

---

## 6. Fasi e stato

### Fase 0: raccolta dati — ✅ FATTI
- Sezione 3 compilata, elenco 40 libri approvato.
- ID oggetto/quest: **non disponibili** da fonti pubbliche (Wowhead rende
  solo via JS). Strategia: `/libri set <n> item|quest <ID>` in gioco.

### Fase 1: scheletro e dati — ✅ SCRITTO (v0.1.0, non testato)
- `.toc`, `Data.lua`, `Core.lua` con SavedVariables; `/libri stato`.
- **Criterio di accettazione:** si carica senza errori Lua e `/libri stato`
  stampa `0 / 40`. → DA TESTARE IN GIOCO.

### Fase 2: rilevamento consegne — ✅ SCRITTA (base), da calibrare in gioco
- `QUEST_TURNED_IN`: abbinamento ID quest (se noto) o titolo quest ↔ nome libro.
- `BAG_UPDATE`: libro con itemID noto passa da presente → assente = consegnato
  (falso positivo se venduto/distrutto; si corregge con `/libri annulla`).
- Fallback manuale: `/libri fatto`, `/libri annulla`; metodo salvato
  (`auto`, `auto-borsa`, `manual`).
- **Criterio di accettazione:** consegna reale rilevata e persistente dopo
  `/reload` e logout. → DA TESTARE IN GIOCO (con `/libri debug` se non funziona).

### Fase 3: interfaccia — ✅ SCRITTA (v0.1.0, non testata)
- Finestra trascinabile, ESC/X per chiudere, filtri Tutti/Mancanti/Consegnati,
  tooltip con zona/coordinate/fonte/note/ID, riga cliccabile = segnare/annullare,
  libri con posizione incerta in ambra con " (?)".
- → DA TESTARE IN GIOCO.

### Fase 4: segnaposto — ⏳ DA FARE
- `/libri vai` già stampa zona+coordinate in chat.
- Da fare: **pin sulla minimappa** (verificare l'API pin del client 12.x su
  wow-ui-source/Warcraft Wiki prima di scrivere) e/o eventuale integrazione
  Questie (che ha build Forever). Nessuna dipendenza obbligatoria.

### Fase 5: rifinitura — ⏳ DA FARE
- [x] `/libri reset` con conferma (già in v0.1.0)
- [x] README (già in v0.1.0)
- [ ] Tabella di conversione zona → mapID per i pin (fase 4)
- [ ] Eventuale comando per esportare/verificare gli ID di tutti i libri

---

## 7. Comandi slash (IMPLEMENTATI)

| Comando | Azione |
|---|---|
| `/libri` | apre/chiude la finestra |
| `/libri stato` | riepilogo in chat |
| `/libri fatto <n\|nome>` | segna consegnato |
| `/libri annulla <n\|nome>` | rimuove il segno |
| `/libri ok <n>` | marca posizione come verificata |
| `/libri vai <n\|nome>` | zona + coordinate in chat |
| `/libri set <n> item\|quest <ID>` | salva ID nel DB account |
| `/libri reset` / `reset conferma` | cancella i progressi |
| `/libri debug` | log eventi in chat |
| `/libri scan` | ricalcola i consegnati dai flag quest (catch-up) |
| `/libri test` | test-harness: PASS/FAIL in chat (dati, DB, UI, API ScrollFrame, flag quest) |

---

## 8. Test e debug

- **Harness locale (fengari, Lua su JS): `node test/run_check.js` → 43 PASS / 0 FAIL /
  1 UNCONFIRMED (`Texture:SetDrawLayer`).** Fa: FASE 1 controllo sintassi dei 4 file;
  FASE 2 esecuzione con mock del client (`test/wow_mock.lua`) + suite (`test/check_suite.lua`)
  in 11 sezioni (dati, UI, login/quest, click, comandi /libri, happy-path mappa, report API).
  Il mock classifica le API in CONFIRMED / MISSING / UNCONFIRMED (chiamata a API non
  confermata = errore esplicito). **L'harness ha CASTATO il bug `(...)?` di Parse** che
  sarebbe partito in gioco: conferma l'utilità del test locale pre-shipping.
- **Prova su motori REALI (non solo fengari): `test/pat_test.lua`** eseguito con Lua 5.4.6
  e LuaJIT 2.1 (semantica 5.1, ~= WoW) → il pattern `(...)?` NON matcha; `gmatch("%S+")`
  sì. Questo ha confermato che era un bug dell'addon (Lua reale), non un limite di fengari.
- **In gioco:** v0.1.8 testata dall'utente (caricamento, finestra, lista, filtri, scroll ok;
  click riga crashava per `GetDate` rimossa → corretto in 0.1.9); v0.1.12 da testare ora.
- Ciclo: utente copia in `_forever_\Interface\AddOns\`, `/reload` (o riavvio
  se cambia il `.toc`), `/console scriptErrors 1`, usa i comandi, incolla gli
  errori completi.
- **`/libri test`** (esteso in 0.1.9): test-harness in un colpo solo — verifica
  dati, API Core, round-trip DB (mark/unmark), UI.Refresh, sonda le API
  ScrollFrame della build e **verifica la presenza + pcall di
  `C_QuestLog.IsQuestFlaggedCompleted`** sul questID del libro 1 (79092),
  stampando `[PASS]`/`[FAIL]`. Incollare le righe rosse per chiudere le
  questioni API in un giro.
- `/libri debug` stampa eventi (`QUEST_TURNED_IN` con ID+titolo, `BAG_UPDATE`)
  per capire cosa emette il client al momento della consegna.

---

## 9. Rischi e punti aperti

- Coordinate da guide: 6 libri con posizioni incerte/conflict (book_020, 024,
  033, 037, 039, 040) → da verificare in gioco (`/libri ok`).
- Vincoli di fazione/classe riportati dalle guide (2, 10, 39 solo Orda?;
  3 solo Alleanza?; 24 solo Mago) → da confermare; se un libro non è
  consegnabile al personaggio, l'utente lo esclude manualmente dalla lista.
- Rilevamento `QUEST_TURNED_IN`: titolo della quest non ancora noto →
  l'abbinamento per nome potrebbe fallire se il titolo è diverso (es.
  "Library Book"); il log debug darà il titolo esatto e basterà aggiustare
  la regola di matching in Core.lua.
- API pin minimappa: da verificare su wow-ui-source prima di implementare.
- 8 "libri di livello 60": eventuale consegna dal maestro dei Maghi.

---

## 10. Definizione di "finito" (v1.0)

- [ ] Tutti i libri con posizione **verificata in gioco** (`/libri ok`).
- [ ] ID oggetto/quest compilati per i libri possibili (`/libri set`).
- [ ] L'addon si carica senza errori sul client Forever (confermato dall'utente).
- [ ] Lista consegnati/mancanti corretta e persistente.
- [ ] Rilevamento automatico funziona (oppure manual-only dichiarato).
- [ ] Posizioni in finestra + pin minimappa (fase 4).
- [ ] README aggiornato con installazione e comandi.
