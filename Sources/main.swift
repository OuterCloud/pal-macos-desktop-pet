import AppKit
import Foundation

private let petSize = NSSize(width: 190, height: 200)
private let caffeinatePath = "/usr/bin/caffeinate"

private func rgb(_ hex: UInt32, alpha: CGFloat = 1.0) -> NSColor {
    NSColor(
        calibratedRed: CGFloat((hex >> 16) & 0xFF) / 255.0,
        green: CGFloat((hex >> 8) & 0xFF) / 255.0,
        blue: CGFloat(hex & 0xFF) / 255.0,
        alpha: alpha
    )
}

private enum KeepAwakeError: LocalizedError {
    case caffeinateMissing

    var errorDescription: String? {
        switch self {
        case .caffeinateMissing:
            return "找不到 /usr/bin/caffeinate"
        }
    }
}

private final class KeepAwakeController {
    private var persistentProcess: Process?
    private var activityProcesses: [Process] = []
    private var refreshTimer: Timer?
    var onStateChange: ((Bool) -> Void)?

    var isActive: Bool {
        persistentProcess?.isRunning == true
    }

    func start() throws {
        guard !isActive else { return }
        guard FileManager.default.isExecutableFile(atPath: caffeinatePath) else {
            throw KeepAwakeError.caffeinateMissing
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: caffeinatePath)
        process.arguments = ["-dims", "-w", String(ProcessInfo.processInfo.processIdentifier)]
        process.terminationHandler = { [weak self] finishedProcess in
            DispatchQueue.main.async {
                guard let self, self.persistentProcess === finishedProcess else { return }
                self.persistentProcess = nil
                self.stopActivityProcesses()
                self.refreshTimer?.invalidate()
                self.refreshTimer = nil
                self.onStateChange?(false)
            }
        }

        try process.run()
        persistentProcess = process

        refreshTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            self?.refreshUserActivity()
        }
        if let refreshTimer {
            RunLoop.main.add(refreshTimer, forMode: .common)
        }
        refreshUserActivity()
        onStateChange?(true)
    }

    func stop() {
        refreshTimer?.invalidate()
        refreshTimer = nil
        stopActivityProcesses()

        if let process = persistentProcess {
            persistentProcess = nil
            process.terminationHandler = nil
            if process.isRunning {
                process.terminate()
            }
        }
        onStateChange?(false)
    }

    private func refreshUserActivity() {
        guard persistentProcess?.isRunning == true else { return }
        activityProcesses.removeAll { !$0.isRunning }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: caffeinatePath)
        process.arguments = ["-u", "-t", "10"]
        do {
            try process.run()
            activityProcesses.append(process)
        } catch {
            persistentProcess?.terminate()
        }
    }

    private func stopActivityProcesses() {
        for process in activityProcesses where process.isRunning {
            process.terminate()
        }
        activityProcesses.removeAll()
    }
}

private final class PetWindow: NSWindow {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private enum PetSkin: String {
    case cat
    case elephant
    case threeEye
    case liXiaoyao
    case zhaoLinger
    case linYueru
    case anu

    var displayName: String {
        switch self {
        case .cat:
            return "小橘"
        case .elephant:
            return "小象"
        case .threeEye:
            return "三眼"
        case .liXiaoyao:
            return "李逍遥"
        case .zhaoLinger:
            return "赵灵儿"
        case .linYueru:
            return "林月如"
        case .anu:
            return "阿奴"
        }
    }

    var imageResourceName: String? {
        switch self {
        case .cat, .elephant, .threeEye:
            return nil
        case .liXiaoyao:
            return "li-xiaoyao"
        case .zhaoLinger:
            return "zhao-linger"
        case .linYueru:
            return "lin-yueru"
        case .anu:
            return "anu"
        }
    }

    static let all: [PetSkin] = [
        .elephant, .cat, .threeEye,
        .liXiaoyao, .zhaoLinger, .linYueru, .anu
    ]

    private static let storageKey = "desktopPet.skin"

    static var saved: PetSkin {
        guard
            let rawValue = UserDefaults.standard.string(forKey: storageKey),
            let skin = PetSkin(rawValue: rawValue)
        else {
            return .elephant
        }
        return skin
    }

    func save() {
        UserDefaults.standard.set(rawValue, forKey: Self.storageKey)
    }
}

private struct PixelPalette {
    let outline: NSColor
    let body: NSColor
    let light: NSColor
    let dark: NSColor
    let cream: NSColor
    let eye: NSColor
    let white: NSColor
    let pink: NSColor
    let accent: NSColor
    let tusk: NSColor

    static let cat = PixelPalette(
        outline: rgb(0x3A2A24),
        body: rgb(0xF6A94A),
        light: rgb(0xFFD37A),
        dark: rgb(0xCF7F2E),
        cream: rgb(0xFFF1D0),
        eye: rgb(0x261A16),
        white: rgb(0xFFFFFF),
        pink: rgb(0xEF8E9A),
        accent: rgb(0x49D8C8),
        tusk: rgb(0xFFFFFF)
    )

