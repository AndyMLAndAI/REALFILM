import XCTest
import Foundation
@testable import RealFilmCore

final class CatalogIntegrityTests: XCTestCase {
    func testLoadsFullCatalogFromJSON() throws {
        let catalog = try ProfileCatalog.loadBundled()
        XCTAssertEqual(catalog.coreCatalogStocks.count, 17)
        XCTAssertEqual(catalog.extraStocks.count, 1)
        XCTAssertEqual(catalog.processes.count, 4)
        XCTAssertEqual(catalog.scanners.count, 4)
        XCTAssertEqual(catalog.artisticPresets.count, 5)
    }

    func testGold200AndVelvia50Present() throws {
        let catalog = try ProfileCatalog.loadBundled()
        let gold = try XCTUnwrap(catalog.stock(id: "kodak_gold_200"))
        XCTAssertTrue(gold.isCoreTarget)
        XCTAssertEqual(gold.processId, "c41")

        let velvia = try XCTUnwrap(catalog.stock(id: "fujifilm_velvia_50"))
        XCTAssertTrue(velvia.isCoreTarget)
        XCTAssertEqual(velvia.processId, "e6")
    }

    func testPro400HMarkedLegacy() throws {
        let catalog = try ProfileCatalog.loadBundled()
        let pro400h = try XCTUnwrap(catalog.stock(id: "fujicolor_pro_400h"))
        XCTAssertEqual(pro400h.availability, .legacyDiscontinued)
    }

    func testArtisticPresetsNotMarkedAsFilmStocks() throws {
        let catalog = try ProfileCatalog.loadBundled()
        for preset in catalog.artisticPresets {
            XCTAssertFalse(preset.isFilmStock)
            XCTAssertEqual(preset.provenance, .artisticallyTuned)
        }
    }
}
