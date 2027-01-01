[🇪🇸 Español](README.md) | 🇬🇧 English

# TR Portfolio — Local & Private Trade Republic Portfolio Analytics

A **100% local and private** Open Source project (no backend, no cloud, no third-party servers) to manage, visualize and analyze family investment portfolios from CSV files exported from **Trade Republic**.

This repository includes two editions:
1. **Native macOS App v1.6.5 (`macos/`):** built with **Swift, SwiftUI and Swift Charts** (macOS 14+), with zero Python dependencies and no external servers.
2. **Local Web Dashboard (`index.html`):** pure HTML, CSS and JavaScript with Chart.js that runs directly via `file://`.

All your data stays strictly on your own computer. No trade, balance or CSV file is ever sent to any server.

---

## Native macOS App — v1.6.5 (`macos/`)

Available in **v1.6.5** with a **modernized Sidebar** (brand header, emerald accent selection pill, and quick footer for `⌘K` / `⌘,`), **GPU/Metal-optimized smooth scrolling (60–120 FPS)** and `O(1)` memoized portfolio metrics, a **hardened native one-click auto-updater** (no Sparkle, strict origin and bundle-ID verification), **safe profile management and deletion** (with orphaned cache cleanup and clean Demo exit), an **interactive 60+ transaction Demo Portfolio (2024–2026)** to test the entire app instantly without any CSV, **per-asset investment notes**, a **Spotlight-style Command Palette (`⌘K`)**, **true behind-window macOS glass/vibrancy**, an **all-in-one 2-column Trefolio-style Dashboard**, a **redesigned 60-year Simulator with 2.5% inflation adjustment**, full **bilingual support (Spanish / English)**, native `AppIcon.icns`, local notifications and `MenuBarExtra` widget, ready to build and bundle as a `.app` without needing full Xcode (Apple Command Line Tools are enough: `xcode-select --install`).

### Features in macOS App v1.6.5
- **Built-In Realistic Demo Portfolio (`File → Load Sample Portfolio`):** explore every view immediately (even offline) with **64 realistic transactions spanning 2024–2026** (8 assets across EUR/USD/gold/crypto, monthly DCA, 7 FIFO sales, quarterly dividends, cash interest, Saveback, wealth goal and 100% rebalancing targets). Runs isolated in memory without touching your real portfolio, with a one-click **"Exit Demo Mode"** banner.
- **Global Command Palette (`⌘K`):** translucent Spotlight / Raycast-style overlay with full keyboard navigation (`↑`/`↓`, `Enter`, `Esc`) to jump straight into any holding's detail view, switch screens, or trigger quick actions (*Refresh Prices*, *Import CSV*, *Privacy Mode*, *Switch Language*, or *Demo Mode*).
- **Per-Asset Notes / Investment Journal:** write your investment thesis, price targets or reminders inside each asset's detail sheet with automatic local saving (included in `.json` backups) and a subtle note indicator badge in `Positions`.
- **New All-in-One Overview Dashboard (Trefolio-style):**
  - **Optional Top Market Ticker:** shows `EUR/USD`, `BTC`, `Gold`, `S&P 500` and `Oil` with live price and daily `%` change in green/red (toggleable in **Settings `⌘,`**).
  - **Adaptive 2-Column Asymmetric Layout (≥ `980 pt`):** main chart (`Total Value | Return`, `1D`–`All` ranges, benchmark overlay and last sync timestamp) + **integrated mini-positions table** with quick search, compact sorting (*Weight*, *Daily move*, *Return*) and direct click-through to the asset detail modal.
  - **Right Sidebar Column:** **My Goal** wealth target card with emerald progress bar and quick edit (Privacy Mode aware), **compact `2×3` KPI grid** (*Cost Basis*, *Gain/Loss*, *XIRR*, *TWR*, *Max Drawdown* and *Dividends YTD*), and a **native `SectorMark` Allocation Donut chart** with **`Type | Currency`** capsule tabs and quick link to the Heatmap.
- **Full Bilingual UI (Spanish / English):** instant live language switching in **Settings (`⌘,`)** between **Automatic (System)**, **Español** and **English** across the entire interface, charts, PDF/CSV tax exports, local notifications and menu bar widget—without restarting the app.
- **100% Native & Python-Free:** SwiftUI + Swift Charts + atomic local JSON storage (`~/Library/Application Support/TRPortfolio/portfolio-store.json`) with **optional iCloud Drive / custom folder sync** in **Settings (`⌘,`)** via security-scoped bookmarks.
- **Menu Bar Widget (`MenuBarExtra`):** compact translucent popover in the macOS menu bar displaying Total Portfolio Value (respecting Privacy Mode), daily (`1D`) change, top 3 holdings with daily performance, and quick actions to open the app or refresh prices (can be toggled on/off in Settings).
- **Isolated Profiles & Pre-Import CSV Review:** create independent family profiles and drag & drop your Trade Republic CSVs; before writing anything to disk, a confirmation sheet summarizes **new transactions**, **skipped duplicates**, and expandable **errors or incomplete rows**.
- **Automatic EUR ISIN Resolution (OpenFIGI + Yahoo Finance) & Auto-Refresh:** automatically discovers native European **EUR** tickers on Xetra (`.DE`) and Frankfurt (`.F`) for any ISIN (stocks, ADRs such as `BY6.F` / `AHLA.DE`, and ETFs, plus `<SYMBOL>-EUR` for crypto), automatically converts foreign currencies (`USD`, `HKD`, `GBP`/`GBp`) to **EUR** when no European listing exists, fetches real daily candles, prevents double-counting corporate splits, and silently refreshes in the background on launch when quotes are >4 hours old or from a previous day.
- **Trade Republic-Style Overview (`Swift Charts`) + Benchmark + XIRR, TWR, Drawdown & Exposure:**
  - Total portfolio value, true period performance (**`1D` | `1S` | `1M` | `YTD` | `1A` | `All`**) stripping out DCA deposits, **Money-Weighted Return (`XIRR`)**, **Time-Weighted Return (`TWR`)**, and **Historical Max Drawdown + current distance from ATH**.
  - **Currency & Asset Type Exposure:** clean horizontal bars breaking down real portfolio weight by listing currency (`EUR`, `USD`, `HKD`…) and asset category (`ETF`, `Stocks`, `Crypto`, `Commodities / Gold`, editable per asset), respecting Privacy Mode.
  - Toggle between **Return (€)** (net profit with `0 €` dashed reference line) and **Total Value (€)** (with dashed cumulative invested capital line), with interactive hover tooltips.
  - **Benchmark Overlay:** compare your portfolio against normalized **S&P 500** (`SXR8.DE`) or **MSCI World** (`EUNL.DE`) over the selected range.
  - Quick option to include or exclude `BENEFITS_SAVEBACK` / `STOCKPERK` as invested capital.
