import AppKit

@MainActor
enum StatusRingRenderer {
    private static let amberYellow = NSColor(calibratedRed: 0.96, green: 0.74, blue: 0.10, alpha: 1.0)

    static func makeImage(for status: AppModel.Status) -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            let center = NSPoint(x: rect.midX, y: rect.midY)
            let radius: CGFloat = 6.2

            switch status {
            case .facing:
                let fillPath = NSBezierPath(
                    ovalIn: NSRect(
                        x: center.x - radius,
                        y: center.y - radius,
                        width: radius * 2,
                        height: radius * 2
                    )
                )
                NSColor.systemGreen.withAlphaComponent(0.14).setFill()
                fillPath.fill()

                NSColor.systemGreen.setStroke()
                fillPath.lineWidth = 2.4
                fillPath.stroke()

            case .away(_, let progress):
                drawProgressRing(
                    center: center,
                    radius: radius,
                    progress: progress,
                    color: amberYellow,
                    lineWidth: 2.5,
                    drawCenterDot: false
                )

            case .gestureHolding(_, let progress):
                drawProgressRing(
                    center: center,
                    radius: radius,
                    progress: progress,
                    color: amberYellow,
                    lineWidth: 2.5,
                    drawCenterDot: true
                )

            case .gestureOnly:
                let fillPath = NSBezierPath(
                    ovalIn: NSRect(
                        x: center.x - radius,
                        y: center.y - radius,
                        width: radius * 2,
                        height: radius * 2
                    )
                )
                NSColor.systemTeal.withAlphaComponent(0.14).setFill()
                fillPath.fill()

                NSColor.systemTeal.setStroke()
                fillPath.lineWidth = 2.4
                fillPath.stroke()

            case .paused, .idle, .screenAsleep:
                let path = NSBezierPath(
                    ovalIn: NSRect(
                        x: center.x - radius,
                        y: center.y - radius,
                        width: radius * 2,
                        height: radius * 2
                    )
                )
                NSColor.secondaryLabelColor.withAlphaComponent(0.55).setStroke()
                path.lineWidth = 2.0
                path.stroke()

            case .needsPermission:
                drawAlertRing(center: center, radius: radius, color: .systemOrange)

            case .permissionDenied:
                drawAlertRing(center: center, radius: radius, color: .systemRed)
            }

            return true
        }
        image.isTemplate = false
        return image
    }

    static func makeRecoveryImage(
        fromProgress: Double,
        hadCenterDot: Bool,
        fraction: Double
    ) -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let rawT = max(0.0, min(1.0, fraction))
        let eased = 1.0 - pow(1.0 - rawT, 3.0)
        let clampedStart = max(0.0, min(1.0, fromProgress))
        let arcProgress = clampedStart + (1.0 - clampedStart) * eased
        let radius: CGFloat = 6.2 + CGFloat(sin(rawT * .pi) * 0.48)
        let lineWidth: CGFloat = 2.5 - CGFloat(0.1 * eased)

        let image = NSImage(size: size, flipped: false) { rect in
            let center = NSPoint(x: rect.midX, y: rect.midY)
            let ringColor = blendColor(from: amberYellow, to: .systemGreen, t: eased)

            let circleRect = NSRect(
                x: center.x - radius,
                y: center.y - radius,
                width: radius * 2,
                height: radius * 2
            )

            // Fade in green inner fill
            if eased > 0.001 {
                let fillPath = NSBezierPath(ovalIn: circleRect)
                NSColor.systemGreen.withAlphaComponent(0.14 * eased).setFill()
                fillPath.fill()
            }

            // Fade out amber track ring
            let trackAlpha = 0.24 * (1.0 - eased)
            if trackAlpha > 0.001 {
                let trackPath = NSBezierPath(ovalIn: circleRect)
                amberYellow.withAlphaComponent(trackAlpha).setStroke()
                trackPath.lineWidth = lineWidth
                trackPath.stroke()
            }

            // Smoothly close rounded arc clockwise from 12 o'clock to full ring
            if arcProgress > 0.001 {
                let arcPath = NSBezierPath()
                let startAngle: CGFloat = 90
                let endAngle: CGFloat = 90 - CGFloat(arcProgress * 360.0)
                arcPath.appendArc(
                    withCenter: center,
                    radius: radius,
                    startAngle: startAngle,
                    endAngle: arcProgress >= 0.999 ? -270 : endAngle,
                    clockwise: true
                )
                ringColor.setStroke()
                arcPath.lineWidth = lineWidth
                arcPath.lineCapStyle = .round
                arcPath.stroke()
            }

            // Smoothly shrink and fade out center dot when recovering from gesture countdown
            if hadCenterDot {
                let dotScale = max(0.0, 1.0 - eased)
                let dotDiameter: CGFloat = 3.4 * CGFloat(dotScale)
                if dotDiameter > 0.1 {
                    let dotRect = NSRect(
                        x: center.x - dotDiameter / 2,
                        y: center.y - dotDiameter / 2,
                        width: dotDiameter,
                        height: dotDiameter
                    )
                    ringColor.withAlphaComponent(dotScale).setFill()
                    NSBezierPath(ovalIn: dotRect).fill()
                }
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

    private static func drawProgressRing(
        center: NSPoint,
        radius: CGFloat,
        progress: Double,
        color: NSColor,
        lineWidth: CGFloat,
        drawCenterDot: Bool
    ) {
        let clamped = max(0.0, min(1.0, progress))

        let trackPath = NSBezierPath(
            ovalIn: NSRect(
                x: center.x - radius,
                y: center.y - radius,
                width: radius * 2,
                height: radius * 2
            )
        )
        color.withAlphaComponent(0.24).setStroke()
        trackPath.lineWidth = lineWidth
        trackPath.stroke()

        if clamped > 0.001 {
            let arcPath = NSBezierPath()
            let startAngle: CGFloat = 90
            let endAngle: CGFloat = 90 - CGFloat(clamped * 360.0)
            arcPath.appendArc(
                withCenter: center,
                radius: radius,
                startAngle: startAngle,
                endAngle: clamped >= 0.999 ? -270 : endAngle,
                clockwise: true
            )
            color.setStroke()
            arcPath.lineWidth = lineWidth
            arcPath.lineCapStyle = .round
            arcPath.stroke()
        }

        if drawCenterDot {
            let dotDiameter: CGFloat = 3.4
            let dotRect = NSRect(
                x: center.x - dotDiameter / 2,
                y: center.y - dotDiameter / 2,
                width: dotDiameter,
                height: dotDiameter
            )
            color.setFill()
            NSBezierPath(ovalIn: dotRect).fill()
        }
    }

    private static func drawAlertRing(center: NSPoint, radius: CGFloat, color: NSColor) {
        let ringPath = NSBezierPath(
            ovalIn: NSRect(
                x: center.x - radius,
                y: center.y - radius,
                width: radius * 2,
                height: radius * 2
            )
        )
        color.setStroke()
        ringPath.lineWidth = 2.2
        ringPath.stroke()

        let dotDiameter: CGFloat = 3.4
        let dotRect = NSRect(
            x: center.x - dotDiameter / 2,
            y: center.y - dotDiameter / 2,
            width: dotDiameter,
            height: dotDiameter
        )
        color.setFill()
        NSBezierPath(ovalIn: dotRect).fill()
    }
}
