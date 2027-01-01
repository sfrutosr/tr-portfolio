import Foundation
import Testing
@testable import TRPortfolioCore

@Suite("v1.6.0 — Cartera Demo (+55 movs, 3 años), Notas por activo y coherencia financiera")
struct Phase9V160Tests {

    @Test("La cartera Demo tiene >= 50 operaciones, compras y ventas, >= 2 años y cero NaN en XIRR, TWR, FIFO y Drawdown")
    func demoPortfolioIntegrityAndFinancialEngines() {
        let bundle = DemoPortfolioGenerator.generate(lang: .es)
        let db = bundle.database
        let txs = db.transacciones

        // Requisitos estructurales mínimos
        #expect(txs.count >= 55)
        #expect(db.perfiles.count == 1)
        #expect(db.mapeos.count >= 8)
        #expect(bundle.goalAmountEur == 25_000.0)

        let buys = txs.filter { $0.tipo == .buy }
        let sells = txs.filter { $0.tipo == .sell }
        let dividends = txs.filter { $0.tipo == .dividend }
        let interests = txs.filter { $0.tipo == .interestPayment }
        let savebacks = txs.filter { $0.tipo == .benefitsSaveback }
        let years = Set(txs.compactMap { Int($0.fechaISO.prefix(4)) })

        #expect(buys.count >= 25)
        #expect(sells.count >= 6)
        #expect(dividends.count >= 8)
        #expect(interests.count >= 3)
        #expect(savebacks.count >= 2)
        #expect(years.count >= 3)
        #expect(years.contains(2024) && years.contains(2025) && years.contains(2026))

        // Preparar diccionarios del motor
        let snapshots = txs.map(TxSnapshot.init(from:))
        var mapeoDict: [String: PortfolioEngine.MapeoValoracion] = [:]
        for m in db.mapeos {
            mapeoDict[m.simbolo.uppercased()] = PortfolioEngine.MapeoValoracion(
                ticker: m.tickerYahoo,
                precio: m.precioEfectivo,
                fechaCierre: m.fechaCierre,
                divisaOriginal: m.divisaOriginal,
                tasaCambioAplicada: m.tasaCambioAplicada,
                splits: m.splits,
                historicoDiario: m.historicoDiario
            )
        }

        // 1. ResumenCartera + XIRR + TWR + Drawdown sin NaN
        let resumen = PortfolioEngine.calcularResumen(transacciones: snapshots, mapeosPorSimbolo: mapeoDict)
        #expect(resumen.posiciones.count == 8)
        #expect(resumen.valorActualTotal != nil)
        #expect((resumen.valorActualTotal ?? 0) > 0)
        #expect((resumen.valorActualTotal ?? .nan).isFinite)
        #expect(resumen.capitalInvertidoTotal > 0 && resumen.capitalInvertidoTotal.isFinite)

        #expect(resumen.xirr.ratePct != nil)
        #expect((resumen.xirr.ratePct ?? .nan).isFinite)

        #expect(resumen.twr.cumulativePct != nil)
        #expect((resumen.twr.cumulativePct ?? .nan).isFinite)

        #expect(resumen.drawdown.hasData)
        #expect((resumen.drawdown.maxDrawdownPct ?? .nan).isFinite)
        #expect((resumen.drawdown.currentDrawdownPct ?? .nan).isFinite)

        // 2. Fiscalidad FIFO en 2025 y 2026 sin NaN
        let fiscal2025 = FiscalReportEngine.computeReport(transacciones: snapshots, selectedYear: 2025, mapeosPorSimbolo: mapeoDict)
        let fiscal2026 = FiscalReportEngine.computeReport(transacciones: snapshots, selectedYear: 2026, mapeosPorSimbolo: mapeoDict)
        #expect(fiscal2025.closedSales.count >= 3)
        #expect(fiscal2026.closedSales.count >= 4)
        #expect(fiscal2025.totalCapitalGain.isFinite)
        #expect(fiscal2026.totalCapitalGain.isFinite)
        #expect(fiscal2025.dividendsGross > 0 && fiscal2025.interestGross > 0)
        #expect(fiscal2026.dividendsGross > 0 && fiscal2026.interestGross > 0)

        // 3. Rebalanceo suma exactamente 100 %
        var objDict: [String: Double] = [:]
        for o in db.objetivosRebalanceo { objDict[o.simbolo] = o.porcentajeObjetivo }
        let plan = RebalanceEngine.computePlan(posiciones: resumen.posiciones, objetivosPorSimbolo: objDict, nuevaAportacionEur: 1_000)
        #expect(plan.isTargetSumValid)
        #expect(abs(plan.totalPesoObjetivoPct - 100.0) < 0.01)

        // 4. Series temporales (1D y Todo) funcionan offline sin NaN
        let series1D = PortfolioTimeSeriesEngine.computeSeries(transacciones: snapshots, range: .oneDay, mapeos: db.mapeos)
        let seriesAll = PortfolioTimeSeriesEngine.computeSeries(transacciones: snapshots, range: .all, mapeos: db.mapeos)
        #expect(series1D.hasHistory && !series1D.points.isEmpty)
        #expect(seriesAll.hasHistory && seriesAll.points.count >= 100)
        #expect((seriesAll.deltaEur ?? .nan).isFinite)
    }

