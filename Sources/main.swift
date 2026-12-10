import AVFoundation
import AppKit
import Foundation
import LocalAuthentication

private let petSize = NSSize(width: 190, height: 200)
private let caffeinatePath = "/usr/bin/caffeinate"

private enum PetSizeMode: String {
    case normal
    case mini

    private static let storageKey = "desktopPet.sizeMode"

    var windowSize: NSSize {
        switch self {
        case .normal:
            return petSize
        case .mini:
            return NSSize(width: 114, height: 120)
        }
    }

    var contentScale: CGFloat {
        windowSize.width / petSize.width
    }

    static var saved: PetSizeMode {
        guard
            let rawValue = UserDefaults.standard.string(forKey: storageKey),
            let mode = PetSizeMode(rawValue: rawValue)
        else {
            return .normal
        }
        return mode
    }

    func save() {
        UserDefaults.standard.set(rawValue, forKey: Self.storageKey)
    }
}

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

private enum GuardPhotoError: LocalizedError {
    case permissionDenied
    case cameraUnavailable
    case cannotConfigure
    case photoDataUnavailable

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "摄像头权限未开启"
        case .cameraUnavailable:
            return "没有找到可用摄像头"
        case .cannotConfigure:
            return "无法启动摄像头"
        case .photoDataUnavailable:
            return "摄像头没有返回照片数据"
        }
    }
}

private final class GuardPhotoCapture: NSObject, AVCapturePhotoCaptureDelegate {
    private let session = AVCaptureSession()
    private let output = AVCapturePhotoOutput()
    private let sessionQueue = DispatchQueue(label: "local.anydocs.desktop-pet.guard-camera")
    private var destinationURL: URL?
    private var completion: ((Result<URL, Error>) -> Void)?
    private var hasFinished = false

