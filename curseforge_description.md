# LibreriaTracker — User Guide

**Current version: 0.1.44** — addon for WoW Forever (12.x client) that tracks the
40 library books: where they are, whether they've been delivered, and sets a
waypoint pin on the map.

## What it does

- **List window**: number · icon · name · zone · coordinates · status `[OK]` / `[--]`
  (filters All / Remaining / Delivered, scroll, progress is **per character**)
- **LEFT CLICK** on a row → waypoint pin on the book's map + a toast at top center
  "Pin set correctly: … — press M to open the map" (~4 seconds; chat in this client
  does NOT show addon messages, so this toast is the confirmation)
- **RIGHT CLICK** on a row → mark / unmark manual delivery
- **"Books" button next to the MINIMAP** (book icon, always visible):
  - simple click → opens/closes the window
  - **drag it → the button rotates around the minimap** (stays 1 px off the
    edge), with **UNIFORM sensitivity**: 1 pixel of mouse = 1 pixel of arc at
    every position, fine-tunable with small movements; movement toward the
    center does not rotate it
  - on **release** the position is **saved** ("position saved" toast) and it
    survives `/reload` and client restart; default position: left
  - disable with `/books button off`; if another addon hides it, clicks stay
    **inert**
- **Draggable window**: hold **LEFT BUTTON** on the title bar and drag; clicks on
  rows and on the X button keep working
- **Zone notice** (default ON): in a zone with missing books, a compact window
  (draggable, X to close) shows **one row per missing book**: icon, name,
  coordinates. **LEFT CLICK a row** = map pin. Disable with `/books notice off`

---

## 1. Commands

There are **two commands with the same functions**: `/libri` replies in **ITALIAN**,
`/books` replies in **ENGLISH** (same engine behind). The language is sticky:
**the last command you use** decides the language of subsequent messages.

| Action | `/libri` (IT) | `/books` (EN) | What it does |
|---|---|---|---|
| Window | `/libri` | `/books` | opens/closes the window |
| Minimap button | `/libri pulsante on` | `/books button on` | enables the "Books" button next to the minimap (default ON) |
| Minimap button | `/libri pulsante off` | `/books button off` | removes it (clicks there stay inert) |
| Zone notice | `/libri notifiche on` | `/books notice on` | enables the zone notice (default ON) |
| Zone notice | `/libri notifiche off` | `/books notice off` | disables it (the window no longer appears) |
| Summary | `/libri stato` | `/books status` | how many books delivered + the next ones |
| Mark delivered | `/libri fatto 3` | `/books done 3` | marks the book (by number or name) |
| Remove mark | `/libri annulla 3` | `/books undo 3` | removes the mark |
| Mark position verified | `/libri ok 3` | `/books ok 3` | marks "I verified this position in-game" |
| Zone & coordinates | `/libri vai 3` | `/books go 3` | prints zone + coordinates in chat |
| Shortcut | `/libri 3` | `/books 3` | same as `go` |
| Save IDs in game | `/libri set 3 item 12345` | `/books set 3 item 12345` | saves the item or quest ID of the book |
| Learn mapID (in zone) | `/libri zona` | `/books zona` | learns the mapID for all books of the current zone |
| Learn mapID (single) | `/libri zona 3` | `/books zona 3` | learns the mapID of a single book (no need to be in the zone) |
| Wipe progress | `/libri reset` then `reset conferma` | `/books reset` then `reset yes` | wipes progress (asks for confirmation) |
| Debug log | `/libri debug` | `/books debug` | toggles the event debug log in chat |
| Recalculate deliveries | `/libri scan` | `/books scan` | re-reads quest flags and fixes delivered marks |
| Quick test | `/libri test` | `/books test` | self-test with [PASS]/[FAIL] in chat |
| **Full diagnostics** | **`/libri diag`** | **`/books diag`** | full report delivered as a **copyable error** |

> `/books` also accepts the Italian sub-commands (`/books fatto 3` works), and
> `/libri` also accepts the English ones (`/libri done 3` works). Only the reply
> language and the "correct" command in confirmations change.

