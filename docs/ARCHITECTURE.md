# REALFILM Architecture (Phase 0)

## 1. Guiding Principle

REALFILM simulates the photographic process end to end as three strictly separated stages:

1. **Exposure (Virtual Emulsion)**: Scene-referred linear RGB capture (Bayer DNG or Apple ProRAW via `AVCapturePhotoOutput` and `CIRAWFilter`) exposed onto a data-driven **FilmStockProfile** (spectral sensitivity matrix, exposure index offset, highlight halation, latent H&D log-exposure mapping).
2. **Development (Persistent Virtual Negative `.rfneg`)**: Chemical process (`C-41`, `ECN-2`, `E-6`, `B&W`) plus Push/Pull compensation transforms the latent exposure into a persistent, non-destructive `.rfneg` bundle carrying linear dye/silver density planes, deterministic grain seed, SHA-256 checksum, and full provenance history. **The original DNG/ProRAW capture is never modified.**
3. **Scanning (Regenerable Positive)**: A **ScannerProfile** (hardware-inspired base mask removal, inversion for negative stocks, density/warmth/black-point print shaping, deterministic clumped grain injection, optional film rebate border) renders any positive preview or export (`16-bit TIFF`, `Linear DNG copy`, `JPEG`, `.rfneg Bundle`). **Re-scanning never mutates `.rfneg`.**

## 2. Module Boundaries

- **`RealFilmCore` (Swift Package, cross-platform Linux + iOS)**
  - Zero UIKit/SwiftUI/CoreImage imports. Compiles and runs `swift test` on Linux CI and macOS CI identically.
  - Owns `Provenance`, `ColorMath`, `StockProfile`, `ProfileCatalog`, `SeededGrainEngine`, `HalationModel`, `RFNegFormat` (including pure-Swift FIPS 180-4 SHA-256), `FilmPipeline`, and `RollStore`.
- **`REALFILMApp` (Native iOS SwiftUI target)**
  - iOS 26 Liquid Glass navigation & chrome (`TabView` with `.tabBarMinimizeBehavior(.onScrollDown)`, `GlassEffectContainer`, `.glassEffect(_:in:)`, `.buttonStyle(.glass)` / `.glassProminent`) with `#available(iOS 26.0, *)` fallbacks to system materials.
  - `DeviceCapabilities` queries `AVFoundation` at runtime for Bayer RAW formats, `isAppleProRAWSupported`, available lenses, ISO/shutter ranges, and manual focus lock — gating UI honestly between iPhone 17 Pro and iPhone 17 base.
  - `ImageBridge` decodes RAW files in linear working space via `CIRAWFilter` (`extendedDynamicRangeAmount`, `localToneMapAmount`, `boostAmount = 0`, `shadowBias = 0`), executes `RealFilmCore.FilmPipeline` off the main actor, and exports 16-bit TIFF/JPEG/DNG + JSON provenance manifest.
- **`Resources/Profiles/` (Pure Data)**
  - All 17 target catalog stocks + optional extra `Kodak Vision3 500T (ECN-2)` + 5 strictly separated `ArtisticPresets` + 4 `DevelopmentProcesses` + 4 `ScannerProfiles`.
  - No rendering code switches on a stock name. Every stock is loaded from JSON.

## 3. Non-Negotiable Rules Enforced in Code

- Stocks, processes, and scanners are separate JSON types with separate Swift structs.
- `FilmPipeline.expose` rejects non-linear inputs conceptually by working strictly on normalized linear float RGB (`>= 0.0`).
- No LUT serves as the film engine.
- Every parameter carries an explicit `ProvenanceBasis` (`manufacturerPublished`, `experimentallyMeasured`, `estimatedFromPublishedGraphs`, `artisticallyTuned`).
- Every stock carries an `AvailabilityStatus` and `lastCheckedDate` (`2026-12-30`).
- `SeededGrainEngine` uses SplitMix64 + spatial multi-octave dye-cloud/crystal clumping scaled by midtone density (never uncorrelated Gaussian noise overlay).
- `.rfneg` stores a SHA-256 integrity hash verified on load; original DNG bytes are copied read-only and never overwritten.
- Independent clean-room architecture (does not copy or imitate C-41 by Ryo Nakae).
