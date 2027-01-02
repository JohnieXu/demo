import XCTest
@testable import JsBridgeIOSDemo

final class BridgeCoreTests: XCTestCase {
    func testSupportedMethodsMatchAndroidContract() {
        XCTAssertEqual(BridgeMethod.supported.count, 14)
        XCTAssertEqual(BridgeMethod.supported.first, "makePhoneCall")
        XCTAssertEqual(BridgeMethod.supported.last, "setSystemBarStyle")
    }

    func testSuccessResultUsesUnifiedContract() {
        let result = BridgeResult.success(["appName": "fjdx"])
        XCTAssertEqual(result["code"] as? Int, 0)
        XCTAssertEqual(result["errorMessage"] as? String, "")
        XCTAssertEqual(result["appName"] as? String, "fjdx")
        XCTAssertNotNil(BridgeResult.jsonEncoded(result))
    }

    func testUnknownMethodUsesUnifiedFailureShape() throws {
        let result = BridgeResult.notImplemented()
        XCTAssertEqual(result["code"] as? Int, -1)
        XCTAssertEqual(result["errorMessage"] as? String, "method not implemented")
        let json = try XCTUnwrap(BridgeResult.jsonEncoded(result))
        XCTAssertTrue(json.contains("method not implemented"))
    }

    func testParameterParsersSupportPrimitiveValues() {
        let params = #"{"number":"10086","dark":true,"badDark":1,"longitude":121.5,"latitude":31}"#
        XCTAssertEqual(BridgeParams.string(params, "number"), "10086")
        XCTAssertEqual(BridgeParams.bool(params, "dark"), true)
        XCTAssertNil(BridgeParams.bool(params, "badDark"))
        XCTAssertEqual(BridgeParams.double(params, "longitude"), 121.5)
        XCTAssertEqual(BridgeParams.double(params, "latitude"), 31.0)
    }

    func testJavaScriptStringEscapesSpecialCharacters() throws {
        let raw = "cb_1'\"\\\n"
        let escaped = try XCTUnwrap(BridgeResult.javaScriptString(raw))
        XCTAssertFalse(escaped.contains("\n"))
        XCTAssertTrue(escaped.hasPrefix("\""))
        XCTAssertTrue(escaped.hasSuffix("\""))
    }
}
