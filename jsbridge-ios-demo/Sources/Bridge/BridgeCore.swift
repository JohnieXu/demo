import Foundation

/// 与 Android demo 的 JSBridge 方法集保持一致的纯逻辑契约（14 项 = v2 四项 + v1 八项 + v3 两项）。
public enum BridgeMethod {
    public static let supported = [
        "makePhoneCall",
        "getCurrentLocation",
        "pushWindow",
        "popWindow",
        "setClipboard",
        "hideKeyboard",
        "openMapNavigation",
        "getSystemInfo",
        "getAppName",
        "setTitle",
        "openShare",
        "getAuthData",
        "getSystemBarHeight",
        "setSystemBarStyle"
    ]
}

/// 桥契约常量（对齐 Android `BridgeConfig`）：注入对象名、回调登记表名、默认唤端前缀、域名白名单、入口 URL。
public enum BridgeConfig {
    /// 原生侧注册到每个 WebView 的对象名（loader.js 经 __amapNative 兼容层转发到 WKScriptMessageHandler）。
    public static let nativeObject = "__amapNative"

    /// JS 侧回调登记表名：原生用 window.__jsbCallbacks[id](resultJson) 回传发起窗口。
    public static let callbackRegistry = "__jsbCallbacks"

    /// v2 §4.3 默认唤端前缀：未传 / null 时取此值；`alipay` 同时匹配 alipay:// 与 alipays://。
    public static let defaultInterceptPrefixes = ["alipay", "weixin", "sms", "tel"]

    /// 页面域名白名单：只管主框架 http(s) 页面加载，不管 XHR。
    public static let pageWhitelist = [
        "ts-h5.ourtour.com",
        "pre-h5.ourtour.com",
        "pro-h5.ourtour.com",
        "callcenter-test.ctgbs.com",
        "callcenter.ctgbs.com",
        // C 端联调登录页为 IP（按 host 匹配，端口不限，demo 口径）
        "101.132.149.149",
        "pre-hailing.amap.com",
        "dache1.amap.com",
        "uri.amap.com"
    ]

    /// 联调额外白名单：高德「环境能力测试」页 + 自测用虚拟 https 主机。
    /// iOS 包只以联调包形式安装（CI 虽以 Release 配置出包），与 Android debug 包行为一致，恒为开启。
    public static let isDebug = true
    public static let debugOnlyHosts = ["es.amap.com", virtualHost]

    /// 自测用虚拟 https 主机：契约要求 pushWindow.url 为 http/https，内置页面无法直接作为开窗目标。
    /// iOS 无请求拦截能力，命中该主机的导航改为以 `loadHTMLString(baseURL:)` 载入同名内置页面（见 BridgeWindow）。
    public static let virtualHost = "demo.local"

    /// 虚拟主机可映射的内置页面白名单。
    public static let virtualAssets: Set<String> = ["test.html", "pay-transit.html", "bridge-demo.html"]

    /// 定位超时：契约要求 4 秒内必须返回；原生侧留 500ms 余量。
    public static let locationTimeout: TimeInterval = 3.5

    // ---------- 入口常量 ----------

    public enum Entry {
        public static let selfTest = "self_test"
        public static let telecomH5 = "telecom_h5"
    }

    public static let telecomLoginURL = URL(string: "http://101.132.149.149:9000/fjwelfare/#/login")!

    /// 按入口决定默认 URL；缺省 / 未知按自测页。
    public static func defaultURL(for entry: String) -> URL {
        if entry == Entry.telecomH5 { return telecomLoginURL }
        return bundledPageURL("test.html") ?? telecomLoginURL
    }

    /// 内置页面文件 URL（Bundle 资源目录）。
    public static func bundledPageURL(_ name: String) -> URL? {
        Bundle.main.url(
            forResource: (name as NSString).deletingPathExtension,
            withExtension: (name as NSString).pathExtension
        )
    }