    func capture(to directory: URL, completion: @escaping (Result<URL, Error>) -> Void) {
        self.completion = completion

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            beginCapture(to: directory)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                guard let self else { return }
                if granted {
                    self.beginCapture(to: directory)
                } else {
                    self.finish(.failure(GuardPhotoError.permissionDenied))
                }
            }
        case .denied, .restricted:
            finish(.failure(GuardPhotoError.permissionDenied))
        @unknown default:
            finish(.failure(GuardPhotoError.permissionDenied))
        }
    }

    private func beginCapture(to directory: URL) {
        sessionQueue.async { [weak self] in
            guard let self else { return }

            do {
                try FileManager.default.createDirectory(
                    at: directory,
                    withIntermediateDirectories: true
                )

                let filename = "guard-\(Self.timestamp())-\(UUID().uuidString.prefix(6)).jpg"
                self.destinationURL = directory.appendingPathComponent(filename)

                guard let device = AVCaptureDevice.default(
                    .builtInWideAngleCamera,
                    for: .video,
                    position: .front
                ) ?? AVCaptureDevice.default(for: .video) else {
                    throw GuardPhotoError.cameraUnavailable
                }

                let input = try AVCaptureDeviceInput(device: device)
                self.session.beginConfiguration()
                defer { self.session.commitConfiguration() }
                self.session.sessionPreset = .photo

                guard self.session.canAddInput(input), self.session.canAddOutput(self.output) else {
                    throw GuardPhotoError.cannotConfigure
                }

                self.session.addInput(input)
                self.session.addOutput(self.output)

                try device.lockForConfiguration()
                if device.isExposureModeSupported(.continuousAutoExposure) {
                    device.exposureMode = .continuousAutoExposure
                    if device.isExposurePointOfInterestSupported {
                        device.exposurePointOfInterest = CGPoint(x: 0.5, y: 0.5)
                    }
                }
                if device.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
                    device.whiteBalanceMode = .continuousAutoWhiteBalance
                }
                device.unlockForConfiguration()
            } catch {
                self.finish(.failure(error))
                return
            }

            let settings: AVCapturePhotoSettings
            if self.output.availablePhotoCodecTypes.contains(.jpeg) {
                settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg])
            } else {
                settings = AVCapturePhotoSettings()
            }
            settings.photoQualityPrioritization = self.output.maxPhotoQualityPrioritization

            self.session.startRunning()
            // 相机启动后的前几帧尚未完成自动曝光，直接拍照会得到接近全黑的照片。
            Thread.sleep(forTimeInterval: 1.0)
            self.output.capturePhoto(with: settings, delegate: self)
        }
    }

    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        if let error {
            finish(.failure(error))
            return
        }

        sessionQueue.async { [weak self] in
            guard let self else { return }
            guard let destinationURL = self.destinationURL else {
                self.finish(.failure(GuardPhotoError.photoDataUnavailable))
                return
            }
            let data: Data
            if let rawData = photo.fileDataRepresentation() {
                data = rawData
            } else if let cgImage = photo.cgImageRepresentation(),
                      let encoded = NSBitmapImageRep(cgImage: cgImage).representation(
                          using: .jpeg,
                          properties: [.compressionFactor: 0.9]
                      ) {
                data = encoded
            } else {
                self.finish(.failure(GuardPhotoError.photoDataUnavailable))
                return
            }

            do {
                try data.write(to: destinationURL, options: .atomic)
                self.finish(.success(destinationURL))
            } catch {
                self.finish(.failure(error))
            }
        }
    }

    private func finish(_ result: Result<URL, Error>) {
        sessionQueue.async { [weak self] in
            guard let self, !self.hasFinished else { return }
            self.hasFinished = true

            if self.session.isRunning {
                self.session.stopRunning()
            }

            DispatchQueue.main.async {
                self.completion?(result)
                self.completion = nil
            }
        }
    }

    private static func timestamp() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: Date())
    }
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
    var contentScale: CGFloat = 1.0 {
        didSet { needsDisplay = true }
    }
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
        let canvas = NSRect(
            origin: .zero,
            size: NSSize(
                width: bounds.width / contentScale,
                height: bounds.height / contentScale
            )
        )
        let spriteBounds = spriteRect(in: canvas, yOffset: bob + bounceOffset)
        let spriteDisplayRect = displayRect(in: spriteBounds)

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current?.shouldAntialias = false
        NSGraphicsContext.current?.cgContext.scaleBy(x: contentScale, y: contentScale)
        drawShadow(centerX: canvas.midX)
        drawActiveAura(rect: spriteBounds.union(spriteDisplayRect), elapsed: elapsed)
        drawSprite(in: spriteDisplayRect, blink: blink)
        if let text = visibleSpeech(at: time) {
            drawSpeechBubble(text, above: spriteDisplayRect.maxY, in: canvas)
        }
        NSGraphicsContext.restoreGraphicsState()
    }

    private func quantize(_ value: CGFloat) -> CGFloat {
        floor(value / spritePixelScale) * spritePixelScale
    }

    private func spriteRect(in canvas: NSRect, yOffset: CGFloat) -> NSRect {
        NSRect(x: 40, y: 16 + yOffset, width: canvas.width - 80, height: 104)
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

    private func drawSpeechBubble(_ text: String, above spriteTop: CGFloat, in canvas: NSRect) {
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
        let bubbleBottom = min(canvas.height - bubbleHeight - 4, spriteTop + 4)
        let bubbleRect = NSRect(
            x: floor((canvas.width - bubbleWidth) / 2.0),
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
        let actualFontSize: CGFloat = contentScale < 1.0 ? 8.5 : 9.5
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: actualFontSize / contentScale, weight: .medium),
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

        let newOrigin = NSPoint(
            x: dragStartWindowOrigin.x + deltaX,
            y: dragStartWindowOrigin.y + deltaY
        )

        // 拖拽期间不能按起始屏幕夹取，否则窗口无法越过屏幕边界。
        window.setFrameOrigin(newOrigin)
    }

    override func mouseUp(with event: NSEvent) {
        if didDrag {
            clampWindowToScreen(containing: NSEvent.mouseLocation)
        } else {
            onPetClicked?(convert(event.locationInWindow, from: nil))
        }
        dragStartScreenPoint = nil
        dragStartWindowOrigin = nil
    }

    private func clampWindowToScreen(containing point: NSPoint) {
        guard let window else { return }
        let targetScreen = NSScreen.screens.first { $0.frame.contains(point) }
            ?? window.screen
            ?? NSScreen.main
        guard let targetScreen else { return }

        let visible = targetScreen.visibleFrame
        var origin = window.frame.origin
        origin.x = min(max(origin.x, visible.minX), visible.maxX - window.frame.width)
        origin.y = min(max(origin.y, visible.minY), visible.maxY - window.frame.height)
        window.setFrameOrigin(origin)
    }

    override func rightMouseDown(with event: NSEvent) {
        onPetClicked?(convert(event.locationInWindow, from: nil))
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .pointingHand)
    }
}

private final class GuardOverlayWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

private final class GuardOverlayView: NSView {
    var onUnlock: (() -> Void)?
    var onEmergencyExit: (() -> Void)?

