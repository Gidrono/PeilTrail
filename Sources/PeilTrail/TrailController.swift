import AppKit

private struct GridPoint: Hashable {
    let x: Int
    let y: Int
}

@MainActor
final class TrailController {
    var isEnabled = true {
        didSet {
            if !isEnabled {
                endStroke()
                stopMousePolling()
            }
        }
    }

    var style: TrailStyle = .pixelSquares {
        didSet {
            if style != .line { clearLine() }
        }
    }

    private let overlays: OverlayManager
    private var localMonitor: Any?
    private var flagsTimer: Timer?
    private var mouseTimer: Timer?
    private var lineTimer: Timer?
    private var linePoints: [TrailPoint] = []
    private var lastPoint: NSPoint?
    private var lastSpawn: [GridPoint: CFTimeInterval] = [:]
    /// Sticky Line colour: kept across ⌘ releases until the palette changes.
    private var strokeColor: NSColor?
    private var strokePaletteID: String?

    private let gridSize: CGFloat = 12
    private let cellInset: CGFloat = 1.5
    private let lifetime: CFTimeInterval = 0.6
    private let revisitInterval: CFTimeInterval = 0.12
    private let sparkleChance = 0.35
    private let sparkleSpread = 3
    /// Jumps longer than this (e.g. warping across displays) aren't interpolated.
    private let maxInterpolatedDistance: CGFloat = 1500

    /// Opt-in: keep the Line stroke at full opacity/width until ⌘ is released.
    var persistLineUntilRelease = false
    /// How a held Line fades after ⌘ is released (opt-in via Keep Line menu).
    var releaseFade: LineReleaseFade = .instant
    private let instantReleaseFade: CFTimeInterval = 0.20
    private let waveReleaseFade: CFTimeInterval = 0.22
    private let waveReleaseStagger: CFTimeInterval = 0.22

    private var effectiveReleaseFade: CFTimeInterval {
        switch releaseFade {
        case .instant: return instantReleaseFade
        case .wave: return waveReleaseFade
        }
    }
    /// Line stroke thickness selected in the menu; tapers as it ages/fades.
    var lineWidthOption: LineWidth = .medium
    private let lineEndWidthFactor: CGFloat = 0.35
    /// Rendering runs at display rate, decoupled from the 120 Hz input sampler so
    /// heavy frames can never starve mouse sampling during fast hand sweeps.
    private let lineRenderInterval: TimeInterval = 1.0 / 60.0

    /// Low-rate poll for ⌘ while idle. Avoids Accessibility / global monitors
    /// (incompatible with App Sandbox) and keeps CPU near zero when not drawing.
    private let flagsPollInterval: TimeInterval = 0.1
    /// High-rate poll for mouse location while ⌘ is held. Zero tolerance avoids
    /// timer coalescing, which would widen the gaps between circle samples.
    private let mousePollInterval: TimeInterval = 1.0 / 120.0

    /// Optional input diagnostics (UserDefaults "PTDebugInput", off by default).
    /// "PTDisableCoalescing" toggles NSEvent.isMouseCoalescingEnabled for A/B.
    private static let debugFlag = "PTDebugInput"
    private static let debugURL = FileManager.default.temporaryDirectory.appendingPathComponent("peiltrail_input.csv")
    private var debugBuffer: [String] = []
    private var debugEnabled: Bool { UserDefaults.standard.bool(forKey: Self.debugFlag) }

    private func logDebug(_ kind: String, _ x: CGFloat = 0, _ y: CGFloat = 0, extra: String = "") {
        guard debugEnabled else { return }
        let row = String(format: "%@,%.6f,%.2f,%.2f,%@", kind, CACurrentMediaTime(), x, y, extra)
        debugBuffer.append(row)
        if debugBuffer.count >= 64 { flushDebug() }
    }

    private func flushDebug() {
        guard !debugBuffer.isEmpty else { return }
        let text = debugBuffer.joined(separator: "\n") + "\n"
        debugBuffer.removeAll()
        guard debugEnabled else { return }
        if let handle = try? FileHandle(forWritingTo: Self.debugURL) {
            handle.seekToEndOfFile()
            handle.write(Data(text.utf8))
            try? handle.close()
        } else {
            try? text.write(to: Self.debugURL, atomically: true, encoding: .utf8)
        }
    }

    init(overlays: OverlayManager) {
        self.overlays = overlays
    }

    func start() {
        if UserDefaults.standard.bool(forKey: "PTDisableCoalescing") {
            NSEvent.isMouseCoalescingEnabled = false
        }
        logDebug("config", extra: "coalescing=\(NSEvent.isMouseCoalescingEnabled)")
        // Local monitor still covers events delivered to this process (e.g. while
        // a menu is open). Global monitors need Accessibility and are unavailable
        // in the App Sandbox, so background drawing uses polling instead.
        let mask: NSEvent.EventTypeMask = [
            .mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged, .flagsChanged,
        ]
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            self?.handle(event)
            return event
        }

