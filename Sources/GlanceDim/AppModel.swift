import AppKit
import AVFoundation
import Foundation
import ServiceManagement

@MainActor
final class AppModel: ObservableObject {
    enum Status: Equatable {
        case paused
        case idle
        case needsPermission
        case permissionDenied
        case screenAsleep
        case screenLocked
        case facing
        case away(remaining: Int, progress: Double)
        case awayDeferred(OrientationDeferReason)
        case gestureOnly
        case gestureHolding(remaining: Double, progress: Double)
    }

    static let awaySliderRange: ClosedRange<Int> = 5...60
    static let awayInputRange: ClosedRange<Int> = 5...300
    static let gestureDurationRange: ClosedRange<Double> = 0.5...3.0
    static let wakeCooldownSliderRange: ClosedRange<Int> = 0...15
    static let wakeCooldownInputRange: ClosedRange<Int> = 0...60

    private enum DefaultsKey {
        static let isEnabled = "isEnabled"
        static let appLanguage = "appLanguage"
        static let orientationSleepEnabled = "orientationSleepEnabled"
        static let smartProtectionEnabled = "smartProtectionEnabled"
        static let awayTimeoutSeconds = "awayTimeoutSeconds"
        static let sensitivity = "orientationSensitivity"
        static let gestureEnabled = "gestureEnabled"
        static let selectedGesture = "selectedGesture"
        static let gestureHoldDuration = "gestureHoldDuration"
        static let gestureSensitivity = "gestureSensitivity"
        static let wakeCooldownSeconds = "wakeCooldownSeconds"
    }

