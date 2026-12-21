import AppKit

/// A small window that says TinyKoe is running, where to find it, how to
/// dictate, and asks for the two permissions dictation needs. A menu bar app
/// shows nothing else when it opens, which looks like it failed to start.
final class WelcomeWindowController: NSWindowController, NSWindowDelegate {
    private static let shownKey = "didShowWelcome"
    private static let width: CGFloat = 460

    /// On first launch, and at every launch while Microphone or
    /// Accessibility access is missing. Someone who has already dictated is
    /// past the first launch, even if they started before this window
    /// existed.
    static var shouldShow: Bool {
        let isNew = !UserDefaults.standard.bool(forKey: shownKey)
            && UsageStore.shared.stats().totalChars == 0
        return isNew || !Permissions.microphoneGranted || !Permissions.accessibilityGranted
    }

    private typealias Colors = SettingsWindowController

    private let onOpenSettings: () -> Void
    private let onClose: () -> Void

    private let shortcutTitle = NSTextField(labelWithString: "")
    private let shortcutSubtitle = NSTextField(labelWithString: "")
    private let keycap = KeycapView()

    private let micRow = PermissionControl(buttonTitle: "Grant")
    private let axRow = PermissionControl(buttonTitle: "Open Settings")
    private let doneButton = NSButton(title: "Done", target: nil, action: nil)

    /// Access is granted in System Settings and nothing tells the app when,
    /// so the rows are re-read every second while the window is open.
    private var permissionTimer: Timer?

    init(onOpenSettings: @escaping () -> Void, onClose: @escaping () -> Void) {
        self.onOpenSettings = onOpenSettings
        self.onClose = onClose
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: Self.width, height: 520),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "Welcome to TinyKoe"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isOpaque = false
        window.backgroundColor = .clear
        window.isReleasedWhenClosed = false
        super.init(window: window)
        window.delegate = self
        buildUI()
        refresh()
        NotificationCenter.default.addObserver(
            self, selector: #selector(refresh), name: Settings.didChange, object: nil
        )
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Shows the window just below the menu bar icon, so the icon it talks
    /// about is right above it. Centered when the icon is not on screen
    /// (hidden by a menu bar manager, or behind the notch).
    func show(below iconFrame: NSRect?) {
        UserDefaults.standard.set(true, forKey: Self.shownKey)
        guard let window else { return }
        window.layoutIfNeeded()
        let size = window.frame.size
        if let iconFrame,
           let screen = NSScreen.screens.first(where: { $0.frame.contains(NSPoint(x: iconFrame.midX, y: iconFrame.midY)) }) {
            let visible = screen.visibleFrame
            let x = min(max(iconFrame.midX - size.width / 2, visible.minX + 12), visible.maxX - size.width - 12)
            let y = visible.maxY - size.height - 10
            window.setFrameOrigin(NSPoint(x: x, y: y))
        } else {
            window.center()
        }
        refresh()
        startPermissionTimer()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) {
        permissionTimer?.invalidate()
        permissionTimer = nil
        onClose()
    }

    // MARK: - Layout

    private func buildUI() {
        guard let contentView = window?.contentView else { return }

        let canvas = NSVisualEffectView()
        canvas.material = .underWindowBackground
        canvas.blendingMode = .behindWindow
        canvas.state = .active
        let tint = CanvasBackgroundView()
        pin(canvas, to: contentView)
        pin(tint, to: canvas)

        let icon = NSImageView(image: NSApp.applicationIconImage)
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.widthAnchor.constraint(equalToConstant: 76).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 76).isActive = true

        let title = NSTextField(labelWithString: "TinyKoe is running")
        title.font = .systemFont(ofSize: 21, weight: .semibold)
        title.textColor = Colors.titleColor
        title.alignment = .center

        let intro = NSTextField(wrappingLabelWithString: "")
        intro.attributedStringValue = introText()
        intro.alignment = .center
        intro.preferredMaxLayoutWidth = Self.width - 80

        let header = NSStackView(views: [icon, title, intro])
        header.orientation = .vertical
        header.alignment = .centerX
        header.spacing = 8
        header.setCustomSpacing(14, after: icon)

