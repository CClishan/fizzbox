import FizzBoxCore
import SwiftUI

public struct AppStrings: Sendable {
    public let language: AppLanguage

    public init(_ language: AppLanguage) {
        self.language = language
    }

    private var zh: Bool { language == .zhHans }

    public var usageTabTitle: String { zh ? "额度 & 用量" : "Usage" }
    public var controlsTabTitle: String { zh ? "方屏控制" : "Controls" }
    public var dashboardTitle: String { zh ? "额度 & 用量" : "Usage & Quota" }
    public var tasksLabel: String { zh ? "方屏" : "Tasks" }
    public var demoBadge: String { "DEMO" }
    public var overview: String { zh ? "总览" : "Overview" }
    public var languageHelp: String { zh ? "切换为英文" : "Switch to Chinese" }
    public var ringGridHelp: String { zh ? "切换到环形总览" : "Show ring overview" }
    public var compactListHelp: String { zh ? "切换到紧凑列表" : "Show compact list" }
    public var pinHelp: String { zh ? "固定面板" : "Pin panel" }
    public var unpinHelp: String { zh ? "取消固定面板" : "Unpin panel" }
    public var closeHelp: String { zh ? "关闭面板" : "Close panel" }
    public var primaryBadge: String { zh ? "主力" : "Primary" }
    public var balanceLabel: String { zh ? "账户余额" : "Account balance" }
    public var balanceShort: String { zh ? "余额" : "Balance" }
    public var localLabel: String { zh ? "本地" : "Local" }
    public var quotaLabel: String { zh ? "额度" : "Quota" }
    public var tokenOverview: String { zh ? "Token 总览" : "Token overview" }
    public var dayMetric: String { zh ? "1 天" : "1 day" }
    public var weekMetric: String { zh ? "1 周" : "1 week" }
    public var monthMetric: String { zh ? "1 月" : "1 month" }
    public var yearMetric: String { zh ? "1 年" : "1 year" }
    public var shareTitle: String { zh ? "来源占比" : "Share by reporting source" }
    public var activityTitle: String { zh ? "Token 活跃度" : "Token activity" }
    public var localTelemetry: String { zh ? "本地遥测" : "Local telemetry" }
    public var accountLabel: String { zh ? "账户" : "Account" }
    public var creditsLabel: String { zh ? "额度余额" : "Credits" }
    public var quotaResetLabel: String { zh ? "额度重置" : "Quota reset" }
    public var activeLabel: String { zh ? "生效中" : "Active" }
    public var costEstimate: String { zh ? "成本估算" : "Cost estimate" }
    public var days30: String { zh ? "30 天" : "30 days" }
    public var latestLabel: String { zh ? "最新" : "Latest" }
    public var estimatedLabel: String { zh ? "估算" : "Estimated" }
    public var refreshHelp: String { zh ? "刷新用量遥测" : "Refresh usage telemetry" }
    public var openControlsHelp: String { zh ? "打开方屏控制" : "Open controls" }
    public var scanning: String { zh ? "正在扫描本地用量…" : "Scanning local usage…" }
    public var activity7d: String { zh ? "7 天活跃" : "7d activity" }
    public var weeklyQuota: String { zh ? "每周额度" : "Weekly quota" }
    public var monthlyQuota: String { zh ? "每月额度" : "Monthly quota" }
    public var leftLabel: String { zh ? "剩余" : "left" }
    public var latestTokensLabel: String { zh ? "最新 Token" : "Latest tokens" }
    public var monthTokensLabel: String { zh ? "30 天 Token" : "30-day tokens" }
    public var totalTokensLabel: String { zh ? "总 Token" : "Total tokens" }
    public var gemini: String { "Gemini" }
    public var claudeGpt: String { "Claude/GPT" }
    public var soonLabel: String { zh ? "即将" : "soon" }

    public func sourcesCount(_ count: Int) -> String {
        zh ? "\(count) 个来源" : "\(count) sources"
    }

    public func updatedAt(_ time: String) -> String {
        zh ? "更新于 \(time)" : "Updated \(time)"
    }

    public func resetsIn(_ text: String) -> String {
        zh ? "重置于 \(text)" : "Resets \(text)"
    }

    public func usedPercentText(_ percent: Int) -> String {
        zh ? "已用 \(percent)%" : "\(percent)% used"
    }

    public func totalTokens(_ text: String) -> String {
        "\(text) Tokens"
    }

