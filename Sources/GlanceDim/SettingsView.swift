import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: AppModel

    private var t: L10n { model.l10n }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            headerSection
                .padding(.top, 34)
                .padding(.horizontal, 20)
                .padding(.bottom, 12)

            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(height: 0.5)

            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 16) {
                    generalSection

                    orientationSection

                    gestureSection

                    privacySection
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 22)
            }
            .scrollContentBackground(.hidden)
        }
        .frame(minWidth: 400, maxWidth: .infinity, minHeight: 420, maxHeight: .infinity)
        .onAppear {
            model.refreshLaunchAtLoginStatus()
            DispatchQueue.main.async {
                NSApp.keyWindow?.makeFirstResponder(nil)
            }
        }
    }

    private var headerSection: some View {
        HStack(spacing: 12) {
            StatusRingView(status: model.status, size: 28, lineWidth: 3.0)

            VStack(alignment: .leading, spacing: 2) {
                Text(t.settingsTitle)
                    .font(.system(size: 16, weight: .semibold))
                Text(t.settingsSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(.horizontal, 4)
    }

    private var generalSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            settingsSectionHeader(t.sectionGeneral)

            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 8) {
                    settingsRowIcon("globe")
                    Text(t.language)
                        .font(.system(size: 13))
                    Spacer()
                    LiquidGlassMenuPicker(
                        options: AppLanguage.allCases,
                        selection: $model.appLanguage,
                        label: { $0.displayName(in: t.lang) }
                    )
                }

                settingsRowHairline

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        settingsRowIcon("power.circle.fill")
                        Text(t.launchAtLogin)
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

                    if model.launchAtLoginState != .none {
                        HStack(alignment: .center, spacing: 8) {
                            Text(
                                model.launchAtLoginState == .requiresApproval
                                    ? t.loginItemApprovalNote
                                    : t.loginItemFailedNote
                            )
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)

                            if model.launchAtLoginState == .requiresApproval {
                                Spacer(minLength: 4)
                                Button(t.openLoginItems) {
                                    model.openLoginItemsSettings()
                                }
                                .controlSize(.mini)
                                .liquidGlassButtonStyle()
                            }
                        }
                        .padding(.leading, 24)
                    }
                }
            }
            .padding(14)
            .recessedSurface(cornerRadius: 16)
        }
    }

    private var orientationSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            settingsSectionHeader(t.sectionOrientation)

            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 8) {
                    settingsRowIcon("eye.fill")
                    Text(t.enableOrientationSleep)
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
                    title: t.awayTimeout,
                    titleFontSize: 13,
                    value: Binding(
                        get: { Double(model.awayTimeoutSeconds) },
                        set: { model.awayTimeoutSeconds = Int($0.rounded()) }
                    ),
                    sliderRange: Double(AppModel.awaySliderRange.lowerBound)...Double(AppModel.awaySliderRange.upperBound),
                    inputRange: Double(AppModel.awayInputRange.lowerBound)...Double(AppModel.awayInputRange.upperBound),
                    step: 1,
                    isInteger: true,
                    unit: t.secondsUnit
                )
                .opacity(model.orientationSleepEnabled ? 1 : 0.45)
                .disabled(!model.orientationSleepEnabled)

                settingsRowHairline

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        settingsRowIcon("scope")
                        Text(t.orientationSensitivity)
                            .font(.system(size: 13))
                        Spacer()
                        Text(t.orientationSensitivityDescription(model.sensitivity))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    LiquidGlassSegmentedControl(
                        options: OrientationSensitivity.allCases,
                        selection: $model.sensitivity,
                        label: { t.orientationSensitivityName($0) }
                    )
                }
                .opacity(model.orientationSleepEnabled ? 1 : 0.45)
                .disabled(!model.orientationSleepEnabled)

                settingsRowHairline

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        settingsRowIcon("shield.lefthalf.filled")
                        Text(t.smartProtection)
                            .font(.system(size: 13))
                        Spacer()
                        Toggle("", isOn: $model.smartProtectionEnabled)
                            .toggleStyle(.switch)
                            .labelsHidden()
                            .controlSize(.small)
                    }

                    Text(t.smartProtectionSubtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.leading, 24)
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
            settingsSectionHeader(t.sectionGesture)

            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 8) {
                    settingsRowIcon("hand.raised.fill")
                    Text(t.enableGestureSleep)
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
                    Text(t.triggerGesture)
                        .font(.system(size: 13))
                    Spacer()
                    LiquidGlassMenuPicker(
                        options: SleepGesture.allCases,
                        selection: $model.selectedGesture,
                        label: { t.gestureName($0) }
                    )
                }
                .opacity(model.gestureEnabled ? 1 : 0.45)
                .disabled(!model.gestureEnabled)

                settingsRowHairline

                LiquidGlassDurationControl(
                    icon: "hourglass",
                    title: t.gestureHoldDuration,
                    titleFontSize: 13,
                    value: $model.gestureHoldDuration,
                    sliderRange: AppModel.gestureDurationRange,
                    inputRange: AppModel.gestureDurationRange,
                    step: 0.1,
                    isInteger: false,
                    unit: t.secondsUnit
                )
                .opacity(model.gestureEnabled ? 1 : 0.45)
                .disabled(!model.gestureEnabled)

                settingsRowHairline

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        settingsRowIcon("slider.horizontal.3")
                        Text(t.gestureSensitivity)
                            .font(.system(size: 13))
                        Spacer()
                        Text(t.gestureSensitivityDescription(model.gestureSensitivity))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    LiquidGlassSegmentedControl(
                        options: GestureSensitivity.allCases,
                        selection: $model.gestureSensitivity,
                        label: { t.gestureSensitivityName($0) }
                    )
                }
                .opacity(model.gestureEnabled ? 1 : 0.45)
                .disabled(!model.gestureEnabled)

                settingsRowHairline

                VStack(alignment: .leading, spacing: 4) {
                    LiquidGlassDurationControl(
                        icon: "clock.arrow.circlepath",
                        title: t.gestureWakeCooldown,
                        titleFontSize: 13,
                        value: Binding(
                            get: { Double(model.wakeCooldownSeconds) },
                            set: { model.wakeCooldownSeconds = Int($0.rounded()) }
                        ),
                        sliderRange: Double(AppModel.wakeCooldownSliderRange.lowerBound)...Double(AppModel.wakeCooldownSliderRange.upperBound),
                        inputRange: Double(AppModel.wakeCooldownInputRange.lowerBound)...Double(AppModel.wakeCooldownInputRange.upperBound),
                        step: 1,
                        isInteger: true,
                        unit: t.secondsUnit
                    )

                    Text(t.gestureWakeCooldownSubtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.leading, 24)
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
            settingsSectionHeader(t.sectionPrivacy)

            HStack(alignment: .center, spacing: 12) {
                settingsRowIcon("lock.shield.fill")

                Text(t.privacyDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 8)

                Button(t.cameraPrivacySettings) {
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
