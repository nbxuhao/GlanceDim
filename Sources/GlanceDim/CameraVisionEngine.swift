import AVFoundation
import CoreMedia
import CoreVideo
import Foundation
import Vision

enum OrientationSensitivity: String, CaseIterable, Identifiable, Sendable {
    case loose
    case standard
    case strict

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .loose:
            return "宽松"
        case .standard:
            return "标准"
        case .strict:
            return "严格"
        }
    }

    var angleThreshold: Double {
        switch self {
        case .loose:
            return 0.65
        case .standard:
            return 0.48
        case .strict:
            return 0.32
        }
    }

    var description: String {
        switch self {
        case .loose:
            return "多屏或侧看更宽容"
        case .standard:
            return "日常单屏平衡体验"
        case .strict:
            return "轻微偏头即开始倒计时"
        }
    }
}

enum GestureSensitivity: String, CaseIterable, Identifiable, Sendable {
    case loose
    case standard
    case strict

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .loose:
            return "宽松"
        case .standard:
            return "标准"
        case .strict:
            return "严格"
        }
    }

    var description: String {
        switch self {
        case .loose:
            return "更容易触发识别"
        case .standard:
            return "识别与防误触平衡"
        case .strict:
            return "手势更标准才触发"
        }
    }

    var minConfidence: Float {
        switch self {
        case .loose:
            return 0.35
        case .standard:
            return 0.50
        case .strict:
            return 0.65
        }
    }

    var extendedRatio: Double {
        switch self {
        case .loose:
            return 1.18
        case .standard:
            return 1.26
        case .strict:
            return 1.34
        }
    }

    var curledRatio: Double {
        switch self {
        case .loose:
            return 0.98
        case .standard:
            return 0.90
        case .strict:
            return 0.82
        }
    }

    var thumbExtendedRatio: Double {
        switch self {
        case .loose:
            return 1.10
        case .standard:
            return 1.16
        case .strict:
            return 1.22
        }
    }

    var fistThumbRatio: Double {
        switch self {
        case .loose:
            return 0.78
        case .standard:
            return 0.66
        case .strict:
            return 0.55
        }
    }

    var okPinchRatio: Double {
        switch self {
        case .loose:
            return 0.34
        case .standard:
            return 0.26
        case .strict:
            return 0.20
        }
    }

    var minHandScale: Double {
        switch self {
        case .loose:
            return 0.06
        case .standard:
            return 0.08
        case .strict:
            return 0.10
        }
    }
}

enum SleepGesture: String, CaseIterable, Identifiable, Sendable {
    case openPalm
    case peace
    case fist
    case thumbsUp
    case okSign
    case rockOn
    case shaka

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .openPalm:
            return "张开手掌 ✋"
        case .peace:
            return "比耶手势 ✌️"
        case .fist:
            return "握拳 ✊"
        case .thumbsUp:
            return "竖大拇指 👍"
        case .okSign:
            return "OK 手势 👌"
        case .rockOn:
            return "摇滚手势 🤘"
        case .shaka:
            return "666 手势 🤙"
        }
    }
}

struct CameraOption: Identifiable, Hashable, Sendable {
    static let autoID = ""
    let id: String
    let name: String
    let isContinuity: Bool
}

struct VisionSnapshot: Sendable {
    let faceDetected: Bool
    let isFacing: Bool
    let gestureMatched: Bool
    let frameBrightness: Double
}

