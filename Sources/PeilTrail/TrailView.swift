import AppKit
import QuartzCore

struct Palette {
    /// Stable key persisted in UserDefaults; don't rename existing ids.
    let id: String
    let name: String
    let colors: [NSColor]

    init(id: String, name: String, hex: [UInt32]) {
        self.id = id
        self.name = name
        self.colors = hex.map { NSColor(hex: $0) }
    }

    /// Stored id remains `github` so existing UserDefaults keep working.
    static let classic = Palette(id: "github", name: "Classic", hex: [
        0x39D353, 0x2F81F7, 0xA371F7, 0xDB61A2, 0x26A641,
    ])
    static let earthy = Palette(id: "earthy", name: "Earthy", hex: [
        0xEDE6D6, 0x1F5F5B, 0x5F9EA0, 0xD4A62A, 0xC8643B, 0x3B2F2A, 0x8B7D70,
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
    static let neon = Palette(id: "neon", name: "Neon", hex: [
        0xF72585, 0x7209B7, 0x4CC9F0, 0x00FFFF, 0xFF00FF,
    ])
    static let pastel = Palette(id: "pastel", name: "Pastel", hex: [
        0xFFADAD, 0xFFD6A5, 0xFDFFB6, 0xCAFFBF, 0x9BF6FF, 0xA0C4FF, 0xBDB2FF,
    ])
    static let aurora = Palette(id: "aurora", name: "Aurora", hex: [
        0x0B132B, 0x1C2541, 0x5BC0BE, 0x6FFFE9, 0xC77DFF, 0xE0AAFF,
    ])
    static let midnight = Palette(id: "midnight", name: "Midnight", hex: [
        0x0D1B2A, 0x1B263B, 0x415A77, 0x778DA9, 0xE0E1DD,
    ])
    static let candy = Palette(id: "candy", name: "Candy", hex: [
        0xFF71CE, 0x01CDFE, 0x05FFA1, 0xB967FF, 0xFFFB96,
    ])
    static let sakura = Palette(id: "sakura", name: "Sakura", hex: [
        0xFFF0F5, 0xFFB7C5, 0xFF8FAB, 0xFB6F92, 0xC9184A, 0x800F2F,
    ])
    static let citrus = Palette(id: "citrus", name: "Citrus", hex: [
        0xFFF75E, 0xFFE14D, 0xFFC300, 0xFF9F1C, 0xFF6B35, 0x2EC4B6,
    ])
    static let berry = Palette(id: "berry", name: "Berry", hex: [
        0x4A001F, 0x6A0F49, 0x9B1D5A, 0xC9184A, 0xFF4D6D, 0xFF8FA3,
    ])
    static let frost = Palette(id: "frost", name: "Frost", hex: [
        0xF8FBFF, 0xE8F1F8, 0xA8DADC, 0x457B9D, 0x1D3557, 0xBDE0FE,
    ])
    static let cyber = Palette(id: "cyber", name: "Cyber", hex: [
        0x01012B, 0x05D9E8, 0x005678, 0xD300C5, 0xFF2A6D, 0xD1F7FF,
    ])
    static let matcha = Palette(id: "matcha", name: "Matcha", hex: [
        0xF5F0E6, 0xD4E09B, 0xA7C957, 0x6A994E, 0x386641, 0xBC6C25,
    ])
    static let mirage = Palette(id: "mirage", name: "Mirage", hex: [
        0x264653, 0x2A9D8F, 0xE9C46A, 0xF4A261, 0xE76F51, 0xD4A373,
    ])
    static let vapor = Palette(id: "vapor", name: "Vapor", hex: [
        0xFF6AD5, 0xC774E8, 0xAD8CFF, 0x8795E8, 0x94D0FF,
    ])
    static let mono = Palette(id: "mono", name: "Mono", hex: [
        0x111111, 0x333333, 0x666666, 0x999999, 0xCCCCCC, 0xFFFFFF,
    ])
    static let honey = Palette(id: "honey", name: "Honey", hex: [
        0xFFF3B0, 0xFFEE99, 0xF4D35E, 0xEE964B, 0xF95738, 0x0D3B66,
    ])
    static let toxic = Palette(id: "toxic", name: "Toxic", hex: [
        0x39FF14, 0xCCFF00, 0xBFFF00, 0x7FFF00, 0x32CD32, 0x228B22,
    ])
    static let twilight = Palette(id: "twilight", name: "Twilight", hex: [
        0x2D1B4E, 0x4A266A, 0x7B2CBF, 0xC77DFF, 0xE0AAFF, 0xFF9E00, 0xFF6D00,
    ])

    static let all: [Palette] = [
        classic, earthy, sunset, fire, ocean, forest, neon, pastel,
        aurora, midnight, candy, sakura, citrus, berry, frost,
        cyber, matcha, mirage, vapor, mono, honey, toxic, twilight,
    ]
    static var current: Palette = classic

    static func named(_ id: String) -> Palette? {
        all.first { $0.id == id }
    }

    static func random() -> NSColor {
        current.colors.randomElement() ?? .systemGreen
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
}
