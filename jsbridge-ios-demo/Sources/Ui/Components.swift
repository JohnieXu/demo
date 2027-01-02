import UIKit

/// 与 Android demo（Material 3 Light 基线）对齐的色板。
/// demo 固定浅色主题（与 Android `Theme.Material3.Light` 一致，AppDelegate 强制 light），故为静态色。
enum Palette {
    static let primary = UIColor(red: 0x67 / 255, green: 0x50 / 255, blue: 0xA4 / 255, alpha: 1)
    static let onPrimary: UIColor = .white
    static let primaryContainer = UIColor(red: 0xEA / 255, green: 0xDD / 255, blue: 0xFF / 255, alpha: 1)
    static let onPrimaryContainer = UIColor(red: 0x21 / 255, green: 0x00 / 255, blue: 0x5D / 255, alpha: 1)
    /// 主色容器卡上的标签底色 = onPrimaryContainer 10% 透明。
    static let chipOnPrimaryContainer = UIColor(red: 0x21 / 255, green: 0x00 / 255, blue: 0x5D / 255, alpha: 0.10)
    static let surface = UIColor(red: 0xFE / 255, green: 0xF7 / 255, blue: 0xFF / 255, alpha: 1)
    static let surfaceContainer = UIColor(red: 0xF3 / 255, green: 0xED / 255, blue: 0xF7 / 255, alpha: 1)
    static let surfaceContainerHigh = UIColor(red: 0xEC / 255, green: 0xE6 / 255, blue: 0xF0 / 255, alpha: 1)
    static let onSurface = UIColor(red: 0x1C / 255, green: 0x1B / 255, blue: 0x1F / 255, alpha: 1)
    static let onSurfaceVariant = UIColor(red: 0x49 / 255, green: 0x45 / 255, blue: 0x4F / 255, alpha: 1)
    static let outlineVariant = UIColor(red: 0xCA / 255, green: 0xC4 / 255, blue: 0xD0 / 255, alpha: 1)
}

/// 带内边距的标签（M3 Chip 形态：胶囊底色 + 横向内边距）。
final class PaddingLabel: UILabel {
    var insets = UIEdgeInsets(top: 2, left: 6, bottom: 2, right: 6) {
        didSet { invalidateIntrinsicContentSize() }
    }

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: insets))
    }

    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(width: size.width + insets.left + insets.right, height: size.height + insets.top + insets.bottom)
    }
}

/// 版式复用件：卡片容器 / 标签 / 图标块 / 按钮。版式对齐 Android demo，控件形态保持 iOS 原生。
enum Ui {
    enum ButtonKind {
        case filled
        case tinted
        case plain
    }

