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

private let spritePixelScale: CGFloat = 2.0

private enum PetSkin: String {
    case liXiaoyao
    case zhaoLinger
    case linYueru
    case anu
    case liuJinyuan
    case wuHou
    case gaiLuojiao
    case tianGuiHuang
    case zhenYuMingWang
    case baiYueJiaoZhu
    case jiuJianXian
    case shuiMoShou
    case jianSheng
    case liDaNiang
    case linTianNan
    case shiZhangLao
    case shengGu
    case baiMiaoZuZhang
    case wuWang
    case caiYi
    case hanYiXian
    case hanMengCi
    case tangYu
    case aTao
    case liuFuRen
    case sheYaoNan
    case jiSanNiang
    case liuMeiNiang
    case shuZhongXian
    case chenSiGui
    case qiLinLaoRen

    var displayName: String {
        switch self {
        case .liXiaoyao:
            return "李逍遥"
        case .zhaoLinger:
            return "赵灵儿"
        case .linYueru:
            return "林月如"
        case .anu:
            return "阿奴"
        case .liuJinyuan:
            return "刘晋元"
        case .wuHou:
            return "巫后"
        case .gaiLuojiao:
            return "盖罗娇"
        case .tianGuiHuang:
            return "天鬼皇"
        case .zhenYuMingWang:
            return "镇狱明王"
        case .baiYueJiaoZhu:
            return "拜月教主"
        case .jiuJianXian:
            return "酒剑仙"
        case .shuiMoShou:
            return "水魔兽"
        case .jianSheng:
            return "剑圣"
        case .liDaNiang:
            return "李大娘"
        case .linTianNan:
            return "林天南"
        case .shiZhangLao:
            return "石长老"
        case .shengGu:
            return "圣姑"
        case .baiMiaoZuZhang:
            return "白苗族长"
        case .wuWang:
            return "巫王"
        case .caiYi:
            return "彩依"
        case .hanYiXian:
            return "韩医仙"
        case .hanMengCi:
            return "韩梦慈"
        case .tangYu:
            return "唐钰"
        case .aTao:
            return "阿桃"
        case .liuFuRen:
            return "刘夫人"
        case .sheYaoNan:
            return "蛇妖男"
        case .jiSanNiang:
            return "姬三娘"
        case .liuMeiNiang:
            return "柳媚娘"
        case .shuZhongXian:
            return "书中仙"
        case .chenSiGui:
            return "沉思鬼"
        case .qiLinLaoRen:
            return "麒麟老人"
        }
    }

    var imageResourceName: String {
        switch self {
        case .liXiaoyao:
            return "li-xiaoyao"
        case .zhaoLinger:
            return "zhao-linger"
        case .linYueru:
            return "lin-yueru"
        case .anu:
            return "anu"
        case .liuJinyuan:
            return "liu-jinyuan"
        case .wuHou:
            return "wu-hou"
        case .gaiLuojiao:
            return "gai-luojiao"
        case .tianGuiHuang:
            return "tian-gui-huang"
        case .zhenYuMingWang:
            return "zhen-yu-ming-wang"
        case .baiYueJiaoZhu:
            return "bai-yue-jiao-zhu"
        case .jiuJianXian:
            return "jiu-jian-xian"
        case .shuiMoShou:
            return "shui-mo-shou"
        case .jianSheng:
            return "jian-sheng"
        case .liDaNiang:
            return "li-da-niang"
        case .linTianNan:
            return "lin-tian-nan"
        case .shiZhangLao:
            return "shi-zhang-lao"
        case .shengGu:
            return "sheng-gu"
        case .baiMiaoZuZhang:
            return "bai-miao-zu-zhang"
        case .wuWang:
            return "wu-wang"
        case .caiYi:
            return "cai-yi"
        case .hanYiXian:
            return "han-yi-xian"
        case .hanMengCi:
            return "han-meng-ci"
        case .tangYu:
            return "tang-yu"
        case .aTao:
            return "a-tao"
        case .liuFuRen:
            return "liu-fu-ren"
        case .sheYaoNan:
            return "she-yao-nan"
        case .jiSanNiang:
            return "ji-san-niang"
        case .liuMeiNiang:
            return "liu-mei-niang"
        case .shuZhongXian:
            return "shu-zhong-xian"
        case .chenSiGui:
            return "chen-si-gui"
        case .qiLinLaoRen:
            return "qi-lin-lao-ren"
        }
    }

    var displayScale: CGFloat {
        switch self {
        case .qiLinLaoRen:
            return 1.65
        case .shuiMoShou:
            return 1.4
        default:
            return 1.0
        }
    }

    static let all: [PetSkin] = [
        .liXiaoyao, .zhaoLinger, .linYueru,
        .anu, .liuJinyuan, .wuHou, .gaiLuojiao,
        .tianGuiHuang, .zhenYuMingWang, .baiYueJiaoZhu,
        .jiuJianXian, .shuiMoShou, .jianSheng,
        .liDaNiang, .linTianNan, .shiZhangLao, .shengGu,
        .baiMiaoZuZhang, .wuWang, .caiYi, .hanYiXian,
        .hanMengCi, .tangYu, .aTao, .liuFuRen,
        .sheYaoNan, .jiSanNiang, .liuMeiNiang,
        .shuZhongXian, .chenSiGui, .qiLinLaoRen
    ]

