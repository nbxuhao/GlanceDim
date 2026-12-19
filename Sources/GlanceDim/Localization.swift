import Foundation

enum ResolvedLanguage: Sendable {
    case zhHans
    case en
}

enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case system
    case zhHans
    case en

    var id: String { rawValue }

    var resolved: ResolvedLanguage {
        switch self {
        case .system:
            if let preferred = Locale.preferredLanguages.first?.lowercased(),
               preferred.hasPrefix("zh") {
                return .zhHans
            }
            return .en
        case .zhHans:
            return .zhHans
        case .en:
            return .en
        }
    }

    func displayName(in lang: ResolvedLanguage) -> String {
        switch self {
        case .system:
            return lang == .zhHans ? "跟随系统" : "System"
        case .zhHans:
            return "简体中文"
        case .en:
            return "English"
        }
    }
}

enum SleepTriggerReason: Equatable, Sendable {
    case manual
    case awayTimeout
    case gesture
}

enum LaunchAtLoginErrorState: Equatable, Sendable {
    case none
    case requiresApproval
    case failed
}

struct L10n: Sendable {
    let lang: ResolvedLanguage

    private var zh: Bool { lang == .zhHans }

    // MARK: - App & Window Titles

    var appName: String { "GlanceDim" }
    var settingsTitle: String { zh ? "GlanceDim 设置" : "GlanceDim Settings" }
    var settingsSubtitle: String { zh ? "精细调整朝向与手势识别参数" : "Fine-tune orientation and gesture detection" }

    // MARK: - Section Headers

    var sectionGeneral: String { zh ? "通用" : "General" }
    var sectionOrientation: String { zh ? "面向熄屏" : "Face-Away Sleep" }
    var sectionGesture: String { zh ? "手势熄屏" : "Gesture Sleep" }
    var sectionPrivacy: String { zh ? "隐私与权限" : "Privacy & Permissions" }

    var tabOrientation: String { zh ? "面向熄屏" : "Face-Away" }
    var tabProtection: String { zh ? "免打扰" : "Protection" }
    var tabGesture: String { zh ? "手势熄屏" : "Gestures" }
    var tabGeneral: String { zh ? "通用" : "General" }

    var sectionOrientationDetection: String { zh ? "朝向检测" : "Orientation Detection" }
    var sectionDisplayBehavior: String { zh ? "熄屏表现" : "Display Behavior" }
    var sectionSmartProtection: String { zh ? "智能免打扰" : "Smart Protection" }
    var sectionProtectionRules: String { zh ? "保护策略" : "Protection Rules" }
    var sectionAppWhitelist: String { zh ? "应用白名单" : "App Whitelist" }
    var sectionGestureRecognition: String { zh ? "手势识别" : "Gesture Recognition" }
    var sectionGestureTiming: String { zh ? "触发与冷却" : "Timing & Cooldown" }
    var sectionPreferences: String { zh ? "偏好设置" : "Preferences" }

    // MARK: - General Controls

    var language: String { zh ? "语言" : "Language" }
    var launchAtLogin: String { zh ? "开机自动启动" : "Launch at Login" }
    var openLoginItems: String { zh ? "打开登录项设置" : "Open Login Items" }
    var loginItemApprovalNote: String {
        zh ? "请在「系统设置 → 通用 → 登录项」中允许 GlanceDim" : "Allow GlanceDim in System Settings → General → Login Items"
    }
    var loginItemFailedNote: String {
        zh ? "设置失败，请通过 GlanceDim.app（建议移至「应用程序」）运行后重试" : "Failed to update. Move GlanceDim.app to Applications and try again."
    }

    // MARK: - Permission Banner

    var permissionBannerTitle: String { zh ? "需要摄像头访问权限" : "Camera Access Required" }
    var permissionBannerBody: String { zh ? "请在系统设置中允许 GlanceDim 使用摄像头。" : "Please allow GlanceDim to use the camera in System Settings." }
    var openSystemSettings: String { zh ? "前往系统设置" : "Open System Settings" }

    // MARK: - Settings Rows

