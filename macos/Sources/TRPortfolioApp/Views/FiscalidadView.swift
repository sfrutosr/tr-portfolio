import SwiftUI
import TRPortfolioCore

struct FiscalidadView: View {
    @Environment(PortfolioCoordinator.self) private var coordinator
    @Environment(\.colorScheme) private var colorScheme

    let perfil: Perfil

    @ViewState private var selectedYear: Int? = nil // nil = Todos los años

    private var positiveColor: Color {
        colorScheme == .dark
            ? Color(red: 0.0, green: 0.706, blue: 0.392)
            : Color(red: 0.0, green: 0.600, blue: 0.333)
    }

    private var negativeColor: Color {
        colorScheme == .dark
            ? Color(red: 1.0, green: 0.231, blue: 0.188)
            : Color(red: 0.882, green: 0.114, blue: 0.282)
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
                }

                // Tarjetas KPI fiscales
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 210), spacing: 14)], spacing: 14) {
                    fiscalKPICard(
                        title: "Ganancia/Pérdida FIFO",
                        value: report.closedSales.isEmpty
                            ? TRFormatters.formatEUR(0)
                            : TRFormatters.formatSignedEUR(report.totalCapitalGain),
                        valueColor: report.closedSales.isEmpty
                            ? .primary
                            : (report.totalCapitalGain >= 0 ? positiveColor : negativeColor),
                        subtitle: "\(report.closedSales.count) \(report.closedSales.count == 1 ? "lote vendido" : "lotes vendidos") · Adq: \(TRFormatters.formatEUR(report.totalAcquisition))"
                    )

                    fiscalKPICard(
                        title: "Dividendos (bruto)",
                        value: TRFormatters.formatEUR(report.dividendsGross),
                        valueColor: .primary,
                        subtitle: "Ret: \(TRFormatters.formatEUR(report.dividendsTax)) · Neto: \(TRFormatters.formatEUR(report.dividendsNet)) (\(report.dividendsCount))"
                    )

                    fiscalKPICard(
                        title: "Intereses (bruto)",
                        value: TRFormatters.formatEUR(report.interestGross),
                        valueColor: .primary,
                        subtitle: "Ret: \(TRFormatters.formatEUR(report.interestTax)) · Neto: \(TRFormatters.formatEUR(report.interestNet)) (\(report.interestCount))"
                    )

                    fiscalKPICard(
                        title: "Total ingresos pasivos",
                        value: TRFormatters.formatEUR(report.passiveTotalGross),
                        valueColor: report.passiveTotalGross > 0 ? positiveColor : .primary,
                        subtitle: "Retenciones: \(TRFormatters.formatEUR(report.passiveTotalTax)) · Neto: \(TRFormatters.formatEUR(report.passiveTotalNet))"
                    )
                }

                // Tabla de ventas cerradas FIFO
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Ventas cerradas (criterio FIFO)")
                            .font(.headline)
                        Spacer()
                        if !report.closedSales.isEmpty {
                            Text("Transmisión total: \(TRFormatters.formatEUR(report.totalTransmission))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }

                    if report.closedSales.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "doc.text.magnifyingglass")
                                .font(.title2)
                                .foregroundStyle(.secondary)
                            Text("No hay ventas cerradas (SELL) en el ejercicio seleccionado.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(32)
                    } else {
                        Table(report.closedSales) {
                            TableColumn("Compra") { row in
                                Text(TRFormatters.formatISODateToES(row.buyDateISO))
                                    .monospacedDigit()
                            }
                            .width(min: 86, ideal: 92, max: 105)

                            TableColumn("Venta") { row in
                                Text(TRFormatters.formatISODateToES(row.sellDateISO))
                                    .monospacedDigit()
                            }
                            .width(min: 86, ideal: 92, max: 105)

                            TableColumn("Activo") { row in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(row.nombre)
                                        .fontWeight(.semibold)
                                        .lineLimit(1)
                                    Text(row.comisionesIncluidas > 0
                                         ? "\(row.simbolo) · Com: \(TRFormatters.formatEUR(row.comisionesIncluidas))"
                                         : row.simbolo)
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)
                                }
                            }

                            TableColumn("Participaciones") { row in
                                Text(TRFormatters.formatShares(row.participaciones))
                                    .monospacedDigit()
                                    .frame(maxWidth: .infinity, alignment: .trailing)
                            }

                            TableColumn("Valor adq.") { row in
                                Text(TRFormatters.formatEUR(row.valorAdquisicion))
                                    .monospacedDigit()
                                    .frame(maxWidth: .infinity, alignment: .trailing)
                            }

                            TableColumn("Valor transm.") { row in
                                Text(TRFormatters.formatEUR(row.valorTransmision))
                                    .monospacedDigit()
                                    .frame(maxWidth: .infinity, alignment: .trailing)
                            }

                            TableColumn("Resultado") { row in
                                Text(TRFormatters.formatSignedEUR(row.resultadoEur))
                                    .fontWeight(.semibold)
                                    .foregroundStyle(row.resultadoEur >= 0 ? positiveColor : negativeColor)
                                    .monospacedDigit()
                                    .frame(maxWidth: .infinity, alignment: .trailing)
                            }
                        }
                        .frame(minHeight: min(420, CGFloat(max(3, report.closedSales.count + 1)) * 42))
                    }
                }
                .padding(18)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                )

                Text("Resumen informativo basado en método FIFO sobre tus CSV importados (incluyendo splits y comisiones). Verifica siempre con el informe fiscal oficial de Trade Republic antes de presentar el IRPF.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(24)
        }
        .navigationTitle("Fiscalidad · \(perfil.nombre)")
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
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }
}
