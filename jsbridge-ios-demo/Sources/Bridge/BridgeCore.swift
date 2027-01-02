import Foundation

/// 与 Android demo 的 JSBridge 方法集保持一致的纯逻辑契约。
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

public enum BridgeParams {
    private static func object(_ paramsJson: String) -> [String: Any] {
        guard let data = paramsJson.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data),
              let params = object as? [String: Any] else {
            return [:]
        }
        return params
    }

    public static func string(_ paramsJson: String, _ key: String) -> String? {
        let value = object(paramsJson)[key]
        if let text = value as? String { return text }
        return nil
    }

    public static func bool(_ paramsJson: String, _ key: String) -> Bool? {
        guard let number = object(paramsJson)[key] as? NSNumber,
              CFGetTypeID(number) == CFBooleanGetTypeID() else {
            return nil
        }
        return number.boolValue
    }

    public static func double(_ paramsJson: String, _ key: String) -> Double? {
        let value = object(paramsJson)[key]
        if let number = value as? NSNumber {
            if CFGetTypeID(number) == CFBooleanGetTypeID() { return nil }
            return number.doubleValue
        }
        if let text = value as? String { return Double(text) }
        return nil
    }
}

public enum BridgeResult {
    public static func success(_ data: [String: Any] = [:]) -> [String: Any] {
        var result: [String: Any] = ["code": 0, "errorMessage": ""]
        data.forEach { result[$0.key] = $0.value }
        return result
    }

    public static func parameterError(_ message: String = "invalid parameters") -> [String: Any] {
        failure(-3, message)
    }

    public static func notImplemented() -> [String: Any] {
        failure(-1, "method not implemented")
    }

    public static func failure(_ code: Int, _ message: String) -> [String: Any] {
        ["code": code, "errorMessage": message]
    }

    public static func location(
        error: String?,
        longitude: Double?,
        latitude: Double?,
        city: String,
        coordinateType: String,
        code: Int,
        errorMessage: String
    ) -> [String: Any] {
        [
            "error": (error as Any?) ?? NSNull(),
            "longitude": (longitude as Any?) ?? NSNull(),
            "latitude": (latitude as Any?) ?? NSNull(),
            "city": city,
            "coordType": coordinateType,
            "code": code,
            "errorMessage": errorMessage
        ]
    }

    public static func jsonEncoded(_ value: [String: Any]) -> String? {
        guard JSONSerialization.isValidJSONObject(value),
              let data = try? JSONSerialization.data(withJSONObject: value) else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    public static func javaScriptString(_ value: String) -> String? {
        guard let data = try? JSONSerialization.data(withJSONObject: [value]) else {
            return nil
        }
        let encoded = String(data: data, encoding: .utf8)
        return encoded?.dropFirst().dropLast().description
    }
}
