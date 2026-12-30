import Foundation
#if canImport(Glibc)
import Glibc
#elseif canImport(Darwin)
import Darwin
#endif

public struct LatentExposureBuffer: Sendable {
    public let width: Int
    public let height: Int
    public let stockId: String
    public let exposureIndexISO: Int
    public let linearPixels: [Float]
}

public struct ScanAdjustments: Codable, Sendable, Equatable {
    public var density: Double // -25 ... +25
    public var warmth: Double  // -15 ... +25
    public var blackPoint: Double // 0 ... 20
    public var grainStrengthPercent: Double // 0 ... 100
    public var includeRebateBorder: Bool

    public init(
        density: Double = 0,
        warmth: Double = 0,
        blackPoint: Double = 4,
        grainStrengthPercent: Double = 35,
        includeRebateBorder: Bool = false
    ) {
        self.density = density
        self.warmth = warmth
        self.blackPoint = blackPoint
        self.grainStrengthPercent = grainStrengthPercent
        self.includeRebateBorder = includeRebateBorder
    }
}

public struct ExportProvenanceManifest: Codable, Sendable, Equatable {
    public let generator: String
    public let exportedAtISO8601: String
    public let frameId: String
    public let stockId: String
    public let stockName: String
    public let stockProvenance: ProvenanceBasis
    public let processId: String
    public let pushPullStops: Double
    public let scannerId: String
    public let scannerName: String
    public let scannerHardwareInspiredNotCalibrated: Bool
    public let grainSeedHex: String
    public let grainModelVersion: Int
    public let rfnegRasterSHA256: String
    public let originalDNGPreserved: Bool
    public let originalDNGSHA256: String?
    public let scanAdjustments: ScanAdjustments
}

/// Strictly separated 3-stage film pipeline:
///   1. `expose`  — linear scene RGB -> latent exposure (StockProfile matrix + EI stops + Halation)
///   2. `develop` — latent exposure -> persistent `.rfneg` negative (Process + Push/Pull + H&D curves + Orange mask)
///   3. `scan`    — `.rfneg` negative -> positive linear or sRGB output (ScannerProfile + Adjustments + Seeded Grain)
public enum FilmPipeline {
    /// Stage 1: Exposes scene-referred linear RGB onto the virtual film emulsion.
    /// Rating a stock at a higher EI (e.g. Gold 200 rated at EI 800) gives LESS light (`nominal / targetEI = 0.25x = -2 stops`).
    public static func expose(
        linearRGB: [Float],
        width: Int,
        height: Int,
        stock: FilmStockProfile,
        exposureIndexISO: Int? = nil,
        sensorISO: Int = 100
    ) -> LatentExposureBuffer {
        precondition(linearRGB.count == width * height * 3, "Input buffer size mismatch")
        let targetEI = max(1, exposureIndexISO ?? stock.nominalISO)
        let eiStops = Float(log2(Double(max(1, stock.nominalISO)) / Double(targetEI)))
        let exposureScale = pow(2.0, eiStops)

        var exposed = [Float](repeating: 0, count: linearRGB.count)
        let pixelCount = width * height
        for i in 0..<pixelCount {
            let idx = i * 3
            let input = LinearRGB(
                max(0, linearRGB[idx] * exposureScale),
                max(0, linearRGB[idx + 1] * exposureScale),
                max(0, linearRGB[idx + 2] * exposureScale)
            )
            let mapped = ColorMath.applyMatrix(stock.colorMatrix, to: input)
            exposed[idx] = mapped.r
            exposed[idx + 1] = mapped.g
            exposed[idx + 2] = mapped.b
        }

        HalationModel.apply(buffer: &exposed, width: width, height: height, params: stock.halation)
        _ = sensorISO

        return LatentExposureBuffer(
            width: width,
            height: height,
            stockId: stock.id,
            exposureIndexISO: targetEI,
            linearPixels: exposed
        )
    }

    private static func formatSeedHex(_ seed: UInt64) -> String {
        let raw = String(seed, radix: 16, uppercase: true)
        let padded = String(repeating: "0", count: max(0, 16 - raw.count)) + raw
        return "0x" + padded
    }

