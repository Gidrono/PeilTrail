import AppKit
import QuartzCore

struct Palette: Codable {
    /// Stable key persisted in UserDefaults; don't rename existing ids.
    let id: String
    let name: String
    let hex: [UInt32]
    let colors: [NSColor]

    private enum CodingKeys: String, CodingKey {
        case id, name, hex
    }

    init(id: String, name: String, hex: [UInt32]) {
        self.id = id
        self.name = name
        self.hex = hex
        self.colors = hex.map { NSColor(hex: $0) }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let id = try container.decode(String.self, forKey: .id)
        let name = try container.decode(String.self, forKey: .name)
        let hex = try container.decode([UInt32].self, forKey: .hex)
        self.init(id: id, name: name, hex: hex)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(hex, forKey: .hex)
    }

    func renaming(_ newName: String) -> Palette {
        Palette(id: id, name: newName, hex: hex)
    }

    /// Stored id remains `github` so existing UserDefaults keep working.
    static let classic = Palette(id: "github", name: "Classic", hex: [
        0x39D353, 0x2F81F7, 0xA371F7, 0xDB61A2, 0x26A641,
    ])
    static let earthy = Palette(id: "earthy", name: "Earthy", hex: [
        0xEDE6D6, 0x1F5F5B, 0x5F9EA0, 0xD4A62A, 0xC8643B,
    ])
    static let sunset = Palette(id: "sunset", name: "Sunset", hex: [
        0xFF6B6B, 0xFF9F43, 0xFECA57, 0xFF6B9D, 0xC44569,
    ])
    static let fire = Palette(id: "fire", name: "Fire", hex: [
        0x9D0208, 0xD00000, 0xDC2F02, 0xE85D04, 0xF48C06, 0xFAA307, 0xFFBA08,
    ])
    static let ocean = Palette(id: "ocean", name: "Ocean", hex: [
        0x023E8A, 0x0077B6, 0x00B4D8, 0x48CAE4, 0x90E0EF,
    ])
    static let forest = Palette(id: "forest", name: "Forest", hex: [
        0x1B4332, 0x2D6A4F, 0x40916C, 0x52B788, 0x95D5B2,
    ])
    static let pastel = Palette(id: "pastel", name: "Pastel", hex: [
        0xFFADAD, 0xFFD6A5, 0xFDFFB6, 0xCAFFBF, 0x9BF6FF, 0xA0C4FF, 0xBDB2FF,
    ])
    static let aurora = Palette(id: "aurora", name: "Aurora", hex: [
        0x0B132B, 0x1C2541, 0x5BC0BE, 0x6FFFE9, 0xC77DFF, 0xE0AAFF,
    ])
    static let sakura = Palette(id: "sakura", name: "Sakura", hex: [
        0xFFF0F5, 0xFFB7C5, 0xFF8FAB, 0xFB6F92, 0xC9184A, 0x800F2F,
    ])
    static let cyber = Palette(id: "cyber", name: "Cyber", hex: [
        0x01012B, 0x05D9E8, 0x005678, 0xD300C5, 0xFF2A6D, 0xD1F7FF,
    ])
    static let matcha = Palette(id: "matcha", name: "Matcha", hex: [
        0xF5F0E6, 0xD4E09B, 0xA7C957, 0x6A994E, 0x386641, 0xBC6C25,
    ])
    static let honey = Palette(id: "honey", name: "Honey", hex: [
        0xFFF3B0, 0xFFEE99, 0xF4D35E, 0xEE964B, 0xF95738, 0x0D3B66,
    ])
    static let twilight = Palette(id: "twilight", name: "Twilight", hex: [
        0x2D1B4E, 0x4A266A, 0x7B2CBF, 0xC77DFF, 0xE0AAFF, 0xFF9E00, 0xFF6D00,
    ])

