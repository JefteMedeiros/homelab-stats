import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var monitor: HealthMonitor!
    private var panel: DesktopPanel!

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let host = UserDefaults.standard.string(forKey: "host"),
              let script = Bundle.main.url(forResource: "collect", withExtension: "py") else {
            NSLog("Homelab Widget isn't set up. Run install.sh again.")
            NSApp.terminate(nil)
            return
        }
        monitor = HealthMonitor(connection: ServerConnection(host: host, script: script))
        showWidget()
        monitor.start()
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(refresh), name: NSWorkspace.didWakeNotification, object: nil)
    }

    private func showWidget() {
        let view = WidgetHostingView(rootView: WidgetView(monitor: monitor))
        view.makeMenu = { [unowned self] in makeMenu() }
        panel = DesktopPanel(content: view)

        if !panel.setFrameUsingName("widget"), let area = NSScreen.main?.visibleFrame {
            panel.setFrameTopLeftPoint(CGPoint(x: area.minX, y: area.maxY))
            if let spot = WidgetGrid.snap(panel.frame, to: AppleWidgets.frames(), in: area) {
                panel.setFrameOrigin(spot)
            }
        }
        panel.setFrameAutosaveName("widget")
        panel.orderFrontRegardless()
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        let status = monitor.errorMessage ?? "Connected to \(monitor.name)"
        menu.addItem(withTitle: status, action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Refresh Now", action: #selector(refresh), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Homelab Widget", action: #selector(quit), keyEquivalent: "").target = self
        return menu
    }

    @objc private func refresh() { monitor.start() }

    @objc private func quit() { NSApp.terminate(nil) }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    // NSApplication doesn't own its delegate, so keep it alive while the app runs.
    withExtendedLifetime(delegate) { app.run() }
}
