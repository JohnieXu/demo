import UIKit

/// 入口选择页（对齐 Android `HomeActivity` / `activity_home.xml`「主次卡片」）：两套入口共用同一容器与桥能力集。
///
/// ① JSBridge 能力自测：内置自测页，逐项验证 demo 自身桥能力（14 项）。
/// ② 电信 H5 联调：C 端联调登录页 → 「疗休养（中旅）」去办理 → 我方 entry 真实链路。
/// 账号密码不入库（AGENTS.md §6），由人工输入。
/// 版式对齐 Android（页眉 / 标题 / 副标题 / 主卡 ① / 次卡 ② / 可折叠联调说明 / 页脚），控件保持 iOS 原生。
final class HomeViewController: UIViewController {
    private var guideBody: UIView?
    private var guideChevron: UIImageView?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Palette.surface
        view.tintColor = Palette.primary
        navigationController?.setNavigationBarHidden(true, animated: false)
        title = "JSB"

        let scrollView = UIScrollView()
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        let content = UIStackView()
        content.axis = .vertical
        content.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(content)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 14),
            content.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 16),
            content.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -16),
            content.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -8),
            // 内容不足一屏时仍撑满，让页脚贴底（对齐 Android LinearLayout 的 Space(weight=1)）
            content.heightAnchor.constraint(greaterThanOrEqualTo: scrollView.frameLayoutGuide.heightAnchor, constant: -22)
        ])

        // 页眉 / 标题 / 副标题
        let eyebrow = UILabel()
        eyebrow.attributedText = NSAttributedString(
            string: "电信 APP · 宿主联调工具",
            attributes: [
                .font: UIFont.preferredFont(forTextStyle: .caption1),
                .foregroundColor: Palette.onSurfaceVariant,
                .kern: 0.9
            ]
        )
        content.addArrangedSubview(eyebrow)

        let titleLabel = Ui.label("JSB", style: .largeTitle)
        content.addArrangedSubview(titleLabel)
        content.setCustomSpacing(2, after: eyebrow)

        let subtitleLabel = Ui.label(
            "两套入口共用同一容器与 14 项桥能力（v2 四项 + v1 八项 + v3 两项）",
            style: .subheadline,
            color: Palette.onSurfaceVariant
        )
        content.addArrangedSubview(subtitleLabel)
        content.setCustomSpacing(2, after: titleLabel)

        // 主卡 ①：主色容器，整卡可点
        let selfTestCard = entryCard(
            icon: "flask",
            iconBackground: Palette.primary,
            iconTint: Palette.onPrimary,
            background: Palette.primaryContainer,
            stroked: false,
            title: "JSBridge 能力自测",
            titleColor: Palette.onPrimaryContainer,
            description: "内置自测页，逐项验证 14 项桥能力与窗口语义",
            descriptionColor: Palette.onPrimaryContainer,
            chipRows: [["内置页", "无需账号"], ["自动 01–12+23–25 · 手动 13–27"]],
            chipColor: Palette.onPrimaryContainer,
            chipBackground: Palette.chipOnPrimaryContainer,
            chipBorder: nil,
            chevronTint: Palette.onPrimaryContainer
        ) { [weak self] in
            self?.open(entry: BridgeConfig.Entry.selfTest)
        }
        content.addArrangedSubview(selfTestCard)
        content.setCustomSpacing(16, after: subtitleLabel)

        // 次卡 ②：surface 底 + 描边，整卡可点
        let telecomCard = entryCard(
            icon: "globe",
            iconBackground: Palette.surfaceContainerHigh,
            iconTint: Palette.primary,
            background: Palette.surface,
            stroked: true,
            title: "电信 H5 联调",
            titleColor: Palette.onSurface,
            description: "C 端登录 → 去办理 → 我方 entry 真实链路",
            descriptionColor: Palette.onSurfaceVariant,
            chipRows: [["线上测试环境", "需 C 端账号"]],
            chipColor: Palette.onSurfaceVariant,
            chipBackground: .clear,
            chipBorder: Palette.outlineVariant,
            chevronTint: Palette.onSurfaceVariant
        ) { [weak self] in
            self?.open(entry: BridgeConfig.Entry.telecomH5)
        }
        content.addArrangedSubview(telecomCard)
        content.setCustomSpacing(10, after: selfTestCard)

        // 联调说明卡：头部可点切换主体可见性；默认收起、无持久化（PRD 流程 1）
        let guideCard = makeGuideCard()
        content.addArrangedSubview(guideCard)
        content.setCustomSpacing(14, after: telecomCard)

        // 页脚贴底
        content.addArrangedSubview(Ui.spacer())
        let footer = Ui.label("debug 构建 · 仅用于联调，非生产", style: .caption1, color: Palette.onSurfaceVariant)
        footer.textAlignment = .center
        content.addArrangedSubview(footer)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
        // 入口页无自定义返回语义，恢复导航控制器默认交互式返回
        navigationController?.interactivePopGestureRecognizer?.isEnabled = true
    }

    private func open(entry: String) {
        navigationController?.pushViewController(ContainerViewController(entry: entry), animated: true)
    }

    // MARK: - 入口卡片（主次卡片共用一套版式）

    private func entryCard(
        icon: String,
        iconBackground: UIColor,
        iconTint: UIColor,
        background: UIColor,
        stroked: Bool,
        title: String,
        titleColor: UIColor,
        description: String,
        descriptionColor: UIColor,
        chipRows: [[String]],
        chipColor: UIColor,
        chipBackground: UIColor,
        chipBorder: UIColor?,
        chevronTint: UIColor,
        action: @escaping () -> Void
    ) -> UIControl {
        let card = UIControl()
        card.backgroundColor = background
        card.layer.cornerRadius = 18
        card.layer.cornerCurve = .continuous
        if stroked {
            card.layer.borderWidth = 1
            card.layer.borderColor = Palette.outlineVariant.cgColor
        }
        card.isAccessibilityElement = true
        card.accessibilityTraits = .button
        card.accessibilityLabel = "\(title)，\(description)"
        card.addAction(UIAction { _ in action() }, for: .touchUpInside)

        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 12
        row.translatesAutoresizingMaskIntoConstraints = false
        row.isUserInteractionEnabled = false
        card.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            row.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            row.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14)
        ])

        row.addArrangedSubview(Ui.iconTile(symbol: icon, background: iconBackground, tint: iconTint))

        let text = UIStackView()
        text.axis = .vertical
        text.spacing = 2
        let titleLabel = Ui.label(title, style: .headline, color: titleColor)
        let descriptionLabel = Ui.label(description, style: .footnote, color: descriptionColor)
        text.addArrangedSubview(titleLabel)
        text.addArrangedSubview(descriptionLabel)

        let chips = UIStackView()
        chips.axis = .vertical
        chips.spacing = 4
        chips.alignment = .leading
        for chipRow in chipRows {
            let line = UIStackView()
            line.axis = .horizontal
            line.spacing = 4
            line.alignment = .center
            for chipText in chipRow {
                line.addArrangedSubview(Ui.chip(chipText, textColor: chipColor, background: chipBackground, borderColor: chipBorder))
            }
            chips.addArrangedSubview(line)
        }
        text.addArrangedSubview(chips)
        text.setCustomSpacing(8, after: descriptionLabel)
        row.addArrangedSubview(text)

        let chevron = Ui.symbolImageView("chevron.right", pointSize: 14, tint: chevronTint)
        row.addArrangedSubview(chevron)
        row.setCustomSpacing(8, after: text)

        return card
    }

    // MARK: - 联调说明卡

    private func makeGuideCard() -> UIView {
        let card = UIView()
        card.backgroundColor = Palette.surfaceContainer
        card.layer.cornerRadius = 16
        card.layer.cornerCurve = .continuous

        let container = UIStackView()
        container.axis = .vertical
        container.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(container)
        NSLayoutConstraint.activate([
            container.topAnchor.constraint(equalTo: card.topAnchor),
            container.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            container.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            container.bottomAnchor.constraint(equalTo: card.bottomAnchor)
        ])

        // 头部：可点切换主体可见性
        let header = UIControl()
        header.isAccessibilityElement = true
        header.accessibilityTraits = .button
        header.accessibilityLabel = "联调说明，3 步，账号密码不入库"
        header.addAction(UIAction { [weak self] _ in self?.toggleGuide() }, for: .touchUpInside)

        let headerRow = UIStackView()
        headerRow.axis = .horizontal
        headerRow.alignment = .center
        headerRow.spacing = 10
        headerRow.translatesAutoresizingMaskIntoConstraints = false
        headerRow.isUserInteractionEnabled = false
        header.addSubview(headerRow)
        NSLayoutConstraint.activate([
            headerRow.topAnchor.constraint(equalTo: header.topAnchor, constant: 12),
            headerRow.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 12),
            headerRow.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -12),
            headerRow.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -12)
        ])

        headerRow.addArrangedSubview(Ui.symbolImageView("info.circle", pointSize: 16, tint: Palette.primary))
        let title = Ui.label("联调说明", style: .subheadline)
        title.font = UIFont.systemFont(ofSize: 15, weight: .semibold)
        title.setContentHuggingPriority(.defaultLow, for: .horizontal)
        headerRow.addArrangedSubview(title)
        let summary = Ui.label("3 步 · 账号密码不入库", style: .footnote, color: Palette.onSurfaceVariant)
        summary.setContentHuggingPriority(.required, for: .horizontal)
        summary.setContentCompressionResistancePriority(.required, for: .horizontal)
        headerRow.addArrangedSubview(summary)
        let chevron = Ui.symbolImageView("chevron.down", pointSize: 14, tint: Palette.onSurfaceVariant)
        headerRow.addArrangedSubview(chevron)
        headerRow.setCustomSpacing(6, after: summary)
        guideChevron = chevron

        container.addArrangedSubview(header)

        // 主体：默认收起。以包装视图作为 stack 的 arranged subview（隐藏时由 stack 折叠），内部再留左右 / 底部内边距
        let bodyWrapper = UIView()
        let body = UIStackView()
        body.axis = .vertical
        body.spacing = 8
        body.translatesAutoresizingMaskIntoConstraints = false
        bodyWrapper.isHidden = true
        bodyWrapper.addSubview(body)
        NSLayoutConstraint.activate([
            body.topAnchor.constraint(equalTo: bodyWrapper.topAnchor),
            body.leadingAnchor.constraint(equalTo: bodyWrapper.leadingAnchor, constant: 12),
            body.trailingAnchor.constraint(equalTo: bodyWrapper.trailingAnchor, constant: -12),
            body.bottomAnchor.constraint(equalTo: bodyWrapper.bottomAnchor, constant: -12)
        ])
        container.addArrangedSubview(bodyWrapper)
        guideBody = bodyWrapper

        let steps = [
            "1. C 端登录（账号密码人工输入，不入库）",
            "2. 点「疗休养（中旅）」的「去办理」",
            "3. 自动跳转我方 entry（线上测试环境）"
        ]
        var lastStep: UIView?
        for step in steps {
            let row = UIStackView()
            row.axis = .horizontal
            row.alignment = .center
            row.spacing = 8
            row.addArrangedSubview(stepBadge(step.first.map { String($0) } ?? "·"))
            row.addArrangedSubview(Ui.label(step, style: .footnote, color: Palette.onSurfaceVariant))
            body.addArrangedSubview(row)
            lastStep = row
        }

        let notes = [
            ("key", "账号密码见 h5 仓 docs/requirements/1004666/local/联调入口.md"),
            ("creditcard", "支付全路径依赖 h5 仓落地 v2 pushWindow 适配（本期仅验证桥与窗口语义）")
        ]
        for (symbol, text) in notes {
            if let lastStep { body.setCustomSpacing(10, after: lastStep) }
            let note = noteRow(symbol: symbol, text: text)
            if let previous = body.arrangedSubviews.last, previous !== lastStep {
                body.setCustomSpacing(8, after: previous)
            }
            body.addArrangedSubview(note)
        }

        return card
    }

    private func stepBadge(_ text: String) -> UILabel {
        let badge = UILabel()
        badge.text = text
        badge.font = .monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
        badge.textColor = Palette.primary
        badge.backgroundColor = Palette.primaryContainer
        badge.textAlignment = .center
        badge.layer.cornerRadius = 10
        badge.layer.cornerCurve = .continuous
        badge.layer.masksToBounds = true
        badge.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            badge.widthAnchor.constraint(equalToConstant: 20),
            badge.heightAnchor.constraint(equalToConstant: 20)
        ])
        return badge
    }

    private func noteRow(symbol: String, text: String) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .top
        row.spacing = 8
        row.backgroundColor = Palette.surfaceContainerHigh
        row.layer.cornerRadius = 10
        row.layer.cornerCurve = .continuous
        row.layer.masksToBounds = true
        row.isLayoutMarginsRelativeArrangement = true
        row.layoutMargins = UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        let icon = Ui.symbolImageView(symbol, pointSize: 13, tint: Palette.primary)
        icon.setContentHuggingPriority(.required, for: .vertical)
        row.addArrangedSubview(icon)
        row.addArrangedSubview(Ui.label(text, style: .footnote, color: Palette.onSurfaceVariant))
        return row
    }

    /** 联调说明卡：点头部切换主体可见性并旋转箭头（150ms）；不持久化，每次启动为收起。 */
    private func toggleGuide() {
        guard let body = guideBody else { return }
        let show = body.isHidden
        body.isHidden = !show
        UIView.animate(withDuration: 0.15) {
            self.guideChevron?.transform = show ? CGAffineTransform(rotationAngle: .pi) : .identity
        }
    }
}