---

## 2. Before using the addon

1. The files must live in `_forever_\Interface\AddOns\LibreriaTracker\` (already done).
2. If the **version** changes (e.g. 0.1.43 → 0.1.44): a **full client restart**
   (close and reopen WoW) is required, not just `/reload`, because the version in
   the .toc file changed.
3. On load, the banner must show:
   **"LibreriaTracker 0.1.44 loaded — OK"**
   If you don't see it, or you see an error: that's the first thing to report (see §4).

---

## 3. Normal flow

1. Open the window with `/libri` (or click the "Books" minimap button).
2. **LEFT CLICK** a book → toast at top center "Pin set correctly: … — press M
   to open the map" (~4 seconds) → press **M** → the pin should land in the
   right spot.
3. You have the book / delivered it? **RIGHT CLICK** the row (or `/libri fatto <n>`).
4. Made a mistake? Right click again (or `/libri annulla <n>`).
5. When a book's position is confirmed correct in game: `/libri ok <n>`
   (just marks it "verified", doesn't change progress).

---

## 4. Something goes wrong: what to send

### A) Error / crash (WoW red error dialog)
1. Copy **all the text** of the dialog (from the first line up to "File:"), without cutting.
2. Send it **complete** (including the "File: …" part if present).

### B) Weird behavior but no error dialog
Run **`/libri diag`** (or `/books diag`) in game and **copy the error that appears**:
- it's a message like `LibreriaTracker DIAG 0.1.44: P … | F …` with dozens of entries;
- **send the whole error**, not just the `F …` lines (the `P …` lines tell what
  works in your client);
- lines that always matter:
  - `MapIDs: book zones resolved (40/40)`
  - `UI: window STUCK in drag?`
  - `Map: current zone chain = [ … ]`
  - `Icons: 2 different books -> distinct icons (not just fallback)`

### C) Delivery not detected
1. `/libri debug` (enable), then retry the delivery.
2. `/libri scan` (recalculates from quest flags).
3. Still no? Send the chat lines that appeared after `debug` (with the quest title, if any).

### D) Dead clicks on the window
1. Try the immediate unlock: `/libri` (close) and `/libri` (open) again.
2. If it persists: `/libri diag` → the `UI: window STUCK in drag?` line says
   `dragging=true/false` — send it.

> **Golden rule for every bug report:** version (the load banner) + what you were
> doing (command or click, and on which book) + the **full text** of the error or
> diag. Without these three pieces it won't be resolved in one round-trip.

---

## 5. If the coordinates / the zone are wrong

**You're in game and the pin (or the zone) doesn't land right:**

1. Tell me **which book** (number and name, e.g. `3 — Archmage Antonidas: The Unabridged Autobiography`).
2. Tell me **where the pin lands** when you press M (e.g. "it's to the West, in the river, not in the city").
3. Tell me **where the book really was** when you found/delivered it, and which zone/
   district you were in (e.g. "I was at Ratchet, in the port").
4. If you can, a **map screenshot** with the pin helps a lot (optional).

With those 3-4 data points I fix `Data.lua` (zone and/or coordinates) and the next
version will drop the pin in the right spot.

In the meantime, in game you can work around it:
- **`/libri zona <n>`** while standing in the correct zone → learns the right mapID
  (overrides the static table) → then left click works.
- **`/libri ok <n>`** when you confirm the position is correct (marks it
  "verified" for you and for other characters).

**Books already known to be estimated** (Method.gg audit):
- `book_029` — Ashenvale (probably inside Sunken Temple)
- `book_039` — Silverpine Forest
- `book_033` / `book_034` — Burning Steppes

If one of these 4 is wrong, it's the **most likely** case of coordinates to report:
provide the data from points 1-3.

---

## 6. Useful notes

- **Progress = per character.** An Horde character has its own list, an Alliance
  character its own.
- **Learned mapIDs = per account.** If you learn a mapID in a zone, it's valid for
  all characters (but it matters less now: there's the static table `MapIDs.lua`).
- **`/libri reset`** doesn't delete positions (Data.lua), it only wipes your
  delivered progress.
- **Names/zones/coordinates are always in English** (WoW canonical), even when the
  commands reply in Italian: it's a project rule, not a bug.
- The **notes** under some window rows (e.g. "Probably Alliance only…") stay in
  Italian: they're working notes, not translated.

---

## 7. Full history (0.1.1 → 0.1.44)

Everything that changed from the first version to today.

| Ver. | What changed (user-relevant) |
|---|---|
| 0.1.44 | **Rotation: UNIFORM sensitivity** — the 0.1.43 drag rotated "faster" near top/bottom and couldn't be calibrated; now 1 pixel of mouse = 1 pixel of arc at every position (same sensitivity everywhere) and radial movement does not rotate: position can be fine-tuned with small movements |
| 0.1.43 | **"Books" button: rotate around the minimap** — the button can be dragged in a circle around the minimap (stays 1 px off the edge); on release the position is saved ("position saved" toast) and survives `/reload` and restart; a simple click still opens/closes the window; default left |
| 0.1.42 | **Notice: VISIBLE X button** — in 0.1.41 the close X on the zone notice was not visible; now it is an explicit "X" at the top right, same style as the main window X |
| 0.1.41 | **VISIBLE pin confirmation**: clicking a book shows a top-center toast "Pin set correctly: … (press M)" for ~4s (chat does not show addon messages in this client); **zone notice**: book names on a single line (truncated if long) and the help line below the rows (it overlapped them before) |
| 0.1.40 | **Zone notice**: in a zone with missing books a compact window appears with one row per book (icon, name, coordinates; left click = map pin); draggable, X to close, `/books notice on\|off` (default ON) |
| 0.1.39 | Drag fix: the window moves in the **same direction** as the mouse (in 0.1.38 the Y axis was inverted) |
| 0.1.38 | **Draggable window**: hold LEFT BUTTON on the title bar and drag; the window follows the mouse (row/X clicks keep working) |
| 0.1.37 | Books button: better minimap-frame discovery (several possible names) + the `diag` now includes PASS-line details (mode/anchor/frame names) |
| 0.1.36 | **"Books" button next to the MINIMAP** (book icon, always visible); click = open/close; clicks on a hidden button are inert; `/books button on\|off` |
| 0.1.35 | **"Books" map button**: appears next to the map and opens/closes the window (fallback when the minimap is not available) |
| 0.1.34 | **I18N**: `/libri` (ITALIAN) + `/books` (ENGLISH) with the same functions, sticky language (the last command used decides), English-only banner |
| 0.1.33 | Static zone→mapID table (taken from a client dump): left click drops the pin **from any position**, no need to be in the zone; 40/40 zones covered |
| 0.1.32 | "Dead clicks": anti-stuck-drag watchdog (auto-stop after 4s), delivery probe (every click on a row immediately writes the button type in the label) and a new `diag` line "UI: window STUCK in drag?" with instant unlock |
| 0.1.31 | **Zones in canonical English** (matching the client): the name comparison for in-zone pinning now works |
| 0.1.30 | Found the right field for the zone name: the client does not expose "mapName" (mapped via the `diag`) |
| 0.1.29 | **Map chains** (parentMapID): in-zone pinning also works in sub-zones (the "in front of the book at Ratchet" case) |
| 0.1.28 | **LEFT CLICK fixed**: the real value of the left button in this client is "LeftButton"; substring matching robust to Left/LeftButton/… (before, left click fell into the "any other" branch) |
| 0.1.27 | **In-zone pinning on par with WaypointsNative**: no more "zone not registered" limit |
| 0.1.26 | **RIGHT CLICK "delivery-proof"**: the delivery toggle works with any non-left button + double-toggle guard (confirmed in game: "the right button works") |
| 0.1.24-0.1.25 | **Native waypoint**: the map pin is back (UiMapPoint / C_Map.SetUserWaypoint API set, the same as WaypointsNative) — left click = waypoint + "press M to open the map" |
| 0.1.20-0.1.23 | Transitional versions: exploration of the map/waypoint APIs in this client (no user-relevant change; the pin returns in 0.1.24) |
| 0.1.19 | Timestamps via `time()` (TimeUtil / C_DateAndTime / GetDate absent in 12.x): progress dates correct |
| 0.1.18 | **Chat = dead channel** in this client: command feedback is now **also shown in the window** (label under the title); `/libri diag` = full report delivered as a **copyable error** from the red dialog; real-icons check |
| 0.1.16-0.1.17 | Load robustness (all API calls guarded, dual command signature); **VISIBLE load banner** at top center (seen in game) and self-test summary in the window |
| 0.1.15 | Fix for the "stuck" window (a hung drag that swallowed all clicks): release always handled + `/libri` as an unlock path; self-test with progressive output |
| 0.1.14 | `Object:Delete()` does not exist in 12.x: call guarded (cleanup to GC) — crash removed |
| 0.1.13 | The client rejects the `OnMouseLeave` script: guarded and covered by `OnMouseUp` — load crash removed |
| 0.1.12 | **Slash command fix**: the tokenization that sent every sub-command (`/libri fatto 3`, `/libri zona`, …) into the toggle — now `/libri fatto 3` works |
| 0.1.11 | `SetCursor` absent in 12.x: call guarded |
| 0.1.10 | **Column window** (number, icon, name, zone, coordinates, status); left click = map with pin (or text if the map doesn't respond); right click = manual delivery toggle; `/libri zona` (bulk + single mapID learning) |
| 0.1.8-0.1.9 | In-game tests OK (loading, window, list, filters, scroll); **auto-detection of deliveries** at login (quest flags); timestamps fixed |
| 0.1.6-0.1.7 | **Working list scroll** (SetScrollData / VerticalScroll) |
| 0.1.5 | **Clickable rows** (Button font string) |
| 0.1.4 | Correct text colors (Frame:SetTextColor) |
| 0.1.3 | Close with **Esc** (OnEscape) |
| 0.1.2 | Correct scroll area (SetClampRect) |
| 0.1.1 | **First version**: window with the list of the 40 library books (zone, coordinates) and delivery tracking |

If the load banner shows a version different from 0.1.44, the addon in game is an
older build: **full client restart** to load the current one (for 0.1.43 → 0.1.44
the TOC version changes, `/reload` is not enough).

#ITALIANO

# LibreriaTracker — Guida all'uso

**Versione attuale: 0.1.44** — addon per WoW Forever (client 12.x) che traccia i
40 libri della libreria: dove si trovano, se sono già consegnati, e imposta il
segnaposto (waypoint) sulla mappa.

## Cosa fa

- **Finestra di lista**: numero · icona · nome · zona · coordinate · stato `[OK]` / `[--]`
  (filtri Tutti / Mancanti / Consegnati, scroll, progressi **per personaggio**)
- **Click SINISTRO** su una riga → pin (waypoint) sulla mappa del libro + avviso
  in alto al centro "Pin posizionato correttamente: … — apri la mappa (M)"
  (~4 secondi; in questo client la chat NON mostra i messaggi dell'addon,
  quindi l'avviso è la conferma)
- **Click DESTRO** su una riga → segna / annulla la consegna manuale
- **Pulsante "Libri" accanto alla minimappa** (icona-libro, sempre visibile):
  - click semplice → apre/chiude la finestra
  - **trascina → il bottone ruota attorno alla minimappa** (resta a 1 px dal
    bordo), con **sensibilità uniforme**: 1 pixel di mouse = 1 pixel di arco in
    ogni punto, calibrabile con movimenti piccoli; il movimento verso il centro
    non lo ruota
  - al **rilascio** la posizione è **salvata** (avviso "posizione salvata") e
    resiste a `/reload` e riavvio del client; default a sinistra
  - si disattiva con `/libri pulsante off`; se un altro addon lo nasconde, il
    click resta **inerte**
- **Finestra trascinabile**: tieni premuto il **sinistro** sulla barra del
  titolo e trascina; i click su righe e X restano intatti
- **Notifica zona** (default ON): in una zona con libri mancanti compare una
  finestra compatta (trascinabile, X per chiudere) con **una riga per libro
  mancante**: icona, nome, coordinate. **Click sinistro su una riga** = pin
  sulla mappa. Si disattiva con `/libri notifiche off`

---

## 1. Comandi

Ci sono **due comandi con le stesse funzioni**: `/libri` risponde in **ITALIANO**,
`/books` risponde in **INGLESE** (stessa logica dietro). La lingua è "sticky":
**l'ultimo comando usato** decide la lingua dei messaggi successivi.

| Azione | `/libri` (IT) | `/books` (EN) | Cosa fa |
|---|---|---|---|
| Finestra | `/libri` | `/books` | apre/chiude la finestra |
| Pulsante minimappa | `/libri pulsante on` | `/books button on` | abilita il pulsante "Libri" accanto alla minimappa (default ON) |
| Pulsante minimappa | `/libri pulsante off` | `/books button off` | lo rimuove (i click in quella zona restano inerti) |
| Notifica zona | `/libri notifiche on` | `/books notice on` | attiva la notifica zona (default ON) |
| Notifica zona | `/libri notifiche off` | `/books notice off` | la disattiva (la finestra non compare più) |
| Riepilogo | `/libri stato` | `/books status` | quanti libri sono consegnati + i prossimi |
| Segna consegnato | `/libri fatto 3` | `/books done 3` | segna il libro (per numero o nome) |
| Togli il segno | `/libri annulla 3` | `/books undo 3` | rimuove il segno |
| Marca posizione verificata | `/libri ok 3` | `/books ok 3` | dice "questa posizione l'ho verificata in gioco" |
| Zona e coordinate | `/libri vai 3` | `/books go 3` | stampa zona + coordinate in chat |
| Scorciatoia | `/libri 3` | `/books 3` | come `vai` |
| Salva ID in gioco | `/libri set 3 item 12345` | `/books set 3 item 12345` | salva l'ID oggetto o quest del libro |
| Impara il mapID (in zona) | `/libri zona` | `/books zona` | impara il mapID per tutti i libri della zona attuale |
| Impara il mapID (singolo) | `/libri zona 3` | `/books zona 3` | impara il mapID di un solo libro (senza stare in zona) |
| Azzera progressi | `/libri reset` poi `reset conferma` | `/books reset` poi `reset yes` | cancella i progressi (chiede conferma) |
| Log debug | `/libri debug` | `/books debug` | attiva/disattiva il log degli eventi in chat |
| Ricalcolo consegne | `/libri scan` | `/books scan` | rilegge i flag quest e corregge i consegnati |
| Test rapido | `/libri test` | `/books test` | self-test con [PASS]/[FAIL] in chat |
| **Diagnosi completa** | **`/libri diag`** | **`/books diag`** | report completo come **errore copiabile** |

> `/books` accetta anche i sotto-comandi italiani (`/books fatto 3` funziona),
> `/libri` anche quelli inglesi (`/libri done 3` funziona). Contano solo la lingua
> dei messaggi di risposta e il comando "corretto" per la conferma.

---

## 2. Prima di usare l'addon

1. I file vanno in `_forever_\Interface\AddOns\LibreriaTracker\` (già fatto).
2. Se cambia la **versione** (es. 0.1.43 → 0.1.44): serve un
   **riavvio completo del client** (chiudi WoW e rilancialo), non basta `/reload`,
   perché la versione nel file .toc è cambiata.
3. Al caricamento deve comparire il banner:
   **"LibreriaTracker 0.1.44 loaded — OK"**
   Se non lo vedi, o vedi un errore: è il primo dato da riportare (vedi §4).

---

## 3. Flusso normale

1. Apri la finestra con `/libri` (o click sul pulsante "Libri" della minimappa).
2. **Click sinistro** su un libro → avviso in alto al centro "Pin posizionato
   correttamente: … — apri la mappa (M)" (~4 secondi) → premi **M** →
   il pin deve cadere nel punto giusto.
3. Hai il libro in mano / l'hai consegnato? Click **destro** sulla riga (o `/libri fatto <n>`).
4. Se hai sbagliato: click destro di nuovo (o `/libri annulla <n>`).
5. Quando la posizione di un libro è confermata giusta in gioco: `/libri ok <n>`
   (serve solo a marcare "verificata", non cambia il progresso).

---

## 4. Se qualcosa va storto: cosa mandare

### A) Errore / crash (dialogo rosso di WoW)
1. Copia **tutto il testo** del dialogo (dalla prima riga fino a "File:"), senza tagliare.
2. Mandalo **completo** (anche la parte "File: …" se c'è).

### B) Comportamento strano ma senza dialogo d'errore
Esegui in gioco **`/libri diag`** (o `/books diag`) e **copia l'errore che appare**:
- è un messaggio tipo `LibreriaTracker DIAG 0.1.44: P … | F …` con decine di voci;
- **manda tutto l'errore**, non solo le righe `F …` (le `P …` servono a capire
  cosa funziona in quel client);
- le righe che interessano sempre:
  - `MapIDs: zone libri risolte (40/40)`
  - `UI: finestra INCEPPATA in drag?`
  - `Mappa: catena zone attuali = [ … ]`
  - `Icone: 2 libri diversi -> icone distinte (non solo fallback)`

### C) Consegna non rilevata
1. `/libri debug` (attiva), poi riprova la consegna.
2. `/libri scan` (ricalcola dai flag quest).
3. Se ancora no: manda le righe di chat che sono apparse dopo il `debug` (con il titolo
   della quest, se c'è).

### D) Click morti sulla finestra
1. Prova subito lo sblocco: `/libri` (chiudi) e `/libri` (apri) di nuovo.
2. Se persiste: `/libri diag` → la riga `UI: finestra INCEPPATA in drag?` dice
   `dragging=true/false` — mandala.

> **Regola d'oro per ogni bug-report:** versione (il banner all'avvio) + cosa stavi
> facendo (comando o click, e su quale libro) + **testo completo** dell'errore o del
> diag. Senza questi tre elementi non si risolve in un giro.

---

## 5. Se le coordinate / la zona sono sbagliate

**Sei in gioco e il pin (o la zona) non torna giusto:**

1. Dimmi **quale libro** (numero e nome, es. `3 — Archmage Antonidas: The Unabridged Autobiography`).
2. Dimmi **dove cade il pin** quando premi M (es. "è a Ovest, nel fiume, non nella città").
3. Dimmi **dov'era realmente il libro** quando l'hai trovato/consegnato, e in quale
   zona/distretto eri (es. "ero a Ratchet, nel porto").
4. Se puoi, il **screenshot della mappa** con il pin aiuta molto (opzionale).

Con quei 3-4 dati correggo `Data.lua` (zona e/o coordinate) e nella versione
successiva il pin sarà al punto giusto.

Nel frattempo, in gioco puoi aggirare il problema:
- **`/libri zona <n>`** mentre stai dentro la zona giusta → impara il mapID corretto
  (vince sulla tabella statica) → poi click sinistro funziona.
- **`/libri ok <n>`** quando confermi che la posizione è quella giusta (la marca
  "verificata" per te e per gli altri personaggi).

**Libri già noti a stima da verificare** (audit Method.gg):
- `book_029` — zona Ashenvale (probabilmente dentro Sunken Temple)
- `book_039` — zona Silverpine Forest
- `book_033` / `book_034` — zona Burning Steppes

Se uno di questi 4 non torna, è il caso **più probabile** di coordinate da segnalare:
apporta i dati di cui ai punti 1-3.

---

## 6. Note utili

- **Progressi = per personaggio.** Un personaggio Orda ha la sua lista, un
  personaggio Alleanza la sua.
- **mapID imparati = per account.** Se in una zona impari il mapID, vale per
  tutti i personaggi (ma ora conta poco: c'è la tabella statica `MapIDs.lua`).
- **`/libri reset`** non cancella le posizioni (Data.lua), cancella solo i tuoi
  progressi consegnati.
- **Nomi/zone/coordinate sono sempre in inglese** (canonici WoW), anche quando i
  comandi rispondono in italiano: non è un bug, è una regola del progetto.
- Le **note** sotto alcune righe della finestra (es. "Probabilmente solo Alleanza…")
  restano in italiano: sono note di lavoro, non tradotte.

---

## 7. Cronologia completa (0.1.1 → 0.1.44)

Tutto quello che è cambiato dalla prima versione ad oggi.

| Ver. | Cosa è cambiato (rilevante per l'utente) |
|---|---|
| 0.1.44 | **Rotazione: sensibilità UNIFORME** — il drag della 0.1.43 ruotava più "veloce" vicino all'alto/basso e non si poteva calibrare; ora 1 pixel di mouse = 1 pixel di arco in ogni punto (stessa sensibilità ovunque) e il movimento radiale non ruota: la posizione si calibra con movimenti piccoli |
| 0.1.43 | **Pulsante "Libri": rotazione attorno alla minimappa** — il bottone si trascina in cerchio attorno alla minimappa (resta a 1 px dal bordo); al rilascio la posizione è salvata (avviso "posizione salvata") e resiste a `/reload` e riavvio; il click semplice continua ad aprire/chiudere la finestra; default a sinistra |
| 0.1.42 | **Notifica: pulsante X VISIBILE** — nella 0.1.41 la X per chiudere la notifica zona non si vedeva; ora è un "X" esplicito in alto a destra, nello stile della X della finestra principale |
| 0.1.41 | **Conferma pin VISIBILE**: al click su un libro compare in alto al centro "Pin posizionato correttamente: … (apri la mappa M)" per ~4s (in questo client la chat non mostra i messaggi dell'addon); **notifica zona**: nomi su una riga sola (troncati se lunghi) e riga di aiuto sotto le righe (prima era sovrapposta) |
| 0.1.40 | **Notifica zona**: in una zona con libri mancanti compare una finestra compatta con una riga per libro (icona, nome, coordinate; click sinistro = pin sulla mappa); trascinabile, X per chiudere, `/libri notifiche on\|off` (default ON) |
| 0.1.39 | Correzione trascinamento: la finestra si muove nella **stessa direzione** del mouse (nella 0.1.38 l'asse Y era invertito) |
| 0.1.38 | **Finestra trascinabile**: tieni premuto il sinistro sulla barra del titolo e trascina; la finestra segue il mouse (i click su righe/X restano intatti) |
| 0.1.37 | Pulsante "Libri": ricerca migliorata del frame minimappa (diversi nomi possibili) + il `diag` riporta anche il dettaglio delle righe PASS (mode/anchor/nomi frame) |
| 0.1.36 | **Pulsante "Libri" accanto alla minimappa** (icona-libro, sempre visibile); click = apre/chiude; click su pulsante nascosto = inerte; `/libri pulsante on\|off` |
| 0.1.35 | **Pulsante mappa "Libri"**: compare vicino alla mappa e apre/chiude la finestra (fallback quando la minimappa non è disponibile) |
| 0.1.34 | **I18N**: `/libri` (ITALIANO) + `/books` (INGLESE) con le stesse funzioni, lingua sticky (l'ultimo comando usato decide), banner solo inglese |
| 0.1.33 | Tabella statica zona→mapID (presa dal dump del client): il click sinistro mette il pin **da qualsiasi posizione**, senza stare in zona; copertura 40/40 zone |
| 0.1.32 | "Click morti": watchdog anti-drag-inceppato (auto-stop dopo 4s), sonda di consegna (ogni click su una riga scrive subito il tipo di tasto nella label) e nuova riga `diag` "UI: finestra INCEPPATA in drag?" con sblocco immediato |
| 0.1.31 | **Zone in inglese canonico** (allineate al client): il confronto nomi per il pin in zona ora funziona |
| 0.1.30 | Scoperto il campo giusto per il nome zona: il client non espone "mapName" (mappato con il `diag`) |
| 0.1.29 | **Catena delle mappe** (parentMapID): il pin in zona funziona anche nelle sotto-zone (il caso "davanti al libro a Ratchet") |
| 0.1.28 | **Click sinistro corretto**: il valore reale del sinistro in questo client è "LeftButton"; matching per sottostringa robusto a Left/LeftButton/… (prima il sinistro cadeva nel ramo "qualsiasi altro") |
| 0.1.27 | **Pin in-zona a pari livello di WaypointsNative**: nessun più limite "zona non registrata" |
| 0.1.26 | **Click destro "a prova di consegna"**: il toggle consegna funziona con qualunque tasto non-sinistro + guard anti-doppio-toggle (confermato in gioco: "il tasto destro funziona") |
| 0.1.24-0.1.25 | **Waypoint nativo**: il pin sulla mappa torna in vita (set di API UiMapPoint / C_Map.SetUserWaypoint, lo stesso di WaypointsNative) — click sinistro = waypoint + "apri la mappa (M)" |
| 0.1.20-0.1.23 | Versioni transitorie: esplorazione delle API mappa/waypoint in questo client (nessun cambiamento rilevante per l'utente; il pin torna con la 0.1.24) |
| 0.1.19 | Timestamp via `time()` (TimeUtil / C_DateAndTime / GetDate assenti in 12.x): data/ora dei progressi corretta |
| 0.1.18 | **Chat = canale morto** in questo client: i feedback dei comandi ora sono **anche nella finestra** (label sotto il titolo); `/libri diag` = report completo consegnato come **errore copiabile** dal dialogo rosso; check icone reali |
| 0.1.16-0.1.17 | Robustezza di carico (tutte le chiamate API protette, doppia firma dei comandi); **banner di carico visibile** in alto al centro (visto in gioco) e riepilogo self-test nella finestra |
| 0.1.15 | Fix finestra "bloccata" (drag inceppato che inghiottiva tutti i click): rilascio sempre gestito + `/libri` come via di sblocco; self-test con output progressivo |
| 0.1.14 | `Object:Delete()` non esiste in 12.x: chiamata guardata (cleanup a GC) — crash eliminato |
| 0.1.13 | Il client rifiuta lo script `OnMouseLeave`: protetto e coperto da `OnMouseUp` — crash al lancio eliminato |
| 0.1.12 | **Fix comandi slash**: la tokenizzazione che mandava tutti i sotto-comandi (`/libri fatto 3`, `/libri zona`, …) nel toggle — ora `/libri fatto 3` funziona |
| 0.1.11 | `SetCursor` assente in 12.x: chiamata guardata |
| 0.1.10 | **Finestra a colonne** (numero, icona, nome, zona, coordinate, stato); click sinistro = mappa con pin (o testo se la mappa non risponde); click destro = toggle consegna manuale; `/libri zona` (bulk + apprendimento mapID singolo) |
| 0.1.8-0.1.9 | Test in gioco OK (caricamento, finestra, lista, filtri, scroll); **auto-rilevamento delle consegne** al login (flag quest); timestamp corretto |
| 0.1.6-0.1.7 | **Scroll della lista** funzionante (SetScrollData / VerticalScroll) |
| 0.1.5 | Righe **cliccabili** (font string del Button) |
| 0.1.4 | Colori del testo corretti (Frame:SetTextColor) |
| 0.1.3 | Chiusura con **Esc** (OnEscape) |
| 0.1.2 | Area di scroll corretta (SetClampRect) |
| 0.1.1 | **Prima versione**: finestra con la lista dei 40 libri della libreria (zona, coordinate) e tracking delle consegne |

Se il banner all'avvio dice una versione diversa da 0.1.44, l'addon in gioco è
una build precedente: **riavvio completo del client** per caricare quella attuale
(per la 0.1.43 → 0.1.44 la versione del TOC cambia, `/reload` non basta).
