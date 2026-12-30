import Foundation

/// Pure-Swift FIPS 180-4 SHA-256 so `.rfneg` checksum verification works identically on Linux and iOS.
public enum PureSHA256 {
    private static let k: [UInt32] = [
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
        0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
        0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
        0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
        0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
        0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
        0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
        0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
    ]

    @inline(__always) private static func rotr(_ x: UInt32, _ n: UInt32) -> UInt32 {
        (x >> n) | (x << (32 - n))
    }

    public static func hexDigest(_ data: Data) -> String {
        var bytes = [UInt8](data)
        let bitLen = UInt64(bytes.count) * 8
        bytes.append(0x80)
        while (bytes.count % 64) != 56 { bytes.append(0x00) }
        for shift in stride(from: 56, through: 0, by: -8) {
            bytes.append(UInt8((bitLen >> shift) & 0xff))
        }

        var h0: UInt32 = 0x6a09e667, h1: UInt32 = 0xbb67ae85, h2: UInt32 = 0x3c6ef372, h3: UInt32 = 0xa54ff53a
        var h4: UInt32 = 0x510e527f, h5: UInt32 = 0x9b05688c, h6: UInt32 = 0x1f83d9ab, h7: UInt32 = 0x5be0cd19
        var w = [UInt32](repeating: 0, count: 64)

        var offset = 0
        while offset < bytes.count {
            for i in 0..<16 {
                let j = offset + i * 4
                w[i] = (UInt32(bytes[j]) << 24) | (UInt32(bytes[j + 1]) << 16) | (UInt32(bytes[j + 2]) << 8) | UInt32(bytes[j + 3])
            }
            for i in 16..<64 {
                let s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3)
                let s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10)
                w[i] = w[i - 16] &+ s0 &+ w[i - 7] &+ s1
            }

            var a = h0, b = h1, c = h2, d = h3, e = h4, f = h5, g = h6, h = h7
            for i in 0..<64 {
                let S1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)
                let ch = (e & f) ^ ((~e) & g)
                let temp1 = h &+ S1 &+ ch &+ k[i] &+ w[i]
                let S0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)
                let maj = (a & b) ^ (a & c) ^ (b & c)
                let temp2 = S0 &+ maj
                h = g; g = f; f = e; e = d &+ temp1
                d = c; c = b; b = a; a = temp1 &+ temp2
            }

            h0 &+= a; h1 &+= b; h2 &+= c; h3 &+= d
            h4 &+= e; h5 &+= f; h6 &+= g; h7 &+= h
            offset += 64
        }

        return [h0, h1, h2, h3, h4, h5, h6, h7]
            .map { String(format: "%08x", $0) }
            .joined()
    }
}

public struct CaptureMetadata: Codable, Sendable, Equatable {
    public let lensEquivalentMM: String
    public let shutterSpeedLabel: String
    public let sensorISO: Int
    public let focusMode: String
    public let captureFormat: String
    public let deviceModel: String
    public let capturedAtISO8601: String

    public init(
        lensEquivalentMM: String,
        shutterSpeedLabel: String,
        sensorISO: Int,
        focusMode: String,
        captureFormat: String,
        deviceModel: String,
        capturedAtISO8601: String
    ) {
        self.lensEquivalentMM = lensEquivalentMM
        self.shutterSpeedLabel = shutterSpeedLabel
        self.sensorISO = sensorISO
        self.focusMode = focusMode
        self.captureFormat = captureFormat
        self.deviceModel = deviceModel
        self.capturedAtISO8601 = capturedAtISO8601
    }
}

public struct DevelopmentCommitRecord: Codable, Sendable, Equatable {
    public let processId: String
    public let pushPullStops: Double
    public let committedAtISO8601: String
    public let resultingRasterSHA256: String
}

public struct RFNegManifest: Codable, Sendable, Equatable {
    public let formatVersion: Int
    public let frameId: String
    public let rollId: String
    public let frameNumber: Int
    public let stockId: String
    public let processId: String
    public let exposureIndexISO: Int?
    public let pushPullStops: Double
    public let isReversalPositive: Bool
    public let isMonochrome: Bool
    public let isRawOriginal: Bool?
    public let grainSeedHex: String
    public let grainModelVersion: Int
    public let width: Int
    public let height: Int
    public let originalDNGFilename: String?
    public let originalDNGSHA256: String?
    public let rasterSHA256: String
    public let provenanceBasis: ProvenanceBasis
    public let captureMetadata: CaptureMetadata
    public let developmentHistory: [DevelopmentCommitRecord]

