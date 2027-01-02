import UIKit
import WebKit

/// WKWebView 侧消息入口。loader.js 继续复用 Android 契约，iOS 注入 __amapNative 兼容层。
final class JsBridge: NSObject, WKScriptMessageHandler {
    static let messageHandlerName = "jsBridge"

    weak var viewController: BridgeViewController?

    static func compatibilityScript() -> String {
        let methods = BridgeMethod.supported
            .map { "\"\($0)\"" }
            .joined(separator: ",")
        return """
        (function(window) {
          'use strict';
          if (window.__amapNative) { return; }
          var native = {};
          [\(methods)].forEach(function(method) {
            native[method] = function(callbackId, paramsJson) {
              window.webkit.messageHandlers.jsBridge.postMessage({
                callbackId: callbackId,
                method: method,
                paramsJson: paramsJson
              });
            };
          });
          window.__amapNative = native;
        })(window);
        """
    }

    func handle(message: WKScriptMessage) {
        guard message.name == Self.messageHandlerName,
              let body = message.body as? [String: Any],
              let callbackId = body["callbackId"] as? String,
              let method = body["method"] as? String else {
            return
        }
        let paramsJson = body["paramsJson"] as? String ?? "{}"

        DispatchQueue.main.async { [weak self] in
            self?.dispatch(callbackId: callbackId, method: method, paramsJson: paramsJson)
        }
    }

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        handle(message: message)
    }

    private func dispatch(callbackId: String, method: String, paramsJson: String) {
        guard let controller = viewController else { return }

        switch method {
        case "makePhoneCall":
            makePhoneCall(callbackId: callbackId, paramsJson: paramsJson, controller: controller)
        case "getCurrentLocation":
            getCurrentLocation(callbackId: callbackId)
        case "pushWindow":
            pushWindow(callbackId: callbackId, paramsJson: paramsJson, controller: controller)
        case "popWindow":
            popWindow(callbackId: callbackId, controller: controller)
        case "setClipboard":
            setClipboard(callbackId: callbackId, paramsJson: paramsJson)
        case "hideKeyboard":
            controller.view.endEditing(true)
            deliver(callbackId: callbackId, result: BridgeResult.success())
        case "openMapNavigation":
            openMapNavigation(callbackId: callbackId, paramsJson: paramsJson)
        case "getSystemInfo":
            getSystemInfo(callbackId: callbackId)
        case "getAppName":
            deliver(callbackId: callbackId, result: BridgeResult.success(["appName": "fjdx"]))
        case "setTitle":
            setTitle(callbackId: callbackId, paramsJson: paramsJson, controller: controller)
        case "openShare":
            openShare(callbackId: callbackId, paramsJson: paramsJson, controller: controller)
        case "getAuthData":
            deliver(callbackId: callbackId, result: BridgeResult.success(["authData": "demo-auth-data"]))
        case "getSystemBarHeight":
            getSystemBarHeight(callbackId: callbackId, controller: controller)
        case "setSystemBarStyle":
            setSystemBarStyle(callbackId: callbackId, paramsJson: paramsJson, controller: controller)
        default:
            deliver(callbackId: callbackId, result: BridgeResult.notImplemented())
        }
    }

    private func deliver(callbackId: String, result: [String: Any]) {
        guard let controller = viewController,
              let payload = BridgeResult.jsonEncoded(result),
              let callbackLiteral = BridgeResult.javaScriptString(callbackId) else {
            return
        }

        let script = """
        (function() {
          var id = \(callbackLiteral);
          var registry = window.__jsbCallbacks;
          var callback = registry && registry[id];
          if (typeof callback === 'function') {
            callback(\(payload));
            delete registry[id];
          }
        })();
        """
        DispatchQueue.main.async {
            controller.webView.evaluateJavaScript(script, completionHandler: nil)
        }
    }

    private func makePhoneCall(callbackId: String, paramsJson: String, controller: BridgeViewController) {
        guard let number = BridgeParams.string(paramsJson, "number")?
            .filter({ !$0.isWhitespace }),
            !number.isEmpty else {
            deliver(callbackId: callbackId, result: BridgeResult.parameterError("number is required"))
            return
        }
        let allowed = CharacterSet(charactersIn: "0123456789+-*#")
        guard number.unicodeScalars.allSatisfy({ allowed.contains($0) }),
              let url = URL(string: "tel://\(number)") else {
            deliver(callbackId: callbackId, result: BridgeResult.parameterError("invalid phone number"))
            return
        }
        UIApplication.shared.open(url, options: [:]) { [weak self] opened in
            DispatchQueue.main.async {
                guard let self else { return }
                self.deliver(
                    callbackId: callbackId,
                    result: opened ? BridgeResult.success() : BridgeResult.failure(-1, "cannot open dialer")
                )
            }
        }
    }

    private func getCurrentLocation(callbackId: String) {
        // demo 阶段固定 Mock 坐标，避免为首个可安装 IPA 引入定位权限流程。
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.1) { [weak self] in
            DispatchQueue.main.async {
                guard let self else { return }
                self.deliver(
                    callbackId: callbackId,
                    result: BridgeResult.location(
                        error: nil,
                        longitude: 121.473701,
                        latitude: 31.230416,
                        city: "",
                        coordinateType: "gcj02",
                        code: 0,
                        errorMessage: ""
                    )
                )
            }
        }
    }

    private func pushWindow(callbackId: String, paramsJson: String, controller: BridgeViewController) {
        guard let rawURL = BridgeParams.string(paramsJson, "url"),
              let url = URL(string: rawURL),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "file" else {
            deliver(callbackId: callbackId, result: BridgeResult.parameterError("url must be https or file"))
            return
        }
        let next = BridgeViewController(remoteURL: url)
        controller.navigationController?.pushViewController(next, animated: true)
        deliver(callbackId: callbackId, result: BridgeResult.success())
    }

    private func popWindow(callbackId: String, controller: BridgeViewController) {
        guard let nav = controller.navigationController, nav.viewControllers.count > 1 else {
            deliver(callbackId: callbackId, result: BridgeResult.failure(-1, "root window cannot pop"))
            return
        }
        deliver(callbackId: callbackId, result: BridgeResult.success())
        DispatchQueue.main.async {
            nav.popViewController(animated: true)
        }
    }

    private func setClipboard(callbackId: String, paramsJson: String) {
        guard let text = BridgeParams.string(paramsJson, "text") else {
            deliver(callbackId: callbackId, result: BridgeResult.parameterError("text is required"))
            return
        }
        UIPasteboard.general.string = text
        deliver(callbackId: callbackId, result: BridgeResult.success())
    }

    private func openMapNavigation(callbackId: String, paramsJson: String) {
        guard let longitude = BridgeParams.double(paramsJson, "longitude"),
              let latitude = BridgeParams.double(paramsJson, "latitude") else {
            deliver(callbackId: callbackId, result: BridgeResult.parameterError("longitude/latitude are required"))
            return
        }
        var components = URLComponents(string: "https://maps.apple.com/")
        components?.queryItems = [
            URLQueryItem(name: "daddr", value: "\(latitude),\(longitude)"),
            URLQueryItem(name: "dirflg", value: "d")
        ]
        guard let url = components?.url else {
            deliver(callbackId: callbackId, result: BridgeResult.parameterError("invalid coordinates"))
            return
        }
        UIApplication.shared.open(url, options: [:]) { [weak self] opened in
            DispatchQueue.main.async {
                guard let self else { return }
                self.deliver(
                    callbackId: callbackId,
                    result: opened ? BridgeResult.success() : BridgeResult.failure(-1, "cannot open map")
                )
            }
        }
    }

    private func getSystemInfo(callbackId: String) {
        let device = UIDevice.current
        let deviceId = device.identifierForVendor?.uuidString ?? ""
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        deliver(
            callbackId: callbackId,
            result: BridgeResult.success([
                "deviceId": deviceId,
                "appVersion": version,
                "systemVersion": device.systemVersion,
                "model": device.model
            ])
        )
    }

    private func setTitle(callbackId: String, paramsJson: String, controller: BridgeViewController) {
        guard let title = BridgeParams.string(paramsJson, "title") else {
            deliver(callbackId: callbackId, result: BridgeResult.parameterError("title is required"))
            return
        }
        controller.title = title
        deliver(callbackId: callbackId, result: BridgeResult.success())
    }

    private func openShare(callbackId: String, paramsJson: String, controller: BridgeViewController) {
        var items: [Any] = []
        if let message = BridgeParams.string(paramsJson, "message") { items.append(message) }
        if let actionURL = BridgeParams.string(paramsJson, "actionUrl"), let url = URL(string: actionURL) {
            items.append(url)
        }
        guard !items.isEmpty else {
            deliver(callbackId: callbackId, result: BridgeResult.parameterError("message/actionUrl is required"))
            return
        }

        let share = UIActivityViewController(activityItems: items, applicationActivities: nil)
        share.popoverPresentationController?.sourceView = controller.view
        controller.present(share, animated: true)
        deliver(callbackId: callbackId, result: BridgeResult.success())
    }

    private func getSystemBarHeight(callbackId: String, controller: BridgeViewController) {
        let insets = controller.view.safeAreaInsets
        deliver(
            callbackId: callbackId,
            result: BridgeResult.success([
                "statusBarHeight": insets.top,
                "bottomSafeAreaHeight": insets.bottom
            ])
        )
    }

    private func setSystemBarStyle(callbackId: String, paramsJson: String, controller: BridgeViewController) {
        guard let dark = BridgeParams.bool(paramsJson, "dark") else {
            deliver(callbackId: callbackId, result: BridgeResult.parameterError("dark must be boolean"))
            return
        }
        controller.prefersDarkStatusBar = dark
        controller.setNeedsStatusBarAppearanceUpdate()
        deliver(callbackId: callbackId, result: BridgeResult.success())
    }
}
