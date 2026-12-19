import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @State private var selectedTab: SettingsTab = .orientation

    private enum SettingsTab: String, CaseIterable, Identifiable {
        case orientation
        case protection
        case gesture
        case general

        var id: String { rawValue }
    }

    private var t: L10n { model.l10n }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.2.0"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            headerSection
                .padding(.top, 30)
                .padding(.horizontal, 20)
                .padding(.bottom, 12)

            LiquidGlassSegmentedControl(
                options: SettingsTab.allCases,
                selection: $selectedTab,
                label: { tabLabel($0) }
            )
            .padding(.horizontal, 20)
            .padding(.bottom, 12)

            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(height: 0.5)

            ScrollView(.vertical, showsIndicators: false) {
                Group {
                    switch selectedTab {
                    case .orientation:
                        orientationTabContent
                    case .protection:
                        protectionTabContent
                    case .gesture:
                        gestureTabContent
                    case .general:
                        generalTabContent
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 18)
                .animation(.easeInOut(duration: 0.18), value: selectedTab)
            }
            .scrollContentBackground(.hidden)
        }
        .frame(minWidth: 420, maxWidth: .infinity, minHeight: 480, maxHeight: .infinity)
        .onAppear {
            model.refreshLaunchAtLoginStatus()
            model.refreshAvailableCameras()
            clearFieldFocus()
        }
        .onChange(of: selectedTab) { _, _ in
            clearFieldFocus()
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        HStack(spacing: 12) {
            StatusRingView(status: model.status, size: 28, lineWidth: 3.0)

            VStack(alignment: .leading, spacing: 2) {
                Text(t.settingsTitle)
                    .font(.system(size: 15.5, weight: .semibold))
                Text(t.settingsSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            statusBadgePill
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

    // MARK: - Tab 1: Orientation

    private var orientationTabContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                settingsSectionHeader(t.sectionOrientationDetection)

                VStack(alignment: .leading, spacing: 12) {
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
                }
                .padding(14)
                .recessedSurface(cornerRadius: 16)
            }

            VStack(alignment: .leading, spacing: 6) {
                settingsSectionHeader(t.sectionDisplayBehavior)

                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            settingsRowIcon("sun.min.fill")
                            Text(t.preDim)
                                .font(.system(size: 13))
                            Spacer()
                            Toggle("", isOn: $model.preDimEnabled)
                                .toggleStyle(.switch)
                                .labelsHidden()
                                .controlSize(.small)
                        }

                        Text(t.preDimSubtitle)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .padding(.leading, 24)
                    }
                    .opacity(model.orientationSleepEnabled ? 1 : 0.45)
                    .disabled(!model.orientationSleepEnabled)

                    settingsRowHairline

                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            settingsRowIcon("sun.haze.fill")
                            Text(t.preDimTimingMode)
                                .font(.system(size: 13))
                            Spacer()
                            if model.preDimTimingMode == .macOSNative {
                                Text(t.preDimNativeSummary(leadSeconds: model.effectivePreDimLeadSeconds))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        LiquidGlassSegmentedControl(
                            options: PreDimTimingMode.allCases,
                            selection: $model.preDimTimingMode,
                            label: { t.preDimTimingModeName($0) }
                        )

                        if model.preDimTimingMode == .custom {
                            LiquidGlassDurationControl(
                                icon: "timer",
                                title: t.preDimDuration,
                                titleFontSize: 13,
                                value: Binding(
                                    get: { Double(model.preDimLeadSeconds) },
                                    set: { model.preDimLeadSeconds = Int($0.rounded()) }
                                ),
                                sliderRange: Double(AppModel.preDimLeadSliderRange.lowerBound)...Double(AppModel.preDimLeadSliderRange.upperBound),
                                inputRange: Double(AppModel.preDimLeadInputRange.lowerBound)...Double(AppModel.preDimLeadInputRange.upperBound),
                                step: 1,
                                isInteger: true,
                                unit: t.secondsUnit
                            )
                            .padding(.top, 2)

                            Text(t.preDimDurationSubtitle)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .padding(.leading, 24)
                        }
                    }
                    .animation(.easeInOut(duration: 0.18), value: model.preDimTimingMode)
                    .opacity(model.orientationSleepEnabled && model.preDimEnabled ? 1 : 0.45)
                    .disabled(!(model.orientationSleepEnabled && model.preDimEnabled))

                    settingsRowHairline

                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            settingsRowIcon("battery.100percent")
                            Text(t.powerMode)
                                .font(.system(size: 13))
                            Spacer()
                            if model.powerModePolicy == .batteryOnly {
                                Text(t.powerModeDescription)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        LiquidGlassSegmentedControl(
                            options: PowerModePolicy.allCases,
                            selection: $model.powerModePolicy,
                            label: { t.powerModeName($0) }
                        )
                    }
                    .opacity(model.orientationSleepEnabled ? 1 : 0.45)
                    .disabled(!model.orientationSleepEnabled)
                }
                .padding(14)
                .recessedSurface(cornerRadius: 16)
            }
        }
    }

    // MARK: - Tab 2: Smart Protection

    private var protectionTabContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                settingsSectionHeader(t.sectionProtectionRules)

                VStack(alignment: .leading, spacing: 12) {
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

                    settingsRowHairline

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            settingsRowIcon("video.slash.fill")
                            Text(t.pauseCameraDuringProtection)
                                .font(.system(size: 13))
                            Spacer()
                            Toggle("", isOn: $model.pauseCameraDuringSmartProtection)
                                .toggleStyle(.switch)
                                .labelsHidden()
                                .controlSize(.small)
                        }

                        Text(t.pauseCameraDuringProtectionSubtitle)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .padding(.leading, 24)
                    }
                    .opacity(model.orientationSleepEnabled && model.smartProtectionEnabled ? 1 : 0.45)
                    .disabled(!(model.orientationSleepEnabled && model.smartProtectionEnabled))

                    settingsRowHairline

                    VStack(alignment: .leading, spacing: 4) {
                        LiquidGlassDurationControl(
                            icon: "clock.badge.checkmark",
                            title: t.cameraPauseDelay,
                            titleFontSize: 13,
                            value: Binding(
                                get: { Double(model.cameraPauseDelaySeconds) },
                                set: { model.cameraPauseDelaySeconds = Int($0.rounded()) }
                            ),
                            sliderRange: Double(AppModel.cameraPauseDelaySliderRange.lowerBound)...Double(AppModel.cameraPauseDelaySliderRange.upperBound),
                            inputRange: Double(AppModel.cameraPauseDelayInputRange.lowerBound)...Double(AppModel.cameraPauseDelayInputRange.upperBound),
                            step: 1,
                            isInteger: true,
                            unit: t.secondsUnit
                        )

                        Text(t.cameraPauseDelaySubtitle)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .padding(.leading, 24)
                    }
                    .opacity(model.orientationSleepEnabled && model.smartProtectionEnabled && model.pauseCameraDuringSmartProtection ? 1 : 0.45)
                    .disabled(!(model.orientationSleepEnabled && model.smartProtectionEnabled && model.pauseCameraDuringSmartProtection))

                    settingsRowHairline

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            settingsRowIcon("moon.stars.fill")
                            Text(t.lowLightProtection)
                                .font(.system(size: 13))
                            Spacer()
                            Toggle("", isOn: $model.lowLightProtectionEnabled)
                                .toggleStyle(.switch)
                                .labelsHidden()
                                .controlSize(.small)
                        }

                        Text(t.lowLightProtectionSubtitle)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .padding(.leading, 24)
                    }
                    .opacity(model.orientationSleepEnabled ? 1 : 0.45)
                    .disabled(!model.orientationSleepEnabled)

                    settingsRowHairline

                    VStack(alignment: .leading, spacing: 4) {
                        LiquidGlassDurationControl(
                            icon: "keyboard",
                            title: t.userInputGraceDelay,
                            titleFontSize: 13,
                            value: $model.userInputGraceSeconds,
                            sliderRange: AppModel.userInputGraceSliderRange,
                            inputRange: AppModel.userInputGraceInputRange,
                            step: 0.1,
                            isInteger: false,
                            unit: t.secondsUnit
                        )

                        Text(t.userInputGraceDelaySubtitle)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .padding(.leading, 24)
                    }
                    .opacity(model.orientationSleepEnabled && model.smartProtectionEnabled ? 1 : 0.45)
                    .disabled(!(model.orientationSleepEnabled && model.smartProtectionEnabled))
                }
                .padding(14)
                .recessedSurface(cornerRadius: 16)
            }

            VStack(alignment: .leading, spacing: 6) {
                settingsSectionHeader(t.sectionAppWhitelist)

                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .center, spacing: 10) {
                        settingsRowIcon("app.badge.checkmark.fill")

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(t.sectionAppWhitelist)
                                    .font(.system(size: 13, weight: .medium))

                                if !model.whitelistedBundleIDs.isEmpty {
                                    Text("\(model.whitelistedBundleIDs.count)")
                                        .font(.system(size: 10, weight: .semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(.secondary)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 1.5)
                                        .background(Color.primary.opacity(0.08), in: Capsule())
                                }
                            }

                            Text(t.appWhitelistSubtitle)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }

                        Spacer(minLength: 8)

                        Menu {
                            Button {
                                model.promptAddWhitelistedApp()
                            } label: {
                                Label(t.addApp, systemImage: "folder")
                            }

                            Divider()

                            Section(t.runningAppsHeader) {
                                let running = SystemActivityMonitor.runningRegularApps()
                                    .filter { !model.whitelistedBundleIDs.contains($0.bundleID) }
                                if running.isEmpty {
                                    Text(t.noOtherRunningApps)
                                } else {
                                    ForEach(running, id: \.bundleID) { app in
                                        Button(app.name) {
                                            model.addWhitelistedApp(bundleID: app.bundleID, name: app.name)
                                        }
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "plus")
                                    .font(.system(size: 10, weight: .semibold))
                                Text(t.addAppMenu)
                                    .font(.system(size: 11.5, weight: .medium))
                            }
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .liquidGlassCapsule(interactive: true)
                        }
                        .menuStyle(.borderlessButton)
                        .menuIndicator(.hidden)
                        .fixedSize()
                    }

                    if model.whitelistedBundleIDs.isEmpty {
                        VStack(spacing: 6) {
                            Image(systemName: "app.dashed")
                                .font(.system(size: 20, weight: .light))
                                .foregroundStyle(.tertiary)
                            Text(t.noWhitelistedApps)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.secondary)
                            Text(t.noWhitelistedAppsHint)
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                        .padding(.horizontal, 12)
                        .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.6)
                        )
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(model.whitelistedBundleIDs.enumerated()), id: \.element) { index, bundleID in
                                if index > 0 {
                                    settingsRowHairline
                                        .padding(.leading, 40)
                                }

                                HStack(spacing: 10) {
                                    Image(nsImage: model.appIconForWhitelistedApp(bundleID))
                                        .resizable()
                                        .interpolation(.high)
                                        .frame(width: 22, height: 22)
                                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))

                                    Text(model.displayNameForWhitelistedApp(bundleID))
                                        .font(.system(size: 12.5, weight: .medium))
                                        .lineLimit(1)

                                    Spacer(minLength: 8)

                                    Button {
                                        model.removeWhitelistedApp(bundleID: bundleID)
                                    } label: {
                                        Image(systemName: "minus.circle.fill")
                                            .font(.system(size: 14))
                                            .foregroundStyle(.secondary.opacity(0.85))
                                    }
                                    .buttonStyle(.plain)
                                    .help(t.removeAppTooltip)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                            }
                        }
                        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.6)
                        )
                    }
                }
                .padding(14)
                .recessedSurface(cornerRadius: 16)
                .opacity(model.orientationSleepEnabled && model.smartProtectionEnabled ? 1 : 0.45)
                .disabled(!(model.orientationSleepEnabled && model.smartProtectionEnabled))
            }
        }
    }

    // MARK: - Tab 3: Gestures

    private var gestureTabContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                settingsSectionHeader(t.sectionGestureRecognition)

                VStack(alignment: .leading, spacing: 12) {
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
                }
                .padding(14)
                .recessedSurface(cornerRadius: 16)
            }

            VStack(alignment: .leading, spacing: 6) {
                settingsSectionHeader(t.sectionGestureTiming)

                VStack(alignment: .leading, spacing: 12) {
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
    }

    // MARK: - Tab 4: General

    private var generalTabContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                settingsSectionHeader(t.sectionPreferences)

                VStack(alignment: .leading, spacing: 12) {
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

                    settingsRowHairline

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            settingsRowIcon("lock.fill")
                            Text(t.lockScreenOnSleep)
                                .font(.system(size: 13))
                            Spacer()
                            Toggle("", isOn: $model.lockScreenOnSleep)
                                .toggleStyle(.switch)
                                .labelsHidden()
                                .controlSize(.small)
                        }

                        Text(t.lockScreenOnSleepSubtitle)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .padding(.leading, 24)
                    }

                    settingsRowHairline

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            settingsRowIcon("camera.fill")
                            Text(t.cameraSelection)
                                .font(.system(size: 13))
                            Spacer()
                            LiquidGlassMenuPicker(
                                options: model.cameraPickerIDs(),
                                selection: $model.preferredCameraID,
                                label: { cameraLabel(for: $0) }
                            )
                        }

                        Text(t.cameraSelectionSubtitle)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .padding(.leading, 24)
                    }
                }
                .padding(14)
                .recessedSurface(cornerRadius: 16)
            }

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

            Text("GlanceDim v\(appVersion)")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 4)
        }
    }

    // MARK: - Helpers

    private func tabLabel(_ tab: SettingsTab) -> String {
        switch tab {
        case .orientation: return t.tabOrientation
        case .protection: return t.tabProtection
        case .gesture: return t.tabGesture
        case .general: return t.tabGeneral
        }
    }

    private func cameraLabel(for id: String) -> String {
        if id == CameraOption.autoID {
            return t.cameraAutoLabel
        }
        if let option = model.availableCameras.first(where: { $0.id == id }) {
            return t.cameraOptionLabel(option)
        }
        return t.cameraDisconnectedLabel
    }

    private func clearFieldFocus() {
        DispatchQueue.main.async {
            NSApp.keyWindow?.makeFirstResponder(nil)
        }
    }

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
}