    @Test("Persistencia de notas por activo (NotaActivo) guarda, recarga y mantiene compatibilidad con backups antiguos")
    func assetNotesPersistenceAndBackwardsCompatibility() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("tr-portfolio-v160-notes-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let storeURL = tempDir.appendingPathComponent("portfolio-store.json")
        let repo = LocalPortfolioRepository(fileURL: storeURL)
        let perfil = Perfil(nombre: "Inversor")

        let note1 = NotaActivo(
            perfilID: perfil.id,
            simbolo: "ie00bk5bqt80",
            texto: "Core ETF global a 20 años. No tocar en caídas."
        )
        let note2 = NotaActivo(
            perfilID: perfil.id,
            simbolo: "NL0010273215",
            texto: "Objetivo de acumulación por debajo de 700 €."
        )

        let db = PortfolioDatabase(perfiles: [perfil], notasActivos: [note1, note2])
        try repo.save(db)

        let reloaded = repo.load()
        #expect(reloaded.notasActivos.count == 2)
        #expect(reloaded.notasActivos.first { $0.simbolo == "IE00BK5BQT80" }?.texto == note1.texto)
        #expect(reloaded.notasActivos.first { $0.simbolo == "NL0010273215" }?.texto == note2.texto)

        // Compatibilidad con JSON antiguo (schemaVersion 2 sin el campo `notasActivos`)
        let legacyJSON = """
        {
          "schemaVersion": 2,
          "perfiles": [],
          "transacciones": [],
          "mapeos": []
        }
        """.data(using: .utf8)!
        let decodedLegacy = try JSONDecoder().decode(PortfolioDatabase.self, from: legacyJSON)
        #expect(decodedLegacy.notasActivos.isEmpty)
    }

