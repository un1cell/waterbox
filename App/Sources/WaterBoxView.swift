import SwiftUI

private struct Wave: Shape {
    var level: CGFloat
    var phase: CGFloat
    var height: CGFloat

    var animatableData: CGFloat {
        get { level }
        set { level = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let top = rect.height * (1 - level)
        p.move(to: CGPoint(x: 0, y: rect.height))
        for x in stride(from: CGFloat(0), through: rect.width + 4, by: 4) {
            let angle = x / rect.width * 2 * .pi + phase
            p.addLine(to: CGPoint(x: x, y: top + sin(angle) * height))
        }
        p.addLine(to: CGPoint(x: rect.width, y: rect.height))
        p.closeSubpath()
        return p
    }
}

/// A glass box that fills as the tunnel connects. It only animates while
/// connecting, to spare the battery of older phones.
struct WaterBoxView: View {
    let state: String
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    private var level: CGFloat {
        switch state {
        case "connected": return 0.72
        case "connecting": return 0.42
        default: return 0.14
        }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: state != "connecting" || reduceMotion)) { time in
            let phase = CGFloat(time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2)) * .pi
            let shape = RoundedRectangle(cornerRadius: 36, style: .continuous)
            ZStack {
                shape.fill(.ultraThinMaterial)
                Wave(level: level, phase: phase + .pi, height: 9)
                    .fill(Color.cyan.opacity(0.35))
                Wave(level: level - 0.02, phase: phase, height: 7)
                    .fill(LinearGradient(colors: [.cyan, .blue], startPoint: .top, endPoint: .bottom))
                    .opacity(0.85)
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(
                LinearGradient(colors: [.white.opacity(0.9), .blue.opacity(0.25)],
                               startPoint: .topLeading, endPoint: .bottomTrailing),
                lineWidth: 2))
        }
        .animation(.easeInOut(duration: 0.8), value: state)
        .accessibilityHidden(true)
    }
}