    public func heatmapMode(_ mode: HeatmapDisplayMode) -> String {
        guard zh else { return mode.rawValue }
        switch mode {
        case .daily: return "每日"
        case .weekly: return "每周"
        case .cumulative: return "累计"
        }
    }

    public func monthLabel(_ month: Int) -> String {
        if zh {
            return "\(max(1, min(12, month)))月"
        }
        let names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return names[max(0, min(11, month - 1))]
    }

    public func windowLabel(_ label: String) -> String {
        guard zh else { return label }
        switch label {
        case "Weekly": return "周"
        case "Monthly": return "月"
        case "Daily": return "日"
        case "30d": return "30 天"
        case "7d": return "7 天"
        default: return label
        }
    }

    public func quotaWindowTitle(_ label: String) -> String {
        zh ? "\(windowLabel(label)) 额度" : "\(label) quota"
    }

    public func quotaResetCount(_ text: String) -> String {
        guard zh else { return text }
        let parts = text.split(separator: " ")
        if parts.count == 2, parts[1] == "left", let count = Int(parts[0]) {
            return "剩余 \(count)"
        }
        return text
    }

    public func sourceShortName(_ provider: UsageProviderID) -> String {
        switch provider {
        case .antigravity: return "AGY"
        case .claudeCode: return "Claude"
        case .kimiCode: return "Kimi"
        default: return provider.shortName
        }
    }

    public func activityToday(_ tokens: String) -> String {
        zh ? "\(tokens) 今日" : "\(tokens) today"
    }

    public func activity30d(_ text: String) -> String {
        "\(text) 30d"
    }

    public func waiting(_ count: Int) -> String {
        zh ? "等你 \(count)" : "\(count) waiting"
    }

    public func subagentsRunning(_ count: Int) -> String {
        zh ? "子代理在跑 \(count)" : "\(count) subagents"
    }

    public func working(_ count: Int) -> String {
        zh ? "在跑 \(count)" : "\(count) working"
    }

    public var ready: String { zh ? "已就绪" : "Ready" }
    public var idle: String { zh ? "待机" : "Idle" }
    public var hideCubeHelp: String { zh ? "隐藏桌面方屏" : "Hide desktop display" }
    public var showCubeHelp: String { zh ? "显示桌面方屏" : "Show desktop display" }
    public var quickPreviewTitle: String { zh ? "快速预览状态" : "Quick preview" }
    public var snapToBottom: String { zh ? "吸回显示器底部" : "Snap to bottom" }
    public var demoMode: String { zh ? "Demo 模式" : "Demo mode" }
    public var bezelLabel: String { zh ? "表壳" : "Bezel" }
    public var statusPresetsLabel: String { zh ? "状态预览" : "Status presets" }
    public var expandAll: String { zh ? "展开全部" : "Expand all" }
    public var collapse: String { zh ? "收起" : "Collapse" }
    public var multiSessionShort: String { zh ? "多会话" : "Multi" }
    public var idleShort: String { zh ? "待机" : "Idle" }

    public func activeSessionsTitle(_ count: Int) -> String {
        zh ? "活跃会话 (\(count))" : "Active sessions (\(count))"
    }

    public var noActiveSessions: String {
        zh ? "当前没有运行中的 Agent，方屏显示待机画面" : "No agents running. The display is showing idle."
    }