    private static let storageKey = "desktopPet.skin"

    static var saved: PetSkin {
        guard
            let rawValue = UserDefaults.standard.string(forKey: storageKey),
            let skin = PetSkin(rawValue: rawValue)
        else {
            return .liXiaoyao
        }
        return skin
    }

    func save() {
        UserDefaults.standard.set(rawValue, forKey: Self.storageKey)
    }
}

private enum AutoSkinMode: String {
    case sequential
    case random

    private static let storageKey = "desktopPet.autoSkinMode"

    static var saved: AutoSkinMode? {
        guard let rawValue = UserDefaults.standard.string(forKey: storageKey) else {
            return nil
        }
        return AutoSkinMode(rawValue: rawValue)
    }

    func save() {
        UserDefaults.standard.set(rawValue, forKey: Self.storageKey)
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: storageKey)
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

    private let startedAt = ProcessInfo.processInfo.systemUptime
    private var skinImages: [PetSkin: NSImage] = [:]
    private var uiImages: [String: NSImage] = [:]
    private var animationTimer: Timer?
    private var trackingArea: NSTrackingArea?
    private var isHovering = false
    private var speechText: String?
    private var speechUntil: TimeInterval = 0
    private var greetingUntil: TimeInterval = 0
    private var bounceStartedAt: TimeInterval = -1
    private var nextBlinkAt = ProcessInfo.processInfo.systemUptime + 3.2
    private var blinkStartedAt: TimeInterval = -10

    private var dragStartScreenPoint: NSPoint?
    private var dragStartWindowOrigin: NSPoint?
    private var didDrag = false

    var previewElapsed: TimeInterval?
    var previewBlink: CGFloat?
    var persistSkinSelection = true

