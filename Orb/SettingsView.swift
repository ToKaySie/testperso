import SwiftUI

struct AgentSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("orbTheme") private var orbTheme: String = LaunchOptions.themeInitial

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Réglages")
                        .font(.system(size: 34, weight: .bold))
                    Text("Thème de l'application")
                        .font(.headline)
                        .foregroundStyle(Color.orbSecondaryText)

                    HStack(spacing: 2) {
                        themeButton(title: "Clair", symbol: "sun.max.fill", value: "clair")
                        themeButton(title: "Sombre", symbol: "moon.fill", value: "sombre")
                    }
                    .padding(3)
                    .background(Color.orbSurfaceElevated, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.orbSeparator, lineWidth: 0.5))

                    Text("Choisis un thème clair ou sombre. Il s'applique immédiatement à toute l'application.")
                        .font(.footnote)
                        .foregroundStyle(Color.orbSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Color.orbBackground.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Terminé") { dismiss() }
                        .font(.body.weight(.semibold))
                }
            }
        }
    }

    private func themeButton(title: String, symbol: String, value: String) -> some View {
        let isSelected = orbTheme == value
        return Button {
            withAnimation(.snappy(duration: 0.18)) {
                orbTheme = value
            }
        } label: {
            Label(title, systemImage: symbol)
                .font(.subheadline.weight(isSelected ? .semibold : .regular))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .foregroundStyle(isSelected ? Color.orbBubbleUserText : Color.orbText)
                .background(isSelected ? Color.orbBubbleUser : Color.clear, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