    var orientationSleep: String { zh ? "面向熄屏" : "Face-Away Sleep" }
    var enableOrientationSleep: String { zh ? "启用面向熄屏" : "Enable Face-Away Sleep" }
    var awayTimeout: String { zh ? "未面向熄屏时长" : "Sleep Delay" }
    var orientationSensitivity: String { zh ? "朝向灵敏度" : "Orientation Sensitivity" }
    var smartProtection: String { zh ? "智能免打扰保护" : "Smart Protection" }
    var smartProtectionSubtitle: String {
        zh ? "键鼠活跃、播放视频或投屏时暂停倒计时" : "Pause on input, video playback, or mirroring"
    }
    var pauseCameraDuringProtection: String {
        zh ? "免打扰时关闭摄像头" : "Pause Camera When Protected"
    }
    var pauseCameraDuringProtectionSubtitle: String {
        zh ? "保护生效时显示蓝环并暂停采集，结束后自动恢复" : "Show blue ring and stop camera while protected"
    }
    var cameraPauseDelay: String {
        zh ? "键鼠关闭摄像头延迟" : "Camera Release Delay"
    }
    var cameraPauseDelaySubtitle: String {
        zh ? "键鼠活跃变蓝后持续多久再关闭摄像头，0 秒即立刻关闭" : "Wait before stopping camera on input (0s = immediate)"
    }
    var userInputGraceDelay: String {
        zh ? "键鼠空闲等待" : "Input Idle Delay"
    }
    var userInputGraceDelaySubtitle: String {
        zh ? "停止键鼠操作后等待多久恢复检测" : "Wait before resuming after keyboard/mouse stops"
    }
    var preDim: String { zh ? "熄屏前平滑预变暗" : "Pre-Dim Before Sleep" }
    var preDimSubtitle: String {
        zh ? "倒计时最后数秒柔和降低亮度，转回头即恢复" : "Gently dim before sleeping; restores on look-back"
    }
    var preDimDuration: String { zh ? "预变暗时长" : "Pre-Dim Duration" }
    var preDimDurationSubtitle: String {
        zh ? "熄屏前提前多久开始柔和降低屏幕亮度" : "How early to begin dimming before display sleep"
    }
    var preDimTimingMode: String { zh ? "预变暗时机" : "Pre-Dim Timing" }
    func preDimTimingModeName(_ mode: PreDimTimingMode) -> String {
        switch mode {
        case .macOSNative: return zh ? "macOS 原生" : "macOS Native"
        case .custom: return zh ? "自定义" : "Custom"
        }
    }
    func preDimNativeSummary(leadSeconds: Double) -> String {
        let formatted = leadSeconds.truncatingRemainder(dividingBy: 1) == 0
            ? "\(Int(leadSeconds))"
            : String(format: "%.1f", leadSeconds)
        return zh
            ? "按 25% 比例（当前提前 \(formatted) 秒，上限 30 秒）"
            : "25% of delay (\(formatted)s now, max 30s)"
    }
    var powerMode: String { zh ? "电源策略" : "Power Mode" }
    var powerModeAlways: String { zh ? "始终启用" : "Always" }
    var powerModeBatteryOnly: String { zh ? "仅电池时" : "Battery Only" }
    func powerModeName(_ policy: PowerModePolicy) -> String {
        switch policy {
        case .always: return powerModeAlways
        case .batteryOnly: return powerModeBatteryOnly
        }
    }
    var powerModeDescription: String {
        zh ? "插电时自动暂停面向熄屏" : "Pause face-away sleep on AC power"
    }
    var lockScreenOnSleep: String { zh ? "熄屏时同时锁屏" : "Lock Screen on Sleep" }
    var lockScreenOnSleepSubtitle: String {
        zh ? "离开超时、手势或手动熄屏时同步锁定屏幕" : "Lock macOS whenever GlanceDim sleeps the display"
    }
    var lowLightProtection: String { zh ? "暗光环境防误熄屏" : "Low-Light Protection" }
    var lowLightProtectionSubtitle: String {
        zh ? "环境过暗无法识别人脸时自动保持常亮" : "Stay awake when the room is too dark to detect faces"
    }
    var appWhitelistSubtitle: String {
        zh ? "前台使用以下应用时自动暂停面向熄屏" : "Pause face-away sleep when these apps are frontmost"
    }
    var addApp: String { zh ? "选择应用…" : "Choose App…" }
    var addAppMenu: String { zh ? "添加" : "Add" }
    var addRunningApp: String { zh ? "添加运行中" : "Running Apps" }
    var runningAppsHeader: String { zh ? "当前运行中的应用" : "Running Apps" }
    var removeAppTooltip: String { zh ? "移出白名单" : "Remove from Whitelist" }
    var noWhitelistedApps: String { zh ? "暂未添加白名单应用" : "No whitelisted apps yet" }
    var noWhitelistedAppsHint: String {
        zh ? "点击右上角「添加」选择需要保持常亮的应用" : "Click Add above to keep specific apps awake"
    }
    var noOtherRunningApps: String { zh ? "无其他可添加应用" : "No other running apps" }
    var cameraSelection: String {
        zh ? "识别摄像头" : "Camera"
    }
    var cameraSelectionSubtitle: String {
        zh ? "自动模式优先内置或有线摄像头，避免唤醒 iPhone" : "Auto prefers built-in/wired cameras and skips iPhone"
    }
    var cameraAutoLabel: String {
        zh ? "自动（优先内置/有线）" : "Auto (Skip iPhone)"
    }
    var cameraDisconnectedLabel: String {
        zh ? "已断开（回退自动）" : "Disconnected (Auto)"
    }

