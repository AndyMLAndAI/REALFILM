import XCTest
@testable import RealFilmCore

final class GrainDeterminismTests: XCTestCase {
    func testDeterministicSameSeedDifferentOtherSeed() throws {
        let catalog = try ProfileCatalog.loadBundled()
        let gold = try XCTUnwrap(catalog.stock(id: "kodak_gold_200"))
        let p1 = SeededGrainEngine.renderPreviewPatch(width: 24, height: 24, params: gold.grain, seed: 0x9F4A2B)
        let p2 = SeededGrainEngine.renderPreviewPatch(width: 24, height: 24, params: gold.grain, seed: 0x9F4A2B)
        let p3 = SeededGrainEngine.renderPreviewPatch(width: 24, height: 24, params: gold.grain, seed: 0x123456)
        XCTAssertEqual(p1, p2)
        XCTAssertNotEqual(p1, p3)
    }

    func testMidtoneGrainStrongerThanClippedHighlight() {
        let mid = SeededGrainEngine.densityEnvelope(luminance: 0.42, shadowBias: 0.35, highlightRolloff: 0.65)
        let hi = SeededGrainEngine.densityEnvelope(luminance: 0.99, shadowBias: 0.35, highlightRolloff: 0.65)
        XCTAssertGreaterThan(mid, hi * 2.5)
    }
}