        let flags = Timer(timeInterval: flagsPollInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.pollCommandKey() }
        }
        flags.tolerance = flagsPollInterval * 0.25
        RunLoop.main.add(flags, forMode: .common)
        flagsTimer = flags
    }

    func stop() {
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
        }
        flagsTimer?.invalidate()
        flagsTimer = nil
        stopMousePolling()
        clearLine()
        flushDebug()
    }

    /// While ⌘ is down, raise the poll rate to track the cursor; otherwise stay
    /// on the cheap flags-only timer. Trade-off vs a global monitor: at most
    /// ~100 ms latency to notice ⌘, and ~60 Hz sampling (not every OS mouse event)
    /// while drawing — fine for a 12 px grid trail.
    private func pollCommandKey() {
        guard isEnabled, NSEvent.modifierFlags.contains(.command) else {
            endStroke()
            stopMousePolling()
            return
        }
        if mouseTimer == nil {
            startMousePollingIfNeeded()
            pollMouse()
        }
    }

    private func startMousePollingIfNeeded() {
        guard mouseTimer == nil else { return }
        let mouse = Timer(timeInterval: mousePollInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.pollMouse() }
        }
        mouse.tolerance = 0
        RunLoop.main.add(mouse, forMode: .common)
        mouseTimer = mouse
    }

    private func stopMousePolling() {
        mouseTimer?.invalidate()
        mouseTimer = nil
    }

    private func endStroke() {
        lastPoint = nil
        if persistLineUntilRelease, !linePoints.isEmpty {
            let released = CACurrentMediaTime()
            // Only stamp the active (unreleased) run; older fading runs keep theirs.
            var runStart = linePoints.count - 1
            while runStart > 0 && !linePoints[runStart].startsNewStroke { runStart -= 1 }
            let span = CGFloat(max(1, linePoints.count - 1 - runStart))
            for i in runStart..<linePoints.count where linePoints[i].releaseTime == nil {
                let progress = CGFloat(i - runStart) / span
                let delay = releaseFade == .wave ? Double(progress) * waveReleaseStagger : 0
                linePoints[i].releaseTime = released + delay
            }
        }
        flushDebug()
        // Line mode keeps strokeColor across ⌘ holds; see ensureStrokeColor().
    }

    private func pollMouse() {
        guard isEnabled, NSEvent.modifierFlags.contains(.command) else {
            endStroke()
            stopMousePolling()
            return
        }
        let point = NSEvent.mouseLocation
        logDebug("poll", point.x, point.y)
        if let lastPoint, lastPoint.x == point.x, lastPoint.y == point.y {
            return
        }
        trace(from: lastPoint ?? point, to: point)
        lastPoint = point
    }

    private func handle(_ event: NSEvent) {
        // NSEvent.modifierFlags reflects the live hardware state, which is more
        // reliable than the flags attached to locally observed mouse events.
        guard isEnabled, NSEvent.modifierFlags.contains(.command) else {
            endStroke()
            stopMousePolling()
            return
        }
        startMousePollingIfNeeded()
        guard event.type != .flagsChanged else { return }

        let point = NSEvent.mouseLocation
        logDebug("event", point.x, point.y, extra: "type=\(event.type.rawValue)")
        trace(from: lastPoint ?? point, to: point)
        lastPoint = point
    }

    private func trace(from start: NSPoint, to end: NSPoint) {
        switch style {
        case .pixelSquares:
            traceSquares(from: start, to: end)
        case .line:
            traceLine(from: start, to: end)
        }
    }

    private func traceSquares(from start: NSPoint, to end: NSPoint) {
        let dx = end.x - start.x
        let dy = end.y - start.y
        let distance = hypot(dx, dy)
        let now = CACurrentMediaTime()

        guard distance <= maxInterpolatedDistance else {
            emit(cell(at: end), now: now)
            return
        }

        let steps = max(1, Int((distance / (gridSize * 0.5)).rounded(.up)))
        for i in 1...steps {
            let t = CGFloat(i) / CGFloat(steps)
            emit(cell(at: NSPoint(x: start.x + dx * t, y: start.y + dy * t)), now: now)
        }

        if lastSpawn.count > 2000 {
            lastSpawn = lastSpawn.filter { now - $0.value < revisitInterval }
        }
    }

    /// Append exact cursor samples to one continuous path — no positional lag.
    /// Centripetal Catmull-Rom in TrailView provides the light curvature
    /// stabilisation; 120 Hz sampling keeps fast hand circles smooth.
    private func traceLine(from start: NSPoint, to end: NSPoint) {
        let distance = hypot(end.x - start.x, end.y - start.y)
        let isWarp = distance > maxInterpolatedDistance
        if isWarp { linePoints.removeAll() }
        let startsNewStroke = lastPoint == nil || isWarp

        let now = CACurrentMediaTime()
        let minStep: CGFloat = persistLineUntilRelease ? 1.5 : 0.5
        if let last = linePoints.last, !startsNewStroke,
           hypot(last.point.x - end.x, last.point.y - end.y) < minStep {
            startLineTimerIfNeeded()
            return
        }
        linePoints.append(TrailPoint(point: end, time: now, startsNewStroke: startsNewStroke))
        logDebug("point", end.x, end.y, extra: "new=\(startsNewStroke ? 1 : 0)")
        startLineTimerIfNeeded()
    }

    private func startLineTimerIfNeeded() {
        guard lineTimer == nil else { return }
        let timer = Timer(timeInterval: lineRenderInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tickLine() }
        }
        timer.tolerance = 0
        RunLoop.main.add(timer, forMode: .common)
        lineTimer = timer
    }

    private func clearLine() {
        logDebug("clear", extra: "points=\(linePoints.count)")
        lineTimer?.invalidate()
        lineTimer = nil
        linePoints.removeAll()
        overlays.clearLine()
    }

    private func tickLine() {
        let now = CACurrentMediaTime()
        if persistLineUntilRelease {
            // Points still held by ⌘ never expire; released points fade in a wave.
            linePoints.removeAll { point in
                guard let released = point.releaseTime else { return false }
                return now - released >= effectiveReleaseFade
            }
        } else {
            linePoints.removeAll { now - $0.time >= lifetime }
        }
        if linePoints.isEmpty {
            clearLine()
        } else {
            logDebug("render", extra: "points=\(linePoints.count)")
            updateLine(now: now)
        }
    }

    private func updateLine(now: CFTimeInterval) {
        // In persistent mode, map each point's age to its ⌘-release time (or 0
        // while still held) so TrailView's fade/taper applies uniformly.
        let points = persistLineUntilRelease
            ? linePoints.map { point in
                TrailPoint(
                    point: point.point,
                    time: point.releaseTime ?? now,
                    startsNewStroke: point.startsNewStroke
                )
            }
            : linePoints
        overlays.renderLine(
            points: points,
            color: ensureStrokeColor(),
            now: now,
            width: lineWidthOption.points,
            lifetime: persistLineUntilRelease ? effectiveReleaseFade : lifetime,
            endWidthFactor: lineEndWidthFactor
        )
    }

    /// Picks a Line colour once per palette selection. Solid palettes have one
    /// colour; multi-colour palettes pick once and stick until the user changes
    /// palette. Pixel Squares still call `Palette.random()` per cell.
    private func ensureStrokeColor() -> NSColor {
        let paletteID = Palette.current.id
        if let strokeColor, strokePaletteID == paletteID {
            return strokeColor
        }
        // Prefer the first colour so solid palettes are deterministic; multi-colour
        // Line strokes also stay stable across ⌘ holds instead of re-rolling.
        let color = Palette.current.colors.first ?? Palette.random()
        strokeColor = color
        strokePaletteID = paletteID
        return color
    }

    private func cell(at point: NSPoint) -> GridPoint {
        GridPoint(x: Int((point.x / gridSize).rounded(.down)), y: Int((point.y / gridSize).rounded(.down)))
    }

    private func emit(_ cell: GridPoint, now: CFTimeInterval) {
        if let last = lastSpawn[cell], now - last < revisitInterval { return }
        lastSpawn[cell] = now

        spawn(cell, size: gridSize - cellInset * 2, lifetime: lifetime, endScale: 0.3)

        if Double.random(in: 0..<1) < sparkleChance {
            let offset = GridPoint(
                x: cell.x + Int.random(in: -sparkleSpread...sparkleSpread),
                y: cell.y + Int.random(in: -sparkleSpread...sparkleSpread)
            )
            if offset != cell {
                spawn(offset, size: gridSize * 0.5, lifetime: lifetime * 0.7, endScale: 0.1)
            }
        }
    }

    private func spawn(_ cell: GridPoint, size: CGFloat, lifetime: CFTimeInterval, endScale: CGFloat) {
        let centerX = (CGFloat(cell.x) + 0.5) * gridSize
        let centerY = (CGFloat(cell.y) + 0.5) * gridSize
        let rect = CGRect(x: centerX - size / 2, y: centerY - size / 2, width: size, height: size)
        overlays.spawn(rect: rect, color: Palette.random(), lifetime: lifetime, endScale: endScale)
    }
}
