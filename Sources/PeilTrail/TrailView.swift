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
        0xD32F2F, // True red (not the rose/pink 0xC44569)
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

enum LineWidth: String, CaseIterable {
    case bold
    case medium
    case thin

    var menuTitle: String {
        switch self {
        case .bold: return "Bold"
        case .medium: return "Medium"
        case .thin: return "Thin"
        }
    }

    var points: CGFloat {
        switch self {
        case .bold: return 12
        case .medium: return 9
        case .thin: return 6
        }
    }
}

enum LineReleaseFade: String, CaseIterable {
    case instant
    case wave

    var menuTitle: String {
        switch self {
        case .instant: return "Instant"
        case .wave: return "Tail to Head"
        }
    }
}

/// One sampled point of the Line trail in global screen coordinates.
/// `startsNewStroke` separates distinct ⌘ holds (or display jumps) so the
/// renderer never connects two unrelated strokes. `releaseTime` is set when ⌘
/// is released in persistent mode so the whole stroke fades together.
struct TrailPoint {
    let point: CGPoint
    let time: CFTimeInterval
    let startsNewStroke: Bool
    var releaseTime: CFTimeInterval? = nil
}

/// Pixel Squares are short-lived CA layers (Core Animation drives their fade,
/// so nothing runs on the CPU once all cells have expired). The Line trail is
/// rasterised as one continuous distance field with age-based width and opacity,
/// so there are no segment seams, double-composited overlaps or alpha bands.
@MainActor
final class TrailView: NSView {
    private struct LineSample {
        let pos: CGPoint
        let time: CFTimeInterval
    }

    private var linePoints: [TrailPoint] = []
    private var lineRGB: (CGFloat, CGFloat, CGFloat) = (1, 0, 0)
    private var lineNow: CFTimeInterval = 0
    private var lineOrigin: CGPoint = .zero
    private var lineWidth: CGFloat = 10
    private var lineLifetime: CFTimeInterval = 0.6
    private var lineEndWidthFactor: CGFloat = 0.25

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

    func renderLine(
        points: [TrailPoint],
        color: NSColor,
        now: CFTimeInterval,
        origin: CGPoint,
        width: CGFloat,
        lifetime: CFTimeInterval,
        endWidthFactor: CGFloat
    ) {
        let srgb = color.usingColorSpace(.sRGB) ?? color
        linePoints = points
        lineRGB = (srgb.redComponent, srgb.greenComponent, srgb.blueComponent)
        lineNow = now
        lineOrigin = origin
        lineWidth = width
        lineLifetime = lifetime
        lineEndWidthFactor = endWidthFactor
        needsDisplay = true
    }

    func clearLine() {
        guard !linePoints.isEmpty else { return }
        linePoints = []
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext,
              !linePoints.isEmpty else { return }
        drawLine(in: context)
    }