    func cameraOptionLabel(_ option: CameraOption) -> String {
        if option.isContinuity && !option.name.localizedCaseInsensitiveContains("iPhone") {
            return "\(option.name) (iPhone)"
        }
        return option.name
    }

    var gestureSleep: String { zh ? "手势熄屏" : "Gesture Sleep" }
    var enableGestureSleep: String { zh ? "启用手势熄屏" : "Enable Gesture Sleep" }
    var triggerGesture: String { zh ? "触发手势" : "Trigger Gesture" }
    var gestureHoldDuration: String { zh ? "手势触发时间" : "Hold Duration" }
    var gestureSensitivity: String { zh ? "手势灵敏度" : "Gesture Sensitivity" }
    var gestureWakeCooldown: String { zh ? "唤醒后冷却时间" : "Wake Cooldown" }
    var gestureWakeCooldownSubtitle: String {
        zh ? "亮屏或解锁后暂缓手势熄屏，设为 0 秒则不等待" : "Delay gesture sleep after wake or unlock (0s = off)"
    }

    var secondsUnit: String { zh ? "秒" : "s" }

    // MARK: - Footer Actions

    var sleepNow: String { zh ? "立即熄屏" : "Sleep Now" }
    var settings: String { zh ? "设置" : "Settings" }
    var quitTooltip: String { zh ? "退出 GlanceDim" : "Quit GlanceDim" }

    // MARK: - Privacy Section

    var privacyDescription: String {
        zh ? "所有朝向与手势识别均在本地实时完成，不会录制或上传任何画面。"
           : "All orientation and gesture detection runs locally on device. No video is recorded or uploaded."
    }
    var cameraPrivacySettings: String { zh ? "摄像头权限设置" : "Camera Privacy" }

    // MARK: - Status Badges

    func badgeText(for status: AppModel.Status) -> String {
        switch status {
        case .facing:
            return zh ? "面向中" : "Facing"
        case .away:
            return zh ? "倒计时" : "Counting"
        case .gestureHolding:
            return zh ? "手势中" : "Gesture"
        case .gestureOnly:
            return zh ? "仅手势" : "Gesture Only"
        case .idle:
            return zh ? "已关闭" : "Off"
        case .paused:
            return zh ? "已暂停" : "Paused"
        case .screenAsleep:
            return zh ? "已休眠" : "Asleep"
        case .screenLocked:
            return zh ? "已锁屏" : "Locked"
        case .awayDeferred(let reason):
            switch reason {
            case .userInputActive:
                return zh ? "操作中" : "Active"
            case .externalAssertion:
                return zh ? "防休眠中" : "Protected"
            case .screenMirroring:
                return zh ? "投屏中" : "Mirroring"
            case .whitelistedApp:
                return zh ? "白名单" : "Whitelist"
            case .onACPower:
                return zh ? "插电中" : "Plugged In"
            case .lowLight:
                return zh ? "暗光保护" : "Low Light"
            }
        case .needsPermission, .permissionDenied:
            return zh ? "需权限" : "Access"
        }
    }