    private let startedAtLabel = NSTextField(labelWithString: "")
    private let statusLabel = NSTextField(labelWithString: "")
    private let unlockButton = NSButton(title: "使用 Touch ID 或系统密码解锁", target: nil, action: nil)
    private let emergencyButton = NSButton(title: "紧急退出并锁屏", target: nil, action: nil)

    init(frame frameRect: NSRect, skin: PetSkin) {
        super.init(frame: frameRect)
        wantsLayer = true
        setup(skin: skin)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var acceptsFirstResponder: Bool {
        true
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor(calibratedRed: 0.035, green: 0.045, blue: 0.055, alpha: 0.95).setFill()
        NSBezierPath(rect: bounds).fill()
    }

    func updateStatus(_ text: String) {
        statusLabel.stringValue = text
    }

    func updateGuardStartedAt(_ date: Date) {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        startedAtLabel.stringValue = "进入守卫模式：\(formatter.string(from: date))"
    }

    func setAuthenticating(_ authenticating: Bool) {
        unlockButton.isEnabled = !authenticating
        unlockButton.title = authenticating ? "正在验证..." : "使用 Touch ID 或系统密码解锁"
    }

    private func setup(skin: PetSkin) {
        let imageView = NSImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.wantsLayer = true
        imageView.layer?.magnificationFilter = .nearest
        if let url = Bundle.main.url(
            forResource: skin.imageResourceName,
            withExtension: "png",
            subdirectory: "Skins"
        ) {
            imageView.image = NSImage(contentsOf: url)
        }
        NSLayoutConstraint.activate([
            imageView.widthAnchor.constraint(equalToConstant: 170),
            imageView.heightAnchor.constraint(equalToConstant: 180)
        ])

        let titleLabel = NSTextField(labelWithString: "守卫模式已开启")
        titleLabel.font = NSFont.systemFont(ofSize: 34, weight: .bold)
        titleLabel.textColor = .white

        let subtitleLabel = NSTextField(labelWithString: "屏幕不会进入系统锁屏，验证身份后即可继续使用")
        subtitleLabel.font = NSFont.systemFont(ofSize: 15, weight: .medium)
        subtitleLabel.textColor = NSColor.white.withAlphaComponent(0.68)

        startedAtLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 22, weight: .semibold)
        startedAtLabel.textColor = .white
        startedAtLabel.alignment = .center

        statusLabel.font = NSFont.systemFont(ofSize: 20, weight: .regular)
        statusLabel.textColor = NSColor(calibratedRed: 0.98, green: 0.82, blue: 0.48, alpha: 1.0)
        statusLabel.alignment = .center
        statusLabel.lineBreakMode = .byWordWrapping
        statusLabel.maximumNumberOfLines = 0
        statusLabel.preferredMaxLayoutWidth = 760
        NSLayoutConstraint.activate([
            statusLabel.widthAnchor.constraint(equalToConstant: 760)
        ])

        unlockButton.target = self
        unlockButton.action = #selector(handleUnlock)
        unlockButton.bezelStyle = .rounded
        unlockButton.controlSize = .large
        unlockButton.font = NSFont.systemFont(ofSize: 16, weight: .semibold)
        unlockButton.keyEquivalent = "\r"

        emergencyButton.target = self
        emergencyButton.action = #selector(handleEmergencyExit)
        emergencyButton.bezelStyle = .rounded
        emergencyButton.controlSize = .regular
        emergencyButton.font = NSFont.systemFont(ofSize: 13, weight: .medium)

        let escapeLabel = NSTextField(
            labelWithString: "安全出口：Control + Option + Command + Esc，退出守卫并转到系统锁屏"
        )
        escapeLabel.font = NSFont.systemFont(ofSize: 12, weight: .regular)
        escapeLabel.textColor = NSColor.white.withAlphaComponent(0.52)

        let stack = NSStackView(views: [
            imageView,
            titleLabel,
            startedAtLabel,
            subtitleLabel,
            statusLabel,
            unlockButton,
            emergencyButton,
            escapeLabel
        ])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 40),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -40)
        ])
    }

    @objc private func handleUnlock() {
        onUnlock?()
    }

    @objc private func handleEmergencyExit() {
        onEmergencyExit?()
    }
}

