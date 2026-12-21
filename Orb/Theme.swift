import SwiftUI
import UIKit

extension Color {
    init(light: UIColor, dark: UIColor) {
        self.init(UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }

    // Orb : pas de noir absolu en clair, pas de blanc absolu en sombre.
    // Thème clair = blancs cassés / gris très clairs ; thème sombre = gris doux.
    static let orbBackground = Color(
        light: UIColor(red: 0.93, green: 0.93, blue: 0.95, alpha: 1),
        dark: UIColor(red: 0.11, green: 0.11, blue: 0.12, alpha: 1)
    )

    static let orbSurface = Color(
        light: UIColor(red: 0.965, green: 0.965, blue: 0.975, alpha: 1),
        dark: UIColor(red: 0.17, green: 0.17, blue: 0.185, alpha: 1)
    )

    static let orbSurfaceElevated = Color(
        light: UIColor(red: 0.87, green: 0.87, blue: 0.89, alpha: 1),
        dark: UIColor(red: 0.24, green: 0.24, blue: 0.255, alpha: 1)
    )

    static let orbBubbleAgent = Color(
        light: UIColor(red: 0.86, green: 0.86, blue: 0.88, alpha: 1),
        dark: UIColor(red: 0.22, green: 0.22, blue: 0.235, alpha: 1)
    )

    static let orbBubbleUser = Color(
        light: UIColor(red: 0.26, green: 0.26, blue: 0.28, alpha: 1),
        dark: UIColor(red: 0.78, green: 0.78, blue: 0.80, alpha: 1)
    )

    static let orbBubbleUserText = Color(
        light: UIColor(red: 0.95, green: 0.95, blue: 0.96, alpha: 1),
        dark: UIColor(red: 0.19, green: 0.19, blue: 0.21, alpha: 1)
    )

    static let orbText = Color(
        light: UIColor(red: 0.16, green: 0.16, blue: 0.18, alpha: 1),
        dark: UIColor(red: 0.90, green: 0.90, blue: 0.92, alpha: 1)
    )

    static let orbSeparator = Color(
        light: UIColor(red: 0.82, green: 0.82, blue: 0.84, alpha: 1),
        dark: UIColor(red: 0.30, green: 0.30, blue: 0.32, alpha: 1)
    )

    static let orbSecondaryText = Color(
        light: UIColor(red: 0.42, green: 0.42, blue: 0.45, alpha: 1),
        dark: UIColor(red: 0.66, green: 0.66, blue: 0.70, alpha: 1)
    )
}

struct OrbAvatar: View {
    var symbol: String = "sparkles"
    var size: CGFloat = 36

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.orbSurfaceElevated)
            Circle()
                .strokeBorder(Color.orbSeparator, lineWidth: 0.5)
            Image(systemName: symbol)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(Color.orbText)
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
                .foregroundStyle(Color.orbText)
                .frame(width: 36, height: 36)
                .background {
                    Circle()
                        .glassEffect(.regular, in: .circle)
                        .allowsHitTesting(false)
                }
        }
        .buttonStyle(.plain)
    }
}
