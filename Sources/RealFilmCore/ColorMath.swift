import Foundation
#if canImport(Glibc)
import Glibc
#elseif canImport(Darwin)
import Darwin
#endif

/// Scene-referred linear RGB sample. Values are >= 0.0 and may exceed 1.0 (HDR/EDR headroom).
public struct LinearRGB: Equatable, Sendable {
    public var r: Float
    public var g: Float
    public var b: Float

    public init(_ r: Float, _ g: Float, _ b: Float) {
        self.r = r
        self.g = g
        self.b = b
    }

    @inline(__always)
    public var luminance: Float {
        0.2126 * r + 0.7152 * g + 0.0722 * b
    }

    @inline(__always)
    public func clamped(min lo: Float = 0.0, max hi: Float = 1.0) -> LinearRGB {
        LinearRGB(
            Swift.min(Swift.max(r, lo), hi),
            Swift.min(Swift.max(g, lo), hi),
            Swift.min(Swift.max(b, lo), hi)
        )
    }
}

/// Core pure math functions for scene-referred linear film simulation.
public enum ColorMath {
    /// Middle-grey exposure anchor in linear scene-referred units.
    public static let middleGreyLinear: Float = 0.18

    /// Applies a 3x3 spectral/emulsion sensitivity matrix to a linear RGB triplet.
    @inline(__always)
    public static func applyMatrix(_ m: [[Double]], to c: LinearRGB) -> LinearRGB {
        guard m.count == 3, m[0].count == 3, m[1].count == 3, m[2].count == 3 else {
            return c
        }
        let rf = Float(m[0][0]) * c.r + Float(m[0][1]) * c.g + Float(m[0][2]) * c.b
        let gf = Float(m[1][0]) * c.r + Float(m[1][1]) * c.g + Float(m[1][2]) * c.b
        let bf = Float(m[2][0]) * c.r + Float(m[2][1]) * c.g + Float(m[2][2]) * c.b
        return LinearRGB(max(0, rf.isFinite ? rf : 0), max(0, gf.isFinite ? gf : 0), max(0, bf.isFinite ? bf : 0))
    }

    /// Converts linear scene-referred light intensity to log10 relative exposure around 18% grey.
    @inline(__always)
    public static func linearToLogExposure(_ linearValue: Float, exposureOffsetStops: Float = 0.0) -> Double {
        let finiteVal = linearValue.isFinite ? Double(linearValue) : 0.0
        let safe = max(finiteVal, 1.0e-6)
        let scaled = safe * pow(2.0, Double(exposureOffsetStops))
        return log10(scaled / Double(middleGreyLinear))
    }

    /// Piecewise linear interpolation over sorted [logE, density] H&D curve points.
    /// Clamps cleanly outside curve domain endpoints.
    public static func interpolateCurve(_ points: [[Double]], logE: Double) -> Double {
        guard let first = points.first, let last = points.last, first.count == 2, last.count == 2 else {
            return max(0.0, logE)
        }
        if logE <= first[0] { return first[1] }
        if logE >= last[0] { return last[1] }
        for i in 0..<(points.count - 1) {
            let p0 = points[i]
            let p1 = points[i + 1]
            if logE >= p0[0] && logE <= p1[0] {
                let dx = p1[0] - p0[0]
                if abs(dx) < 1.0e-9 { return p0[1] }
                let t = (logE - p0[0]) / dx
                return p0[1] + t * (p1[1] - p0[1])
            }
        }
        return last[1]
    }

    /// Applies chemical Push/Pull contrast slope scaling and slight base-fog rise without double-counting exposure offset.
    @inline(__always)
    public static func applyPushPull(
        density: Double,
        curveMin: Double,
        curveMax: Double,
        pushPullStops: Double,
        contrastPerStop: Double,
        densityPerStop: Double,
        isReversal: Bool
    ) -> Double {
        let mid = (curveMin + curveMax) * 0.5
        let slopeScale = max(0.60, 1.0 + pushPullStops * contrastPerStop)
        // Base+fog rise only on positive push (small, physically grounded ~0.04 D/stop)
        let baseFogShift = pushPullStops > 0 ? pushPullStops * (isReversal ? -0.02 : 0.04) : 0.0
        _ = densityPerStop // reserved for extended push/pull sensitometry curve tables
        let adjusted = mid + (density - mid) * slopeScale + baseFogShift
        return max(0.0, adjusted)
    }

    /// Asymptotic highlight shoulder rolloff mapping [knee, ∞) -> [knee, 1.0) cleanly with zero premature hard clip.
    @inline(__always)
    public static func softHighlightRolloff(_ x: Float, strength: Float) -> Float {
        guard x.isFinite else { return 0 }
        let knee: Float = 0.65
        guard strength > 0, x > knee else { return max(0, min(1, x)) }
        let over = x - knee
        let span: Float = 1.0 - knee
        let compressed = (span * over) / (span + over * (1.0 + strength))
        return min(1.0, knee + compressed)
    }

    /// Linear to sRGB transfer function (used ONLY at final display/JPEG output stage).
    @inline(__always)
    public static func linearToSRGB(_ v: Float) -> Float {
        guard v.isFinite else { return 0 }
        let c = max(0.0, min(1.0, v))
        if c <= 0.0031308 { return c * 12.92 }
        return 1.055 * pow(c, 1.0 / 2.4) - 0.055
    }

    /// sRGB to linear transfer function (used when importing non-RAW test fixtures only).
    @inline(__always)
    public static func sRGBToLinear(_ v: Float) -> Float {
        guard v.isFinite else { return 0 }
        let c = max(0.0, min(1.0, v))
        if c <= 0.04045 { return c / 12.92 }
        return pow((c + 0.055) / 1.055, 2.4)
    }
}