    static let elephant = PixelPalette(
        outline: rgb(0x24334A),
        body: rgb(0x7EA7CC),
        light: rgb(0xB9D5EC),
        dark: rgb(0x5E83A8),
        cream: rgb(0xE7F3FF),
        eye: rgb(0x1C2633),
        white: rgb(0xFFFFFF),
        pink: rgb(0xE99BB7),
        accent: rgb(0x50E0D0),
        tusk: rgb(0xFFF1D4)
    )

    static let threeEye = PixelPalette(
        outline: rgb(0x10151E),
        body: rgb(0x202735),
        light: rgb(0x394355),
        dark: rgb(0x0B0F16),
        cream: rgb(0xFFD8BE),
        eye: rgb(0x171C25),
        white: rgb(0xFFFFFF),
        pink: rgb(0xE99595),
        accent: rgb(0x4FE0CF),
        tusk: rgb(0xF8F4E8)
    )
}

private struct PixelCanvas {
    let origin: NSPoint
    let scale: CGFloat
    let gridSize: Int

    func fill(_ x: Int, _ y: Int, _ width: Int, _ height: Int, _ color: NSColor) {
        guard width > 0, height > 0 else { return }
        let rect = NSRect(
            x: origin.x + CGFloat(x) * scale,
            y: origin.y + CGFloat(gridSize - y - height) * scale,
            width: CGFloat(width) * scale,
            height: CGFloat(height) * scale
        )
        color.setFill()
        NSBezierPath(rect: rect).fill()
    }
}

private final class PetView: NSView {
    var onPetClicked: ((NSPoint) -> Void)?
    var isKeepingAwake = false {
        didSet { needsDisplay = true }
    }
    var skin: PetSkin = PetSkin.saved {
        didSet {
            if persistSkinSelection {
                skin.save()
            }
            needsDisplay = true
        }
    }

    private var activePixelScale: CGFloat {
        if skin.imageResourceName != nil {
            return 2.0
        }
        return skin == .threeEye ? 2.0 : 3.0
    }

    private var activeSpriteGridSize: Int {
        skin == .threeEye ? 48 : 32
    }
    private let startedAt = ProcessInfo.processInfo.systemUptime
    private var skinImages: [PetSkin: NSImage] = [:]
    private var uiImages: [String: NSImage] = [:]
    private var animationTimer: Timer?
    private var trackingArea: NSTrackingArea?
    private var isHovering = false
    private var speechText: String?
    private var speechUntil: TimeInterval = 0
    private var bounceStartedAt: TimeInterval = -1
    private var nextBlinkAt = ProcessInfo.processInfo.systemUptime + 3.2
    private var blinkStartedAt: TimeInterval = -10

    private var dragStartScreenPoint: NSPoint?
    private var dragStartWindowOrigin: NSPoint?
    private var didDrag = false

    var previewElapsed: TimeInterval?
    var previewBlink: CGFloat?
    var persistSkinSelection = true

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        animationTimer?.invalidate()
    }