- **Discreet Local Alerts (`UserNotifications`):** set up **target price alerts in €** (above or below, from **Settings `⌘,`** or any asset’s detail sheet) and **rebalancing drift alerts** (configurable `±%`), 100% locally with loop protection.
- **Sortable Positions, Interactive Heatmap (Treemap) & Asset Detail:** switch between **Table** (6 clickable sortable columns, `⌘F` search, manual cost-basis override via pencil icon) and **Heatmap** (native squarified Treemap proportional to EUR market value and colored by `%` return, respecting Privacy Mode). Click any row or tile to open the **Asset Detail** modal with individual price chart (`1D`–`All`), dashed average buy price line, price alerts, category override and full transaction history.
- **Privacy Mode (`⌘P`), Native Shortcuts & Update Checker:** toolbar eye button masks all EUR figures as `•••• €` while keeping `%` and chart shapes visible; navigate instantly with `⌘1`–`⌘6`, `⌘I` (Import CSV), `⌘R` (Refresh Prices), `⌘F` (Search), `⌘,` (Settings), `⇧⌘E` (Export Backup), and **TR Portfolio → Check for Updates…** via GitHub Releases.
- **Annual Tax Report (FIFO) with Native PDF & CSV Export:** realized capital gains/losses using strict FIFO (including splits and fees), annual dividends & interest summary, and an **Export Report** menu generating a clean multipage A4 **PDF** or structured **CSV**.
- **Target Allocation Rebalancing:** edit target `%` weights per asset and calculate exact buy-only contribution recommendations without selling.
- **Redesigned 60-Year Projection Simulator:** custom `ModernSlider` controls, animated capsule scenario switcher, wealth multiplier badge (`×2.1`), contributed vs. compound interest proportion bar, interactive hover chart, and an **"Adjust for inflation (2.5%)"** toggle comparing nominal vs. real purchasing power.
- **Dividends & Interest:** grouped monthly bar chart (`Jan`–`Dec`) across years with annual totals and monthly averages.
- **Local Backups:** **File → Export Backup (.json)** (`⇧⌘E`) and **Restore Backup (.json)**.

---

## Screenshots

> Real screenshots of **TR Portfolio** on macOS with **Privacy Mode (`⌘P`)** enabled to hide `€` amounts.

### Overview (Dark Mode · Privacy Mode Active)
![Overview in Dark Mode](docs/screenshots/resumen-dark.png)

### Overview (Light Mode · Privacy Mode Active)
![Overview in Light Mode](docs/screenshots/resumen-light.png)

### Positions — Heatmap / Treemap
![Positions Heatmap](docs/screenshots/posiciones-treemap.png)

### Asset Detail, Price Alerts & Classification
![Asset Detail Sheet](docs/screenshots/detalle-activo.png)

---

### Build, Test & Bundle `.app`

```bash
cd macos

# Run unit tests
swift test

# Run in development mode
swift run TRPortfolioApp

# Build release binary and package build/TR Portfolio.app + GitHub Releases ZIP
./build_app.sh
```

`macos/build_app.sh` generates `macos/build/TR Portfolio.app` (with local ad-hoc signature and native `AppIcon.icns`, ready to drag into `/Applications`) and `macos/build/TR-Portfolio-v1.6.5-macOS.zip`. See [macos/README.md](macos/README.md) and [CHANGELOG.md](CHANGELOG.md) for more details.

---

## Local Web Dashboard (Reference Edition)

The 100% local web edition remains intact in the repository root (`index.html`, `css/`, `js/`) with the same financial rules, Treemap, 60-year simulator and dark/light themes.

```bash
cp tickers.example.json tickers.json
cp precios.example.js precios.js
```

To fetch live market quotes with Python in the web edition:

```bash
python3 -m venv .venv
.venv/bin/pip install yfinance
.venv/bin/python actualizar_precios.py
```

On macOS you can also double-click `Actualizar_Precios.command` and open `index.html` directly in your browser (`file://`).

---

## Privacy & Disclaimer

- Both `.gitignore` files (root and `macos/`) exclude all personal data and compiled artifacts by default (`*.csv`, `*backup*.json`, `tickers.json`, `precios.json`, `precios.js`, `.venv/`, `.build/`, `build/`, `DerivedData/`, `*.app`, `*.dmg`, `*.zip`, `.DS_Store`).
- This is an independent Open Source project not affiliated with Trade Republic Bank GmbH. Tax summaries and projections are informational only—always verify against your broker’s official tax statement.

---

## License

Distributed under the **GNU General Public License v3.0 (GPL v3)**. See [LICENSE](LICENSE) or [gnu.org/licenses/gpl-3.0](https://www.gnu.org/licenses/gpl-3.0.html).
