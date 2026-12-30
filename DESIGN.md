# REALFILM — Design System & Screen Handoff

Visual reference sources of truth:
- Light (Parchment default): [reference/realfilm-screens.html](file:///e:/AI/REALFILM/reference/realfilm-screens.html)
- Dark (Charcoal default): [reference/realfilm-screens-dark.html](file:///e:/AI/REALFILM/reference/realfilm-screens-dark.html)

Both are single self-contained HTML files covering all 9 screens, interactive Focus Inspector, component state switcher, live device capability gating, and Light/Dark switching.

> **Honesty note:** Sample photography in the reference HTML is a generated 35mm Portra-style reference plate plus deterministic tonal/crop/C-41 negative derivatives. Characteristic curves are labelled *Illustrative — estimated from published graphs*, grain patches are labelled *Illustrative — seeded preview*, and scanner profiles are labelled *hardware-inspired, not calibrated*.

---

## 1. Core Tokens

### Colour (every pair verified WCAG AA, minimum `5.01:1`)

| Token | Light (Parchment) | Dark (Charcoal) | Purpose |
|---|---|---|---|
| `--bg` | `#F5F1E9` | `#141210` | App base ground |
| `--surface` | `#FDFBF7` | `#1D1A17` | Grouped inset lists, sheets, primary cards |
| `--surface-2` | `#EDE7DB` | `#27231F` | Secondary tracks, notices, empty wells |
| `--surface-3` | `#E3DBCC` | `#322D27` | Inactive switches, progress track |
| `--ink` | `#1B1815` (`15.69:1`) | `#F1ECE3` (`15.88:1`) | Primary text, headings |
| `--ink-2` | `#4E473E` (`8.12:1`) | `#BEB5A8` (`9.22:1`) | Secondary labels, descriptions |
| `--ink-3` | `#696055` (`5.47:1`) | `#9B9285` (`6.09:1`) | Metadata, uppercase group headers |
| `--border` | `#D9D1C3` | `#37312B` | Hairline dividers |
| `--border-strong` | `#B8AE9E` | `#534A41` | Control borders, radio rings, device frame |
| `--accent` | `#A63D22` (`5.63:1`) | `#DF6A49` (`5.60:1`) | Active states & single primary action (terracotta) |
| `--accent-ink` | `#FDFBF7` (`6.13:1`) | `#161210` (`5.58:1`) | Label on terracotta fill |
| `--ok` / `--ok-bg` | `#2E5D46` / `#E3EDE6` (`6.33:1`) | `#78B696` / `#1D2D25` (`6.14:1`) | Confirmed / calibrated / measured / preserved only |
| `--err` / `--err-bg` | `#9E2A20` / `#F6E6E4` (`6.19:1`) | `#E87B70` / `#321D1B` (`5.65:1`) | Blocking errors only |
| `--warn` / `--warn-bg` | `#7A5110` / `#F3EBDC` (`5.89:1`) | `#DFB164` / `#2E2517` (`7.62:1`) | Legacy stock & destructive-commit cautions |
| `--well-bg` / `--well-surface` | `#110F0D` / `#1A1714` | `#110F0D` / `#1A1714` | Camera viewfinder & Negative Viewer light table |
| `--sel-bg` / `--sel-ink` | `#1B1815` / `#FDFBF7` (`17.10:1`) | `#352F29` / `#F1ECE3` (`11.22:1`) | Selected chips & stepped controls (glare-free in darkroom) |
| `--seg-active-bg` / `--seg-active-border` | `#FDFBF7` / `transparent` | `#342E28` / `#4D443B` (`11.39:1`) | Active segmented control thumb |
| `--switch-thumb` | `#FDFBF7` | `#F1ECE3` | Native-style switch thumb on terracotta & charcoal tracks |
| `--device-edge` / `--device-rim` | `#B8AE9E` / `none` | `#3D362F` / `inset 0 1px 0 rgba(241,236,227,0.08)` | Anodized bezel definition in dark mode |

### Typography (6-size scale, Dynamic Type scalable via `--type-scale`)

- **Display serif:** `"Source Serif 4", "Iowan Old Style", "New York", Georgia, serif` — titles, stock names, frame numbers.
- **UI grotesque:** `"Public Sans", -apple-system, BlinkMacSystemFont, "SF Pro Text", sans-serif` — controls, prose, labels.
- **Data mono (strictly measurement/code only):** `ui-monospace, "SF Mono", SFMono-Regular, Menlo, monospace` — exposure values, ISO/shutter, grain seed (`0x9F4A·2B`), checksums.

| Token | Size | Role |
|---|---|---|
| `--text-display` | `1.875rem` (30 pt) | Large screen titles, Stock Detail title |
| `--text-title` | `1.25rem` (20 pt) | Roll headers, empty-state titles |
| `--text-body` | `0.9375rem` (15 pt) | Primary buttons, prose |
| `--text-control` | `0.8125rem` (13 pt) | Controls, nav buttons, kv rows |
| `--text-meta` | `0.75rem` (12 pt) | Stock metadata, notes, captions |
| `--text-micro` | `0.6875rem` (11 pt floor) | Provenance badges, group tags, tabular readouts |

### Spacing, Radius & Motion

- **8-point base unit:** `--sp-1: 4px`, `--sp-2: 8px`, `--sp-3: 16px`, `--sp-4: 24px`, `--sp-5: 32px`, `--sp-6: 48px`, `--sp-7: 64px`.
- **Radius lock:** `--r-sharp: 2px` (photos, negatives, contact frames), `--r-control: 8px` (buttons, dials, Development steps), `--r-sheet: 14px` (grouped inset lists), `--r-pill: 9999px` (shutter, pills, Scanner controls/tabs), `--r-device: 44px` (preview frame only).
- **Motion:** `--ease-out: cubic-bezier(0.16, 1, 0.3, 1)`, `--dur-fast: 150ms`, `--dur-med: 240ms`, `--dur-slow: 300ms`. All durations collapse to `0ms` under `prefers-reduced-motion: reduce` and the Settings Reduce Motion switch.
- **Touch targets:** Minimum `44 × 44 pt` on every interactive control (`.ios-switch` keeps the `48 × 28` visual track with a `::before` hit box of `56 × 48 pt`).

---

## 2. Screen Specifications (All 9 Screens)

### 01 · Camera
- **Purpose:** Compose and expose a linear RAW capture onto a loaded virtual emulsion.
- **Notice first:** The live 3:2 viewfinder frame and the frame counter beside the active stock.
- **Layout:** Top edge-pinned `FILM (VIRTUAL)` strip (stock, EI, process, frame counter `14/36`) → unobstructed central 3:2 optical well (`#110F0D`) → bottom recessed `CAMERA (PHYSICAL)` deck (4 square dials: Shutter, Sensor ISO, Focus, Format; focal length row `24 / 28 / 48 / 100`; shutter row with last negative thumbnail, `68 pt` shutter button, Settings button).
- **Tokens:** `--well-bg`, `--well-surface`, `--well-ink`, `--well-ink-2`, `--well-border`, `--accent`, `--r-sharp`, `--r-control`, `--r-pill`.
- **States:** *Default* live viewfinder; *Active* MF peaking readout + composition grid overlay; *Disabled* all dials, lenses, and shutter locked (also `100 mm` lens disabled when `iPhone 17 base` is simulated); *Loading* pulsing linear DNG skeleton; *Error* session interruption banner preserving DNG/negative with Retry button; *Empty* un-loaded roll prompt with `Open Camera` recovery.
- **Accessibility & Responsive:** Every lens, dial, and Grid button `≥ 44 pt` high; shutter label announces `"Expose frame N"`; `aria-live="polite"` on frame counter; 3:2 frame scales cleanly from 360 px width upward.
- **Deliberate decisions:**
  1. Spatial + shape separation (top edge strip for virtual film vs recessed bottom deck of square dials for physical camera) prevents confusing exposure parameters without relying on colour alone.
  2. Always-dark optical well protects highlight judgment even when the app runs in Parchment light mode.
  3. 180 ms shutter curtain blink + counter slide explains exposure capture physically without decorative bounce.

### 02 · Film Library
- **Purpose:** Choose a film stock with its process and calibration honesty visible up front.
- **Notice first:** Stock names set in Source Serif 4 beside calm ISO values and provenance tags.
- **Layout:** Large title (`Stocks`) → horizontal process filter chips (`All`, `C-41`, `E-6`, `B&W`) → hairline single-column ledger of stocks with compact colour/process swatches (`40 × 52 pt`) → hard divider separating `Artistic presets` (`Classic Neg`, `Classic Chrome`, `Eterna`).
- **Tokens:** `--bg`, `--surface`, `--surface-2`, `--ink`, `--ink-2`, `--ink-3`, `--border`, `--warn`/`--warn-bg` (Legacy), `--text-display`, `--text-meta`.
- **States:** *Default* 8 representative catalog stocks + 3 presets; *Active* `E-6` filter selected; *Disabled* filter chips & rows inert; *Loading* row skeletons; *Error* inline banner; *Empty* empty-state CTA.
- **Accessibility & Responsive:** Filter chips `≥ 44 pt` tall (`min-width: 48 pt`); each stock row announces name, ISO, process, and provenance text; `overflow-x: auto` chip strip handles 360 px widths smoothly.
- **Deliberate decisions:**
  1. Single-column typographic ledger instead of an identical card grid mirrors printed datasheet indexes and improves scan density.
  2. Digital camera recipes sit below a hard divider labelled *"not a film stock"* so datasheet stocks and artistic presets never blur.
  3. Fujicolor Pro 400H carries an honest `Legacy · Discontinued` tag rather than implying active production.

### 03 · Stock Detail
- **Purpose:** Inspect one emulsion's honest calibration basis, curve, and grain before loading a roll.
- **Notice first:** The 3:2 reference plate and Source Serif 4 stock title.
- **Layout:** Inline nav (`< Stocks`) → uncluttered `3:2` reference plate (`flex-shrink: 0`) → serif title + ISO → provenance & process pills → 3-column hairline spec strip (`Process`, `Latitude`, `Grain`) → illustrative SVG H&D curve → seeded `<canvas>` grain specimen → pinned bottom `Load into Camera` button (`48 pt`).
- **Tokens:** `--bg`, `--surface`, `--ink`, `--ink-2`, `--ink-3`, `--border`, `--accent`, `--r-sharp`, `--r-control`.
- **States:** *Default* ready to load; *Active* CTA reads `Loaded in Camera`; *Disabled* CTA inert; *Loading* skeleton plate + copy bars; *Error* inline banner; *Empty* fallback CTA.
- **Accessibility & Responsive:** Curve SVG carries `role="img"` and full `aria-label` stating it is illustrative; grain canvas redraws for dark/light base; `flex-shrink: 0` keeps 3:2 plate un-squished at Dynamic Type 115%.
- **Deliberate decisions:**
  1. Inline italic labels (`Illustrative — estimated`, `Illustrative — seeded preview`) make non-measured approximations impossible to mistake for lab data.
  2. Vertical hairlines replace boxed KPI cards to keep the specimen sheet calm and archival.
  3. Terracotta appears solely on the curve stroke and the single `Load into Camera` action.

### 04 · Roll Archive
- **Purpose:** Track rolls in progress, awaiting development, and completed contact sheets.
- **Notice first:** Roll 014's active contact strip and remaining frame count.
- **Layout:** Large title (`Rolls`) → hairline-separated roll entries (`Roll 014`, `Roll 013`, `Roll 012`), each with status label, stock/process metadata, 4-column `2 px`-corner contact strip (dashed slots for unexposed frames), date, and `44 pt` action link (`Inspect .rfneg`, `Develop in Lab`, `Re-scan roll`).
- **Tokens:** `--bg`, `--surface-2`, `--ink`, `--ink-2`, `--ink-3`, `--accent` (active roll text), `--warn` (undeveloped), `--ok` (archived), `--r-sharp`.
- **States:** *Default* 3 rolls across lifecycle states; *Active/Disabled/Loading/Error/Empty* handled via Focus Inspector switcher.
- **Accessibility & Responsive:** Status always pairs text + colour (`Loaded · 14/36`, `Undeveloped · 36/36`, `Archived · 36/36`); all action links `≥ 44 pt` high; 4-column contact strip scales fluidly down to 360 px.
- **Deliberate decisions:**
  1. Sharp `2 px` corners on contact frames visually separate real negatives from `8–14 px` UI controls.
  2. Dashed placeholders teach the 36-frame cassette rhythm without decorative progress bars.

### 05 · Negative Viewer
- **Purpose:** Inspect the persistent, non-destructive `.rfneg` negative exactly as stored.
- **Notice first:** The inverted C-41 orange-mask strip with sprocket perforations and rebate markings.
- **Layout:** Always-dark light-table well → inline nav (`< Rolls`, `Frame 14A`, `Proof` toggle) → sprocket + rebate strip housing the real pixel-inverted orange-mask negative (`flex-shrink: 0`) → hairline key-value metadata ledger (`Archive file`, `Grain seed`, `Capture`, `Development`, `Checksum`) → split bottom buttons (`Darkroom`, `Scan frame`).
- **Tokens:** `--well-bg`, `--well-surface`, `--well-ink`, `--well-ink-2`, `--well-border`, `--ok`/`--ok-bg` (dark-well `#78B696` / `#1D2D25`), `--accent`, `--font-data`.
- **States:** *Default* raw `.rfneg` orange-mask strip; *Active* quick non-destructive `Proof` positive view; *Disabled* buttons & toggle inert; *Loading/Error/Empty* standard overlays.
- **Accessibility & Responsive:** Warm ink on `#110F0D` exceeds `9:1` contrast; monospace reserved strictly for file ID, grain seed, exposure string, and SHA-256 checksum.
- **Deliberate decisions:**
  1. Real pixel-inverted C-41 orange-mask base makes the persistent virtual negative tangible instead of abstract.
  2. Dark-well green pill (`Original DNG preserved`) harmonizes with `#110F0D` rather than blinding with a light-mode surface tint.

### 06 · Darkroom
- **Purpose:** Separate chemical development (alters `.rfneg`) from scanning (alters scan only).
- **Notice first:** The live 3:2 print preview directly above the two differently shaped domain tabs.
- **Layout:** Inline nav (`< 14A`, `Darkroom`, `Export`) → pinned `3:2` preview (`flex-shrink: 0`) → two contrasting domain tabs (`Development` with `8 px` corners vs `Scanner` with `9999 px` pill corners) → panel switching between stepped chemical buttons (`C-41 / ECN-2 / E-6 / B&W`, Push/Pull `-1 / N / +1 / +2`, warning banner, `Commit development`) and continuous pill-thumbed sliders (`Density`, `Warmth`, `Black point`, `Regenerable` badge).
- **Tokens:** `--bg`, `--surface`, `--accent`, `--accent-soft`, `--warn`/`--warn-bg`, `--ok`/`--ok-bg`, `--r-control`, `--r-pill`, `--dur-med`.
- **States:** *Default* Development panel; *Active* Scanner panel; *Disabled* all buttons/sliders locked; *Loading/Error/Empty* standard overlays.
- **Accessibility & Responsive:** Subtitles explicitly read `"Alters .rfneg negative"` vs `"Scan only · regenerable"` so distinction never relies on colour or shape alone; range sliders have native `<label for>` associations.
- **Deliberate decisions:**
  1. Distinct control geometry (rigid stepped `8 px` buttons for destructive development vs soft pill sliders for regenerable scanning) communicates consequence before reading a word.
  2. Preview stays stationary during the `240 ms` mode cross-dissolve for direct comparison.

### 07 · Scanner
- **Purpose:** Re-scan any developed negative with hardware-inspired profiles and zero data loss.
- **Notice first:** The live preview with its quiet `Regenerable` badge and profile radio list.
- **Layout:** Inline nav → `3:2` preview with optional film rebate border → `Regenerable` tag → vertical radio list (`58 pt` tall rows: `HS-1800 inspired`, `SP-3000 inspired`, `Flextight inspired`, `Flat Linear Scan`) → seeded grain slider + `Include film rebate border` switch.
- **Tokens:** `--bg`, `--surface`, `--border`, `--accent`, `--ok`/`--ok-bg`, `--r-control`, `--r-sharp`.
- **States:** *Default* HS-1800 selected; *Active/Disabled/Loading/Error/Empty* supported via Focus Inspector.
- **Accessibility & Responsive:** Full-width `58 pt` radio rows with `20 px` circular indicator; switch hit box is `56 × 48 pt`.
- **Deliberate decisions:**
  1. Every hardware-named profile appends `"hardware-inspired, not calibrated"` inline to uphold product honesty.
  2. Rebate border toggle lets users verify full-frame framing directly in the preview well.

### 08 · Export
- **Purpose:** Deliver an archival print file with an honest metadata and provenance manifest.
- **Notice first:** The format selection (`16-bit TIFF`) and the single primary `Export frame` action.
- **Layout:** Inline nav → compact summary row (`96 px` thumb, stock/frame, scanner profile, file size) → grouped iOS inset lists (`Output format`, `Archival options` with colour space & `Attach provenance manifest` switch) → muted-green integrity reassurance → bottom `48 pt` `Export frame` button.
- **Tokens:** `--bg`, `--surface`, `--border`, `--accent`, `--ok`, `--r-sheet`, `--r-control`.
- **States:** *Default* format ready; *Active* progress bar (`Rendering 16-bit TIFF… 68%`) with disabled duplicate submit; *Disabled/Loading/Error/Empty* handled.
- **Accessibility & Responsive:** Native-feeling switch exposes `aria-checked`; progress readout uses tabular numerals.
- **Deliberate decisions:**
  1. Provenance manifest switch ships ON by default so calibration basis and grain seed travel with exported files.
  2. Integrity confirmation sits directly above the CTA without modal interruption.

### 09 · Settings
- **Purpose:** Expose runtime AVFoundation hardware capabilities honestly for iPhone 17 Pro vs iPhone 17 base.
- **Notice first:** The target device segmented control and explicit `Available` / `Unavailable` rows.
- **Layout:** Large title (`Settings`) → grouped iOS inset lists: `AVFoundation target preview` (`iPhone 17 Pro` / `iPhone 17 base`), `Detected camera hardware` (RAW DNG, ProRAW 12-bit, Telephoto 100 mm, MF peaking), `Storage & integrity`, `Accessibility & display` (Dynamic Type `100% / 115%`, Reduce Motion), `Calibration provenance legend`.
- **Tokens:** `--bg`, `--surface`, `--surface-2`, `--ink`, `--ink-2`, `--ink-3`, `--ok`, `--border`, `--r-sheet`.
- **States:** *Default* iPhone 17 Pro (all available); switching to `iPhone 17 base` updates both Settings rows and disables the Camera `100 mm` lens button live; *Disabled/Loading/Error/Empty* supported.
- **Accessibility & Responsive:** Every capability row pairs text (`Available` / `Unavailable`) with muted green or neutral tone; `flex-shrink: 0` on every `.group-list` guarantees zero clipping at Dynamic Type 115%.
- **Deliberate decisions:**
  1. Live runtime capability gating mirrors `AGENT_HANDOFF.md` §7a so unsupported features declare themselves plainly instead of failing silently.
  2. Inline provenance legend inside Settings makes every calibration badge self-documenting without cluttering capture screens.
