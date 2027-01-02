import UIKit
import WebKit

/// 一个窗口 = 根视图（可选 UINavigationBar + WKWebView）+ 绑定该 WebView 的 JsBridge 实例 + 拦截策略
///（对齐 Android `BridgeWindow`，开发方案 §3.3 / §3.4）。
///
/// 职责：
/// - 每个窗口独立 WKWebViewConfiguration：atDocumentStart 注入 loader.js 与 __amapNative 兼容层（覆盖跳域名后的新文档）；
/// - 导航拦截顺序（**前缀拦截先于白名单**，否则 scheme 会被白名单先吞掉）：
///   ① 主框架 → 命中 interceptPrefixes → 取消加载 + 异步唤端（closeWhenLaunch 成功后异步关窗一次）；
///   ② http/https → DEBUG 虚拟主机映射内置页面 / 白名单放行 / 拦截；
///   ③ 内置 file 页面放行；其余 scheme → 拦截并记录；
/// - pop 时 removeView + 释放 WebView，避免多 WebView 内存累积；
/// - 导航栏：根窗口永不建栏；pushWindow 窗口按 NavBarPolicy 决策（有栏时 iOS 原生 UINavigationBar + 返回键），
///   导航栏返回键与容器边缘返回手势同语义。
final class BridgeWindow: UIView {
    struct Spec {
        let initialURL: URL
        let title: String?
        let headers: [String: String]
        let interceptPrefixes: [String]
        let closeWhenLaunch: Bool
        let isRoot: Bool
    }

    let stack: WindowStack
    let spec: Spec

    /// 导航栏决策：根窗口永不建栏；pushWindow 窗口按 NavBarPolicy 五级规则。
    let navSpec: NavBarPolicy.Spec

    let webView: WKWebView

    private let bridge = JsBridge()
    private var navBar: UINavigationBar?
    private let navigationItem = UINavigationItem()
    private var titleObservation: NSKeyValueObservation?

    /// 当前以 loadHTMLString 载入的虚拟主机 URL：其导航策略回调放行（防重入）。
    private var pendingVirtualLoad: URL?

    /// 自动关窗只执行一次（防重复命中前缀误关上层收银台）。
    private(set) var autoClosed = false

    /// 窗口已销毁：迟到的桥回调（如定位超时回调）不得再触碰 WebView。
    private(set) var destroyed = false

    private static let loaderSource: String? = {
        guard let url = BridgeConfig.bundledPageURL("loader.js") else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }()

    init(stack: WindowStack, spec: Spec) {
        self.stack = stack
        self.spec = spec
        self.navSpec = spec.isRoot
            ? NavBarPolicy.Spec(show: false, title: nil, followPageTitle: false, reason: "根窗口")
            : NavBarPolicy.resolve(masterOn: stack.masterNavBarEnabled, title: spec.title, url: spec.initialURL.absoluteString)

        let bridge = JsBridge()
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.addUserScript(WKUserScript(
            source: JsBridge.compatibilityScript(),
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        ))
        if let loader = Self.loaderSource {
            configuration.userContentController.addUserScript(WKUserScript(
                source: loader,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            ))
        } else {
            stack.onStatus("读取 loader.js 失败：内置资源缺失")
        }
        configuration.userContentController.add(bridge, name: JsBridge.messageHandlerName)

        self.bridge = bridge
        self.webView = WKWebView(frame: .zero, configuration: configuration)

        super.init(frame: .zero)

        bridge.window = self
        buildRootView()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("Storyboard is not used in this demo.")
    }

    // MARK: - 根布局

