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
    private var lastModeKey: Int
    private var currentRenderedState: RingVisualState
    private var transitionFromState: RingVisualState?
    private var transitionTargetStatus: AppModel.Status
    private var transitionStartTime: TimeInterval = 0
    private var transitionPulseEnabled: Bool = false
    private var transitionTimer: Timer?
    private var lastCloseDate: Date = .distantPast
    private var currentPanelSize = CGSize(
        width: MenuBarPanelMetrics.cardWidth + MenuBarPanelMetrics.shadowHorizontal * 2,
        height: 360
    )

    init(model: AppModel) {
        self.model = model
        self.lastModeKey = Self.modeKey(for: model.status)
        self.currentRenderedState = StatusRingRenderer.visualState(for: model.status)
        self.transitionTargetStatus = model.status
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

    private static func modeKey(for status: AppModel.Status) -> Int {
        switch status {
        case .facing: return 0
        case .away: return 1
        case .gestureHolding: return 2
        case .awayDeferred: return 3
        case .gestureOnly: return 4
        case .paused, .idle, .screenAsleep, .screenLocked: return 5
        case .needsPermission: return 6
        case .permissionDenied: return 7
        }
    }

    private func handleStatusChange(_ newStatus: AppModel.Status) {
        let newModeKey = Self.modeKey(for: newStatus)
        if newModeKey != lastModeKey {
            lastModeKey = newModeKey
            startTransition(to: newStatus, modeKey: newModeKey)
            return
        }

        if transitionTimer != nil {
            transitionTargetStatus = newStatus
            return
        }

        let targetState = StatusRingRenderer.visualState(for: newStatus)
        currentRenderedState = targetState
        statusItem.button?.image = StatusRingRenderer.makeImage(state: targetState)
    }

    private func startTransition(to newStatus: AppModel.Status, modeKey: Int) {
        let fromState = currentRenderedState
        stopTransitionAnimation()

        transitionFromState = fromState
        transitionTargetStatus = newStatus
        transitionStartTime = ProcessInfo.processInfo.systemUptime
        transitionPulseEnabled = (modeKey == 0 || modeKey == 3 || modeKey == 4)

        let duration: TimeInterval = 0.36
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let startState = self.transitionFromState else { return }
                let elapsed = ProcessInfo.processInfo.systemUptime - self.transitionStartTime
                let rawT = min(1.0, max(0.0, elapsed / duration))
                let eased = 1.0 - pow(1.0 - rawT, 3.0)
                let endState = StatusRingRenderer.visualState(for: self.transitionTargetStatus)

                if rawT >= 1.0 {
                    self.stopTransitionAnimation()
                    self.currentRenderedState = endState
                    self.statusItem.button?.image = StatusRingRenderer.makeImage(state: endState)
                } else {
                    let blended = StatusRingRenderer.interpolate(from: startState, to: endState, t: eased)
                    let radiusOffset: CGFloat = self.transitionPulseEnabled
                        ? CGFloat(sin(rawT * .pi) * 0.42)
                        : 0
                    self.currentRenderedState = blended
                    self.statusItem.button?.image = StatusRingRenderer.makeImage(
                        state: blended,
                        radiusOffset: radiusOffset
                    )
                }
            }
        }
        self.transitionTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func stopTransitionAnimation() {
        transitionTimer?.invalidate()
        transitionTimer = nil
        transitionFromState = nil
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
            existing.makeFirstResponder(nil)
            DispatchQueue.main.async { [weak existing] in
                existing?.makeFirstResponder(nil)
            }
            return
        }

        let contentSize = CGSize(width: 420, height: 540)
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: contentSize),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = model.l10n.settingsTitle
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.contentMinSize = NSSize(width: 400, height: 420)
        window.contentMaxSize = NSSize(width: 480, height: 920)

        let hosting = NSHostingView(rootView: SettingsView(model: model))
        hosting.translatesAutoresizingMaskIntoConstraints = true
        hosting.autoresizingMask = [.width, .height]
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
        window.makeFirstResponder(nil)
        DispatchQueue.main.async { [weak window] in
            window?.makeFirstResponder(nil)
        }
    }

    func cleanup() {
        stopTransitionAnimation()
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
