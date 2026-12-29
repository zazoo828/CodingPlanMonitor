import SwiftUI

/// Shared dark "quota meter" palette used by menu bar, dashboard and settings.
public enum QuotaTheme {
    public static let background = Color(red: 0.085, green: 0.085, blue: 0.095)
    public static let surface = Color(red: 0.12, green: 0.12, blue: 0.135)
    public static let elevated = Color(red: 0.17, green: 0.17, blue: 0.19)
    public static let border = Color.white.opacity(0.12)
    public static let textPrimary = Color.white
    public static let textSecondary = Color.white.opacity(0.55)
    public static let textTertiary = Color.white.opacity(0.4)
    public static let green = Color(red: 0.2, green: 0.8, blue: 0.4)
    public static let blue = Color(red: 0.35, green: 0.55, blue: 1.0)
    public static let orange = Color(red: 1.0, green: 0.62, blue: 0.25)
    public static let red = Color(red: 1.0, green: 0.27, blue: 0.23)
}
