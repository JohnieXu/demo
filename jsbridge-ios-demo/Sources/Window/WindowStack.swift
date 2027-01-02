import UIKit

/// 系统栏宿主（对齐 Android `SystemBarController`，JSD-005 v3 §4.5 / §4.6 / §5.3-6）：容器形态 A/B + 高度 + 状态栏样式。
///
/// - A 非沉浸（默认）：窗口容器完全位于安全区内（状态栏下方开始、底部安全区上方结束），高度恒回 0；
/// - B 沉浸：窗口容器延伸到状态栏与底部安全区之下，`getSystemBarHeight` 返回真实安全区高度，
///   页面内 CSS `env(safe-area-inset-*)` 与桥值一致（iOS 上 CSS 像素 = pt，无需换算）。
final class SystemBars {
    private weak var container: ContainerViewController?

    private(set) var immersive = false

    init(container: ContainerViewController) {
        self.container = container
    }

    /// 状态栏高度（CSS 像素）：非沉浸形态恒回 0。
    var statusBarHeight: Double {
        immersive ? Double(container?.view.safeAreaInsets.top ?? 0) : 0
    }

    /// 底部安全区高度（CSS 像素）：非沉浸形态恒回 0。
    var bottomSafeAreaHeight: Double {
        immersive ? Double(container?.view.safeAreaInsets.bottom ?? 0) : 0
    }

    /// 容器形态切换：立即生效于当前容器（v3 §5.3-6）。
    func setImmersive(_ on: Bool) {
        guard on != immersive else { return }
        immersive = on
        container?.applyContainerForm()
    }

    /// 状态栏样式（v3 §4.6）：dark = 页面顶部深色背景 → 状态栏文字 / 图标浅色；dark = false → 深色图标。
    func setStatusBarStyle(dark: Bool) {
        container?.prefersDarkStatusBar = dark
    }

    /// 当前状态栏图标是否为深色（浅色背景语义）。
    var isStatusBarIconsDark: Bool {
        !(container?.prefersDarkStatusBar ?? false)
    }

    /// 形态与数值描述（日志 / 冒烟用）。
    func describe() -> String {
        "形态=\(immersive ? "B 沉浸" : "A 非沉浸")｜状态栏=\(statusBarHeight)pt｜底部安全区=\(bottomSafeAreaHeight)pt｜图标=\(isStatusBarIconsDark ? "深" : "浅")"
    }
}

/// 窗口栈（对齐 Android `WindowStack`，开发方案 §3.3）：单容器内多 WebView。
///
/// - 根窗口：默认前缀 + closeWhenLaunch=false（容器级 tel:/weixin:// 等放行，v2 §5.1）；永不建栏；
/// - pushWindow 窗口：按入参；导航栏按 NavBarPolicy 决策（iOS 以 UINavigationBar 承载，保持 iOS 风格）；
/// - pop(window) 关闭指定窗口；栈空 → 关闭容器回入口页；
/// - 返回：top 可后退 → goBack；栈 >1 → 弹栈；否则交还容器退出。
final class WindowStack {
    private(set) var windows: [BridgeWindow] = []

    /// 调试面板「pushWindow 导航栏」总闸（REQ-012）：只影响之后新开的窗口；默认开；会话内有效。
    var masterNavBarEnabled = true

    let systemBars: SystemBars

    /// 状态日志入口（容器切主线程写入 StatusLog）。
    var onStatus: (String) -> Void = { _ in }

    /// 栈空：关闭容器回入口页。
    var onEmpty: () -> Void = {}

    /// 唤端失败等即时提示（Android 为 Toast）。
    var onToast: (String) -> Void = { _ in }

    /// 顶层窗口 URL 变化（面板打开期间刷新副标题）。
    var onTopURLChanged: () -> Void = {}

    /// 当前定位 provider（由容器按档位提供）。
    var locationProvider: () -> LocationProvider = { MockLocationProvider() }

