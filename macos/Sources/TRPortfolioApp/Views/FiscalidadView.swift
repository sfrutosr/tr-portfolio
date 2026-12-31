import SwiftUI
import TRPortfolioCore
import UniformTypeIdentifiers

struct FiscalidadView: View {
    @Environment(PortfolioCoordinator.self) private var coordinator
    @Environment(\.colorScheme) private var colorScheme

    let perfil: Perfil

    @ViewState private var selectedYear: Int? = nil // nil = Todos los años
    @ViewState private var hoveredSaleID: String?
    @ViewState private var showExportCSV = false
    @ViewState private var showExportPDF = false
    @ViewState private var csvExportDoc: FiscalCSVDocument?
    @ViewState private var pdfExportDoc: FiscalPDFDocument?

    private var privacy: Bool { coordinator.privacyMode }
    private var positiveColor: Color { TRTheme.positive(colorScheme) }
    private var negativeColor: Color { TRTheme.negative(colorScheme) }

    private func defaultExportFilename(ext: String) -> String {
        let safeProfile = perfil.nombre
            .lowercased()
            .replacingOccurrences(of: " ", with: "-")
            .filter { $0.isLetter || $0.isNumber || $0 == "-" }
        let suffix = selectedYear.map(String.init) ?? "todos"
        return "informe-fiscal-\(safeProfile.isEmpty ? "cartera" : safeProfile)-\(suffix).\(ext)"
    }

    var body: some View {
        let report = coordinator.calcularReporteFiscal(perfil: perfil, year: selectedYear)

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Cabecera con selector de ejercicio fiscal
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Resumen fiscal anual (IRPF · FIFO)")
                            .font(.title3.bold())
                        Text("Ganancias/pérdidas patrimoniales cerradas e ingresos pasivos del ejercicio")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Picker("Ejercicio", selection: $selectedYear) {
                        Text("Todos los años").tag(Int?.none)
                        ForEach(report.availableYears, id: \.self) { yr in
                            Text(String(yr)).tag(Int?.some(yr))
                        }
                    }
                    .pickerStyle(.menu)
                    .frame(width: 155)

                    Menu {
                        Button {
                            pdfExportDoc = FiscalPDFDocument(report: report, profileName: perfil.nombre)
                            showExportPDF = true
                        } label: {
                            Label("Exportar informe en PDF…", systemImage: "doc.richtext")
                        }

                        Button {
                            csvExportDoc = FiscalCSVDocument(report: report, profileName: perfil.nombre)
                            showExportCSV = true
                        } label: {
                            Label("Exportar informe en CSV…", systemImage: "tablecells")
                        }
                    } label: {
                        Label("Exportar informe", systemImage: "square.and.arrow.up")
                    }
                    .menuStyle(.borderedButton)
                    .fixedSize()
                    .help("Exportar el resumen fiscal del ejercicio seleccionado en PDF o CSV")
                }

