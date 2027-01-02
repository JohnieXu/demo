import XCTest
@testable import JsBridgeIOSDemo

/// 桥契约单测（对齐 Android `BridgeParamsTest` / `JsResultTest`）：方法集、回调载荷、入参解析、白名单与虚拟主机。
final class BridgeCoreTests: XCTestCase {
    // MARK: - 方法集

    func testSupportedMethodsMatchAndroidContract() {
        XCTAssertEqual(BridgeMethod.supported.count, 14)
        XCTAssertEqual(Set(BridgeMethod.supported).count, 14)
        XCTAssertEqual(BridgeMethod.supported.first, "makePhoneCall")
        XCTAssertEqual(BridgeMethod.supported.last, "setSystemBarStyle")
    }

    // MARK: - 回调载荷

    func testOkCarriesCodeAndNullErrorMessage() throws {
        let result = BridgeResult.ok(["title": "t"])
        XCTAssertEqual(result["code"] as? Int, 0)
        XCTAssertTrue(result["errorMessage"] is NSNull)
        XCTAssertEqual(result["title"] as? String, "t")

        let json = try XCTUnwrap(BridgeResult.jsonEncoded(result))
        XCTAssertTrue(json.contains("\"errorMessage\":null"))
        XCTAssertFalse(json.contains("errorMsg"))
    }

    func testFailureShapesUseUnifiedErrorMessage() throws {
        let parameter = BridgeResult.parameterError("缺少号码（number）")
        XCTAssertEqual(parameter["code"] as? Int, -3)
        XCTAssertEqual(parameter["errorMessage"] as? String, "缺少号码（number）")

        let notImplemented = BridgeResult.notImplemented()
        XCTAssertEqual(notImplemented["code"] as? Int, -1)
        XCTAssertEqual(notImplemented["errorMessage"] as? String, "method not implemented")
        XCTAssertTrue(try XCTUnwrap(BridgeResult.jsonEncoded(notImplemented)).contains("method not implemented"))

        XCTAssertEqual(BridgeResult.failure(BridgeResult.codeCancel, "cancel")["code"] as? Int, -2)
    }

    func testLocationShapes() {
        let ok = BridgeResult.locationSuccess(longitude: 118.089425, latitude: 24.479833)
        XCTAssertTrue(ok["error"] is NSNull)
        XCTAssertEqual(ok["longitude"] as? Double, 118.089425)
        XCTAssertEqual(ok["latitude"] as? Double, 24.479833)
        XCTAssertEqual(ok["city"] as? String, "")
        XCTAssertEqual(ok["coordType"] as? String, "gcj02")
        XCTAssertEqual(ok["code"] as? Int, 0)
        XCTAssertTrue(ok["errorMessage"] is NSNull)
        XCTAssertNil(ok["errorMsg"])

        let fail = BridgeResult.locationFailure(code: BridgeResult.codeCancel, errorMessage: "PERMISSION_DENIED: 未授予定位权限")
        XCTAssertEqual(fail["error"] as? String, "1")
        XCTAssertTrue(fail["longitude"] is NSNull)
        XCTAssertTrue(fail["latitude"] is NSNull)
        XCTAssertEqual(fail["city"] as? String, "")
        XCTAssertEqual(fail["code"] as? Int, -2)
        XCTAssertEqual(fail["errorMessage"] as? String, "PERMISSION_DENIED: 未授予定位权限")
    }

    func testAppNameAuthDataSystemInfoSystemBarHeight() {
        let appName = BridgeResult.appName()
        let data = appName["data"] as? [String: Any]
        XCTAssertEqual(data?["appName"] as? String, "fjdx")
        XCTAssertEqual(appName["code"] as? Int, 0)

        let auth = BridgeResult.authData()
        XCTAssertEqual(auth["authData"] as? String, "demo-auth-data")
        XCTAssertEqual(auth["code"] as? Int, 0)

        let info = BridgeResult.systemInfo(deviceId: "dev", appVersion: "1.0", systemVersion: "16", model: "iPhone")
        XCTAssertEqual(info["deviceId"] as? String, "dev")
        XCTAssertEqual(info["appVersion"] as? String, "1.0")
        XCTAssertEqual(info["systemVersion"] as? String, "16")
        XCTAssertEqual(info["model"] as? String, "iPhone")
        XCTAssertEqual(info["code"] as? Int, 0)

        let bars = BridgeResult.systemBarHeight(statusBarHeight: 47, bottomSafeAreaHeight: 34)
        XCTAssertEqual(bars["statusBarHeight"] as? Double, 47)
        XCTAssertEqual(bars["bottomSafeAreaHeight"] as? Double, 34)
        // 取 0 或正数，不得为负
        let clamped = BridgeResult.systemBarHeight(statusBarHeight: -3, bottomSafeAreaHeight: 0)
        XCTAssertEqual(clamped["statusBarHeight"] as? Double, 0)
        XCTAssertEqual(clamped["bottomSafeAreaHeight"] as? Double, 0)
    }

    // MARK: - 入参解析