    /// Rasterises the trail as a continuous signed-distance alpha field: every
    /// pixel's alpha comes from its distance to the smoothed centreline and the
    /// age at the closest point. One single image is composited, so there are no
    /// band boundaries, overlapping double-alpha, or anti-aliasing seams.
    private func drawLine(in context: CGContext) {
        let lifetime = max(lineLifetime, 0.001)
        let scale = min(2, max(1, layer?.contentsScale ?? 1))
        let maxRadius = lineWidth / 2
        let pad = maxRadius + 1

        // Split into separate ⌘ strokes and convert to this window's coordinates.
        var runs: [[LineSample]] = []
        var current: [LineSample] = []
        for point in linePoints {
            if point.startsNewStroke && !current.isEmpty {
                runs.append(current)
                current = []
            }
            current.append(LineSample(
                pos: CGPoint(x: point.point.x - lineOrigin.x, y: point.point.y - lineOrigin.y),
                time: point.time
            ))
        }
        if !current.isEmpty { runs.append(current) }
        guard !runs.isEmpty else { return }

        // Damped interior points per stroke; head stays at the exact mouse position.
        let rawFactor = UserDefaults.standard.double(forKey: "PTStreamline")
        let factor = rawFactor > 0 ? min(1, CGFloat(rawFactor)) : 0.6
        let streamedRuns = runs.map { streamline($0, t: factor) }

        var minX = CGFloat.infinity, minY = CGFloat.infinity
        var maxX = -CGFloat.infinity, maxY = -CGFloat.infinity
        for run in streamedRuns {
            for sample in run {
                minX = min(minX, sample.pos.x)
                maxX = max(maxX, sample.pos.x)
                minY = min(minY, sample.pos.y)
                maxY = max(maxY, sample.pos.y)
            }
        }
        let box = CGRect(
            x: minX - pad, y: minY - pad,
            width: (maxX - minX) + pad * 2,
            height: (maxY - minY) + pad * 2
        ).intersection(bounds)
        guard !box.isNull, box.width > 0, box.height > 0 else { return }

        let widthPx = max(1, Int(ceil(box.width * scale)))
        let heightPx = max(1, Int(ceil(box.height * scale)))
        var alpha = [UInt8](repeating: 0, count: widthPx * heightPx)
        let aa = 0.75 / scale

        let useGaussian = !UserDefaults.standard.bool(forKey: "PTDisableGaussian")
        for run in streamedRuns {
            var samples = run.count >= 2 ? smoothedSamples(from: run) : run
            if useGaussian && samples.count >= 4 {
                let rawSigma = UserDefaults.standard.double(forKey: "PTGaussianSigma")
                let sigma = rawSigma > 0 ? CGFloat(rawSigma) : 10
                samples = resampleAndSmooth(samples, spacing: 4, sigma: sigma)
            }
            guard !samples.isEmpty else { continue }
            let segmentCount = max(1, samples.count - 1)
            for i in 0..<segmentCount {
                let a = samples[i]
                let b = samples[min(i + 1, samples.count - 1)]
                let vx = b.pos.x - a.pos.x
                let vy = b.pos.y - a.pos.y
                let lengthSquared = vx * vx + vy * vy
                // A 6 px segment changes age by only a few ms, so linear
                // interpolation of width/alpha is exact to sub-1/255.
                let lookA = appearance(for: lineNow - a.time, lifetime: lifetime)
                let lookB = appearance(for: lineNow - b.time, lifetime: lifetime)
                let dWidth = lookB.width - lookA.width
                let dAlpha = lookB.alpha - lookA.alpha

                let x0 = max(0, Int(floor((min(a.pos.x, b.pos.x) - pad - box.minX) * scale)))
                let x1 = min(widthPx - 1, Int(ceil((max(a.pos.x, b.pos.x) + pad - box.minX) * scale)))
                // Row 0 is the top of the image (box.maxY), so y indices flip.
                let y0 = max(0, Int(floor((box.maxY - (max(a.pos.y, b.pos.y) + pad)) * scale)))
                let y1 = min(heightPx - 1, Int(ceil((box.maxY - (min(a.pos.y, b.pos.y) - pad)) * scale)))

                for py in y0...y1 {
                    // CGImage row 0 is the top of the drawn rect; user-space y is up.
                    let y = box.maxY - (CGFloat(py) + 0.5) / scale
                    let row = py * widthPx
                    for px in x0...x1 {
                        let x = box.minX + (CGFloat(px) + 0.5) / scale
                        let t: CGFloat = lengthSquared > 1e-8
                            ? min(1, max(0, ((x - a.pos.x) * vx + (y - a.pos.y) * vy) / lengthSquared))
                            : 0
                        let dx = x - (a.pos.x + vx * t)
                        let dy = y - (a.pos.y + vy * t)
                        let distSquared = dx * dx + dy * dy
                        let outer = (lookA.width + dWidth * t) / 2 + aa
                        guard distSquared < outer * outer else { continue }
                        let coverage = min(1, (outer - sqrt(distSquared)) / (2 * aa))
                        let alphaAtPixel = lookA.alpha + dAlpha * t
                        let value = UInt8((alphaAtPixel * coverage * 255).rounded())
                        let index = row + px
                        // max, not source-over: overlapping segment footprints never
                        // double-composite into bright dots or dark seams.
                        if value > alpha[index] { alpha[index] = value }
                    }
                }
            }
        }

        let r = UInt8(round(lineRGB.0 * 255))
        let g = UInt8(round(lineRGB.1 * 255))
        let b = UInt8(round(lineRGB.2 * 255))
        var rgba = [UInt8](repeating: 0, count: alpha.count * 4)
        for i in 0..<alpha.count {
            let a = alpha[i]
            guard a > 0 else { continue }
            let k = i * 4
            rgba[k] = UInt8((CGFloat(r) * CGFloat(a) / 255).rounded())
            rgba[k + 1] = UInt8((CGFloat(g) * CGFloat(a) / 255).rounded())
            rgba[k + 2] = UInt8((CGFloat(b) * CGFloat(a) / 255).rounded())
            rgba[k + 3] = a
        }
        guard let provider = CGDataProvider(data: Data(rgba) as CFData),
              let image = CGImage(
                  width: widthPx, height: heightPx,
                  bitsPerComponent: 8, bitsPerPixel: 32,
                  bytesPerRow: widthPx * 4,
                  space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                  provider: provider, decode: nil,
                  shouldInterpolate: false, intent: .defaultIntent
              ) else { return }
        context.draw(image, in: box)
    }