    /// Stage 2: Chemically develops a latent exposure into a persistent non-destructive `.rfneg` virtual negative.
    /// Properly handles cross-processing curve polarity when stock category and process reversal disagree.
    public static func develop(
        latent: LatentExposureBuffer,
        stock: FilmStockProfile,
        process: DevelopmentProcessProfile,
        pushPullStops: Double,
        grainSeed: UInt64,
        frameId: String,
        rollId: String,
        frameNumber: Int,
        captureMetadata: CaptureMetadata,
        originalDNGFilename: String? = nil,
        originalDNGSHA256: String? = nil,
        isRawOriginal: Bool = false,
        priorHistory: [DevelopmentCommitRecord] = [],
        timestampISO8601: String = "2026-12-30T12:00:00Z"
    ) -> RFNegNegative {
        let pixelCount = latent.width * latent.height
        var density = [Float](repeating: 0, count: pixelCount * 3)

        let cMin = stock.characteristicCurve.dMin
        let cMax = stock.characteristicCurve.dMax
        let maskR = process.hasOrangeMask && stock.orangeMaskRGB.count == 3 ? stock.orangeMaskRGB[0] : 0.0
        let maskG = process.hasOrangeMask && stock.orangeMaskRGB.count == 3 ? stock.orangeMaskRGB[1] : 0.0
        let maskB = process.hasOrangeMask && stock.orangeMaskRGB.count == 3 ? stock.orangeMaskRGB[2] : 0.0
        let stockIsReversal = (stock.category == .colorReversal)
        let crossInvert = (stockIsReversal != process.isReversal)

        for i in 0..<pixelCount {
            let idx = i * 3
            // Single principled push/pull effective speed shift (zero double-counting!)
            let rLog = ColorMath.linearToLogExposure(latent.linearPixels[idx], exposureOffsetStops: Float(pushPullStops * 0.35))
            let gLog = ColorMath.linearToLogExposure(latent.linearPixels[idx + 1], exposureOffsetStops: Float(pushPullStops * 0.35))
            let bLog = ColorMath.linearToLogExposure(latent.linearPixels[idx + 2], exposureOffsetStops: Float(pushPullStops * 0.35))

            func eval(_ pts: [[Double]], logE: Double) -> Double {
                var d = ColorMath.interpolateCurve(pts, logE: logE)
                if crossInvert {
                    d = cMin + (cMax - d)
                }
                return ColorMath.applyPushPull(
                    density: d,
                    curveMin: cMin, curveMax: cMax,
                    pushPullStops: pushPullStops,
                    contrastPerStop: process.pushPullContrastPerStop,
                    densityPerStop: process.pushPullDensityPerStop,
                    isReversal: process.isReversal
                )
            }

            var dr = eval(stock.characteristicCurve.r, logE: rLog)
            var dg = eval(stock.characteristicCurve.g, logE: gLog)
            var db = eval(stock.characteristicCurve.b, logE: bLog)

            if process.isMonochrome {
                let avg = (dr + dg + db) / 3.0
                dr = avg; dg = avg; db = avg
            } else if process.hasOrangeMask {
                dr += maskR
                dg += maskG
                db += maskB
            }

            density[idx] = Float(dr)
            density[idx + 1] = Float(dg)
            density[idx + 2] = Float(db)
        }

        let rasterData = RFNegNegative.encodeRaster(
            width: latent.width,
            height: latent.height,
            isReversalPositive: process.isReversal,
            isMonochrome: process.isMonochrome,
            pixels: density
        )
        let sha = PureSHA256.hexDigest(rasterData)

        var history = priorHistory
        history.append(
            DevelopmentCommitRecord(
                processId: process.id,
                pushPullStops: pushPullStops,
                committedAtISO8601: timestampISO8601,
                resultingRasterSHA256: sha
            )
        )

        let manifest = RFNegManifest(
            formatVersion: Int(RFNegNegative.currentVersion),
            frameId: frameId,
            rollId: rollId,
            frameNumber: frameNumber,
            stockId: stock.id,
            processId: process.id,
            exposureIndexISO: latent.exposureIndexISO,
            pushPullStops: pushPullStops,
            isReversalPositive: process.isReversal,
            isMonochrome: process.isMonochrome,
            isRawOriginal: isRawOriginal,
            grainSeedHex: formatSeedHex(grainSeed),
            grainModelVersion: SeededGrainEngine.currentModelVersion,
            width: latent.width,
            height: latent.height,
            originalDNGFilename: originalDNGFilename,
            originalDNGSHA256: originalDNGSHA256,
            rasterSHA256: sha,
            provenanceBasis: stock.provenance,
            captureMetadata: captureMetadata,
            developmentHistory: history
        )
        return RFNegNegative(manifest: manifest, densityPixels: density)
    }