    /// 虚拟主机路径 → 内置页面名；不在白名单回 nil。
    public static func virtualAsset(for url: URL) -> String? {
        guard isDebug, url.host?.lowercased() == virtualHost else { return nil }
        let name = url.path.split(separator: "/").first.map(String.init) ?? ""
        return virtualAssets.contains(name) ? name : nil
    }

    /// 判断页面 URL 是否放行（地址栏加载、pushWindow.url、主框架导航三处校验）。
    public static func isAllowed(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased() else { return false }
        if url.absoluteString == "about:blank" { return true }
        // 内置页面（Bundle 资源目录）；iOS 仅授予该目录读访问
        if scheme == "file" { return true }
        guard scheme == "http" || scheme == "https", let host = url.host?.lowercased() else { return false }
        if pageWhitelist.contains(host) { return true }
        return isDebug && debugOnlyHosts.contains(host)
    }

    /// 宽松 URL 解析：含中文 / 空格的 http 链接按契约不应被判为非法（iOS 17 前 `URL(string:)` 对非 ASCII 返回 nil）。
    /// 已有的 %XX 不重复编码（允许集合显式含 %）。
    public static func lenientURL(_ raw: String) -> URL? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return nil }
        if let url = URL(string: text) { return url }
        var allowed = CharacterSet.urlQueryAllowed
        allowed.insert(charactersIn: "%#[]")
        guard let encoded = text.addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
        return URL(string: encoded)
    }

    /// 地址栏输入解析：带协议原样解析；无协议按内置页名解析（test.html / assets/test.html）。
    public static func resolveAddress(_ raw: String) -> URL? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return nil }
        if text.contains("://") { return lenientURL(text) }
        var name = text
        if name.hasPrefix("assets/") { name.removeFirst("assets/".count) }
        name = name.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return virtualAssets.contains(name) ? bundledPageURL(name) : nil
    }
}

