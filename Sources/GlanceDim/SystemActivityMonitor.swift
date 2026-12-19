import AppKit
import CoreGraphics
import Darwin
import Foundation
import IOKit.ps
import IOKit.pwr_mgt

enum OrientationDeferReason: Equatable, Sendable {
    case userInputActive
    case externalAssertion(appName: String?)
    case screenMirroring
    case whitelistedApp(appName: String)
    case onACPower
    case lowLight

    var canPauseCamera: Bool {
        switch self {
        case .lowLight:
            return false
        case .userInputActive, .externalAssertion, .screenMirroring, .whitelistedApp, .onACPower:
            return true
        }
    }
}

enum PowerModePolicy: String, CaseIterable, Identifiable, Sendable {
    case always
    case batteryOnly

    var id: String { rawValue }
}

enum PreDimTimingMode: String, CaseIterable, Identifiable, Sendable {
    case macOSNative
    case custom

    var id: String { rawValue }
}

enum SystemActivityMonitor {
    static let userInputGraceInterval: TimeInterval = 1.0

    static func isOnBatteryPower() -> Bool {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let type = IOPSGetProvidingPowerSourceType(blob)?.takeUnretainedValue() as String? else {
            return false
        }
        return type == (kIOPSBatteryPowerValue as String)
    }

    @MainActor
    static func frontmostAppInfo() -> (bundleID: String, name: String)? {
        guard let app = NSWorkspace.shared.frontmostApplication,
              let bundleID = app.bundleIdentifier,
              !bundleID.isEmpty,
              bundleID != Bundle.main.bundleIdentifier else {
            return nil
        }
        let name = app.localizedName?.trimmingCharacters(in: .whitespacesAndNewlines)
        return (bundleID, (name?.isEmpty == false ? name! : bundleID))
    }

    @MainActor
    static func runningRegularApps() -> [(bundleID: String, name: String)] {
        let selfID = Bundle.main.bundleIdentifier
        var seen = Set<String>()
        var result: [(bundleID: String, name: String)] = []
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            guard let bundleID = app.bundleIdentifier,
                  !bundleID.isEmpty,
                  bundleID != selfID,
                  !seen.contains(bundleID) else {
                continue
            }
            seen.insert(bundleID)
            let name = app.localizedName?.trimmingCharacters(in: .whitespacesAndNewlines)
            result.append((bundleID, (name?.isEmpty == false ? name! : bundleID)))
        }
        return result.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    static func secondsSinceLastUserInput() -> TimeInterval {
        let anyInput = CGEventType(rawValue: ~0) ?? .null
        return CGEventSource.secondsSinceLastEventType(
            .combinedSessionState,
            eventType: anyInput
        )
    }

    static func isAnyKeyOrMouseButtonHeld() -> Bool {
        if NSEvent.pressedMouseButtons != 0 {
            return true
        }
        let activeModifiers: NSEvent.ModifierFlags = [.command, .shift, .option, .control]
        if !NSEvent.modifierFlags.intersection(activeModifiers).isEmpty {
            return true
        }
        // Exclude kVK_CapsLock (57), which is a latching toggle rather than a momentary press.
        for code: CGKeyCode in 0..<128 where code != 57 {
            if CGEventSource.keyState(.combinedSessionState, key: code) {
                return true
            }
        }
        return false
    }

    static func isScreenMirroring() -> Bool {
        var displayCount: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &displayCount) == .success,
              displayCount > 0 else {
            return false
        }

        var displays = Array<CGDirectDisplayID>(repeating: 0, count: Int(displayCount))
        guard CGGetActiveDisplayList(displayCount, &displays, &displayCount) == .success else {
            return false
        }

        for displayID in displays.prefix(Int(displayCount)) {
            if CGDisplayIsInMirrorSet(displayID) != 0 {
                return true
            }
        }
        return false
    }

    /// Returns non-nil when another process holds a display-sleep prevention assertion.
    /// Empty string means an assertion is active without a readable process/app name.
    @MainActor
    static func externalDisplaySleepAssertionHolder() -> String? {
        var unmanagedAssertions: Unmanaged<CFDictionary>?
        let status = IOPMCopyAssertionsByProcess(&unmanagedAssertions)
        guard status == kIOReturnSuccess,
              let assertionsByPID = unmanagedAssertions?.takeRetainedValue() as? [NSNumber: [[String: Any]]] else {
            return nil
        }

        let selfPID = ProcessInfo.processInfo.processIdentifier
        let displayAssertionTypes: Set<String> = [
            "PreventUserIdleDisplaySleep",
            "NoDisplaySleepAssertion"
        ]

        for (pidNumber, assertions) in assertionsByPID {
            let pid = pid_t(pidNumber.int32Value)
            if pid == selfPID {
                continue
            }

            for assertion in assertions {
                guard let assertType = assertion["AssertType"] as? String,
                      displayAssertionTypes.contains(assertType) else {
                    continue
                }

                if let level = assertion["AssertLevel"] as? Int, level == 0 {
                    continue
                }

                if let appName = NSRunningApplication(processIdentifier: pid)?.localizedName,
                   !appName.isEmpty {
                    return appName
                }
                if let processName = assertion["Process Name"] as? String,
                   !processName.isEmpty {
                    return processName
                }
                if let fallbackName = Self.processName(for: pid) {
                    return fallbackName
                }
                return ""
            }
        }

        return nil
    }

    private static func processName(for pid: pid_t) -> String? {
        var buffer = Array<CChar>(repeating: 0, count: 256)
        let length = proc_name(pid, &buffer, UInt32(buffer.count))
        guard length > 0 else { return nil }
        let bytes = buffer.prefix(Int(length)).map { UInt8(bitPattern: $0) }
        let name = String(decoding: bytes, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }
}
