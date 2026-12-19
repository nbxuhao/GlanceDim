import SwiftUI

enum GlanceDimTheme {
    static let amberYellow = Color(red: 0.96, green: 0.74, blue: 0.10)
}

enum MenuBarPanelMetrics {
    static let cardWidth: CGFloat = 300
    static let shadowTop: CGFloat = 6
    static let shadowHorizontal: CGFloat = 22
    static let shadowBottom: CGFloat = 26
}

// MARK: - Liquid Glass Styling Helpers

struct LiquidGlassWindowModifier: ViewModifier {
    var cornerRadius: CGFloat = 24

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(macOS 26.0, *) {
            content
                .glassEffect(.regular, in: shape)
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .overlay(
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.32),
                                Color.white.opacity(0.08)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.8
                    )
                )
        }
    }
}

struct LiquidGlassCapsuleModifier: ViewModifier {
    var tint: Color?
    var interactive: Bool = false

    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            let base: Glass = tint.map { .regular.tint($0) } ?? .regular
            content.glassEffect(interactive ? base.interactive() : base, in: .capsule)
        } else {
            content
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(
                    tint.map { Capsule().fill($0.opacity(0.14)) }
                )
                .overlay(
                    Capsule().strokeBorder(Color.white.opacity(0.24), lineWidth: 0.6)
                )
        }
    }
}

struct RecessedSurfaceModifier: ViewModifier {
    var tint: Color?
    var cornerRadius: CGFloat = 16

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background(
                ZStack {
                    shape.fill(Color.primary.opacity(0.055))
                    if let tint {
                        shape.fill(tint.opacity(0.14))
                    }
                }
            )
            .overlay(
                shape.strokeBorder(
                    tint?.opacity(0.22) ?? Color.primary.opacity(0.08),
                    lineWidth: 0.6
                )
            )
    }
}

extension View {
    func liquidGlassWindow(cornerRadius: CGFloat = 24) -> some View {
        modifier(LiquidGlassWindowModifier(cornerRadius: cornerRadius))
    }

    func liquidGlassCapsule(tint: Color? = nil, interactive: Bool = false) -> some View {
        modifier(LiquidGlassCapsuleModifier(tint: tint, interactive: interactive))
    }

    func recessedSurface(tint: Color? = nil, cornerRadius: CGFloat = 16) -> some View {
        modifier(RecessedSurfaceModifier(tint: tint, cornerRadius: cornerRadius))
    }

    @ViewBuilder
    func liquidGlassButtonStyle() -> some View {
        if #available(macOS 26.0, *) {
            buttonStyle(.glass)
                .buttonBorderShape(.capsule)
        } else {
            buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
        }
    }

    @ViewBuilder
    func liquidGlassProminentButtonStyle() -> some View {
        if #available(macOS 26.0, *) {
            buttonStyle(.glassProminent)
                .buttonBorderShape(.capsule)
        } else {
            buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
        }
    }
}

struct GlassGroup<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder let content: Content

    init(spacing: CGFloat = 10, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content
            }
        } else {
            content
        }
    }
}

// MARK: - Native Liquid Glass Controls

struct LiquidGlassMenuPicker<SelectionValue: Hashable>: View {
    let options: [SelectionValue]
    @Binding var selection: SelectionValue
    let label: (SelectionValue) -> String