/// 入参解析（纯逻辑，与 Android `BridgeParams` 同口径）。
public enum BridgeParams {
    public static func object(_ paramsJson: String?) -> [String: Any] {
        guard let raw = paramsJson?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty,
              let data = raw.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data),
              let params = object as? [String: Any] else {
            return [:]
        }
        return params
    }

    /// 取字符串字段（缺失 / 非对象回空串，去除首尾空白）。
    public static func string(_ paramsJson: String?, _ key: String) -> String {
        let value = object(paramsJson)[key]
        if let text = value as? String { return text.trimmingCharacters(in: .whitespacesAndNewlines) }
        return ""
    }

    /// 取号码：兼容 { number } 与裸字符串两种形态；解析失败回空串。
    public static func number(_ paramsJson: String?) -> String {
        guard let raw = paramsJson?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return "" }
        if raw.hasPrefix("\"") {
            if let data = raw.data(using: .utf8),
               let text = (try? JSONSerialization.jsonObject(with: data)) as? String {
                return text.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            return raw.trimmingCharacters(in: CharacterSet(charactersIn: "\""))
        }
        return string(paramsJson, "number")
    }

    /// 取布尔：仅 JSON true / false 为布尔；数字 1 等不视为布尔（契约外类型显式报错）。
    public static func bool(_ paramsJson: String?, _ key: String) -> Bool? {
        guard let number = object(paramsJson)[key] as? NSNumber,
              CFGetTypeID(number) == CFBooleanGetTypeID() else {
            return nil
        }
        return number.boolValue
    }

    public static func double(_ paramsJson: String?, _ key: String) -> Double? {
        let value = object(paramsJson)[key]
        if let number = value as? NSNumber {
            if CFGetTypeID(number) == CFBooleanGetTypeID() { return nil }
            return number.doubleValue
        }
        if let text = value as? String { return Double(text) }
        return nil
    }

    // ---------- pushWindow ----------

    public enum PushWindow {
        case ok(url: String, title: String?, headers: [String: String], interceptPrefixes: [String], closeWhenLaunch: Bool)
        case invalid(code: Int, errorMessage: String)
    }

    private static let httpSchemePattern = try! NSRegularExpression(pattern: "^(?i)https?://.+$", options: [])

    /// scheme 前缀匹配（宽松）：含中文 / 空格的合法链接交给 WebView 处理，不因严格 URI 解析误判为 -3。
    public static func isHTTPURL(_ url: String) -> Bool {
        httpSchemePattern.firstMatch(in: url, options: [], range: NSRange(url.startIndex..., in: url)) != nil
    }

    /// pushWindow 入参：逐字段按契约校验，违规显式回 -3。
    public static func pushWindow(_ paramsJson: String?) -> PushWindow {
        let params = object(paramsJson)
        let url = (params["url"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !url.isEmpty, isHTTPURL(url) else {
            return .invalid(code: BridgeResult.codeParam, errorMessage: "url 必传且必须为 http/https 链接")
        }

        var headers: [String: String] = [:]
        if let rawHeaders = params["headers"] {
            if let dictionary = rawHeaders as? [String: Any] {
                for (key, value) in dictionary {
                    if let text = value as? String {
                        headers[key] = text
                    } else if let number = value as? NSNumber {
                        headers[key] = number.stringValue
                    } else {
                        headers[key] = String(describing: value)
                    }
                }
            } else if !(rawHeaders is NSNull) {
                return .invalid(code: BridgeResult.codeParam, errorMessage: "headers 必须为对象（Record<string,string>）")
            }
        }

        var prefixes = BridgeConfig.defaultInterceptPrefixes
        if let rawList = params["interceptUrls"] {
            if let list = rawList as? [Any] {
                prefixes = list.map { element in
                    (element as? String) ?? (element as? NSNumber)?.stringValue ?? String(describing: element)
                }
            } else if !(rawList is NSNull) {
                return .invalid(code: BridgeResult.codeParam, errorMessage: "interceptUrls 必须为数组（string[]）")
            }
        }

        let title = string(paramsJson, "title")
        return .ok(
            url: url,
            title: title.isEmpty ? nil : title,
            headers: headers,
            interceptPrefixes: prefixes,
            closeWhenLaunch: bool(paramsJson, "closeWhenLaunch") == true
        )
    }

    // ---------- openMapNavigation / openShare ----------

    /// 地图导航入参（v1 §4.5）：latitude / longitude 必须为数字，否则回 nil。
    public struct MapNavigation {
        public let name: String?
        public let latitude: Double
        public let longitude: Double
        public let coordType: String?
    }

    public static func mapNavigation(_ paramsJson: String?) -> MapNavigation? {
        let params = object(paramsJson)
        guard let latitude = params["latitude"] as? NSNumber,
              let longitude = params["longitude"] as? NSNumber,
              CFGetTypeID(latitude) != CFBooleanGetTypeID(),
              CFGetTypeID(longitude) != CFBooleanGetTypeID() else {
            return nil
        }
        return MapNavigation(
            name: optionalString(paramsJson, "name"),
            latitude: latitude.doubleValue,
            longitude: longitude.doubleValue,
            coordType: optionalString(paramsJson, "coordType")
        )
    }

    /// 分享入参（v1 §4.10.4）：message 与 actionUrl 必传，否则回 nil。
    public struct Share {
        public let title: String?
        public let message: String
        public let actionUrl: String
        public let icon: String?
    }

    public static func share(_ paramsJson: String?) -> Share? {
        let message = string(paramsJson, "message")
        let actionUrl = string(paramsJson, "actionUrl")
        guard !message.isEmpty, !actionUrl.isEmpty else { return nil }
        return Share(
            title: optionalString(paramsJson, "title"),
            message: message,
            actionUrl: actionUrl,
            icon: optionalString(paramsJson, "icon")
        )
    }

    private static func optionalString(_ paramsJson: String?, _ key: String) -> String? {
        let text = string(paramsJson, key)
        return text.isEmpty ? nil : text
    }
}

/// 回调载荷（统一键名 errorMessage，与 Android `JsResult` 同形态）。
/// 契约：code 0 成功 / -1 通用失败（含超时、未实现、白名单拒绝）/ -2 用户取消或拒绝授权 / -3 参数错误。
public enum BridgeResult {
    public static let codeSuccess = 0
    public static let codeFail = -1
    public static let codeCancel = -2
    public static let codeParam = -3

    /// 全桥统一坐标系标识（GCJ-02）。
    public static let coordTypeGCJ02 = "gcj02"

    /// 成功：{ code: 0, errorMessage: null, ...extras }。
    public static func ok(_ extras: [String: Any] = [:]) -> [String: Any] {
        var result: [String: Any] = ["code": codeSuccess, "errorMessage": NSNull()]
        extras.forEach { result[$0.key] = $0.value }
        return result
    }

    /// 失败：{ code, errorMessage, ...extras }。
    public static func fail(_ code: Int, _ errorMessage: String, extras: [String: Any] = [:]) -> [String: Any] {
        var result = ok(extras)
        result["code"] = code
        result["errorMessage"] = errorMessage
        return result
    }

    /// 未实现 / 未知方法（契约 §4.5-4）：不得静默。
    public static func notImplemented() -> [String: Any] {
        fail(codeFail, "method not implemented")
    }

    public static func parameterError(_ message: String = "invalid parameters") -> [String: Any] {
        fail(codeParam, message)
    }

    public static func failure(_ code: Int, _ message: String) -> [String: Any] {
        fail(code, message)
    }

    /// 定位成功（v2 §4.2）：error=null + GCJ-02 经纬度；city 本次固定空串；统一 code / errorMessage。
    public static func locationSuccess(longitude: Double, latitude: Double) -> [String: Any] {
        [
            "error": NSNull(),
            "longitude": longitude,
            "latitude": latitude,
            "city": "",
            "coordType": coordTypeGCJ02,
            "code": codeSuccess,
            "errorMessage": NSNull()
        ]
    }

    /// 定位失败（契约固定 error="1"）；code：拒绝授权 -2 / 其余 -1。
    public static func locationFailure(code: Int, errorMessage: String) -> [String: Any] {
        [
            "error": "1",
            "longitude": NSNull(),
            "latitude": NSNull(),
            "city": "",
            "coordType": coordTypeGCJ02,
            "code": code,
            "errorMessage": errorMessage
        ]
    }

    /// 设备信息（v1 §4.7）：deviceId 用 identifierForVendor 占位（契约允许拿不到时传空串）。
    public static func systemInfo(deviceId: String, appVersion: String, systemVersion: String, model: String) -> [String: Any] {
        ok([
            "deviceId": deviceId,
            "appVersion": appVersion,
            "systemVersion": systemVersion,
            "model": model
        ])
    }

    /// 宿主 APP 名称（v1 §4.8）：{ code: 0, errorMessage: null, data: { appName } }。
    public static func appName(_ appName: String = "fjdx") -> [String: Any] {
        ok(["data": ["appName": appName]])
    }

    /// 高德联合登录数据（v1 §4.10.6，demo 级固定值，仅验证契约形状）。
    public static func authData(_ authData: String = "demo-auth-data") -> [String: Any] {
        ok(["authData": authData])
    }

    /// 状态栏 / 底部安全区高度（v3 §4.5）：CSS 像素数值，非沉浸形态恒为 0；取 0 或正数，不得为负。
    public static func systemBarHeight(statusBarHeight: Double, bottomSafeAreaHeight: Double) -> [String: Any] {
        ok([
            "statusBarHeight": max(0, statusBarHeight),
            "bottomSafeAreaHeight": max(0, bottomSafeAreaHeight)
        ])
    }

    // ---------- 序列化 ----------

    public static func jsonEncoded(_ value: [String: Any]) -> String? {
        guard JSONSerialization.isValidJSONObject(value),
              let data = try? JSONSerialization.data(withJSONObject: value) else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    /// 转为可内嵌 JS 的字符串字面量（含引号）。
    public static func javaScriptString(_ value: String) -> String? {
        guard let data = try? JSONSerialization.data(withJSONObject: [value]) else {
            return nil
        }
        let encoded = String(data: data, encoding: .utf8)
        return encoded?.dropFirst().dropLast().description
    }
}
