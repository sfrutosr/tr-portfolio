import SwiftUI

struct PhasePlaceholderView: View {
    let title: String
    let subtitle: String
    let icon: String

    var body: some View {
        ContentUnavailableView(
            title,
            systemImage: icon,
            description: Text(subtitle)
        )
        .navigationTitle(title)
    }
}

struct CreateProfileSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(LocalizationManager.self) private var l10n
    @ViewState private var nombre: String = ""
    let onCreate: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(l10n.t(.createProfileTitle))
                .font(.title3.bold())

            TextField(l10n.t(.createProfilePlaceholder), text: $nombre)
                .textFieldStyle(.roundedBorder)

            HStack {
                Spacer()
                Button(l10n.t(.commonCancel)) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button(l10n.t(.commonCreate)) {
                    let clean = nombre.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !clean.isEmpty else { return }
                    onCreate(clean)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(nombre.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 380)
    }
}
