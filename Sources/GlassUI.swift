import AppKit
import QuartzCore

final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

final class HairlineView: NSView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
    }

    required init?(coder: NSCoder) { fatalError() }

    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: 1)
    }

    override func updateLayer() {
        layer?.backgroundColor = NSColor.separatorColor.withAlphaComponent(0.32).cgColor
    }
}

/// Native Liquid Glass surface using NSGlassEffectView on macOS 26+ with refined NSVisualEffectView fallback on macOS 13–15.
final class GlassSurfaceView: NSView {
    let contentContainer = NSView()
    private let cornerRadiusValue: CGFloat
    private let fallbackEffectView: NSVisualEffectView?
    private let glassBackdrop: NSView?

    init(
        cornerRadius: CGFloat = 18,
        interactive: Bool = false,
        fallbackMaterial: NSVisualEffectView.Material = .sidebar
    ) {
        self.cornerRadiusValue = cornerRadius
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.translatesAutoresizingMaskIntoConstraints = false
            glass.cornerRadius = cornerRadius
            glass.style = .regular
            self.glassBackdrop = glass
            self.fallbackEffectView = nil
        } else {
            let vev = NSVisualEffectView()
            vev.translatesAutoresizingMaskIntoConstraints = false
            vev.material = fallbackMaterial
            vev.blendingMode = .withinWindow
            vev.state = .active
            vev.wantsLayer = true
            vev.layer?.cornerRadius = cornerRadius
            vev.layer?.cornerCurve = .continuous
            vev.layer?.masksToBounds = true
            self.fallbackEffectView = vev
            self.glassBackdrop = nil
        }
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = cornerRadius
        layer?.cornerCurve = .continuous
        _ = interactive

        contentContainer.translatesAutoresizingMaskIntoConstraints = false
        if #available(macOS 26.0, *), let glass = glassBackdrop as? NSGlassEffectView {
            addSubview(glass)
            glass.contentView = contentContainer
            NSLayoutConstraint.activate([
                glass.leadingAnchor.constraint(equalTo: leadingAnchor),
                glass.trailingAnchor.constraint(equalTo: trailingAnchor),
                glass.topAnchor.constraint(equalTo: topAnchor),
                glass.bottomAnchor.constraint(equalTo: bottomAnchor),
            ])
        } else if let vev = fallbackEffectView {
            addSubview(vev)
            vev.addSubview(contentContainer)
            NSLayoutConstraint.activate([
                vev.leadingAnchor.constraint(equalTo: leadingAnchor),
                vev.trailingAnchor.constraint(equalTo: trailingAnchor),
                vev.topAnchor.constraint(equalTo: topAnchor),
                vev.bottomAnchor.constraint(equalTo: bottomAnchor),
                contentContainer.leadingAnchor.constraint(equalTo: vev.leadingAnchor),
                contentContainer.trailingAnchor.constraint(equalTo: vev.trailingAnchor),
                contentContainer.topAnchor.constraint(equalTo: vev.topAnchor),
                contentContainer.bottomAnchor.constraint(equalTo: vev.bottomAnchor),
            ])
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    override func updateLayer() {
        if #available(macOS 26.0, *) {
            layer?.borderWidth = 0
        } else {
            let isDark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            layer?.borderWidth = 0.75
            layer?.borderColor = (isDark ? NSColor.white.withAlphaComponent(0.14) : NSColor.black.withAlphaComponent(0.08)).cgColor
        }
    }
}

/// Elevated translucent card for grouping diagnostic checks, steps, and code blocks.
final class GlassCardView: NSView {
    private let cornerRadiusValue: CGFloat

    init(cornerRadius: CGFloat = 14) {
        self.cornerRadiusValue = cornerRadius
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = cornerRadius
        layer?.cornerCurve = .continuous
    }

    required init?(coder: NSCoder) { fatalError() }

    override func updateLayer() {
        let isDark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        layer?.backgroundColor = (isDark ? NSColor.white.withAlphaComponent(0.06) : NSColor.white.withAlphaComponent(0.76)).cgColor
        layer?.borderWidth = 0.75
        layer?.borderColor = (isDark ? NSColor.white.withAlphaComponent(0.12) : NSColor.black.withAlphaComponent(0.07)).cgColor
    }
}

/// Compact semantic status badge pill.
final class GlassBadgePill: NSView {
    private let label = NSTextField(labelWithString: "")
    private var tintColor: NSColor

