import SwiftUI
import UIKit

struct ContentView: View {
    @AppStorage("counter") private var counter = 0
    @AppStorage("note") private var note = ""

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "fr_FR")
        formatter.dateStyle = .long
        formatter.timeStyle = .none
        return formatter
    }()

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "fr_FR")
        formatter.dateStyle = .none
        formatter.timeStyle = .medium
        return formatter
    }()

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                header
                counterCard
                noteCard
                infoCard
                footer
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 32)
        }
        .background(Color(UIColor.systemGroupedBackground).ignoresSafeArea())
    }

    // MARK: - En-tête

    private var header: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.18, green: 0.42, blue: 0.98),
                                Color(red: 0.29, green: 0.18, blue: 0.86)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 84, height: 84)
                    .shadow(color: Color.blue.opacity(0.30), radius: 12, x: 0, y: 6)

                Image(systemName: "shippingbox.fill")
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundColor(.white)
            }

            Text("TestPerso")
                .font(.system(size: 30, weight: .bold, design: .rounded))

            Text("App de test installée et re-signée via SideStore")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 8)
    }

    // MARK: - Cartes

    private var counterCard: some View {
        VStack(spacing: 14) {
            HStack {
                Label("Compteur persistant", systemImage: "number")
                    .font(.headline)
                Spacer()
                Text("UserDefaults")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(UIColor.tertiarySystemFill))
                    .clipShape(Capsule())
            }

            Text("\(counter)")
                .font(.system(size: 68, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.blue)
                .padding(.vertical, 4)
                .animation(.spring(response: 0.25, dampingFraction: 0.7), value: counter)

            HStack(spacing: 12) {
                Button {
                    counter = max(0, counter - 1)
                } label: {
                    Label("Moins", systemImage: "minus")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.bordered)
                .tint(.blue)

                Button {
                    counter += 1
                } label: {
                    Label("Plus", systemImage: "plus")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
            }

            Button("Réinitialiser le compteur") {
                counter = 0
            }
            .font(.footnote.weight(.medium))
            .foregroundColor(.secondary)
        }
        .cardStyle()
    }

    private var noteCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Note persistante", systemImage: "note.text")
                .font(.headline)

            TextField("Écris une note…", text: $note)
                .textFieldStyle(.roundedBorder)

            Text("Cette note est stockée dans UserDefaults : elle doit survivre à un refresh et à une mise à jour de l'app.")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .cardStyle()
    }

    private var infoCard: some View {
        VStack(spacing: 0) {
            Label("Informations", systemImage: "info.circle")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 12)

            infoRow(icon: "tag.fill", title: "Version", value: appVersion)
            rowDivider
            infoRow(icon: "iphone", title: "iOS", value: UIDevice.current.systemVersion)
            rowDivider
            infoRow(icon: "calendar", title: "Date", value: formattedDate(Date()))
            rowDivider

            TimelineView(.periodic(from: Date(), by: 1)) { context in
                infoRow(icon: "clock.fill", title: "Heure", value: formattedTime(context.date))
            }
        }
        .cardStyle()
    }

    private var rowDivider: some View {
        Divider().padding(.vertical, 10)
    }

    private var footer: some View {
        VStack(spacing: 6) {
            Label("Signature gratuite : 7 jours", systemImage: "checkmark.shield.fill")
                .font(.footnote.weight(.semibold))
                .foregroundColor(.green)
            Text("Garde LocalDevVPN connecté et ouvre SideStore deux fois par semaine pour prolonger la signature.")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 4)
    }

    // MARK: - Helpers

    private var appVersion: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "\(short) (\(build))"
    }

    private func infoRow(icon: String, title: String, value: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.footnote)
                .foregroundColor(.blue)
                .frame(width: 20)
            Text(title)
                .font(.subheadline)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.trailing)
        }
    }

    private func formattedDate(_ date: Date) -> String {
        Self.dateFormatter.string(from: date)
    }

    private func formattedTime(_ date: Date) -> String {
        Self.timeFormatter.string(from: date)
    }
}

private extension View {
    func cardStyle() -> some View {
        self
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(UIColor.secondarySystemGroupedBackground))
            .cornerRadius(20)
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}