    /// Single-colour palettes for Line / presentation pointing. Hex values are
    /// reused from multi-colour palettes above (calm mid-tones, not neon).
    static let solidBlue = Palette(id: "solid-blue", name: "Solid Blue", hex: [
        0x0077B6, // Ocean
    ])
    static let solidGreen = Palette(id: "solid-green", name: "Solid Green", hex: [
        0x40916C, // Forest
    ])
    static let solidRed = Palette(id: "solid-red", name: "Solid Red", hex: [
        0xD32F2F, // True red
    ])
    static let solidTeal = Palette(id: "solid-teal", name: "Solid Teal", hex: [
        0x1F5F5B, // Earthy
    ])
    static let solidGold = Palette(id: "solid-gold", name: "Solid Gold", hex: [
        0xD4A62A, // Earthy
    ])

    static let randomID = "random"
    static let multiColor: [Palette] = [
        classic, earthy, sunset, fire, ocean, forest, pastel,
        aurora, sakura, cyber, matcha, honey, twilight,
    ]
    static let solid: [Palette] = [
        solidBlue, solidGreen, solidRed, solidTeal, solidGold,
    ]
    static let builtIn: [Palette] = multiColor + solid
    static var saved: [Palette] = []
    static var randomPalette: Palette?
    static var all: [Palette] { builtIn + saved }
    static var current: Palette = classic

    private static let savedKey = "PeilTrailSavedPalettes"
    private static let randomKey = "PeilTrailRandomPalette"

    static func named(_ id: String) -> Palette? {
        if id == randomID { return randomPalette }
        return all.first { $0.id == id }
    }

    static func random() -> NSColor {
        current.colors.randomElement() ?? .systemGreen
    }

    /// Harmonious 5-colour palette for Pixel Squares. Random is not offered in Line mode;
    /// the `.line` branch remains only as a defensive fallback.
    static func generateRandom(for style: TrailStyle = .pixelSquares) -> Palette {
        let palette: Palette
        switch style {
        case .pixelSquares:
            let baseHue = CGFloat.random(in: 0..<1)
            var hexes: [UInt32] = []
            for i in 0..<5 {
                let hue = (baseHue + CGFloat(i) * 0.08 + CGFloat.random(in: -0.03...0.03))
                    .truncatingRemainder(dividingBy: 1)
                let adjustedHue = hue < 0 ? hue + 1 : hue
                let saturation = CGFloat.random(in: 0.45...0.9)
                let brightness = CGFloat.random(in: 0.55...0.95)
                let color = NSColor(hue: adjustedHue, saturation: saturation, brightness: brightness, alpha: 1)
                hexes.append(color.hexValue)
            }
            palette = Palette(id: randomID, name: "Random", hex: hexes)
        case .line:
            let source = solid.randomElement() ?? solidBlue
            palette = Palette(id: randomID, name: "Random", hex: source.hex)
        }
        randomPalette = palette
        persistRandom()
        return palette
    }

    static func isMultiColorBuiltIn(_ id: String) -> Bool {
        multiColor.contains { $0.id == id }
    }

    static func isSolidBuiltIn(_ id: String) -> Bool {
        solid.contains { $0.id == id }
    }

