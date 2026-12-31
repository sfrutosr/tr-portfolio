import AppKit
import SwiftUI
import TRPortfolioCore

/// Hoja modal de resumen y detección de conflictos antes de confirmar la importación de archivos CSV.
struct CSVImportPreviewSheet: View {
    @Environment(\.colorScheme) private var colorScheme

    let perfilNombre: String
    let preview: CSVImportPreview
    let onConfirm: () -> Void
    let onCancel: () -> Void

    @ViewState private var expandIssues: Bool = false

    private var newCount: Int { preview.nuevasTransacciones.count }
    private var dupCount: Int { preview.duplicadasOmitidas }
    private var issueCount: Int { preview.incidencias.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Cabecera
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "doc.text.magnifyingglass")
                    .font(.title2)
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 34, height: 34)
                    .background(Color.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))

                VStack(alignment: .leading, spacing: 3) {
                    Text("Resumen antes de importar CSV")
                        .font(.title3.bold())
                    Text("Perfil destino: \(perfilNombre) · \(preview.fileNames.joined(separator: ", "))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer()
            }

            // 3 métricas claras: Nuevas / Duplicadas / Incidencias
            HStack(spacing: 10) {
                summaryMetricCard(
                    count: newCount,
                    label: newCount == 1 ? "transacción nueva" : "transacciones nuevas",
                    color: newCount > 0 ? TRTheme.positive(colorScheme) : .secondary,
                    icon: "plus.circle.fill"
                )
                summaryMetricCard(
                    count: dupCount,
                    label: dupCount == 1 ? "duplicada omitida" : "duplicadas omitidas",
                    color: dupCount > 0 ? .blue : .secondary,
                    icon: "doc.on.doc"
                )
                summaryMetricCard(
                    count: issueCount,
                    label: issueCount == 1 ? "error / incompleta" : "errores o incompletas",
                    color: issueCount > 0 ? .orange : .secondary,
                    icon: "exclamationmark.triangle.fill"
                )
            }

            if preview.filasNoInversionOmitidas > 0 {
                Text("Se han filtrado automáticamente \(preview.filasNoInversionOmitidas) filas no relacionadas con inversión (pagos con tarjeta, ingresos de efectivo o canceladas).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if !preview.simbolosSinMapeo.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .foregroundStyle(Color.accentColor)
                        .font(.caption)
                    Text("Al confirmar, se resolverán automáticamente \(preview.simbolosSinMapeo.count) nuevos activos en EUR.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
            }

            // Desplegable opcional con errores o filas incompletas
            if !preview.incidencias.isEmpty {
                DisclosureGroup(
                    isExpanded: $expandIssues,
                    content: {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 6) {
                                ForEach(preview.incidencias) { issue in
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack {
                                            Text("\(issue.fileName) · Línea \(issue.lineNumber)")
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(.orange)
                                            Spacer()
                                        }
                                        Text(issue.reason)
                                            .font(.caption)
                                        if !issue.rawSummary.isEmpty {
                                            Text(issue.rawSummary)
                                                .font(.caption2.monospaced())
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                    }
                                    .padding(8)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                                }
                            }
                            .padding(.top, 6)
                        }
                        .frame(maxHeight: 150)
                    },
                    label: {
                        Text("Ver \(issueCount) \(issueCount == 1 ? "fila con incidencia" : "filas con incidencias")")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.orange)
                    }
                )
                .padding(10)
                .trCard(cornerRadius: 10, thin: true)
            }

            if newCount == 0 {
                Text("No hay transacciones nuevas para añadir; todas las operaciones válidas ya existían en este perfil.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider().opacity(TRTheme.subtleDividerOpacity)

            HStack {
                Button("Cancelar") {
                    onCancel()
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button(newCount > 0 ? "Importar \(newCount) \(newCount == 1 ? "nueva" : "nuevas")" : "Cerrar") {
                    if newCount > 0 {
                        onConfirm()
                    } else {
                        onCancel()
                    }
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 520)
        .background(.ultraThinMaterial)
    }

    private func summaryMetricCard(count: Int, label: String, color: Color, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.caption)
                    .foregroundStyle(color)
                Text("\(count)")
                    .font(.title2.bold())
                    .foregroundStyle(color)
                    .monospacedDigit()
            }
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .trCard(cornerRadius: 10, thin: true)
    }
}

/// Hoja modal nativa para mostrar el resultado de la comprobación de actualizaciones en GitHub Releases.
struct UpdateCheckSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    let currentVersion: String
    let outcome: UpdateCheckOutcome?
    let isChecking: Bool
    let onRetry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if isChecking {
                HStack(spacing: 12) {
                    ProgressView()
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Buscando actualizaciones…")
                            .font(.headline)
                        Text("Consultando GitHub Releases para TR Portfolio v\(currentVersion)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 12)
            } else if let outcome {
                switch outcome {
                case .updateAvailable(let current, let release):
                    HStack(spacing: 10) {
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.title)
                            .foregroundStyle(TRTheme.positive(colorScheme))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Nueva versión disponible: \(release.tagName)")
                                .font(.title3.bold())
                            Text("Versión instalada: v\(current) · Publicado en GitHub Releases")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if !release.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        ScrollView {
                            Text(release.body)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .textSelection(.enabled)
                        }
                        .frame(maxHeight: 190)
                        .padding(12)
                        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
                    }

                    HStack {
                        Button("Más tarde") { dismiss() }
                            .keyboardShortcut(.cancelAction)
                        Spacer()
                        Button {
                            NSWorkspace.shared.open(release.htmlURL)
                            dismiss()
                        } label: {
                            Label("Abrir release en GitHub", systemImage: "safari")
                        }
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                    }

                case .upToDate(let current, let latestTag):
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.title)
                            .foregroundStyle(TRTheme.positive(colorScheme))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("TR Portfolio está actualizado")
                                .font(.title3.bold())
                            Text("Tienes la versión v\(current) (último release publicado: \(latestTag)).")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    HStack {
                        Spacer()
                        Button("Aceptar") { dismiss() }
                            .buttonStyle(.borderedProminent)
                            .keyboardShortcut(.defaultAction)
                    }

                case .failed(let message):
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.title)
                            .foregroundStyle(.orange)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("No se pudo comprobar actualizaciones")
                                .font(.headline)
                            Text(message)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    HStack {
                        Button("Cerrar") { dismiss() }
                            .keyboardShortcut(.cancelAction)
                        Spacer()
                        Button("Reintentar") { onRetry() }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }
        }
        .padding(22)
        .frame(width: 470)
        .background(.ultraThinMaterial)
    }
}
