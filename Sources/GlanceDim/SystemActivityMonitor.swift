import AppKit
import CoreGraphics
import Darwin
import Foundation
import IOKit.pwr_mgt

enum OrientationDeferReason: Equatable, Sendable {
    case userInputActive
    case externalAssertion(appName: String?)
    case screenMirroring
}

enum SystemActivityMonitor {
    static let userInputGraceInterval: TimeInterval = 2.0

    static func secondsSinceLastUserInput() -> TimeInterval {
        let anyInput = CGEventType(rawValue: ~0) ?? .null
        return CGEventSource.secondsSinceLastEventType(
            .combinedSessionState,
            eventType: anyInput
        )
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