    @Test("GitHubUpdateChecker extrae html_url del release exacto (nunca README) y el .zip adjunto")
    func githubReleaseParserAndZipAssetSelection() throws {
        let validJSON = """
        {
          "tag_name": "v1.7.0",
          "name": "TR Portfolio v1.7.0 (macOS)",
          "body": "Nuevas mejoras",
          "html_url": "https://github.com/sfrutosr/tr-portfolio/releases/tag/v1.7.0",
          "published_at": "2027-01-01T08:00:00Z",
          "assets": [
            {
              "name": "checksums.txt",
              "browser_download_url": "https://github.com/sfrutosr/tr-portfolio/releases/download/v1.7.0/checksums.txt",
              "size": 120
            },
            {
              "name": "TR-Portfolio-v1.7.0-macOS.zip",
              "browser_download_url": "https://github.com/sfrutosr/tr-portfolio/releases/download/v1.7.0/TR-Portfolio-v1.7.0-macOS.zip",
              "size": 2900000
            }
          ]
        }
        """.data(using: .utf8)!

        let info = try GitHubUpdateChecker.parseRelease(from: validJSON)
        #expect(info.tagName == "v1.7.0")
        #expect(info.htmlURL.absoluteString == "https://github.com/sfrutosr/tr-portfolio/releases/tag/v1.7.0")
        #expect(info.zipAsset?.name == "TR-Portfolio-v1.7.0-macOS.zip")
        #expect(info.zipAsset?.browserDownloadURL.absoluteString.hasSuffix("TR-Portfolio-v1.7.0-macOS.zip") == true)
        #expect(info.zipAsset?.size == 2_900_000)

        // Si html_url viniera vacío o apuntando a la raíz del repo, fuerza siempre /releases/tag/<tag>
        let badHTMLJSON = """
        {
          "tag_name": "v1.7.0",
          "html_url": "https://github.com/sfrutosr/tr-portfolio",
          "assets": []
        }
        """.data(using: .utf8)!
        let fallbackInfo = try GitHubUpdateChecker.parseRelease(from: badHTMLJSON)
        #expect(fallbackInfo.htmlURL.absoluteString == "https://github.com/sfrutosr/tr-portfolio/releases/tag/v1.7.0")
        #expect(fallbackInfo.zipAsset == nil)
    }

