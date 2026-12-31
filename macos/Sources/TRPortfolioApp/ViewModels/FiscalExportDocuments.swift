import AppKit
import CoreGraphics
import Foundation
import SwiftUI
import TRPortfolioCore
import UniformTypeIdentifiers

/// Documento `FileDocument` para exportar el informe fiscal en formato CSV (ES / EN).
struct FiscalCSVDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.commaSeparatedText] }

    let csvData: Data

    init(report: FiscalYearReport, profileName: String, lang: ResolvedLanguage = .es) {
        let text = FiscalExportEngine.generateCSV(report: report, profileName: profileName, lang: lang)
        self.csvData = Data(text.utf8)
    }

    init(configuration: ReadConfiguration) throws {
        self.csvData = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: csvData)
    }
}

/// Documento `FileDocument` para exportar el informe fiscal maquetado en PDF nativo A4 (ES / EN).
struct FiscalPDFDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.pdf] }

    let pdfData: Data

    init(report: FiscalYearReport, profileName: String, lang: ResolvedLanguage = .es) {
        self.pdfData = FiscalPDFRenderer.render(report: report, profileName: profileName, lang: lang)
    }

    init(configuration: ReadConfiguration) throws {
        self.pdfData = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: pdfData)
    }
}

/// Generador nativo de informes fiscales en PDF (A4, CoreGraphics + AppKit, multipágina automática, ES/EN).
enum FiscalPDFRenderer {
    private static let pageWidth: CGFloat = 595.2
    private static let pageHeight: CGFloat = 841.8
    private static let marginX: CGFloat = 40
    private static let marginTop: CGFloat = 42
    private static let marginBottom: CGFloat = 54
    private static let contentWidth: CGFloat = pageWidth - (marginX * 2)

    private static let emeraldColor = NSColor(red: 0.0, green: 0.60, blue: 0.33, alpha: 1.0)
    private static let redColor = NSColor(red: 0.85, green: 0.12, blue: 0.25, alpha: 1.0)
    private static let primaryText = NSColor(calibratedWhite: 0.10, alpha: 1.0)
    private static let secondaryText = NSColor(calibratedWhite: 0.42, alpha: 1.0)
    private static let cardFill = NSColor(calibratedWhite: 0.965, alpha: 1.0)
    private static let headerFill = NSColor(calibratedWhite: 0.935, alpha: 1.0)
    private static let altRowFill = NSColor(calibratedWhite: 0.982, alpha: 1.0)
    private static let hairlineStroke = NSColor(calibratedWhite: 0.84, alpha: 1.0)

    static func render(
        report: FiscalYearReport,
        profileName: String,
        generatedAt: Date = Date(),
        lang: ResolvedLanguage = .es
    ) -> Data {
        let output = NSMutableData()
        var mediaBox = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)

        guard let consumer = CGDataConsumer(data: output as CFMutableData),
              let ctx = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else {
            return Data()
        }

        func t(_ key: L10nKey) -> String { L10n.tr(key, lang: lang) }
        func tf(_ key: L10nKey, _ args: CVarArg...) -> String { L10n.format(key, arguments: args, lang: lang) }
        func eur(_ v: Double) -> String { TRFormatters.formatEUR(v, lang: lang) }
        func signedEur(_ v: Double) -> String { TRFormatters.formatSignedEUR(v, lang: lang) }
        func fmtDate(_ iso: String) -> String { TRFormatters.formatISODate(iso, lang: lang) }

        let yearLabel = report.selectedYear.map(String.init) ?? t(.fiscalAllYears)
        let df = DateFormatter()
        df.locale = lang.locale
        df.dateStyle = .medium
        df.timeStyle = .short
        let generatedText = df.string(from: generatedAt)

        var currentPage = 0
        var cursorY: CGFloat = marginTop

        func beginPage() {
            currentPage += 1
            ctx.beginPDFPage(nil)
            ctx.saveGState()
            ctx.translateBy(x: 0, y: pageHeight)
            ctx.scaleBy(x: 1, y: -1)
            cursorY = marginTop
        }

        func endPage() {
            drawFooter(pageNumber: currentPage, lang: lang, in: ctx)
            ctx.restoreGState()
            ctx.endPDFPage()
        }

