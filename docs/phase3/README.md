# Phase 3 UI 预览图

这些是用 SwiftUI `ImageRenderer` / `NSHostingView` 离屏渲染的 UI 预览（**示例数据，非实时额度**）。

| 文件 | 说明 |
|---|---|
| `screenshots/dashboard.png` | Dashboard：三家 Provider 卡片 + 历史图占位（1300×1100 预览，实际窗口带 ScrollView） |
| `screenshots/menubar.png` | 菜单栏弹出面板（深色 quota meter 风格，按参考图）：三家 -> 每窗口一行百分比 + 进度条；底部刷新时间 / 间隔 / 操作 |
| `screenshots/settings.png` | 设置窗口：刷新间隔、告警阈值 |

重新生成：

```bash
cd CodingPlanMonitor
swiftc -parse-as-library Models/*.swift Providers/*.swift Services/*.swift Storage/*.swift Views/*.swift \
  scripts/render_ui_previews.swift -o /tmp/render_ui_previews
/tmp/render_ui_previews docs/phase3/screenshots
```

`scripts/render_ui_previews.swift` 使用示例 `ProviderQuota` 构造 `AppState`，**不改真实数据**。
