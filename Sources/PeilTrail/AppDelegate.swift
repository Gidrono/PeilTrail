import AppKit
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let enabledKey = "PeilTrailEnabled"
    private static let paletteKey = "PeilTrailPalette"
    private static let styleKey = "PeilTrailStyle"
    private static let lineWidthKey = "PeilTrailLineWidth"
    private static let lastLinePaletteKey = "PeilTrailLastLinePalette"
    private static let persistLineKey = "PeilTrailPersistLine"
    private static let releaseFadeKey = "PeilTrailReleaseFade"

    private var statusItem: NSStatusItem!
    private var overlays: OverlayManager!
    private var controller: TrailController!

    private let enabledItem = NSMenuItem(title: "Enabled", action: #selector(toggleEnabled), keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
    private let persistLineItem = NSMenuItem(title: "Keep Line While \u{2318} Held", action: #selector(togglePersistLine), keyEquivalent: "")
    private var styleMenu: NSMenu!
    private var styleItems: [NSMenuItem] = []
    private var widthMenu: NSMenu!
    private var widthItems: [NSMenuItem] = []
    private var widthMenuItem: NSMenuItem!
    private var fadeMenu: NSMenu!
    private var fadeItems: [NSMenuItem] = []
    private var fadeMenuItem: NSMenuItem!
    private var paletteMenu: NSMenu!
    private var paletteItems: [NSMenuItem] = []
    private var paletteRowViews: [PaletteRowView] = []
    private weak var randomRow: PaletteRowView?
    private var editingPaletteID: String?

    func applicationDidFinishLaunching(_ notification: Notification) {
        migrateLegacyDefaults()
        UserDefaults.standard.register(defaults: [
            Self.enabledKey: true,
            Self.paletteKey: Palette.classic.id,
            Self.styleKey: TrailStyle.pixelSquares.rawValue,
            Self.lineWidthKey: LineWidth.medium.rawValue,
            Self.persistLineKey: false,
            Self.releaseFadeKey: LineReleaseFade.instant.rawValue,
        ])
        Palette.loadPersisted()
        overlays = OverlayManager()
        controller = TrailController(overlays: overlays)
        controller.isEnabled = UserDefaults.standard.bool(forKey: Self.enabledKey)
        let savedStyle = UserDefaults.standard.string(forKey: Self.styleKey) ?? ""
        controller.style = TrailStyle(rawValue: savedStyle) ?? .pixelSquares
        let savedWidth = UserDefaults.standard.string(forKey: Self.lineWidthKey) ?? ""
        controller.lineWidthOption = LineWidth(rawValue: savedWidth) ?? .medium
        controller.persistLineUntilRelease = UserDefaults.standard.bool(forKey: Self.persistLineKey)
        let savedFade = UserDefaults.standard.string(forKey: Self.releaseFadeKey) ?? ""
        controller.releaseFade = LineReleaseFade(rawValue: savedFade) ?? .instant

        let savedPalette = UserDefaults.standard.string(forKey: Self.paletteKey) ?? ""
        // Random is Pixel Squares–only; ignore a stored Random id when starting in Line.
        if savedPalette == Palette.randomID, controller.style == .pixelSquares {
            let existing = Palette.randomPalette
            let needsPixelMulti = (existing?.hex.count ?? 0) < 2
            if let existing, !needsPixelMulti {
                Palette.current = existing
            } else {
                Palette.current = Palette.generateRandom(for: .pixelSquares)
            }
        } else if let named = Palette.named(savedPalette), paletteVisible(named, for: controller.style) {
            Palette.current = named
            if Palette.isSolidBuiltIn(named.id) {
                UserDefaults.standard.set(named.id, forKey: Self.lastLinePaletteKey)
            }
        } else {
            Palette.current = fallbackPalette(for: controller.style)
            UserDefaults.standard.set(Palette.current.id, forKey: Self.paletteKey)
        }
        controller.start()

        setUpStatusItem()
    }

    /// Copies settings saved by PaleTrail (the app's previous name and bundle ID).
    private func migrateLegacyDefaults() {
        let defaults = UserDefaults.standard
        guard let legacy = UserDefaults(suiteName: "com.gidrono.paletrail") else { return }
        if defaults.object(forKey: Self.enabledKey) == nil,
           let enabled = legacy.object(forKey: "PaleTrailEnabled") as? Bool {
            defaults.set(enabled, forKey: Self.enabledKey)
        }
        if defaults.object(forKey: Self.paletteKey) == nil,
           let palette = legacy.string(forKey: "PaleTrailPalette") {
            defaults.set(palette, forKey: Self.paletteKey)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        controller?.stop()
    }

    private func setUpStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            let image = NSImage(systemSymbolName: "square.grid.3x3.fill", accessibilityDescription: "PeilTrail")
            image?.isTemplate = true
            button.image = image
        }

        let menu = NSMenu()
        let hint = NSMenuItem(title: "Hold \u{2318} and move the mouse", action: nil, keyEquivalent: "")
        hint.isEnabled = false
        menu.addItem(hint)
        menu.addItem(.separator())

        enabledItem.target = self
        menu.addItem(enabledItem)
        loginItem.target = self
        menu.addItem(loginItem)
        persistLineItem.target = self
        menu.addItem(persistLineItem)

        styleMenu = NSMenu()
        styleItems = TrailStyle.allCases.map { style in
            let item = NSMenuItem(title: style.menuTitle, action: #selector(selectStyle(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = style.rawValue
            styleMenu.addItem(item)
            return item
        }
        let styleItem = NSMenuItem(title: "Trail Style", action: nil, keyEquivalent: "")
        styleItem.submenu = styleMenu
        menu.addItem(styleItem)

        widthMenu = NSMenu()
        widthItems = LineWidth.allCases.map { width in
            let item = NSMenuItem(title: width.menuTitle, action: #selector(selectLineWidth(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = width.rawValue
            widthMenu.addItem(item)
            return item
        }
        widthMenuItem = NSMenuItem(title: "Line Width", action: nil, keyEquivalent: "")
        widthMenuItem.submenu = widthMenu
        menu.addItem(widthMenuItem)

        fadeMenu = NSMenu()
        fadeItems = LineReleaseFade.allCases.map { fade in
            let item = NSMenuItem(title: fade.menuTitle, action: #selector(selectReleaseFade(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = fade.rawValue
            fadeMenu.addItem(item)
            return item
        }
        fadeMenuItem = NSMenuItem(title: "Release Fade", action: nil, keyEquivalent: "")
        fadeMenuItem.submenu = fadeMenu
        menu.addItem(fadeMenuItem)

        paletteMenu = NSMenu()
        let paletteItem = NSMenuItem(title: "Palette", action: nil, keyEquivalent: "")
        paletteItem.submenu = paletteMenu
        menu.addItem(paletteItem)
        menu.addItem(.separator())

        let about = NSMenuItem(title: "About PeilTrail", action: #selector(openRepo), keyEquivalent: "")
        about.target = self
        menu.addItem(about)
        menu.addItem(NSMenuItem(title: "Quit PeilTrail", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        statusItem.menu = menu
        rebuildPaletteMenu()
        refreshMenuState()
    }

    private func rebuildPaletteMenu() {
        let pendingEditID = editingPaletteID
        paletteMenu.removeAllItems()
        paletteItems.removeAll()
        paletteRowViews.removeAll()
        randomRow = nil

        let style = controller.style
        let builtIns: [Palette]
        switch style {
        case .pixelSquares:
            builtIns = Palette.multiColor
        case .line:
            builtIns = Palette.solid
        }
        for palette in builtIns {
            addBuiltInPaletteItem(palette)
        }

        // Random and user-saved palettes are Pixel Squares–only.
        // Line menu shows solid built-ins only.
        if style == .pixelSquares {
            paletteMenu.addItem(.separator())

            let random = Palette.randomPalette
            let randomItem = NSMenuItem()
            let randomRowView = PaletteRowView(
                title: "Random",
                swatch: random.map { swatchImage(for: $0) },
                isSelected: Palette.current.id == Palette.randomID,
                actions: [
                    .init(image: Self.floppyDiskIcon(), tooltip: "Save palette", handler: { [weak self] in
                        self?.saveRandomPalette()
                    }),
                ]
            )
            randomRowView.onSelect = { [weak self] in
                self?.rerollRandom()
            }
            randomItem.view = randomRowView
            randomItem.representedObject = Palette.randomID
            paletteMenu.addItem(randomItem)
            paletteItems.append(randomItem)
            paletteRowViews.append(randomRowView)
            randomRow = randomRowView

            if !Palette.saved.isEmpty {
                paletteMenu.addItem(.separator())
                for palette in Palette.saved {
                    let item = NSMenuItem()
                    let paletteID = palette.id
                    let row = PaletteRowView(
                        title: palette.name,
                        swatch: swatchImage(for: palette),
                        isSelected: Palette.current.id == paletteID,
                        actions: [
                            .init(symbol: "pencil", tooltip: "Rename", handler: { [weak self] in
                                self?.beginInlineRename(id: paletteID)
                            }),
                            .init(symbol: "trash", tooltip: "Delete", handler: { [weak self] in
                                self?.deleteSavedPalette(id: paletteID)
                            }),
                        ]
                    )
                    row.onSelect = { [weak self] in
                        guard self?.editingPaletteID == nil else { return }
                        self?.applyPalette(id: paletteID)
                        self?.paletteMenu.cancelTracking()
                    }
                    item.view = row
                    item.representedObject = paletteID
                    paletteMenu.addItem(item)
                    paletteItems.append(item)
                    paletteRowViews.append(row)
                }
            }
        }

        refreshMenuState()

        if let pendingEditID,
           let item = paletteItems.first(where: { $0.representedObject as? String == pendingEditID }),
           let row = item.view as? PaletteRowView {
            // Wait for the rebuilt menu item to attach to a window before focusing.
            DispatchQueue.main.async { [weak self] in
                self?.startEditing(row: row, id: pendingEditID)
            }
        }
    }

    /// Built-ins are style-specific. Random and user-saved palettes are Pixel Squares–only.
    private func paletteVisible(_ palette: Palette, for style: TrailStyle) -> Bool {
        switch style {
        case .pixelSquares:
            if palette.id == Palette.randomID { return true }
            if Palette.saved.contains(where: { $0.id == palette.id }) { return true }
            return Palette.isMultiColorBuiltIn(palette.id)
        case .line:
            return Palette.isSolidBuiltIn(palette.id)
        }
    }

    private func defaultPalette(for style: TrailStyle) -> Palette {
        switch style {
        case .pixelSquares: return .classic
        case .line: return .solidBlue
        }
    }

    /// Remembers the last solid Line colour so switching styles never resets to Blue.
    private func fallbackPalette(for style: TrailStyle) -> Palette {
        if style == .line,
           let id = UserDefaults.standard.string(forKey: Self.lastLinePaletteKey),
           let saved = Palette.named(id), Palette.isSolidBuiltIn(saved.id) {
            return saved
        }
        return defaultPalette(for: style)
    }

    /// When Trail Style changes, drop palettes that don't belong (including Random/Saved on Line).
    private func reconcilePaletteForStyle(_ style: TrailStyle) {
        if paletteVisible(Palette.current, for: style) { return }
        let fallback = fallbackPalette(for: style)
        Palette.current = fallback
        UserDefaults.standard.set(fallback.id, forKey: Self.paletteKey)
    }

    private func refreshMenuState() {
        enabledItem.state = controller.isEnabled ? .on : .off
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        for item in styleItems {
            item.state = item.representedObject as? String == controller.style.rawValue ? .on : .off
        }
        persistLineItem.isHidden = controller.style != .line
        persistLineItem.state = controller.persistLineUntilRelease ? .on : .off
        widthMenuItem.isHidden = controller.style != .line
        for item in widthItems {
            item.state = item.representedObject as? String == controller.lineWidthOption.rawValue ? .on : .off
        }
        fadeMenuItem.isHidden = controller.style != .line || !controller.persistLineUntilRelease
        for item in fadeItems {
            item.state = item.representedObject as? String == controller.releaseFade.rawValue ? .on : .off
        }
        for item in paletteItems {
            guard item.view == nil else { continue }
            item.state = item.representedObject as? String == Palette.current.id ? .on : .off
        }
        for row in paletteRowViews {
            row.isSelected = false
        }
        if let item = paletteItems.first(where: { $0.representedObject as? String == Palette.current.id }),
           let row = item.view as? PaletteRowView {
            row.isSelected = true
        }
    }

    /// Tiny classic floppy drawn by hand so it always shows in the menu.
    private static func floppyDiskIcon(size: CGFloat = 13) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            NSColor.black.setStroke()
            NSColor.black.setFill()

            let inset = rect.insetBy(dx: 1, dy: 1)
            let body = NSBezierPath(roundedRect: inset, xRadius: 1.2, yRadius: 1.2)
            body.lineWidth = 1.2
            body.stroke()

            // Metal shutter near the top.
            let shutterHeight = inset.height * 0.28
            let shutter = NSRect(
                x: inset.minX + inset.width * 0.2,
                y: inset.maxY - shutterHeight - 1,
                width: inset.width * 0.6,
                height: shutterHeight
            )
            NSBezierPath(rect: shutter).fill()

            // Label window near the bottom.
            let label = NSRect(
                x: inset.minX + inset.width * 0.25,
                y: inset.minY + 1.5,
                width: inset.width * 0.5,
                height: inset.height * 0.3
            )
            let labelPath = NSBezierPath(roundedRect: label, xRadius: 0.8, yRadius: 0.8)
            labelPath.lineWidth = 1
            labelPath.stroke()
            return true
        }
        image.isTemplate = true
        return image
    }

    private func addBuiltInPaletteItem(_ palette: Palette) {
        let item = NSMenuItem(title: palette.name, action: #selector(selectPalette(_:)), keyEquivalent: "")
        item.target = self
        item.image = swatchImage(for: palette)
        item.representedObject = palette.id
        paletteMenu.addItem(item)
        paletteItems.append(item)
    }

    private func swatchImage(for palette: Palette) -> NSImage {
        let square: CGFloat = 12
        let gap: CGFloat = 2
        let count = CGFloat(palette.colors.count)
        let size = NSSize(width: count * square + (count - 1) * gap, height: square)
        let image = NSImage(size: size, flipped: false) { _ in
            for (index, color) in palette.colors.enumerated() {
                let rect = NSRect(x: CGFloat(index) * (square + gap), y: 0, width: square, height: square)
                let path = NSBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), xRadius: 2, yRadius: 2)
                color.setFill()
                path.fill()
                // Keeps very light colours (e.g. oatmeal) visible on a light menu.
                NSColor.black.withAlphaComponent(0.15).setStroke()
                path.lineWidth = 1
                path.stroke()
            }
            return true
        }
        image.isTemplate = false
        return image
    }

    private func applyPalette(_ palette: Palette) {
        editingPaletteID = nil
        Palette.current = palette
        UserDefaults.standard.set(palette.id, forKey: Self.paletteKey)
        if Palette.isSolidBuiltIn(palette.id) {
            UserDefaults.standard.set(palette.id, forKey: Self.lastLinePaletteKey)
        }
        rebuildPaletteMenu()
    }

    private func applyPalette(id: String) {
        guard let palette = Palette.named(id) else { return }
        applyPalette(palette)
    }

    @objc private func selectPalette(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        applyPalette(id: id)
    }

    /// Re-roll colours while keeping the palette submenu open.
    private func rerollRandom() {
        let palette = Palette.generateRandom(for: controller.style)
        Palette.current = palette
        UserDefaults.standard.set(palette.id, forKey: Self.paletteKey)
        rebuildPaletteMenu()
    }

    private func saveRandomPalette() {
        // Ensure there is something to save if the user hits save before the first roll.
        if Palette.randomPalette == nil {
            _ = Palette.generateRandom(for: controller.style)
        }
        let palette = Palette.saveCurrentRandom(as: Palette.nextCustomName())
        Palette.current = palette
        UserDefaults.standard.set(palette.id, forKey: Self.paletteKey)
        editingPaletteID = palette.id
        rebuildPaletteMenu()
    }

    private func beginInlineRename(id: String) {
        // Defer so the pencil click finishes before the text field takes focus;
        // otherwise the menu resigns first responder and editing ends immediately.
        editingPaletteID = id
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            guard let item = self.paletteItems.first(where: { $0.representedObject as? String == id }),
                  let row = item.view as? PaletteRowView else { return }
            self.startEditing(row: row, id: id)
        }
    }

    private func startEditing(row: PaletteRowView, id: String) {
        let initial = Palette.named(id)?.name ?? Palette.nextCustomName()
        row.beginEditing(initial: initial) { [weak self] name in
            guard let self else { return }
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            let finalName = trimmed.isEmpty ? initial : trimmed
            Palette.renameSaved(id: id, to: finalName)
            self.editingPaletteID = nil
            self.rebuildPaletteMenu()
        }
    }

    private func deleteSavedPalette(id: String) {
        if editingPaletteID == id {
            editingPaletteID = nil
        }
        let wasCurrent = Palette.deleteSaved(id: id)
        if wasCurrent {
            applyPalette(defaultPalette(for: controller.style))
        } else {
            rebuildPaletteMenu()
        }
    }

    @objc private func selectStyle(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let style = TrailStyle(rawValue: raw) else { return }
        controller.style = style
        UserDefaults.standard.set(style.rawValue, forKey: Self.styleKey)
        reconcilePaletteForStyle(style)
        rebuildPaletteMenu()
        refreshMenuState()
    }

    @objc private func selectLineWidth(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let width = LineWidth(rawValue: raw) else { return }
        controller.lineWidthOption = width
        UserDefaults.standard.set(width.rawValue, forKey: Self.lineWidthKey)
        refreshMenuState()
    }

    @objc private func togglePersistLine() {
        controller.persistLineUntilRelease.toggle()
        UserDefaults.standard.set(controller.persistLineUntilRelease, forKey: Self.persistLineKey)
        refreshMenuState()
    }

    @objc private func selectReleaseFade(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let fade = LineReleaseFade(rawValue: raw) else { return }
        controller.releaseFade = fade
        UserDefaults.standard.set(fade.rawValue, forKey: Self.releaseFadeKey)
        refreshMenuState()
    }

    @objc private func toggleEnabled() {
        controller.isEnabled.toggle()
        UserDefaults.standard.set(controller.isEnabled, forKey: Self.enabledKey)
        refreshMenuState()
    }

    @objc private func toggleLaunchAtLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                try service.register()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Couldn't change Launch at Login"
            alert.informativeText = "\(error.localizedDescription)\n\nLaunch at Login only works when PeilTrail runs from an app bundle, ideally in /Applications."
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
        refreshMenuState()
    }

    @objc private func openRepo() {
        if let url = URL(string: "https://github.com/Gidrono/PeilTrail") {
            NSWorkspace.shared.open(url)
        }
    }
}

/// Custom menu row with swatch, title/inline editor, and small icon action buttons.
@MainActor
final class PaletteRowView: NSView, NSTextFieldDelegate {
    struct Action {
        let image: NSImage
        let tooltip: String
        let handler: () -> Void

        init(symbol: String, tooltip: String, handler: @escaping () -> Void) {
            let config = NSImage.SymbolConfiguration(pointSize: 11, weight: .regular)
            let image = NSImage(systemSymbolName: symbol, accessibilityDescription: tooltip)?
                .withSymbolConfiguration(config) ?? NSImage()
            image.isTemplate = true
            self.image = image
            self.tooltip = tooltip
            self.handler = handler
        }

        init(image: NSImage, tooltip: String, handler: @escaping () -> Void) {
            self.image = image
            self.tooltip = tooltip
            self.handler = handler
        }
    }

    var onSelect: (() -> Void)?
    var isSelected: Bool = false {
        didSet { needsDisplay = true }
    }

    private var isHighlighted = false {
        didSet { needsDisplay = true }
    }

    private var title: String
    private var swatch: NSImage?
    private let actions: [Action]
    private var buttons: [NSButton] = []
    private var swatchView: NSImageView?
    private var label: NSTextField!
    private var editor: NSTextField?
    private var onEditCommit: ((String) -> Void)?
    private var keyMonitor: Any?
    private var ignoreEndEditing = false

    private let rowHeight: CGFloat = 24
    private let horizontalPadding: CGFloat = 10
    private let checkWidth: CGFloat = 14
    private let swatchGap: CGFloat = 6
    private let buttonSize: CGFloat = 18
    private let buttonGap: CGFloat = 2

    init(title: String, swatch: NSImage?, isSelected: Bool, actions: [Action]) {
        self.title = title
        self.swatch = swatch
        self.isSelected = isSelected
        self.actions = actions
        let width = max(220, Self.preferredWidth(swatch: swatch, title: title, actionCount: actions.count))
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: rowHeight))
        setUpSubviews()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
        }
    }

    private static func preferredWidth(swatch: NSImage?, title: String, actionCount: Int) -> CGFloat {
        let checkWidth: CGFloat = 14
        let horizontalPadding: CGFloat = 10
        let swatchGap: CGFloat = 6
        let buttonSize: CGFloat = 16
        let buttonGap: CGFloat = 4
        let titleWidth = (title as NSString).size(withAttributes: [
            .font: NSFont.menuFont(ofSize: 0),
        ]).width
        let swatchWidth = swatch?.size.width ?? 0
        let buttonsWidth = actionCount == 0
            ? 0
            : CGFloat(actionCount) * buttonSize + CGFloat(actionCount - 1) * buttonGap + 8
        return horizontalPadding
            + checkWidth
            + (swatchWidth > 0 ? swatchWidth + swatchGap : 0)
            + ceil(titleWidth)
            + 12
            + buttonsWidth
            + horizontalPadding
    }

    private func setUpSubviews() {
        var x = horizontalPadding + checkWidth

        if let swatch {
            let imageView = NSImageView(frame: NSRect(
                x: x,
                y: (rowHeight - swatch.size.height) / 2,
                width: swatch.size.width,
                height: swatch.size.height
            ))
            imageView.image = swatch
            imageView.imageScaling = .scaleNone
            addSubview(imageView)
            swatchView = imageView
            x = imageView.frame.maxX + swatchGap
        }

        label = NSTextField(labelWithString: title)
        label.font = .menuFont(ofSize: 0)
        label.sizeToFit()
        label.frame.origin = NSPoint(x: x, y: (rowHeight - label.frame.height) / 2)
        addSubview(label)

        var buttonX = bounds.width - horizontalPadding - buttonSize
        for (index, action) in actions.enumerated().reversed() {
            let button = NSButton(frame: NSRect(
                x: buttonX,
                y: (rowHeight - buttonSize) / 2,
                width: buttonSize,
                height: buttonSize
            ))
            button.bezelStyle = .inline
            button.isBordered = false
            button.imagePosition = .imageOnly
            button.toolTip = action.tooltip
            button.image = action.image
            button.image?.isTemplate = true
            button.tag = index
            button.target = self
            button.action = #selector(actionClicked(_:))
            // Fire on mouseDown so the row's mouseUp/onSelect does not run first.
            button.sendAction(on: .leftMouseDown)
            addSubview(button)
            buttons.append(button)
            buttonX -= buttonSize + buttonGap
        }
    }

    func updateSwatch(_ image: NSImage?) {
        swatch = image
        swatchView?.image = image
        needsDisplay = true
    }

    func beginEditing(initial: String, onCommit: @escaping (String) -> Void) {
        guard editor == nil else { return }
        onEditCommit = onCommit
        title = initial
        label.isHidden = true
        buttons.forEach { $0.isHidden = true }
        isHighlighted = false
        ignoreEndEditing = true

        let field = NSTextField(frame: NSRect(
            x: label.frame.minX,
            y: (rowHeight - 18) / 2,
            width: max(100, bounds.width - label.frame.minX - horizontalPadding - 4),
            height: 18
        ))
        field.stringValue = initial
        field.font = .menuFont(ofSize: 0)
        field.isBordered = true
        field.isBezeled = true
        field.bezelStyle = .roundedBezel
        field.focusRingType = .none
        field.delegate = self
        addSubview(field)
        editor = field

        if keyMonitor == nil {
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self, self.editor != nil else { return event }
                if event.keyCode == 36 || event.keyCode == 53 { // Return or Escape
                    self.commitEditing()
                    return nil
                }
                return event
            }
        }

        DispatchQueue.main.async { [weak self] in
            guard let self, let field = self.editor else { return }
            self.window?.makeFirstResponder(field)
            field.selectText(nil)
            self.ignoreEndEditing = false
        }
    }

    private func commitEditing() {
        guard let editor else { return }
        let value = editor.stringValue
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
        ignoreEndEditing = true
        editor.delegate = nil
        editor.removeFromSuperview()
        self.editor = nil
        label.stringValue = value
        label.sizeToFit()
        label.isHidden = false
        buttons.forEach { $0.isHidden = false }
        let commit = onEditCommit
        onEditCommit = nil
        ignoreEndEditing = false
        commit?(value)
    }

    override func draw(_ dirtyRect: NSRect) {
        if isHighlighted && editor == nil {
            NSColor.selectedContentBackgroundColor.setFill()
            bounds.fill()
        }

        if isSelected {
            let check = "✓" as NSString
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.menuFont(ofSize: 12),
                .foregroundColor: isHighlighted && editor == nil
                    ? NSColor.selectedMenuItemTextColor
                    : NSColor.labelColor,
            ]
            let size = check.size(withAttributes: attrs)
            check.draw(
                at: NSPoint(x: horizontalPadding, y: (rowHeight - size.height) / 2),
                withAttributes: attrs
            )
        }

        if editor == nil {
            label.textColor = isHighlighted ? .selectedMenuItemTextColor : .labelColor
        }
    }

    override func mouseEntered(with event: NSEvent) {
        guard editor == nil else { return }
        isHighlighted = true
    }

    override func mouseExited(with event: NSEvent) {
        isHighlighted = false
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(
            rect: bounds,
            options: [.activeAlways, .mouseEnteredAndExited, .inVisibleRect],
            owner: self,
            userInfo: nil
        ))
    }

    override func mouseUp(with event: NSEvent) {
        guard editor == nil else { return }
        let point = convert(event.locationInWindow, from: nil)
        if buttons.contains(where: { $0.frame.contains(point) }) {
            return
        }
        onSelect?()
    }

    @objc private func actionClicked(_ sender: NSButton) {
        guard editor == nil else { return }
        guard actions.indices.contains(sender.tag) else { return }
        actions[sender.tag].handler()
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        guard !ignoreEndEditing else { return }
        commitEditing()
    }
}