        func ensureSpace(_ needed: CGFloat, repeatSalesHeader: Bool = false) {
            if cursorY + needed > pageHeight - marginBottom {
                endPage()
                beginPage()
                if repeatSalesHeader {
                    drawSectionTitle(t(.pdfSection1ContTitle), atY: &cursorY, in: ctx)
                    drawSalesTableHeader(atY: &cursorY, lang: lang, in: ctx)
                }
            }
        }

        beginPage()

        ctx.setFillColor(emeraldColor.cgColor)
        ctx.fill(CGRect(x: marginX, y: cursorY, width: 38, height: 3.5))
        cursorY += 12

        drawText(
            t(.pdfReportTitle),
            rect: CGRect(x: marginX, y: cursorY, width: contentWidth, height: 24),
            font: .systemFont(ofSize: 17, weight: .bold),
            color: primaryText,
            alignment: .left,
            in: ctx
        )
        cursorY += 23

        drawText(
            tf(.pdfMetaFmt, profileName, yearLabel, generatedText),
            rect: CGRect(x: marginX, y: cursorY, width: contentWidth, height: 15),
            font: .systemFont(ofSize: 9.5, weight: .regular),
            color: secondaryText,
            alignment: .left,
            in: ctx
        )
        cursorY += 22

        drawLine(from: CGPoint(x: marginX, y: cursorY), to: CGPoint(x: marginX + contentWidth, y: cursorY), in: ctx)
        cursorY += 16

        let gap: CGFloat = 10
        let cardW = (contentWidth - gap * 3) / 4.0
        let cardH: CGFloat = 68

        let lotWord = report.closedSales.count == 1 ? t(.fiscalKpiFIFOLotSingular) : t(.fiscalKpiFIFOLotPlural)
        let kpis: [(title: String, value: String, color: NSColor, sub: String)] = [
            (
                t(.fiscalKpiFIFOTitle),
                report.closedSales.isEmpty ? eur(0) : signedEur(report.totalCapitalGain),
                report.closedSales.isEmpty ? primaryText : (report.totalCapitalGain >= 0 ? emeraldColor : redColor),
                tf(.fiscalKpiFIFOSubFmt, report.closedSales.count, lotWord, eur(report.totalAcquisition))
            ),
            (
                t(.fiscalKpiDivTitle),
                eur(report.dividendsGross),
                primaryText,
                tf(.fiscalKpiTaxNetFmt, eur(report.dividendsTax), eur(report.dividendsNet), report.dividendsCount)
            ),
            (
                t(.fiscalKpiIntTitle),
                eur(report.interestGross),
                primaryText,
                tf(.fiscalKpiTaxNetFmt, eur(report.interestTax), eur(report.interestNet), report.interestCount)
            ),
            (
                t(.fiscalKpiPassiveTotalTitle),
                eur(report.passiveTotalGross),
                report.passiveTotalGross > 0 ? emeraldColor : primaryText,
                tf(.fiscalKpiPassiveSubFmt, eur(report.passiveTotalTax), eur(report.passiveTotalNet))
            )
        ]

        for (idx, kpi) in kpis.enumerated() {
            let x = marginX + CGFloat(idx) * (cardW + gap)
            let rect = CGRect(x: x, y: cursorY, width: cardW, height: cardH)
            drawRoundedCard(rect: rect, fill: cardFill, stroke: hairlineStroke, radius: 7, in: ctx)

            drawText(
                kpi.title,
                rect: CGRect(x: x + 9, y: cursorY + 8, width: cardW - 18, height: 13),
                font: .systemFont(ofSize: 8, weight: .medium),
                color: secondaryText,
                alignment: .left,
                in: ctx
            )
            drawText(
                kpi.value,
                rect: CGRect(x: x + 9, y: cursorY + 23, width: cardW - 18, height: 20),
                font: .monospacedDigitSystemFont(ofSize: 13, weight: .bold),
                color: kpi.color,
                alignment: .left,
                in: ctx
            )
            drawText(
                kpi.sub,
                rect: CGRect(x: x + 9, y: cursorY + 45, width: cardW - 18, height: 18),
                font: .systemFont(ofSize: 7.2, weight: .regular),
                color: secondaryText,
                alignment: .left,
                in: ctx
            )
        }
        cursorY += cardH + 22