    @Test("UpdaterPathPolicy distingue rutas .app escribibles de rutas de solo lectura o swift run")
    func updaterPathPolicyEvaluation() {
        let appsURL = URL(fileURLWithPath: "/Applications/TR Portfolio.app")
        #expect(
            UpdaterPathPolicy.evaluateInstallTarget(bundleURL: appsURL, isBundleWritable: true, isParentWritable: true)
                == .replaceInPlace(appBundleURL: appsURL)
        )
        #expect(
            UpdaterPathPolicy.evaluateInstallTarget(bundleURL: appsURL, isBundleWritable: false, isParentWritable: false)
                == .manualInstallRequired(reason: "not_writable")
        )

        let swiftRunURL = URL(fileURLWithPath: "/Users/dev/tr-portfolio/macos/.build/debug")
        #expect(
            UpdaterPathPolicy.evaluateInstallTarget(bundleURL: swiftRunURL, isBundleWritable: true, isParentWritable: true)
                == .manualInstallRequired(reason: "not_app_bundle")
        )

        let dmgURL = URL(fileURLWithPath: "/Volumes/TR Portfolio/TR Portfolio.app")
        #expect(
            UpdaterPathPolicy.evaluateInstallTarget(bundleURL: dmgURL, isBundleWritable: true, isParentWritable: true)
                == .manualInstallRequired(reason: "mounted_volume")
        )

        let translocURL = URL(fileURLWithPath: "/private/var/folders/xx/AppTranslocation/ABC/d/TR Portfolio.app")
        #expect(
            UpdaterPathPolicy.evaluateInstallTarget(bundleURL: translocURL, isBundleWritable: true, isParentWritable: true)
                == .manualInstallRequired(reason: "app_translocation")
        )
    }

    @Test("ProfileManager impide borrar el único perfil y limpia transacciones, notas y caché huérfana al borrar un perfil")
    func profileDeletionAndOrphanCleanup() {
        let realPerfil = Perfil(nombre: "Personal")
        let demoPerfil = Perfil(id: DemoPortfolioGenerator.demoProfileUUID, nombre: "Demo Portfolio")

        #expect(!ProfileManager.isDemoProfile(realPerfil))
        #expect(ProfileManager.isDemoProfile(demoPerfil))
        #expect(ProfileManager.isDemoProfile(Perfil(nombre: "  demo portfolio  ")))

        let sampleDate = Date(timeIntervalSince1970: 1_768_435_200)

        // 1. Con un único perfil, deleteProfile debe rechazar el borrado sin alterar nada
        var singleDB = PortfolioDatabase(
            perfiles: [realPerfil],
            transacciones: [
                Transaccion(
                    hashUnico: "tx-real-1",
                    perfilID: realPerfil.id,
                    fecha: sampleDate,
                    fechaISO: "2026-01-15",
                    tipo: .buy,
                    simbolo: "IE00B5BMR087",
                    nombre: "Core S&P 500",
                    shares: 1,
                    price: 500,
                    amount: -500,
                    fee: 1
                )
            ]
        )
        let denied = ProfileManager.deleteProfile(id: realPerfil.id, in: &singleDB)
        #expect(denied == .cannotDeleteLastProfile)
        #expect(singleDB.perfiles.count == 1)
        #expect(singleDB.transacciones.count == 1)

        // 2. Con dos perfiles, al borrar Demo Portfolio se eliminan sus datos y activos huérfanos,
        //    pero se conservan los activos compartidos (IE00B5BMR087) y los benchmarks (__BENCH_*).
        var multiDB = PortfolioDatabase(
            perfiles: [realPerfil, demoPerfil],
            transacciones: [
                Transaccion(
                    hashUnico: "tx-multi-real-1",
                    perfilID: realPerfil.id,
                    fecha: sampleDate,
                    fechaISO: "2026-01-15",
                    tipo: .buy,
                    simbolo: "IE00B5BMR087",
                    nombre: "Core S&P 500",
                    shares: 2,
                    price: 500,
                    amount: -1000,
                    fee: 1
                ),
                Transaccion(
                    hashUnico: "tx-multi-demo-1",
                    perfilID: demoPerfil.id,
                    fecha: sampleDate,
                    fechaISO: "2025-02-10",
                    tipo: .buy,
                    simbolo: "IE00B5BMR087",
                    nombre: "Core S&P 500",
                    shares: 1,
                    price: 480,
                    amount: -480,
                    fee: 1
                ),
                Transaccion(
                    hashUnico: "tx-multi-demo-2",
                    perfilID: demoPerfil.id,
                    fecha: sampleDate,
                    fechaISO: "2025-03-10",
                    tipo: .buy,
                    simbolo: "US67066G1040",
                    nombre: "NVIDIA",
                    shares: 3,
                    price: 110,
                    amount: -330,
                    fee: 1
                )
            ],
            mapeos: [
                ActivoMapeo(simbolo: "IE00B5BMR087", tickerYahoo: "SXR8.DE", nombre: "Core S&P 500", ultimoPrecio: 550),
                ActivoMapeo(simbolo: "US67066G1040", tickerYahoo: "NVDA", nombre: "NVIDIA", ultimoPrecio: 130),
                ActivoMapeo(simbolo: "__BENCH_SP500", tickerYahoo: "SXR8.DE", bolsa: "BENCHMARK", nombre: "S&P 500", ultimoPrecio: 550)
            ],
            ajustesCoste: [
                AjusteCosteManual(perfilID: demoPerfil.id, simbolo: "US67066G1040", modo: .capitalTotal, importeEur: 300),
                AjusteCosteManual(perfilID: realPerfil.id, simbolo: "IE00B5BMR087", modo: .capitalTotal, importeEur: 990)
            ],
            objetivosRebalanceo: [
                ObjetivoRebalanceo(perfilID: demoPerfil.id, simbolo: "US67066G1040", porcentajeObjetivo: 20),
                ObjetivoRebalanceo(perfilID: realPerfil.id, simbolo: "IE00B5BMR087", porcentajeObjetivo: 100)
            ],
            clasificacionesActivos: [
                ClasificacionActivoOverride(simbolo: "IE00B5BMR087", tipo: .etf),
                ClasificacionActivoOverride(simbolo: "US67066G1040", tipo: .acciones)
            ],
            alertasPrecio: [
                AlertaPrecio(simbolo: "IE00B5BMR087", nombreActivo: "Core S&P 500", condicion: .porDebajo, precioObjetivoEur: 450),
                AlertaPrecio(simbolo: "US67066G1040", nombreActivo: "NVIDIA", condicion: .porEncima, precioObjetivoEur: 150)
            ],
            notasActivos: [
                NotaActivo(perfilID: demoPerfil.id, simbolo: "US67066G1040", texto: "Nota demo"),
                NotaActivo(perfilID: realPerfil.id, simbolo: "IE00B5BMR087", texto: "Nota real")
            ]
        )

        #expect(ProfileManager.transactionCount(for: demoPerfil.id, in: multiDB) == 2)
        let deleted = ProfileManager.deleteProfile(id: demoPerfil.id, in: &multiDB)
        #expect(deleted == .deleted(
            profileName: "Demo Portfolio",
            removedTransactions: 2,
            removedNotes: 1,
            removedOrphanedMappings: 1
        ))
        #expect(multiDB.perfiles.map { $0.id } == [realPerfil.id])
        #expect(multiDB.transacciones.count == 1)
        #expect(multiDB.ajustesCoste.map { $0.perfilID } == [realPerfil.id])
        #expect(multiDB.objetivosRebalanceo.map { $0.perfilID } == [realPerfil.id])
        #expect(multiDB.notasActivos.map { $0.perfilID } == [realPerfil.id])
        #expect(Set(multiDB.mapeos.map { $0.simbolo }) == Set(["IE00B5BMR087", "__BENCH_SP500"]))
        #expect(multiDB.clasificacionesActivos.map { $0.simbolo } == ["IE00B5BMR087"])
        #expect(multiDB.alertasPrecio.map { $0.simbolo } == ["IE00B5BMR087"])
    }

    @Test("GitHubUpdateChecker rechaza URLs no confiables, esquemas no HTTPS y path traversal en nombres de assets")
    func githubUpdateCheckerSecurityValidation() throws {
        // Rechazar esquemas no HTTPS, hosts ajenos y rutas fuera del repositorio oficial
        #expect(!GitHubUpdateChecker.isTrustedDownloadURL(URL(string: "http://github.com/sfrutosr/tr-portfolio/releases/download/v1.7.0/app.zip")!))
        #expect(!GitHubUpdateChecker.isTrustedDownloadURL(URL(string: "https://evil.example/sfrutosr/tr-portfolio/releases/download/v1.7.0/app.zip")!))
        #expect(!GitHubUpdateChecker.isTrustedDownloadURL(URL(string: "https://github.com/otheruser/tr-portfolio/releases/download/v1.7.0/app.zip")!))
        #expect(!GitHubUpdateChecker.isTrustedReleaseHTMLURL(URL(string: "file:///etc/passwd/releases/tag/v1.7.0")!))
        #expect(!GitHubUpdateChecker.isTrustedReleaseHTMLURL(URL(string: "https://evil.example/releases/tag/v1.7.0")!))

        // Aceptar URLs oficiales exactas
        #expect(GitHubUpdateChecker.isTrustedDownloadURL(URL(string: "https://github.com/sfrutosr/tr-portfolio/releases/download/v1.7.0/TR-Portfolio-v1.7.0-macOS.zip")!))
        #expect(GitHubUpdateChecker.isTrustedReleaseHTMLURL(URL(string: "https://github.com/sfrutosr/tr-portfolio/releases/tag/v1.7.0")!))

        // Sanitización de nombres de archivo frente a path traversal
        #expect(GitHubUpdateChecker.sanitizeAssetFileName("../../TR-Portfolio-v1.7.0-macOS.zip") == "TR-Portfolio-v1.7.0-macOS.zip")
        #expect(GitHubUpdateChecker.sanitizeAssetFileName("..") == nil)
        #expect(GitHubUpdateChecker.sanitizeAssetFileName("") == nil)

        // parseRelease debe descartar assets de hosts externos y forzar htmlURL al repositorio oficial
        let hostileJSON = """
        {
          "tag_name": "v1.7.0",
          "html_url": "https://evil.example/sfrutosr/tr-portfolio/releases/tag/v1.7.0",
          "assets": [
            {
              "name": "../TR-Portfolio-v1.7.0-macOS.zip",
              "browser_download_url": "https://evil.example/TR-Portfolio-v1.7.0-macOS.zip",
              "size": 100
            }
          ]
        }
        """.data(using: .utf8)!

        let parsed = try GitHubUpdateChecker.parseRelease(from: hostileJSON)
        #expect(parsed.htmlURL.absoluteString == "https://github.com/sfrutosr/tr-portfolio/releases/tag/v1.7.0")
        #expect(parsed.zipAsset == nil)
    }
}
