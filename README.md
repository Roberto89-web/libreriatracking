# LibreriaTracker

**Addon for [WoW Forever](https://www.curseforge.com/wow/addons/libreriatracking) (12.x client)**
that tracks all **40 library books** of the Library quest chain: where they are,
whether you have delivered them, and drops a native **waypoint pin** on the
world map for each one.

> Full user guide (English): [`LibreriaTracker/README_EN.md`](LibreriaTracker/README_EN.md)
> · Guida completa in italiano: [`LibreriaTracker/README.md`](LibreriaTracker/README.md)
> · Complete changelog 0.1.1 → 0.1.44: §7 of both guides.

## Features

- **List window** — number · icon · name · zone · coordinates · status, with
  filters and **per-character progress** (auto-detected from quest flags at login).
- **Left-click a book** → native map waypoint + visible confirmation toast;
  **right-click** → mark/unmark delivery.
- **"Books" minimap button** — always visible, click to toggle the window,
  **drag to rotate it around the minimap** with uniform sensitivity, position
  saved between sessions.
- **Zone notice** — in a zone with missing books, a compact window lists them
  with coordinates; click a row to pin it on the map.
- **Bilingual commands** — `/libri` (Italian) and `/books` (English), same
  engine, sticky language.
- **Self-diagnostics** — `/libri test` and `/libri diag` (delivered as a
  copyable error) for supported-API checks on any 12.x client.

## Requirements

- **WoW Forever** client, 12.x series (Interface 16001).
- No dependencies, no libraries (Ace3-free), no media assets.

## Install

1. Download a release zip (or this repo) and copy the `LibreriaTracker` folder
   to `WoW Forever\Interface\AddOns\LibreriaTracker\`.
2. Restart the client. On load you should see the banner
   `LibreriaTracker 0.1.44 loaded — OK`.
3. Type `/libri` (or `/books`) and click a book.

> Version bumps change the `.toc` version: a **full client restart** is required,
> not just `/reload`.

## Repository layout

| Path | What it is |
|---|---|
| `LibreriaTracker/` | The addon (11 files: TOC, Lua, both READMEs) |
| `test/` | Local test suite (fengari Lua-in-Node mock of the WoW API): `node test/run_check.js` |
| `MapDumper/` | Third-party tool used to dump zone → mapID tables. **© Nullgate Studios, CC BY 4.0** — see its own `LICENSE.md` |
| `piano_*.md` | Development log / project plan (Italian) |

## Data & attribution

- Book item/quest IDs were cross-checked against public Wowhead Forever and
  WCLBox data (see `LibreriaTracker/Data.lua` header); positions flagged
  `verified = false` are still unconfirmed in-game.
- `MapDumper/` is © Nullgate Studios (CC BY 4.0) and is included with its
  license file; credit is mandatory for its redistribution.
- World of Warcraft is © Blizzard Entertainment. This addon is a
  fan-made project, not affiliated with or endorsed by Blizzard or Nullgate
  Studios.

## License

MIT — see [`LICENSE`](LICENSE). `MapDumper/` is under its own CC BY 4.0 license.
