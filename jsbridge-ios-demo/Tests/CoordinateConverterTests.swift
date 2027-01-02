import XCTest
@testable import JsBridgeIOSDemo

/// WGS84 → GCJ-02 转换单测（对齐 Android `CoordinateConverterTest`；期望值为公开规范算法输出，容差 1e-6）。
final class CoordinateConverterTests: XCTestCase {
    func testDomesticPointsMatchCanonicalAlgorithmOutput() {
        let beijing = CoordinateConverter.wgs84ToGcj02(longitude: 116.397128, latitude: 39.916527)
        XCTAssertEqual(beijing.longitude, 116.403733, accuracy: 1e-6)
        XCTAssertEqual(beijing.latitude, 39.917931, accuracy: 1e-6)

        let shanghai = CoordinateConverter.wgs84ToGcj02(longitude: 121.4737, latitude: 31.2304)
        XCTAssertEqual(shanghai.longitude, 121.478232, accuracy: 1e-6)
        XCTAssertEqual(shanghai.latitude, 31.228458, accuracy: 1e-6)

        let xiamen = CoordinateConverter.wgs84ToGcj02(longitude: 118.0894, latitude: 24.4798)
        XCTAssertEqual(xiamen.longitude, 118.093942, accuracy: 1e-6)
        XCTAssertEqual(xiamen.latitude, 24.477153, accuracy: 1e-6)
    }

    func testDomesticPointsShiftByGcj02Magnitude() {
        for (longitude, latitude) in [(116.397128, 39.916527), (121.4737, 31.2304), (118.0894, 24.4798)] {
            let result = CoordinateConverter.wgs84ToGcj02(longitude: longitude, latitude: latitude)
            let dLon = abs(result.longitude - longitude)
            let dLat = abs(result.latitude - latitude)
            XCTAssertTrue((0.0005...0.02).contains(dLon), "经度偏移量异常：\(dLon)")
            XCTAssertTrue((0.0005...0.02).contains(dLat), "纬度偏移量异常：\(dLat)")
        }
    }

    func testOverseasPointStaysUnchanged() {
        let newYork = CoordinateConverter.wgs84ToGcj02(longitude: -74.0060, latitude: 40.7128)
        XCTAssertEqual(newYork.longitude, -74.0060, accuracy: 1e-9)
        XCTAssertEqual(newYork.latitude, 40.7128, accuracy: 1e-9)
    }

    func testConversionIsDeterministicAndNotIdentity() {
        let first = CoordinateConverter.wgs84ToGcj02(longitude: 118.0894, latitude: 24.4798)
        let second = CoordinateConverter.wgs84ToGcj02(longitude: 118.0894, latitude: 24.4798)
        XCTAssertEqual(first.longitude, second.longitude, accuracy: 0)
        XCTAssertEqual(first.latitude, second.latitude, accuracy: 0)
        XCTAssertNotEqual(first.longitude, 118.0894, accuracy: 1e-9)
        XCTAssertNotEqual(first.latitude, 24.4798, accuracy: 1e-9)
    }

    func testRound6CapsAtSixDecimals() {
        XCTAssertEqual(CoordinateConverter.round6(118.0894256789), 118.089426, accuracy: 1e-9)
        XCTAssertEqual(CoordinateConverter.round6(24.479833), 24.479833, accuracy: 1e-9)
        XCTAssertEqual(CoordinateConverter.round6(0), 0, accuracy: 1e-9)
        XCTAssertLessThan(CoordinateConverter.round6(118.089425), 180)
        XCTAssertLessThan(CoordinateConverter.round6(24.479833), 90)
    }
}