    /// Streamline filter for interior points of one stroke, adapted from
    /// perfect-freehand (MIT, Steve Ruiz) `getStrokePoints.ts`:
    /// https://github.com/steveruizok/perfect-freehand
    /// Each point moves a fraction `t` toward the previously emitted point,
    /// damping hand tremor without shifting the stroke head (last point = raw
    /// mouse location). Timestamps travel with the points for age-based fade.
    private func streamline(_ points: [LineSample], t: CGFloat) -> [LineSample] {
        guard points.count > 2 else { return points }
        var out: [LineSample] = [points[0]]
        for i in 1..<(points.count - 1) {
            let q = out[i - 1]
            let p = points[i]
            out.append(LineSample(
                pos: CGPoint(x: q.pos.x + (p.pos.x - q.pos.x) * t,
                             y: q.pos.y + (p.pos.y - q.pos.y) * t),
                time: q.time + (p.time - q.time) * t
            ))
        }
        out.append(points[points.count - 1])
        return out
    }

    /// Age-based fade and taper of the stroke's centreline.
    private func appearance(for age: CFTimeInterval, lifetime: CFTimeInterval) -> (width: CGFloat, alpha: CGFloat) {
        let u = min(max(age / lifetime, 0), 1)
        let fade = 1 - u * u * u // stays solid, fades smoothly near the tail
        let width = lineWidth * (lineEndWidthFactor + (1 - lineEndWidthFactor) * fade)
        return (width, fade)
    }

    /// Resample at uniform ~4 px arc length, then apply a symmetric Gaussian
    /// (sigma in px) whose window shrinks to zero at the stroke head so the
    /// head stays exactly on the cursor while the body loses sharp kinks.
    private func resampleAndSmooth(_ samples: [LineSample], spacing: CGFloat, sigma: CGFloat) -> [LineSample] {
        guard samples.count >= 2 else { return samples }
        var resampled: [LineSample] = [samples[0]]
        var carry: CGFloat = 0
        for i in 1..<samples.count {
            let a = samples[i - 1]
            let b = samples[i]
            let segLen = hypot(b.pos.x - a.pos.x, b.pos.y - a.pos.y)
            guard segLen > 1e-6 else { continue }
            var along = spacing - carry
            while along <= segLen {
                let t = along / segLen
                resampled.append(LineSample(
                    pos: CGPoint(x: a.pos.x + (b.pos.x - a.pos.x) * t,
                                 y: a.pos.y + (b.pos.y - a.pos.y) * t),
                    time: a.time + (b.time - a.time) * Double(t)
                ))
                along += spacing
            }
            carry = segLen - (along - spacing)
        }
        resampled.append(samples[samples.count - 1])
        guard resampled.count >= 4 else { return resampled }

        let count = resampled.count
        var tailArc = [CGFloat](repeating: 0, count: count)
        for i in 1..<count {
            tailArc[i] = tailArc[i - 1] + hypot(
                resampled[i].pos.x - resampled[i - 1].pos.x,
                resampled[i].pos.y - resampled[i - 1].pos.y
            )
        }
        let totalArc = tailArc[count - 1]
        let radius = Int(ceil(3 * sigma / spacing))

        var out = [LineSample]()
        out.reserveCapacity(count)
        for i in 0..<count {
            // Window shrinks within 3*sigma of the head (zero at head itself).
            let distToHead = totalArc - tailArc[i]
            let window = min(1, distToHead / (3 * sigma))
            let localSigma = sigma * window
            if localSigma < 0.25 {
                out.append(resampled[i])
                continue
            }
            let localInv = 1 / (2 * localSigma * localSigma)
            let lo = max(0, i - radius)
            let hi = min(count - 1, i + radius)
            var wx: CGFloat = 0, wy: CGFloat = 0, wt: CFTimeInterval = 0, wsum: CGFloat = 0
            for j in lo...hi {
                let d = tailArc[j] - tailArc[i]
                let w = exp(-d * d * localInv)
                wx += resampled[j].pos.x * w
                wy += resampled[j].pos.y * w
                wt += resampled[j].time * w
                wsum += w
            }
            out.append(LineSample(
                pos: CGPoint(x: wx / wsum, y: wy / wsum),
                time: wt / Double(wsum)
            ))
        }
        // Guarantee the head is the exact raw cursor position (zero lag).
        out[count - 1] = resampled[count - 1]
        return out
    }