    // MARK: - Hero Headlines & Subtitles

    func statusHeadline(for status: AppModel.Status) -> String {
        switch status {
        case .facing:
            return zh ? "面向屏幕 · 保持常亮" : "Facing Display · Awake"
        case .away(let remaining, _):
            return zh ? "未面向屏幕 · \(remaining) 秒后熄屏" : "Away · Sleep in \(remaining)s"
        case .awayDeferred(let reason):
            switch reason {
            case .userInputActive:
                return zh ? "检测到键鼠活动 · 保持常亮" : "Input Active · Stay Awake"
            case .externalAssertion(let appName):
                if let appName, !appName.isEmpty {
                    return zh ? "\(appName) 正在阻止休眠" : "\(appName) Keeping Awake"
                }
                return zh ? "其他应用正在阻止休眠" : "App Keeping Display Awake"
            case .screenMirroring:
                return zh ? "正在屏幕镜像 / 投屏" : "Screen Mirroring Active"
            case .whitelistedApp(let appName):
                return zh ? "正在使用 \(appName)" : "Using \(appName)"
            case .onACPower:
                return zh ? "已接入电源 · 保持常亮" : "On AC Power · Awake"
            case .lowLight:
                return zh ? "环境光线过暗 · 保持常亮" : "Low Light · Stay Awake"
            }
        case .gestureHolding(let remaining, _):
            return zh
                ? String(format: "手势确认中 · %.1f 秒", max(0, remaining))
                : String(format: "Holding Gesture · %.1fs", max(0, remaining))
        case .gestureOnly:
            return zh ? "仅手势检测中" : "Gesture Detection Only"
        case .idle:
            return zh ? "检测功能已全部关闭" : "All Detection Off"
        case .paused:
            return zh ? "监测已暂停" : "Paused"
        case .screenAsleep:
            return zh ? "屏幕已休眠" : "Display Asleep"
        case .screenLocked:
            return zh ? "屏幕已锁定" : "Screen Locked"
        case .needsPermission:
            return zh ? "等待摄像头权限…" : "Requesting Camera Access…"
        case .permissionDenied:
            return zh ? "需要摄像头权限" : "Camera Access Needed"
        }
    }

