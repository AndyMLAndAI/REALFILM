import XCTest
@testable import RealFilmCore

final class ColorMathTests: XCTestCase {
    func testMiddleGreyMapsNearZeroLogExposure() {
        let logE = ColorMath.linearToLogExposure(ColorMath.middleGreyLinear)
        XCTAssertEqual(logE, 0.0, accuracy: 1.0e-5)
    }

    func testCurveInterpolationClampsAtBounds() {
        let pts: [[Double]] = [[-1.0, 0.2], [0.0, 1.0], [1.0, 2.0]]
        XCTAssertEqual(ColorMath.interpolateCurve(pts, logE: -5.0), 0.2, accuracy: 1.0e-6)
        XCTAssertEqual(ColorMath.interpolateCurve(pts, logE: 0.5), 1.5, accuracy: 1.0e-6)
        XCTAssertEqual(ColorMath.interpolateCurve(pts, logE: 5.0), 2.0, accuracy: 1.0e-6)
    }

    func testSRGBRoundTrip() {
        for v: Float in [0.0, 0.05, 0.18, 0.5, 0.85, 1.0] {
            let rt = ColorMath.sRGBToLinear(ColorMath.linearToSRGB(v))
            XCTAssertEqual(rt, v, accuracy: 1.0e-4)
        }
    }
}