    /// Centripetal Catmull-Rom (α = 0.5) converted to cubic Bézier segments.
    /// Unlike uniform Catmull-Rom, knot spacing follows √distance, so unevenly
    /// spaced hand samples keep smooth curvature without corners or overshoot.
    private func smoothedSamples(from points: [LineSample]) -> [LineSample] {
        let count = points.count
        guard count >= 2 else { return [] }
        let spacing: CGFloat = 6

        var samples: [LineSample] = []
        samples.reserveCapacity(count * 8)

        for i in 0..<(count - 1) {
            let p0 = points[max(0, i - 1)]
            let p1 = points[i]
            let p2 = points[i + 1]
            let p3 = points[min(count - 1, i + 2)]

            let d1 = max(1e-3, hypot(p1.pos.x - p0.pos.x, p1.pos.y - p0.pos.y))
            let d2 = max(1e-3, hypot(p2.pos.x - p1.pos.x, p2.pos.y - p1.pos.y))
            let d3 = max(1e-3, hypot(p3.pos.x - p2.pos.x, p3.pos.y - p2.pos.y))
            let k1 = sqrt(d1), k2 = sqrt(d2), k3 = sqrt(d3)

            // Nonuniform Catmull-Rom tangents -> cubic Bézier handles:
            // B1 = P1 + (P2 - P0) * k2 / (3 * (k1 + k2))
            // B2 = P2 - (P3 - P1) * k2 / (3 * (k2 + k3))
            let wa = k2 / (3 * (k1 + k2))
            let wb = k2 / (3 * (k2 + k3))
            let b0 = p1.pos
            let b1 = CGPoint(
                x: p1.pos.x + (p2.pos.x - p0.pos.x) * wa,
                y: p1.pos.y + (p2.pos.y - p0.pos.y) * wa
            )
            let b2 = CGPoint(
                x: p2.pos.x - (p3.pos.x - p1.pos.x) * wb,
                y: p2.pos.y - (p3.pos.y - p1.pos.y) * wb
            )
            let b3 = p2.pos

            let t0 = p1.time
            let t3 = p2.time
            let t1 = min(max(p1.time + (p2.time - p0.time) * wa, t0), t3)
            let t2 = min(max(p2.time - (p3.time - p1.time) * wb, t0), t3)

            let approxLength = d2
                + hypot(b1.x - b0.x, b1.y - b0.y)
                + hypot(b2.x - b3.x, b2.y - b3.y)
            let steps = max(2, Int(ceil(approxLength / spacing)))
            for j in 0..<steps {
                let t = CGFloat(j) / CGFloat(steps)
                let inv = 1 - t
                let w0 = inv * inv * inv
                let w1 = 3 * inv * inv * t
                let w2 = 3 * inv * t * t
                let w3 = t * t * t
                samples.append(LineSample(
                    pos: CGPoint(
                        x: w0 * b0.x + w1 * b1.x + w2 * b2.x + w3 * b3.x,
                        y: w0 * b0.y + w1 * b1.y + w2 * b2.y + w3 * b3.y
                    ),
                    time: w0 * t0 + w1 * t1 + w2 * t2 + w3 * t3
                ))
            }
        }
        samples.append(points[count - 1])
        return samples
    }
}