    /// 容器（供桥能力从窗口栈定位到呈现分享面板的 VC）；weak，生命周期由导航栈持有。
    weak var container: ContainerViewController?

    init(container: ContainerViewController) {
        self.container = container
        self.systemBars = SystemBars(container: container)
    }

    var top: BridgeWindow? { windows.last }
    var size: Int { windows.count }

    /// 根窗口：按入口默认 URL 创建，挂默认前缀、closeWhenLaunch=false。
    func pushRoot(url: URL) {
        let window = BridgeWindow(
            stack: self,
            spec: BridgeWindow.Spec(
                initialURL: url,
                title: nil,
                headers: [:],
                interceptPrefixes: BridgeConfig.defaultInterceptPrefixes,
                closeWhenLaunch: false,
                isRoot: true
            )
        )
        windows.append(window)
        container?.addWindowView(window, animated: false)
        window.load()
        onStatus("窗口栈：\(windows.count)（根窗口）")
    }

    /// pushWindow 新窗口（v2 §4.3）：headers 仅首次加载附加。
    func push(url: URL, title: String?, headers: [String: String], interceptPrefixes: [String], closeWhenLaunch: Bool) {
        let window = BridgeWindow(
            stack: self,
            spec: BridgeWindow.Spec(
                initialURL: url,
                title: title,
                headers: headers,
                interceptPrefixes: interceptPrefixes,
                closeWhenLaunch: closeWhenLaunch,
                isRoot: false
            )
        )
        let spec = window.navSpec
        let nav = spec.show
            ? "有（\(spec.reason)\(spec.followPageTitle ? "，跟随网页标题" : "")）"
            : "无（\(spec.reason)）"
        let headerKeys = headers.keys.sorted().joined(separator: ",")
        let referer = headers["Referer"] ?? headers["referer"] ?? ""
        onStatus(
            "pushWindow 开窗：\(url.host ?? "")｜导航栏=\(nav)｜前缀=\(interceptPrefixes)｜自动关窗=\(closeWhenLaunch)｜headers=[\(headerKeys)]｜Referer=\(referer)"
        )
        windows.append(window)
        container?.addWindowView(window, animated: true)
        window.load()
        onStatus("窗口栈：\(windows.count)")
    }

    /// 关闭指定窗口（popWindow / 自动关窗）；栈空且 notifyEmpty → 关闭容器。
    func pop(_ window: BridgeWindow, notifyEmpty: Bool = true, animated: Bool = true) {
        guard let index = windows.firstIndex(where: { $0 === window }) else { return }
        windows.remove(at: index)
        if let container {
            container.removeWindowView(window, animated: animated) { window.destroy() }
        } else {
            // 容器已释放（deinit 期间 weak 引用已清零）：直接销毁窗口，避免 WebView 残留
            window.destroy()
        }
        onStatus("窗口栈：\(windows.count)（已关闭 1 个窗口）")
        if windows.isEmpty && notifyEmpty { onEmpty() }
    }

    /// 返回：top 可后退则后退；栈 >1 弹栈；否则 false（容器退出回入口）。
    func onBackPressed() -> Bool {
        guard let current = top else { return false }
        let history = current.webView.backForwardList
        let canBack = !history.backList.isEmpty
        let total = history.backList.count + 1 + history.forwardList.count
        onStatus("返回键：栈=\(windows.count)｜可后退=\(canBack)｜历史=\(history.backList.count)/\(total)")
        if canBack {
            current.webView.goBack()
            return true
        }
        if windows.count > 1 {
            pop(current)
            return true
        }
        return false
    }

    /// 重置为根窗口并加载 url（地址栏「加载」/「重载默认页」）；弹空不触发关容器。
    func reset(url: URL) {
        while let last = windows.last { pop(last, notifyEmpty: false, animated: false) }
        pushRoot(url: url)
    }

    /// 容器销毁时释放全部窗口（避免 WebView 残留）。
    func dispose() {
        while let last = windows.last { pop(last, notifyEmpty: false, animated: false) }
    }
}