    var body: some View {
        Menu {
            ForEach(options, id: \.self) { option in
                Button {
                    selection = option
                } label: {
                    if option == selection {
                        Label(label(option), systemImage: "checkmark")
                    } else {
                        Text(label(option))
                    }
                }
            }
        } label: {
            HStack(spacing: 5) {
                Text(label(selection))
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .liquidGlassCapsule(interactive: true)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
    }
}

struct LiquidGlassSegmentedControl<Option: Identifiable & Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let label: (Option) -> String

    @Namespace private var thumbNamespace

    var body: some View {
        GlassGroup(spacing: 2) {
            HStack(spacing: 2) {
                ForEach(options) { option in
                    let isSelected = option == selection
                    Button {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                            selection = option
                        }
                    } label: {
                        segmentLabel(for: option, isSelected: isSelected)
                    }
                    .buttonStyle(.plain)
                }
            }
            .animation(.spring(response: 0.32, dampingFraction: 0.8), value: selection)
        }
        .padding(3)
        .background(Color.primary.opacity(0.06), in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 0.5)
        )
    }

    @ViewBuilder
    private func segmentLabel(for option: Option, isSelected: Bool) -> some View {
        let text = Text(label(option))
            .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
            .foregroundStyle(isSelected ? .primary : .secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5)
            .contentShape(Capsule())

        if #available(macOS 26.0, *) {
            if isSelected {
                text
                    .glassEffect(
                        .regular.tint(Color.accentColor.opacity(0.22)).interactive(),
                        in: .capsule
                    )
                    .glassEffectID("activeSegment", in: thumbNamespace)
                    .glassEffectTransition(.matchedGeometry)
            } else {
                text
            }
        } else {
            text.background {
                if isSelected {
                    Capsule()
                        .fill(Color.accentColor.opacity(0.20))
                        .overlay(
                            Capsule()
                                .strokeBorder(Color.white.opacity(0.28), lineWidth: 0.6)
                        )
                        .matchedGeometryEffect(id: "activeSegment", in: thumbNamespace)
                }
            }
        }
    }
}

// MARK: - Native Liquid Glass Duration Control (Slider + Direct Input)

struct LiquidGlassDurationControl: View {
    let icon: String
    let title: String
    var titleSecondary: Bool = false
    var titleFontSize: CGFloat = 12.5
    @Binding var value: Double
    let sliderRange: ClosedRange<Double>
    let inputRange: ClosedRange<Double>
    let step: Double
    let isInteger: Bool
    var unit: String = "秒"

    @State private var draftText: String = ""
    @FocusState private var isFocused: Bool

    init(
        icon: String,
        title: String,
        titleSecondary: Bool = false,
        titleFontSize: CGFloat = 12.5,
        value: Binding<Double>,
        sliderRange: ClosedRange<Double>,
        inputRange: ClosedRange<Double>? = nil,
        step: Double,
        isInteger: Bool,
        unit: String = "秒"
    ) {
        self.icon = icon
        self.title = title
        self.titleSecondary = titleSecondary
        self.titleFontSize = titleFontSize
        self._value = value
        self.sliderRange = sliderRange
        self.inputRange = inputRange ?? sliderRange
        self.step = step
        self.isInteger = isInteger
        self.unit = unit
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                settingsRowIcon(icon)
                Text(title)
                    .font(.system(size: titleFontSize))
                    .foregroundStyle(titleSecondary ? .secondary : .primary)
                Spacer()
                HStack(spacing: 3) {
                    TextField("", text: $draftText)
                        .textFieldStyle(.plain)
                        .multilineTextAlignment(.trailing)
                        .monospacedDigit()
                        .font(.system(size: 11.5, weight: .medium))
                        .frame(width: isInteger ? 34 : 30)
                        .focused($isFocused)
                        .onSubmit {
                            commitDraft()
                        }
                    Text(unit)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .liquidGlassCapsule(interactive: true)
            }

            Slider(
                value: Binding(
                    get: { min(max(value, sliderRange.lowerBound), sliderRange.upperBound) },
                    set: { newValue in
                        let normalized = normalize(newValue, within: sliderRange)
                        value = normalized
                        draftText = formatted(normalized)
                    }
                ),
                in: sliderRange,
                onEditingChanged: { editing in
                    if editing {
                        isFocused = false
                    }
                }
            )
            .controlSize(.small)
        }
        .onAppear {
            draftText = formatted(value)
        }
        .onChange(of: value) { _, newValue in
            if !isFocused {
                draftText = formatted(newValue)
            }
        }
        .onChange(of: isFocused) { _, focused in
            if !focused {
                commitDraft()
            }
        }
    }

    private func commitDraft() {
        let trimmed = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parsed = Double(trimmed) else {
            draftText = formatted(value)
            return
        }
        let normalized = normalize(parsed, within: inputRange)
        value = normalized
        draftText = formatted(normalized)
    }

    private func normalize(_ raw: Double, within bounds: ClosedRange<Double>) -> Double {
        let clamped = min(max(raw, bounds.lowerBound), bounds.upperBound)
        let stepped = ((clamped - bounds.lowerBound) / step).rounded() * step + bounds.lowerBound
        let safe = min(max(stepped, bounds.lowerBound), bounds.upperBound)
        return isInteger ? safe.rounded() : (safe * 10).rounded() / 10
    }

    private func formatted(_ val: Double) -> String {
        isInteger ? "\(Int(val.rounded()))" : String(format: "%.1f", val)
    }
}