        drawSectionTitle(t(.pdfSection1Title), atY: &cursorY, in: ctx)

        if report.closedSales.isEmpty {
            let box = CGRect(x: marginX, y: cursorY, width: contentWidth, height: 38)
            drawRoundedCard(rect: box, fill: cardFill, stroke: hairlineStroke, radius: 6, in: ctx)
            drawText(
                t(.pdfNoSalesBox),
                rect: CGRect(x: marginX + 12, y: cursorY + 12, width: contentWidth - 24, height: 16),
                font: .systemFont(ofSize: 9.5, weight: .regular),
                color: secondaryText,
                alignment: .left,
                in: ctx
            )
            cursorY += 54
        } else {
            drawSalesTableHeader(atY: &cursorY, lang: lang, in: ctx)

            let rowH: CGFloat = 24
            for (idx, row) in report.closedSales.enumerated() {
                ensureSpace(rowH + 4, repeatSalesHeader: true)

                if idx % 2 == 1 {
                    ctx.setFillColor(altRowFill.cgColor)
                    ctx.fill(CGRect(x: marginX, y: cursorY, width: contentWidth, height: rowH))
                }

                let cols = salesColumnRects(y: cursorY + 4, height: rowH - 6)
                drawText(fmtDate(row.buyDateISO), rect: cols[0], font: .monospacedDigitSystemFont(ofSize: 8.2, weight: .regular), color: secondaryText, alignment: .left, in: ctx)
                drawText(fmtDate(row.sellDateISO), rect: cols[1], font: .monospacedDigitSystemFont(ofSize: 8.2, weight: .medium), color: primaryText, alignment: .left, in: ctx)

                let assetLabel = "\(row.nombre) (\(row.simbolo))"
                drawText(assetLabel, rect: cols[2], font: .systemFont(ofSize: 8.2, weight: .medium), color: primaryText, alignment: .left, lineBreak: .byTruncatingTail, in: ctx)
                drawText(TRFormatters.formatShares(row.participaciones, lang: lang), rect: cols[3], font: .monospacedDigitSystemFont(ofSize: 8.2, weight: .regular), color: primaryText, alignment: .right, in: ctx)
                drawText(eur(row.valorAdquisicion), rect: cols[4], font: .monospacedDigitSystemFont(ofSize: 8.2, weight: .regular), color: primaryText, alignment: .right, in: ctx)
                drawText(eur(row.valorTransmision), rect: cols[5], font: .monospacedDigitSystemFont(ofSize: 8.2, weight: .regular), color: primaryText, alignment: .right, in: ctx)
                drawText(eur(row.comisionesIncluidas), rect: cols[6], font: .monospacedDigitSystemFont(ofSize: 8.0, weight: .regular), color: secondaryText, alignment: .right, in: ctx)
                drawText(
                    signedEur(row.resultadoEur),
                    rect: cols[7],
                    font: .monospacedDigitSystemFont(ofSize: 8.2, weight: .bold),
                    color: row.resultadoEur >= 0 ? emeraldColor : redColor,
                    alignment: .right,
                    in: ctx
                )

                cursorY += rowH
                drawLine(from: CGPoint(x: marginX, y: cursorY), to: CGPoint(x: marginX + contentWidth, y: cursorY), alpha: 0.45, in: ctx)
            }

            ensureSpace(28, repeatSalesHeader: false)
            ctx.setFillColor(headerFill.cgColor)
            ctx.fill(CGRect(x: marginX, y: cursorY, width: contentWidth, height: 24))
            let totalFees = report.closedSales.reduce(0.0) { $0 + $1.comisionesIncluidas }
            let tCols = salesColumnRects(y: cursorY + 5, height: 15)
            drawText(t(.pdfTotalFIFO), rect: tCols[0].union(tCols[2]), font: .systemFont(ofSize: 8.5, weight: .bold), color: primaryText, alignment: .left, in: ctx)
            drawText(eur(report.totalAcquisition), rect: tCols[4], font: .monospacedDigitSystemFont(ofSize: 8.5, weight: .bold), color: primaryText, alignment: .right, in: ctx)
            drawText(eur(report.totalTransmission), rect: tCols[5], font: .monospacedDigitSystemFont(ofSize: 8.5, weight: .bold), color: primaryText, alignment: .right, in: ctx)
            drawText(eur(totalFees), rect: tCols[6], font: .monospacedDigitSystemFont(ofSize: 8.3, weight: .semibold), color: secondaryText, alignment: .right, in: ctx)
            drawText(
                signedEur(report.totalCapitalGain),
                rect: tCols[7],
                font: .monospacedDigitSystemFont(ofSize: 8.5, weight: .bold),
                color: report.totalCapitalGain >= 0 ? emeraldColor : redColor,
                alignment: .right,
                in: ctx
            )
            cursorY += 36
        }