    var isGreetingActive: Bool {
        currentTime() < greetingUntil
    }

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
        greetingUntil = 0
        showSpeech(text, seconds: seconds)
    }

    func sayGreeting(_ text: String, seconds: TimeInterval = 4.0) {
        showSpeech(text, seconds: seconds)
        greetingUntil = speechUntil
    }

    private func showSpeech(_ text: String, seconds: TimeInterval) {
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
        let spriteBounds = spriteRect(yOffset: bob + bounceOffset)
        let spriteDisplayRect = displayRect(in: spriteBounds)

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current?.shouldAntialias = false
        drawShadow(centerX: bounds.midX)
        drawActiveAura(rect: spriteBounds.union(spriteDisplayRect), elapsed: elapsed)
        drawSprite(in: spriteDisplayRect, blink: blink)
        NSGraphicsContext.restoreGraphicsState()

        if let text = visibleSpeech(at: time) {
            drawSpeechBubble(text, above: spriteDisplayRect.maxY)
        }
    }

    private func quantize(_ value: CGFloat) -> CGFloat {
        floor(value / spritePixelScale) * spritePixelScale
    }

    private func spriteRect(yOffset: CGFloat) -> NSRect {
        NSRect(x: 40, y: 16 + yOffset, width: bounds.width - 80, height: 104)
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
        let halfWidth: CGFloat = 19
        let shadow = rgb(0x263244, alpha: 0.14)
        fillScreenRect(NSRect(x: centerX - halfWidth, y: 20, width: halfWidth * 2, height: 3), color: shadow)
        fillScreenRect(NSRect(x: centerX - halfWidth * 0.75, y: 17, width: halfWidth * 1.5, height: 3), color: rgb(0x263244, alpha: 0.09))
    }

    private func drawActiveAura(rect: NSRect, elapsed: TimeInterval) {
        guard isKeepingAwake else { return }
        let pulse = CGFloat((sin(elapsed * 2.8) + 1.0) / 2.0)
        let color = rgb(0x50E0D0, alpha: 0.34 + pulse * 0.22)
        let unit = spritePixelScale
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
        let image = bundledImage(for: skin)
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

    private func bundledImage(for skin: PetSkin) -> NSImage {
        if let cached = skinImages[skin] {
            return cached
        }
        guard
            let url = Bundle.main.url(
                forResource: skin.imageResourceName,
                withExtension: "png",
                subdirectory: "Skins"
            ),
            let image = NSImage(contentsOf: url)
        else {
            fatalError("DesktopPet: missing bundled skin image for \(skin.rawValue)")
        }
        skinImages[skin] = image
        return image
    }

    private func displayRect(in bounds: NSRect) -> NSRect {
        let image = bundledImage(for: skin)
        let fitted = aspectFitRect(imageSize: image.size, in: bounds)
        let scale = skin.displayScale
        let size = NSSize(width: fitted.width * scale, height: fitted.height * scale)
        return NSRect(
            x: fitted.midX - size.width / 2.0,
            y: fitted.minY,
            width: size.width,
            height: size.height
        )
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
    private var sequentialSkinItem: NSMenuItem!
    private var randomSkinItem: NSMenuItem!
    private var skinMenuItems: [PetSkin: NSMenuItem] = [:]
    private var autoSkinMode: AutoSkinMode? = AutoSkinMode.saved
    private var autoSkinTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupWindow()
        setupMenu()
        wireActions()
        petView.startAnimating()
        if let autoSkinMode {
            startAutoSkinSwitching(autoSkinMode)
        }
        petView.sayGreeting("我是\(petView.skin.displayName)，点我一下看看能做什么。", seconds: 7)
        window.orderFrontRegardless()
    }

    func applicationWillTerminate(_ notification: Notification) {
        autoSkinTimer?.invalidate()
        autoSkinTimer = nil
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

        sequentialSkinItem = NSMenuItem(title: "顺序", action: #selector(selectSequentialMode), keyEquivalent: "")
        sequentialSkinItem.target = self
        sequentialSkinItem.image = NSImage(systemSymbolName: "arrow.right.circle", accessibilityDescription: nil)
        sequentialSkinItem.isEnabled = true
        skinMenu.addItem(sequentialSkinItem)

        randomSkinItem = NSMenuItem(title: "随机", action: #selector(selectRandomMode), keyEquivalent: "")
        randomSkinItem.target = self
        randomSkinItem.image = NSImage(systemSymbolName: "shuffle", accessibilityDescription: nil)
        randomSkinItem.isEnabled = true
        skinMenu.addItem(randomSkinItem)
        skinMenu.addItem(.separator())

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
            item.state = autoSkinMode == nil && skin == petView.skin ? .on : .off
        }
        sequentialSkinItem.state = autoSkinMode == .sequential ? .on : .off
        randomSkinItem.state = autoSkinMode == .random ? .on : .off
    }

    private func startAutoSkinSwitching(_ mode: AutoSkinMode) {
        autoSkinMode = mode
        mode.save()

        autoSkinTimer?.invalidate()
        let timer = Timer(timeInterval: 5.0, repeats: true) { [weak self] _ in
            self?.advanceSkin()
        }
        autoSkinTimer = timer
        RunLoop.main.add(timer, forMode: .common)
        updateSkinItems()
    }

    private func stopAutoSkinSwitching() {
        autoSkinTimer?.invalidate()
        autoSkinTimer = nil
        autoSkinMode = nil
        AutoSkinMode.clear()
    }

    private func advanceSkin() {
        guard let autoSkinMode else { return }

        let nextSkin: PetSkin
        switch autoSkinMode {
        case .sequential:
            guard let currentIndex = PetSkin.all.firstIndex(of: petView.skin) else {
                fatalError("DesktopPet: current skin is not in PetSkin.all")
            }
            nextSkin = PetSkin.all[(currentIndex + 1) % PetSkin.all.count]
        case .random:
            let candidates = PetSkin.all.filter { $0 != petView.skin }
            guard let randomSkin = candidates.randomElement() else { return }
            nextSkin = randomSkin
        }

        let shouldRegreet = petView.isGreetingActive
        petView.skin = nextSkin
        updateSkinItems()
        if shouldRegreet {
            greet()
        }
    }

    @objc private func selectSequentialMode() {
        startAutoSkinSwitching(.sequential)
        petView.bounce()
        petView.say("顺序切换已开启，每 5 秒换一次。", seconds: 4)
    }

    @objc private func selectRandomMode() {
        startAutoSkinSwitching(.random)
        petView.bounce()
        petView.say("随机切换已开启，每 5 秒换一次。", seconds: 4)
    }

    @objc private func selectSkin(_ sender: NSMenuItem) {
        guard
            let rawValue = sender.representedObject as? String,
            let skin = PetSkin(rawValue: rawValue)
        else { return }

        let wasAutoSwitching = autoSkinMode != nil
        let shouldRegreet = petView.isGreetingActive
        stopAutoSkinSwitching()

        if skin == petView.skin {
            updateSkinItems()
            petView.bounce()
            if wasAutoSwitching {
                petView.say("已停止自动切换，保持\(skin.displayName)。", seconds: 3)
            }
            return
        }

        petView.skin = skin
        updateSkinItems()
        if shouldRegreet {
            greet()
        } else {
            petView.bounce()
            petView.say("切换成\(skin.displayName)啦。", seconds: 3)
        }
    }

    @objc private func greet() {
        let name = petView.skin.displayName
        let messages = [
            "我是\(name)，今天也辛苦啦。",
            "我是\(name)，记得喝口水再继续。",
            "我是\(name)，需要帮忙时点开菜单就好。",
            "\(name)在这里，随时待命。"
        ]
        petView.sayGreeting(messages.randomElement() ?? "我是\(name)。", seconds: 4)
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
            skin = PetSkin(rawValue: arguments[skinIndex + 1]) ?? .liXiaoyao
        } else {
            skin = .liXiaoyao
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