        // How to dictate
        shortcutTitle.font = .systemFont(ofSize: 13.5, weight: .medium)
        shortcutTitle.textColor = Colors.titleColor
        shortcutSubtitle.font = .systemFont(ofSize: 11.5)
        shortcutSubtitle.textColor = Colors.subtitleColor
        let shortcutCard = card([row(title: shortcutTitle, subtitle: shortcutSubtitle, control: keycap)])

        // Permissions
        micRow.button.target = self
        micRow.button.action = #selector(requestMicrophone)
        axRow.button.target = self
        axRow.button.action = #selector(requestAccessibility)
        let permissionCard = card([
            row(title: label("Microphone"), subtitle: sublabel("To hear your voice"), control: micRow),
            HairlineView(),
            row(title: label("Accessibility"), subtitle: sublabel("To catch the shortcut and type the text"), control: axRow),
        ])

        // Footer
        let settingsButton = NSButton(title: "All Settings…", target: self, action: #selector(openSettings))
        settingsButton.bezelStyle = .rounded
        doneButton.bezelStyle = .rounded
        doneButton.keyEquivalent = "\r"
        doneButton.target = self
        doneButton.action = #selector(done)
        let footer = NSStackView(views: [settingsButton, NSView(), doneButton])
        footer.orientation = .horizontal
        footer.distribution = .fill

        let stack = NSStackView(views: [
            header,
            sectionHeader("How to dictate"), shortcutCard,
            sectionHeader("Permissions"), permissionCard,
            footer,
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.setCustomSpacing(22, after: header)
        stack.setCustomSpacing(16, after: shortcutCard)
        stack.setCustomSpacing(20, after: permissionCard)
        stack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stack)
        for view in [header, shortcutCard, permissionCard, footer] {
            view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 36),
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 26),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -26),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -22),
            contentView.widthAnchor.constraint(equalToConstant: Self.width),
        ])
    }

    /// "It lives in your menu bar …" with the menu bar icon drawn inline.
    private func introText() -> NSAttributedString {
        let font = NSFont.systemFont(ofSize: 13)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineSpacing = 2
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: Colors.subtitleColor,
            .paragraphStyle: paragraph,
        ]
        let text = NSMutableAttributedString(string: "It lives in your menu bar. Click ", attributes: attributes)
        if let symbol = NSImage(systemSymbolName: "waveform", accessibilityDescription: "the TinyKoe icon")?
            .withSymbolConfiguration(.init(pointSize: 13, weight: .semibold)) {
            let attachment = NSTextAttachment()
            attachment.image = symbol
            let y = (font.capHeight - symbol.size.height) / 2
            attachment.bounds = NSRect(x: 0, y: y, width: symbol.size.width, height: symbol.size.height)
            let icon = NSMutableAttributedString(attachment: attachment)
            icon.addAttributes(attributes, range: NSRange(location: 0, length: icon.length))
            icon.addAttribute(.foregroundColor, value: Colors.titleColor, range: NSRange(location: 0, length: icon.length))
            text.append(icon)
        }
        text.append(NSAttributedString(
            string: " at the top of the screen to switch engines or open Settings.",
            attributes: attributes
        ))
        return text
    }

    private func card(_ rows: [NSView]) -> NSView {
        let card = CardView()
        let stack = NSStackView(views: rows)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        for row in rows {
            row.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 13),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -13),
        ])
        return card
    }

    private func row(title: NSTextField, subtitle: NSTextField, control: NSView) -> NSView {
        let left = NSStackView(views: [title, subtitle])
        left.orientation = .vertical
        left.alignment = .leading
        left.spacing = 2
        control.setContentHuggingPriority(.required, for: .horizontal)
        control.setContentCompressionResistancePriority(.required, for: .horizontal)
        let row = NSStackView(views: [left, NSView(), control])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 12
        row.heightAnchor.constraint(greaterThanOrEqualToConstant: 34).isActive = true
        return row
    }

    private func label(_ text: String) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = .systemFont(ofSize: 13.5, weight: .medium)
        field.textColor = Colors.titleColor
        return field
    }

    private func sublabel(_ text: String) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = .systemFont(ofSize: 11.5)
        field.textColor = Colors.subtitleColor
        return field
    }

    private func sectionHeader(_ text: String) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = .systemFont(ofSize: 13, weight: .semibold)
        field.textColor = Colors.sectionHeaderColor
        return field
    }

    private func pin(_ view: NSView, to parent: NSView) {
        view.translatesAutoresizingMaskIntoConstraints = false
        parent.addSubview(view)
        NSLayoutConstraint.activate([
            view.topAnchor.constraint(equalTo: parent.topAnchor),
            view.leadingAnchor.constraint(equalTo: parent.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: parent.trailingAnchor),
            view.bottomAnchor.constraint(equalTo: parent.bottomAnchor),
        ])
    }

    // MARK: - State

    @objc private func refresh() {
        let shortcut = Settings.shared.shortcut.displayTitle
        keycap.title = shortcut
        switch Settings.shared.triggerMode {
        case .hold:
            shortcutTitle.stringValue = "Hold \(shortcut) and speak"
            shortcutSubtitle.stringValue = "Let go, and the text is typed where your cursor is"
        case .tap:
            shortcutTitle.stringValue = "Press \(shortcut) and speak"
            shortcutSubtitle.stringValue = "Press it again, and the text is typed where your cursor is"
        case .doubleTap:
            shortcutTitle.stringValue = "Press \(shortcut) twice and speak"
            shortcutSubtitle.stringValue = "Press it once more, and the text is typed where your cursor is"
        }
        refreshPermissions()
    }

    private func refreshPermissions() {
        micRow.isGranted = Permissions.microphoneGranted
        axRow.isGranted = Permissions.accessibilityGranted
    }

    private func startPermissionTimer() {
        guard permissionTimer == nil else { return }
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            self?.refreshPermissions()
        }
        RunLoop.main.add(timer, forMode: .common)
        permissionTimer = timer
    }

    // MARK: - Actions

    @objc private func requestMicrophone() {
        if Permissions.microphoneUndetermined {
            Permissions.requestMicrophone { [weak self] _ in self?.refreshPermissions() }
        } else {
            Permissions.openMicrophoneSettings()
        }
    }

    @objc private func requestAccessibility() {
        Permissions.requestAccessibility()
        Permissions.openAccessibilitySettings()
    }

    @objc private func openSettings() {
        onOpenSettings()
        close()
    }

    @objc private func done() {
        close()
    }
}

