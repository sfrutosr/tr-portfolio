import SwiftUI

struct PhasePlaceholderView: View {
    let title: String
    let subtitle: String
    let icon: String

    var body: some View {
        ContentUnavailableView(
            title,
            systemImage: icon,
            description: Text("\(subtitle)\n\nDisponible en las siguientes fases de la app nativa.")
        )
        .navigationTitle(title)
    }
}

struct CreateProfileSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ViewState private var nombre: String = ""
    let onCreate: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Nuevo perfil")
                .font(.title3.bold())

            TextField("Nombre del perfil (ej. Personal, Pareja, Ahorro...)", text: $nombre)
                .textFieldStyle(.roundedBorder)

            HStack {
                Spacer()
                Button("Cancelar") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("Crear") {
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