    @Published var isEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isEnabled, forKey: DefaultsKey.isEnabled)
            applyState()
        }
    }

    @Published var appLanguage: AppLanguage {
        didSet {
            UserDefaults.standard.set(appLanguage.rawValue, forKey: DefaultsKey.appLanguage)
        }
    }

    var l10n: L10n {
        L10n(lang: appLanguage.resolved)
    }

    @Published var orientationSleepEnabled: Bool {
        didSet {
            UserDefaults.standard.set(orientationSleepEnabled, forKey: DefaultsKey.orientationSleepEnabled)
            if !orientationSleepEnabled {
                awayStartDate = nil
                isCurrentlyFacing = false
                powerManager.setPreventDisplaySleep(false)
            }
            applyState()
        }
    }

    @Published var smartProtectionEnabled: Bool {
        didSet {
            UserDefaults.standard.set(smartProtectionEnabled, forKey: DefaultsKey.smartProtectionEnabled)
            lastExternalCheckDate = .distantPast
            cachedExternalDeferReason = nil
            restoreOrientationStatus()
        }
    }

    @Published var awayTimeoutSeconds: Int {
        didSet {
            UserDefaults.standard.set(awayTimeoutSeconds, forKey: DefaultsKey.awayTimeoutSeconds)
            updateCountdownIfAway()
        }
    }

    @Published var sensitivity: OrientationSensitivity {
        didSet {
            UserDefaults.standard.set(sensitivity.rawValue, forKey: DefaultsKey.sensitivity)
            pushEngineConfiguration()
        }
    }

    @Published var gestureEnabled: Bool {
        didSet {
            UserDefaults.standard.set(gestureEnabled, forKey: DefaultsKey.gestureEnabled)
            if !gestureEnabled {
                resetGestureHold()
            }
            applyState()
        }
    }

    @Published var selectedGesture: SleepGesture {
        didSet {
            UserDefaults.standard.set(selectedGesture.rawValue, forKey: DefaultsKey.selectedGesture)
            pushEngineConfiguration()
            resetGestureHold()
            restoreOrientationStatus()
        }
    }

    @Published var gestureHoldDuration: Double {
        didSet {
            UserDefaults.standard.set(gestureHoldDuration, forKey: DefaultsKey.gestureHoldDuration)
            if gestureHoldStartDate != nil {
                resetGestureHold()
                restoreOrientationStatus()
            }
        }
    }

    @Published var gestureSensitivity: GestureSensitivity {
        didSet {
            UserDefaults.standard.set(gestureSensitivity.rawValue, forKey: DefaultsKey.gestureSensitivity)
            pushEngineConfiguration()
        }
    }

    @Published var wakeCooldownSeconds: Int {
        didSet {
            UserDefaults.standard.set(wakeCooldownSeconds, forKey: DefaultsKey.wakeCooldownSeconds)
            let maxCooldown = Date().addingTimeInterval(TimeInterval(max(0, wakeCooldownSeconds)))
            if cooldownUntil > maxCooldown {
                cooldownUntil = maxCooldown
            }
        }
    }

    @Published var status: Status = .paused
    @Published var gestureHoldProgress: Double = 0
    @Published var lastEvent: SleepTriggerReason?
    @Published private(set) var launchAtLogin: Bool = false
    @Published private(set) var launchAtLoginState: LaunchAtLoginErrorState = .none

    private let engine = CameraVisionEngine()
    private let powerManager = DisplayPowerManager()

    private var timer: Timer?
    private var isScreenAsleep = false
    private var isScreenLocked = false
    private var isCurrentlyFacing = false
    private var awayEnteredDate: Date?
    private var awayStartDate: Date?
    private var gestureHoldStartDate: Date?
    private var lastGestureSeenDate: Date?
    private var consecutiveGestureMatches = 0
    private var pendingGestureSleep = false
    private var cooldownUntil: Date = .distantPast
    private var lastExternalCheckDate: Date = .distantPast
    private var cachedExternalDeferReason: OrientationDeferReason?

    private let externalCheckInterval: TimeInterval = 0.4
    private let gestureGraceInterval: TimeInterval = 0.4
    private let requiredGestureStartFrames = 2

    private var sleepObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?
    private var lockObserver: NSObjectProtocol?
    private var unlockObserver: NSObjectProtocol?

    init() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: DefaultsKey.isEnabled) == nil {
            self.isEnabled = true
        } else {
            self.isEnabled = defaults.bool(forKey: DefaultsKey.isEnabled)
        }

        if let rawLanguage = defaults.string(forKey: DefaultsKey.appLanguage),
           let parsedLanguage = AppLanguage(rawValue: rawLanguage) {
            self.appLanguage = parsedLanguage
        } else {
            self.appLanguage = .system
        }

        if defaults.object(forKey: DefaultsKey.orientationSleepEnabled) == nil {
            self.orientationSleepEnabled = true
        } else {
            self.orientationSleepEnabled = defaults.bool(forKey: DefaultsKey.orientationSleepEnabled)
        }

        if defaults.object(forKey: DefaultsKey.smartProtectionEnabled) == nil {
            self.smartProtectionEnabled = true
        } else {
            self.smartProtectionEnabled = defaults.bool(forKey: DefaultsKey.smartProtectionEnabled)
        }

        let storedTimeout = defaults.integer(forKey: DefaultsKey.awayTimeoutSeconds)
        if defaults.object(forKey: DefaultsKey.awayTimeoutSeconds) != nil && storedTimeout > 0 {
            self.awayTimeoutSeconds = min(max(storedTimeout, Self.awayInputRange.lowerBound), Self.awayInputRange.upperBound)
        } else {
            self.awayTimeoutSeconds = 30
        }

        if let rawSensitivity = defaults.string(forKey: DefaultsKey.sensitivity),
           let parsedSensitivity = OrientationSensitivity(rawValue: rawSensitivity) {
            self.sensitivity = parsedSensitivity
        } else {
            self.sensitivity = .standard
        }

        if defaults.object(forKey: DefaultsKey.gestureEnabled) == nil {
            self.gestureEnabled = true
        } else {
            self.gestureEnabled = defaults.bool(forKey: DefaultsKey.gestureEnabled)
        }

        if let rawGesture = defaults.string(forKey: DefaultsKey.selectedGesture),
           let gesture = SleepGesture(rawValue: rawGesture) {
            self.selectedGesture = gesture
        } else {
            self.selectedGesture = .openPalm
        }

        let storedGestureDuration = defaults.double(forKey: DefaultsKey.gestureHoldDuration)
        if defaults.object(forKey: DefaultsKey.gestureHoldDuration) != nil && storedGestureDuration > 0 {
            let clamped = min(max(storedGestureDuration, Self.gestureDurationRange.lowerBound), Self.gestureDurationRange.upperBound)
            self.gestureHoldDuration = (clamped * 10).rounded() / 10
        } else {
            self.gestureHoldDuration = 1.5
        }

        if let rawGestureSensitivity = defaults.string(forKey: DefaultsKey.gestureSensitivity),
           let parsedGestureSensitivity = GestureSensitivity(rawValue: rawGestureSensitivity) {
            self.gestureSensitivity = parsedGestureSensitivity
        } else {
            self.gestureSensitivity = .standard
        }

        if defaults.object(forKey: DefaultsKey.wakeCooldownSeconds) != nil {
            let storedCooldown = defaults.integer(forKey: DefaultsKey.wakeCooldownSeconds)
            self.wakeCooldownSeconds = min(max(storedCooldown, Self.wakeCooldownInputRange.lowerBound), Self.wakeCooldownInputRange.upperBound)
        } else {
            self.wakeCooldownSeconds = 5
        }

        pushEngineConfiguration()
        engine.onSnapshot = { [weak self] snapshot in
            Task { @MainActor in
                self?.handleSnapshot(snapshot)
            }
        }

        setupWorkspaceObservers()
        refreshLaunchAtLoginStatus()
        startTimer()
        applyState()
    }

    func requestCameraPermission() {
        AVCaptureDevice.requestAccess(for: .video) { [weak self] _ in
            Task { @MainActor in
                self?.applyState()
            }
        }
    }

    func sleepNow(reason: SleepTriggerReason = .manual) {
        cooldownUntil = Date().addingTimeInterval(TimeInterval(max(0, wakeCooldownSeconds)))
        awayEnteredDate = nil
        awayStartDate = nil
        resetGestureHold()
        lastEvent = reason
        powerManager.sleepDisplayNow()
    }

    func openCameraSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
            NSWorkspace.shared.open(url)
        }
    }

    func refreshLaunchAtLoginStatus() {
        switch SMAppService.mainApp.status {
        case .enabled:
            launchAtLogin = true
            launchAtLoginState = .none
        case .requiresApproval:
            launchAtLogin = false
            launchAtLoginState = .requiresApproval
        case .notRegistered, .notFound:
            launchAtLogin = false
            launchAtLoginState = .none
        @unknown default:
            launchAtLogin = false
            launchAtLoginState = .none
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            refreshLaunchAtLoginStatus()
        } catch {
            refreshLaunchAtLoginStatus()
            launchAtLoginState = .failed
        }
    }

    func openLoginItemsSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }

    func cleanup() {
        timer?.invalidate()
        timer = nil

        if let sleepObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(sleepObserver)
            self.sleepObserver = nil
        }
        if let wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
            self.wakeObserver = nil
        }

        let distributedCenter = DistributedNotificationCenter.default()
        if let lockObserver {
            distributedCenter.removeObserver(lockObserver)
            self.lockObserver = nil
        }
        if let unlockObserver {
            distributedCenter.removeObserver(unlockObserver)
            self.unlockObserver = nil
        }

        engine.stop()
        powerManager.cleanup()
    }

    private func pushEngineConfiguration() {
        engine.updateConfiguration(
            detectOrientation: orientationSleepEnabled,
            detectGesture: gestureEnabled,
            targetGesture: selectedGesture,
            angleThreshold: sensitivity.angleThreshold,
            gestureSensitivity: gestureSensitivity
        )
    }

    private func resetGestureHold() {
        gestureHoldStartDate = nil
        lastGestureSeenDate = nil
        consecutiveGestureMatches = 0
        pendingGestureSleep = false
        gestureHoldProgress = 0
    }

    private func restoreOrientationStatus() {
        guard isEnabled, !isScreenAsleep, !isScreenLocked else { return }

        if !orientationSleepEnabled {
            status = gestureEnabled ? .gestureOnly : .idle
            return
        }

        guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized else { return }

        if isCurrentlyFacing {
            status = .facing
        } else {
            updateCountdownIfAway()
        }
    }

    private func setupWorkspaceObservers() {
        let center = NSWorkspace.shared.notificationCenter

        sleepObserver = center.addObserver(
            forName: NSWorkspace.screensDidSleepNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleScreenSleep()
            }
        }

        wakeObserver = center.addObserver(
            forName: NSWorkspace.screensDidWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleScreenWake()
            }
        }

        let distributedCenter = DistributedNotificationCenter.default()
        lockObserver = distributedCenter.addObserver(
            forName: Notification.Name("com.apple.screenIsLocked"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleScreenLock()
            }
        }

        unlockObserver = distributedCenter.addObserver(
            forName: Notification.Name("com.apple.screenIsUnlocked"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleScreenUnlock()
            }
        }
    }

    private func handleScreenSleep() {
        isScreenAsleep = true
        awayEnteredDate = nil
        awayStartDate = nil
        resetGestureHold()
        isCurrentlyFacing = false
        engine.stop()
        powerManager.setPreventDisplaySleep(false)
        status = .screenAsleep
    }

    private func handleScreenWake() {
        isScreenAsleep = false
        awayEnteredDate = nil
        awayStartDate = nil
        resetGestureHold()
        isCurrentlyFacing = false
        lastExternalCheckDate = .distantPast
        cachedExternalDeferReason = nil
        cooldownUntil = Date().addingTimeInterval(TimeInterval(max(0, wakeCooldownSeconds)))
        applyState()
    }

    private func handleScreenLock() {
        isScreenLocked = true
        awayEnteredDate = nil
        awayStartDate = nil
        resetGestureHold()
        isCurrentlyFacing = false
        engine.stop()
        powerManager.setPreventDisplaySleep(false)
        status = .screenLocked
    }

    private func handleScreenUnlock() {
        isScreenLocked = false
        awayEnteredDate = nil
        awayStartDate = nil
        resetGestureHold()
        isCurrentlyFacing = false
        lastExternalCheckDate = .distantPast
        cachedExternalDeferReason = nil
        cooldownUntil = Date().addingTimeInterval(TimeInterval(max(0, wakeCooldownSeconds)))
        applyState()
    }

    private func applyState() {
        if isScreenAsleep {
            engine.stop()
            powerManager.setPreventDisplaySleep(false)
            status = .screenAsleep
            return
        }

        if isScreenLocked {
            engine.stop()
            powerManager.setPreventDisplaySleep(false)
            status = .screenLocked
            return
        }

        guard isEnabled else {
            awayEnteredDate = nil
            awayStartDate = nil
            resetGestureHold()
            isCurrentlyFacing = false
            engine.stop()
            powerManager.setPreventDisplaySleep(false)
            status = .paused
            return
        }

        guard orientationSleepEnabled || gestureEnabled else {
            awayEnteredDate = nil
            awayStartDate = nil
            resetGestureHold()
            isCurrentlyFacing = false
            engine.stop()
            powerManager.setPreventDisplaySleep(false)
            status = .idle
            return
        }

        let authStatus = AVCaptureDevice.authorizationStatus(for: .video)
        switch authStatus {
        case .authorized:
            pushEngineConfiguration()
            engine.start()
            if pendingGestureSleep {
                status = .gestureHolding(remaining: 0, progress: 1.0)
            } else if let holdStart = gestureHoldStartDate, gestureEnabled {
                let elapsed = Date().timeIntervalSince(holdStart)
                let progress = min(1.0, elapsed / max(0.2, gestureHoldDuration))
                let remaining = max(0, gestureHoldDuration - elapsed)
                status = .gestureHolding(remaining: remaining, progress: progress)
            } else if !orientationSleepEnabled {
                awayEnteredDate = nil
                awayStartDate = nil
                isCurrentlyFacing = false
                powerManager.setPreventDisplaySleep(false)
                status = .gestureOnly
            } else if isCurrentlyFacing {
                status = .facing
            } else if awayStartDate == nil {
                awayEnteredDate = Date()
                lastExternalCheckDate = .distantPast
                updateCountdownIfAway()
            }
        case .notDetermined:
            engine.stop()
            powerManager.setPreventDisplaySleep(false)
            status = .needsPermission
            requestCameraPermission()
        case .denied, .restricted:
            engine.stop()
            powerManager.setPreventDisplaySleep(false)
            status = .permissionDenied
        @unknown default:
            engine.stop()
            powerManager.setPreventDisplaySleep(false)
            status = .permissionDenied
        }
    }

    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
    }

    private func handleSnapshot(_ snapshot: VisionSnapshot) {
        guard isEnabled, !isScreenAsleep, !isScreenLocked else { return }

        let now = Date()

        if orientationSleepEnabled {
            if snapshot.isFacing {
                isCurrentlyFacing = true
                awayEnteredDate = nil
                awayStartDate = nil
                powerManager.setPreventDisplaySleep(true)
            } else {
                isCurrentlyFacing = false
                powerManager.setPreventDisplaySleep(false)
                if awayEnteredDate == nil {
                    awayEnteredDate = now
                    lastExternalCheckDate = .distantPast
                }
            }
        } else {
            isCurrentlyFacing = false
            awayEnteredDate = nil
            awayStartDate = nil
            powerManager.setPreventDisplaySleep(false)
        }

        if pendingGestureSleep {
            status = .gestureHolding(remaining: 0, progress: 1.0)
            gestureHoldProgress = 1.0
            return
        }

        if gestureEnabled && snapshot.gestureMatched && now >= cooldownUntil {
            consecutiveGestureMatches += 1
            if gestureHoldStartDate == nil {
                if consecutiveGestureMatches >= requiredGestureStartFrames {
                    gestureHoldStartDate = now
                    lastGestureSeenDate = now
                    updateGestureHoldState(now: now)
                    return
                }
            } else {
                lastGestureSeenDate = now
                updateGestureHoldState(now: now)
                return
            }
        } else {
            consecutiveGestureMatches = 0
        }

        if let lastSeen = lastGestureSeenDate,
           gestureHoldStartDate != nil,
           gestureEnabled,
           now >= cooldownUntil,
           now.timeIntervalSince(lastSeen) <= gestureGraceInterval {
            updateGestureHoldState(now: now)
            return
        }

        if gestureHoldStartDate != nil {
            resetGestureHold()
        }

        restoreOrientationStatus()
    }

    private func tick() {
        guard isEnabled, !isScreenAsleep, !isScreenLocked else { return }
        guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized else { return }

        let now = Date()

        if pendingGestureSleep {
            gestureHoldProgress = 1.0
            status = .gestureHolding(remaining: 0, progress: 1.0)
            return
        }

        if gestureHoldStartDate != nil && gestureEnabled && now >= cooldownUntil {
            if let lastSeen = lastGestureSeenDate, now.timeIntervalSince(lastSeen) > gestureGraceInterval {
                resetGestureHold()
                restoreOrientationStatus()
            } else {
                updateGestureHoldState(now: now)
                return
            }
        }

        if !orientationSleepEnabled {
            status = gestureEnabled ? .gestureOnly : .idle
            return
        }

        if !isCurrentlyFacing {
            updateCountdownIfAway()
        } else if status != .facing {
            status = .facing
        }
    }

    private func updateGestureHoldState(now: Date) {
        guard let holdStart = gestureHoldStartDate else { return }

        let targetDuration = max(0.2, gestureHoldDuration)
        let elapsed = max(0, now.timeIntervalSince(holdStart))
        let progress = min(1.0, elapsed / targetDuration)
        let remaining = max(0, targetDuration - elapsed)

        gestureHoldProgress = progress
        status = .gestureHolding(remaining: remaining, progress: progress)

        if elapsed >= targetDuration && !pendingGestureSleep {
            pendingGestureSleep = true
            gestureHoldProgress = 1.0
            status = .gestureHolding(remaining: 0, progress: 1.0)
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(120))
                guard let self,
                      self.pendingGestureSleep,
                      self.isEnabled,
                      !self.isScreenAsleep,
                      !self.isScreenLocked else { return }
                self.sleepNow(reason: .gesture)
            }
        }
    }

    private func currentDeferReason(now: Date) -> OrientationDeferReason? {
        guard smartProtectionEnabled else { return nil }

        if now.timeIntervalSince(lastExternalCheckDate) >= externalCheckInterval {
            lastExternalCheckDate = now
            if SystemActivityMonitor.isScreenMirroring() {
                cachedExternalDeferReason = .screenMirroring
            } else if let holder = SystemActivityMonitor.externalDisplaySleepAssertionHolder() {
                cachedExternalDeferReason = .externalAssertion(appName: holder.isEmpty ? nil : holder)
            } else {
                cachedExternalDeferReason = nil
            }
        }

        if let cachedExternalDeferReason {
            return cachedExternalDeferReason
        }

        let idle = SystemActivityMonitor.secondsSinceLastUserInput()
        if idle < SystemActivityMonitor.userInputGraceInterval {
            let lastInputDate = now.addingTimeInterval(-idle)
            if let entered = awayEnteredDate, lastInputDate > entered.addingTimeInterval(0.15) {
                return .userInputActive
            }
        }

        return nil
    }

    private func updateCountdownIfAway() {
        guard isEnabled, !isScreenAsleep, !isScreenLocked, orientationSleepEnabled, !isCurrentlyFacing else { return }
        guard !pendingGestureSleep, gestureHoldStartDate == nil else { return }
        guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized else { return }

        let now = Date()

        if let deferReason = currentDeferReason(now: now) {
            awayStartDate = nil
            status = .awayDeferred(deferReason)
            return
        }

        if awayStartDate == nil {
            awayStartDate = now
        }

        guard let start = awayStartDate else { return }
        let total = Double(max(1, awayTimeoutSeconds))
        let elapsed = max(0, now.timeIntervalSince(start))
        let remaining = max(0, Int(ceil(total - elapsed)))
        let progress = max(0, min(1.0, 1.0 - (elapsed / total)))
        status = .away(remaining: remaining, progress: progress)

        if elapsed >= total {
            sleepNow(reason: .awayTimeout)
        }
    }
}
