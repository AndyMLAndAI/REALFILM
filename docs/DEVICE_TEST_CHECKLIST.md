# Device Test Checklist (iPhone 17 Pro & iPhone 17 Base)

Run on **both** target devices before declaring camera work complete.

## 1. Launch & Runtime Capability Detection (Settings)
- [ ] Open **Settings** on iPhone 17 Pro and iPhone 17 base.
- [ ] Confirm **RAW DNG capture**, **Apple ProRAW 12-bit**, **Available Lenses**, and **Manual Focus** reflect actual hardware accurately.
- [ ] Confirm unavailable features say `Unavailable` plainly and disable their matching Camera controls rather than failing silently.

## 2. Camera Capture (Phase 1)
- [ ] Grant camera permission; confirm live 3:2 viewfinder renders smoothly at 60 fps.
- [ ] Confirm top **FILM (virtual)** bar and bottom **CAMERA (physical)** deck stay clearly separated and never obscure the frame center.
- [ ] Cycle Shutter, Sensor ISO, Focus (`AF` ↔ `MF`), and Lens focal lengths.
- [ ] Expose a frame; confirm shutter curtain animation (~180 ms), frame counter advances (`1 → 2`), and haptic feedback fires once.
- [ ] Verify the original `.dng` file exists unmodified inside app Documents/Rolls storage.
- [ ] Test denied camera permission state; confirm plain recovery message with Settings shortcut.

## 3. Film Library & Stock Detail
- [ ] Confirm all 17 target stocks + optional Vision3 500T load from JSON profiles with provenance tags.
- [ ] Confirm `Fujicolor Pro 400H` shows `Legacy · Discontinued`.
- [ ] Confirm `Classic Neg`, `Classic Chrome`, `Nostalgic Neg`, `Eterna`, and `Reala Ace` appear strictly under **Artistic Presets** labelled *not a film stock*.
- [ ] Open **Kodak Gold 200** and **Fujifilm Velvia 50**; confirm curve and grain previews carry *Illustrative* labels.

## 4. Negative Viewer, Darkroom & Scanner
- [ ] Open exposed frame in **Negative Viewer**; confirm inverted C-41 orange-mask strip (or clear positive E-6 transparency for Velvia 50, monochrome negative for Tri-X 400) and SHA-256 checksum.
- [ ] Toggle `Proof` ↔ `Negative`; confirm `.rfneg` checksum never changes.
- [ ] In **Darkroom**, verify **Development** (rectangular stepped controls, commits to `.rfneg` with warning) and **Scanner** (pill sliders, regenerable, leaves `.rfneg` untouched) are clearly distinct visually and functionally.
- [ ] Re-scan the same negative across `HS-1800 inspired`, `SP-3000 inspired`, `Flextight inspired`, and `Flat Linear Scan`; verify checksum remains identical.

## 5. Export & Accessibility
- [ ] Export `16-bit TIFF`, `JPEG`, and `.rfneg Bundle` with **Attach provenance manifest** enabled; verify JSON manifest accompanies exported file and original DNG is unchanged.
- [ ] Toggle **Light / Dark Mode**, **Dynamic Type (Accessibility XL)**, and **Reduce Motion**; verify no clipped text, all touch targets ≥ 44 pt, and Liquid Glass bars remain legible.