                // Tarjetas KPI fiscales
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 210), spacing: 14)], spacing: 14) {
                    fiscalKPICard(
                        title: "Ganancia/Pérdida FIFO",
                        value: report.closedSales.isEmpty
                            ? TRFormatters.formatEUR(0, privacy: privacy)
                            : TRFormatters.formatSignedEUR(report.totalCapitalGain, privacy: privacy),
                        valueColor: report.closedSales.isEmpty
                            ? .primary
                            : (report.totalCapitalGain >= 0 ? positiveColor : negativeColor),
                        subtitle: "\(report.closedSales.count) \(report.closedSales.count == 1 ? "lote vendido" : "lotes vendidos") · Adq: \(TRFormatters.formatEUR(report.totalAcquisition, privacy: privacy))"
                    )

                    fiscalKPICard(
                        title: "Dividendos (bruto)",
                        value: TRFormatters.formatEUR(report.dividendsGross, privacy: privacy),
                        valueColor: .primary,
                        subtitle: "Ret: \(TRFormatters.formatEUR(report.dividendsTax, privacy: privacy)) · Neto: \(TRFormatters.formatEUR(report.dividendsNet, privacy: privacy)) (\(report.dividendsCount))"
                    )

                    fiscalKPICard(
                        title: "Intereses (bruto)",
                        value: TRFormatters.formatEUR(report.interestGross, privacy: privacy),
                        valueColor: .primary,
                        subtitle: "Ret: \(TRFormatters.formatEUR(report.interestTax, privacy: privacy)) · Neto: \(TRFormatters.formatEUR(report.interestNet, privacy: privacy)) (\(report.interestCount))"
                    )

                    fiscalKPICard(
                        title: "Total ingresos pasivos",
                        value: TRFormatters.formatEUR(report.passiveTotalGross, privacy: privacy),
                        valueColor: report.passiveTotalGross > 0 ? positiveColor : .primary,
                        subtitle: "Retenciones: \(TRFormatters.formatEUR(report.passiveTotalTax, privacy: privacy)) · Neto: \(TRFormatters.formatEUR(report.passiveTotalNet, privacy: privacy))"
                    )
                }

                // Ventas cerradas FIFO con tabla limpia sin cajas rígidas
                VStack(spacing: 0) {
                    HStack {
                        Text("Ventas cerradas (criterio FIFO)")
                            .font(.headline)
                        Spacer()
                        if !report.closedSales.isEmpty {
                            Text("Transmisión total: \(TRFormatters.formatEUR(report.totalTransmission, privacy: privacy))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)

                    if report.closedSales.isEmpty {
                        Divider().opacity(TRTheme.subtleDividerOpacity)
                        VStack(spacing: 8) {
                            Image(systemName: "doc.text.magnifyingglass")
                                .font(.title2)
                                .foregroundStyle(.secondary)
                            Text("No hay ventas cerradas (SELL) en el ejercicio seleccionado.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(36)
                    } else {
                        Divider().opacity(TRTheme.subtleDividerOpacity)
                        // Cabecera de columnas
                        HStack(spacing: 12) {
                            Text("COMPRA / VENTA")
                                .frame(width: 112, alignment: .leading)
                            Text("ACTIVO")
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text("TÍTULOS")
                                .frame(width: 96, alignment: .trailing)
                            Text("ADQUISICIÓN")
                                .frame(width: 112, alignment: .trailing)
                            Text("TRANSMISIÓN")
                                .frame(width: 112, alignment: .trailing)
                            Text("RESULTADO")
                                .frame(width: 112, alignment: .trailing)
                        }
                        .font(.caption2.weight(.semibold))
                        .tracking(0.4)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(Color.primary.opacity(0.025))

                        Divider().opacity(TRTheme.subtleDividerOpacity)

                        LazyVStack(spacing: 0) {
                            ForEach(Array(report.closedSales.enumerated()), id: \.element.id) { idx, row in
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(TRFormatters.formatISODateToES(row.sellDateISO))
                                            .font(.subheadline.weight(.semibold))
                                            .monospacedDigit()
                                        Text("C: \(TRFormatters.formatISODateToES(row.buyDateISO))")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .monospacedDigit()
                                    }
                                    .frame(width: 112, alignment: .leading)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(row.nombre)
                                            .font(.body.weight(.semibold))
                                            .lineLimit(1)
                                        Text(row.comisionesIncluidas > 0
                                             ? "\(row.simbolo) · Com: \(TRFormatters.formatEUR(row.comisionesIncluidas, privacy: privacy))"
                                             : row.simbolo)
                                            .font(.caption.monospaced())
                                            .foregroundStyle(.secondary)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                    Text(TRFormatters.formatShares(row.participaciones))
                                        .monospacedDigit()
                                        .frame(width: 96, alignment: .trailing)

                                    Text(TRFormatters.formatEUR(row.valorAdquisicion, privacy: privacy))
                                        .monospacedDigit()
                                        .frame(width: 112, alignment: .trailing)

                                    Text(TRFormatters.formatEUR(row.valorTransmision, privacy: privacy))
                                        .monospacedDigit()
                                        .frame(width: 112, alignment: .trailing)

                                    Text(TRFormatters.formatSignedEUR(row.resultadoEur, privacy: privacy))
                                        .fontWeight(.semibold)
                                        .foregroundStyle(row.resultadoEur >= 0 ? positiveColor : negativeColor)
                                        .monospacedDigit()
                                        .frame(width: 112, alignment: .trailing)
                                }
                                .padding(.horizontal, 18)
                                .padding(.vertical, 10)
                                .background(hoveredSaleID == row.id ? TRTheme.rowHover : Color.clear)
                                .onHover { hovering in
                                    hoveredSaleID = hovering ? row.id : (hoveredSaleID == row.id ? nil : hoveredSaleID)
                                }

                                if idx < report.closedSales.count - 1 {
                                    Divider()
                                        .opacity(TRTheme.subtleDividerOpacity)
                                        .padding(.horizontal, 16)
                                }
                            }
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .trCard(cornerRadius: 16)

                Text("Resumen informativo basado en método FIFO sobre tus CSV importados (incluyendo splits y comisiones). Verifica siempre con el informe fiscal oficial de Trade Republic antes de presentar el IRPF.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(24)
        }
        .navigationTitle("Fiscalidad · \(perfil.nombre)")
        .fileExporter(
            isPresented: $showExportPDF,
            document: pdfExportDoc,
            contentType: .pdf,
            defaultFilename: defaultExportFilename(ext: "pdf")
        ) { result in
            switch result {
            case .success(let url):
                coordinator.errorMessage = nil
                coordinator.statusMessage = "Informe fiscal PDF exportado en \(url.lastPathComponent)"
            case .failure(let error):
                coordinator.errorMessage = "Error al exportar informe PDF: \(error.localizedDescription)"
            }
        }
        .background(
            Color.clear
                .fileExporter(
                    isPresented: $showExportCSV,
                    document: csvExportDoc,
                    contentType: .commaSeparatedText,
                    defaultFilename: defaultExportFilename(ext: "csv")
                ) { result in
                    switch result {
                    case .success(let url):
                        coordinator.errorMessage = nil
                        coordinator.statusMessage = "Informe fiscal CSV exportado en \(url.lastPathComponent)"
                    case .failure(let error):
                        coordinator.errorMessage = "Error al exportar informe CSV: \(error.localizedDescription)"
                    }
                }
        )
    }

    private func fiscalKPICard(title: String, value: String, valueColor: Color, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.bold())
                .foregroundStyle(valueColor)
                .monospacedDigit()
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(15)
        .trCard(cornerRadius: 12, thin: true)
    }
}