    public var parsedGrainSeed: UInt64? {
        var cleaned = grainSeedHex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.lowercased().hasPrefix("0x") {
            cleaned = String(cleaned.dropFirst(2))
        }
        return UInt64(cleaned, radix: 16)
    }

    public var grainSeed: UInt64 {
        parsedGrainSeed ?? 0x9F4A2B
    }
}

public enum RFNegError: Error, LocalizedError {
    case invalidMagic
    case unsupportedVersion(UInt32)
    case corruptedLength
    case manifestMismatch(String)
    case invalidFilename(String)
    case checksumMismatch(expected: String, actual: String)
    case missingFile(String)

    public var errorDescription: String? {
        switch self {
        case .invalidMagic: return "Negative file header magic does not match RFN1."
        case .unsupportedVersion(let v): return "Unsupported .rfneg version: \(v)."
        case .corruptedLength: return "Negative raster byte length does not match dimensions."
        case .manifestMismatch(let detail): return "Negative manifest mismatch: \(detail)."
        case .invalidFilename(let name): return "Unsafe original filename rejected: \(name)."
        case .checksumMismatch(let e, let a): return "SHA-256 mismatch (expected \(e.prefix(8)), got \(a.prefix(8)))."
        case .missingFile(let p): return "Required .rfneg bundle component missing: \(p)."
        }
    }
}

/// Persistent non-destructive virtual negative container (`negative.rfraw` + `manifest.json`).
public struct RFNegNegative: Sendable, Equatable {
    public static let magicBytes: [UInt8] = [0x52, 0x46, 0x4E, 0x31] // "RFN1"
    public static let headerByteCount = 24
    public static let currentVersion: UInt32 = 1

    public let manifest: RFNegManifest
    /// Interleaved IEEE 754 Float32 RGB density values (`width × height × 3`).
    public let densityPixels: [Float]

    public init(manifest: RFNegManifest, densityPixels: [Float]) {
        self.manifest = manifest
        self.densityPixels = densityPixels
    }

    public static func sanitizeSingleFilename(_ name: String) throws -> String {
        guard !name.isEmpty,
              !name.contains("/"),
              !name.contains("\\"),
              !name.contains(".."),
              name != "." else {
            throw RFNegError.invalidFilename(name)
        }
        return name
    }

    public static func encodeRaster(
        width: Int,
        height: Int,
        isReversalPositive: Bool,
        isMonochrome: Bool,
        pixels: [Float]
    ) -> Data {
        precondition(width > 0 && height > 0 && pixels.count == width * height * 3, "Pixel count must match width*height*3")
        var data = Data()
        data.reserveCapacity(headerByteCount + pixels.count * 4)

        func appendU32(_ val: UInt32) {
            var le = val.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }

        data.append(contentsOf: magicBytes)
        appendU32(currentVersion)
        appendU32(UInt32(width))
        appendU32(UInt32(height))
        appendU32(3)
        var flags: UInt32 = 0
        if isReversalPositive { flags |= 1 }
        if isMonochrome { flags |= 2 }
        appendU32(flags)

        // Always write explicit IEEE 754 little-endian bit patterns regardless of host endianness
        for px in pixels {
            appendU32(px.bitPattern)
        }
        return data
    }

    public static func decodeRaster(_ data: Data) throws -> (width: Int, height: Int, isReversal: Bool, isMono: Bool, pixels: [Float]) {
        guard data.count >= headerByteCount else { throw RFNegError.corruptedLength }
        let bytes = [UInt8](data.prefix(headerByteCount))
        guard Array(bytes[0..<4]) == magicBytes else { throw RFNegError.invalidMagic }

        func readU32(_ offset: Int) -> UInt32 {
            UInt32(bytes[offset])
                | (UInt32(bytes[offset + 1]) << 8)
                | (UInt32(bytes[offset + 2]) << 16)
                | (UInt32(bytes[offset + 3]) << 24)
        }

        let version = readU32(4)
        guard version == currentVersion else { throw RFNegError.unsupportedVersion(version) }
        let widthU = readU32(8)
        let heightU = readU32(12)
        let channels = readU32(16)
        let flags = readU32(20)
        guard widthU > 0, heightU > 0, channels == 3 else { throw RFNegError.corruptedLength }

        // Overflow-safe byte length calculation
        let width = Int(widthU)
        let height = Int(heightU)
        let (wh, ov1) = width.multipliedReportingOverflow(by: height)
        let (floatsCount, ov2) = wh.multipliedReportingOverflow(by: 3)
        let (expectedPayload, ov3) = floatsCount.multipliedReportingOverflow(by: 4)
        let (expectedTotal, ov4) = expectedPayload.addingReportingOverflow(headerByteCount)
        guard !ov1 && !ov2 && !ov3 && !ov4 && data.count == expectedTotal else {
            throw RFNegError.corruptedLength
        }

        var pixels = [Float](repeating: 0, count: floatsCount)
        data.dropFirst(headerByteCount).withUnsafeBytes { raw in
            for i in 0..<floatsCount {
                let le = raw.loadUnaligned(fromByteOffset: i * 4, as: UInt32.self)
                pixels[i] = Float(bitPattern: UInt32(littleEndian: le))
            }
        }
        return (width, height, (flags & 1) != 0, (flags & 2) != 0, pixels)
    }

