import SwiftUI
import TRPortfolioCore
import UniformTypeIdentifiers

struct FiscalidadView: View {
    @Environment(PortfolioCoordinator.self) private var coordinator
    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.colorScheme) private var colorScheme

    let perfil: Perfil

    @ViewState private var selectedYear: Int? = nil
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
        let suffix = selectedYear.map(String.init) ?? (l10n.resolved == .en ? "all" : "todos")
        let prefix = l10n.resolved == .en ? "tax-report" : "informe-fiscal"
        return "\(prefix)-\(safeProfile.isEmpty ? "portfolio" : safeProfile)-\(suffix).\(ext)"
    }

    var body: some View {
        let report = coordinator.calcularReporteFiscal(perfil: perfil, year: selectedYear)

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(l10n.t(.fiscalTitle))
                            .font(.title3.bold())
                        Text(l10n.t(.fiscalSubtitle))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Picker(l10n.t(.fiscalYearPicker), selection: $selectedYear) {
                        Text(l10n.t(.fiscalAllYears)).tag(Int?.none)
                        ForEach(report.availableYears, id: \.self) { yr in
                            Text(String(yr)).tag(Int?.some(yr))
                        }
                    }
                    .pickerStyle(.menu)
                    .frame(width: 155)

                    Menu {
                        Button {
                            pdfExportDoc = FiscalPDFDocument(report: report, profileName: perfil.nombre, lang: l10n.resolved)
                            showExportPDF = true
                        } label: {
                            Label(l10n.t(.fiscalExportPDF), systemImage: "doc.richtext")
                        }

                        Button {
                            csvExportDoc = FiscalCSVDocument(report: report, profileName: perfil.nombre, lang: l10n.resolved)
                            showExportCSV = true
                        } label: {
                            Label(l10n.t(.fiscalExportCSV), systemImage: "tablecells")
                        }
                    } label: {
                        Label(l10n.t(.fiscalExportMenu), systemImage: "square.and.arrow.up")
                    }
                    .menuStyle(.borderedButton)
                    .fixedSize()
                    .help(l10n.t(.fiscalExportHelp))
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 210), spacing: 14)], spacing: 14) {
                    let lotWord = report.closedSales.count == 1
                        ? l10n.t(.fiscalKpiFIFOLotSingular)
                        : l10n.t(.fiscalKpiFIFOLotPlural)
                    fiscalKPICard(
                        title: l10n.t(.fiscalKpiFIFOTitle),
                        value: report.closedSales.isEmpty
                            ? l10n.eur(0, privacy: privacy)
                            : l10n.signedEur(report.totalCapitalGain, privacy: privacy),
                        valueColor: report.closedSales.isEmpty
                            ? .primary
                            : (report.totalCapitalGain >= 0 ? positiveColor : negativeColor),
                        subtitle: l10n.t(.fiscalKpiFIFOSubFmt, report.closedSales.count, lotWord, l10n.eur(report.totalAcquisition, privacy: privacy))
                    )

                    fiscalKPICard(
                        title: l10n.t(.fiscalKpiDivTitle),
                        value: l10n.eur(report.dividendsGross, privacy: privacy),
                        valueColor: .primary,
                        subtitle: l10n.t(.fiscalKpiTaxNetFmt, l10n.eur(report.dividendsTax, privacy: privacy), l10n.eur(report.dividendsNet, privacy: privacy), report.dividendsCount)
                    )

                    fiscalKPICard(
                        title: l10n.t(.fiscalKpiIntTitle),
                        value: l10n.eur(report.interestGross, privacy: privacy),
                        valueColor: .primary,
                        subtitle: l10n.t(.fiscalKpiTaxNetFmt, l10n.eur(report.interestTax, privacy: privacy), l10n.eur(report.interestNet, privacy: privacy), report.interestCount)
                    )

                    fiscalKPICard(
                        title: l10n.t(.fiscalKpiPassiveTotalTitle),
                        value: l10n.eur(report.passiveTotalGross, privacy: privacy),
                        valueColor: report.passiveTotalGross > 0 ? positiveColor : .primary,
                        subtitle: l10n.t(.fiscalKpiPassiveSubFmt, l10n.eur(report.passiveTotalTax, privacy: privacy), l10n.eur(report.passiveTotalNet, privacy: privacy))
                    )
                }

                VStack(spacing: 0) {
                    HStack {
                        Text(l10n.t(.fiscalClosedSalesTitle))
                            .font(.headline)
                        Spacer()
                        if !report.closedSales.isEmpty {
                            Text(l10n.t(.fiscalTotalTransmissionFmt, l10n.eur(report.totalTransmission, privacy: privacy)))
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
                            Text(l10n.t(.fiscalNoSales))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(36)
                    } else {
                        Divider().opacity(TRTheme.subtleDividerOpacity)
                        HStack(spacing: 12) {
                            Text(l10n.t(.fiscalColBuySell))
                                .frame(width: 112, alignment: .leading)
                            Text(l10n.t(.fiscalColAsset))
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text(l10n.t(.fiscalColShares))
                                .frame(width: 96, alignment: .trailing)
                            Text(l10n.t(.fiscalColAcquisition))
                                .frame(width: 112, alignment: .trailing)
                            Text(l10n.t(.fiscalColTransmission))
                                .frame(width: 112, alignment: .trailing)
                            Text(l10n.t(.fiscalColResult))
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
                                        Text(l10n.date(row.sellDateISO))
                                            .font(.subheadline.weight(.semibold))
                                            .monospacedDigit()
                                        Text(l10n.t(.fiscalBuyPrefixFmt, l10n.date(row.buyDateISO)))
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
                                             ? "\(row.simbolo) · \(l10n.t(.feesPrefixFmt, l10n.eur(row.comisionesIncluidas, privacy: privacy)))"
                                             : row.simbolo)
                                            .font(.caption.monospaced())
                                            .foregroundStyle(.secondary)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                    Text(l10n.shares(row.participaciones, privacy: privacy))
                                        .monospacedDigit()
                                        .frame(width: 96, alignment: .trailing)

                                    Text(l10n.eur(row.valorAdquisicion, privacy: privacy))
                                        .monospacedDigit()
                                        .frame(width: 112, alignment: .trailing)

                                    Text(l10n.eur(row.valorTransmision, privacy: privacy))
                                        .monospacedDigit()
                                        .frame(width: 112, alignment: .trailing)

                                    Text(l10n.signedEur(row.resultadoEur, privacy: privacy))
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

                Text(l10n.t(.fiscalDisclaimer))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(24)
        }
        .navigationTitle(l10n.t(.navFiscalidadFmt, perfil.nombre))
        .fileExporter(
            isPresented: $showExportPDF,
            document: pdfExportDoc,
            contentType: .pdf,
            defaultFilename: defaultExportFilename(ext: "pdf")
        ) { result in
            switch result {
            case .success(let url):
                coordinator.errorMessage = nil
                coordinator.statusMessage = l10n.t(.fiscalExportPDFSuccessFmt, url.lastPathComponent)
            case .failure(let error):
                coordinator.errorMessage = l10n.t(.fiscalExportPDFErrorFmt, error.localizedDescription)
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
                        coordinator.statusMessage = l10n.t(.fiscalExportCSVSuccessFmt, url.lastPathComponent)
                    case .failure(let error):
                        coordinator.errorMessage = l10n.t(.fiscalExportCSVErrorFmt, error.localizedDescription)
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
