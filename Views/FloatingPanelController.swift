import AppKit
import SwiftUI

/// Shows the Dashboard / Settings in NSPanels that can join the current
/// full-screen Space of another app.
///
/// A plain SwiftUI `Window` cannot do that: opening one while another app is
/// full screen switches the user to another Space (and previously broke
/// Ctrl+←/→ and the auto-hidden menu bar). A nonactivating NSPanel with
/// `.fullScreenAuxiliary` can appear over the full-screen Space instead.
@MainActor
final class FloatingPanelController {
    static let shared = FloatingPanelController()

    private var dashboardPanel: NSPanel?
    private var settingsPanel: NSPanel?

    func showDashboard(state: AppState) {
        if dashboardPanel == nil {
            dashboardPanel = makePanel(
                title: "Coding Plan Monitor — Dashboard",
                content: DashboardView(state: state),
                size: NSSize(width: 1000, height: 700)
            )
        }
        present(dashboardPanel)
    }

    func showSettings(state: AppState) {
        if settingsPanel == nil {
            settingsPanel = makePanel(
                title: "Coding Plan Monitor — 设置",
                content: SettingsView(state: state),
                size: NSSize(width: 600, height: 430)
            )
        }
        present(settingsPanel)
    }

    private func makePanel<Content: View>(title: String, content: Content, size: NSSize) -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.title = title
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.contentView = NSHostingView(rootView: content)
        panel.center()
        return panel
    }

    private func present(_ panel: NSPanel?) {
        guard let panel else { return }
        NSApp.activate(ignoringOtherApps: false)
        panel.orderFrontRegardless()
        panel.makeKey()
    }
}
