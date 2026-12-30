import Foundation

/// Explicit calibration provenance label carried by every stock, process, scanner, and preset.
public enum ProvenanceBasis: String, Codable, Sendable, CaseIterable {
    case manufacturerPublished = "manufacturer_published"
    case experimentallyMeasured = "experimentally_measured"
    case estimatedFromPublishedGraphs = "estimated_from_published_graphs"
    case artisticallyTuned = "artistically_tuned"

    public var shortLabel: String {
        switch self {
        case .manufacturerPublished: return "Manufacturer sheet"
        case .experimentallyMeasured: return "Measured"
        case .estimatedFromPublishedGraphs: return "Estimated from graphs"
        case .artisticallyTuned: return "Artistically tuned"
        }
    }

    public var isCalibratedOrMeasured: Bool {
        self == .experimentallyMeasured
    }
}

public enum AvailabilityStatus: String, Codable, Sendable, CaseIterable {
    case active = "active"
    case legacyDiscontinued = "legacy_discontinued"
    case reformulated = "reformulated"

    public var displayLabel: String {
        switch self {
        case .active: return "Active"
        case .legacyDiscontinued: return "Legacy · Discontinued"
        case .reformulated: return "Reformulated"
        }
    }
}

public enum FilmCategory: String, Codable, Sendable, CaseIterable {
    case colorNegative = "color_negative"
    case colorReversal = "color_reversal"
    case bwNegative = "bw_negative"

    public var displayLabel: String {
        switch self {
        case .colorNegative: return "Colour negative"
        case .colorReversal: return "Colour reversal"
        case .bwNegative: return "B&W negative"
        }
    }
}
