import SwiftUI
import UIKit

/// The icon's colours, with darker backgrounds for Dark Mode.
enum Theme {
    static let accent = dynamic(light: 0x0A6FF0, dark: 0x3FA9FF)
    static let card = dynamic(light: 0xFFFFFF, dark: 0x16243C)
    static let backgroundTop = dynamic(light: 0xFFFFFF, dark: 0x0A1120)
    static let backgroundBottom = dynamic(light: 0xDCECFF, dark: 0x0E2344)
    static let shadow = hex(0x0A5FD0).opacity(0.10)
    static let badge = LinearGradient(colors: [hex(0x2FC4FF), hex(0x0A7CF5)], startPoint: .top, endPoint: .bottom)

    static func hex(_ value: UInt32) -> Color { Color(uiColor(value)) }

    private static func uiColor(_ v: UInt32) -> UIColor {
        UIColor(red: CGFloat(v >> 16 & 0xFF) / 255, green: CGFloat(v >> 8 & 0xFF) / 255,
                blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? uiColor(dark) : uiColor(light) })
    }
}

extension View {
    func card() -> some View {
        padding(.horizontal, 16)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Theme.card)
                    .shadow(color: Theme.shadow, radius: 10, y: 6)
            )
    }
}

/// A list row with a rounded blue symbol, like the ones in Settings.
struct CardRow: View {
    let icon: String
    let title: String
    let subtitle: String
    var value = ""

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 36, height: 36)
                .background(Theme.badge, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.body.weight(.semibold)).foregroundColor(.primary)
                Text(subtitle).font(.footnote).foregroundColor(.secondary)
            }
            .lineLimit(1)
            Spacer(minLength: 4)
            Text(value).font(.subheadline).foregroundColor(.secondary)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundColor(.secondary.opacity(0.6))
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}
