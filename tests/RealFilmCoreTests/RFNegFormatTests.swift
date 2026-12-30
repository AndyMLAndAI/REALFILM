import XCTest
import Foundation
@testable import RealFilmCore

final class RFNegFormatTests: XCTestCase {
    func testPureSHA256KnownVector() {
        // FIPS 180-4 test vector for "abc"
        let digest = PureSHA256.hexDigest(Data("abc".utf8))
        XCTAssertEqual(digest, "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }

    func testBundleRoundTripAndTamperDetection() throws {
        let catalog = try ProfileCatalog.loadBundled()
        let gold = try XCTUnwrap(catalog.stock(id: "kodak_gold_200"))
        let c41 = try XCTUnwrap(catalog.process(id: "c41"))

        let w = 8, h = 6
        let linear = [Float](repeating: 0.22, count: w * h * 3)
        let latent = FilmPipeline.expose(linearRGB: linear, width: w, height: h, stock: gold)
        let meta = CaptureMetadata(
            lensEquivalentMM: "48mm", shutterSpeedLabel: "1/250", sensorISO: 100,
            focusMode: "AF", captureFormat: "DNG", deviceModel: "Test", capturedAtISO8601: "2026-12-30T00:00:00Z"
        )
        let neg = FilmPipeline.develop(
            latent: latent, stock: gold, process: c41, pushPullStops: 0,
            grainSeed: 0xABCDEF, frameId: "F01", rollId: "R01", frameNumber: 1,
            captureMetadata: meta, originalDNGFilename: "F01.dng",
            originalDNGSHA256: PureSHA256.hexDigest(Data("raw-dng".utf8))
        )

        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("realfilm_test_\(UUID().uuidString).rfneg")
        defer { try? FileManager.default.removeItem(at: tmp) }

        try neg.writeBundle(to: tmp, originalDNGData: Data("raw-dng".utf8))
        let reloaded = try RFNegNegative.readBundle(from: tmp, verifyChecksum: true)
        XCTAssertEqual(reloaded, neg)

        // Tamper one byte in negative.rfraw -> must reject with checksumMismatch!
        let rasterURL = tmp.appendingPathComponent("negative.rfraw")
        var tampered = try Data(contentsOf: rasterURL)
        tampered[tampered.count - 1] ^= 0xFF
        try tampered.write(to: rasterURL)
        XCTAssertThrowsError(try RFNegNegative.readBundle(from: tmp, verifyChecksum: true))

        // Path traversal filename must be rejected
        XCTAssertThrowsError(try RFNegNegative.sanitizeSingleFilename("../escape.dng"))
        XCTAssertThrowsError(try RFNegNegative.sanitizeSingleFilename("dir/file.dng"))
    }
}
