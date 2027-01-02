import UIKit
import WebKit

/// WKWebView 侧消息入口（每窗口一个实例，对齐 Android `AmapJsBridge`）。loader.js 复用 Android 契约，iOS 注入 __amapNative 兼容层。
///
/// 契约要点：每个方法签名统一为 (callbackId, paramsJson)，结果通过 window.__jsbCallbacks[id](resultJson) 回传**发起窗口**；
/// **回调必达**：成功 / 失败 / 取消 / 异常都要回调，禁止静默。WKScriptMessageHandler 回调在主线程。
final class JsBridge: NSObject, WKScriptMessageHandler {
    static let messageHandlerName = "jsBridge"

    weak var window: BridgeWindow?

    /// `window.__amapNative[method](callbackId, paramsJson)` 兼容层：把调用转发到 WKScriptMessageHandler。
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

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        guard message.name == Self.messageHandlerName,
              let body = message.body as? [String: Any],
              let callbackId = body["callbackId"] as? String,
              let method = body["method"] as? String,
              let window = window else {
            return
        }
        let paramsJson = body["paramsJson"] as? String ?? "{}"
        dispatch(callbackId: callbackId, method: method, paramsJson: paramsJson, window: window)
    }

    private func deliver(_ window: BridgeWindow, _ callbackId: String, _ result: [String: Any]) {
        guard let json = BridgeResult.jsonEncoded(result) else { return }
        window.deliver(callbackId: callbackId, resultJson: json)
    }

    // MARK: - 分发

    private func dispatch(callbackId: String, method: String, paramsJson: String, window: BridgeWindow) {
        let stack = window.stack

        switch method {
        // ---------------------------------------------------------------- v2 四项
        case "makePhoneCall":
            // 日志脱敏：号码属个人信息，不记录号码本身
            stack.onStatus("makePhoneCall {number: <present>}")
            makePhoneCall(callbackId: callbackId, paramsJson: paramsJson, window: window)

        case "getCurrentLocation":
            stack.onStatus("getCurrentLocation")
            getCurrentLocation(callbackId: callbackId, window: window)

        case "pushWindow":
            // 日志脱敏：支付链接含签名参数，只记录是否携带 headers / interceptUrls
            stack.onStatus("pushWindow {headers: <\(paramsJson.contains("headers"))>, interceptUrls: <\(paramsJson.contains("interceptUrls"))>}")
            pushWindow(callbackId: callbackId, paramsJson: paramsJson, window: window)

        case "popWindow":
            stack.onStatus("popWindow")
            // 先回调（契约无需回调，到达不作硬要求），再在下一轮关窗，给页面接收机会
            deliver(window, callbackId, BridgeResult.ok())
            DispatchQueue.main.async { stack.pop(window) }

        // ---------------------------------------------------------------- v1 八项扩展
        case "setClipboard":
            setClipboard(callbackId: callbackId, paramsJson: paramsJson, window: window)

        case "hideKeyboard":
            stack.onStatus("hideKeyboard")
            window.webView.endEditing(true)
            deliver(window, callbackId, BridgeResult.ok())

        case "openMapNavigation":
            openMapNavigation(callbackId: callbackId, paramsJson: paramsJson, window: window)

        case "getSystemInfo":
            getSystemInfo(callbackId: callbackId, window: window)

        case "getAppName":
            stack.onStatus("getAppName")
            deliver(window, callbackId, BridgeResult.appName())

        case "setTitle":
            setTitle(callbackId: callbackId, paramsJson: paramsJson, window: window)

        case "openShare":
            openShare(callbackId: callbackId, paramsJson: paramsJson, window: window)

        case "getAuthData":
            stack.onStatus("getAuthData")
            deliver(window, callbackId, BridgeResult.authData())

        // ---------------------------------------------------------------- v3 两项
        case "getSystemBarHeight":
            stack.onStatus("getSystemBarHeight")
            // 建议同步返回：取最近一次安全区值，立即回调（3 秒契约窗口内）
            let bars = stack.systemBars
            deliver(
                window,
                callbackId,
                BridgeResult.systemBarHeight(statusBarHeight: bars.statusBarHeight, bottomSafeAreaHeight: bars.bottomSafeAreaHeight)
            )

        case "setSystemBarStyle":
            setSystemBarStyle(callbackId: callbackId, paramsJson: paramsJson, window: window)

        default:
            // 未实现方法不得出现在 JSBridgeKeys 中，回调明确错误，禁止静默
            deliver(window, callbackId, BridgeResult.notImplemented())
        }
    }

    // MARK: - v2 四项

    /// 拨号（v2 §4.1）：iOS 调起系统拨号确认（填号不直拨）；兼容 { number } 与裸字符串。
    private func makePhoneCall(callbackId: String, paramsJson: String, window: BridgeWindow) {
        let number = BridgeParams.number(paramsJson)
        guard !number.isEmpty else {
            deliver(window, callbackId, BridgeResult.parameterError("缺少号码（number）"))
            return
        }
        guard let url = URL(string: "tel://\(number)") else {
            deliver(window, callbackId, BridgeResult.parameterError("号码非法（number）"))
            return
        }
        UIApplication.shared.open(url, options: [:]) { [weak self, weak window] opened in
            DispatchQueue.main.async {
                guard let self, let window else { return }
                self.deliver(
                    window,
                    callbackId,
                    opened ? BridgeResult.ok(["number": number]) : BridgeResult.failure(BridgeResult.codeFail, "拨号失败：系统无法打开拨号界面")
                )
            }
        }
    }

    /// 定位（v2 §4.2）：实时定位，GCJ-02 浮点度数；成功 error=null，失败 error="1"；拒绝授权 code=-2。
    private func getCurrentLocation(callbackId: String, window: BridgeWindow) {
        window.stack.locationProvider().requestLocation { [weak self, weak window] result in
            DispatchQueue.main.async {
                guard let self, let window else { return }
                switch result {
                case .success(let longitude, let latitude, _, _):
                    self.deliver(window, callbackId, BridgeResult.locationSuccess(longitude: longitude, latitude: latitude))
                case .failure(let code, let message):
                    self.deliver(
                        window,
                        callbackId,
                        BridgeResult.locationFailure(
                            code: code == "PERMISSION_DENIED" ? BridgeResult.codeCancel : BridgeResult.codeFail,
                            errorMessage: "\(code): \(message)"
                        )
                    )
                }
            }
        }
    }

    /// 打开新 WebView（v2 §4.3）：解析入参 → 白名单校验 → 新窗口入栈；**开窗即回调** code=0。
    private func pushWindow(callbackId: String, paramsJson: String, window: BridgeWindow) {
        switch BridgeParams.pushWindow(paramsJson) {
        case .invalid(let code, let errorMessage):
            deliver(window, callbackId, BridgeResult.failure(code, errorMessage))

        case .ok(let urlText, let title, let headers, let interceptPrefixes, let closeWhenLaunch):
            guard let url = BridgeConfig.lenientURL(urlText) else {
                deliver(window, callbackId, BridgeResult.parameterError("url 非法，无法解析"))
                return
            }
            guard BridgeConfig.isAllowed(url) else {
                deliver(window, callbackId, BridgeResult.failure(BridgeResult.codeFail, "url not allowed by whitelist: \(url.host ?? "")"))
                return
            }
            window.stack.push(
                url: url,
                title: title,
                headers: headers,
                interceptPrefixes: interceptPrefixes,
                closeWhenLaunch: closeWhenLaunch
            )
            deliver(window, callbackId, BridgeResult.ok())
        }
    }

    // MARK: - v1 八项扩展

    /// 复制文本到系统剪贴板（v1 §4.3）。
    private func setClipboard(callbackId: String, paramsJson: String, window: BridgeWindow) {
        let text = BridgeParams.string(paramsJson, "text")
        // 日志脱敏：剪贴板文本属敏感输入，只记录长度不记录内容
        window.stack.onStatus("setClipboard {text: <\(text.count) chars>}")
        guard !text.isEmpty else {
            deliver(window, callbackId, BridgeResult.parameterError("缺少文本（text）"))
            return
        }
        UIPasteboard.general.string = text
        deliver(window, callbackId, BridgeResult.ok())
    }

    /// 地图导航（v1 §4.5）：iOS 打开 Apple Maps 驾车导航。
    private func openMapNavigation(callbackId: String, paramsJson: String, window: BridgeWindow) {
        window.stack.onStatus("openMapNavigation \(paramsJson)")
        guard let nav = BridgeParams.mapNavigation(paramsJson) else {
            deliver(window, callbackId, BridgeResult.parameterError("缺少或非法的 latitude/longitude（需为数字）"))
            return
        }
        var components = URLComponents(string: "https://maps.apple.com/")
        components?.queryItems = [
            URLQueryItem(name: "daddr", value: "\(nav.latitude),\(nav.longitude)\(nav.name.map { "(\($0))" } ?? "")"),
            URLQueryItem(name: "dirflg", value: "d")
        ]
        guard let url = components?.url else {
            deliver(window, callbackId, BridgeResult.parameterError("invalid coordinates"))
            return
        }
        UIApplication.shared.open(url, options: [:]) { [weak self, weak window] opened in
            DispatchQueue.main.async {
                guard let self, let window else { return }
                self.deliver(
                    window,
                    callbackId,
                    opened ? BridgeResult.ok() : BridgeResult.failure(BridgeResult.codeFail, "无可用地图应用")
                )
            }
        }
    }

    /// 设备信息（v1 §4.7）：deviceId 用 identifierForVendor 占位（契约允许拿不到时传空串）。
    private func getSystemInfo(callbackId: String, window: BridgeWindow) {
        window.stack.onStatus("getSystemInfo")
        let device = UIDevice.current
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        deliver(
            window,
            callbackId,
            BridgeResult.systemInfo(
                deviceId: device.identifierForVendor?.uuidString ?? "",
                appVersion: version,
                systemVersion: device.systemVersion,
                model: device.model
            )
        )
    }

    /// 设置宿主标题（v1 §4.10.1）：写当前窗口导航栏标题；无栏窗口仅记日志（不造栏）。
    private func setTitle(callbackId: String, paramsJson: String, window: BridgeWindow) {
        window.stack.onStatus("setTitle \(paramsJson)")
        let title = BridgeParams.string(paramsJson, "title")
        let applied = window.setNavBarTitle(title)
        window.stack.onStatus(applied ? "导航栏标题已设置：\(title)" : "无导航栏窗口，setTitle 仅记录：\(title)")
        deliver(window, callbackId, BridgeResult.ok(["title": title]))
    }

    /// 分享（v1 §4.10.4）：系统分享面板；icon 为图片链接，demo 仅记录不下载。
    private func openShare(callbackId: String, paramsJson: String, window: BridgeWindow) {
        window.stack.onStatus("openShare")
        guard let share = BridgeParams.share(paramsJson) else {
            deliver(window, callbackId, BridgeResult.parameterError("缺少 message 或 actionUrl"))
            return
        }
        // 与 Android 口径一致：分享正文 = message + 换行 + actionUrl（title / icon 仅记录）
        let text = "\(share.message)\n\(share.actionUrl)"
        var items: [Any] = [text]
        if let url = BridgeConfig.lenientURL(share.actionUrl) { items.append(url) }
        let activity = UIActivityViewController(activityItems: items, applicationActivities: nil)
        let presenter = window.stack.container?.presentedViewController ?? window.stack.container
        activity.popoverPresentationController?.sourceView = presenter?.view
        presenter?.present(activity, animated: true)
        deliver(window, callbackId, BridgeResult.ok())
    }

    // MARK: - v3 两项

    /// 设置状态栏样式（v3 §4.6）：`{ dark: boolean }`，同一次页面访问内以最后一次为准；入参非法回 -3。
    private func setSystemBarStyle(callbackId: String, paramsJson: String, window: BridgeWindow) {
        guard let dark = BridgeParams.bool(paramsJson, "dark") else {
            deliver(window, callbackId, BridgeResult.parameterError("缺少或非法的 dark（需为 boolean）"))
            return
        }
        window.stack.onStatus("setSystemBarStyle {dark: \(dark)}")
        window.stack.systemBars.setStatusBarStyle(dark: dark)
        window.stack.onStatus(dark ? "状态栏样式：深色背景 → 浅色图标" : "状态栏样式：浅色背景 → 深色图标")
        deliver(window, callbackId, BridgeResult.ok())
    }
}
