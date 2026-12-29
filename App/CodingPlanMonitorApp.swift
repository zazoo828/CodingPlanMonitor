import SwiftUI
import AppKit
import CodingPlanMonitorCore

@main
struct CodingPlanMonitorApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var state: AppState

    init() {
        let state = AppState.live()
        _state = StateObject(wrappedValue: state)
        Task { @MainActor in state.start() }
    }

    var body: some Scene {
        MenuBarExtra("Coding Plan Monitor", systemImage: "gauge") {
            MenuBarView(state: state)
        }
        .menuBarExtraStyle(.window)
    }
}