    func startAnimating() {
        guard animationTimer == nil else { return }
        let timer = Timer(timeInterval: 1.0 / 24.0, target: self, selector: #selector(animationTick), userInfo: nil, repeats: true)
        animationTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func say(_ text: String, seconds: TimeInterval = 4.0) {
        speechText = text
        speechUntil = currentTime() + seconds
        needsDisplay = true
    }

    func bounce() {
        bounceStartedAt = currentTime()
        needsDisplay = true
    }

    @objc private func animationTick() {
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        let time = currentTime()
        let elapsed = previewElapsed ?? (time - startedAt)
        let rawBob = CGFloat(sin(elapsed * 2.2)) * 2.4
        let bob = quantize(rawBob)
        let bounceOffset = quantize(bounceOffset(at: time))
        let blink = previewBlink ?? blinkAmount(at: time)
        let spriteRect = spriteRect(yOffset: bob + bounceOffset)

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current?.shouldAntialias = false
        drawShadow(centerX: bounds.midX)
        drawActiveAura(rect: spriteRect, elapsed: elapsed)
        drawSprite(in: spriteRect, blink: blink)
        NSGraphicsContext.restoreGraphicsState()

        if let text = visibleSpeech(at: time) {
            drawSpeechBubble(text, above: spriteRect.maxY)
        }
    }

    private func quantize(_ value: CGFloat) -> CGFloat {
        floor(value / activePixelScale) * activePixelScale
    }

    private func spriteRect(yOffset: CGFloat) -> NSRect {
        if skin.imageResourceName != nil {
            return NSRect(x: 40, y: 16 + yOffset, width: bounds.width - 80, height: 104)
        }
        let spriteSize = CGFloat(activeSpriteGridSize) * activePixelScale
        return NSRect(
            x: floor((bounds.width - spriteSize) / 2.0),
            y: 25.0 + yOffset,
            width: spriteSize,
            height: spriteSize
        )
    }

    private func currentTime() -> TimeInterval {
        if let previewElapsed {
            return startedAt + previewElapsed
        }
        return ProcessInfo.processInfo.systemUptime
    }

    private func bounceOffset(at time: TimeInterval) -> CGFloat {
        guard bounceStartedAt >= 0 else { return 0 }
        let progress = (time - bounceStartedAt) / 0.45
        guard progress < 1 else {
            bounceStartedAt = -1
            return 0
        }
        return CGFloat(sin(progress * Double.pi)) * 12
    }

    private func blinkAmount(at time: TimeInterval) -> CGFloat {
        if time >= nextBlinkAt {
            blinkStartedAt = time
            nextBlinkAt = time + Double.random(in: 3.2...6.2)
        }

        let blinkElapsed = time - blinkStartedAt
        guard blinkElapsed >= 0, blinkElapsed < 0.15 else { return 1.0 }
        return 0.12
    }

    private func visibleSpeech(at time: TimeInterval) -> String? {
        if time < speechUntil, let speechText {
            return speechText
        }
        guard isHovering else { return nil }
        return isKeepingAwake ? "清醒模式已开启，点我管理" : "点我一下"
    }

    private func drawShadow(centerX: CGFloat) {
        let halfWidth: CGFloat = skin.imageResourceName == nil ? 24 : 19
        let shadow = rgb(0x263244, alpha: 0.14)
        fillScreenRect(NSRect(x: centerX - halfWidth, y: 20, width: halfWidth * 2, height: 3), color: shadow)
        fillScreenRect(NSRect(x: centerX - halfWidth * 0.75, y: 17, width: halfWidth * 1.5, height: 3), color: rgb(0x263244, alpha: 0.09))
    }

    private func drawActiveAura(rect: NSRect, elapsed: TimeInterval) {
        guard isKeepingAwake else { return }
        let pulse = CGFloat((sin(elapsed * 2.8) + 1.0) / 2.0)
        let color = rgb(0x50E0D0, alpha: 0.34 + pulse * 0.22)
        let unit = activePixelScale
        let left = rect.minX - unit * 2
        let right = rect.maxX + unit
        let bottom = rect.minY + unit * 2
        let top = rect.maxY - unit * 2
        let arm = unit * 6

        fillScreenRect(NSRect(x: left, y: bottom, width: unit, height: arm), color: color)
        fillScreenRect(NSRect(x: left, y: bottom, width: arm, height: unit), color: color)
        fillScreenRect(NSRect(x: right - unit, y: bottom, width: unit, height: arm), color: color)
        fillScreenRect(NSRect(x: right - arm, y: bottom, width: arm, height: unit), color: color)
        fillScreenRect(NSRect(x: left, y: top - arm, width: unit, height: arm), color: color)
        fillScreenRect(NSRect(x: left, y: top - unit, width: arm, height: unit), color: color)
        fillScreenRect(NSRect(x: right - unit, y: top - arm, width: unit, height: arm), color: color)
        fillScreenRect(NSRect(x: right - arm, y: top - unit, width: arm, height: unit), color: color)
    }

    private func drawSprite(in rect: NSRect, blink: CGFloat) {
        if let image = bundledImage(for: skin) {
            let targetRect = aspectFitRect(imageSize: image.size, in: rect)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current?.imageInterpolation = .none
            image.draw(
                in: targetRect,
                from: NSRect(origin: .zero, size: image.size),
                operation: .sourceOver,
                fraction: 1.0,
                respectFlipped: false,
                hints: nil
            )
            NSGraphicsContext.restoreGraphicsState()
            return
        }

        let canvas = PixelCanvas(origin: rect.origin, scale: activePixelScale, gridSize: activeSpriteGridSize)
        switch skin {
        case .cat:
            drawCat(on: canvas, blink: blink)
        case .elephant:
            drawElephant(on: canvas, blink: blink)
        case .threeEye:
            drawThreeEye(on: canvas, blink: blink)
        case .liXiaoyao, .zhaoLinger, .linYueru, .anu:
            break
        }
    }

    private func bundledImage(for skin: PetSkin) -> NSImage? {
        if let cached = skinImages[skin] {
            return cached
        }
        guard
            let resourceName = skin.imageResourceName,
            let url = Bundle.main.url(forResource: resourceName, withExtension: "png", subdirectory: "Skins"),
            let image = NSImage(contentsOf: url)
        else {
            if skin.imageResourceName != nil {
                NSLog("DesktopPet: missing bundled skin image for %@", skin.rawValue)
            }
            return nil
        }
        skinImages[skin] = image
        return image
    }

    private func aspectFitRect(imageSize: NSSize, in bounds: NSRect) -> NSRect {
        guard imageSize.width > 0, imageSize.height > 0 else { return bounds }
        let scale = min(bounds.width / imageSize.width, bounds.height / imageSize.height)
        let size = NSSize(width: imageSize.width * scale, height: imageSize.height * scale)
        return NSRect(
            x: bounds.midX - size.width / 2.0,
            y: bounds.minY,
            width: size.width,
            height: size.height
        )
    }

    private func drawCat(on canvas: PixelCanvas, blink: CGFloat) {
        let palette = PixelPalette.cat

        let tailBlocks: [(Int, Int, Int, Int)] = [
            (25, 17, 3, 2),
            (27, 19, 2, 3),
            (26, 22, 4, 2)
        ]
        for block in tailBlocks {
            canvas.fill(block.0, block.1, block.2, block.3, palette.outline)
        }
        canvas.fill(26, 17, 1, 1, palette.body)
        canvas.fill(27, 19, 1, 2, palette.body)
        canvas.fill(27, 22, 2, 1, palette.body)

        drawStackedShape(
            on: canvas,
            spans: [(3, 10, 4), (4, 9, 6), (5, 8, 7), (6, 7, 9), (7, 7, 10), (8, 7, 11)],
            outline: palette.outline,
            fill: palette.body
        )
        drawStackedShape(
            on: canvas,
            spans: [(3, 18, 4), (4, 17, 6), (5, 17, 7), (6, 16, 9), (7, 15, 10), (8, 14, 11)],
            outline: palette.outline,
            fill: palette.body
        )
        canvas.fill(9, 5, 4, 1, palette.pink)
        canvas.fill(9, 6, 5, 2, palette.pink)
        canvas.fill(19, 5, 4, 1, palette.pink)
        canvas.fill(18, 6, 5, 2, palette.pink)

        canvas.fill(9, 24, 5, 5, palette.outline)
        canvas.fill(10, 25, 3, 3, palette.body)
        canvas.fill(18, 24, 5, 5, palette.outline)
        canvas.fill(19, 25, 3, 3, palette.body)

        let bodySpans: [(Int, Int, Int)] = [
            (8, 10, 12), (9, 8, 16), (10, 7, 18), (11, 6, 20),
            (12, 6, 20), (13, 5, 22), (14, 5, 22), (15, 5, 22),
            (16, 5, 22), (17, 5, 22), (18, 5, 22), (19, 5, 22),
            (20, 5, 22), (21, 6, 20), (22, 6, 20), (23, 7, 18),
            (24, 8, 16), (25, 10, 12)
        ]
        drawStackedShape(on: canvas, spans: bodySpans, outline: palette.outline, fill: palette.body)

        canvas.fill(8, 10, 3, 2, palette.light)
        canvas.fill(20, 11, 2, 1, palette.light)
        canvas.fill(11, 20, 10, 1, palette.cream)
        canvas.fill(11, 21, 10, 3, palette.cream)
        canvas.fill(12, 24, 8, 1, palette.cream)

        let eyeY = blink > 0.55 ? 14 : 12
        let eyeHeight = blink > 0.55 ? 1 : 4
        canvas.fill(11, eyeY, 3, eyeHeight, palette.eye)
        canvas.fill(18, eyeY, 3, eyeHeight, palette.eye)
        if blink <= 0.55 {
            canvas.fill(11, 12, 1, 1, palette.white)
            canvas.fill(18, 12, 1, 1, palette.white)
        }

        canvas.fill(8, 17, 3, 1, palette.pink)
        canvas.fill(21, 17, 3, 1, palette.pink)
        canvas.fill(15, 17, 2, 1, palette.eye)
        canvas.fill(14, 18, 4, 1, palette.eye)
    }

    private func drawElephant(on canvas: PixelCanvas, blink: CGFloat) {
        let palette = PixelPalette.elephant

        let leftEarSpans: [(Int, Int, Int)] = [
            (8, 6, 5), (9, 4, 7), (10, 3, 8), (11, 2, 10),
            (12, 2, 10), (13, 2, 10), (14, 3, 9), (15, 4, 8),
            (16, 5, 7), (17, 6, 6)
        ]
        let rightEarSpans = leftEarSpans.map { (y, x, width) in
            (y, 32 - x - width, width)
        }
        drawStackedShape(on: canvas, spans: leftEarSpans, outline: palette.outline, fill: palette.body)
        drawStackedShape(on: canvas, spans: rightEarSpans, outline: palette.outline, fill: palette.body)

        canvas.fill(4, 10, 5, 1, palette.pink)
        canvas.fill(4, 11, 6, 3, palette.pink)
        canvas.fill(23, 10, 5, 1, palette.pink)
        canvas.fill(22, 11, 6, 3, palette.pink)

        canvas.fill(10, 24, 5, 5, palette.outline)
        canvas.fill(11, 25, 3, 3, palette.body)
        canvas.fill(18, 24, 5, 5, palette.outline)
        canvas.fill(19, 25, 3, 3, palette.body)

        let bodySpans: [(Int, Int, Int)] = [
            (7, 12, 8), (8, 11, 10), (9, 10, 12), (10, 9, 14),
            (11, 9, 14), (12, 9, 14), (13, 9, 14), (14, 9, 14),
            (15, 9, 14), (16, 9, 14), (17, 9, 14), (18, 9, 14),
            (19, 9, 14), (20, 9, 14), (21, 10, 12), (22, 10, 12),
            (23, 11, 10), (24, 12, 8)
        ]
        drawStackedShape(on: canvas, spans: bodySpans, outline: palette.outline, fill: palette.body)

        canvas.fill(11, 9, 3, 2, palette.light)
        canvas.fill(12, 17, 8, 2, palette.cream)

        canvas.fill(14, 18, 4, 10, palette.outline)
        canvas.fill(15, 18, 2, 8, palette.body)
        canvas.fill(16, 26, 6, 3, palette.outline)
        canvas.fill(16, 27, 4, 1, palette.body)
        canvas.fill(20, 23, 2, 3, palette.outline)
        canvas.fill(19, 24, 1, 1, palette.body)

        canvas.fill(12, 22, 1, 4, palette.tusk)
        canvas.fill(19, 22, 1, 4, palette.tusk)

        let eyeY = blink > 0.55 ? 13 : 12
        let eyeHeight = blink > 0.55 ? 1 : 3
        canvas.fill(12, eyeY, 2, eyeHeight, palette.eye)
        canvas.fill(18, eyeY, 2, eyeHeight, palette.eye)
        if blink <= 0.55 {
            canvas.fill(12, 12, 1, 1, palette.white)
            canvas.fill(18, 12, 1, 1, palette.white)
        }

        canvas.fill(8, 17, 3, 1, palette.pink)
        canvas.fill(21, 17, 3, 1, palette.pink)
        canvas.fill(15, 2, 2, 2, palette.accent)
        canvas.fill(18, 5, 1, 1, palette.accent)
    }

    private func drawThreeEye(on canvas: PixelCanvas, blink: CGFloat) {
        let rows: [String] = [
            ".......RRRRR....................................",
            ".......RqqrrR...................................",
            ".......RrRqRR...................................",
            ".......RrRrRrR..................................",
            "........RrRqRR...............OSSSSO.............",
            "........RrRrRqR............HHSSSSSSSO...........",
            "........RrRrRrqRRRR.......HHSSSSSSSSSO..........",
            "........RrrRrRRRRRrR.....HHSSSOOOOSSSSO.........",
            "........RrrRqR....RrR...HHSSSOWWWWOSSSSO........",
            ".........RrRrR.....RrR..OSSSSOWEEWOSSSSO........",
            ".........RrRRrR.....RR.OSSSSSOWWWWOSSSSDO.......",
            "..........RrRrR......RROSSSSSSOOOOSSSSSDO.......",
            "..........RrrRqR....ROOOSSSSSSSSSSSSSSSDOOO.....",
            "..........RrrRrRRRR.ROSOOOOSSSSSSSSSSOOOOSO.....",
            ".........RrrrRrRrrrRrOSOSSSOOSSSSSSOOSSDOSO.....",
            ".........RrrrrRrRrrrrOSOSSOOSSSSSSSSOOSDOSO.....",
            "........RRrrrrRqRrrrrOOOSOWEOSSSSSSOEWODOOO.....",
            "......RRR.RRRRRrRrrrROOOSOWEOSSSSSSOEWODOOO.....",
            "....RRR.......RRrRrR...OSOEEOSSSSSSOEEODO.......",
            "...RR.........RRrRrR....KSOOSSSDDSSSOOSK........",
            "...R..........RrRqRrR....OSSSSMSSMSSSDO.........",
            "..R...........RrRrRrR.....OSSDSMMSDSSO..........",
            ".RR.......RRRRrrRrRrrR.....OOSSSSSSOOCO.........",
            ".RR.....RRrrrrrrrRrRrROOWWOWWWOSSOWWWOWOCCCCO...",
            ".RrRRR.RrrrrrrrrrRqROSSSOHOWWWWWWWWWWOWHOCCCCO..",
            ".RrrrrRrrrrrrrrrrRrROSSSOWOOWWWWWWWWWOWOOCCCCO..",
            ".RrrrrrrrrrrrrrrrrRrODOOOOOOWWWWWWWWWOOOOOCCCCO.",
            ".RrrrrrrrrrrrrrrRRRrR.LCCCOCOGGGGGGGGOLOSOCCCCO.",
            ".RrrrrrrrrrRRRRR...RqROCCCOCOWWWWWWWWOLOSOLCCCCO",
            "..RrrrrrrRR........RrR.OCCOOOWWWWWWWWOOODOOCCCCO",
            "...RrrrRR..........RrR..OCOOOOOOCCOOOOOOOOOCCCCO",
            "...RrRR.............RrR.....OUUOCCOUUO...OLCCO..",
            "....R...............RqR.....OUUO..OUUO..OCCO....",
            ".....................RrR....OVUO..OVUO..........",
            ".....................RrR....OVUO..OVUO..........",
            ".....................RrR....OUUO..OUUO..........",
            "......................RqR.OOOOOO..OOOOOO........",
            "......................RrR.WWWWWW..WWWWWW........",
            "......................RrRGGGGGGG..GGGGGGG.......",
            ".......................RrR......................",
            ".......................RqR......................",
            "........................RrR.....................",
            "........................RrR.....................",
            "........................RrR.....................",
            ".........................RqR....................",
            ".........................RrR....................",
            ".........................RrR....................",
            "..........................RrR...................",        ]
        let skinLight = rgb(0xFFE8D7)
        let skinShade = rgb(0xE4AA88)
        let sclera = rgb(0xFFF9EE)
        let shirtShade = rgb(0xD7D8D4)
        let cape = rgb(0x123B6D)
        let capeLight = rgb(0x2B64A8)
        let capeDark = rgb(0x0B2345)
        let pants = rgb(0x1C4D8C)
        let pantsLight = rgb(0x2B6DB6)
        let gold = rgb(0xE9B83E)
        let red = rgb(0xD02230)
        let redLight = rgb(0xF04A4D)
        let redDark = rgb(0x761019)
        let mouth = rgb(0x7D3835)

        let colors: [Character: NSColor] = [
            "O": PixelPalette.threeEye.outline,
            "S": PixelPalette.threeEye.cream,
            "H": skinLight,
            "D": skinShade,
            "W": sclera,
            "G": shirtShade,
            "E": PixelPalette.threeEye.eye,
            "C": cape,
            "L": capeLight,
            "B": capeDark,
            "U": pants,
            "V": pantsLight,
            "R": redDark,
            "r": red,
            "q": redLight,
            "Y": gold,
            "M": mouth,
            "K": PixelPalette.threeEye.pink
        ]

        for (y, row) in rows.enumerated() {
            for (x, character) in row.enumerated() {
                guard let color = colors[character] else { continue }
                canvas.fill(x, y, 1, 1, color)
            }
        }

        if blink > 0.55 {
            let leftEye = (x: 25, y: 15, width: 4, height: 5)
            let rightEye = (x: 35, y: 15, width: 4, height: 5)
            for eye in [leftEye, rightEye] {
                canvas.fill(eye.x, eye.y, eye.width, eye.height, PixelPalette.threeEye.cream)
                canvas.fill(eye.x, eye.y + 2, eye.width, 1, PixelPalette.threeEye.outline)
            }
        }
    }

    private func drawStackedShape(
        on canvas: PixelCanvas,
        spans: [(Int, Int, Int)],
        outline: NSColor,
        fill: NSColor
    ) {
        for (index, span) in spans.enumerated() {
            canvas.fill(span.1, span.0, span.2, 1, outline)
            if index > 0, index < spans.count - 1 {
                canvas.fill(span.1 + 1, span.0, span.2 - 2, 1, fill)
            }
        }
    }

    private func drawSpeechBubble(_ text: String, above spriteTop: CGFloat) {
        guard
            let left = bundledUIImage(named: "dialog-left"),
            let middle = bundledUIImage(named: "dialog-middle"),
            let right = bundledUIImage(named: "dialog-right")
        else {
            fatalError("DesktopPet: missing bundled dialog UI assets")
        }

        let scale: CGFloat = 2.0
        let leftSize = NSSize(width: left.size.width * scale, height: left.size.height * scale)
        let middleSize = NSSize(width: middle.size.width * scale, height: middle.size.height * scale)
        let rightSize = NSSize(width: right.size.width * scale, height: right.size.height * scale)
        let middleRepeats = 4
        let bubbleWidth = leftSize.width + middleSize.width * CGFloat(middleRepeats) + rightSize.width
        let bubbleHeight = leftSize.height
        let bubbleBottom = min(bounds.height - bubbleHeight - 4, spriteTop + 4)
        let bubbleRect = NSRect(
            x: floor((bounds.width - bubbleWidth) / 2.0),
            y: bubbleBottom,
            width: bubbleWidth,
            height: bubbleHeight
        )

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current?.shouldAntialias = false
        drawUIImage(
            left,
            in: NSRect(origin: bubbleRect.origin, size: leftSize)
        )
        for index in 0..<middleRepeats {
            drawUIImage(
                middle,
                in: NSRect(
                    x: bubbleRect.minX + leftSize.width + CGFloat(index) * middleSize.width,
                    y: bubbleRect.minY,
                    width: middleSize.width,
                    height: middleSize.height
                )
            )
        }
        drawUIImage(
            right,
            in: NSRect(
                x: bubbleRect.maxX - rightSize.width,
                y: bubbleRect.minY,
                width: rightSize.width,
                height: rightSize.height
            )
        )
        NSGraphicsContext.restoreGraphicsState()

        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byCharWrapping
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 9.5, weight: .medium),
            .foregroundColor: rgb(0x35271D),
            .paragraphStyle: paragraph
        ]
        let textWidth = bubbleWidth - 36
        let textSize = (text as NSString).boundingRect(
            with: NSSize(width: textWidth, height: 50),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: attributes
        )
        let textRect = NSRect(
            x: bubbleRect.minX + 18,
            y: bubbleRect.midY - textSize.height / 2,
            width: textWidth,
            height: textSize.height
        )
        (text as NSString).draw(in: textRect, withAttributes: attributes)
    }

