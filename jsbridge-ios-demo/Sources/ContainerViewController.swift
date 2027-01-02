import CoreLocation
import UIKit

/// WebView 容器（对齐 Android `MainActivity` / `activity_main.xml`）：窗口栈占满 + 可拖动贴边的胶囊「调试」FAB（数字未读）
/// + 调试面板（iOS sheet 承载：头部「返回入口」+ 地址 / 定位 / 窗口 / 日志四卡）。
///
/// 职责边界：
/// - 按入口决定根窗口默认 URL（自测页 / C 端联调登录页）；
/// - 页面加载受白名单约束（只管主框架页面加载，不管 XHR）；
/// - 调试能力全部在面板内：地址 / 定位档位 / 授予定位于 / 清空与复制日志 / pushWindow 导航栏总闸 / 容器形态 A/B；
/// - 返回（面板返回手势 / 边缘右滑 / 导航栏返回键）：面板打开 → 先关面板；否则窗口栈语义；根窗口 → 关闭容器回入口；
/// - 状态日志走 StatusLog（环形 200 行 + 时间戳 + 系统日志同步）；面板关闭期间新日志以 FAB 徽标提示。
final class ContainerViewController: UIViewController, UIGestureRecognizerDelegate {
    let entry: String
    let statusLog = StatusLog()

    private(set) var locationTier: LocationTier = .mock
    private var locationProvider: LocationProvider = MockLocationProvider()
    private let permissionManager = CLLocationManager()

    private let windowContainer = UIView()
    private let fabWrap = UIView()
    private let fabButton = UIButton(type: .system)
    private let fabBadge = PaddingLabel()
    private var fabPositioned = false
    private var formConstraintsA: [NSLayoutConstraint] = []
    private var formConstraintsB: [NSLayoutConstraint] = []
    private var panel: DebugPanelViewController?
    private var panelPresented = false
    private var toastLabel: UILabel?
    private var edgeBackRecognizer: UIScreenEdgePanGestureRecognizer?

    private(set) lazy var stack = WindowStack(container: self)

    /// 状态栏样式（v3 §4.6）：true = 深色背景 → 浅色图标。
    var prefersDarkStatusBar = false {
        didSet { setNeedsStatusBarAppearanceUpdate() }
    }

    init(entry: String) {
        self.entry = entry
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("Storyboard is not used in this demo.")
    }

    override var preferredStatusBarStyle: UIStatusBarStyle {
        prefersDarkStatusBar ? .lightContent : .darkContent
    }

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Palette.surface
        view.tintColor = Palette.primary
        title = "JSB"