    /// Stage 3: Regenerably scans a persistent `.rfneg` negative into positive RGB `[0, 1]`.
    /// Maps normalized print density in perceptual space first, then applies grain cleanly without shadow lift,
    /// and converts to linear (`encodeSRGB: false`) or sRGB (`encodeSRGB: true`) accurately.
    public static func scan(
        negative: RFNegNegative,
        stock: FilmStockProfile,
        process: DevelopmentProcessProfile,
        scanner: ScannerProfile,
        adjustments: ScanAdjustments = ScanAdjustments(),
        encodeSRGB: Bool = true
    ) -> [Float] {
        let w = negative.manifest.width
        let h = negative.manifest.height
        let pixelCount = w * h
        let seed = negative.manifest.grainSeed
        var out = [Float](repeating: 0, count: pixelCount * 3)

        let maskR = process.hasOrangeMask && stock.orangeMaskRGB.count == 3 ? stock.orangeMaskRGB[0] : 0.0
        let maskG = process.hasOrangeMask && stock.orangeMaskRGB.count == 3 ? stock.orangeMaskRGB[1] : 0.0
        let maskB = process.hasOrangeMask && stock.orangeMaskRGB.count == 3 ? stock.orangeMaskRGB[2] : 0.0

        let dMin = stock.characteristicCurve.dMin
        let dMax = max(dMin + 0.25, stock.characteristicCurve.dMax)
        let span = dMax - dMin

        let gainR = scanner.channelGainRGB.count == 3 ? Float(scanner.channelGainRGB[0]) : 1.0
        let gainG = scanner.channelGainRGB.count == 3 ? Float(scanner.channelGainRGB[1]) : 1.0
        let gainB = scanner.channelGainRGB.count == 3 ? Float(scanner.channelGainRGB[2]) : 1.0

        let densOffset = Float(adjustments.density) * 0.012
        let warmthShift = Float(scanner.warmth + adjustments.warmth * 0.0035)
        let blackPt = Float(scanner.blackPoint + adjustments.blackPoint * 0.0035)
        let whitePt = max(blackPt + 0.2, Float(scanner.whitePoint))
        let contrast = Float(scanner.contrast)
        let sat = Float(scanner.saturation)
        let shadowLift = Float(scanner.shadowLift)
        let rolloff = Float(scanner.highlightRolloff)

        let pushGrainScale = Float(max(0.6, 1.0 + max(0.0, negative.manifest.pushPullStops) * process.pushPullGrainMultiplierPerStop))
        // Clean 0..100% scale anchored at default 35% == 1.0x stock grain
        let grainScale = Float(adjustments.grainStrengthPercent / 100.0) * 2.85 * pushGrainScale

        for y in 0..<h {
            for x in 0..<w {
                let i = y * w + x
                let idx = i * 3

                let rawR = Double(negative.densityPixels[idx]) - maskR
                let rawG = Double(negative.densityPixels[idx + 1]) - maskG
                let rawB = Double(negative.densityPixels[idx + 2]) - maskB

                // Normalized perceptual print tone [0, 1] (middle grey logE=0 sits near ~0.50 perceptual!)
                var r: Float
                var g: Float
                var b: Float
                if negative.manifest.isReversalPositive {
                    r = Float(1.0 - (rawR - dMin) / span)
                    g = Float(1.0 - (rawG - dMin) / span)
                    b = Float(1.0 - (rawB - dMin) / span)
                } else {
                    r = Float((rawR - dMin) / span)
                    g = Float((rawG - dMin) / span)
                    b = Float((rawB - dMin) / span)
                }

                func shape(_ v: Float, gain: Float, wShift: Float) -> Float {
                    var t = (v - blackPt) / (whitePt - blackPt)
                    t = (t - 0.5) * contrast + 0.5 + densOffset + shadowLift * (1.0 - max(0, min(1, t)))
                    t = (t + wShift) * gain
                    return ColorMath.softHighlightRolloff(max(0.0, t), strength: rolloff)
                }

                r = shape(r, gain: gainR, wShift: warmthShift)
                g = shape(g, gain: gainG, wShift: Float(scanner.tint) * 0.5)
                b = shape(b, gain: gainB, wShift: -warmthShift)

                if negative.manifest.isMonochrome {
                    let luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
                    r = luma; g = luma; b = luma
                } else {
                    let luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
                    r = luma + (r - luma) * sat
                    g = luma + (g - luma) * sat
                    b = luma + (b - luma) * sat
                }

                // Apply deterministic seeded grain in perceptual print tone space (tapers to 0 at black/white)
                let lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
                let gDelta = SeededGrainEngine.sampleDelta(
                    x: x, y: y,
                    luminance: lum,
                    params: stock.grain,
                    seed: seed,
                    strengthScale: grainScale,
                    isMonochrome: negative.manifest.isMonochrome
                )
                let sr = max(0, min(1, r + gDelta.r))
                let sg = max(0, min(1, g + gDelta.g))
                let sb = max(0, min(1, b + gDelta.b))

                if encodeSRGB {
                    // Already perceptual sRGB-like tone from optical density
                    out[idx] = sr
                    out[idx + 1] = sg
                    out[idx + 2] = sb
                } else {
                    // Convert perceptual tone back to true scene-referred linear sRGB for 16-bit linear TIFF export
                    out[idx] = ColorMath.sRGBToLinear(sr)
                    out[idx + 1] = ColorMath.sRGBToLinear(sg)
                    out[idx + 2] = ColorMath.sRGBToLinear(sb)
                }
            }
        }
        return out
    }