    private func bundledUIImage(named name: String) -> NSImage? {
        if let cached = uiImages[name] {
            return cached
        }
        guard
            let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "UI"),
            let image = NSImage(contentsOf: url)
        else {
            return nil
        }
        uiImages[name] = image
        return image
    }

    private func drawUIImage(_ image: NSImage, in rect: NSRect) {
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current?.imageInterpolation = .none
        image.draw(
            in: rect,
            from: NSRect(origin: .zero, size: image.size),
            operation: .sourceOver,
            fraction: 1.0,
            respectFlipped: false,
            hints: nil
        )
        NSGraphicsContext.restoreGraphicsState()
    }

    private func fillScreenRect(_ rect: NSRect, color: NSColor) {
        color.setFill()
        NSBezierPath(rect: rect).fill()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            removeTrackingArea(trackingArea)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        isHovering = true
        needsDisplay = true
    }

    override func mouseExited(with event: NSEvent) {
        isHovering = false
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        dragStartScreenPoint = NSEvent.mouseLocation
        dragStartWindowOrigin = window?.frame.origin
        didDrag = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard
            let dragStartScreenPoint,
            let dragStartWindowOrigin,
            let window
        else { return }

        let currentPoint = NSEvent.mouseLocation
        let deltaX = currentPoint.x - dragStartScreenPoint.x
        let deltaY = currentPoint.y - dragStartScreenPoint.y
        if hypot(deltaX, deltaY) > 3 {
            didDrag = true
        }

        var newOrigin = NSPoint(
            x: dragStartWindowOrigin.x + deltaX,
            y: dragStartWindowOrigin.y + deltaY
        )

        if let screen = window.screen {
            let visible = screen.visibleFrame
            newOrigin.x = min(max(newOrigin.x, visible.minX), visible.maxX - window.frame.width)
            newOrigin.y = min(max(newOrigin.y, visible.minY), visible.maxY - window.frame.height)
        }
        window.setFrameOrigin(newOrigin)
    }

    override func mouseUp(with event: NSEvent) {
        if !didDrag {
            onPetClicked?(convert(event.locationInWindow, from: nil))
        }
        dragStartScreenPoint = nil
        dragStartWindowOrigin = nil
    }

    override func rightMouseDown(with event: NSEvent) {
        onPetClicked?(convert(event.locationInWindow, from: nil))
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .pointingHand)
    }
}

