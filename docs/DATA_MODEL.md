# REALFILM Data Model

## 1. Provenance Enum (`ProvenanceBasis`)

Every quantitative parameter block in every stock, process, scanner, and preset JSON carries one of:

- `manufacturer_published` — quoted verbatim from an official manufacturer technical datasheet.
- `experimentally_measured` — measured against a calibrated target chart or densitometer.
- `estimated_from_published_graphs` — visually estimated from published H&D curves/MTF/RMS graphs.
- `artistically_tuned` — subjective tuning or digital camera recipe (never claimed as physical film data).

## 2. Film Stock Schema (`Resources/Profiles/stocks/*.json`)

```json
{
  "id": "kodak_gold_200",
  "name": "Kodak Gold 200",
  "manufacturer": "Kodak",
  "category": "color_negative",
  "processId": "c41",
  "nominalISO": 200,
  "availability": "active",
  "lastCheckedDate": "2026-12-30",
  "catalogOrder": 1,
  "isCoreTarget": true,
  "provenance": "estimated_from_published_graphs",
  "provenanceNote": "Curve points, color matrix, and grain parameters are estimated approximations pending lab chart measurement.",
  "latitudeStops": { "under": -2.0, "over": 3.0 },
  "colorMatrix": [[...], [...], [...]],
  "characteristicCurve": {
    "r": [[logE, density], ...],
    "g": [[logE, density], ...],
    "b": [[logE, density], ...]
  },
  "orangeMaskRGB": [0.34, 0.16, 0.08],
  "grain": {
    "baseStrength": 0.042,
    "clumpScale": 1.35,
    "shadowBias": 0.35,
    "highlightRolloff": 0.65,
    "colorCorrelation": 0.52,
    "modelVersion": 1
  },
  "halation": {
    "enabled": true,
    "strength": 0.06,
    "threshold": 0.92,
    "radius": 2.4,
    "tintRGB": [1.0, 0.32, 0.12]
  },
  "swatchHex": "#C99A45",
  "swatchInkHex": "#1B1815",
  "notes": "..."
}
```

## 3. Virtual Negative Format (`.rfneg` v1 Bundle)

Stored as a directory package (or serialized JSON+binary file in tests):

- `manifest.json` — format version (`1`), `frameId`, `rollId`, `frameNumber`, `stockId`, `processId`, `pushPullStops`, `grainSeed` (UInt64 hex), `grainModelVersion`, `captureMetadata` (lens eq., shutter, sensor ISO, focus mode, pixel format, device model), `originalDNGFilename`, `originalDNGSHA256`, `rasterSHA256`, `provenanceSummary`, `createdAtISO8601`, `developmentHistory[]`.
- `negative.rfraw` — little-endian IEEE 754 `Float32` interleaved RGB density raster (`width × height × 3 × 4` bytes), preceded by a 24-byte header:
  - Magic bytes: `"RFN1"` (4 bytes)
  - Version: `UInt32` (`1`)
  - Width: `UInt32`
  - Height: `UInt32`
  - Channels: `UInt32` (`3`)
  - Flags: `UInt32` (`bit 0 = isReversalPositive`, `bit 1 = isMonochrome`)
- `original/` — untouched read-only copy of original DNG / ProRAW file (never mutated).

## 4. Roll & Archive Schema (`rolls.json`)

- `RollRecord`: `id`, `number` (e.g. `14`), `stockId`, `processId`, `exposureIndex`, `frameCapacity` (`36`), `status` (`loaded`, `undeveloped`, `archived`), `createdAtISO8601`, `frames: [FrameRecord]`.
- `FrameRecord`: `id`, `frameNumber` (`1..36`), `frameLabel` (`14A`), `rfnegRelativePath`, `stockId`, `processId`, `pushPullStops`, `grainSeed`, `lastScannerId`, `capturedAtISO8601`, `exposureSummary`.
