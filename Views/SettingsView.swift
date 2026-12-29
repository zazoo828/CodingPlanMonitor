import SwiftUI

public struct SettingsView: View {
    @ObservedObject private var settings: AppSettings
    private let onIntervalChange: (() -> Void)?

    public init(settings: AppSettings, onIntervalChange: (() -> Void)? = nil) {
        self.settings = settings
        self.onIntervalChange = onIntervalChange
    }

    public init(state: AppState) {
        self.init(settings: state.settings) {
            state.restartScheduler()
        }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("设置")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(QuotaTheme.textPrimary)
                Spacer()
                Text("Coding Plan Monitor")
                    .font(.system(size: 11))
                    .foregroundStyle(QuotaTheme.textTertiary)
            }

            settingsCard("自动刷新") {
                HStack {
                    Text("刷新间隔").foregroundStyle(QuotaTheme.textPrimary)
                    Spacer()
                    Picker("刷新间隔", selection: $settings.refreshIntervalSeconds) {
                        ForEach([60.0, 300.0, 900.0, 1800.0, 3600.0], id: \.self) { seconds in
                            Text(Self.label(seconds)).tag(seconds)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 130)
                }
                Text("默认 5 分钟。应用启动、手动刷新、休眠恢复时也会刷新。")
                    .font(.caption)
                    .foregroundStyle(QuotaTheme.textSecondary)
            }

            settingsCard("额度告警阈值") {
                HStack {
                    Text("警告阈值").foregroundStyle(QuotaTheme.textPrimary)
                    Spacer()
                    Stepper(value: $settings.lowThresholdPercent, in: 1...99, step: 1) {
                        Text("\(Int(settings.lowThresholdPercent))%")
                            .foregroundStyle(QuotaTheme.textPrimary)
                            .frame(width: 44, alignment: .trailing)
                    }
                }
                HStack {
                    Text("严重警告阈值").foregroundStyle(QuotaTheme.textPrimary)
                    Spacer()
                    Stepper(value: $settings.criticalThresholdPercent, in: 0...99, step: 1) {
                        Text("\(Int(settings.criticalThresholdPercent))%")
                            .foregroundStyle(QuotaTheme.textPrimary)
                            .frame(width: 44, alignment: .trailing)
                    }
                }
            }

            settingsCard("凭据") {
                Text("API Key 存入 macOS Keychain，不会写入普通配置文件或日志。")
                    .font(.caption)
                    .foregroundStyle(QuotaTheme.textSecondary)
            }
        }
        .padding(24)
        .frame(width: 560, alignment: .leading)
        .background(QuotaTheme.background)
        .preferredColorScheme(.dark)
        .onChange(of: settings.refreshIntervalSeconds) { _, _ in
            onIntervalChange?()
        }
    }

    private func settingsCard<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(QuotaTheme.textSecondary)
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(QuotaTheme.surface))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(QuotaTheme.border, lineWidth: 1))
    }

    private static func label(_ seconds: Double) -> String {
        switch seconds {
        case 60: return "1 分钟"
        case 300: return "5 分钟"
        case 900: return "15 分钟"
        case 1800: return "30 分钟"
        case 3600: return "60 分钟"
        default: return "\(Int(seconds / 60)) 分钟"
        }
    }
}