private final class AppDelegate: NSObject, NSApplicationDelegate {
    private let petView = PetView(frame: NSRect(origin: .zero, size: petSize))
    private var window: PetWindow!
    private let keepAwake = KeepAwakeController()
    private var menu: NSMenu!
    private var keepAwakeItem: NSMenuItem!
    private var miniModeItem: NSMenuItem!
    private var guardItem: NSMenuItem!
    private var sequentialSkinItem: NSMenuItem!
    private var randomSkinItem: NSMenuItem!
    private var skinMenuItems: [PetSkin: NSMenuItem] = [:]
    private var autoSkinMode: AutoSkinMode? = AutoSkinMode.saved
    private var autoSkinTimer: Timer?
    private var sizeMode: PetSizeMode = PetSizeMode.saved
    private var guardWindows: [GuardOverlayWindow] = []
    private var guardViews: [GuardOverlayView] = []
    private var guardEventMonitor: Any?
    private var guardStartedAt = Date.distantPast
    private var hasCapturedGuardPhoto = false
    private var isAuthenticatingGuard = false
    private var guardPhotoCapture: GuardPhotoCapture?

    private var isGuardActive: Bool {
        !guardWindows.isEmpty
    }

    private var guardPhotoDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Desktop")
            .appendingPathComponent("仙剑桌面宠物")
            .appendingPathComponent("守卫照片")
    }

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
        removeGuardEventMonitor()
        keepAwake.stop()
    }

    private func setupWindow() {
        petView.contentScale = sizeMode.contentScale
        window = PetWindow(
            contentRect: NSRect(origin: .zero, size: sizeMode.windowSize),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        petView.autoresizingMask = [.width, .height]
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

        miniModeItem = NSMenuItem(title: "迷你模式", action: #selector(toggleMiniMode), keyEquivalent: "")
        miniModeItem.target = self
        miniModeItem.image = NSImage(systemSymbolName: "rectangle.compress.vertical", accessibilityDescription: nil)
        menu.addItem(miniModeItem)

        guardItem = NSMenuItem(title: "守卫模式", action: #selector(startGuardMode), keyEquivalent: "")
        guardItem.target = self
        guardItem.image = NSImage(systemSymbolName: "camera.viewfinder", accessibilityDescription: nil)
        menu.addItem(guardItem)

        let guardPhotoFolderItem = NSMenuItem(
            title: "打开守卫照片目录",
            action: #selector(openGuardPhotoDirectory),
            keyEquivalent: ""
        )
        guardPhotoFolderItem.target = self
        guardPhotoFolderItem.image = NSImage(systemSymbolName: "folder.fill", accessibilityDescription: nil)
        menu.addItem(guardPhotoFolderItem)

        let cameraTestItem = NSMenuItem(title: "测试摄像头", action: #selector(testGuardCamera), keyEquivalent: "")
        cameraTestItem.target = self
        cameraTestItem.image = NSImage(systemSymbolName: "camera.fill", accessibilityDescription: nil)
        menu.addItem(cameraTestItem)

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
        updateSizeModeItem()
        updateSkinItems()
        menu.popUp(positioning: nil, at: point, in: petView)
    }

    private func updateSizeModeItem() {
        miniModeItem.state = sizeMode == .mini ? .on : .off
    }

    @objc private func toggleMiniMode() {
        let nextMode: PetSizeMode = sizeMode == .mini ? .normal : .mini
        sizeMode = nextMode
        nextMode.save()
        applySizeMode(nextMode)
        updateSizeModeItem()
        petView.bounce()
        petView.say(
            nextMode == .mini ? "已进入迷你模式。" : "已恢复普通大小。",
            seconds: 3
        )
    }

    private func applySizeMode(_ mode: PetSizeMode) {
        let oldFrame = window.frame
        let newSize = mode.windowSize
        let screen = window.screen ?? NSScreen.main
        var origin = NSPoint(x: oldFrame.maxX - newSize.width, y: oldFrame.minY)

        if let screen {
            let visible = screen.visibleFrame
            origin.x = min(max(origin.x, visible.minX), visible.maxX - newSize.width)
            origin.y = min(max(origin.y, visible.minY), visible.maxY - newSize.height)
        }

        petView.contentScale = mode.contentScale
        window.setFrame(
            NSRect(origin: origin, size: newSize),
            display: true,
            animate: false
        )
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

    @objc private func startGuardMode() {
        guard !isGuardActive else { return }

        if !keepAwake.isActive {
            do {
                try keepAwake.start()
            } catch {
                showGuardAlert(
                    title: "无法开启守卫模式",
                    message: "保持清醒启动失败：\(error.localizedDescription)"
                )
                return
            }
        }

        requestCameraAccess { [weak self] granted in
            guard let self else { return }
            if !granted {
                self.showCameraPermissionAlert()
            }
            self.enterGuardMode()
        }
    }

    private func requestCameraAccess(completion: @escaping (Bool) -> Void) {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            completion(true)
        case .notDetermined:
            NSApp.activate(ignoringOtherApps: true)
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    completion(granted)
                }
            }
        case .denied, .restricted:
            completion(false)
        @unknown default:
            completion(false)
        }
    }

    private func enterGuardMode() {
        hasCapturedGuardPhoto = false
        guardPhotoCapture = nil
        isAuthenticatingGuard = false
        guardStartedAt = Date()

        let cameraStatus = AVCaptureDevice.authorizationStatus(for: .video)
        let initialStatus: String
        switch cameraStatus {
        case .authorized:
            initialStatus = "摄像头已就绪。检测到鼠标或键盘操作时，会自动拍照。"
        case .notDetermined:
            initialStatus = "请允许摄像头权限。检测到鼠标或键盘操作时，会自动拍照。"
        case .denied, .restricted:
            initialStatus = "摄像头权限未开启。检测到操作时无法拍照，但仍可安全解锁。"
        @unknown default:
            initialStatus = "无法确认摄像头权限。检测到操作时仍可安全解锁。"
        }

        NSApp.activate(ignoringOtherApps: true)

        for screen in NSScreen.screens {
            let overlay = GuardOverlayView(frame: screen.frame, skin: petView.skin)
            overlay.updateGuardStartedAt(guardStartedAt)
            overlay.updateStatus(initialStatus)
            overlay.onUnlock = { [weak self] in
                self?.unlockGuard()
            }
            overlay.onEmergencyExit = { [weak self] in
                self?.emergencyExitGuard()
            }

            let guardWindow = GuardOverlayWindow(
                contentRect: screen.frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            guardWindow.contentView = overlay
            guardWindow.isOpaque = true
            guardWindow.backgroundColor = .black
            guardWindow.hasShadow = false
            guardWindow.level = .screenSaver
            guardWindow.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            guardWindow.ignoresMouseEvents = false
            guardWindow.acceptsMouseMovedEvents = true
            guardWindow.isReleasedWhenClosed = false
            guardWindow.hidesOnDeactivate = false
            guardWindow.animationBehavior = .none
            guardWindow.orderFrontRegardless()

            guardWindows.append(guardWindow)
            guardViews.append(overlay)
        }

        guardWindows.first?.makeKeyAndOrderFront(nil)
        if let firstView = guardViews.first {
            guardWindows.first?.makeFirstResponder(firstView)
        }
        installGuardEventMonitor()
    }

    private func installGuardEventMonitor() {
        removeGuardEventMonitor()
        guardEventMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.mouseMoved, .leftMouseDown, .rightMouseDown, .otherMouseDown, .keyDown, .flagsChanged, .scrollWheel, .swipe]
        ) { [weak self] event in
            guard let self, self.isGuardActive else { return event }

            if self.isGuardEmergencyShortcut(event) {
                self.emergencyExitGuard()
                return nil
            }

            if self.isAuthenticatingGuard {
                return event
            }

            if event.type == .keyDown,
               event.modifierFlags.contains(.command),
               event.charactersIgnoringModifiers?.lowercased() == "q" {
                self.emergencyExitGuard()
                return nil
            }

            self.handleGuardInteraction()
            return event
        }
    }

    private func removeGuardEventMonitor() {
        if let guardEventMonitor {
            NSEvent.removeMonitor(guardEventMonitor)
            self.guardEventMonitor = nil
        }
    }

    private func isGuardEmergencyShortcut(_ event: NSEvent) -> Bool {
        guard event.type == .keyDown, event.keyCode == 53 else { return false }
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        return flags.contains(.control) && flags.contains(.option) && flags.contains(.command)
    }

    private func handleGuardInteraction() {
        guard !isAuthenticatingGuard, !hasCapturedGuardPhoto else { return }
        guard Date().timeIntervalSince(guardStartedAt) >= 1.0 else { return }

        hasCapturedGuardPhoto = true
        updateGuardStatus("检测到有人操作，正在自动拍照...")
        captureGuardPhoto()
    }

    private func captureGuardPhoto() {
        let capture = GuardPhotoCapture()
        guardPhotoCapture = capture
        capture.capture(to: guardPhotoDirectory) { [weak self] result in
            guard let self else { return }
            self.guardPhotoCapture = nil
            guard self.isGuardActive else { return }

            switch result {
            case .success(let url):
                self.updateGuardStatus(
                    "动我电脑，已为您自动拍照。\n照片已保存到：\(url.path)"
                )
            case .failure(let error):
                self.updateGuardStatus(
                    "检测到操作，但拍照失败：\(error.localizedDescription)\n请使用下方按钮安全解锁。"
                )
            }
        }
    }

    private func unlockGuard() {
        guard isGuardActive, !isAuthenticatingGuard else { return }

        isAuthenticatingGuard = true
        setGuardAuthenticating(true)

        let context = LAContext()
        context.localizedCancelTitle = "取消"
        var authError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &authError) else {
            isAuthenticatingGuard = false
            setGuardAuthenticating(false)
            updateGuardStatus(
                "当前无法使用 Touch ID 或系统密码验证：\(authError?.localizedDescription ?? "未知错误")\n请使用下方紧急退出。"
            )
            return
        }

        context.evaluatePolicy(
            .deviceOwnerAuthentication,
            localizedReason: "解锁仙剑桌面宠物守卫模式"
        ) { [weak self] success, error in
            DispatchQueue.main.async {
                guard let self else { return }
                self.isAuthenticatingGuard = false
                self.setGuardAuthenticating(false)

                if success {
                    self.endGuardMode(showWelcome: true)
                } else {
                    self.updateGuardStatus(
                        "身份验证未通过：\(error?.localizedDescription ?? "请重试")\n可以重试，或使用下方紧急退出。"
                    )
                    self.guardWindows.first?.makeKeyAndOrderFront(nil)
                }
            }
        }
    }

    private func emergencyExitGuard() {
        guard isGuardActive else { return }
        endGuardMode(showWelcome: false)

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = ["-a", "ScreenSaverEngine"]
        do {
            try process.run()
        } catch {
            showGuardAlert(
                title: "守卫模式已退出",
                message: "系统锁屏启动失败：\(error.localizedDescription)。当前已回到桌面，不会把你锁在守卫界面里。"
            )
        }
    }

    private func endGuardMode(showWelcome: Bool) {
        guard isGuardActive else { return }

        removeGuardEventMonitor()
        for guardWindow in guardWindows {
            guardWindow.orderOut(nil)
        }
        guardWindows.removeAll()
        guardViews.removeAll()
        isAuthenticatingGuard = false
        window.orderFrontRegardless()

        if showWelcome {
            petView.bounce()
            petView.say("欢迎回来，我是\(petView.skin.displayName)。", seconds: 4)
        }
    }

    private func updateGuardStatus(_ text: String) {
        for guardView in guardViews {
            guardView.updateStatus(text)
        }
    }

    private func setGuardAuthenticating(_ authenticating: Bool) {
        for guardView in guardViews {
            guardView.setAuthenticating(authenticating)
        }
    }

    @objc private func testGuardCamera() {
        guard !isGuardActive else { return }

        requestCameraAccess { [weak self] granted in
            guard let self else { return }
            guard granted else {
                self.showCameraPermissionAlert()
                return
            }

            self.petView.say("正在测试摄像头...", seconds: 3)
            let capture = GuardPhotoCapture()
            self.guardPhotoCapture = capture
            capture.capture(to: self.guardPhotoDirectory) { [weak self] result in
                guard let self else { return }
                self.guardPhotoCapture = nil

                switch result {
                case .success(let url):
                    self.petView.say("拍照成功，照片已保存。", seconds: 6)
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                case .failure(let error):
                    self.showGuardAlert(
                        title: "拍照失败",
                        message: error.localizedDescription
                    )
                }
            }
        }
    }

    @objc private func openGuardPhotoDirectory() {
        do {
            try FileManager.default.createDirectory(
                at: guardPhotoDirectory,
                withIntermediateDirectories: true
            )
            NSWorkspace.shared.open(guardPhotoDirectory)
        } catch {
            showGuardAlert(
                title: "无法打开守卫照片目录",
                message: error.localizedDescription
            )
        }
    }

    private func showCameraPermissionAlert() {
        let alert = NSAlert()
        alert.messageText = "摄像头权限未开启"
        alert.informativeText = "守卫模式需要摄像头权限才能自动拍照。请在“系统设置 > 隐私与安全性 > 相机”中允许“仙剑桌面宠物”。"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "打开系统设置")
        alert.addButton(withTitle: "稍后处理")
        if alert.runModal() == .alertFirstButtonReturn,
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
            NSWorkspace.shared.open(url)
        }
    }

    private func showGuardAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: "知道了")
        alert.runModal()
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