    init(text: String, tint: NSColor, fontSize: CGFloat = 10.5) {
        self.tintColor = tint
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 9
        layer?.cornerCurve = .continuous

        label.translatesAutoresizingMaskIntoConstraints = false
        label.stringValue = text
        label.font = .systemFont(ofSize: fontSize, weight: .semibold)
        label.textColor = tint
        label.lineBreakMode = .byTruncatingTail
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            label.topAnchor.constraint(equalTo: topAnchor, constant: 3),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -3),
        ])
        needsDisplay = true
    }

    required init?(coder: NSCoder) { fatalError() }

    func update(text: String, tint: NSColor) {
        label.stringValue = text
        label.textColor = tint
        tintColor = tint
        updateLayer()
    }

    override func updateLayer() {
        let isDark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        layer?.backgroundColor = tintColor.withAlphaComponent(isDark ? 0.20 : 0.12).cgColor
        layer?.borderWidth = 0.5
        layer?.borderColor = tintColor.withAlphaComponent(isDark ? 0.36 : 0.22).cgColor
    }
}

/// Tactile native pill button with dedicated owned hover tracking area.
final class GlassPillButton: NSControl {
    enum Style {
        case primaryAccent
        case secondary
        case subtle
    }

    var pillStyle: Style { didSet { updateAppearance() } }
    var title: String {
        didSet {
            titleField.stringValue = title
            setAccessibilityLabel(title)
        }
    }
    override var isEnabled: Bool {
        didSet {
            alphaValue = isEnabled ? 1.0 : 0.45
            updateAppearance()
        }
    }

    var onClick: (() -> Void)?
    private var hovered = false { didSet { updateAppearance() } }
    private var pressed = false { didSet { updateAppearance() } }
    private var hoverTrackingArea: NSTrackingArea?
    private let contentStack = NSStackView()
    private let iconView = NSImageView()
    private let titleField: NSTextField

    init(
        title: String,
        symbol: String? = nil,
        style: Style = .secondary,
        height: CGFloat = 30,
        fontSize: CGFloat = 12,
        onClick: (() -> Void)? = nil
    ) {
        self.title = title
        self.pillStyle = style
        self.onClick = onClick
        self.titleField = NSTextField(labelWithString: title)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        setAccessibilityRole(.button)
        setAccessibilityLabel(title)

        wantsLayer = true
        layer?.cornerRadius = height / 2
        layer?.cornerCurve = .continuous

        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.orientation = .horizontal
        contentStack.alignment = .centerY
        contentStack.spacing = 5

        if let symbol {
            let cfg = NSImage.SymbolConfiguration(pointSize: fontSize - 0.5, weight: .semibold)
            let img = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?.withSymbolConfiguration(cfg)
            img?.isTemplate = true
            iconView.image = img
            iconView.translatesAutoresizingMaskIntoConstraints = false
            contentStack.addArrangedSubview(iconView)
        }

        titleField.translatesAutoresizingMaskIntoConstraints = false
        titleField.font = .systemFont(ofSize: fontSize, weight: .medium)
        titleField.lineBreakMode = .byTruncatingTail
        contentStack.addArrangedSubview(titleField)

        addSubview(contentStack)
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: height),
            contentStack.centerXAnchor.constraint(equalTo: centerXAnchor),
            contentStack.centerYAnchor.constraint(equalTo: centerYAnchor),
            contentStack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 12),
            contentStack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -12),
        ])
        setContentHuggingPriority(.required, for: .horizontal)
        updateAppearance()
    }

    required init?(coder: NSCoder) { fatalError() }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverTrackingArea { removeTrackingArea(hoverTrackingArea) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        hoverTrackingArea = area
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateAppearance()
    }

    override func mouseEntered(with event: NSEvent) {
        guard isEnabled else { return }
        hovered = true
    }

    override func mouseExited(with event: NSEvent) {
        hovered = false
        pressed = false
    }

    override func mouseDown(with event: NSEvent) {
        guard isEnabled else { return }
        pressed = true
    }

    override func mouseUp(with event: NSEvent) {
        guard isEnabled else { return }
        let inside = bounds.contains(convert(event.locationInWindow, from: nil))
        pressed = false
        if inside {
            onClick?()
            if let action { NSApp.sendAction(action, to: target, from: self) }
        }
    }

    private func updateAppearance() {
        let isDark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        switch pillStyle {
        case .primaryAccent:
            let base = NSColor.controlAccentColor
            let bg = pressed ? base.blended(withFraction: 0.22, of: .black) ?? base
                : (hovered ? base.blended(withFraction: 0.10, of: .white) ?? base : base)
            layer?.backgroundColor = bg.cgColor
            layer?.borderWidth = 0
            titleField.textColor = .white
            iconView.contentTintColor = .white
        case .secondary:
            let alpha: CGFloat = pressed ? (isDark ? 0.22 : 0.14) : (hovered ? (isDark ? 0.16 : 0.09) : (isDark ? 0.10 : 0.055))
            layer?.backgroundColor = (isDark ? NSColor.white : NSColor.black).withAlphaComponent(alpha).cgColor
            layer?.borderWidth = 0.75
            layer?.borderColor = (isDark ? NSColor.white.withAlphaComponent(0.16) : NSColor.black.withAlphaComponent(0.10)).cgColor
            titleField.textColor = .labelColor
            iconView.contentTintColor = .controlAccentColor
        case .subtle:
            let alpha: CGFloat = pressed ? 0.14 : (hovered ? 0.08 : 0.0)
            layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(alpha).cgColor
            layer?.borderWidth = 0
            titleField.textColor = .controlAccentColor
            iconView.contentTintColor = .controlAccentColor
        }
    }
}