final class CameraVisionEngine: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    private let visionQueue = DispatchQueue(label: "io.github.nbxuhao.GlanceDim.vision", qos: .userInitiated)
    private let stateLock = NSLock()

    private var session: AVCaptureSession?
    private var isConfigured = false
    private var isRunning = false

    private var detectOrientation = true
    private var detectGesture = true
    private var targetGesture: SleepGesture = .openPalm
    private var angleThreshold: Double = OrientationSensitivity.standard.angleThreshold
    private var gestureSensitivity: GestureSensitivity = .standard
    private var preferredCameraID: String = CameraOption.autoID
    private var activeCameraID: String?
    private var lastProcessTime: TimeInterval = 0
    private var isFirstFrameAfterStart = false
    private let minProcessInterval: TimeInterval = 0.25

    static func discoverVideoDevices() -> [AVCaptureDevice] {
        let session = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .external, .continuityCamera],
            mediaType: .video,
            position: .unspecified
        )
        return session.devices.sorted { lhs, rhs in
            devicePriority(lhs.deviceType) < devicePriority(rhs.deviceType)
        }
    }

    static func availableCameraOptions() -> [CameraOption] {
        discoverVideoDevices().map { device in
            CameraOption(
                id: device.uniqueID,
                name: device.localizedName,
                isContinuity: device.deviceType == .continuityCamera
            )
        }
    }

    private static func devicePriority(_ type: AVCaptureDevice.DeviceType) -> Int {
        switch type {
        case .builtInWideAngleCamera:
            return 0
        case .external:
            return 1
        case .continuityCamera:
            return 2
        default:
            return 3
        }
    }

    private static func resolveDevice(preferredID: String) -> AVCaptureDevice? {
        let devices = discoverVideoDevices()
        if !preferredID.isEmpty, let match = devices.first(where: { $0.uniqueID == preferredID }) {
            return match
        }
        // In Auto mode (or when preferred device is disconnected), never wake an iPhone Continuity Camera.
        return devices.first(where: { $0.deviceType != .continuityCamera })
    }

    private var snapshotHandler: (@Sendable (VisionSnapshot) -> Void)?

    var onSnapshot: (@Sendable (VisionSnapshot) -> Void)? {
        get {
            stateLock.lock()
            defer { stateLock.unlock() }
            return snapshotHandler
        }
        set {
            stateLock.lock()
            snapshotHandler = newValue
            stateLock.unlock()
        }
    }

    func updateConfiguration(
        detectOrientation: Bool,
        detectGesture: Bool,
        targetGesture: SleepGesture,
        angleThreshold: Double,
        gestureSensitivity: GestureSensitivity,
        preferredCameraID: String
    ) {
        visionQueue.async { [weak self] in
            guard let self else { return }
            self.detectOrientation = detectOrientation
            self.detectGesture = detectGesture
            self.targetGesture = targetGesture
            self.angleThreshold = angleThreshold
            self.gestureSensitivity = gestureSensitivity
            self.preferredCameraID = preferredCameraID

            if self.isConfigured {
                let resolvedID = Self.resolveDevice(preferredID: preferredCameraID)?.uniqueID
                if resolvedID != self.activeCameraID {
                    self.reconfigureVideoInput()
                }
            }
        }
    }

    func refreshCameraSelection() {
        visionQueue.async { [weak self] in
            guard let self, self.isConfigured else { return }
            let resolvedID = Self.resolveDevice(preferredID: self.preferredCameraID)?.uniqueID
            if resolvedID != self.activeCameraID {
                self.reconfigureVideoInput()
            }
        }
    }

    func start() {
        visionQueue.async { [weak self] in
            guard let self else { return }
            guard !self.isRunning else { return }

            if !self.isConfigured {
                self.configureSession()
            }

            guard let session = self.session, self.isConfigured else { return }
            self.lastProcessTime = 0
            self.isFirstFrameAfterStart = true
            session.startRunning()
            self.isRunning = true
        }
    }

    func stop() {
        visionQueue.async { [weak self] in
            guard let self else { return }
            guard self.isRunning, let session = self.session else { return }
            session.stopRunning()
            self.isRunning = false
        }
    }

    private func configureSession() {
        let newSession = AVCaptureSession()
        newSession.beginConfiguration()

        if newSession.canSetSessionPreset(.vga640x480) {
            newSession.sessionPreset = .vga640x480
        } else if newSession.canSetSessionPreset(.low) {
            newSession.sessionPreset = .low
        }

        guard let device = Self.resolveDevice(preferredID: preferredCameraID) else {
            activeCameraID = nil
            newSession.commitConfiguration()
            return
        }

        do {
            let input = try AVCaptureDeviceInput(device: device)
            guard newSession.canAddInput(input) else {
                newSession.commitConfiguration()
                return
            }
            newSession.addInput(input)
            activeCameraID = device.uniqueID
        } catch {
            activeCameraID = nil
            newSession.commitConfiguration()
            return
        }

        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ]
        output.setSampleBufferDelegate(self, queue: visionQueue)

        guard newSession.canAddOutput(output) else {
            newSession.commitConfiguration()
            return
        }
        newSession.addOutput(output)

        newSession.commitConfiguration()
        self.session = newSession
        self.isConfigured = true
    }

    private func reconfigureVideoInput() {
        guard let session else { return }
        session.beginConfiguration()

        for input in session.inputs {
            if let deviceInput = input as? AVCaptureDeviceInput {
                session.removeInput(deviceInput)
            }
        }

        guard let newDevice = Self.resolveDevice(preferredID: preferredCameraID) else {
            activeCameraID = nil
            session.commitConfiguration()
            return
        }

        do {
            let newInput = try AVCaptureDeviceInput(device: newDevice)
            if session.canAddInput(newInput) {
                session.addInput(newInput)
                activeCameraID = newDevice.uniqueID
            } else {
                activeCameraID = nil
            }
        } catch {
            activeCameraID = nil
        }

        session.commitConfiguration()
    }

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastProcessTime >= minProcessInterval else { return }
        lastProcessTime = now

        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        var requests: [VNRequest] = []
        let fastWarmupFrame = isFirstFrameAfterStart
        isFirstFrameAfterStart = false

        var faceRequest: VNDetectFaceRectanglesRequest?
        if detectOrientation {
            let request = VNDetectFaceRectanglesRequest()
            faceRequest = request
            requests.append(request)
        }

        var handRequest: VNDetectHumanHandPoseRequest?
        if detectGesture && !(fastWarmupFrame && detectOrientation) {
            let request = VNDetectHumanHandPoseRequest()
            request.maximumHandCount = 1
            handRequest = request
            requests.append(request)
        }

        guard !requests.isEmpty else { return }

        let handler = VNImageRequestHandler(
            cvPixelBuffer: pixelBuffer,
            orientation: .up,
            options: [:]
        )

        do {
            try handler.perform(requests)
        } catch {
            return
        }

        let faceResult: (faceDetected: Bool, isFacing: Bool)
        if let faceRequest {
            faceResult = evaluateOrientation(observations: faceRequest.results ?? [])
        } else {
            faceResult = (false, false)
        }
        let gestureMatched: Bool
        if let handObservation = handRequest?.results?.first {
            gestureMatched = evaluateGesture(observation: handObservation, target: targetGesture)
        } else {
            gestureMatched = false
        }

        let snapshot = VisionSnapshot(
            faceDetected: faceResult.faceDetected,
            isFacing: faceResult.isFacing,
            gestureMatched: gestureMatched,
            frameBrightness: measureFrameBrightness(pixelBuffer)
        )

        stateLock.lock()
        let callback = snapshotHandler
        stateLock.unlock()
        callback?(snapshot)
    }

    private func measureFrameBrightness(_ pixelBuffer: CVPixelBuffer) -> Double {
        guard CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly) == kCVReturnSuccess else {
            return 1.0
        }
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

        guard let baseAddress = CVPixelBufferGetBaseAddress(pixelBuffer) else {
            return 1.0
        }
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        guard width > 0, height > 0 else { return 1.0 }

        let ptr = baseAddress.assumingMemoryBound(to: UInt8.self)
        let stride = 16
        var totalLuma: Double = 0
        var count: Int = 0

        var y = 0
        while y < height {
            let row = ptr + y * bytesPerRow
            var x = 0
            while x < width {
                let offset = x * 4
                let b = Double(row[offset])
                let g = Double(row[offset + 1])
                let r = Double(row[offset + 2])
                totalLuma += (0.0722 * b + 0.7152 * g + 0.2126 * r) / 255.0
                count += 1
                x += stride
            }
            y += stride
        }

        return count > 0 ? totalLuma / Double(count) : 1.0
    }

    private func evaluateOrientation(observations: [VNFaceObservation]) -> (faceDetected: Bool, isFacing: Bool) {
        guard let primaryFace = observations.max(by: { lhs, rhs in
            (lhs.boundingBox.width * lhs.boundingBox.height) < (rhs.boundingBox.width * rhs.boundingBox.height)
        }) else {
            return (false, false)
        }

        let threshold = self.angleThreshold
        let yawOk: Bool
        if let yaw = primaryFace.yaw {
            yawOk = abs(yaw.doubleValue) <= threshold
        } else {
            yawOk = true
        }

        let pitchOk: Bool
        if let pitch = primaryFace.pitch {
            pitchOk = abs(pitch.doubleValue) <= threshold
        } else {
            pitchOk = true
        }

        return (true, yawOk && pitchOk)
    }

    private func evaluateGesture(observation: VNHumanHandPoseObservation, target: SleepGesture) -> Bool {
        guard let points = try? observation.recognizedPoints(.all) else {
            return false
        }

        let config = gestureSensitivity

        func validPoint(_ joint: VNHumanHandPoseObservation.JointName) -> VNRecognizedPoint? {
            guard let point = points[joint], point.confidence > config.minConfidence else { return nil }
            return point
        }

        func distance(_ a: VNRecognizedPoint, _ b: VNRecognizedPoint) -> Double {
            let dx = Double(a.location.x - b.location.x)
            let dy = Double(a.location.y - b.location.y)
            return hypot(dx, dy)
        }

        guard let wrist = validPoint(.wrist),
              let indexTip = validPoint(.indexTip),
              let indexPIP = validPoint(.indexPIP),
              let middleTip = validPoint(.middleTip),
              let middlePIP = validPoint(.middlePIP),
              let ringTip = validPoint(.ringTip),
              let ringPIP = validPoint(.ringPIP),
              let littleTip = validPoint(.littleTip),
              let littlePIP = validPoint(.littlePIP) else {
            return false
        }

        func isFingerExtended(tip: VNRecognizedPoint, pip: VNRecognizedPoint) -> Bool {
            distance(tip, wrist) > distance(pip, wrist) * config.extendedRatio
        }

        func isFingerCurled(tip: VNRecognizedPoint, pip: VNRecognizedPoint) -> Bool {
            distance(tip, wrist) < distance(pip, wrist) * config.curledRatio
        }

        func isThumbExtended() -> Bool {
            guard let thumbTip = validPoint(.thumbTip),
                  let thumbIP = validPoint(.thumbIP),
                  let littleMCP = validPoint(.littleMCP) else {
                return false
            }
            return distance(thumbTip, littleMCP) > distance(thumbIP, littleMCP) * config.thumbExtendedRatio
        }

        guard let middleMCP = validPoint(.middleMCP) else {
            return false
        }
        let handScale = distance(middleMCP, wrist)
        guard handScale >= config.minHandScale else {
            return false
        }

        switch target {
        case .openPalm:
            return isThumbExtended()
                && isFingerExtended(tip: indexTip, pip: indexPIP)
                && isFingerExtended(tip: middleTip, pip: middlePIP)
                && isFingerExtended(tip: ringTip, pip: ringPIP)
                && isFingerExtended(tip: littleTip, pip: littlePIP)

        case .peace:
            return isFingerExtended(tip: indexTip, pip: indexPIP)
                && isFingerExtended(tip: middleTip, pip: middlePIP)
                && isFingerCurled(tip: ringTip, pip: ringPIP)
                && isFingerCurled(tip: littleTip, pip: littlePIP)

        case .fist:
            guard let thumbTip = validPoint(.thumbTip),
                  let indexMCP = validPoint(.indexMCP) else {
                return false
            }
            let thumbTucked = distance(thumbTip, indexMCP) < handScale * config.fistThumbRatio
            return thumbTucked
                && isFingerCurled(tip: indexTip, pip: indexPIP)
                && isFingerCurled(tip: middleTip, pip: middlePIP)
                && isFingerCurled(tip: ringTip, pip: ringPIP)
                && isFingerCurled(tip: littleTip, pip: littlePIP)

        case .thumbsUp:
            guard let thumbTip = validPoint(.thumbTip),
                  let thumbIP = validPoint(.thumbIP),
                  let indexMCP = validPoint(.indexMCP) else {
                return false
            }
            let thumbPointingUp = thumbTip.location.y > thumbIP.location.y
                && thumbTip.location.y > indexMCP.location.y
            return isThumbExtended()
                && thumbPointingUp
                && isFingerCurled(tip: indexTip, pip: indexPIP)
                && isFingerCurled(tip: middleTip, pip: middlePIP)
                && isFingerCurled(tip: ringTip, pip: ringPIP)
                && isFingerCurled(tip: littleTip, pip: littlePIP)

        case .okSign:
            guard let thumbTip = validPoint(.thumbTip) else {
                return false
            }
            let pinchClose = distance(thumbTip, indexTip) < handScale * config.okPinchRatio
            return pinchClose
                && isFingerExtended(tip: middleTip, pip: middlePIP)
                && isFingerExtended(tip: ringTip, pip: ringPIP)
                && isFingerExtended(tip: littleTip, pip: littlePIP)

        case .rockOn:
            return isFingerExtended(tip: indexTip, pip: indexPIP)
                && isFingerExtended(tip: littleTip, pip: littlePIP)
                && isFingerCurled(tip: middleTip, pip: middlePIP)
                && isFingerCurled(tip: ringTip, pip: ringPIP)

        case .shaka:
            return isThumbExtended()
                && isFingerExtended(tip: littleTip, pip: littlePIP)
                && isFingerCurled(tip: indexTip, pip: indexPIP)
                && isFingerCurled(tip: middleTip, pip: middlePIP)
                && isFingerCurled(tip: ringTip, pip: ringPIP)
        }
    }
}
