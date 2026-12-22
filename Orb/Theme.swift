import SwiftUI
import UIKit
import Combine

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
    var size: CGFloat = 36
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(Color.orbText)
                .frame(width: size, height: size)
                .glassEffect(.regular.interactive(), in: .circle)
        }
        .buttonStyle(.plain)
        .contentShape(Circle())
    }
}

/// Bouton rond en verre liquide natif UIKit avec menu contextuel natif (UIMenu).
/// Utilisé pour le bouton « … » de la conversation : hit-testing UIKit fiable
/// et vrai menu natif iOS 26 (Vider la conversation / Réglages).
/// Bouton dont la zone tactile dépasse le visuel de `hitInset` points sur chaque
/// bord : sur l'en-tête flottant au-dessus du ScrollView, une cible de 36 pt ne
/// captait qu'environ un tap sur trois (le ScrollView ou le bord du glass
/// gagnait le geste quand le doigt tombait un peu à côté du centre).
final class OrbHitTargetButton: UIButton {
    var hitInset: CGFloat = 12

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        bounds.insetBy(dx: -hitInset, dy: -hitInset).contains(point)
    }
}

struct OrbMenuButton: UIViewRepresentable {
    let systemName: String
    let menu: UIMenu
    var accessibilityTitle: String = "Options"
    var size: CGFloat = 44
    var isGlass = true

    func makeUIView(context: Context) -> UIButton {
        let button = OrbHitTargetButton(type: .system)
        var config = isGlass ? UIButton.Configuration.glass() : UIButton.Configuration.plain()
        if !isGlass { button.hitInset = 4 }
        let symbol = UIImage.SymbolConfiguration(pointSize: size * 0.42, weight: .semibold)
        config.image = UIImage(systemName: systemName, withConfiguration: symbol)
        config.baseForegroundColor = UIColor { traits in
            if traits.userInterfaceStyle == .dark {
                return UIColor(red: 0.90, green: 0.90, blue: 0.92, alpha: 1)
            }
            return UIColor(red: 0.16, green: 0.16, blue: 0.18, alpha: 1)
        }
        let inset: CGFloat = isGlass ? 10 : 6
        config.contentInsets = NSDirectionalEdgeInsets(top: inset, leading: inset, bottom: inset, trailing: inset)
        config.cornerStyle = .capsule
        button.configuration = config
        button.showsMenuAsPrimaryAction = true
        button.preferredMenuElementOrder = .fixed
        button.menu = menu
        button.accessibilityLabel = accessibilityTitle
        button.setContentHuggingPriority(.required, for: .horizontal)
        button.setContentHuggingPriority(.required, for: .vertical)
        return button
    }

    func updateUIView(_ uiView: UIButton, context: Context) {
        uiView.menu = menu
        uiView.accessibilityLabel = accessibilityTitle
    }
}
