import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            headerSection

            generalSection

            orientationSection

            gestureSection

            privacySection
        }
        .padding(.top, 36)
        .padding(.horizontal, 20)
        .padding(.bottom, 20)
        .frame(width: 400)
        .onAppear {
            model.refreshLaunchAtLoginStatus()
        }
    }

    private var headerSection: some View {
        HStack(spacing: 12) {
            StatusRingView(status: model.status, size: 28, lineWidth: 3.0)

            VStack(alignment: .leading, spacing: 2) {
                Text("GazeGuard 设置")
                    .font(.system(size: 16, weight: .semibold))
                Text("精细调整朝向与手势识别参数")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(.horizontal, 4)
    }

    private var generalSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            settingsSectionHeader("通用")

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    settingsRowIcon("power.circle.fill")
                    Text("开机自动启动")
                        .font(.system(size: 13))
                    Spacer()
                    Toggle(
                        "",
                        isOn: Binding(
                            get: { model.launchAtLogin },
                            set: { model.setLaunchAtLogin($0) }
                        )
                    )
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.small)
                }

                if let note = model.launchAtLoginNote {
                    HStack(alignment: .center, spacing: 8) {
                        Text(note)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)

                        if model.launchAtLoginRequiresApproval {
                            Spacer(minLength: 4)
                            Button("打开登录项设置") {
                                model.openLoginItemsSettings()
                            }
                            .controlSize(.mini)
                            .liquidGlassButtonStyle()
                        }
                    }
                    .padding(.leading, 24)
                }
            }
            .padding(14)
            .recessedSurface(cornerRadius: 16)
        }
    }

    private var orientationSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            settingsSectionHeader("面向熄屏")

            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 8) {
                    settingsRowIcon("eye.fill")
                    Text("启用面向熄屏")
                        .font(.system(size: 13))
                    Spacer()
                    Toggle("", isOn: $model.orientationSleepEnabled)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .controlSize(.small)
                }

                settingsRowHairline

                LiquidGlassDurationControl(
                    icon: "timer",
                    title: "未面向熄屏时长",
                    titleFontSize: 13,
                    value: Binding(
                        get: { Double(model.awayTimeoutSeconds) },
                        set: { model.awayTimeoutSeconds = Int($0.rounded()) }
                    ),
                    sliderRange: Double(AppModel.awaySliderRange.lowerBound)...Double(AppModel.awaySliderRange.upperBound),
                    inputRange: Double(AppModel.awayInputRange.lowerBound)...Double(AppModel.awayInputRange.upperBound),
                    step: 1,
                    isInteger: true
                )
                .opacity(model.orientationSleepEnabled ? 1 : 0.45)
                .disabled(!model.orientationSleepEnabled)

                settingsRowHairline

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        settingsRowIcon("scope")
                        Text("朝向灵敏度")
                            .font(.system(size: 13))
                        Spacer()
                        Text(model.sensitivity.description)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    LiquidGlassSegmentedControl(
                        options: OrientationSensitivity.allCases,
                        selection: $model.sensitivity,
                        label: { $0.displayName }
                    )
                }
                .opacity(model.orientationSleepEnabled ? 1 : 0.45)
                .disabled(!model.orientationSleepEnabled)
            }
            .padding(14)
            .recessedSurface(cornerRadius: 16)
        }
    }

    private var gestureSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            settingsSectionHeader("手势熄屏")

            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 8) {
                    settingsRowIcon("hand.raised.fill")
                    Text("启用手势熄屏")
                        .font(.system(size: 13))
                    Spacer()
                    Toggle("", isOn: $model.gestureEnabled)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .controlSize(.small)
                }

                settingsRowHairline

                HStack(spacing: 8) {
                    settingsRowIcon("sparkles")
                    Text("触发手势")
                        .font(.system(size: 13))
                    Spacer()
                    LiquidGlassMenuPicker(
                        options: SleepGesture.allCases,
                        selection: $model.selectedGesture,
                        label: { $0.displayName }
                    )
                }
                .opacity(model.gestureEnabled ? 1 : 0.45)
                .disabled(!model.gestureEnabled)

                settingsRowHairline

                LiquidGlassDurationControl(
                    icon: "hourglass",
                    title: "手势触发时间",
                    titleFontSize: 13,
                    value: $model.gestureHoldDuration,
                    sliderRange: AppModel.gestureDurationRange,
                    inputRange: AppModel.gestureDurationRange,
                    step: 0.1,
                    isInteger: false
                )
                .opacity(model.gestureEnabled ? 1 : 0.45)
                .disabled(!model.gestureEnabled)

                settingsRowHairline

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        settingsRowIcon("slider.horizontal.3")
                        Text("手势灵敏度")
                            .font(.system(size: 13))
                        Spacer()
                        Text(model.gestureSensitivity.description)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    LiquidGlassSegmentedControl(
                        options: GestureSensitivity.allCases,
                        selection: $model.gestureSensitivity,
                        label: { $0.displayName }
                    )
                }
                .opacity(model.gestureEnabled ? 1 : 0.45)
                .disabled(!model.gestureEnabled)
            }
            .padding(14)
            .recessedSurface(cornerRadius: 16)
        }
    }

    private var privacySection: some View {
        VStack(alignment: .leading, spacing: 6) {
            settingsSectionHeader("隐私与权限")

            HStack(alignment: .center, spacing: 12) {
                settingsRowIcon("lock.shield.fill")

                Text("所有朝向与手势识别均在本地实时完成，不会录制或上传任何画面。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 8)

                Button("摄像头权限设置") {
                    model.openCameraSettings()
                }
                .controlSize(.small)
                .liquidGlassButtonStyle()
            }
            .padding(14)
            .recessedSurface(cornerRadius: 16)
        }
    }
}