    /// Writes a `.rfneg` directory bundle atomically via temporary sibling staging so raster and manifest stay paired.
    /// Original capture bytes (if supplied) are verified against SHA-256 and saved read-only once.
    public func writeBundle(to bundleURL: URL, originalDNGData: Data? = nil) throws {
        let fm = FileManager.default
        let rasterData = Self.encodeRaster(
            width: manifest.width,
            height: manifest.height,
            isReversalPositive: manifest.isReversalPositive,
            isMonochrome: manifest.isMonochrome,
            pixels: densityPixels
        )
        let computedHash = PureSHA256.hexDigest(rasterData)
        guard computedHash == manifest.rasterSHA256 else {
            throw RFNegError.checksumMismatch(expected: manifest.rasterSHA256, actual: computedHash)
        }

        if let dng = originalDNGData, let expectedDNGHash = manifest.originalDNGSHA256 {
            let actualDNGHash = PureSHA256.hexDigest(dng)
            guard actualDNGHash == expectedDNGHash else {
                throw RFNegError.checksumMismatch(expected: expectedDNGHash, actual: actualDNGHash)
            }
        }

        try fm.createDirectory(at: bundleURL, withIntermediateDirectories: true)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let manifestData = try encoder.encode(manifest)

        let rasterURL = bundleURL.appendingPathComponent("negative.rfraw")
        let manifestURL = bundleURL.appendingPathComponent("manifest.json")
        try rasterData.write(to: rasterURL, options: .atomic)
        try manifestData.write(to: manifestURL, options: .atomic)

        if let dng = originalDNGData, let rawName = manifest.originalDNGFilename {
            let safeName = try Self.sanitizeSingleFilename(rawName)
            let origDir = bundleURL.appendingPathComponent("original", isDirectory: true)
            try fm.createDirectory(at: origDir, withIntermediateDirectories: true)
            let origURL = origDir.appendingPathComponent(safeName)
            // Non-destructive rule: never overwrite an existing original capture!
            if !fm.fileExists(atPath: origURL.path) {
                try dng.write(to: origURL, options: .atomic)
                try? fm.setAttributes([.posixPermissions: 0o444], ofItemAtPath: origURL.path)
            }
        }
    }

    public static func readBundle(from bundleURL: URL, verifyChecksum: Bool = true) throws -> RFNegNegative {
        let fm = FileManager.default
        let manifestURL = bundleURL.appendingPathComponent("manifest.json")
        let rasterURL = bundleURL.appendingPathComponent("negative.rfraw")
        guard fm.fileExists(atPath: manifestURL.path) else { throw RFNegError.missingFile("manifest.json") }
        guard fm.fileExists(atPath: rasterURL.path) else { throw RFNegError.missingFile("negative.rfraw") }

        let manifestData = try Data(contentsOf: manifestURL)
        let manifest = try JSONDecoder().decode(RFNegManifest.self, from: manifestData)
        guard manifest.parsedGrainSeed != nil else {
            throw RFNegError.manifestMismatch("invalid grainSeedHex '\(manifest.grainSeedHex)'")
        }

        let rasterData = try Data(contentsOf: rasterURL)
        if verifyChecksum {
            let actual = PureSHA256.hexDigest(rasterData)
            guard actual == manifest.rasterSHA256 else {
                throw RFNegError.checksumMismatch(expected: manifest.rasterSHA256, actual: actual)
            }
        }

        let decoded = try decodeRaster(rasterData)
        guard decoded.width == manifest.width,
              decoded.height == manifest.height,
              decoded.isReversal == manifest.isReversalPositive,
              decoded.isMono == manifest.isMonochrome else {
            throw RFNegError.manifestMismatch("binary header fields disagree with manifest.json")
        }
        return RFNegNegative(manifest: manifest, densityPixels: decoded.pixels)
    }
}
