import AppKit
import SwiftUI

struct MenuBarView: View {
    @ObservedObject var model: AppModel
    var onSizeChange: ((CGSize) -> Void)? = nil
    var onOpenSettings: (() -> Void)? = nil
    var onDismiss: (() -> Void)? = nil

    private var t: L10n { model.l10n }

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
            Text(t.appName)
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
            Text(t.badgeText(for: model.status))
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.primary.opacity(0.9))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .liquidGlassCapsule(tint: statusBadgeTint)
        .animation(.easeInOut(duration: 0.34), value: statusVisualKey)
    }

    // MARK: - Permission Banner

    private var permissionBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(t.permissionBannerTitle, systemImage: "exclamationmark.triangle.fill")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(.orange)

            Text(t.permissionBannerBody)
                .font(.caption)
                .foregroundStyle(.secondary)

            Button(t.openSystemSettings) {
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
                    Text(t.statusHeadline(for: model.status))
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.primary)
                        .monospacedDigit()

                    Text(
                        t.statusSubtitle(
                            for: model.status,
                            isGestureActive: isGestureActive,
                            lastEvent: model.lastEvent,
                            selectedGesture: model.selectedGesture,
                            cameraPausedForProtection: model.isCameraPausedForProtection
                        )
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                }

                Spacer(minLength: 0)
            }

            if isGestureActive {
                CapsuleProgressBar(
                    progress: model.gestureHoldProgress,
                    tint: GlanceDimTheme.amberYellow
                )
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .recessedSurface(tint: statusSurfaceTint, cornerRadius: 18)
        .animation(.easeInOut(duration: 0.34), value: statusVisualKey)
    }

    // MARK: - Common Settings Card

    private var commonSettingsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                settingsRowIcon("eye.fill")
                Text(t.orientationSleep)
                    .font(.system(size: 12.5))
                Spacer()
                Toggle("", isOn: $model.orientationSleepEnabled)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.small)
            }

            settingsRowHairline

            HStack(spacing: 8) {
                settingsRowIcon("hand.raised.fill")
                Text(t.gestureSleep)
                    .font(.system(size: 12.5))
                Spacer()
                Toggle("", isOn: $model.gestureEnabled)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.small)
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
                    model.sleepNow(reason: .manual)
                } label: {
                    Label(t.sleepNow, systemImage: "moon.fill")
                        .font(.system(size: 12, weight: .medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 3)
                }
                .liquidGlassButtonStyle()

                Button {
                    onOpenSettings?()
                } label: {
                    Label(t.settings, systemImage: "gearshape.fill")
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
                .help(t.quitTooltip)
                .liquidGlassButtonStyle()
            }
        }
    }

    // MARK: - Status Colors

    private var statusVisualKey: Int {
        switch model.status {
        case .facing: return 0
        case .away: return 1
        case .gestureHolding: return 2
        case .awayDeferred: return 3
        case .gestureOnly: return 4
        case .paused, .idle, .screenAsleep, .screenLocked: return 5
        case .needsPermission: return 6
        case .permissionDenied: return 7
        }
    }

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
            return GlanceDimTheme.amberYellow
        case .awayDeferred:
            return .blue
        case .gestureOnly:
            return .teal
        case .paused, .idle, .screenAsleep, .screenLocked:
            return .secondary
        case .needsPermission:
            return .orange
        case .permissionDenied:
            return .red
        }
    }

    private var statusBadgeTint: Color? {
        switch model.status {
        case .facing:
            return .green.opacity(0.24)
        case .away, .gestureHolding:
            return GlanceDimTheme.amberYellow.opacity(0.26)
        case .awayDeferred:
            return .blue.opacity(0.24)
        case .gestureOnly:
            return .teal.opacity(0.24)
        case .needsPermission:
            return .orange.opacity(0.22)
        case .permissionDenied:
            return .red.opacity(0.22)
        case .paused, .idle, .screenAsleep, .screenLocked:
            return nil
        }
    }

    private var statusSurfaceTint: Color? {
        switch model.status {
        case .facing:
            return .green
        case .away, .gestureHolding:
            return GlanceDimTheme.amberYellow
        case .awayDeferred:
            return .blue
        case .gestureOnly:
            return .teal
        case .permissionDenied:
            return .red
        case .needsPermission:
            return .orange
        case .paused, .idle, .screenAsleep, .screenLocked:
            return nil
        }
    }
}