    /// 构建根视图：有栏时顶部 UINavigationBar（返回键 + 标题），下方 WebView 占满剩余。
    private func buildRootView() {
        backgroundColor = Palette.surface

        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.navigationDelegate = self
        webView.backgroundColor = UIColor(red: 0xF5 / 255, green: 0xF6 / 255, blue: 0xF8 / 255, alpha: 1)
        webView.scrollView.backgroundColor = webView.backgroundColor
        // 安全区由容器形态与页面 env(safe-area-inset-*) 决定，不让 ScrollView 再叠加系统内边距（形态 B 下避免双重避让）
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.allowsLinkPreview = false
        addSubview(webView)

        var constraints = [
            webView.leadingAnchor.constraint(equalTo: leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ]

        if navSpec.show {
            let bar = UINavigationBar()
            bar.translatesAutoresizingMaskIntoConstraints = false
            let appearance = UINavigationBarAppearance()
            appearance.configureWithOpaqueBackground()
            appearance.backgroundColor = Palette.surface
            appearance.shadowColor = .clear
            appearance.titleTextAttributes = [.foregroundColor: Palette.onSurface]
            appearance.largeTitleTextAttributes = [.foregroundColor: Palette.onSurface]
            bar.standardAppearance = appearance
            bar.scrollEdgeAppearance = appearance
            bar.compactAppearance = appearance
            bar.tintColor = Palette.primary

            navigationItem.title = navSpec.title ?? ""
            navigationItem.leftBarButtonItem = backBarButtonItem
            bar.setItems([navigationItem], animated: false)
            addSubview(bar)
            navBar = bar

            constraints.append(contentsOf: [
                bar.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor),
                bar.leadingAnchor.constraint(equalTo: leadingAnchor),
                bar.trailingAnchor.constraint(equalTo: trailingAnchor),
                webView.topAnchor.constraint(equalTo: bar.bottomAnchor)
            ])

            if navSpec.followPageTitle {
                // h5Title=1 模式持续跟随网页标题（含 SPA 路由切换；PRD D8）
                titleObservation = webView.observe(\.title, options: [.new]) { [weak self] webView, _ in
                    self?.navigationItem.title = webView.title ?? ""
                }
            }
        } else {
            constraints.append(webView.topAnchor.constraint(equalTo: topAnchor))
        }

        NSLayoutConstraint.activate(constraints)
    }

    /// iOS 风格返回键（chevron + 「返回」），与容器边缘返回手势同一语义。
    private var backBarButtonItem: UIBarButtonItem {
        let button = UIButton(type: .system)
        var configuration = UIButton.Configuration.plain()
        configuration.image = UIImage(systemName: "chevron.backward")
        configuration.title = "返回"
        configuration.imagePadding = 2
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8)
        configuration.baseForegroundColor = Palette.primary
        button.configuration = configuration
        button.addTarget(self, action: #selector(backTapped), for: .touchUpInside)
        button.accessibilityLabel = "返回"
        button.sizeToFit()
        return UIBarButtonItem(customView: button)
    }

    @objc private func backTapped() {
        // 与系统返回同一语义（PRD D11）：可后退 → 页面 history.back（经 stack.onBackPressed）；否则关闭当前窗口
        if !stack.onBackPressed() { stack.onEmpty() }
    }

    // MARK: - 加载 / 回调 / 标题

    /// 首次加载：headers 仅本次附加（契约 §4.3，后续跳转不主动追加）。
    func load() {
        if let asset = BridgeConfig.virtualAsset(for: spec.initialURL) {
            loadVirtual(spec.initialURL, asset: asset)
            return
        }
        if spec.initialURL.isFileURL {
            webView.loadFileURL(spec.initialURL, allowingReadAccessTo: spec.initialURL.deletingLastPathComponent())
            return
        }
        var request = URLRequest(url: spec.initialURL)
        spec.headers.forEach { request.setValue($0.value, forHTTPHeaderField: $0.key) }
        webView.load(request)
    }

    /// DEBUG 虚拟主机（JSD-002 D-16）：https://demo.local/<asset> → 内置页面。
    /// iOS 无 shouldInterceptRequest，改用 loadHTMLString(baseURL:)：文档 URL / location.href 仍为虚拟 https 地址。
    private func loadVirtual(_ url: URL, asset: String) {
        guard let fileURL = BridgeConfig.bundledPageURL(asset), let html = try? String(contentsOf: fileURL, encoding: .utf8) else {
            stack.onStatus("虚拟主机页面缺失：\(asset)")
            return
        }
        // 验证 pushWindow headers 仅首次加载附加（脱敏：只记 key 与 Referer）
        let keys = spec.headers.keys.sorted().joined(separator: ",")
        stack.onStatus("虚拟主机命中：\(asset)｜请求头=[\(keys)]｜Referer=\(spec.headers["Referer"] ?? "")")
        pendingVirtualLoad = url
        webView.loadHTMLString(html, baseURL: url)
    }

    /// 更新本窗口导航栏标题（setTitle 桥）；无栏窗口返回 false（调用方仅记日志，不造栏）。
    @discardableResult
    func setNavBarTitle(_ title: String) -> Bool {
        guard navBar != nil else { return false }
        navigationItem.title = title
        return true
    }

