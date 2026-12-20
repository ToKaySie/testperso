import SwiftUI
import UIKit

extension Color {
    init(light: UIColor, dark: UIColor) {
        self.init(UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }

    static let orbBackground = Color(
        light: UIColor(red: 0.965, green: 0.965, blue: 0.975, alpha: 1),
        dark: UIColor(red: 0.035, green: 0.035, blue: 0.04, alpha: 1)
    )

    static let orbSurface = Color(
        light: UIColor.white,
        dark: UIColor(red: 0.105, green: 0.105, blue: 0.115, alpha: 1)
    )

    static let orbSurfaceElevated = Color(
        light: UIColor(red: 0.925, green: 0.925, blue: 0.94, alpha: 1),
        dark: UIColor(red: 0.155, green: 0.155, blue: 0.17, alpha: 1)
    )

    static let orbBubbleAgent = Color(
        light: UIColor(red: 0.905, green: 0.905, blue: 0.92, alpha: 1),
        dark: UIColor(red: 0.14, green: 0.14, blue: 0.155, alpha: 1)
    )

    static let orbBubbleUser = Color(
        light: UIColor(red: 0.07, green: 0.07, blue: 0.08, alpha: 1),
        dark: UIColor(red: 0.93, green: 0.93, blue: 0.94, alpha: 1)
    )

    static let orbBubbleUserText = Color(
        light: UIColor.white,
        dark: UIColor(red: 0.05, green: 0.05, blue: 0.06, alpha: 1)
    )

    static let orbSeparator = Color(
        light: UIColor(red: 0.88, green: 0.88, blue: 0.90, alpha: 1),
        dark: UIColor(red: 0.21, green: 0.21, blue: 0.23, alpha: 1)
    )

    static let orbSecondaryText = Color(
        light: UIColor(red: 0.45, green: 0.45, blue: 0.48, alpha: 1),
        dark: UIColor(red: 0.62, green: 0.62, blue: 0.66, alpha: 1)
    )
}

struct OrbAvatar: View {
    var size: CGFloat = 36

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.orbSurfaceElevated)
            Circle()
                .strokeBorder(Color.orbSeparator, lineWidth: 0.5)
            Image(systemName: "sparkles")
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(.primary)
        }
        .frame(width: size, height: size)
    }
}

struct OrbHeaderButton: View {
    let systemName: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: 36, height: 36)
                .background(Color.orbSurface, in: Circle())
                .overlay(Circle().strokeBorder(Color.orbSeparator, lineWidth: 0.5))
        }
        .buttonStyle(.plain)
    }
}