    /// 卡片容器：圆角 + 底色，内含垂直 UIStackView（12pt 内边距）；返回 (容器, 内容栈)。
    static func card(
        radius: CGFloat = 16,
        background: UIColor = Palette.surfaceContainer,
        stroked: Bool = false
    ) -> (UIView, UIStackView) {
        let container = UIView()
        container.backgroundColor = background
        container.layer.cornerRadius = radius
        container.layer.cornerCurve = .continuous
        if stroked {
            container.layer.borderWidth = 1
            container.layer.borderColor = Palette.outlineVariant.cgColor
        }

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: container.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -12)
        ])
        return (container, stack)
    }

    static func label(_ text: String, style: UIFont.TextStyle, color: UIColor = Palette.onSurface) -> UILabel {
        let label = UILabel()
        label.font = .preferredFont(forTextStyle: style)
        label.textColor = color
        label.text = text
        label.numberOfLines = 0
        return label
    }

    /// 分区标题（M3 LabelMedium）：小字、onSurfaceVariant。
    static func sectionLabel(_ text: String) -> UILabel {
        label(text, style: .footnote, color: Palette.onSurfaceVariant)
    }

    /// 说明小字（M3 LabelSmall）。
    static func hintLabel(_ text: String) -> UILabel {
        label(text, style: .caption1, color: Palette.onSurfaceVariant)
    }

    static func chip(_ text: String, textColor: UIColor, background: UIColor = .clear, borderColor: UIColor? = nil) -> PaddingLabel {
        let chip = PaddingLabel()
        chip.font = .preferredFont(forTextStyle: .caption1)
        chip.text = text
        chip.textColor = textColor
        chip.backgroundColor = background
        chip.insets = UIEdgeInsets(top: 3, left: 6, bottom: 3, right: 6)
        chip.layer.cornerRadius = 8
        chip.layer.cornerCurve = .continuous
        chip.layer.masksToBounds = true
        if let borderColor {
            chip.layer.borderWidth = 1
            chip.layer.borderColor = borderColor.cgColor
        }
        return chip
    }

    static func iconTile(symbol: String, background: UIColor, tint: UIColor, size: CGFloat = 38, iconSize: CGFloat = 20) -> UIView {
        let tile = UIView()
        tile.backgroundColor = background
        tile.layer.cornerRadius = 12
        tile.layer.cornerCurve = .continuous
        tile.translatesAutoresizingMaskIntoConstraints = false

        let image = UIImageView(image: UIImage(systemName: symbol))
        image.tintColor = tint
        image.contentMode = .scaleAspectFit
        image.translatesAutoresizingMaskIntoConstraints = false
        tile.addSubview(image)
        NSLayoutConstraint.activate([
            tile.widthAnchor.constraint(equalToConstant: size),
            tile.heightAnchor.constraint(equalToConstant: size),
            image.widthAnchor.constraint(equalToConstant: iconSize),
            image.heightAnchor.constraint(equalToConstant: iconSize),
            image.centerXAnchor.constraint(equalTo: tile.centerXAnchor),
            image.centerYAnchor.constraint(equalTo: tile.centerYAnchor)
        ])
        return tile
    }

    static func symbolImageView(_ symbol: String, pointSize: CGFloat = 16, tint: UIColor) -> UIImageView {
        let configuration = UIImage.SymbolConfiguration(pointSize: pointSize, weight: .regular)
        let image = UIImageView(image: UIImage(systemName: symbol, withConfiguration: configuration))
        image.tintColor = tint
        image.contentMode = .scaleAspectFit
        image.setContentHuggingPriority(.required, for: .horizontal)
        image.setContentHuggingPriority(.required, for: .vertical)
        image.setContentCompressionResistancePriority(.required, for: .horizontal)
        image.setContentCompressionResistancePriority(.required, for: .vertical)
        return image
    }

    /// 胶囊按钮：颜色跟随所在视图的 tintColor（容器统一设为 Palette.primary），filled 前景自动取对比色。
    static func button(_ title: String, symbol: String? = nil, kind: ButtonKind) -> UIButton {
        let button = UIButton(type: .system)
        var configuration: UIButton.Configuration
        switch kind {
        case .filled: configuration = .filled()
        case .tinted: configuration = .tinted()
        case .plain: configuration = .plain()
        }
        configuration.title = title
        configuration.cornerStyle = .capsule
        if let symbol {
            configuration.image = UIImage(systemName: symbol)
            configuration.imagePlacement = .leading
            configuration.imagePadding = 6
        }
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16)
        configuration.titleLineBreakMode = .byTruncatingTail
        button.configuration = configuration
        button.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return button
    }

    /// 图标按钮（M3 IconButton）。
    static func iconButton(_ symbol: String, tint: UIColor, accessibilityLabel: String) -> UIButton {
        let button = UIButton(type: .system)
        var configuration = UIButton.Configuration.plain()
        configuration.image = UIImage(systemName: symbol)
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8)
        button.configuration = configuration
        button.tintColor = tint
        button.accessibilityLabel = accessibilityLabel
        return button
    }

    /// 弹性占位：在 UIStackView(.fill) 中吸收多余高度 / 宽度。
    static func spacer(axis: NSLayoutConstraint.Axis = .vertical) -> UIView {
        let view = UIView()
        view.setContentHuggingPriority(UILayoutPriority(1), for: axis)
        view.setContentCompressionResistancePriority(UILayoutPriority(1), for: axis)
        return view
    }
}
