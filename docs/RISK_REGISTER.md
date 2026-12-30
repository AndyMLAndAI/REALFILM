# REALFILM Risk Register (Phase 0)

| ID | Risk | Impact | Mitigation | Status |
|---|---|---|---|---|
| R-01 | No local Mac available to run Xcode | Cannot compile UI or run Simulator locally | Use XcodeGen (`project.yml`) + GitHub Actions `macos-26` (fallback `macos-15`) for Simulator build, tests, and unsigned `.ipa` artifact | Mitigated |
| R-02 | iPhone 17 Pro vs iPhone 17 base hardware differences | Assumptions about ProRAW, telephoto lens, or RAW pixel formats crash or silently fail | `DeviceCapabilities` queries `AVFoundation` at runtime; Settings displays exact detected state; Camera gates controls explicitly | Mitigated |
| R-03 | iOS 26 Liquid Glass APIs may differ on older SDKs | Build break if CI runner uses Xcode 16 / iOS 18 SDK | Wrap all Liquid Glass calls behind `#available(iOS 26.0, *)` + `#if compiler(>=6.2)` where needed; pin `macos-26` runner with Xcode 26 SDK | Monitored |
| R-04 | Unverified film datasheet claims | Misleading accuracy claims erode photographer trust | Every stock JSON defaults to `estimated_from_published_graphs` or `artistically_tuned` and surfaces its provenance badge in UI and Export manifest | Enforced |
| R-05 | Discontinued / reformulated film products | Catalog lists dead stock as active | Fujicolor Pro 400H marked `availability: "legacy_discontinued"` with `lastCheckedDate: "2026-12-30"`. All others flagged for periodic datasheet re-check | Enforced |
| R-06 | Memory pressure decoding 48 MP ProRAW / DNG | App jetsam kill on device during development/export | Preview/interactive path downsamples working raster to max 1600 px long edge; full-res export processes cleanly off main actor with bounded memory | Designed |
| R-07 | Destructive edits losing original capture | Permanent photo loss | Original DNG/ProRAW written once with read-only attributes; `.rfneg` commits verify SHA-256; Scanning never touches `.rfneg` | Enforced |
| R-08 | Gaussian noise masquerading as film grain | Fake digital look violating spec | `SeededGrainEngine` implements deterministic SplitMix64 multi-scale clumped dye-cloud grain modulated by density curve; verified by Python spatial autocorrelation test | Tested |
| R-09 | Unsigned IPA cannot be installed directly on stock iOS without signing | Human needs TestFlight or sideload signing (AltStore/Sideloadly/Xcode) | CI outputs unsigned `REALFILM-unsigned.ipa` plus documented signing steps for TestFlight/sideloading | Documented |
