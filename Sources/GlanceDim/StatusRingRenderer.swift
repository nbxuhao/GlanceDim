import AppKit

struct RingVisualState {
    let color: NSColor
    let arcProgress: Double
    let trackAlpha: Double
    let fillAlpha: Double
    let lineWidth: CGFloat
    let centerDotScale: Double
}

@MainActor
enum StatusRingRenderer {
    private static let amberYellow = NSColor(calibratedRed: 0.96, green: 0.74, blue: 0.10, alpha: 1.0)

    static func visualState(for status: AppModel.Status) -> RingVisualState {
        switch status {
        case .facing:
            return RingVisualState(
                color: .systemGreen,
                arcProgress: 1.0,
                trackAlpha: 0.0,
                fillAlpha: 0.14,
                lineWidth: 2.4,
                centerDotScale: 0.0
            )
        case .away(_, let progress):
            return RingVisualState(
                color: amberYellow,
                arcProgress: max(0.0, min(1.0, progress)),
                trackAlpha: 0.24,
                fillAlpha: 0.0,
                lineWidth: 2.5,
                centerDotScale: 0.0
            )
        case .gestureHolding(_, let progress):
            return RingVisualState(
                color: amberYellow,
                arcProgress: max(0.0, min(1.0, progress)),
                trackAlpha: 0.24,
                fillAlpha: 0.0,
                lineWidth: 2.5,
                centerDotScale: 1.0
            )
        case .awayDeferred:
            return RingVisualState(
                color: .systemBlue,
                arcProgress: 1.0,
                trackAlpha: 0.0,
                fillAlpha: 0.14,
                lineWidth: 2.4,
                centerDotScale: 0.0
            )
        case .gestureOnly:
            return RingVisualState(
                color: .systemTeal,
                arcProgress: 1.0,
                trackAlpha: 0.0,
                fillAlpha: 0.14,
                lineWidth: 2.4,
                centerDotScale: 0.0
            )
        case .paused, .idle, .screenAsleep, .screenLocked:
            return RingVisualState(
                color: NSColor.secondaryLabelColor.withAlphaComponent(0.55),
                arcProgress: 1.0,
                trackAlpha: 0.0,
                fillAlpha: 0.0,
                lineWidth: 2.0,
                centerDotScale: 0.0
            )
        case .needsPermission:
            return RingVisualState(
                color: .systemOrange,
                arcProgress: 1.0,
                trackAlpha: 0.0,
                fillAlpha: 0.0,
                lineWidth: 2.2,
                centerDotScale: 1.0
            )
        case .permissionDenied:
            return RingVisualState(
                color: .systemRed,
                arcProgress: 1.0,
                trackAlpha: 0.0,
                fillAlpha: 0.0,
                lineWidth: 2.2,
                centerDotScale: 1.0
            )
        }
    }

    static func interpolate(from: RingVisualState, to: RingVisualState, t: Double) -> RingVisualState {
        let clamped = max(0.0, min(1.0, t))
        return RingVisualState(
            color: blendColor(from: from.color, to: to.color, t: clamped),
            arcProgress: from.arcProgress + (to.arcProgress - from.arcProgress) * clamped,
            trackAlpha: from.trackAlpha + (to.trackAlpha - from.trackAlpha) * clamped,
            fillAlpha: from.fillAlpha + (to.fillAlpha - from.fillAlpha) * clamped,
            lineWidth: from.lineWidth + (to.lineWidth - from.lineWidth) * CGFloat(clamped),
            centerDotScale: from.centerDotScale + (to.centerDotScale - from.centerDotScale) * clamped
        )
    }

    static func makeImage(for status: AppModel.Status) -> NSImage {
        makeImage(state: visualState(for: status))
    }

    static func makeImage(state: RingVisualState, radiusOffset: CGFloat = 0) -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let radius: CGFloat = 6.2 + radiusOffset
        let image = NSImage(size: size, flipped: false) { rect in
            let center = NSPoint(x: rect.midX, y: rect.midY)
            let circleRect = NSRect(
                x: center.x - radius,
                y: center.y - radius,
                width: radius * 2,
                height: radius * 2
            )

            // Inner soft fill
            if state.fillAlpha > 0.001 {
                let fillPath = NSBezierPath(ovalIn: circleRect)
                state.color.withAlphaComponent(state.fillAlpha).setFill()
                fillPath.fill()
            }

            // Background track ring
            if state.trackAlpha > 0.001 {
                let trackPath = NSBezierPath(ovalIn: circleRect)
                state.color.withAlphaComponent(state.trackAlpha).setStroke()
                trackPath.lineWidth = state.lineWidth
                trackPath.stroke()
            }

            // Main rounded progress/full ring clockwise from 12 o'clock
            let clampedProgress = max(0.0, min(1.0, state.arcProgress))
            if clampedProgress > 0.001 {
                let arcPath = NSBezierPath()
                let startAngle: CGFloat = 90
                let endAngle: CGFloat = 90 - CGFloat(clampedProgress * 360.0)
                arcPath.appendArc(
                    withCenter: center,
                    radius: radius,
                    startAngle: startAngle,
                    endAngle: clampedProgress >= 0.999 ? -270 : endAngle,
                    clockwise: true
                )
                state.color.setStroke()
                arcPath.lineWidth = state.lineWidth
                arcPath.lineCapStyle = .round
                arcPath.stroke()
            }

            // Optional center dot (gesture hold / permission alert)
            if state.centerDotScale > 0.02 {
                let dotDiameter: CGFloat = 3.4 * CGFloat(state.centerDotScale)
                let dotRect = NSRect(
                    x: center.x - dotDiameter / 2,
                    y: center.y - dotDiameter / 2,
                    width: dotDiameter,
                    height: dotDiameter
                )
                state.color.withAlphaComponent(min(1.0, state.centerDotScale)).setFill()
                NSBezierPath(ovalIn: dotRect).fill()
            }

            return true
        }
        image.isTemplate = false
        return image
    }

    private static func blendColor(from: NSColor, to: NSColor, t: Double) -> NSColor {
        let clamped = CGFloat(max(0.0, min(1.0, t)))
        guard let c1 = from.usingColorSpace(.sRGB),
              let c2 = to.usingColorSpace(.sRGB) else {
            return clamped < 0.5 ? from : to
        }
        return NSColor(
            srgbRed: c1.redComponent + (c2.redComponent - c1.redComponent) * clamped,
            green: c1.greenComponent + (c2.greenComponent - c1.greenComponent) * clamped,
            blue: c1.blueComponent + (c2.blueComponent - c1.blueComponent) * clamped,
            alpha: c1.alphaComponent + (c2.alphaComponent - c1.alphaComponent) * clamped
        )
    }
}
