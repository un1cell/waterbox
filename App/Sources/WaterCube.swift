import SwiftUI

/// The app icon's water box, drawn natively so the water can rise and fall.
/// Coordinates are those of scripts/icon.svg.
private struct CubePart: Shape {
    enum Kind { case box, leftSide, rightSide, surface, rim }

    let kind: Kind
    /// 0 is empty, 1 is full.
    var level: CGFloat = 0

    var animatableData: CGFloat {
        get { level }
        set { level = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let scale = rect.width / 588
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: (x - 218) * scale, y: (y - 168) * scale)
        }
        let y = 690 - level * 364 // middle of the water surface

        let points: [CGPoint]
        switch kind {
        case .box:
            points = [at(512, 190), at(784, 326), at(784, 690), at(512, 826), at(240, 690), at(240, 326)]
        case .leftSide:
            points = [at(180, y), at(240, y), at(512, y + 136), at(512, 900), at(180, 900)]
        case .rightSide:
            points = [at(844, y), at(784, y), at(512, y + 136), at(512, 900), at(844, 900)]
        case .surface:
            points = [at(512, y - 136), at(784, y), at(512, y + 136), at(240, y)]
        case .rim:
            points = [at(512, 190), at(784, 326), at(512, 462), at(240, 326)]
        }
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        return path
    }
}

struct WaterCube: View {
    let level: CGFloat
    var width: CGFloat = 140

    var body: some View {
        let unit = width / 588
        let rounded = StrokeStyle(lineWidth: 44 * unit, lineJoin: .round)
        let top = LinearGradient(colors: [Theme.hex(0xB5F0FF), Theme.hex(0x5FD3FF)],
                                 startPoint: .topLeading, endPoint: .bottomTrailing)
        ZStack {
            Theme.hex(0xA9D6FF).opacity(0.42)
            CubePart(kind: .leftSide, level: level)
                .fill(LinearGradient(colors: [Theme.hex(0x2FC4FF), Theme.hex(0x0A7CF5)],
                                     startPoint: .top, endPoint: .bottom))
            CubePart(kind: .rightSide, level: level)
                .fill(LinearGradient(colors: [Theme.hex(0x119DF5), Theme.hex(0x0055D4)],
                                     startPoint: .top, endPoint: .bottom))
            CubePart(kind: .surface, level: level).fill(top)
            CubePart(kind: .surface, level: level).stroke(top, style: rounded)
        }
        .mask(
            ZStack {
                CubePart(kind: .box).fill(Color.black)
                CubePart(kind: .box).stroke(Color.black, style: rounded)
            }
        )
        .overlay(CubePart(kind: .rim).fill(Color.white.opacity(0.3)))
        .overlay(CubePart(kind: .rim).stroke(Theme.hex(0x7FC0FF),
                                             style: StrokeStyle(lineWidth: 14 * unit, lineJoin: .round)))
        .frame(width: width, height: 680 * unit)
        .accessibilityHidden(true)
    }
}