private final class AppDelegate: NSObject, NSApplicationDelegate {
    private let petView = PetView(frame: NSRect(origin: .zero, size: petSize))
    private var window: PetWindow!
    private let keepAwake = KeepAwakeController()
    private var menu: NSMenu!
    private var keepAwakeItem: NSMenuItem!
    private var skinMenuItems: [PetSkin: NSMenuItem] = [:]

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupWindow()
        setupMenu()
        wireActions()
        petView.startAnimating()
        petView.say("我是\(petView.skin.displayName)，点我一下看看能做什么。", seconds: 7)
        window.orderFrontRegardless()
    }

    func applicationWillTerminate(_ notification: Notification) {
        keepAwake.stop()
    }

    private func setupWindow() {
        window = PetWindow(
            contentRect: NSRect(origin: .zero, size: petSize),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.contentView = petView
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        window.ignoresMouseEvents = false
        window.acceptsMouseMovedEvents = true
        window.isReleasedWhenClosed = false
        window.hidesOnDeactivate = false
        window.isMovableByWindowBackground = false
        window.animationBehavior = .none
        moveWindowToBottomRight(animated: false)
    }

    private func setupMenu() {
        menu = NSMenu()
        menu.autoenablesItems = false
        menu.minimumWidth = 210

        let header = NSMenuItem(title: "你想让我做什么？", action: nil, keyEquivalent: "")
        header.isEnabled = false
        header.attributedTitle = NSAttributedString(
            string: "你想让我做什么？",
            attributes: [
                .font: NSFont.systemFont(ofSize: 13, weight: .semibold),
                .foregroundColor: NSColor.secondaryLabelColor
            ]
        )
        menu.addItem(header)
        menu.addItem(.separator())

        keepAwakeItem = NSMenuItem(title: "保持清醒", action: #selector(toggleKeepAwake), keyEquivalent: "")
        keepAwakeItem.target = self
        keepAwakeItem.image = NSImage(systemSymbolName: "sun.max.fill", accessibilityDescription: nil)
        menu.addItem(keepAwakeItem)

        let skinRootItem = NSMenuItem(title: "切换形象", action: nil, keyEquivalent: "")
        skinRootItem.image = NSImage(systemSymbolName: "person.crop.circle", accessibilityDescription: nil)
        let skinMenu = NSMenu()
        skinMenu.autoenablesItems = false
        for skin in PetSkin.all {
            let item = NSMenuItem(title: skin.displayName, action: #selector(selectSkin(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = skin.rawValue
            item.isEnabled = true
            skinMenu.addItem(item)
            skinMenuItems[skin] = item
        }
        skinRootItem.submenu = skinMenu
        menu.addItem(skinRootItem)

        let greetItem = NSMenuItem(title: "让我打个招呼", action: #selector(greet), keyEquivalent: "")
        greetItem.target = self
        greetItem.image = NSImage(systemSymbolName: "hand.wave.fill", accessibilityDescription: nil)
        menu.addItem(greetItem)

        let recenterItem = NSMenuItem(title: "回到右下角", action: #selector(recenter), keyEquivalent: "")
        recenterItem.target = self
        recenterItem.image = NSImage(systemSymbolName: "arrow.down.right.circle.fill", accessibilityDescription: nil)
        menu.addItem(recenterItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "退出桌面宠物", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        quitItem.image = NSImage(systemSymbolName: "power", accessibilityDescription: nil)
        menu.addItem(quitItem)
    }

    private func wireActions() {
        petView.onPetClicked = { [weak self] point in
            self?.showMenu(at: point)
        }
        keepAwake.onStateChange = { [weak self] active in
            guard let self else { return }
            self.petView.isKeepingAwake = active
            self.updateKeepAwakeItem(active: active)
        }
    }

    private func showMenu(at point: NSPoint) {
        petView.bounce()
        updateKeepAwakeItem(active: keepAwake.isActive)
        updateSkinItems()
        menu.popUp(positioning: nil, at: point, in: petView)
    }

    private func updateKeepAwakeItem(active: Bool) {
        guard keepAwakeItem != nil else { return }
        keepAwakeItem.state = active ? .on : .off
        keepAwakeItem.title = active ? "停止保持清醒" : "保持清醒"
        keepAwakeItem.image = NSImage(
            systemSymbolName: active ? "bolt.slash.fill" : "sun.max.fill",
            accessibilityDescription: nil
        )
    }

    @objc private func toggleKeepAwake() {
        if keepAwake.isActive {
            keepAwake.stop()
            petView.say("已关闭保持清醒。", seconds: 3)
        } else {
            do {
                try keepAwake.start()
                petView.say("好，我会让电脑保持清醒。", seconds: 4)
            } catch {
                petView.say("启动失败：\(error.localizedDescription)", seconds: 6)
            }
        }
    }

    private func updateSkinItems() {
        for (skin, item) in skinMenuItems {
            item.state = skin == petView.skin ? .on : .off
        }
    }

    @objc private func selectSkin(_ sender: NSMenuItem) {
        guard
            let rawValue = sender.representedObject as? String,
            let skin = PetSkin(rawValue: rawValue)
        else { return }

        if skin == petView.skin {
            petView.bounce()
            return
        }

        petView.skin = skin
        updateSkinItems()
        petView.bounce()
        petView.say("切换成\(skin.displayName)啦。", seconds: 3)
    }

    @objc private func greet() {
        let name = petView.skin.displayName
        let messages = [
            "我在。今天也辛苦啦。",
            "记得喝口水，再继续。",
            "需要我帮忙时，点开菜单就好。",
            "\(name)随时待命。"
        ]
        petView.say(messages.randomElement() ?? "我在。", seconds: 4)
        petView.bounce()
    }

    @objc private func recenter() {
        moveWindowToBottomRight(animated: true)
        petView.say("我回到右下角啦。", seconds: 2.5)
    }

    @objc private func quit() {
        keepAwake.stop()
        NSApp.terminate(nil)
    }

    private func moveWindowToBottomRight(animated: Bool) {
        guard let screen = window.screen ?? NSScreen.main else { return }
        let visible = screen.visibleFrame
        var frame = window.frame
        frame.origin = NSPoint(
            x: visible.maxX - frame.width - 24,
            y: visible.minY + 8
        )
        window.setFrame(frame, display: true, animate: animated)
    }
}

private func renderPreview(to path: String, skin: PetSkin) throws {
    let scale: CGFloat = 2.0
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(petSize.width * scale),
        pixelsHigh: Int(petSize.height * scale),
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        throw NSError(domain: "DesktopPet", code: 1, userInfo: [NSLocalizedDescriptionKey: "无法创建位图"])
    }

    bitmap.size = petSize
    guard let context = NSGraphicsContext(bitmapImageRep: bitmap) else {
        throw NSError(domain: "DesktopPet", code: 2, userInfo: [NSLocalizedDescriptionKey: "无法创建绘图上下文"])
    }

    let view = PetView(frame: NSRect(origin: .zero, size: petSize))
    view.previewElapsed = 1.4
    view.previewBlink = 0.0
    view.persistSkinSelection = false
    view.skin = skin
    view.say("点我一下，看看我能做什么。", seconds: 3600)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    NSColor.clear.setFill()
    NSRect(origin: .zero, size: petSize).fill()
    view.draw(view.bounds)
    NSGraphicsContext.restoreGraphicsState()

    guard let data = bitmap.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "DesktopPet", code: 3, userInfo: [NSLocalizedDescriptionKey: "无法生成 PNG"])
    }
    try data.write(to: URL(fileURLWithPath: path))
}

let application = NSApplication.shared
application.setActivationPolicy(.accessory)

let arguments = CommandLine.arguments
if let previewIndex = arguments.firstIndex(of: "--render-preview"), previewIndex + 1 < arguments.count {
    do {
        let skin: PetSkin
        if let skinIndex = arguments.firstIndex(of: "--skin"), skinIndex + 1 < arguments.count {
            skin = PetSkin(rawValue: arguments[skinIndex + 1]) ?? .elephant
        } else {
            skin = .elephant
        }
        try renderPreview(to: arguments[previewIndex + 1], skin: skin)
        print("预览已生成：\(arguments[previewIndex + 1])")
        exit(0)
    } catch {
        fputs("生成预览失败：\(error.localizedDescription)\n", stderr)
        exit(1)
    }
}

private let delegate = AppDelegate()
application.delegate = delegate
application.run()