    static func loadPersisted() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: savedKey),
           let decoded = try? JSONDecoder().decode([Palette].self, from: data) {
            saved = decoded
        }
        if let data = defaults.data(forKey: randomKey),
           let decoded = try? JSONDecoder().decode(Palette.self, from: data) {
            randomPalette = decoded
        }
    }

    static func persistSaved() {
        guard let data = try? JSONEncoder().encode(saved) else { return }
        UserDefaults.standard.set(data, forKey: savedKey)
    }

    static func persistRandom() {
        guard let palette = randomPalette,
              let data = try? JSONEncoder().encode(palette) else { return }
        UserDefaults.standard.set(data, forKey: randomKey)
    }

    static func saveCurrentRandom(as name: String) -> Palette {
        let source = randomPalette ?? generateRandom()
        let palette = Palette(id: "custom-\(UUID().uuidString)", name: name, hex: source.hex)
        saved.append(palette)
        persistSaved()
        return palette
    }

    static func renameSaved(id: String, to name: String) {
        guard let index = saved.firstIndex(where: { $0.id == id }) else { return }
        saved[index] = saved[index].renaming(name)
        persistSaved()
        if current.id == id {
            current = saved[index]
        }
    }

    static func deleteSaved(id: String) -> Bool {
        let wasCurrent = current.id == id
        saved.removeAll { $0.id == id }
        persistSaved()
        return wasCurrent
    }

    static func nextCustomName() -> String {
        let prefix = "Custom "
        let numbers = saved.compactMap { palette -> Int? in
            guard palette.name.hasPrefix(prefix) else { return nil }
            return Int(palette.name.dropFirst(prefix.count))
        }
        let next = (numbers.max() ?? 0) + 1
        return "\(prefix)\(next)"
    }
}

extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }

    var hexValue: UInt32 {
        guard let rgb = usingColorSpace(.sRGB) else { return 0 }
        let r = UInt32(round(rgb.redComponent * 255))
        let g = UInt32(round(rgb.greenComponent * 255))
        let b = UInt32(round(rgb.blueComponent * 255))
        return (r << 16) | (g << 8) | b
    }
}

enum TrailStyle: String, CaseIterable {
    case pixelSquares
    case line

    var menuTitle: String {
        switch self {
        case .pixelSquares: return "Pixel Squares"
        case .line: return "Line"
        }
    }
}

/// Renders trail cells as short-lived layers. Core Animation drives the fade,
/// so nothing runs on the CPU once all cells have expired.
@MainActor
final class TrailView: NSView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.masksToBounds = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func spawn(rect: CGRect, color: NSColor, lifetime: CFTimeInterval, endScale: CGFloat) {
        guard let host = layer else { return }

        let cell = CALayer()
        cell.frame = rect
        cell.backgroundColor = color.cgColor
        cell.cornerRadius = rect.width * 0.15

        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 1
        fade.toValue = 0

        let shrink = CABasicAnimation(keyPath: "transform.scale")
        shrink.fromValue = 1
        shrink.toValue = endScale

        let group = CAAnimationGroup()
        group.animations = [fade, shrink]
        group.duration = lifetime
        group.timingFunction = CAMediaTimingFunction(name: .easeIn)

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        CATransaction.setCompletionBlock { [weak cell] in
            cell?.removeFromSuperlayer()
        }
        cell.opacity = 0
        cell.add(group, forKey: "trail")
        host.addSublayer(cell)
        CATransaction.commit()
    }

    /// Short round-capped stroke that fades and thins like a square cell.
    func spawnLine(
        from: CGPoint,
        to: CGPoint,
        color: NSColor,
        width: CGFloat,
        lifetime: CFTimeInterval,
        endWidth: CGFloat
    ) {
        guard let host = layer else { return }

        let path = CGMutablePath()
        path.move(to: from)
        path.addLine(to: to)

        let stroke = CAShapeLayer()
        stroke.path = path
        stroke.strokeColor = color.cgColor
        stroke.fillColor = nil
        stroke.lineWidth = width
        stroke.lineCap = .round
        stroke.lineJoin = .round

        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 1
        fade.toValue = 0

        let thin = CABasicAnimation(keyPath: "lineWidth")
        thin.fromValue = width
        thin.toValue = endWidth

        let group = CAAnimationGroup()
        group.animations = [fade, thin]
        group.duration = lifetime
        group.timingFunction = CAMediaTimingFunction(name: .easeIn)

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        CATransaction.setCompletionBlock { [weak stroke] in
            stroke?.removeFromSuperlayer()
        }
        stroke.opacity = 0
        stroke.add(group, forKey: "trail")
        host.addSublayer(stroke)
        CATransaction.commit()
    }
}
