import Foundation
#if canImport(Glibc)
import Glibc
#elseif canImport(Darwin)
import Darwin
#endif

/// Deterministic SplitMix64 generator for reproducible film grain across Linux, macOS, and iOS.
public struct SplitMix64: Sendable {
    private var state: UInt64

    public init(seed: UInt64) {
        self.state = seed
    }

    @inline(__always)
    public mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z &>> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z &>> 27)) &* 0x94D049BB133111EB
        return z ^ (z &>> 31)
    }

    @inline(__always)
    public mutating func nextSignedUnit() -> Float {
        let bits = next() >> 40
        return Float(bits) / Float(1 << 23) - 1.0
    }
}

/// Spatially correlated, density-dependent, deterministic seeded grain engine.
/// Produces clumped dye-cloud / silver-halide micro-structure rather than flat Gaussian noise.
public enum SeededGrainEngine {
    public static let currentModelVersion = 1

    @inline(__always)
    private static func latticeNoise(ix: Int, iy: Int, seed: UInt64) -> Float {
        var h = seed ^ (UInt64(bitPattern: Int64(ix)) &* 0x9E3779B97F4A7C15)
        h ^= UInt64(bitPattern: Int64(iy)) &* 0xC2B2AE3D27D4EB4F
        h = (h ^ (h &>> 30)) &* 0xBF58476D1CE4E5B9
        h = (h ^ (h &>> 27)) &* 0x94D049BB133111EB
        h = h ^ (h &>> 31)
        return Float(h >> 40) / Float(1 << 23) - 1.0
    }

    @inline(__always)
    private static func smoothClumpNoise(x: Float, y: Float, seed: UInt64) -> Float {
        guard x.isFinite, y.isFinite else { return 0 }
        let clampedX = max(-1.0e6, min(1.0e6, x))
        let clampedY = max(-1.0e6, min(1.0e6, y))
        let x0 = Int(floor(clampedX))
        let y0 = Int(floor(clampedY))
        let fx = clampedX - Float(x0)
        let fy = clampedY - Float(y0)
        let sx = fx * fx * (3.0 - 2.0 * fx)
        let sy = fy * fy * (3.0 - 2.0 * fy)

        let n00 = latticeNoise(ix: x0, iy: y0, seed: seed)
        let n10 = latticeNoise(ix: x0 + 1, iy: y0, seed: seed)
        let n01 = latticeNoise(ix: x0, iy: y0 + 1, seed: seed)
        let n11 = latticeNoise(ix: x0 + 1, iy: y0 + 1, seed: seed)

        let nx0 = n00 + sx * (n10 - n00)
        let nx1 = n01 + sx * (n11 - n01)
        return nx0 + sy * (nx1 - nx0)
    }

    /// Smooth midtone-peaked envelope normalized to [0, 1] and tapering cleanly to 0 at pure black/white.
    @inline(__always)
    public static func densityEnvelope(luminance: Float, shadowBias: Float, highlightRolloff: Float) -> Float {
        guard luminance.isFinite else { return 0 }
        let l = max(0.0, min(1.0, luminance))
        // Window tapers grain smoothly to 0 at l=0 and l=1 so deep blacks and clipped whites don't lift/bias
        let baseBell = 4.0 * l * (1.0 - l) // peaks at 1.0 when l = 0.5
        let biasTerm = 1.0 + (0.5 - l) * max(0.0, min(1.0, shadowBias)) * 0.65
        let hiSuppress = 1.0 - l * l * max(0.0, min(0.95, highlightRolloff))
        return max(0.0, min(1.0, baseBell * biasTerm * hiSuppress))
    }

    /// Computes deterministic per-pixel grain delta in perceptual/print space with variance-preserving channel correlation.
    public static func sampleDelta(
        x: Int,
        y: Int,
        luminance: Float,
        params: GrainParameters,
        seed: UInt64,
        strengthScale: Float = 1.0,
        isMonochrome: Bool = false
    ) -> LinearRGB {
        let s = max(0.0, Float(params.baseStrength) * strengthScale)
        guard s > 1.0e-5 else { return LinearRGB(0, 0, 0) }

        let env = densityEnvelope(
            luminance: luminance,
            shadowBias: Float(params.shadowBias),
            highlightRolloff: Float(params.highlightRolloff)
        )
        let amp = s * env
        guard amp > 1.0e-6 else { return LinearRGB(0, 0, 0) }

        let scale = max(0.6, Float(params.clumpScale))
        let xf = Float(x) / scale
        let yf = Float(y) / scale

        // Coarse clumped dye-cloud + fine micro-crystal lattice (zero pure white noise)
        let coarseShared = smoothClumpNoise(x: xf * 0.52, y: yf * 0.52, seed: seed &+ 101)
        let fineShared = smoothClumpNoise(x: xf * 1.18, y: yf * 1.18, seed: seed &+ 307)
        let shared = coarseShared * 0.62 + fineShared * 0.38

        if isMonochrome {
            let v = shared * amp
            return LinearRGB(v, v, v)
        }

        // Variance-preserving correlation mix: Var(sqrt(c)*S + sqrt(1-c)*I) == c + (1-c) == 1.0
        let corr = max(0.0, min(1.0, Float(params.colorCorrelation)))
        let wShared = sqrt(corr)
        let wIndep = sqrt(1.0 - corr)
        let rInd = smoothClumpNoise(x: xf * 1.05, y: yf * 1.05, seed: seed &+ 911)
        let gInd = smoothClumpNoise(x: xf * 1.09, y: yf * 1.09, seed: seed &+ 1451)
        let bInd = smoothClumpNoise(x: xf * 0.94, y: yf * 0.94, seed: seed &+ 2111)

        return LinearRGB(
            (shared * wShared + rInd * wIndep) * amp,
            (shared * wShared + gInd * wIndep) * amp,
            (shared * wShared + bInd * wIndep) * amp
        )
    }

    public static func renderPreviewPatch(
        width: Int,
        height: Int,
        params: GrainParameters,
        seed: UInt64,
        baseTone: Float = 0.52
    ) -> [Float] {
        var out = [Float](repeating: baseTone, count: width * height)
        for y in 0..<height {
            for x in 0..<width {
                let d = sampleDelta(
                    x: x, y: y,
                    luminance: baseTone,
                    params: params,
                    seed: seed,
                    strengthScale: 2.6,
                    isMonochrome: true
                )
                out[y * width + x] = max(0.0, min(1.0, baseTone + d.r))
            }
        }
        return out
    }
}