    func testParameterParsersSupportPrimitiveValues() {
        let params = #"{"number":"10086","dark":true,"badDark":1,"longitude":121.5,"latitude":"31"}"#
        XCTAssertEqual(BridgeParams.string(params, "number"), "10086")
        XCTAssertEqual(BridgeParams.number(params), "10086")
        XCTAssertEqual(BridgeParams.number(#""400-600-8888""#), "400-600-8888")
        XCTAssertEqual(BridgeParams.number("{}"), "")
        XCTAssertEqual(BridgeParams.number("not json"), "")
        XCTAssertEqual(BridgeParams.number(nil), "")

        XCTAssertEqual(BridgeParams.bool(params, "dark"), true)
        XCTAssertNil(BridgeParams.bool(params, "badDark"))
        XCTAssertNil(BridgeParams.bool(#"{"dark":"true"}"#, "dark"))
        XCTAssertNil(BridgeParams.bool(#"{"dark":null}"#, "dark"))
        XCTAssertNil(BridgeParams.bool(nil, "dark"))

        XCTAssertEqual(BridgeParams.double(params, "longitude"), 121.5)
        XCTAssertEqual(BridgeParams.double(params, "latitude"), 31.0)
        XCTAssertEqual(BridgeParams.string(#"{"text":"  abc  "}"#, "text"), "abc")
        XCTAssertEqual(BridgeParams.string(#"{"text":"x"}"#, "title"), "")
    }

    func testPushWindowParsingFollowsContract() {
        func ok(_ json: String) -> (url: String, title: String?, headers: [String: String], prefixes: [String], close: Bool) {
            guard case let .ok(url, title, headers, prefixes, close) = BridgeParams.pushWindow(json) else {
                XCTFail("expected ok: \(json)")
                return ("", nil, [:], [], false)
            }
            return (url, title, headers, prefixes, close)
        }
        func invalid(_ json: String?, containing keyword: String, line: UInt = #line) {
            guard case let .invalid(code, message) = BridgeParams.pushWindow(json) else {
                XCTFail("expected invalid: \(json)", line: line)
                return
            }
            XCTAssertEqual(code, BridgeResult.codeParam, line: line)
            XCTAssertTrue(message.contains(keyword), message, line: line)
        }

        // 仅传 url：默认前缀、空 headers、不自动关窗
        let minimal = ok(#"{"url":"https://demo.local/pay-transit.html"}"#)
        XCTAssertEqual(minimal.url, "https://demo.local/pay-transit.html")
        XCTAssertNil(minimal.title)
        XCTAssertTrue(minimal.headers.isEmpty)
        XCTAssertEqual(minimal.prefixes, BridgeConfig.defaultInterceptPrefixes)
        XCTAssertFalse(minimal.close)

        // 全字段：headers 值转字符串
        let full = ok(
            #"{"url":"https://ts-h5.ourtour.com/h5-pay/x?a=1","title":"收银台","headers":{"Referer":"https://ts-h5.ourtour.com/","X-Trace":123},"interceptUrls":["weixin"],"closeWhenLaunch":true}"#
        )
        XCTAssertEqual(full.title, "收银台")
        XCTAssertEqual(full.headers["Referer"], "https://ts-h5.ourtour.com/")
        XCTAssertEqual(full.headers["X-Trace"], "123")
        XCTAssertEqual(full.prefixes, ["weixin"])
        XCTAssertTrue(full.close)

        // interceptUrls 空数组原样生效；null 等价未传
        XCTAssertTrue(ok(#"{"url":"https://demo.local/x","interceptUrls":[]}"#).prefixes.isEmpty)
        XCTAssertEqual(ok(#"{"url":"https://demo.local/x","interceptUrls":null}"#).prefixes, BridgeConfig.defaultInterceptPrefixes)
        XCTAssertTrue(ok(#"{"url":"https://demo.local/x","headers":null}"#).headers.isEmpty)

        // 契约外类型显式回 -3
        invalid(#"{"url":"https://demo.local/x","interceptUrls":"weixin"}"#, containing: "interceptUrls")
        invalid(#"{"url":"https://demo.local/x","headers":"Referer"}"#, containing: "headers")
        invalid("{}", containing: "url")
        invalid(#"{"url":""}"#, containing: "url")
        invalid(#"{"url":"javascript:alert(1)"}"#, containing: "url")
        invalid(#"{"url":"file:///android_asset/test.html"}"#, containing: "url")
        invalid(#"{"url":"HTTPS://"}"#, containing: "url")
        invalid(nil, containing: "url")

        // 含中文 / 空格的 http 链接不因严格 URI 解析被误判；首尾空白 trim
        let lenient = ok(#"{"url":" https://ts-h5.ourtour.com/h5-pay/收银台?name=中旅 疗休养 "}"#)
        XCTAssertEqual(lenient.url, "https://ts-h5.ourtour.com/h5-pay/收银台?name=中旅 疗休养")

        // closeWhenLaunch 非布尔按 false
        XCTAssertFalse(ok(#"{"url":"https://demo.local/x","closeWhenLaunch":"true"}"#).close)
        XCTAssertFalse(ok(#"{"url":"https://demo.local/x","closeWhenLaunch":1}"#).close)
        // 空白 title 视为未传
        XCTAssertNil(ok(#"{"url":"https://demo.local/x","title":"   "}"#).title)
    }

    func testMapNavigationAndShare() {
        let navigation = BridgeParams.mapNavigation(
            #"{"name":"厦门市人民政府","latitude":24.4798,"longitude":118.0894,"coordType":"gcj02"}"#
        )
        XCTAssertEqual(navigation?.name, "厦门市人民政府")
        XCTAssertEqual(navigation?.latitude ?? 0, 24.4798, accuracy: 1e-9)
        XCTAssertEqual(navigation?.longitude ?? 0, 118.0894, accuracy: 1e-9)
        XCTAssertEqual(navigation?.coordType, "gcj02")
        XCTAssertNil(BridgeParams.mapNavigation(#"{"latitude":"24.5","longitude":118.1}"#))
        XCTAssertNil(BridgeParams.mapNavigation(#"{"latitude":24.5}"#))
        XCTAssertNil(BridgeParams.mapNavigation(#"{"latitude":true,"longitude":118.1}"#))
        XCTAssertNil(BridgeParams.mapNavigation("{}"))

        XCTAssertNil(BridgeParams.share(#"{"message":"hi"}"#))
        XCTAssertNil(BridgeParams.share(#"{"actionUrl":"https://x"}"#))
        let share = BridgeParams.share(#"{"title":"t","message":"m","actionUrl":"https://x","icon":"https://i.png"}"#)
        XCTAssertEqual(share?.title, "t")
        XCTAssertEqual(share?.message, "m")
        XCTAssertEqual(share?.actionUrl, "https://x")
        XCTAssertEqual(share?.icon, "https://i.png")
    }

    // MARK: - 白名单 / 虚拟主机 / 地址解析

    func testWhitelist() throws {
        XCTAssertTrue(BridgeConfig.isAllowed(try XCTUnwrap(URL(string: "https://ts-h5.ourtour.com/h5-wellness/"))))
        XCTAssertTrue(BridgeConfig.isAllowed(try XCTUnwrap(URL(string: "http://101.132.149.149:9000/fjwelfare/#/login"))))
        XCTAssertTrue(BridgeConfig.isAllowed(try XCTUnwrap(URL(string: "https://demo.local/pay-transit.html"))))
        XCTAssertTrue(BridgeConfig.isAllowed(URL(fileURLWithPath: "/tmp/test.html")))
        XCTAssertTrue(BridgeConfig.isAllowed(try XCTUnwrap(URL(string: "about:blank"))))

        XCTAssertFalse(BridgeConfig.isAllowed(try XCTUnwrap(URL(string: "https://example.com/"))))
        XCTAssertFalse(BridgeConfig.isAllowed(try XCTUnwrap(URL(string: "weixin://wap/pay"))))
        XCTAssertFalse(BridgeConfig.isAllowed(try XCTUnwrap(URL(string: "https://ts-h5.ourtour.com.evil.com/"))))
    }

    func testVirtualAssetMapping() throws {
        XCTAssertEqual(
            BridgeConfig.virtualAsset(for: try XCTUnwrap(URL(string: "https://demo.local/pay-transit.html?x=1"))),
            "pay-transit.html"
        )
        XCTAssertNil(BridgeConfig.virtualAsset(for: try XCTUnwrap(URL(string: "https://demo.local/other.html"))))
        XCTAssertNil(BridgeConfig.virtualAsset(for: try XCTUnwrap(URL(string: "https://ts-h5.ourtour.com/test.html"))))
    }

    func testResolveAddressAndLenientURL() throws {
        let asset = try XCTUnwrap(BridgeConfig.resolveAddress("assets/test.html"))
        XCTAssertTrue(asset.isFileURL)
        XCTAssertEqual(asset.lastPathComponent, "test.html")
        XCTAssertEqual(BridgeConfig.resolveAddress("https://example.com")?.host, "example.com")
        XCTAssertNil(BridgeConfig.resolveAddress(""))
        XCTAssertNil(BridgeConfig.resolveAddress("not-a-page"))

        let lenient = try XCTUnwrap(BridgeConfig.lenientURL("https://ts-h5.ourtour.com/h5-pay/收银台?name=中旅 疗休养"))
        XCTAssertEqual(lenient.host, "ts-h5.ourtour.com")
        XCTAssertEqual(lenient.path, "/h5-pay/收银台")
        // 已编码的 %XX 不重复编码
        XCTAssertEqual(BridgeConfig.lenientURL("https://x.y/a%20b")?.absoluteString, "https://x.y/a%20b")
        XCTAssertNil(BridgeConfig.lenientURL("   "))
    }

    func testJavaScriptStringEscapesSpecialCharacters() throws {
        let raw = "cb_1'\"\\\n"
        let escaped = try XCTUnwrap(BridgeResult.javaScriptString(raw))
        XCTAssertFalse(escaped.contains("\n"))
        XCTAssertTrue(escaped.hasPrefix("\""))
        XCTAssertTrue(escaped.hasSuffix("\""))
    }
}