/// A green check once access is granted; a button to ask for it until then.
private final class PermissionControl: NSStackView {
    let button: NSButton
    private let check = NSImageView()

    var isGranted = false {
        didSet {
            check.isHidden = !isGranted
            button.isHidden = isGranted
        }
    }

    init(buttonTitle: String) {
        button = NSButton(title: buttonTitle, target: nil, action: nil)
        button.bezelStyle = .rounded
        super.init(frame: .zero)
        check.image = NSImage(systemSymbolName: "checkmark.circle.fill", accessibilityDescription: "Granted")?
            .withSymbolConfiguration(.init(pointSize: 17, weight: .medium))
        check.contentTintColor = .systemGreen
        check.isHidden = true
        orientation = .horizontal
        alignment = .centerY
        addArrangedSubview(check)
        addArrangedSubview(button)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

/// The shortcut drawn as a keyboard key.
private final class KeycapView: NSView {
    private let label = NSTextField(labelWithString: "")

    var title: String {
        get { label.stringValue }
        set { label.stringValue = newValue }
    }

    init() {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        label.font = .systemFont(ofSize: 12.5, weight: .semibold)
        label.textColor = SettingsWindowController.titleColor
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 11),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -11),
            label.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -1),
            heightAnchor.constraint(equalToConstant: 28),
            widthAnchor.constraint(greaterThanOrEqualToConstant: 34),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ dirtyRect: NSRect) {
        let isDark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        // The key's side: a slightly darker rim showing below the face.
        let side = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 6, yRadius: 6)
        (isDark ? NSColor(white: 0.07, alpha: 1) : NSColor(white: 0.80, alpha: 1)).setFill()
        side.fill()
        var faceRect = bounds.insetBy(dx: 0.5, dy: 0.5)
        faceRect.origin.y += 2
        faceRect.size.height -= 2
        let face = NSBezierPath(roundedRect: faceRect, xRadius: 6, yRadius: 6)
        (isDark ? NSColor(white: 0.26, alpha: 1) : NSColor(white: 0.985, alpha: 1)).setFill()
        face.fill()
        (isDark ? NSColor(white: 1, alpha: 0.14) : NSColor(white: 0, alpha: 0.16)).setStroke()
        side.lineWidth = 0.75
        side.stroke()
    }
}