        windowContainer.translatesAutoresizingMaskIntoConstraints = false
        windowContainer.clipsToBounds = true
        view.addSubview(windowContainer)
        NSLayoutConstraint.activate([
            windowContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            windowContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        // 形态 A 非沉浸（默认）：内容区位于安全区内；形态 B 沉浸：内容延伸到状态栏与底部安全区之下
        formConstraintsA = [
            windowContainer.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            windowContainer.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ]
        formConstraintsB = [
            windowContainer.topAnchor.constraint(equalTo: view.topAnchor),
            windowContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ]
        formConstraintsA.forEach { $0.isActive = true }

        setupFab()
        setupEdgeBack()

        stack.onStatus = { [weak self] message in self?.appendStatus(message) }
        stack.onEmpty = { [weak self] in self?.exitToEntry() }
        stack.onToast = { [weak self] message in self?.showToast(message) }
        stack.onTopURLChanged = { [weak self] in self?.panel?.render() }
        stack.locationProvider = { [weak self] in self?.locationProvider ?? MockLocationProvider() }

        appendStatus("就绪｜定位档位：\(locationProvider.tier.label)")
        stack.pushRoot(url: defaultURL)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
        // 容器自带边缘返回手势（与 Android 返回键同语义），关闭导航控制器的交互式返回以免直接绕过窗口栈
        navigationController?.interactivePopGestureRecognizer?.isEnabled = false
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if fabPositioned {
            clampFab()
        } else {
            fabPositioned = true
            layoutFabAtDefaultPosition()
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isMovingFromParent { stack.dispose() }
    }

    deinit {
        stack.dispose()
    }

    // MARK: - 容器形态

    var defaultURL: URL { BridgeConfig.defaultURL(for: entry) }

    var topURL: URL? { stack.top?.webView.url }

    /// 面板副标题：按栈深显示「根窗口」/「窗口 N」+ 当前 URL 简写。
    var panelSubtitle: String {
        let prefix = stack.size <= 1 ? "根窗口" : "窗口 \(stack.size)"
        let shown = UrlDisplay.short(topURL?.absoluteString)
        return "\(prefix) · \(shown.isEmpty ? UrlDisplay.short(defaultURL.absoluteString) : shown)"
    }

    /// 形态 A/B 切换（v3 §5.3-6）：重新落位窗口容器约束；页面侧 env(safe-area-inset-*) 与桥值随形态返回 0 或真实值。
    func applyContainerForm() {
        let immersive = stack.systemBars.immersive
        NSLayoutConstraint.deactivate(immersive ? formConstraintsA : formConstraintsB)
        NSLayoutConstraint.activate(immersive ? formConstraintsB : formConstraintsA)
        view.setNeedsLayout()
    }

    // MARK: - 窗口视图进出（带 iOS 原生推入 / 弹出过渡）

    func addWindowView(_ window: BridgeWindow, animated: Bool) {
        window.translatesAutoresizingMaskIntoConstraints = false
        windowContainer.addSubview(window)
        NSLayoutConstraint.activate([
            window.topAnchor.constraint(equalTo: windowContainer.topAnchor),
            window.leadingAnchor.constraint(equalTo: windowContainer.leadingAnchor),
            window.trailingAnchor.constraint(equalTo: windowContainer.trailingAnchor),
            window.bottomAnchor.constraint(equalTo: windowContainer.bottomAnchor)
        ])
        windowContainer.layoutIfNeeded()
        if animated {
            let width = windowContainer.bounds.width
            window.transform = CGAffineTransform(translationX: width, y: 0)
            UIView.animate(withDuration: 0.3) { window.transform = .identity }
        }
    }

    func removeWindowView(_ window: BridgeWindow, animated: Bool, completion: @escaping () -> Void) {
        if animated {
            let width = windowContainer.bounds.width
            UIView.animate(
                withDuration: 0.25,
                animations: { window.transform = CGAffineTransform(translationX: width, y: 0) },
                completion: { _ in
                    window.removeFromSuperview()
                    completion()
                }
            )
        } else {
            window.removeFromSuperview()
            completion()
        }
    }

    // MARK: - 返回

    /// 返回：面板打开先关面板；否则窗口栈语义（可后退 → goBack；栈 >1 → 关窗）；根窗口 → 关闭容器回入口。
    func onBackPressed() {
        if panelPresented {
            dismissPanel()
        } else if !stack.onBackPressed() {
            exitToEntry()
        }
    }

    func exitToEntry() {
        if panelPresented {
            dismissPanel { [weak self] in self?.navigationController?.popViewController(animated: true) }
        } else {
            navigationController?.popViewController(animated: true)
        }
    }

    private func setupEdgeBack() {
        let recognizer = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(edgeBack(_:)))
        recognizer.edges = .left
        recognizer.delegate = self
        edgeBackRecognizer = recognizer
        view.addGestureRecognizer(recognizer)
    }

    @objc private func edgeBack(_ recognizer: UIScreenEdgePanGestureRecognizer) {
        if recognizer.state == .began { onBackPressed() }
    }

    /// FAB 拖动与边缘返回互斥：起点落在 FAB 上时不触发返回。
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard gestureRecognizer === edgeBackRecognizer else { return true }
        return !fabWrap.frame.contains(gestureRecognizer.location(in: view))
    }

    // MARK: - FAB「调试」（可拖动贴边 + 数字未读）

