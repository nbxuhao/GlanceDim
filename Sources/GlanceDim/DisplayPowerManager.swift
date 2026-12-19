import CoreGraphics
import Darwin
import Foundation
import IOKit.pwr_mgt

@MainActor
final class DisplayPowerManager {
    private typealias GetBrightnessFn = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetBrightnessFn = @convention(c) (CGDirectDisplayID, Float) -> Int32
    private typealias LockScreenFn = @convention(c) () -> Void

    private var assertionID: IOPMAssertionID = 0
    private var isPreventingSleep = false

    private var displayServicesHandle: UnsafeMutableRawPointer?
    private var getBrightnessFn: GetBrightnessFn?
    private var setBrightnessFn: SetBrightnessFn?

    private var loginHandle: UnsafeMutableRawPointer?
    private var lockScreenFn: LockScreenFn?

    private var isPreDimmed = false
    private var savedBuiltinBrightness: [CGDirectDisplayID: Float] = [:]
    private var hasExternalGammaDim = false
    private var currentDimProgress: Double = 0
    private var dimTimer: Timer?
    private var restoreTimer: Timer?

    init() {
        if let dsHandle = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY) {
            displayServicesHandle = dsHandle
            if let getSym = dlsym(dsHandle, "DisplayServicesGetBrightness") {
                getBrightnessFn = unsafeBitCast(getSym, to: GetBrightnessFn.self)
            }
            if let setSym = dlsym(dsHandle, "DisplayServicesSetBrightness") {
                setBrightnessFn = unsafeBitCast(setSym, to: SetBrightnessFn.self)
            }
        }

        if let lgHandle = dlopen("/System/Library/PrivateFrameworks/login.framework/Versions/Current/login", RTLD_LAZY) {
            loginHandle = lgHandle
            if let lockSym = dlsym(lgHandle, "SACLockScreenImmediate") {
                lockScreenFn = unsafeBitCast(lockSym, to: LockScreenFn.self)
            }
        }
    }

    func setPreventDisplaySleep(_ prevent: Bool) {
        if prevent == isPreventingSleep {
            return
        }

        if prevent {
            var newAssertionID: IOPMAssertionID = 0
            let reason = "GlanceDim: User is looking at the display" as CFString
            let type = "PreventUserIdleDisplaySleep" as CFString
            let result = IOPMAssertionCreateWithName(
                type,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                reason,
                &newAssertionID
            )
            if result == kIOReturnSuccess {
                assertionID = newAssertionID
                isPreventingSleep = true
            }
        } else {
            releaseAssertion()
        }
    }

    // MARK: - Native-Style Pre-Dim (50% brightness, hold until sleep)

    func beginPreDim() {
        if isPreDimmed && dimTimer == nil && restoreTimer == nil && currentDimProgress >= 0.999 {
            return
        }
        if dimTimer != nil {
            return
        }

        stopFadeTimers()
        if !isPreDimmed {
            captureCurrentBrightness()
            isPreDimmed = true
        }

        let startProgress = currentDimProgress
        let duration: TimeInterval = 0.85
        let startTime = ProcessInfo.processInfo.systemUptime

        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let elapsed = ProcessInfo.processInfo.systemUptime - startTime
                let rawT = min(1.0, max(0.0, elapsed / duration))
                let eased = 0.5 - 0.5 * cos(rawT * .pi)
                let p = startProgress + (1.0 - startProgress) * eased

                if rawT >= 1.0 || p >= 0.999 {
                    self.stopFadeTimers()
                    self.currentDimProgress = 1.0
                    self.applyDimProgress(1.0)
                } else {
                    self.currentDimProgress = p
                    self.applyDimProgress(p)
                }
            }
        }
        self.dimTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func restoreBrightnessIfNeeded(animated: Bool) {
        guard isPreDimmed else { return }
        stopFadeTimers()

        if !animated || currentDimProgress <= 0.01 {
            restoreSavedValuesImmediately()
            return
        }

        let startProgress = currentDimProgress
        let duration: TimeInterval = 0.24
        let startTime = ProcessInfo.processInfo.systemUptime

        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let elapsed = ProcessInfo.processInfo.systemUptime - startTime
                let rawT = min(1.0, max(0.0, elapsed / duration))
                let eased = 1.0 - pow(1.0 - rawT, 3.0)
                let p = startProgress * (1.0 - eased)

                if rawT >= 1.0 || p <= 0.002 {
                    self.stopFadeTimers()
                    self.restoreSavedValuesImmediately()
                } else {
                    self.currentDimProgress = p
                    self.applyDimProgress(p)
                }
            }
        }
        self.restoreTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func captureCurrentBrightness() {
        savedBuiltinBrightness.removeAll()
        guard let getBrightnessFn else { return }

        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return }
        var displays = Array<CGDirectDisplayID>(repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &displays, &count) == .success else { return }

        for id in displays.prefix(Int(count)) where CGDisplayIsBuiltin(id) != 0 {
            var current: Float = 0
            if getBrightnessFn(id, &current) == 0 && current > 0.02 {
                savedBuiltinBrightness[id] = current
            }
        }
    }

    private func applyDimProgress(_ p: Double) {
        if let setBrightnessFn {
            for (id, original) in savedBuiltinBrightness {
                let floorVal = min(original, 0.05)
                let target = max(floorVal, original * Float(1.0 - 0.50 * p))
                _ = setBrightnessFn(id, target)
            }
        }

        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return }
        var displays = Array<CGDirectDisplayID>(repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &displays, &count) == .success else { return }

        let maxVal = CGGammaValue(max(0.45, 1.0 - 0.45 * p))
        for id in displays.prefix(Int(count)) where CGDisplayIsBuiltin(id) == 0 {
            CGSetDisplayTransferByFormula(id, 0, maxVal, 1.0, 0, maxVal, 1.0, 0, maxVal, 1.0)
            hasExternalGammaDim = true
        }
    }

    private func restoreSavedValuesImmediately() {
        if let setBrightnessFn {
            for (id, original) in savedBuiltinBrightness {
                _ = setBrightnessFn(id, original)
            }
        }
        if hasExternalGammaDim {
            CGDisplayRestoreColorSyncSettings()
        }
        isPreDimmed = false
        currentDimProgress = 0
        savedBuiltinBrightness.removeAll()
        hasExternalGammaDim = false
    }

    private func stopFadeTimers() {
        dimTimer?.invalidate()
        dimTimer = nil
        restoreTimer?.invalidate()
        restoreTimer = nil
    }

    // MARK: - Sleep & Lock

    func sleepDisplayNow(lockScreen: Bool = false) {
        releaseAssertion()
        if lockScreen {
            lockScreenFn?()
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(150))
                self?.runDisplaySleepCommand()
            }
        } else {
            runDisplaySleepCommand()
        }
    }

    private func runDisplaySleepCommand() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        process.arguments = ["displaysleepnow"]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            // Silently ignore if pmset cannot be launched.
        }
    }

    func cleanup() {
        stopFadeTimers()
        restoreBrightnessIfNeeded(animated: false)
        releaseAssertion()
        if let displayServicesHandle {
            dlclose(displayServicesHandle)
            self.displayServicesHandle = nil
        }
        if let loginHandle {
            dlclose(loginHandle)
            self.loginHandle = nil
        }
    }

    private func releaseAssertion() {
        if assertionID != 0 {
            IOPMAssertionRelease(assertionID)
            assertionID = 0
        }
        isPreventingSleep = false
    }
}
