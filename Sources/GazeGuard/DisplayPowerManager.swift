import Foundation
import IOKit.pwr_mgt

final class DisplayPowerManager {
    private var assertionID: IOPMAssertionID = 0
    private var isPreventingSleep = false

    deinit {
        cleanup()
    }

    func setPreventDisplaySleep(_ prevent: Bool) {
        if prevent == isPreventingSleep {
            return
        }

        if prevent {
            var newAssertionID: IOPMAssertionID = 0
            let reason = "GazeGuard: User is looking at the display" as CFString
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

    func sleepDisplayNow() {
        releaseAssertion()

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
        releaseAssertion()
    }

    private func releaseAssertion() {
        if assertionID != 0 {
            IOPMAssertionRelease(assertionID)
            assertionID = 0
        }
        isPreventingSleep = false
    }
}