    private func setupFab() {
        fabWrap.addSubview(fabButton)
        var configuration = UIButton.Configuration.filled()
        configuration.title = "调试"
        configuration.image = UIImage(systemName: "slider.horizontal.3")
        configuration.imagePlacement = .leading
        configuration.imagePadding = 6
        configuration.cornerStyle = .capsule
        configuration.baseBackgroundColor = Palette.surfaceContainerHigh
        configuration.baseForegroundColor = Palette.primary
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 14)
        configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = UIFont.systemFont(ofSize: 15, weight: .semibold)
            return outgoing
        }
        fabButton.configuration = configuration
        fabButton.translatesAutoresizingMaskIntoConstraints = false
        fabButton.layer.shadowColor = UIColor.black.cgColor
        fabButton.layer.shadowOpacity = 0.15
        fabButton.layer.shadowRadius = 6
        fabButton.layer.shadowOffset = CGSize(width: 0, height: 3)
        fabButton.addTarget(self, action: #selector(fabTapped), for: .touchUpInside)
        fabButton.isAccessibilityElement = true
        fabButton.accessibilityLabel = "打开调试面板"

        fabBadge.font = UIFont.systemFont(ofSize: 10.5, weight: .bold)
        fabBadge.textColor = .white
        fabBadge.backgroundColor = .systemRed
        fabBadge.textAlignment = .center
        fabBadge.insets = UIEdgeInsets(top: 2, left: 5, bottom: 2, right: 5)
        fabBadge.layer.cornerRadius = 9
        fabBadge.layer.cornerCurve = .continuous
        fabBadge.layer.masksToBounds = true
        fabBadge.translatesAutoresizingMaskIntoConstraints = false
        fabBadge.isHidden = true
        fabBadge.accessibilityLabel = "未读日志"

        // clipChildren=false：徽标压在胶囊右上角外侧
        fabWrap.clipsToBounds = false
        fabWrap.addSubview(fabBadge)
        NSLayoutConstraint.activate([
            fabButton.topAnchor.constraint(equalTo: fabWrap.topAnchor),
            fabButton.leadingAnchor.constraint(equalTo: fabWrap.leadingAnchor),
            fabButton.bottomAnchor.constraint(equalTo: fabWrap.bottomAnchor),
            fabButton.trailingAnchor.constraint(equalTo: fabWrap.trailingAnchor),
            fabBadge.centerXAnchor.constraint(equalTo: fabWrap.trailingAnchor),
            fabBadge.centerYAnchor.constraint(equalTo: fabWrap.topAnchor),
            fabBadge.heightAnchor.constraint(greaterThanOrEqualToConstant: 18)
        ])

        // 拖动 / 贴边作用于整个容器，徽标随之移动
        fabWrap.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(fabPan(_:))))
        view.addSubview(fabWrap)
    }

    private func layoutFabAtDefaultPosition() {
        var size = fabWrap.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        if size.width <= 0 || size.height <= 0 { size = fabButton.intrinsicContentSize }
        let x = view.bounds.width - size.width - 16
        let y = view.bounds.height - view.safeAreaInsets.bottom - size.height - 16
        fabWrap.frame = CGRect(origin: CGPoint(x: x, y: y), size: size)
    }

    private func clampFab() {
        let size = fabWrap.bounds.size
        guard size.width > 0, size.height > 0, view.bounds.width > 0 else { return }
        let minX: CGFloat = 0
        let maxX = max(minX, view.bounds.width - size.width)
        let minY = view.safeAreaInsets.top
        let maxY = max(minY, view.bounds.height - view.safeAreaInsets.bottom - size.height)
        let x = min(max(fabWrap.frame.minX, minX), maxX)
        let y = min(max(fabWrap.frame.minY, minY), maxY)
        fabWrap.frame = CGRect(origin: CGPoint(x: x, y: y), size: size)
    }

    @objc private func fabTapped() {
        openPanel()
    }

    @objc private func fabPan(_ recognizer: UIPanGestureRecognizer) {
        let translation = recognizer.translation(in: view)
        switch recognizer.state {
        case .changed:
            fabWrap.center = CGPoint(x: fabWrap.center.x + translation.x, y: fabWrap.center.y + translation.y)
            recognizer.setTranslation(.zero, in: view)
            clampFab()
        case .ended, .cancelled:
            snapFabToEdge()
        default:
            break
        }
    }

    private func snapFabToEdge() {
        let targetX = fabWrap.frame.midX < view.bounds.midX ? 0 : view.bounds.width - fabWrap.bounds.width
        UIView.animate(withDuration: 0.15) {
            self.fabWrap.frame.origin.x = targetX
        }
    }

    // MARK: - 状态日志 / 未读徽标

    func appendStatus(_ message: String) {
        statusLog.append(message)
        if Thread.isMainThread {
            renderStatus()
        } else {
            DispatchQueue.main.async { self.renderStatus() }
        }
    }

    private func renderStatus() {
        if panelPresented { panel?.render() } else { renderBadge() }
    }

    /// FAB 数字未读：面板关闭且 unreadCount > 0 时显示数字胶囊。
    func renderBadge() {
        let count = statusLog.unreadCount
        fabBadge.text = "\(count)"
        fabBadge.isHidden = !(count > 0 && !panelPresented)
        fabBadge.accessibilityLabel = "\(count) 条未读日志"
    }

    /// 即时提示（Android 为 Toast）。
    private func showToast(_ message: String) {
        toastLabel?.removeFromSuperview()
        let label = PaddingLabel()
        label.text = message
        label.font = .preferredFont(forTextStyle: .footnote)
        label.textColor = .white
        label.backgroundColor = UIColor(white: 0.2, alpha: 0.92)
        label.insets = UIEdgeInsets(top: 8, left: 14, bottom: 8, right: 14)
        label.layer.cornerRadius = 14
        label.layer.cornerCurve = .continuous
        label.layer.masksToBounds = true
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            label.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -80)
        ])
        toastLabel = label
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak label] in
            UIView.animate(withDuration: 0.2, animations: { label?.alpha = 0 }) { _ in label?.removeFromSuperview() }
        }
    }

    // MARK: - 调试面板

    func openPanel() {
        guard panel == nil else { return }
        let controller = DebugPanelViewController(container: self)
        controller.modalPresentationStyle = .pageSheet
        if let sheet = controller.sheetPresentationController {
            // 对齐 Android BottomSheet 默认展开（大高度），可下拉到中等高度
            sheet.detents = [.large(), .medium()]
            sheet.prefersGrabberVisible = true
            sheet.prefersScrollingExpandsWhenScrolledToEdge = false
        }
        panel = controller
        statusLog.markRead()
        present(controller, animated: true) {
            self.panelPresented = true
            self.renderBadge()
        }
    }

    func dismissPanel(completion: (() -> Void)? = nil) {
        guard let controller = panel else {
            completion?()
            return
        }
        controller.dismiss(animated: true) {
            self.panel = nil
            self.panelPresented = false
            self.renderBadge()
            completion?()
        }
    }

    // MARK: - 面板动作

    /// 地址区块「加载」：白名单校验不通过则保留面板并提示；通过则关面板并重置根窗口。
    func loadAddress(_ raw: String) {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            appendStatus("请输入地址")
            return
        }
        guard let url = BridgeConfig.resolveAddress(text), BridgeConfig.isAllowed(url) else {
            appendStatus("⛔ 地址不在白名单，未加载：\(text.prefix(80))")
            return
        }
        dismissPanel { [weak self] in self?.stack.reset(url: url) }
    }

    func reloadDefault() {
        dismissPanel { [weak self] in
            guard let self else { return }
            self.stack.reset(url: self.defaultURL)
        }
    }

    func setTier(_ tier: LocationTier) {
        guard tier != locationTier else { return }
        // 切换档位前释放旧 provider（注销定位监听，避免残留回调）
        locationProvider.releaseResources()
        locationTier = tier
        locationProvider = Self.makeProvider(tier)
        appendStatus("切换定位档位：\(locationProvider.tier.label)")
    }

    private static func makeProvider(_ tier: LocationTier) -> LocationProvider {
        switch tier {
        case .mock: return MockLocationProvider()
        case .system: return SystemLocationProvider()
        case .amap: return AmapLocationProvider()
        }
    }

    func setNavBarMaster(_ on: Bool) {
        stack.masterNavBarEnabled = on
        appendStatus(on ? "导航栏总闸：开（仅影响之后新开窗口）" : "导航栏总闸：关（之后新开窗口一律无栏）")
    }

    func setImmersive(_ on: Bool) {
        stack.systemBars.setImmersive(on)
        appendStatus(
            (on
                ? "容器形态 B 沉浸：内容延伸到状态栏与底部安全区下，getSystemBarHeight 返回真实值"
                : "容器形态 A 非沉浸：内容区从状态栏下方开始，getSystemBarHeight 返回 0")
                + "｜" + stack.systemBars.describe()
        )
    }

    func requestLocationPermission() {
        switch permissionManager.authorizationStatus {
        case .notDetermined:
            permissionManager.requestWhenInUseAuthorization()
            appendStatus("已发起定位权限申请（请在系统弹窗中选择）")
        case .authorizedWhenInUse, .authorizedAlways:
            appendStatus("定位权限已授予")
        default:
            appendStatus("定位权限被拒绝（定位调用将按失败回调；可到系统设置中开启）")
        }
    }
}
