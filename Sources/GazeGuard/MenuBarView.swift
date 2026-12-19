import AppKit
import SwiftUI

struct MenuBarView: View {
    @ObservedObject var model: AppModel
    var onSizeChange: ((CGSize) -> Void)? = nil
    var onOpenSettings: (() -> Void)? = nil
    var onDismiss: (() -> Void)? = nil

    var body: some View {
        ZStack {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {
                    onDismiss?()
                }

            VStack(alignment: .leading, spacing: 12) {
                headerBar

                if model.status == .permissionDenied {
                    permissionBanner
                }

                heroStatusModule

                commonSettingsCard

                bottomActionBar
            }
            .padding(15)
            .frame(width: MenuBarPanelMetrics.cardWidth)
            .liquidGlassWindow(cornerRadius: 24)
            .shadow(color: .black.opacity(0.22), radius: 16, x: 0, y: 8)
            .padding(.top, MenuBarPanelMetrics.shadowTop)
            .padding(.horizontal, MenuBarPanelMetrics.shadowHorizontal)
            .padding(.bottom, MenuBarPanelMetrics.shadowBottom)
        }
        .fixedSize()
        .background(
            GeometryReader { proxy in
                Color.clear
                    .onAppear {
                        onSizeChange?(proxy.size)
                    }
                    .onChange(of: proxy.size) { _, newSize in
                        onSizeChange?(newSize)
                    }
            }
        )
        .animation(.snappy(duration: 0.22), value: model.orientationSleepEnabled)
        .animation(.snappy(duration: 0.22), value: model.gestureEnabled)
        .animation(.snappy(duration: 0.22), value: model.status == .permissionDenied)
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(spacing: 8) {
            Text("GazeGuard")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.primary)

            statusBadgePill

            Spacer()

            Toggle("", isOn: $model.isEnabled)
                .toggleStyle(.switch)
                .labelsHidden()
                .controlSize(.small)
        }
        .padding(.horizontal, 2)
    }

    private var statusBadgePill: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(statusAccentColor)
                .frame(width: 6, height: 6)
            Text(statusBadgeText)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.primary.opacity(0.9))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .liquidGlassCapsule(tint: statusBadgeTint)
    }

    // MARK: - Permission Banner

    private var permissionBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("需要摄像头访问权限", systemImage: "exclamationmark.triangle.fill")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(.orange)

            Text("请在系统设置中允许 GazeGuard 使用摄像头。")
                .font(.caption)
                .foregroundStyle(.secondary)

            Button("前往系统设置") {
                model.openCameraSettings()
            }
            .controlSize(.small)
            .liquidGlassButtonStyle()
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .recessedSurface(tint: .orange, cornerRadius: 16)
    }

    // MARK: - Hero Status Module

    private var heroStatusModule: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 13) {
                StatusRingView(status: model.status, size: 40, lineWidth: 3.8)

                VStack(alignment: .leading, spacing: 3) {
                    Text(statusHeadline)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.primary)
                        .monospacedDigit()

                    Text(statusSubtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)
            }

            if isGestureActive {
                CapsuleProgressBar(
                    progress: model.gestureHoldProgress,
                    tint: GazeGuardTheme.amberYellow
                )
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .recessedSurface(tint: statusSurfaceTint, cornerRadius: 18)
    }

    // MARK: - Common Settings Card

    private var commonSettingsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                settingsRowIcon("eye.fill")
                Text("面向熄屏")
                    .font(.system(size: 12.5))
                Spacer()
                Toggle("", isOn: $model.orientationSleepEnabled)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.small)
            }

            if model.orientationSleepEnabled {
                LiquidGlassDurationControl(
                    icon: "timer",
                    title: "熄屏时长",
                    titleSecondary: true,
                    titleFontSize: 12.5,
                    value: Binding(
                        get: { Double(model.awayTimeoutSeconds) },
                        set: { model.awayTimeoutSeconds = Int($0.rounded()) }
                    ),
                    sliderRange: Double(AppModel.awaySliderRange.lowerBound)...Double(AppModel.awaySliderRange.upperBound),
                    inputRange: Double(AppModel.awayInputRange.lowerBound)...Double(AppModel.awayInputRange.upperBound),
                    step: 1,
                    isInteger: true
                )
            }

            settingsRowHairline

            HStack(spacing: 8) {
                settingsRowIcon("hand.raised.fill")
                Text("手势熄屏")
                    .font(.system(size: 12.5))
                Spacer()
                Toggle("", isOn: $model.gestureEnabled)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.small)
            }

            if model.gestureEnabled {
                HStack(spacing: 8) {
                    settingsRowIcon("sparkles")
                    Text("触发手势")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                    Spacer()
                    LiquidGlassMenuPicker(
                        options: SleepGesture.allCases,
                        selection: $model.selectedGesture,
                        label: { $0.displayName }
                    )
                }
            }
        }
        .padding(12)
        .recessedSurface(cornerRadius: 16)
    }

    // MARK: - Bottom Action Bar

    private var bottomActionBar: some View {
        GlassGroup(spacing: 8) {
            HStack(spacing: 8) {
                Button {
                    model.sleepNow(reason: "手动触发熄屏")
                } label: {
                    Label("立即熄屏", systemImage: "moon.fill")
                        .font(.system(size: 12, weight: .medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 3)
                }
                .liquidGlassButtonStyle()

                Button {
                    onOpenSettings?()
                } label: {
                    Label("设置", systemImage: "gearshape.fill")
                        .font(.system(size: 12, weight: .medium))
                        .padding(.horizontal, 4)
                        .padding(.vertical, 3)
                }
                .liquidGlassButtonStyle()

                Button {
                    NSApplication.shared.terminate(nil)
                } label: {
                    Image(systemName: "power")
                        .font(.system(size: 12, weight: .medium))
                        .padding(.horizontal, 2)
                        .padding(.vertical, 3)
                }
                .help("退出 GazeGuard")
                .liquidGlassButtonStyle()
            }
        }
    }

    // MARK: - Status Presentation

    private var isGestureActive: Bool {
        if case .gestureHolding = model.status {
            return true
        }
        return model.gestureHoldProgress > 0
    }

    private var statusAccentColor: Color {
        switch model.status {
        case .facing:
            return .green
        case .away, .gestureHolding:
            return GazeGuardTheme.amberYellow
        case .gestureOnly:
            return .teal
        case .paused, .idle, .screenAsleep:
            return .secondary
        case .needsPermission:
            return .orange
        case .permissionDenied:
            return .red
        }
    }

    private var statusBadgeText: String {
        switch model.status {
        case .facing:
            return "面向中"
        case .away:
            return "倒计时"
        case .gestureHolding:
            return "手势中"
        case .gestureOnly:
            return "仅手势"
        case .idle:
            return "已关闭"
        case .paused:
            return "已暂停"
        case .screenAsleep:
            return "已休眠"
        case .needsPermission, .permissionDenied:
            return "需权限"
        }
    }

    private var statusBadgeTint: Color? {
        switch model.status {
        case .facing:
            return .green.opacity(0.24)
        case .away, .gestureHolding:
            return GazeGuardTheme.amberYellow.opacity(0.26)
        case .gestureOnly:
            return .teal.opacity(0.24)
        case .needsPermission:
            return .orange.opacity(0.22)
        case .permissionDenied:
            return .red.opacity(0.22)
        case .paused, .idle, .screenAsleep:
            return nil
        }
    }

    private var statusSurfaceTint: Color? {
        switch model.status {
        case .facing:
            return .green
        case .away, .gestureHolding:
            return GazeGuardTheme.amberYellow
        case .gestureOnly:
            return .teal
        case .permissionDenied:
            return .red
        case .needsPermission:
            return .orange
        case .paused, .idle, .screenAsleep:
            return nil
        }
    }

    private var statusHeadline: String {
        switch model.status {
        case .facing:
            return "面向屏幕 · 保持常亮"
        case .away(let remaining, _):
            return "未面向屏幕 · \(remaining) 秒后熄屏"
        case .gestureHolding(let remaining, _):
            return String(format: "手势确认中 · %.1f 秒", max(0, remaining))
        case .gestureOnly:
            return "仅手势检测中"
        case .idle:
            return "检测功能已全部关闭"
        case .paused:
            return "监测已暂停"
        case .screenAsleep:
            return "屏幕已休眠"
        case .needsPermission:
            return "等待摄像头权限…"
        case .permissionDenied:
            return "需要摄像头权限"
        }
    }

    private var statusSubtitle: String {
        if isGestureActive {
            return "保持当前手势以触发熄屏"
        }
        if let event = model.lastEventText {
            return "上次操作：\(event)"
        }
        switch model.status {
        case .facing:
            return "头部朝向正对屏幕，已阻止休眠"
        case .away:
            return "转回屏幕即可自动取消倒计时"
        case .gestureOnly:
            return "对着摄像头做出 \(model.selectedGesture.displayName) 熄屏"
        case .idle:
            return "开启「面向熄屏」或「手势熄屏」开始使用"
        case .paused:
            return "开启右上角开关以恢复检测"
        case .screenAsleep:
            return "唤醒屏幕后自动恢复检测"
        case .needsPermission:
            return "请在系统弹窗中点击允许"
        case .permissionDenied:
            return "授权后即可启用检测"
        case .gestureHolding:
            return "保持当前手势以触发熄屏"
        }
    }
}
