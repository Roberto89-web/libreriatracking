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
