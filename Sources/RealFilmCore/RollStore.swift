import Foundation

public enum RollStatus: String, Codable, Sendable, CaseIterable {
    case loaded = "loaded"
    case undeveloped = "undeveloped"
    case archived = "archived"

    public var displayLabel: String {
        switch self {
        case .loaded: return "Loaded"
        case .undeveloped: return "Undeveloped"
        case .archived: return "Archived"
        }
    }
}

public struct FrameRecord: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let frameNumber: Int
    public let frameLabel: String
    public let rfnegRelativePath: String
    public var stockId: String
    public var processId: String
    public var pushPullStops: Double
    public let grainSeedHex: String
    public var lastScannerId: String
    public let capturedAtISO8601: String
    public let exposureSummary: String
    public let originalDNGPreserved: Bool

    public init(
        id: String,
        frameNumber: Int,
        frameLabel: String,
        rfnegRelativePath: String,
        stockId: String,
        processId: String,
        pushPullStops: Double,
        grainSeedHex: String,
        lastScannerId: String,
        capturedAtISO8601: String,
        exposureSummary: String,
        originalDNGPreserved: Bool
    ) {
        self.id = id
        self.frameNumber = frameNumber
        self.frameLabel = frameLabel
        self.rfnegRelativePath = rfnegRelativePath
        self.stockId = stockId
        self.processId = processId
        self.pushPullStops = pushPullStops
        self.grainSeedHex = grainSeedHex
        self.lastScannerId = lastScannerId
        self.capturedAtISO8601 = capturedAtISO8601
        self.exposureSummary = exposureSummary
        self.originalDNGPreserved = originalDNGPreserved
    }
}

public struct RollRecord: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let number: Int
    public var stockId: String
    public var processId: String
    public var exposureIndex: Int
    public let frameCapacity: Int
    public var status: RollStatus
    public let createdAtISO8601: String
    public var frames: [FrameRecord]

    public init(
        id: String,
        number: Int,
        stockId: String,
        processId: String,
        exposureIndex: Int,
        frameCapacity: Int = 36,
        status: RollStatus = .loaded,
        createdAtISO8601: String,
        frames: [FrameRecord] = []
    ) {
        self.id = id
        self.number = number
        self.stockId = stockId
        self.processId = processId
        self.exposureIndex = exposureIndex
        self.frameCapacity = frameCapacity
        self.status = status
        self.createdAtISO8601 = createdAtISO8601
        self.frames = frames
    }

    public var nextFrameNumber: Int {
        min(frameCapacity, frames.count + 1)
    }

    public var isFull: Bool {
        frames.count >= frameCapacity
    }

    public var title: String {
        String(format: "Roll %03d", number)
    }
}

public enum RollPersistence {
    public static func save(_ rolls: [RollRecord], to url: URL) throws {
        let dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        try enc.encode(rolls).write(to: url, options: .atomic)
    }

    public static func load(from url: URL) throws -> [RollRecord] {
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode([RollRecord].self, from: data)
    }
}
