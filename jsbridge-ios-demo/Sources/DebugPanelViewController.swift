import UIKit

/// 调试面板（对齐 Android `dialog_debug_panel.xml`「分区卡片」）：头部（标题 / 副标题 / 返回入口）
/// + 地址 / 定位 / 窗口 / 日志四卡。iOS 以 sheet 承载（替代 BottomSheetDialog），根视图可整体滚动。
final class DebugPanelViewController: UIViewController, UITextFieldDelegate {
    private weak var container: ContainerViewController?

    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private let subtitleLabel = UILabel()
    private let urlField = UITextField()
    private let tierButton = UIButton(type: .system)
    private let navBarSwitch = UISwitch()
    private let immersiveSwitch = UISwitch()
    private let logCountLabel = UILabel()
    private let logView = UITextView()

    init(container: ContainerViewController) {
        self.container = container
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("Storyboard is not used in this demo.")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemGroupedBackground
        view.tintColor = Palette.primary
        title = "调试面板"

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.keyboardDismissMode = .interactive
        view.addSubview(scrollView)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        contentStack.axis = .vertical
        contentStack.spacing = 10
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)
        NSLayoutConstraint.activate([
            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 20),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 12),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -12),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -16)
        ])

        contentStack.addArrangedSubview(makeHeader())
        contentStack.addArrangedSubview(makeAddressCard())
        contentStack.addArrangedSubview(makeLocationCard())
        contentStack.addArrangedSubview(makeWindowCard())
        contentStack.addArrangedSubview(makeLogCard())
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        syncControls()
    }

    // MARK: - 渲染 / 同步

    /// 刷新副标题与日志区（容器在面板打开期间收到新日志时调用）。
    func render() {
        guard isViewLoaded else { return }
        let lines = container?.statusLog.snapshot() ?? []
        logCountLabel.text = "\(lines.count) / \(StatusLog.defaultCapacity)"
        logView.text = lines.isEmpty ? "（暂无日志）" : lines.joined(separator: "\n")
        subtitleLabel.text = container?.panelSubtitle
        let bottom = CGPoint(x: 0, y: max(0, logView.contentSize.height - logView.bounds.height))
        logView.setContentOffset(bottom, animated: false)
    }

    /// 打开面板：URL 预填当前顶层窗口地址；同步档位与总闸；刷新日志。
    private func syncControls() {
        guard let container else { return }
        urlField.text = container.topURL?.absoluteString ?? container.defaultURL.absoluteString
        updateTierButton(container.locationTier)
        navBarSwitch.setOn(container.stack.masterNavBarEnabled, animated: false)
        immersiveSwitch.setOn(container.stack.systemBars.immersive, animated: false)
        render()
    }

    // MARK: - 头部

    private func makeHeader() -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8

        let titles = UIStackView()
        titles.axis = .vertical
        titles.spacing = 2
        titles.addArrangedSubview(Ui.label("调试面板", style: .title2))
        subtitleLabel.font = .preferredFont(forTextStyle: .footnote)
        subtitleLabel.textColor = Palette.onSurfaceVariant
        subtitleLabel.numberOfLines = 1
        subtitleLabel.lineBreakMode = .byTruncatingTail
        titles.addArrangedSubview(subtitleLabel)

        let entryButton = Ui.button("返回入口", symbol: "rectangle.portrait.and.arrow.right", kind: .plain)
        entryButton.addTarget(self, action: #selector(entryTapped), for: .touchUpInside)
        entryButton.setContentHuggingPriority(.required, for: .horizontal)
        entryButton.setContentCompressionResistancePriority(.required, for: .horizontal)

        row.addArrangedSubview(titles)
        row.addArrangedSubview(entryButton)
        titles.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return row
    }

    // MARK: - 地址

    private func makeAddressCard() -> UIView {
        let (card, stack) = Ui.card()
        stack.addArrangedSubview(Ui.sectionLabel("地址"))

        urlField.borderStyle = .roundedRect
        urlField.placeholder = "输入白名单域名地址"
        urlField.font = .preferredFont(forTextStyle: .body)
        urlField.keyboardType = .URL
        urlField.returnKeyType = .go
        urlField.autocorrectionType = .no
        urlField.autocapitalizationType = .none
        urlField.clearButtonMode = .whileEditing
        urlField.delegate = self
        stack.addArrangedSubview(urlField)

        let buttons = UIStackView()
        buttons.axis = .horizontal
        buttons.distribution = .fillEqually
        buttons.spacing = 8
        let loadButton = Ui.button("加载", kind: .filled)
        loadButton.addTarget(self, action: #selector(loadTapped), for: .touchUpInside)
        let reloadButton = Ui.button("重载默认页", kind: .tinted)
        reloadButton.addTarget(self, action: #selector(reloadTapped), for: .touchUpInside)
        buttons.addArrangedSubview(loadButton)
        buttons.addArrangedSubview(reloadButton)
        stack.setCustomSpacing(10, after: urlField)
        stack.addArrangedSubview(buttons)
        return card
    }

    @objc private func loadTapped() {
        container?.loadAddress(urlField.text ?? "")
        render()
    }

    @objc private func reloadTapped() {
        container?.reloadDefault()
    }

    @objc private func entryTapped() {
        container?.exitToEntry()
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        loadTapped()
        return true
    }

    // MARK: - 定位

    private func makeLocationCard() -> UIView {
        let (card, stack) = Ui.card()

        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
        row.addArrangedSubview(Ui.sectionLabel("定位档位"))
        row.addArrangedSubview(Ui.spacer(axis: .horizontal))
        row.addArrangedSubview(tierButton)
        stack.addArrangedSubview(row)

        let permissionButton = Ui.button("授予定位权限", kind: .tinted)
        permissionButton.addTarget(self, action: #selector(permissionTapped), for: .touchUpInside)
        stack.addArrangedSubview(permissionButton)

        stack.setCustomSpacing(2, after: permissionButton)
        stack.addArrangedSubview(Ui.hintLabel("仅 system 档需要定位权限；切换即生效"))
        return card
    }

    /// 定位档位选择（iOS 菜单按钮，替代 Android Spinner）。
    private func updateTierButton(_ tier: LocationTier) {
        var configuration = UIButton.Configuration.filled()
        configuration.title = tier.label
        configuration.image = UIImage(systemName: "chevron.down")
        configuration.imagePlacement = .trailing
        configuration.imagePadding = 6
        configuration.cornerStyle = .medium
        configuration.baseBackgroundColor = Palette.surface
        configuration.baseForegroundColor = Palette.onSurface
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 10)
        configuration.titleLineBreakMode = .byTruncatingTail
        tierButton.configuration = configuration
        tierButton.showsMenuAsPrimaryAction = true
        tierButton.menu = UIMenu(children: LocationTier.allCases.map { item in
            UIAction(title: item.label, state: item == tier ? .on : .off) { [weak self] _ in
                self?.container?.setTier(item)
                self?.updateTierButton(item)
                self?.render()
            }
        })
        tierButton.accessibilityLabel = "定位档位"
    }

    @objc private func permissionTapped() {
        container?.requestLocationPermission()
        render()
    }

    // MARK: - 窗口

    private func makeWindowCard() -> UIView {
        let (card, stack) = Ui.card()
        let navRow = switchRow("pushWindow 导航栏", control: navBarSwitch)
        let navHint = Ui.hintLabel("仅影响之后新开的窗口；根窗口永不显示")
        let immersiveRow = switchRow("沉浸式容器（v3 §5.3-6 形态 B）", control: immersiveSwitch)
        let immersiveHint = Ui.hintLabel("开＝内容延伸到系统栏下（高度真实）；关＝非沉浸（高度回 0）。立即生效，页面可重跑 23/24")
        stack.addArrangedSubview(navRow)
        stack.addArrangedSubview(navHint)
        stack.addArrangedSubview(immersiveRow)
        stack.addArrangedSubview(immersiveHint)
        stack.setCustomSpacing(2, after: navRow)
        stack.setCustomSpacing(12, after: navHint)
        stack.setCustomSpacing(2, after: immersiveRow)
        return card
    }

    private func switchRow(_ title: String, control: UISwitch) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
        row.addArrangedSubview(Ui.label(title, style: .body))
        row.addArrangedSubview(Ui.spacer(axis: .horizontal))
        control.onTintColor = Palette.primary
        control.addTarget(self, action: #selector(switchChanged), for: .valueChanged)
        row.addArrangedSubview(control)
        return row
    }

    @objc private func switchChanged(_ control: UISwitch) {
        if control === navBarSwitch {
            container?.setNavBarMaster(control.isOn)
        } else {
            container?.setImmersive(control.isOn)
        }
        render()
    }

    // MARK: - 日志

    private func makeLogCard() -> UIView {
        let (card, stack) = Ui.card()

        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 0
        row.addArrangedSubview(Ui.sectionLabel("日志"))
        logCountLabel.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        logCountLabel.textColor = Palette.onSurfaceVariant
        row.addArrangedSubview(logCountLabel)
        row.setCustomSpacing(6, after: logCountLabel)
        row.addArrangedSubview(Ui.spacer(axis: .horizontal))
        let clearButton = Ui.iconButton("trash", tint: Palette.onSurfaceVariant, accessibilityLabel: "清空日志")
        clearButton.addTarget(self, action: #selector(clearTapped), for: .touchUpInside)
        row.addArrangedSubview(clearButton)
        let copyButton = Ui.iconButton("doc.on.doc", tint: Palette.onSurfaceVariant, accessibilityLabel: "复制日志")
        copyButton.addTarget(self, action: #selector(copyTapped), for: .touchUpInside)
        row.addArrangedSubview(copyButton)
        stack.addArrangedSubview(row)

        logView.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        logView.textColor = Palette.onSurface
        logView.backgroundColor = Palette.surfaceContainerHigh
        logView.layer.cornerRadius = 10
        logView.layer.cornerCurve = .continuous
        logView.textContainerInset = UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        logView.isEditable = false
        logView.isSelectable = true
        logView.isScrollEnabled = true
        logView.alwaysBounceVertical = false
        logView.translatesAutoresizingMaskIntoConstraints = false
        logView.heightAnchor.constraint(equalToConstant: 170).isActive = true
        stack.addArrangedSubview(logView)
        return card
    }

    @objc private func clearTapped() {
        container?.statusLog.clear()
        render()
    }

    @objc private func copyTapped() {
        guard let container else { return }
        let lines = container.statusLog.snapshot()
        guard !lines.isEmpty else {
            container.appendStatus("复制日志：暂无内容")
            render()
            return
        }
        UIPasteboard.general.string = lines.joined(separator: "\n")
        container.appendStatus("已复制 \(lines.count) 行")
    }
}