// MARK: - Shared Status Components

struct CapsuleProgressBar: View {
    let progress: Double
    let tint: Color

    var body: some View {
        let clamped = max(0, min(1, progress))
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(tint.opacity(0.22))
                Capsule()
                    .fill(tint)
                    .frame(width: max(0, proxy.size.width * CGFloat(clamped)))
            }
        }
        .frame(height: 5)
        .animation(.linear(duration: 0.06), value: clamped)
    }
}

struct StatusRingView: View {
    let status: AppModel.Status
    let size: CGFloat
    let lineWidth: CGFloat

    @State private var pulseActive = false

    var body: some View {
        ZStack {
            Circle()
                .fill(ringColor.opacity(fillOpacity))

            Circle()
                .stroke(ringColor.opacity(trackOpacity), lineWidth: strokeWidth)

            Circle()
                .trim(from: 0, to: CGFloat(max(0, min(1, arcProgress))))
                .stroke(
                    ringColor,
                    style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))

            Circle()
                .fill(ringColor)
                .frame(width: size * 0.24, height: size * 0.24)
                .scaleEffect(showsCenterDot ? 1.0 : 0.01)
                .opacity(showsCenterDot ? 1.0 : 0.0)
        }
        .scaleEffect(pulseActive ? 1.07 : 1.0)
        .frame(width: size, height: size)
        .animation(.easeOut(duration: 0.36), value: transitionKey)
        .animation(.linear(duration: 0.06), value: arcProgress)
        .onChange(of: transitionKey) { _, newKey in
            if newKey == 0 || newKey == 3 || newKey == 7 {
                withAnimation(.spring(response: 0.18, dampingFraction: 0.65)) {
                    pulseActive = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                        pulseActive = false
                    }
                }
            }
        }
    }

    private var transitionKey: Int {
        switch status {
        case .facing: return 0
        case .away: return 1
        case .gestureHolding: return 2
        case .gestureOnly: return 3
        case .awayDeferred: return 7
        case .paused, .idle, .screenAsleep, .screenLocked: return 4
        case .needsPermission: return 5
        case .permissionDenied: return 6
        }
    }

    private var ringColor: Color {
        switch status {
        case .facing:
            return .green
        case .away, .gestureHolding:
            return GlanceDimTheme.amberYellow
        case .awayDeferred:
            return .blue
        case .gestureOnly:
            return .teal
        case .paused, .idle, .screenAsleep, .screenLocked:
            return Color.secondary.opacity(0.55)
        case .needsPermission:
            return .orange
        case .permissionDenied:
            return .red
        }
    }

    private var arcProgress: Double {
        switch status {
        case .away(_, let progress), .gestureHolding(_, let progress):
            return progress
        case .facing, .awayDeferred, .gestureOnly, .paused, .idle, .screenAsleep, .screenLocked, .needsPermission, .permissionDenied:
            return 1.0
        }
    }

    private var fillOpacity: Double {
        switch status {
        case .facing, .awayDeferred, .gestureOnly:
            return 0.14
        default:
            return 0.0
        }
    }

    private var trackOpacity: Double {
        switch status {
        case .away, .gestureHolding:
            return 0.24
        default:
            return 0.0
        }
    }

    private var showsCenterDot: Bool {
        switch status {
        case .gestureHolding, .needsPermission, .permissionDenied:
            return true
        default:
            return false
        }
    }

    private var strokeWidth: CGFloat {
        switch status {
        case .paused, .idle, .screenAsleep, .screenLocked:
            return max(1.8, lineWidth * 0.85)
        default:
            return lineWidth
        }
    }
}

func settingsRowIcon(_ systemName: String) -> some View {
    Image(systemName: systemName)
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(.secondary)
        .frame(width: 16, alignment: .center)
}

var settingsRowHairline: some View {
    Rectangle()
        .fill(Color.primary.opacity(0.08))
        .frame(height: 0.5)
        .padding(.leading, 24)
}

func settingsSectionHeader(_ title: String) -> some View {
    Text(title)
        .font(.system(size: 11, weight: .semibold))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 6)
}
