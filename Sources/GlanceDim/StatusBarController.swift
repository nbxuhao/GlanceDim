import AppKit
import Combine
import SwiftUI

private final class FloatingGlassPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class StatusBarController: NSObject, NSWindowDelegate {
    private let model: AppModel
    private let statusItem: NSStatusItem
    private let panel: FloatingGlassPanel
    private let hostingView: NSHostingView<MenuBarView>

    private var statusCancellable: AnyCancellable?
    private var languageCancellable: AnyCancellable?
    private var globalMouseMonitor: Any?
    private var localKeyMonitor: Any?
    private var settingsWindow: NSWindow?
    private var lastStatus: AppModel.Status
    private var recoveryTimer: Timer?
    private var lastCloseDate: Date = .distantPast
    private var currentPanelSize = CGSize(
        width: MenuBarPanelMetrics.cardWidth + MenuBarPanelMetrics.shadowHorizontal * 2,
        height: 360
    )

    init(model: AppModel) {
        self.model = model
        self.lastStatus = model.status
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        let initialSize = currentPanelSize
        let panel = FloatingGlassPanel(
            contentRect: NSRect(origin: .zero, size: initialSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        self.panel = panel

        let placeholderView = MenuBarView(
            model: model,
            onSizeChange: nil,
            onOpenSettings: nil,
            onDismiss: nil
        )
        self.hostingView = NSHostingView(rootView: placeholderView)
        self.hostingView.wantsLayer = true
        self.hostingView.layer?.backgroundColor = NSColor.clear.cgColor

        super.init()

        self.hostingView.rootView = MenuBarView(
            model: model,
            onSizeChange: { [weak self] newSize in
                self?.resizePanel(to: newSize)
            },
            onOpenSettings: { [weak self] in
                self?.openSettingsWindow()
            },
            onDismiss: { [weak self] in
                self?.closePanel()
            }
        )
        panel.contentView = self.hostingView
        panel.delegate = self

        if let button = statusItem.button {
            button.image = StatusRingRenderer.makeImage(for: model.status)
            button.imagePosition = .imageOnly
            button.target = self
            button.action = #selector(togglePopover(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.toolTip = "GlanceDim"
        }

        statusCancellable = model.$status
            .receive(on: RunLoop.main)
            .sink { [weak self] status in
                self?.handleStatusChange(status)
            }

        languageCancellable = model.$appLanguage
            .receive(on: RunLoop.main)
            .sink { [weak self] language in
                self?.settingsWindow?.title = L10n(lang: language.resolved).settingsTitle
            }
    }

    private func handleStatusChange(_ newStatus: AppModel.Status) {
        let previousStatus = lastStatus
        lastStatus = newStatus

        if newStatus == .facing {
            switch previousStatus {
            case .away(_, let progress):
                startRecoveryAnimation(fromProgress: progress, hadCenterDot: false)
            case .gestureHolding(_, let progress):
                startRecoveryAnimation(fromProgress: progress, hadCenterDot: true)
            default:
                if recoveryTimer == nil {
                    statusItem.button?.image = StatusRingRenderer.makeImage(for: .facing)
                }
            }
            return
        }

        stopRecoveryAnimation()
        statusItem.button?.image = StatusRingRenderer.makeImage(for: newStatus)
    }

    private func startRecoveryAnimation(fromProgress: Double, hadCenterDot: Bool) {
        stopRecoveryAnimation()

        let startTime = ProcessInfo.processInfo.systemUptime
        let duration: TimeInterval = 0.42

        statusItem.button?.image = StatusRingRenderer.makeRecoveryImage(
            fromProgress: fromProgress,
            hadCenterDot: hadCenterDot,
            fraction: 0
        )

        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let elapsed = ProcessInfo.processInfo.systemUptime - startTime
                let fraction = min(1.0, elapsed / duration)
                if fraction >= 1.0 {
                    self.stopRecoveryAnimation()
                    self.statusItem.button?.image = StatusRingRenderer.makeImage(for: .facing)
                } else {
                    self.statusItem.button?.image = StatusRingRenderer.makeRecoveryImage(
                        fromProgress: fromProgress,
                        hadCenterDot: hadCenterDot,
                        fraction: fraction
                    )
                }
            }
        }
        self.recoveryTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func stopRecoveryAnimation() {
        recoveryTimer?.invalidate()
        recoveryTimer = nil
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        if panel.isVisible {
            closePanel()
        } else if Date().timeIntervalSince(lastCloseDate) > 0.18 {
            showPanel()
        }
    }

    func showPanel() {
        let fittingSize = hostingView.fittingSize
        if fittingSize.width > 10 && fittingSize.height > 10 {
            currentPanelSize = fittingSize
        }

        positionPanel(size: currentPanelSize)
        panel.makeKeyAndOrderFront(nil)
        installEventMonitors()
    }

    func closePanel() {
        removeEventMonitors()
        if panel.isVisible {
            lastCloseDate = Date()
            panel.orderOut(nil)
        }
    }

    func windowDidResignKey(_ notification: Notification) {
        if (notification.object as? NSWindow) === panel {
            closePanel()
        }
    }

    func openSettingsWindow() {
        closePanel()

        if let existing = settingsWindow {
            existing.title = model.l10n.settingsTitle
            NSApp.activate(ignoringOtherApps: true)
            existing.makeKeyAndOrderFront(nil)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 540),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = model.l10n.settingsTitle
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false

        let hosting = NSHostingView(rootView: SettingsView(model: model))
        hosting.translatesAutoresizingMaskIntoConstraints = true
        hosting.autoresizingMask = [.width, .height]

        let fittingSize = hosting.fittingSize
        let contentSize = (fittingSize.width > 10 && fittingSize.height > 10)
            ? fittingSize
            : CGSize(width: 400, height: 540)
        hosting.frame = NSRect(origin: .zero, size: contentSize)

        if #available(macOS 26.0, *) {
            let glassView = NSGlassEffectView(frame: NSRect(origin: .zero, size: contentSize))
            glassView.style = .regular
            glassView.contentView = hosting
            window.contentView = glassView
        } else {
            let effectView = NSVisualEffectView(frame: NSRect(origin: .zero, size: contentSize))
            effectView.material = .hudWindow
            effectView.blendingMode = .behindWindow
            effectView.state = .active
            effectView.addSubview(hosting)
            window.contentView = effectView
        }

        window.setContentSize(contentSize)
        window.center()
        self.settingsWindow = window

        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func cleanup() {
        stopRecoveryAnimation()
        closePanel()
        settingsWindow?.close()
        settingsWindow = nil
        statusCancellable?.cancel()
        statusCancellable = nil
        languageCancellable?.cancel()
        languageCancellable = nil
        NSStatusBar.system.removeStatusItem(statusItem)
    }

    private func resizePanel(to size: CGSize) {
        guard size.width > 10, size.height > 10 else { return }
        let widthChanged = abs(size.width - currentPanelSize.width) > 0.5
        let heightChanged = abs(size.height - currentPanelSize.height) > 0.5
        guard widthChanged || heightChanged else { return }

        currentPanelSize = size
        guard panel.isVisible else { return }

        let currentFrame = panel.frame
        let newOriginY = currentFrame.maxY - size.height
        let newOriginX = currentFrame.midX - size.width / 2
        var newFrame = NSRect(origin: NSPoint(x: newOriginX, y: newOriginY), size: size)

        if let screen = panel.screen ?? statusItem.button?.window?.screen ?? NSScreen.main {
            newFrame.origin = clampedOrigin(for: newFrame.origin, size: size, in: screen.visibleFrame)
        }

        panel.setFrame(newFrame, display: true, animate: false)
    }

    private func positionPanel(size: CGSize) {
        var origin = NSPoint(x: 0, y: 0)

        if let button = statusItem.button,
           let buttonWindow = button.window {
            let buttonRectInWindow = button.convert(button.bounds, to: nil)
            let buttonRectOnScreen = buttonWindow.convertToScreen(buttonRectInWindow)

            origin.x = buttonRectOnScreen.midX - size.width / 2
            origin.y = buttonRectOnScreen.minY - 6 - size.height + MenuBarPanelMetrics.shadowTop

            if let screen = buttonWindow.screen ?? NSScreen.main {
                origin = clampedOrigin(for: origin, size: size, in: screen.visibleFrame)
            }
        }

        panel.setFrame(NSRect(origin: origin, size: size), display: true, animate: false)
    }

    private func clampedOrigin(for origin: NSPoint, size: CGSize, in visible: NSRect) -> NSPoint {
        let margin: CGFloat = 8
        let minX = visible.minX + margin - MenuBarPanelMetrics.shadowHorizontal
        let maxX = visible.maxX - margin - size.width + MenuBarPanelMetrics.shadowHorizontal
        let minY = visible.minY + margin - MenuBarPanelMetrics.shadowBottom
        return NSPoint(
            x: min(max(origin.x, minX), maxX),
            y: max(origin.y, minY)
        )
    }

    private func installEventMonitors() {
        removeEventMonitors()

        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] _ in
            Task { @MainActor in
                self?.closePanel()
            }
        }

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // Escape
                self?.closePanel()
                return nil
            }
            return event
        }
    }

    private func removeEventMonitors() {
        if let globalMouseMonitor {
            NSEvent.removeMonitor(globalMouseMonitor)
            self.globalMouseMonitor = nil
        }
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }
    }
}
