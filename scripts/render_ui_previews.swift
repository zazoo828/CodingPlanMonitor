import SwiftUI
import AppKit

struct PreviewProvider: QuotaProvider {
    let id: String
    let displayName: String
    let quota: ProviderQuota
    func fetchQuota() async throws -> ProviderQuota { quota }
}

@main
struct RenderPreviews {
    @MainActor
    static func main() async {
        _ = NSApplication.shared
        let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "docs/phase3/screenshots"
        try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
        let t = Date(timeIntervalSince1970: 1_798_259_529)
        let glm = ProviderQuota(providerID: "glm", planName: "pro", dimensions: [
            QuotaDimension(id: "glm.five_hour", name: "5 小时窗口", kind: .fiveHour, unit: "credits", total: 12000, used: 423, remaining: 11576, remainingPercent: 97.3, usedPercent: 3, resetAt: Date(timeIntervalSince1970: 1_798_273_720)),
            QuotaDimension(id: "glm.weekly", name: "周窗口", kind: .weekly, unit: "credits", total: 60000, used: 6682, remaining: 53317, remainingPercent: 89.0, usedPercent: 11, resetAt: Date(timeIntervalSince1970: 1_798_773_676)),
        ], fetchedAt: t, status: .normal)
        let minimax = ProviderQuota(providerID: "minimax", planName: "M Plan", dimensions: [
            QuotaDimension(id: "minimax.five_hour", name: "5 小时窗口", kind: .fiveHour, unit: "percent", remainingPercent: 100, usedPercent: 0, resetAt: Date(timeIntervalSince1970: 1_798_276_927)),
            QuotaDimension(id: "minimax.weekly", name: "周窗口", kind: .weekly, unit: "percent", remainingPercent: 70, usedPercent: 30, resetAt: Date(timeIntervalSince1970: 1_798_689_829)),
        ], fetchedAt: t, status: .normal)
        let step = ProviderQuota(providerID: "stepfun", planName: "Token-Max-月付", dimensions: [
            QuotaDimension(id: "stepfun.subscription", name: "Step Plan 额度", kind: .monthly, unit: "credits", total: 20_000_000_000, used: 4_559_449_646, remaining: 15_440_550_354, remainingPercent: 77.20, usedPercent: 22.80, expiresAt: Date(timeIntervalSince1970: 1_800_179_139)),
        ], fetchedAt: t, status: .normal)

        let state = AppState(providers: [
            PreviewProvider(id: "glm", displayName: "智谱 GLM", quota: glm),
            PreviewProvider(id: "stepfun", displayName: "StepFun", quota: step),
            PreviewProvider(id: "minimax", displayName: "MiniMax", quota: minimax),
        ])
        await state.refresh()

        await render(DashboardContent(state: state).frame(width: 1300, height: 1100, alignment: .topLeading).background(QuotaTheme.background), to: "\(outDir)/dashboard.png")
        await render(MenuBarView(state: state), to: "\(outDir)/menubar.png")
        await snapshotHosting(SettingsView(settings: state.settings), size: NSSize(width: 600, height: 560), to: "\(outDir)/settings.png")
        print("done")
    }

    @MainActor
    static func snapshotHosting<V: View>(_ view: V, size: NSSize, to path: String) {
        let host = NSHostingView(rootView: view)
        host.appearance = NSAppearance(named: .darkAqua)
        host.frame = NSRect(origin: .zero, size: size)
        host.layoutSubtreeIfNeeded()
        host.displayIfNeeded()
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { print("no rep"); return }
        host.cacheDisplay(in: host.bounds, to: rep)
        guard let png = rep.representation(using: .png, properties: [:]) else { print("no png"); return }
        try? png.write(to: URL(fileURLWithPath: path))
        print("wrote", path)
    }

    @MainActor
    static func render<V: View>(_ view: V, to path: String) async {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        guard let image = renderer.nsImage else { print("no image for \(path)"); return }
        guard let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff), let png = rep.representation(using: .png, properties: [:]) else { print("no png"); return }
        try? png.write(to: URL(fileURLWithPath: path))
        print("wrote", path)
    }
}
