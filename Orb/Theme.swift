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
        light: UIColor(red: 0.95, green: 0.95, blue: 0.965, alpha: 1),
        dark: UIColor(red: 0.085, green: 0.085, blue: 0.095, alpha: 1)
    )

    static let orbSurface = Color(
        light: UIColor(red: 0.975, green: 0.975, blue: 0.985, alpha: 1),
        dark: UIColor(red: 0.14, green: 0.14, blue: 0.15, alpha: 1)
    )

    static let orbSurfaceElevated = Color(
        light: UIColor(red: 0.90, green: 0.90, blue: 0.92, alpha: 1),
        dark: UIColor(red: 0.205, green: 0.205, blue: 0.22, alpha: 1)
    )

    static let orbBubbleAgent = Color(
        light: UIColor(red: 0.89, green: 0.89, blue: 0.91, alpha: 1),
        dark: UIColor(red: 0.185, green: 0.185, blue: 0.20, alpha: 1)
    )

    static let orbBubbleUser = Color(
        light: UIColor(red: 0.24, green: 0.24, blue: 0.26, alpha: 1),
        dark: UIColor(red: 0.81, green: 0.81, blue: 0.83, alpha: 1)
    )

    static let orbBubbleUserText = Color(
        light: UIColor(red: 0.96, green: 0.96, blue: 0.97, alpha: 1),
        dark: UIColor(red: 0.17, green: 0.17, blue: 0.19, alpha: 1)
    )

    static let orbText = Color(
        light: UIColor(red: 0.16, green: 0.16, blue: 0.18, alpha: 1),
        dark: UIColor(red: 0.90, green: 0.90, blue: 0.92, alpha: 1)
    )

    static let orbSeparator = Color(
        light: UIColor(red: 0.86, green: 0.86, blue: 0.88, alpha: 1),
        dark: UIColor(red: 0.26, green: 0.26, blue: 0.28, alpha: 1)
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
                .frame(width: 36, height: 36)
        }
        .buttonStyle(.glass)
    }
}