    /// Renders an honest Beer-Lambert transmission light-table view directly from `.rfneg` density values.
    /// Uses a single uniform preview gamma scalar so C-41 orange mask (`maskB > maskG > maskR`) visibly reads warm orange.
    public static func renderNegativeLightTable(negative: RFNegNegative, encodeSRGB: Bool = true) -> [Float] {
        let count = negative.manifest.width * negative.manifest.height
        var out = [Float](repeating: 0, count: count * 3)
        let previewScale = 0.45
        for i in 0..<count {
            let idx = i * 3
            let tr = min(1.0, max(0.0, Float(pow(10.0, -Double(max(0, negative.densityPixels[idx])) * previewScale))))
            let tg = min(1.0, max(0.0, Float(pow(10.0, -Double(max(0, negative.densityPixels[idx + 1])) * previewScale))))
            let tb = min(1.0, max(0.0, Float(pow(10.0, -Double(max(0, negative.densityPixels[idx + 2])) * previewScale))))
            if encodeSRGB {
                out[idx] = ColorMath.linearToSRGB(tr)
                out[idx + 1] = ColorMath.linearToSRGB(tg)
                out[idx + 2] = ColorMath.linearToSRGB(tb)
            } else {
                out[idx] = tr; out[idx + 1] = tg; out[idx + 2] = tb
            }
        }
        return out
    }

    public static func makeExportManifest(
        negative: RFNegNegative,
        stock: FilmStockProfile,
        scanner: ScannerProfile,
        adjustments: ScanAdjustments,
        exportedAtISO8601: String
    ) -> ExportProvenanceManifest {
        ExportProvenanceManifest(
            generator: "REALFILM 0.1.0",
            exportedAtISO8601: exportedAtISO8601,
            frameId: negative.manifest.frameId,
            stockId: stock.id,
            stockName: stock.name,
            stockProvenance: stock.provenance,
            processId: negative.manifest.processId,
            pushPullStops: negative.manifest.pushPullStops,
            scannerId: scanner.id,
            scannerName: scanner.name,
            scannerHardwareInspiredNotCalibrated: scanner.hardwareInspiredNotCalibrated,
            grainSeedHex: negative.manifest.grainSeedHex,
            grainModelVersion: negative.manifest.grainModelVersion,
            rfnegRasterSHA256: negative.manifest.rasterSHA256,
            originalDNGPreserved: negative.manifest.originalDNGSHA256 != nil,
            originalDNGSHA256: negative.manifest.originalDNGSHA256,
            scanAdjustments: adjustments
        )
    }
}
