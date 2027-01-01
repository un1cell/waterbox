import SwiftUI

/// The app icon's water box. One Canvas, with no masks or shadows, so it stays
/// cheap on older phones. Coordinates are those of scripts/icon.svg.
struct WaterCube: View, Animatable {
    /// 0 is empty, 1 is full.
    var level: CGFloat
    var width: CGFloat = 130

    var animatableData: CGFloat {
        get { level }
        set { level = newValue }
    }

    var body: some View {
        Canvas { context, size in
            let scale = size.width / 588
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -218, y: -166)
            draw(&context)
        }
        .frame(width: width, height: width * 684 / 588)
        .accessibilityHidden(true)
    }

    private func draw(_ context: inout GraphicsContext) {
        let y = 690 - level * 364 // middle of the water surface
        let rounded = StrokeStyle(lineWidth: 44, lineJoin: .round)

        // Empty glass, drawn as one layer so fill and outline don't add up.
        var glass = context
        glass.opacity = 0.42
        glass.drawLayer { layer in
            let box = polygon([(512, 190), (784, 326), (784, 690), (512, 826), (240, 690), (240, 326)])
            layer.fill(box, with: .color(rgb(0xA9D6FF)))
            layer.stroke(box, with: .color(rgb(0xA9D6FF)), style: rounded)
        }

        // Water: the whole body in the left side's colour, then the right side.
        let body = polygon([(512, y - 136), (784, y), (784, 690), (512, 826), (240, 690), (240, y)])
        let left = vertical(0x2FC4FF, 0x0A7CF5, from: y)
        context.fill(body, with: left)
        context.stroke(body, with: left, style: rounded)

        var rightHalf = context
        rightHalf.clip(to: Path(CGRect(x: 512, y: 0, width: 400, height: 900)))
        let side = polygon([(512, y), (784, y), (784, 690), (512, 826)])
        let right = vertical(0x119DF5, 0x0055D4, from: y)
        rightHalf.fill(side, with: right)
        rightHalf.stroke(side, with: right, style: rounded)

        let surface = polygon([(512, y - 136), (784, y), (512, y + 136), (240, y)])
        let shine = GraphicsContext.Shading.linearGradient(
            Gradient(colors: [rgb(0xB5F0FF), rgb(0x5FD3FF)]),
            startPoint: CGPoint(x: 218, y: y - 158), endPoint: CGPoint(x: 806, y: y + 158))
        context.fill(surface, with: shine)
        context.stroke(surface, with: shine, style: rounded)

        let rim = polygon([(512, 190), (784, 326), (512, 462), (240, 326)])
        context.fill(rim, with: .color(.white.opacity(0.3)))
        context.stroke(rim, with: .color(rgb(0x7FC0FF)), style: StrokeStyle(lineWidth: 14, lineJoin: .round))
    }

    private func polygon(_ points: [(CGFloat, CGFloat)]) -> Path {
        var path = Path()
        path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
        path.closeSubpath()
        return path
    }

    private func vertical(_ top: UInt32, _ bottom: UInt32, from y: CGFloat) -> GraphicsContext.Shading {
        .linearGradient(Gradient(colors: [rgb(top), rgb(bottom)]),
                        startPoint: CGPoint(x: 512, y: y), endPoint: CGPoint(x: 512, y: 850))
    }

    private func rgb(_ v: UInt32) -> Color {
        Color(red: Double(v >> 16 & 0xFF) / 255, green: Double(v >> 8 & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}