    public var appearanceTitle: String { zh ? "外观与画面" : "Appearance" }
    public var usageOverlayLabel: String { zh ? "方屏用量视图" : "Display usage view" }
    public var workScreenLabel: String { zh ? "工作画面" : "Work screen" }
    public var indicatorLabel: String { zh ? "右侧动态图标" : "Indicator" }
    public var octopusPaletteLabel: String { zh ? "小章鱼配色" : "Octopus colors" }
    public var cloudPaletteLabel: String { zh ? "云朵配色" : "Cloud colors" }
    public var idleScreenLabel: String { zh ? "待机画面" : "Idle screen" }
    public var sizeLabel: String { zh ? "尺寸" : "Size" }
    public var fontStyleLabel: String { zh ? "字体" : "Font" }
    public var panelGlassLabel: String { zh ? "面板质感" : "Panel Glass" }
    public var windowLevelLabel: String { zh ? "窗口层级" : "Window level" }
    public var alertStyleLabel: String { zh ? "提醒风格" : "Alert style" }
    public var autoRotateLabel: String { zh ? "多会话自动轮播" : "Auto-rotate sessions" }
    public var snapEdgesLabel: String { zh ? "吸附屏幕边缘与底部居中" : "Snap to edges and bottom" }
    public var pixelGridLabel: String { zh ? "OLED 像素微网格纹理" : "OLED pixel grid texture" }
    public var connectionsTitle: String { zh ? "Agent 接入状态" : "Agent connections" }
    public var uninstall: String { zh ? "卸载" : "Uninstall" }
    public var install: String { zh ? "一键安装" : "Install" }
    public var phoneMirrorTitle: String { zh ? "手机 OLED 副屏" : "Phone OLED mirror" }
    public var openPhoneMirrorHelp: String { zh ? "打开手机副屏" : "Open phone mirror" }
    public var copied: String { zh ? "已复制" : "Copied" }
    public var copyLink: String { zh ? "复制链接" : "Copy link" }
    public var pairingCodeLabel: String { zh ? "配对码" : "Pairing code" }
    public var newPairingCode: String { zh ? "刷新配对码" : "New code" }
    public var phoneHint: String {
        zh ? "iPhone Safari 打开后添加到主屏幕即可常亮" : "Open in iPhone Safari and add to Home Screen for always-on"
    }
    public var onAccessibility: String { zh ? "已开启" : "On" }
    public var offAccessibility: String { zh ? "已关闭" : "Off" }

    public func portLabel(_ port: Int) -> String {
        zh ? "端口 \(port)" : "Port \(port)"
    }

    public var quitApp: String { zh ? "退出 FizzBox" : "Quit FizzBox" }

    public func checkUpdateLabel(version: String) -> String {
        zh ? "v\(version) · 检查更新" : "v\(version) · Check"
    }

    public var checkingUpdateLabel: String { zh ? "检查更新中…" : "Checking…" }

    public func upToDateLabel(version: String) -> String {
        zh ? "已是最新 v\(version)" : "Up to date"
    }

    public func updateAvailableLabel(version: String) -> String {
        zh ? "新版本 v\(version)" : "Update v\(version)"
    }

    public var retryUpdateLabel: String { zh ? "重试检查" : "Retry check" }

    public func updateAvailableHelp(version: String) -> String {
        zh ? "前往下载 FizzBox v\(version)" : "Open FizzBox v\(version) release"
    }

    public var checkUpdateHelp: String {
        zh ? "检查 GitHub 最新版本" : "Check GitHub for updates"
    }

    public func menuBarAttention(_ count: Int) -> String {
        zh ? "FizzBox，\(count) 项需要关注" : "FizzBox, \(count) need attention"
    }

    public func menuBarRunning(_ count: Int) -> String {
        zh ? "FizzBox，\(count) 项运行中" : "FizzBox, \(count) running"
    }

    public var previousSessionHelp: String { zh ? "上一会话" : "Previous session" }
    public var nextSessionHelp: String { zh ? "下一会话" : "Next session" }
    public var cycleDisplayHelp: String { zh ? "切换显示画面（全部 10 种）" : "Cycle display (all 10 screens)" }
    public var toggleUsageViewHelp: String { zh ? "切换额度/Token 视图" : "Toggle quota/token view" }
    public var openUsageDashboardHelp: String { zh ? "展开用量与额度面板" : "Open usage and quota dashboard" }
    public var cycleIndicatorHelp: String { zh ? "切换右侧动态图标" : "Cycle indicator" }
    public var focusAppHelp: String { zh ? "聚焦应用" : "Focus app" }
    public var quotaHeader: String { zh ? "额度" : "QUOTA" }
    public var tokensHeader: String { "TOKENS" }
}

public struct LanguageTogglePill: View {
    public var language: AppLanguage
    public var action: () -> Void

    public init(language: AppLanguage, action: @escaping () -> Void) {
        self.language = language
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 0) {
                segment("中", active: language == .zhHans)
                segment("EN", active: language == .en)
            }
            .padding(2)
            .background(
                Capsule()
                    .fill(Color.white.opacity(0.06))
                    .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 0.75))
            )
        }
        .buttonStyle(.plain)
    }

    private func segment(_ text: String, active: Bool) -> some View {
        Text(text)
            .font(.system(size: 8.5, weight: .bold, design: .rounded))
            .foregroundStyle(active ? Color.white : Color.white.opacity(0.42))
            .padding(.horizontal, 5)
            .padding(.vertical, 2.5)
            .background(Capsule().fill(Color.white.opacity(active ? 0.14 : 0.001)))
    }
}
