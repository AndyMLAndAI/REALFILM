import Foundation

public struct LatitudeStops: Codable, Sendable, Equatable {
    public let under: Double
    public let over: Double
}

public struct CharacteristicCurves: Codable, Sendable, Equatable {
    public let r: [[Double]]
    public let g: [[Double]]
    public let b: [[Double]]

    public var dMin: Double {
        let all = (r + g + b).compactMap { $0.count == 2 ? $0[1] : nil }
        return all.min() ?? 0.1
    }

    public var dMax: Double {
        let all = (r + g + b).compactMap { $0.count == 2 ? $0[1] : nil }
        return all.max() ?? 2.2
    }
}

public struct GrainParameters: Codable, Sendable, Equatable {
    public let baseStrength: Double
    public let clumpScale: Double
    public let shadowBias: Double
    public let highlightRolloff: Double
    public let colorCorrelation: Double
    public let modelVersion: Int
}

public struct HalationParameters: Codable, Sendable, Equatable {
    public let enabled: Bool
    public let strength: Double
    public let threshold: Double
    public let radius: Double
    public let tintRGB: [Double]
}

/// Data-driven film emulsion profile loaded strictly from JSON.
public struct FilmStockProfile: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let manufacturer: String
    public let category: FilmCategory
    public let processId: String
    public let nominalISO: Int
    public let availability: AvailabilityStatus
    public let lastCheckedDate: String
    public let catalogOrder: Int
    public let isCoreTarget: Bool
    public let isExtra: Bool
    public let provenance: ProvenanceBasis
    public let provenanceNote: String
    public let latitudeStops: LatitudeStops
    public let colorMatrix: [[Double]]
    public let characteristicCurve: CharacteristicCurves
    public let orangeMaskRGB: [Double]
    public let grain: GrainParameters
    public let halation: HalationParameters
    public let swatchHex: String
    public let swatchInkHex: String
    public let notes: String

    public var shortName: String {
        name
            .replacingOccurrences(of: "Kodak ", with: "")
            .replacingOccurrences(of: "Fujifilm ", with: "")
            .replacingOccurrences(of: "Fujicolor ", with: "")
            .replacingOccurrences(of: "Ilford ", with: "")
    }
}

/// Chemical development process definition (strictly separate from stock and scanner).
public struct DevelopmentProcessProfile: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let kind: FilmCategory
    public let standardTempC: Double
    public let standardDurationSec: Int
    public let pushPullContrastPerStop: Double
    public let pushPullDensityPerStop: Double
    public let pushPullGrainMultiplierPerStop: Double
    public let hasOrangeMask: Bool
    public let isReversal: Bool
    public let isMonochrome: Bool
    public let provenance: ProvenanceBasis
    public let provenanceNote: String

    public var formattedDuration: String {
        let m = standardDurationSec / 60
        let s = standardDurationSec % 60
        return String(format: "%d min %02d s", m, s)
    }
}

/// Regenerable scanner profile converting `.rfneg` density into a positive image.
public struct ScannerProfile: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let description: String
    public let hardwareInspiredNotCalibrated: Bool
    public let provenance: ProvenanceBasis
    public let contrast: Double
    public let blackPoint: Double
    public let whitePoint: Double
    public let warmth: Double
    public let tint: Double
    public let saturation: Double
    public let shadowLift: Double
    public let highlightRolloff: Double
    public let channelGainRGB: [Double]
}

/// Digital artistic recipe preset (explicitly NOT a photographic film stock).
public struct ArtisticPresetProfile: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let isFilmStock: Bool
    public let provenance: ProvenanceBasis
    public let label: String
    public let contrast: Double
    public let saturation: Double
    public let warmth: Double
    public let notes: String
}
