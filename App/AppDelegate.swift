import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var windowObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Menu bar app: stay out of the Dock.
        NSApp.setActivationPolicy(.accessory)

        // SwiftUI's MenuBarExtra window is an NSStatusBarWindow. Without the
        // all-spaces / full-screen collection behaviors it stays on its original
        // Space and never appears while another app is in native full screen.
        configureMenuBarWindows()
        windowObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didBecomeKeyNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let window = note.object as? NSWindow else { return }
            self?.configureMenuBarWindow(window)
        }
        // The MenuBarExtra panel is created lazily by SwiftUI; re-scan shortly
        // after launch in case the window did not exist yet at this point.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            self?.configureMenuBarWindows()
        }
    }

    deinit {
        if let windowObserver {
            NotificationCenter.default.removeObserver(windowObserver)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    private func configureMenuBarWindows() {
        for window in NSApp.windows {
            configureMenuBarWindow(window)
        }
    }

    private func configureMenuBarWindow(_ window: NSWindow) {
        // SwiftUI's MenuBarExtra window is an NSStatusBarWindow (level 25) and
        // does not expose the nonactivatingPanel style bit. Leave the Dashboard
        // and Settings windows alone.
        guard window.styleMask.contains(.nonactivatingPanel) || window.level == .statusBar else { return }
        window.collectionBehavior.remove(.fullScreenPrimary)
        window.collectionBehavior.insert([.canJoinAllSpaces, .fullScreenAuxiliary])
    }
}
