import XCTest
@testable import RealFilmCore

final class PipelineTests: XCTestCase {
    func testEndToEndGold200AndVelvia50() throws {
        let catalog = try ProfileCatalog.loadBundled()
        let gold = try XCTUnwrap(catalog.stock(id: "kodak_gold_200"))
        let c41 = try XCTUnwrap(catalog.process(id: "c41"))
        let velvia = try XCTUnwrap(catalog.stock(id: "fujifilm_velvia_50"))
        let e6 = try XCTUnwrap(catalog.process(id: "e6"))
        let hs = try XCTUnwrap(catalog.scanner(id: "hs1800_inspired"))
        let sp = try XCTUnwrap(catalog.scanner(id: "sp3000_inspired"))

        let w = 12, h = 8
        var scene = [Float](repeating: 0, count: w * h * 3)
        for y in 0..<h {
            for x in 0..<w {
                let v = Float(x) / Float(w - 1) * 0.9 + 0.02
                let idx = (y * w + x) * 3
                scene[idx] = v; scene[idx + 1] = v; scene[idx + 2] = v
            }
        }
        let meta = CaptureMetadata(
            lensEquivalentMM: "24mm", shutterSpeedLabel: "1/500", sensorISO: 100,
            focusMode: "AF", captureFormat: "DNG", deviceModel: "Test", capturedAtISO8601: "2026-12-30T00:00:00Z"
        )

        // Gold 200 (C-41 negative)
        let negGold = FilmPipeline.develop(
            latent: FilmPipeline.expose(linearRGB: scene, width: w, height: h, stock: gold),
            stock: gold, process: c41, pushPullStops: 0, grainSeed: 777,
            frameId: "G1", rollId: "R1", frameNumber: 1, captureMetadata: meta
        )
        let hashBefore = negGold.manifest.rasterSHA256
        let scan1 = FilmPipeline.scan(negative: negGold, stock: gold, process: c41, scanner: hs)
        let scan2 = FilmPipeline.scan(negative: negGold, stock: gold, process: c41, scanner: sp)
        XCTAssertEqual(negGold.manifest.rasterSHA256, hashBefore, "Scanning must never mutate .rfneg")
        XCTAssertNotEqual(scan1, scan2, "Different scanner profiles must alter scan output")

        // Verify highlights stay brighter than shadows after scanning both negative and reversal stocks
        XCTAssertGreaterThan(scan1[(w - 1) * 3], scan1[0])

        let negVelvia = FilmPipeline.develop(
            latent: FilmPipeline.expose(linearRGB: scene, width: w, height: h, stock: velvia),
            stock: velvia, process: e6, pushPullStops: 0, grainSeed: 777,
            frameId: "V1", rollId: "R2", frameNumber: 1, captureMetadata: meta
        )
        let scanV = FilmPipeline.scan(negative: negVelvia, stock: velvia, process: e6, scanner: hs)
        XCTAssertGreaterThan(scanV[(w - 1) * 3], scanV[0], "E-6 positive reversal must preserve bright > dark polarity")

        // EI sign check: rating Gold 200 at EI 800 MUST deliver LESS exposure than EI 200
        let exp200 = FilmPipeline.expose(linearRGB: [0.2, 0.2, 0.2], width: 1, height: 1, stock: gold, exposureIndexISO: 200)
        let exp800 = FilmPipeline.expose(linearRGB: [0.2, 0.2, 0.2], width: 1, height: 1, stock: gold, exposureIndexISO: 800)
        XCTAssertEqual(exp800.linearPixels[0] / exp200.linearPixels[0], 0.25, accuracy: 1.0e-4)

        // Development history must append instead of wiping
        let negPush = FilmPipeline.develop(
            latent: FilmPipeline.expose(linearRGB: scene, width: w, height: h, stock: gold),
            stock: gold, process: c41, pushPullStops: 1, grainSeed: 777,
            frameId: "G1", rollId: "R1", frameNumber: 1, captureMetadata: meta,
            priorHistory: negGold.manifest.developmentHistory
        )
        XCTAssertEqual(negPush.manifest.developmentHistory.count, 2)
    }

    func testC41OrangeMaskRendersWarmOrangeInLightTable() throws {
        let catalog = try ProfileCatalog.loadBundled()
        let gold = try XCTUnwrap(catalog.stock(id: "kodak_gold_200"))
        let c41 = try XCTUnwrap(catalog.process(id: "c41"))
        let meta = CaptureMetadata(
            lensEquivalentMM: "24mm", shutterSpeedLabel: "1/250", sensorISO: 100,
            focusMode: "AF", captureFormat: "DNG", deviceModel: "Test", capturedAtISO8601: "2026-12-30T00:00:00Z"
        )
        let neg = FilmPipeline.develop(
            latent: FilmPipeline.expose(linearRGB: [0.02, 0.02, 0.02], width: 1, height: 1, stock: gold),
            stock: gold, process: c41, pushPullStops: 0, grainSeed: 1,
            frameId: "M1", rollId: "R1", frameNumber: 1, captureMetadata: meta
        )
        let rgb = FilmPipeline.renderNegativeLightTable(negative: neg, encodeSRGB: true)
        XCTAssertGreaterThan(rgb[0], rgb[1], "Red transmission must exceed green for orange mask")
        XCTAssertGreaterThan(rgb[1], rgb[2], "Green transmission must exceed blue for orange mask")
    }
}