        ensureSpace(135, repeatSalesHeader: false)
        drawSectionTitle(t(.pdfSection2Title), atY: &cursorY, in: ctx)

        let pHeaderH: CGFloat = 22
        ctx.setFillColor(headerFill.cgColor)
        ctx.fill(CGRect(x: marginX, y: cursorY, width: contentWidth, height: pHeaderH))
        let phCols = passiveColumnRects(y: cursorY + 5, height: 13)
        let phTitles = [t(.pdfColConcept), t(.pdfColOperations), t(.pdfColGross), t(.pdfColTax), t(.pdfColNet)]
        for (i, title) in phTitles.enumerated() {
            drawText(title, rect: phCols[i], font: .systemFont(ofSize: 7.5, weight: .bold), color: secondaryText, alignment: i == 0 ? .left : .right, in: ctx)
        }
        cursorY += pHeaderH

        let passiveRows: [(label: String, count: Int, gross: Double, tax: Double, net: Double, isTotal: Bool)] = [
            (t(.pdfRowDividends), report.dividendsCount, report.dividendsGross, report.dividendsTax, report.dividendsNet, false),
            (t(.pdfRowInterest), report.interestCount, report.interestGross, report.interestTax, report.interestNet, false),
            (t(.pdfRowPassiveTotal), report.dividendsCount + report.interestCount, report.passiveTotalGross, report.passiveTotalTax, report.passiveTotalNet, true)
        ]

        for prow in passiveRows {
            let rh: CGFloat = 24
            if prow.isTotal {
                ctx.setFillColor(cardFill.cgColor)
                ctx.fill(CGRect(x: marginX, y: cursorY, width: contentWidth, height: rh))
            }
            let rCols = passiveColumnRects(y: cursorY + 5, height: 15)
            let w: NSFont.Weight = prow.isTotal ? .bold : .regular
            drawText(prow.label, rect: rCols[0], font: .systemFont(ofSize: 8.8, weight: w), color: primaryText, alignment: .left, in: ctx)
            drawText("\(prow.count)", rect: rCols[1], font: .monospacedDigitSystemFont(ofSize: 8.8, weight: w), color: secondaryText, alignment: .right, in: ctx)
            drawText(eur(prow.gross), rect: rCols[2], font: .monospacedDigitSystemFont(ofSize: 8.8, weight: w), color: primaryText, alignment: .right, in: ctx)
            drawText(eur(prow.tax), rect: rCols[3], font: .monospacedDigitSystemFont(ofSize: 8.8, weight: w), color: secondaryText, alignment: .right, in: ctx)
            drawText(
                eur(prow.net),
                rect: rCols[4],
                font: .monospacedDigitSystemFont(ofSize: 8.8, weight: prow.isTotal ? .bold : .semibold),
                color: prow.isTotal && prow.net > 0 ? emeraldColor : primaryText,
                alignment: .right,
                in: ctx
            )
            cursorY += rh
            drawLine(from: CGPoint(x: marginX, y: cursorY), to: CGPoint(x: marginX + contentWidth, y: cursorY), alpha: 0.45, in: ctx)
        }

        endPage()
        ctx.closePDF()

