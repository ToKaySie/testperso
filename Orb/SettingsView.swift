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

                    Picker("Thème de l'application", selection: $orbTheme) {
                        Label("Clair", systemImage: "sun.max.fill").tag("clair")
                        Label("Sombre", systemImage: "moon.fill").tag("sombre")
                    }
                    .pickerStyle(.segmented)
                    .animation(.snappy(duration: 0.2), value: orbTheme)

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
}
