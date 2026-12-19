import AppKit

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var model: AppModel?
    private var statusBarController: StatusBarController?

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let appModel = AppModel()
        self.model = appModel
        self.statusBarController = StatusBarController(model: appModel)
    }

    func applicationWillTerminate(_ notification: Notification) {
        statusBarController?.cleanup()
        model?.cleanup()
    }
}