        return output as Data
    }

    private static func drawSectionTitle(_ title: String, atY y: inout CGFloat, in ctx: CGContext) {
        drawText(
            title,
            rect: CGRect(x: marginX, y: y, width: contentWidth, height: 18),
            font: .systemFont(ofSize: 11.5, weight: .bold),
            color: primaryText,
            alignment: .left,
            in: ctx
        )
        y += 22
    }

    private static func drawSalesTableHeader(atY y: inout CGFloat, lang: ResolvedLanguage, in ctx: CGContext) {
        let h: CGFloat = 22
        ctx.setFillColor(headerFill.cgColor)
        ctx.fill(CGRect(x: marginX, y: y, width: contentWidth, height: h))
        let cols = salesColumnRects(y: y + 5, height: 13)
        let labels = [
            L10n.tr(.pdfColBuy, lang: lang),
            L10n.tr(.pdfColSell, lang: lang),
            L10n.tr(.pdfColAssetISIN, lang: lang),
            L10n.tr(.fiscalColShares, lang: lang),
            L10n.tr(.fiscalColAcquisition, lang: lang),
            L10n.tr(.fiscalColTransmission, lang: lang),
            L10n.tr(.pdfColFee, lang: lang),
            L10n.tr(.fiscalColResult, lang: lang)
        ]
        for (i, label) in labels.enumerated() {
            drawText(label, rect: cols[i], font: .systemFont(ofSize: 7.2, weight: .bold), color: secondaryText, alignment: i < 3 ? .left : .right, in: ctx)
        }
        y += h
    }

    private static func salesColumnRects(y: CGFloat, height: CGFloat) -> [CGRect] {
        let widths: [CGFloat] = [56, 56, 145.2, 48, 56, 56, 38, 60]
        var x = marginX
        return widths.map { w in
            let r = CGRect(x: x + 3, y: y, width: w - 6, height: height)
            x += w
            return r
        }
    }

    private static func passiveColumnRects(y: CGFloat, height: CGFloat) -> [CGRect] {
        let widths: [CGFloat] = [195.2, 70, 85, 80, 85]
        var x = marginX
        return widths.map { w in
            let r = CGRect(x: x + 4, y: y, width: w - 8, height: height)
            x += w
            return r
        }
    }

    private static func drawRoundedCard(rect: CGRect, fill: NSColor, stroke: NSColor, radius: CGFloat, in ctx: CGContext) {
        let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        ctx.addPath(path)
        ctx.setFillColor(fill.cgColor)
        ctx.fillPath()
        ctx.addPath(path)
        ctx.setStrokeColor(stroke.cgColor)
        ctx.setLineWidth(0.7)
        ctx.strokePath()
    }

    private static func drawLine(from p1: CGPoint, to p2: CGPoint, alpha: CGFloat = 1.0, in ctx: CGContext) {
        ctx.saveGState()
        ctx.setStrokeColor(hairlineStroke.withAlphaComponent(alpha).cgColor)
        ctx.setLineWidth(0.6)
        ctx.move(to: p1)
        ctx.addLine(to: p2)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawFooter(pageNumber: Int, lang: ResolvedLanguage, in ctx: CGContext) {
        let y = pageHeight - marginBottom + 14
        drawLine(from: CGPoint(x: marginX, y: y - 6), to: CGPoint(x: marginX + contentWidth, y: y - 6), alpha: 0.7, in: ctx)
        drawText(
            L10n.tr(.pdfFooterDisclaimer, lang: lang),
            rect: CGRect(x: marginX, y: y, width: contentWidth - 65, height: 22),
            font: .systemFont(ofSize: 7.2, weight: .regular),
            color: secondaryText,
            alignment: .left,
            in: ctx
        )
        drawText(
            L10n.format(.pdfPageFmt, arguments: [pageNumber], lang: lang),
            rect: CGRect(x: marginX + contentWidth - 60, y: y, width: 60, height: 14),
            font: .monospacedDigitSystemFont(ofSize: 7.5, weight: .medium),
            color: secondaryText,
            alignment: .right,
            in: ctx
        )
    }

    private static func drawText(
        _ string: String,
        rect: CGRect,
        font: NSFont,
        color: NSColor,
        alignment: NSTextAlignment,
        lineBreak: NSLineBreakMode = .byWordWrapping,
        in ctx: CGContext
    ) {
        NSGraphicsContext.saveGraphicsState()
        let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: true)
        NSGraphicsContext.current = nsCtx

        let style = NSMutableParagraphStyle()
        style.alignment = alignment
        style.lineBreakMode = lineBreak

        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: style
        ]
        NSAttributedString(string: string, attributes: attrs).draw(in: rect)
        NSGraphicsContext.restoreGraphicsState()
    }
}