    /// 回调结果回传 JS：window.__jsbCallbacks[id](resultJson)；窗口已销毁则丢弃（页面已不存在）。
    func deliver(callbackId: String, resultJson: String) {
        guard !destroyed, let callbackLiteral = BridgeResult.javaScriptString(callbackId) else { return }
        let script = "(function(){var r=window.\(BridgeConfig.callbackRegistry);if(r&&r[\(callbackLiteral)]){r[\(callbackLiteral)](\(resultJson));}})();"
        webView.evaluateJavaScript(script, completionHandler: nil)
    }

    /// 标记自动关窗（同一窗口只关一次）。
    func markAutoClosed() -> Bool {
        if autoClosed { return false }
        autoClosed = true
        return true
    }

    /// 异步唤端：取消本次加载后把完整链接交系统；成功 → 按 closeWhenLaunch 异步关窗；失败 → 提示并保留窗口。
    private func launchExternal(_ absolute: String) {
        guard let url = URL(string: absolute) else {
            stack.onStatus("唤端失败：链接无法解析")
            return
        }
        UIApplication.shared.open(url, options: [:]) { [weak self] opened in
            DispatchQueue.main.async {
                guard let self, !self.destroyed else { return }
                if opened {
                    self.stack.onStatus("唤端成功：\(absolute.prefix(48))")
                    if self.spec.closeWhenLaunch && self.markAutoClosed() {
                        // 不在拦截回调内同步销毁 WebView：再 post 一轮后关窗
                        self.stack.pop(self)
                    }
                } else {
                    self.stack.onStatus("唤端失败：未安装对应应用")
                    self.stack.onToast("未安装对应应用或无法唤起")
                }
            }
        }
    }

    /// 销毁窗口资源（从容器移除后调用）。
    func destroy() {
        destroyed = true
        titleObservation?.invalidate()
        titleObservation = nil
        webView.stopLoading()
        webView.navigationDelegate = nil
        webView.configuration.userContentController.removeScriptMessageHandler(forName: JsBridge.messageHandlerName)
        webView.configuration.userContentController.removeAllUserScripts()
        removeFromSuperview()
    }
}

// MARK: - WKNavigationDelegate

extension BridgeWindow: WKNavigationDelegate {
    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        // iframe 内跳转不拦截
        let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true
        guard isMainFrame, let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }

        // 本窗口自行发起的虚拟主机 HTML 载入（loadHTMLString）直接放行
        if url == pendingVirtualLoad {
            decisionHandler(.allow)
            return
        }

        let absolute = url.absoluteString

        // ① 唤端前缀：先于白名单判断（weixin:// 等无 host，白名单必判 false）
        if let prefix = spec.interceptPrefixes.first(where: { absolute.hasPrefix($0) }) {
            stack.onStatus("唤端拦截：\(absolute.prefix(60))")
            decisionHandler(.cancel)
            DispatchQueue.main.async { self.launchExternal(absolute) }
            return
        }

        let scheme = url.scheme?.lowercased() ?? ""
        switch scheme {
        case "http", "https":
            // ② 普通页面：DEBUG 虚拟主机 → 内置页面；白名单放行 / 拦截
            if let asset = BridgeConfig.virtualAsset(for: url) {
                decisionHandler(.cancel)
                loadVirtual(url, asset: asset)
            } else if BridgeConfig.isAllowed(url) {
                stack.onStatus("放行跳转：\(url.host ?? "")")
                decisionHandler(.allow)
            } else {
                stack.onStatus("⛔ 已拦截非白名单域名：\(url.host ?? "")")
                decisionHandler(.cancel)
            }
        case "file":
            // 内置页面之间的相对链接（Bundle 资源目录已授予读访问）
            decisionHandler(.allow)
        default:
            // ③ 未命中前缀的其他 scheme：不唤端，仅拦截记录
            stack.onStatus("⛔ 未放行 scheme：\(scheme)")
            decisionHandler(.cancel)
        }
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        guard let url = webView.url else { return }
        stack.onStatus("加载中：\(url.absoluteString.prefix(80))")
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        pendingVirtualLoad = nil
        if let url = webView.url {
            stack.onStatus("已加载：\(url.absoluteString.prefix(80))")
        }
        if stack.top === self { stack.onTopURLChanged() }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        logFailure(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        logFailure(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        stack.onStatus("WebContent 进程已终止（页面可能需要重载）")
    }

    /// 拦截取消（NSURLErrorCancelled）与窗口销毁引发的失败不算加载失败。
    private func logFailure(_ error: Error) {
        let nsError = error as NSError
        guard !destroyed, nsError.code != NSURLErrorCancelled else { return }
        pendingVirtualLoad = nil
        stack.onStatus("加载失败：\(nsError.localizedDescription)")
    }
}
