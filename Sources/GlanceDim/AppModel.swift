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
    static let userInputGraceSliderRange: ClosedRange<Double> = 0.5...5.0
    static let userInputGraceInputRange: ClosedRange<Double> = 0.5...30.0
    static let cameraPauseDelaySliderRange: ClosedRange<Int> = 0...15
    static let cameraPauseDelayInputRange: ClosedRange<Int> = 0...60
    static let preDimLeadSliderRange: ClosedRange<Int> = 1...15
    static let preDimLeadInputRange: ClosedRange<Int> = 1...60

    private enum DefaultsKey {
        static let isEnabled = "isEnabled"
        static let appLanguage = "appLanguage"
        static let orientationSleepEnabled = "orientationSleepEnabled"
        static let preDimEnabled = "preDimEnabled"
        static let preDimTimingMode = "preDimTimingMode"
        static let preDimLeadSeconds = "preDimLeadSeconds"
        static let powerModePolicy = "powerModePolicy"
        static let lockScreenOnSleep = "lockScreenOnSleep"
        static let smartProtectionEnabled = "smartProtectionEnabled"
        static let pauseCameraDuringSmartProtection = "pauseCameraDuringSmartProtection"
        static let cameraPauseDelaySeconds = "cameraPauseDelaySeconds"
        static let lowLightProtectionEnabled = "lowLightProtectionEnabled"
        static let whitelistedBundleIDs = "whitelistedBundleIDs"
        static let whitelistedAppNames = "whitelistedAppNames"
        static let userInputGraceSeconds = "userInputGraceSeconds"
        static let preferredCameraID = "preferredCameraID"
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
                powerManager.restoreBrightnessIfNeeded(animated: true)
                powerManager.setPreventDisplaySleep(false)
            }
            applyState()
        }
    }

    @Published var preDimEnabled: Bool {
        didSet {
            UserDefaults.standard.set(preDimEnabled, forKey: DefaultsKey.preDimEnabled)
            if !preDimEnabled {
                powerManager.restoreBrightnessIfNeeded(animated: true)
            }
        }
    }

    @Published var preDimTimingMode: PreDimTimingMode {
        didSet {
            UserDefaults.standard.set(preDimTimingMode.rawValue, forKey: DefaultsKey.preDimTimingMode)
        }
    }

    var effectivePreDimLeadSeconds: Double {
        let total = Double(max(1, awayTimeoutSeconds))
        switch preDimTimingMode {
        case .macOSNative:
            return min(total, min(30.0, max(2.0, total * 0.25)))
        case .custom:
            return min(total, Double(max(1, preDimLeadSeconds)))
        }
    }

    @Published var preDimLeadSeconds: Int {
        didSet {
            let clamped = min(max(preDimLeadSeconds, Self.preDimLeadInputRange.lowerBound), Self.preDimLeadInputRange.upperBound)
            if clamped != preDimLeadSeconds {
                preDimLeadSeconds = clamped
                return
            }
            UserDefaults.standard.set(clamped, forKey: DefaultsKey.preDimLeadSeconds)
        }
    }

    @Published var powerModePolicy: PowerModePolicy {
        didSet {
            UserDefaults.standard.set(powerModePolicy.rawValue, forKey: DefaultsKey.powerModePolicy)
            lastExternalCheckDate = .distantPast
            cachedIsOnBattery = SystemActivityMonitor.isOnBatteryPower()
            applyState()
        }
    }

    @Published var lockScreenOnSleep: Bool {
        didSet {
            UserDefaults.standard.set(lockScreenOnSleep, forKey: DefaultsKey.lockScreenOnSleep)
        }
    }

    @Published var lowLightProtectionEnabled: Bool {
        didSet {
            UserDefaults.standard.set(lowLightProtectionEnabled, forKey: DefaultsKey.lowLightProtectionEnabled)
            if !lowLightProtectionEnabled {
                consecutiveLowLightFrames = 0
                isLowLightActive = false
            }
            applyState()
        }
    }

    @Published var whitelistedBundleIDs: [String] {
        didSet {
            UserDefaults.standard.set(whitelistedBundleIDs, forKey: DefaultsKey.whitelistedBundleIDs)
            lastExternalCheckDate = .distantPast
            cachedExternalDeferReason = nil
            applyState()
        }
    }

    @Published private(set) var whitelistedAppNames: [String: String] = [:]

    @Published var smartProtectionEnabled: Bool {
        didSet {
            UserDefaults.standard.set(smartProtectionEnabled, forKey: DefaultsKey.smartProtectionEnabled)
            lastExternalCheckDate = .distantPast
            cachedExternalDeferReason = nil
            if !smartProtectionEnabled && isCameraPausedForProtection {
                isCameraPausedForProtection = false
                cameraWarmupUntil = Date().addingTimeInterval(cameraWarmupDuration)
                applyState()
            } else {
                applyState()
            }
        }
    }

    @Published var pauseCameraDuringSmartProtection: Bool {
        didSet {
            UserDefaults.standard.set(pauseCameraDuringSmartProtection, forKey: DefaultsKey.pauseCameraDuringSmartProtection)
            lastExternalCheckDate = .distantPast
            cachedExternalDeferReason = nil
            userInputProtectionStartDate = nil
            if !pauseCameraDuringSmartProtection && isCameraPausedForProtection {
                isCameraPausedForProtection = false
                cameraWarmupUntil = Date().addingTimeInterval(cameraWarmupDuration)
                applyState()
            } else {
                applyState()
            }
        }
    }

    @Published var cameraPauseDelaySeconds: Int {
        didSet {
            let clamped = min(max(cameraPauseDelaySeconds, Self.cameraPauseDelayInputRange.lowerBound), Self.cameraPauseDelayInputRange.upperBound)
            if clamped != cameraPauseDelaySeconds {
                cameraPauseDelaySeconds = clamped
                return
            }
            UserDefaults.standard.set(clamped, forKey: DefaultsKey.cameraPauseDelaySeconds)
        }
    }

    @Published var awayTimeoutSeconds: Int {
        didSet {
            UserDefaults.standard.set(awayTimeoutSeconds, forKey: DefaultsKey.awayTimeoutSeconds)
            if case .away = status, awayStartDate != nil {
                awayStartDate = Date()
                powerManager.restoreBrightnessIfNeeded(animated: true)
                updateCountdownIfAway()
            }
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

    @Published var userInputGraceSeconds: Double {
        didSet {
            let clamped = min(max(userInputGraceSeconds, Self.userInputGraceInputRange.lowerBound), Self.userInputGraceInputRange.upperBound)
            let rounded = (clamped * 10).rounded() / 10
            if rounded != userInputGraceSeconds {
                userInputGraceSeconds = rounded
                return
            }
            UserDefaults.standard.set(rounded, forKey: DefaultsKey.userInputGraceSeconds)
        }
    }

    @Published var preferredCameraID: String {
        didSet {
            UserDefaults.standard.set(preferredCameraID, forKey: DefaultsKey.preferredCameraID)
            pushEngineConfiguration()
        }
    }

    @Published private(set) var availableCameras: [CameraOption] = []

    @Published var status: Status = .paused {
        didSet {
            if status != oldValue {
                updateTimerSchedule()
            }
        }
    }
    @Published var gestureHoldProgress: Double = 0
    @Published var lastEvent: SleepTriggerReason?
    @Published private(set) var launchAtLogin: Bool = false
    @Published private(set) var launchAtLoginState: LaunchAtLoginErrorState = .none
    @Published private(set) var isCameraPausedForProtection: Bool = false

    private let engine = CameraVisionEngine()
    private let powerManager = DisplayPowerManager()

    private var timer: Timer?
    private var currentTimerInterval: TimeInterval?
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
    private var cameraWarmupUntil: Date = .distantPast
    private var lastExternalCheckDate: Date = .distantPast
    private var cachedExternalDeferReason: OrientationDeferReason?
    private var lastHeldInputDate: Date = .distantPast
    private var userInputProtectionStartDate: Date?
    private var cachedIsOnBattery = true
    private var consecutiveLowLightFrames = 0
    private var isLowLightActive = false

    private let externalCheckInterval: TimeInterval = 0.4
    private let gestureGraceInterval: TimeInterval = 0.4
    private let requiredGestureStartFrames = 2
    private let cameraWarmupDuration: TimeInterval = 1.2

    private var sleepObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?
    private var systemSleepObserver: NSObjectProtocol?
    private var systemWakeObserver: NSObjectProtocol?
    private var lockObserver: NSObjectProtocol?
    private var unlockObserver: NSObjectProtocol?
    private var cameraConnectObserver: NSObjectProtocol?
    private var cameraDisconnectObserver: NSObjectProtocol?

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

        if defaults.object(forKey: DefaultsKey.preDimEnabled) == nil {
            self.preDimEnabled = true
        } else {
            self.preDimEnabled = defaults.bool(forKey: DefaultsKey.preDimEnabled)
        }

        if let rawPreDimMode = defaults.string(forKey: DefaultsKey.preDimTimingMode),
           let parsedPreDimMode = PreDimTimingMode(rawValue: rawPreDimMode) {
            self.preDimTimingMode = parsedPreDimMode
        } else {
            self.preDimTimingMode = .macOSNative
        }

        if defaults.object(forKey: DefaultsKey.preDimLeadSeconds) != nil {
            let storedPreDim = defaults.integer(forKey: DefaultsKey.preDimLeadSeconds)
            self.preDimLeadSeconds = min(max(storedPreDim, Self.preDimLeadInputRange.lowerBound), Self.preDimLeadInputRange.upperBound)
        } else {
            self.preDimLeadSeconds = 5
        }

        if let rawPowerMode = defaults.string(forKey: DefaultsKey.powerModePolicy),
           let parsedPowerMode = PowerModePolicy(rawValue: rawPowerMode) {
            self.powerModePolicy = parsedPowerMode
        } else {
            self.powerModePolicy = .always
        }

        self.lockScreenOnSleep = defaults.bool(forKey: DefaultsKey.lockScreenOnSleep)

        if defaults.object(forKey: DefaultsKey.lowLightProtectionEnabled) == nil {
            self.lowLightProtectionEnabled = true
        } else {
            self.lowLightProtectionEnabled = defaults.bool(forKey: DefaultsKey.lowLightProtectionEnabled)
        }

        self.whitelistedBundleIDs = defaults.stringArray(forKey: DefaultsKey.whitelistedBundleIDs) ?? []
        self.whitelistedAppNames = defaults.dictionary(forKey: DefaultsKey.whitelistedAppNames) as? [String: String] ?? [:]
        self.cachedIsOnBattery = SystemActivityMonitor.isOnBatteryPower()

        if defaults.object(forKey: DefaultsKey.smartProtectionEnabled) == nil {
            self.smartProtectionEnabled = true
        } else {
            self.smartProtectionEnabled = defaults.bool(forKey: DefaultsKey.smartProtectionEnabled)
        }

        if defaults.object(forKey: DefaultsKey.pauseCameraDuringSmartProtection) == nil {
            self.pauseCameraDuringSmartProtection = true
        } else {
            self.pauseCameraDuringSmartProtection = defaults.bool(forKey: DefaultsKey.pauseCameraDuringSmartProtection)
        }

        if defaults.object(forKey: DefaultsKey.cameraPauseDelaySeconds) != nil {
            let storedDelay = defaults.integer(forKey: DefaultsKey.cameraPauseDelaySeconds)
            self.cameraPauseDelaySeconds = min(max(storedDelay, Self.cameraPauseDelayInputRange.lowerBound), Self.cameraPauseDelayInputRange.upperBound)
        } else {
            self.cameraPauseDelaySeconds = 5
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

        if defaults.object(forKey: DefaultsKey.userInputGraceSeconds) != nil {
            let storedGrace = defaults.double(forKey: DefaultsKey.userInputGraceSeconds)
            let clamped = min(max(storedGrace, Self.userInputGraceInputRange.lowerBound), Self.userInputGraceInputRange.upperBound)
            self.userInputGraceSeconds = (clamped * 10).rounded() / 10
        } else {
            self.userInputGraceSeconds = 1.0
        }

        self.preferredCameraID = defaults.string(forKey: DefaultsKey.preferredCameraID) ?? CameraOption.autoID

        refreshAvailableCameras()
        pushEngineConfiguration()
        engine.onSnapshot = { [weak self] snapshot in
            Task { @MainActor in
                self?.handleSnapshot(snapshot)
            }
        }

        setupWorkspaceObservers()
        refreshLaunchAtLoginStatus()
        applyState()
        updateTimerSchedule()
    }

    func refreshAvailableCameras() {
        availableCameras = CameraVisionEngine.availableCameraOptions()
    }

    func cameraPickerIDs() -> [String] {
        var ids = [CameraOption.autoID] + availableCameras.map(\.id)
        if !preferredCameraID.isEmpty && !ids.contains(preferredCameraID) {
            ids.append(preferredCameraID)
        }
        return ids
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
        if reason != .awayTimeout {
            powerManager.restoreBrightnessIfNeeded(animated: false)
        }
        lastEvent = reason
        powerManager.sleepDisplayNow(lockScreen: lockScreenOnSleep)
    }

    func addWhitelistedApp(bundleID: String, name: String) {
        let trimmed = bundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != Bundle.main.bundleIdentifier else { return }
        whitelistedAppNames[trimmed] = name
        UserDefaults.standard.set(whitelistedAppNames, forKey: DefaultsKey.whitelistedAppNames)
        if !whitelistedBundleIDs.contains(trimmed) {
            whitelistedBundleIDs.append(trimmed)
        }
    }

    func removeWhitelistedApp(bundleID: String) {
        whitelistedBundleIDs.removeAll { $0 == bundleID }
    }

    func displayNameForWhitelistedApp(_ bundleID: String) -> String {
        if let saved = whitelistedAppNames[bundleID], !saved.isEmpty {
            return saved
        }
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            return FileManager.default.displayName(atPath: url.path)
        }
        return bundleID
    }

    func appIconForWhitelistedApp(_ bundleID: String) -> NSImage {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return NSImage(systemSymbolName: "app.fill", accessibilityDescription: nil) ?? NSImage()
    }

    func promptAddWhitelistedApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.begin { [weak self] response in
            guard response == .OK else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                for url in panel.urls {
                    guard let bundle = Bundle(url: url),
                          let bundleID = bundle.bundleIdentifier else {
                        continue
                    }
                    let name = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
                        ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
                        ?? url.deletingPathExtension().lastPathComponent
                    self.addWhitelistedApp(bundleID: bundleID, name: name)
                }
            }
        }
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
        currentTimerInterval = nil

        let workspaceCenter = NSWorkspace.shared.notificationCenter
        if let sleepObserver {
            workspaceCenter.removeObserver(sleepObserver)
            self.sleepObserver = nil
        }
        if let wakeObserver {
            workspaceCenter.removeObserver(wakeObserver)
            self.wakeObserver = nil
        }
        if let systemSleepObserver {
            workspaceCenter.removeObserver(systemSleepObserver)
            self.systemSleepObserver = nil
        }
        if let systemWakeObserver {
            workspaceCenter.removeObserver(systemWakeObserver)
            self.systemWakeObserver = nil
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

        let defaultCenter = NotificationCenter.default
        if let cameraConnectObserver {
            defaultCenter.removeObserver(cameraConnectObserver)
            self.cameraConnectObserver = nil
        }
        if let cameraDisconnectObserver {
            defaultCenter.removeObserver(cameraDisconnectObserver)
            self.cameraDisconnectObserver = nil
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
            gestureSensitivity: gestureSensitivity,
            preferredCameraID: preferredCameraID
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

        if (smartProtectionEnabled && pauseCameraDuringSmartProtection) || powerModePolicy == .batteryOnly || lowLightProtectionEnabled {
            if let reason = currentDeferReason(now: Date(), requirePostAwayInput: false) {
                awayStartDate = nil
                powerManager.restoreBrightnessIfNeeded(animated: true)
                if status != .awayDeferred(reason) {
                    status = .awayDeferred(reason)
                }
                return
            }
        }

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

        systemSleepObserver = center.addObserver(
            forName: NSWorkspace.willSleepNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleScreenSleep()
            }
        }

        systemWakeObserver = center.addObserver(
            forName: NSWorkspace.didWakeNotification,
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

        let defaultCenter = NotificationCenter.default
        cameraConnectObserver = defaultCenter.addObserver(
            forName: AVCaptureDevice.wasConnectedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshAvailableCameras()
                self?.engine.refreshCameraSelection()
            }
        }

        cameraDisconnectObserver = defaultCenter.addObserver(
            forName: AVCaptureDevice.wasDisconnectedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshAvailableCameras()
                self?.engine.refreshCameraSelection()
            }
        }
    }

    private func handleScreenSleep() {
        isScreenAsleep = true
        isCameraPausedForProtection = false
        cameraWarmupUntil = .distantPast
        lastHeldInputDate = .distantPast
        userInputProtectionStartDate = nil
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
        isCameraPausedForProtection = false
        cameraWarmupUntil = .distantPast
        userInputProtectionStartDate = nil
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
        isCameraPausedForProtection = false
        cameraWarmupUntil = .distantPast
        lastHeldInputDate = .distantPast
        userInputProtectionStartDate = nil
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
        isCameraPausedForProtection = false
        cameraWarmupUntil = .distantPast
        userInputProtectionStartDate = nil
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
            isCameraPausedForProtection = false
            cameraWarmupUntil = .distantPast
            engine.stop()
            powerManager.restoreBrightnessIfNeeded(animated: false)
            powerManager.setPreventDisplaySleep(false)
            status = .screenAsleep
            return
        }

        if isScreenLocked {
            isCameraPausedForProtection = false
            cameraWarmupUntil = .distantPast
            engine.stop()
            powerManager.restoreBrightnessIfNeeded(animated: false)
            powerManager.setPreventDisplaySleep(false)
            status = .screenLocked
            return
        }

        guard isEnabled else {
            isCameraPausedForProtection = false
            cameraWarmupUntil = .distantPast
            awayEnteredDate = nil
            awayStartDate = nil
            resetGestureHold()
            isCurrentlyFacing = false
            engine.stop()
            powerManager.restoreBrightnessIfNeeded(animated: true)
            powerManager.setPreventDisplaySleep(false)
            status = .paused
            return
        }

        guard orientationSleepEnabled || gestureEnabled else {
            isCameraPausedForProtection = false
            cameraWarmupUntil = .distantPast
            awayEnteredDate = nil
            awayStartDate = nil
            resetGestureHold()
            isCurrentlyFacing = false
            engine.stop()
            powerManager.restoreBrightnessIfNeeded(animated: true)
            powerManager.setPreventDisplaySleep(false)
            status = .idle
            return
        }

        let authStatus = AVCaptureDevice.authorizationStatus(for: .video)
        switch authStatus {
        case .authorized:
            if orientationSleepEnabled,
               !pendingGestureSleep,
               gestureHoldStartDate == nil {
                lastExternalCheckDate = .distantPast
                if let reason = currentDeferReason(now: Date(), requirePostAwayInput: !pauseCameraDuringSmartProtection) {
                    if pauseCameraDuringSmartProtection && reason.canPauseCamera {
                        enterProtectionCameraPause(reason: reason)
                        return
                    } else if reason == .onACPower {
                        enterProtectionCameraPause(reason: reason)
                        return
                    }
                }
            }

            isCameraPausedForProtection = false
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

    private func updateTimerSchedule() {
        let desiredInterval: TimeInterval?
        if !isEnabled
            || isScreenAsleep
            || isScreenLocked
            || (!orientationSleepEnabled && !gestureEnabled)
            || AVCaptureDevice.authorizationStatus(for: .video) != .authorized {
            desiredInterval = nil
        } else if pendingGestureSleep || gestureHoldStartDate != nil {
            desiredInterval = 0.05
        } else {
            switch status {
            case .away, .gestureHolding:
                desiredInterval = 0.05
            default:
                desiredInterval = 0.25
            }
        }

        guard desiredInterval != currentTimerInterval else { return }

        timer?.invalidate()
        timer = nil
        currentTimerInterval = desiredInterval

        guard let interval = desiredInterval else { return }
        let newTimer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
        newTimer.tolerance = interval * 0.25
        self.timer = newTimer
        RunLoop.main.add(newTimer, forMode: .common)
    }

    private func handleSnapshot(_ snapshot: VisionSnapshot) {
        guard isEnabled, !isScreenAsleep, !isScreenLocked, !isCameraPausedForProtection else { return }

        cameraWarmupUntil = .distantPast
        let now = Date()

        if orientationSleepEnabled {
            if lowLightProtectionEnabled {
                if !snapshot.faceDetected && snapshot.frameBrightness < 0.065 {
                    consecutiveLowLightFrames += 1
                    if consecutiveLowLightFrames >= 2 {
                        isLowLightActive = true
                    }
                } else if snapshot.faceDetected || snapshot.frameBrightness > 0.09 {
                    consecutiveLowLightFrames = 0
                    isLowLightActive = false
                }
            } else {
                consecutiveLowLightFrames = 0
                isLowLightActive = false
            }

            if snapshot.isFacing {
                isCurrentlyFacing = true
                awayEnteredDate = nil
                awayStartDate = nil
                powerManager.restoreBrightnessIfNeeded(animated: true)
                if case .awayDeferred = status {
                    // Stay deferred until protection clears so warm-camera frames never flicker blue->green.
                } else {
                    powerManager.setPreventDisplaySleep(true)
                }
            } else {
                isCurrentlyFacing = false
                powerManager.setPreventDisplaySleep(false)
                if awayEnteredDate == nil {
                    awayEnteredDate = now
                    lastExternalCheckDate = .distantPast
                }
            }
        } else {
            consecutiveLowLightFrames = 0
            isLowLightActive = false
            isCurrentlyFacing = false
            awayEnteredDate = nil
            awayStartDate = nil
            powerManager.restoreBrightnessIfNeeded(animated: true)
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

        if (smartProtectionEnabled && pauseCameraDuringSmartProtection) || powerModePolicy == .batteryOnly || lowLightProtectionEnabled {
            if let reason = currentDeferReason(now: now, requirePostAwayInput: false) {
                if reason != .userInputActive {
                    userInputProtectionStartDate = nil
                }
                if shouldPauseCameraNow(for: reason, now: now) {
                    if !isCameraPausedForProtection {
                        enterProtectionCameraPause(reason: reason)
                    } else if status != .awayDeferred(reason) {
                        status = .awayDeferred(reason)
                    }
                    return
                } else {
                    awayStartDate = nil
                    powerManager.restoreBrightnessIfNeeded(animated: true)
                    powerManager.setPreventDisplaySleep(false)
                    if status != .awayDeferred(reason) {
                        status = .awayDeferred(reason)
                    }
                    return
                }
            } else {
                userInputProtectionStartDate = nil
                if isCameraPausedForProtection {
                    resumeFromProtectionCameraPause(now: now)
                    return
                } else if case .awayDeferred = status {
                    if isCurrentlyFacing {
                        powerManager.setPreventDisplaySleep(true)
                        status = .facing
                    } else {
                        updateCountdownIfAway()
                    }
                    return
                }
            }
        }

        if !isCurrentlyFacing {
            if now < cameraWarmupUntil {
                return
            }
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
        powerManager.restoreBrightnessIfNeeded(animated: true)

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

    private func enterProtectionCameraPause(reason: OrientationDeferReason) {
        isCameraPausedForProtection = true
        isCurrentlyFacing = false
        awayEnteredDate = nil
        awayStartDate = nil
        cameraWarmupUntil = .distantPast
        resetGestureHold()
        engine.stop()
        powerManager.restoreBrightnessIfNeeded(animated: true)
        powerManager.setPreventDisplaySleep(false)
        status = .awayDeferred(reason)
    }

    private func shouldPauseCameraNow(for reason: OrientationDeferReason, now: Date) -> Bool {
        guard reason.canPauseCamera else { return false }
        if reason == .onACPower { return true }
        guard pauseCameraDuringSmartProtection else { return false }

        if reason == .userInputActive {
            if userInputProtectionStartDate == nil {
                userInputProtectionStartDate = now
            }
            let delay = TimeInterval(max(0, cameraPauseDelaySeconds))
            return now.timeIntervalSince(userInputProtectionStartDate!) >= delay
        }

        userInputProtectionStartDate = nil
        return true
    }

    private func resumeFromProtectionCameraPause(now: Date) {
        isCameraPausedForProtection = false
        isCurrentlyFacing = false
        userInputProtectionStartDate = nil
        awayEnteredDate = nil
        awayStartDate = nil
        cameraWarmupUntil = now.addingTimeInterval(cameraWarmupDuration)
        pushEngineConfiguration()
        engine.start()
    }

    private func currentDeferReason(now: Date, requirePostAwayInput: Bool = true) -> OrientationDeferReason? {
        if now.timeIntervalSince(lastExternalCheckDate) >= externalCheckInterval {
            lastExternalCheckDate = now
            cachedIsOnBattery = SystemActivityMonitor.isOnBatteryPower()
            if smartProtectionEnabled {
                if SystemActivityMonitor.isScreenMirroring() {
                    cachedExternalDeferReason = .screenMirroring
                } else if !whitelistedBundleIDs.isEmpty,
                          let front = SystemActivityMonitor.frontmostAppInfo(),
                          whitelistedBundleIDs.contains(front.bundleID) {
                    cachedExternalDeferReason = .whitelistedApp(appName: front.name)
                } else if let holder = SystemActivityMonitor.externalDisplaySleepAssertionHolder() {
                    cachedExternalDeferReason = .externalAssertion(appName: holder.isEmpty ? nil : holder)
                } else {
                    cachedExternalDeferReason = nil
                }
            } else {
                cachedExternalDeferReason = nil
            }
        }

        if powerModePolicy == .batteryOnly && !cachedIsOnBattery {
            return .onACPower
        }

        if smartProtectionEnabled {
            if let cachedExternalDeferReason {
                return cachedExternalDeferReason
            }

            if SystemActivityMonitor.isAnyKeyOrMouseButtonHeld() {
                lastHeldInputDate = now
                return .userInputActive
            }

            let eventIdle = SystemActivityMonitor.secondsSinceLastUserInput()
            let heldIdle = now.timeIntervalSince(lastHeldInputDate)
            let idle = min(eventIdle, heldIdle)
            if idle < userInputGraceSeconds {
                if !requirePostAwayInput {
                    return .userInputActive
                }
                let lastInputDate = now.addingTimeInterval(-idle)
                if let entered = awayEnteredDate, lastInputDate > entered.addingTimeInterval(0.15) {
                    return .userInputActive
                }
            }
        }

        if lowLightProtectionEnabled && isLowLightActive {
            return .lowLight
        }

        return nil
    }

    private func updateCountdownIfAway() {
        guard isEnabled, !isScreenAsleep, !isScreenLocked, !isCameraPausedForProtection, orientationSleepEnabled, !isCurrentlyFacing else { return }
        guard !pendingGestureSleep, gestureHoldStartDate == nil else { return }
        guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized else { return }

        let now = Date()

        if let deferReason = currentDeferReason(now: now, requirePostAwayInput: !pauseCameraDuringSmartProtection) {
            awayStartDate = nil
            powerManager.restoreBrightnessIfNeeded(animated: true)
            status = .awayDeferred(deferReason)
            return
        }

        if awayStartDate == nil {
            awayStartDate = now
        }

        guard let start = awayStartDate else { return }
        let total = Double(max(1, awayTimeoutSeconds))
        let elapsed = max(0, now.timeIntervalSince(start))
        let remainingExact = max(0, total - elapsed)
        let remaining = max(0, Int(ceil(remainingExact)))
        let progress = max(0, min(1.0, 1.0 - (elapsed / total)))
        status = .away(remaining: remaining, progress: progress)

        if preDimEnabled {
            let lead = effectivePreDimLeadSeconds
            if remainingExact <= lead {
                powerManager.beginPreDim()
            } else {
                powerManager.restoreBrightnessIfNeeded(animated: true)
            }
        } else {
            powerManager.restoreBrightnessIfNeeded(animated: true)
        }

        if elapsed >= total {
            sleepNow(reason: .awayTimeout)
        }
    }
}
