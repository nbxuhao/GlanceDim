import AppKit

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var model: AppModel?
    private var statusBarController: StatusBarController?
    private var appearanceObservation: NSKeyValueObservation?

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        appearanceObservation = NSApp.observe(\.effectiveAppearance, options: [.initial, .new]) { [weak self] _, _ in
            Task { @MainActor in
                self?.updateApplicationIcon()
            }
        }
        let appModel = AppModel()
        self.model = appModel
        self.statusBarController = StatusBarController(model: appModel)
    }

    func applicationWillTerminate(_ notification: Notification) {
        appearanceObservation?.invalidate()
        appearanceObservation = nil
        statusBarController?.cleanup()
        model?.cleanup()
    }

    private func updateApplicationIcon() {
        let isDark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let resourceName = isDark ? "AppIcon-Dark" : "AppIcon"
        let url = Bundle.main.url(forResource: resourceName, withExtension: "png")
            ?? Bundle.main.url(forResource: "AppIcon", withExtension: "png")
        guard let url, let image = NSImage(contentsOf: url) else { return }
        NSApp.applicationIconImage = image
    }
}