    func statusSubtitle(
        for status: AppModel.Status,
        isGestureActive: Bool,
        lastEvent: SleepTriggerReason?,
        selectedGesture: SleepGesture,
        cameraPausedForProtection: Bool = false
    ) -> String {
        if isGestureActive {
            return zh ? "保持当前手势以触发熄屏" : "Keep holding the gesture to sleep"
        }
        if case .awayDeferred(let reason) = status {
            if cameraPausedForProtection {
                switch reason {
                case .userInputActive:
                    return zh ? "已暂停摄像头采集，停止操作后恢复" : "Camera paused; resumes when idle"
                case .externalAssertion, .screenMirroring, .whitelistedApp:
                    return zh ? "已暂停摄像头采集，结束后自动恢复" : "Camera paused; resumes automatically"
                case .onACPower:
                    return zh ? "已暂停摄像头采集，拔掉电源后恢复" : "Camera paused; resumes on battery"
                case .lowLight:
                    return zh ? "环境光线不足，光线恢复后继续检测" : "Resumes detection when lighting improves"
                }
            }
            switch reason {
            case .userInputActive:
                return zh ? "停止操作后重新开始未面向计时" : "Countdown resumes after input stops"
            case .externalAssertion, .screenMirroring, .whitelistedApp:
                return zh ? "已自动暂停未面向熄屏" : "Face-away sleep paused automatically"
            case .onACPower:
                return zh ? "仅电池模式生效，拔掉电源后恢复" : "Battery-only mode; resumes on battery"
            case .lowLight:
                return zh ? "环境光线不足，已自动暂停未面向熄屏" : "Too dark to detect; paused automatically"
            }
        }
        if let lastEvent {
            return lastActionText(lastEvent)
        }
        switch status {
        case .facing:
            return zh ? "头部朝向正对屏幕，已阻止休眠" : "Head facing display; sleep prevented"
        case .away:
            return zh ? "转回屏幕即可自动取消倒计时" : "Look back to cancel the countdown"
        case .awayDeferred:
            return zh ? "已自动暂停未面向熄屏" : "Face-away sleep paused automatically"
        case .gestureOnly:
            return zh
                ? "对着摄像头做出 \(gestureName(selectedGesture)) 熄屏"
                : "Show \(gestureName(selectedGesture)) to sleep the display"
        case .idle:
            return zh
                ? "开启「面向熄屏」或「手势熄屏」开始使用"
                : "Enable Face-Away or Gesture Sleep to start"
        case .paused:
            return zh ? "开启右上角开关以恢复检测" : "Toggle the switch above to resume"
        case .screenAsleep:
            return zh ? "唤醒屏幕后自动恢复检测" : "Resumes automatically on wake"
        case .screenLocked:
            return zh ? "解锁后自动恢复检测" : "Resumes automatically on unlock"
        case .needsPermission:
            return zh ? "请在系统弹窗中点击允许" : "Click Allow in the system prompt"
        case .permissionDenied:
            return zh ? "授权后即可启用检测" : "Grant access to enable detection"
        case .gestureHolding:
            return zh ? "保持当前手势以触发熄屏" : "Keep holding the gesture to sleep"
        }
    }

    func lastActionText(_ reason: SleepTriggerReason) -> String {
        switch reason {
        case .manual:
            return zh ? "上次操作：手动触发熄屏" : "Last action: Manual sleep"
        case .awayTimeout:
            return zh ? "上次操作：未面向超时熄屏" : "Last action: Face-away timeout"
        case .gesture:
            return zh ? "上次操作：手势触发熄屏" : "Last action: Gesture sleep"
        }
    }

    // MARK: - Enum Display Strings

    func orientationSensitivityName(_ level: OrientationSensitivity) -> String {
        switch level {
        case .loose: return zh ? "宽松" : "Relaxed"
        case .standard: return zh ? "标准" : "Balanced"
        case .strict: return zh ? "严格" : "Strict"
        }
    }

    func orientationSensitivityDescription(_ level: OrientationSensitivity) -> String {
        switch level {
        case .loose: return zh ? "多屏或侧看更宽容" : "Forgiving for multi-display"
        case .standard: return zh ? "日常单屏平衡体验" : "Balanced for daily use"
        case .strict: return zh ? "轻微偏头即开始倒计时" : "Triggers on slight turns"
        }
    }

    func gestureSensitivityName(_ level: GestureSensitivity) -> String {
        switch level {
        case .loose: return zh ? "宽松" : "Relaxed"
        case .standard: return zh ? "标准" : "Balanced"
        case .strict: return zh ? "严格" : "Strict"
        }
    }

    func gestureSensitivityDescription(_ level: GestureSensitivity) -> String {
        switch level {
        case .loose: return zh ? "更容易触发识别" : "Easier to recognize"
        case .standard: return zh ? "识别与防误触平衡" : "Balanced accuracy"
        case .strict: return zh ? "手势更标准才触发" : "Fewer false triggers"
        }
    }

    func gestureName(_ gesture: SleepGesture) -> String {
        switch gesture {
        case .openPalm: return zh ? "张开手掌 ✋" : "Open Palm ✋"
        case .peace: return zh ? "比耶手势 ✌️" : "Peace Sign ✌️"
        case .fist: return zh ? "握拳 ✊" : "Fist ✊"
        case .thumbsUp: return zh ? "竖大拇指 👍" : "Thumbs Up 👍"
        case .okSign: return zh ? "OK 手势 👌" : "OK Sign 👌"
        case .rockOn: return zh ? "摇滚手势 🤘" : "Rock On 🤘"
        case .shaka: return zh ? "666 手势 🤙" : "Shaka 🤙"
        }
    }
}