/// Interactive sidebar navigation row for each scenario.
final class GlassSidebarRow: NSControl {
    var isSelectedRow: Bool = false { didSet { updateAppearance() } }
    var onClick: (() -> Void)?

    private var hovered = false { didSet { updateAppearance() } }
    private var pressed = false { didSet { updateAppearance() } }
    private var hoverTrackingArea: NSTrackingArea?
    private let iconView = NSImageView()
    private let titleLabel = NSTextField(labelWithString: "")
    private let badge: GlassBadgePill

    init(scenario: ScenarioID, badgeText: String, badgeTint: NSColor) {
        self.badge = GlassBadgePill(text: badgeText, tint: badgeTint, fontSize: 9.5)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 10
        layer?.cornerCurve = .continuous
        setAccessibilityRole(.button)
        setAccessibilityLabel(scenario.title)

        let cfg = NSImage.SymbolConfiguration(pointSize: 13.5, weight: .semibold)
        let img = NSImage(systemSymbolName: scenario.sfSymbol, accessibilityDescription: nil)?.withSymbolConfiguration(cfg)
        img?.isTemplate = true
        iconView.image = img
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.contentTintColor = .controlAccentColor

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.stringValue = scenario.title
        titleLabel.font = .systemFont(ofSize: 12.5, weight: .medium)
        titleLabel.textColor = .labelColor
        titleLabel.lineBreakMode = .byTruncatingTail

        addSubview(iconView)
        addSubview(titleLabel)
        addSubview(badge)
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 38),
            iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 18),
            titleLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 8),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: badge.leadingAnchor, constant: -6),
            badge.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            badge.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        badge.setContentCompressionResistancePriority(.required, for: .horizontal)
        updateAppearance()
    }

    required init?(coder: NSCoder) { fatalError() }

    func updateBadge(text: String, tint: NSColor) {
        badge.update(text: text, tint: tint)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverTrackingArea { removeTrackingArea(hoverTrackingArea) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        hoverTrackingArea = area
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateAppearance()
    }

    override func mouseEntered(with event: NSEvent) { hovered = true }
    override func mouseExited(with event: NSEvent) { hovered = false; pressed = false }
    override func mouseDown(with event: NSEvent) { pressed = true }
    override func mouseUp(with event: NSEvent) {
        let inside = bounds.contains(convert(event.locationInWindow, from: nil))
        pressed = false
        if inside { onClick?() }
    }

    private func updateAppearance() {
        let isDark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        if isSelectedRow {
            layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(isDark ? 0.24 : 0.14).cgColor
            layer?.borderWidth = 0.75
            layer?.borderColor = NSColor.controlAccentColor.withAlphaComponent(isDark ? 0.45 : 0.28).cgColor
            titleLabel.font = .systemFont(ofSize: 12.5, weight: .semibold)
            iconView.contentTintColor = .controlAccentColor
        } else if pressed {
            layer?.backgroundColor = (isDark ? NSColor.white : NSColor.black).withAlphaComponent(0.10).cgColor
            layer?.borderWidth = 0
            titleLabel.font = .systemFont(ofSize: 12.5, weight: .medium)
            iconView.contentTintColor = .secondaryLabelColor
        } else if hovered {
            layer?.backgroundColor = (isDark ? NSColor.white : NSColor.black).withAlphaComponent(isDark ? 0.08 : 0.05).cgColor
            layer?.borderWidth = 0
            titleLabel.font = .systemFont(ofSize: 12.5, weight: .medium)
            iconView.contentTintColor = .labelColor
        } else {
            layer?.backgroundColor = NSColor.clear.cgColor
            layer?.borderWidth = 0
            titleLabel.font = .systemFont(ofSize: 12.5, weight: .medium)
            iconView.contentTintColor = .secondaryLabelColor
        }
    }
}
