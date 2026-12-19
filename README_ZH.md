<p align="center">
  <img src="Resources/AppIcon.png" width="128" alt="GlanceDim Icon" />
</p>

<h1 align="center">GlanceDim</h1>

<p align="center">
  <a href="README.md">English</a> | 简体中文
</p>

<p align="center">
  简洁的原生 macOS 菜单栏应用，基于 Swift、SwiftUI、AVFoundation、Vision、IOKit 与 ServiceManagement 构建。<br />
  面向屏幕保持常亮，转头离开自动熄屏，并支持原生手势快速熄屏。
</p>

<p align="center">
  <img src="Resources/screenshot-menu.png" width="330" alt="GlanceDim 状态栏下拉面板" />
</p>

## 功能亮点

- **常驻菜单栏纯动画环形指示器** — 不在 Dock 显示图标，状态栏仅展示动态圆环（无读秒数字）：
  - **绿色圆环**：面向屏幕，保持常亮
  - **黄色递减圆环动画**：未面向屏幕，倒计时熄屏中
  - **黄色填充圆环动画（带中心圆点）**：手势确认中
  - **青色圆环**：仅手势检测中
  - **灰色圆环**：已暂停、全部关闭或屏幕已休眠
  - **恢复动画**：从任意倒计时转回面向屏幕时，圆环会平滑闭合、渐变为绿色并轻柔脉动
- **原生圆角 Liquid Glass 界面** — 无边框悬浮 `24pt` 连续圆角下拉面板，仅保留实时状态指示与核心双开关（**面向熄屏** / **手势熄屏**）。macOS 26+ 自动启用原生 Liquid Glass API，旧版本平滑回退至半透明磨砂材质。
- **独立设置窗口** — 采用原生 Liquid Glass 窗口承载完整参数：
  - **语言切换**：跟随系统 / 简体中文 / English（实时热切换，无需重启）
  - **开机自动启动**：基于 macOS 原生 `SMAppService.mainApp`
  - **面向熄屏**：独立开关、无刻度顺滑滑轨（`5–60 秒`，直接输入支持 `5–300 秒`）以及三档朝向灵敏度（**宽松 / 标准 / 严格**）
  - **手势熄屏**：独立开关、7 种原生手势选择、触发保持时间（`0.5–3.0 秒`）以及三档手势灵敏度（**宽松 / 标准 / 严格**）
  - **隐私与权限**：快捷打开系统摄像头权限设置
- **7 种原生 Vision 熄屏手势** — 基于手掌比例缩放判定，自带单帧防抖与熄屏后 5 秒冷却：
  - 张开手掌 ✋
  - 比耶手势 ✌️
  - 握拳 ✊
  - 竖大拇指 👍
  - OK 手势 👌
  - 摇滚手势 🤘
  - 666 手势 🤙
- **屏幕休眠联动** — 熄屏时自动关闭摄像头并释放唤醒锁，唤醒后自动恢复检测。

## 系统要求

- macOS 14.0 及以上（macOS 26+ 自动启用原生 Liquid Glass 视觉效果）
- Xcode / Swift 6 工具链

## 构建与运行

```bash
chmod +x build_app.sh
./build_app.sh
open build/GlanceDim.app
```

> **提示**：开启「开机自动启动」前，建议先将 `GlanceDim.app` 拖入 `/Applications`（应用程序）目录。

首次启动时请允许摄像头权限；若之后需要调整，可前往 **系统设置 → 隐私与安全性 → 摄像头** 中管理 `GlanceDim`。

## 隐私说明

所有头部朝向和手势识别均在本地设备上通过 Apple Vision 框架实时完成，不会保存、录制或上传任何摄像头画面或图像数据。

## 开源协议

[MIT](LICENSE)
