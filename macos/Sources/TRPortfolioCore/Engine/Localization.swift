import Foundation

/// Preferencia de idioma de la aplicación (`UserDefaults` clave `"appLanguage"`).
public enum AppLanguage: String, CaseIterable, Identifiable, Codable, Sendable {
    case system = "system"
    case es = "es"
    case en = "en"

    public var id: String { rawValue }

    public func resolve(preferredLanguages: [String] = Locale.preferredLanguages) -> ResolvedLanguage {
        switch self {
        case .es:
            return .es
        case .en:
            return .en
        case .system:
            if let first = preferredLanguages.first?.lowercased(), first.hasPrefix("es") {
                return .es
            }
            return .en
        }
    }
}

/// Idioma efectivo resuelto (`es` o `en`).
public enum ResolvedLanguage: String, CaseIterable, Sendable {
    case es = "es"
    case en = "en"

    public var locale: Locale {
        switch self {
        case .es: return Locale(identifier: "es_ES")
        case .en: return Locale(identifier: "en_US")
        }
    }
}

/// Claves tipadas de localización para toda la app macOS (ES / EN).
public enum L10nKey: String, CaseIterable, Sendable {
    // Idiomas
    case langSystem
    case langSpanish
    case langEnglish

    // Menús y comandos
    case menuNavigation
    case menuImportCSV
    case menuExportBackup
    case menuRestoreBackup
    case menuRefreshPrices
    case menuSearchPositions
    case menuEnablePrivacy
    case menuDisablePrivacy
    case menuCheckUpdates

    // Sidebar y navegación
    case sidebarSectionPortfolio
    case sidebarSectionPlanning
    case sidebarResumen
    case sidebarPosiciones
    case sidebarFiscalidad
    case sidebarRebalanceo
    case sidebarSimulador
    case sidebarDividendos

    // Toolbar y ventana principal
    case toolbarCreateProfile
    case toolbarNewProfile
    case toolbarImportCSV
    case toolbarImportCSVHelp
    case toolbarRefreshPrices
    case toolbarRefreshing
    case toolbarSyncing
    case toolbarRefreshHelp
    case toolbarMore
    case toolbarMoreHelp
    case toolbarReResolveTickers
    case toolbarSettingsItem
    case toolbarPrivacyEnableHelp
    case toolbarPrivacyDisableHelp
    case welcomeTitle
    case welcomeSubtitle
    case welcomeCreateFirstProfile
    case welcomeRestoreBackup
    case dropCSVTitle
    case dropCSVSubtitleFmt
    case commonClose
    case commonCancel
    case commonCreate
    case commonSave
    case commonDelete
    case commonAdd
    case commonShow
    case commonAccept
    case commonRetry
    case commonLater
    case commonQuit
    case commonClear

    // Crear perfil
    case createProfileTitle
    case createProfilePlaceholder

    // Rangos y modos del gráfico
    case rangeAllPill
    case range1DDesc
    case range1SDesc
    case range1MDesc
    case rangeYTDDesc
    case range1ADesc
    case rangeAllDesc
    case chartModePerformance
    case chartModeTotalValue

    // Benchmarks
    case benchNone
    case benchSP500
    case benchMSCIWorld
    case benchSelectorLabel
    case benchSelectorHelp

    // Resumen (Overview)
    case navResumenFmt
    case overviewTotalWealth
    case overviewPressRefreshToValue
    case overviewHistoricalTotal
    case overviewInvestedCapital
    case overviewBuySingular
    case overviewBuyPlural
    case overviewAssetsCountFmt
    case overviewPerksToggle
    case overviewPerksToggleHelp
    case overviewUpdatedFmt
    case overviewFeesTotal
    case overviewDividendsTotal
    case overviewInterestTotal
    case overviewValuedAssets
    case overviewEmptyTitleFmt
    case overviewEmptySubtitle
    case overviewImportCSVButton
    case overviewTooltipPerformance
    case overviewTooltipGain
    case overviewTooltipTotalValue
    case overviewTooltipInvested
    case overviewXIRRBadgeFmt
    case overviewXIRRHelpFmt
    case overviewXIRRShortBadge
    case overviewXIRRShortHelp
    case overviewTWRBadgeFmt
    case overviewTWRAnnualizedFmt
    case overviewTWRHelpFmt
    case overviewDDBadgeFmt
    case overviewDDAtATH
    case overviewDDCurrentFmt
    case overviewDDPeakTroughFmt
    case overviewDDAtATHNote
    case overviewDDFromATHNoteFmt
    case overviewDDHelpFmt
    case overviewExposureCurrencyTitle
    case overviewExposureCurrencySubtitle
    case overviewExposureTypeTitle
    case overviewExposureTypeSubtitle

    // Tipos de activo (Exposición)
    case assetTypeETF
    case assetTypeStocks
    case assetTypeCrypto
    case assetTypeCommodities

    // Posiciones y Treemap
    case navPosicionesFmt
    case positionsEmptyTitle
    case positionsEmptySubtitle
    case positionsSearchPlaceholder
    case positionsNoMatchesTitle
    case positionsNoMatchesFmt
    case positionsModeTable
    case positionsModeMap
    case colAsset
    case colSharesAvg
    case colCurrentPrice
    case colInvested
    case colCurrentValue
    case colReturn
    case sortByFmt
    case avgPricePrefixFmt
    case closeDatePrefixFmt
    case feesPrefixFmt
    case badgeCostAdjusted
    case badgeSplitFmt
    case fxTooltipWithRateFmt
    case fxTooltipGenericFmt
    case costEditTooltipEdit
    case costEditTooltipAdd
    case treemapTitle
    case treemapLegendNegative
    case treemapLegendNeutral
    case treemapLegendPositive
    case treemapNoPrice
    case treemapTooltipValue
    case treemapTooltipInvested
    case treemapTooltipReturn
    case treemapTooltipWeight

    // Ajuste manual de coste
    case costSheetTitle
    case costSheetModeLabel
    case costSheetModeTransferOnly
    case costSheetModeTotalInvested
    case costSheetAmountTransferLabel
    case costSheetAmountTotalLabel
    case costSheetAmountPlaceholder
    case costSheetNoteLabel
    case costSheetNotePlaceholder
    case costSheetInvalidAmount
    case costSheetDeleteButton

    // Detalle por activo
    case detailShares
    case detailWeightFmt
    case detailAvgPrice
    case detailInvestedFmt
    case detailCurrentValue
    case detailPriceFmt
    case detailReturn
    case detailPriceEvolution
    case detailAvgPriceTagFmt
    case detailAssetTypeTitle
    case detailAssetTypeSubtitle
    case detailPriceAlertsTitle
    case detailPriceAlertsSubtitle
    case detailPricePlaceholder
    case detailPriceAlertInvalid
    case detailNoAlertsForAsset
    case detailAlertTriggered
    case detailAlertRearm
    case detailAlertActive
    case detailAlertPaused
    case detailAlertDeleteHelp
    case detailMovementsTitleFmt
    case detailNoMovements
    case detailColDate
    case detailColType
    case detailColShares
    case detailColPrice
    case detailColAmount
    case txBuy
    case txSell
    case txDividend
    case txInterest
    case txSaveback
    case txStockperk
    case txTransferIn
    case txTransferOut

    // Condiciones alertas
    case alertCondAbove
    case alertCondBelow

    // Fiscalidad (IRPF · FIFO) y exportación PDF/CSV
    case navFiscalidadFmt
    case fiscalTitle
    case fiscalSubtitle
    case fiscalYearPicker
    case fiscalAllYears
    case fiscalExportMenu
    case fiscalExportPDF
    case fiscalExportCSV
    case fiscalExportHelp
    case fiscalKpiFIFOTitle
    case fiscalKpiFIFOLotSingular
    case fiscalKpiFIFOLotPlural
    case fiscalKpiFIFOSubFmt
    case fiscalKpiDivTitle
    case fiscalKpiIntTitle
    case fiscalKpiTaxNetFmt
    case fiscalKpiPassiveTotalTitle
    case fiscalKpiPassiveSubFmt
    case fiscalClosedSalesTitle
    case fiscalTotalTransmissionFmt
    case fiscalNoSales
    case fiscalColBuySell
    case fiscalColAsset
    case fiscalColShares
    case fiscalColAcquisition
    case fiscalColTransmission
    case fiscalColResult
    case fiscalBuyPrefixFmt
    case fiscalDisclaimer
    case fiscalExportPDFSuccessFmt
    case fiscalExportPDFErrorFmt
    case fiscalExportCSVSuccessFmt
    case fiscalExportCSVErrorFmt
    case pdfReportTitle
    case pdfMetaFmt
    case pdfSection1Title
    case pdfSection1ContTitle
    case pdfNoSalesBox
    case pdfColBuy
    case pdfColSell
    case pdfColAssetISIN
    case pdfColFee
    case pdfTotalFIFO
    case pdfSection2Title
    case pdfColConcept
    case pdfColOperations
    case pdfColGross
    case pdfColTax
    case pdfColNet
    case pdfRowDividends
    case pdfRowInterest
    case pdfRowPassiveTotal
    case pdfFooterDisclaimer
    case pdfPageFmt
    case csvHeaderTitle
    case csvLabelProfile
    case csvLabelYear
    case csvLabelGenerated
    case csvSectionSales
    case csvSalesColumns
    case csvNoSalesRow
    case csvSectionPassive
    case csvPassiveColumns

    // Rebalanceo
    case navRebalanceoFmt
    case rebalanceEmptyTitle
    case rebalanceEmptySubtitle
    case rebalanceNextContribution
    case rebalanceTargetSumFmt
    case rebalanceMatchCurrent
    case rebalanceHintEmpty
    case rebalanceHintAdjustFmt
    case rebalanceTableTitle
    case rebalanceCurrentAfterFmt
    case rebalanceColAsset
    case rebalanceColCurrentPct
    case rebalanceColTargetPct
    case rebalanceColDeviation
    case rebalanceColRecommended

    // Simulador
    case navSimuladorFmt
    case simulatorTitle
    case simulatorConservative
    case simulatorModerate
    case simulatorHistoricalFmt
    case simulatorReset
    case simulatorInitialCapital
    case simulatorInitialCapitalSub
    case simulatorMonthlyContrib
    case simulatorPerMonthSuffix
    case simulatorPerYearSuffix
    case simulatorExpectedReturn
    case simulatorExpectedReturnSub
    case simulatorHorizonTitle
    case simulatorYearSingular
    case simulatorYearPlural
    case simulatorUntilFmt
    case simulatorHorizonSub
    case simulatorFinalValue
    case simulatorAfterYearsFmt
    case simulatorTotalContributed
    case simulatorInitialPlusFmt
    case simulatorCompoundGain
    case simulatorOverContributedFmt
    case simulatorTooltipTodayFmt
    case simulatorTooltipYearFmt
    case simulatorTooltipProjectedFmt
    case simulatorTooltipContributedFmt
    case simulatorTooltipCompoundFmt
    case simulatorDisclaimer
    case simulatorNoBuysSource
    case simulatorLast12MSource
    case simulatorYearSourceFmt
    case simulatorNoHistoryNote
    case simulatorPreloadedXIRRNoteFmt
    case simulatorOutOfRangeXIRRNoteFmt
    case simulatorShortXIRRNoteFmt

    // Dividendos e intereses
    case navDividendosFmt
    case dividendsTitle
    case dividendsSubtitle
    case dividendsFilterAll
    case dividendsFilterDividends
    case dividendsFilterInterest
    case dividendsEmptyTitle
    case dividendsEmptySubtitle
    case dividendsMonthsFmt
    case dividendsMonthlyAvgFmt

    // MenuBarExtra
    case menuBarTopAssets
    case menuBarOpenApp
    case menuBarRefreshHelp
    case menuBarEmptyPrompt
    case menuBarTotalLabel
    case menuBarUpdatedFmt

    // Ajustes (Settings)
    case settingsTabGeneral
    case settingsTabAlerts
    case settingsTabSync
    case settingsLanguageSection
    case settingsLanguagePicker
    case settingsLanguageHint
    case settingsInterfaceSection
    case settingsShowMenuBarTitle
    case settingsShowMenuBarSub
    case settingsPrivacyTitle
    case settingsPrivacySub
    case settingsUpdatesSection
    case settingsUpdatesSubtitle
    case settingsCheckUpdatesButton
    case settingsCheckingUpdates
    case settingsUpToDateFmt
    case settingsNewVersionFmt
    case settingsOpenGitHub
    case settingsRebalanceAlertSection
    case settingsRebalanceAlertToggle
    case settingsRebalanceAlertSub
    case settingsRebalanceThreshold
    case settingsPriceAlertsSection
    case settingsPriceAlertsNeedCSV
    case settingsSelectAsset
    case settingsSelectAssetError
    case settingsNoPriceAlertsHint
    case settingsNotificationsFootnote
    case settingsStorageSection
    case settingsBadgeCustomFolder
    case settingsBadgeLocalDefault
    case settingsStorageDescription
    case settingsActiveLocation
    case settingsChooseFolder
    case settingsBackToLocal
    case settingsFolderOpenErrorFmt

    // Previsualización CSV
    case csvPreviewTitle
    case csvPreviewSubtitleFmt
    case csvPreviewNewSingular
    case csvPreviewNewPlural
    case csvPreviewDupSingular
    case csvPreviewDupPlural
    case csvPreviewIssueSingular
    case csvPreviewIssuePlural
    case csvPreviewNonInvFmt
    case csvPreviewUnresolvedFmt
    case csvPreviewShowIssuesSingular
    case csvPreviewShowIssuesPlural
    case csvPreviewLineFmt
    case csvPreviewNothingNew
    case csvPreviewConfirmFmt
    case csvPreviewConfirmSingular

    // Actualizador modal
    case updateCheckingTitle
    case updateCheckingSubFmt
    case updateAvailableTitleFmt
    case updateAvailableSubFmt
    case updateOpenInGitHub
    case updateUpToDateTitle
    case updateUpToDateSubFmt
    case updateFailedTitle

    // Mensajes de estado y notificaciones locales
    case statusImportSavingFmt
    case statusImportDoneFmt
    case statusResolvingFmt
    case statusNoAssetsToRefresh
    case statusVerifyingTickerFmt
    case statusRefreshingPricesFmt
    case statusPricesUpdatedFmt
    case statusFXSuffixFmt
    case statusCostSavedFmt
    case statusCostDeletedFmt
    case statusObjectivesMatched
    case statusObjectivesCleared
    case statusBackupRestoredFmt
    case statusBackupExportedFmt
    case statusStorageSyncedExistingFmt
    case statusStorageSyncedNewFmt
    case statusStorageRestoredLocal
    case statusAlertCreatedFmt
    case notifPriceAlertTitleFmt
    case notifPriceAlertBodyFmt
    case notifRebalanceTitleFmt
    case notifRebalanceSubFmt
    case notifRebalanceBodyFmt
    case notifOverweight
    case notifUnderweight

    // Series temporales
    case seriesInsufficientHistory
    case seriesNoOpenPositions1D
    case seriesOpeningLabel
    case seriesCurrentLabel
    case seriesPrevCloseTooltipFmt
    case seriesLastCloseTooltipFmt
    case seriesNoIntradayNoteFmt
    case seriesIntradayClosedNoteFmt
    case seriesIntradayNoteFmt
    case assetSeriesNoHistory
    case assetSeriesNoIntradayFmt

    // Dashboard v1.5.0 (Market Ticker, Objetivo, KPIs 2x3, Asignación Donut, Mini-Posiciones)
    case tickerGold
    case tickerOil
    case tickerRefreshing
    case settingsShowMarketTickerTitle
    case settingsShowMarketTickerSub
    case settingsGoalSection
    case settingsGoalNameLabel
    case settingsGoalNamePlaceholder
    case settingsGoalAmountLabel
    case settingsGoalHint
    case dashboardGoalDefaultTitle
    case dashboardGoalCompletedFmt
    case dashboardGoalRemainingFmt
    case dashboardGoalReached
    case dashboardGoalUnsetHint
    case dashboardGoalConfigure
    case dashboardGoalEditHelp
    case dashboardGoalSheetTitle
    case dashboardGoalClear
    case dashboardKPICost
    case dashboardKPIGainLoss
    case dashboardKPIXIRR
    case dashboardKPITWR
    case dashboardKPIDrawdown
    case dashboardKPIDividendsYTD
    case dashboardKPIDividendsAllFmt
    case dashboardAllocationTitle
    case dashboardAllocationTabType
    case dashboardAllocationTabCurrency
    case dashboardAllocationShowMore
    case dashboardAllocationEmpty
    case dashboardPositionsTitle
    case dashboardPositionsSearchPlaceholder
    case dashboardPositionsViewAll
    case dashboardPositionsNoMatches
    case dashboardSortWeight
    case dashboardSortDaily
    case dashboardSortReturn
    case dashboardColDaily
    case dashboardLastSyncFmt

    // Simulador rediseñado (inflación, multiplicador, proporción y gráfico)
    case simulatorParametersTitle
    case simulatorInflationToggle
    case simulatorInflationSub
    case simulatorRealFinalValue
    case simulatorNominalCompareFmt
    case simulatorLegendContributed
    case simulatorLegendInterest
    case simulatorLegendNominal
    case simulatorTooltipColContributed
    case simulatorTooltipColInterest
    case simulatorTooltipColTotal
    case simulatorTooltipColNominal
    case simulatorInflationActiveDisclaimer

    // v1.6.0 — Cartera Demo, Notas por activo y Paleta de Comandos (⌘K)
    case menuLoadDemo
    case menuExitDemo
    case menuCommandPalette
    case demoBannerTitleFmt
    case demoBannerSubtitle
    case demoExitButton
    case demoLoadButton
    case demoConfirmTitle
    case demoConfirmMessage
    case demoConfirmProceed
    case demoStatusLoadedFmt
    case demoStatusExited
    case detailNotesTitle
    case detailNotesSubtitle
    case detailNotesPlaceholder
    case detailNotesSaved
    case detailNotesClear
    case positionsHasNoteTooltipFmt
    case cmdPalettePlaceholder
    case cmdPaletteEmptyTitle
    case cmdPaletteSectionAssets
    case cmdPaletteSectionNavigation
    case cmdPaletteSectionActions
    case cmdPaletteActionRefresh
    case cmdPaletteActionImportCSV
    case cmdPaletteActionTogglePrivacy
    case cmdPaletteActionSwitchLanguage
    case cmdPaletteActionLoadDemo
    case cmdPaletteActionExitDemo
    case cmdPaletteNavSettings
    case cmdPaletteFooterHint

    // Auto-actualizador nativo en un clic (UpdaterService)
    case updateNowButton
    case updateViewNotesGitHub
    case updaterDownloadingFmt
    case updaterExtracting
    case updaterInstalling
    case updaterManualRequiredTitle
    case updaterManualRequiredSub
    case updaterRevealInFinder
    case updaterExtractFailed
    case updaterAppNotFound
    case updaterDownloadFailedFmt
    case updaterUntrustedURL
    case errGitHubInvalidURL
    case errGitHubInvalidResponse
    case errGitHubHTTPFmt
    case errGitHubCheckFailedFmt
    case errYahooEmptySymbol
    case errYahooTickerNotFoundFmt
    case errYahooNoValidPricesFmt
    case errYahooFXUnavailableFmt
    case errYahooHTTPFmt
    case errDiskSaveFailedFmt
    case errCSVReadFailedFmt

    // Gestión y eliminación segura de perfiles + salida de modo Demo
    case toolbarDeleteProfileFmt
    case profileDeleteConfirmTitleFmt
    case profileDeleteConfirmMessageFmt
    case profileDeleteButton
    case profileCannotDeleteLastHint
    case profileStatusDeletedFmt
    case settingsProfilesSection
    case settingsProfilesActiveBadge
    case settingsProfilesSwitchButton
    case settingsProfilesTxCountFmt
    case settingsProfilesDemoNotice
    case demoExitConfirmTitle
    case demoExitConfirmMessage
    case demoExitAndDeleteButton
    case demoExitKeepButton
    case demoStatusExitedDeleted
    case demoStatusExitedKept

    // Sidebar moderno
    case sidebarSearchButton
    case sidebarLocalBadge
}

/// Diccionario centralizado bilingüe (Español / Inglés) en Swift puro.
public enum L10n {
    public static let languageDefaultsKey = "appLanguage"

    public static func currentLanguage(defaults: UserDefaults = .standard) -> ResolvedLanguage {
        let raw = defaults.string(forKey: languageDefaultsKey) ?? AppLanguage.system.rawValue
        let pref = AppLanguage(rawValue: raw) ?? .system
        return pref.resolve()
    }

    public static func tr(_ key: L10nKey, lang: ResolvedLanguage? = nil) -> String {
        let resolved = lang ?? currentLanguage()
        switch resolved {
        case .es: return tableES[key] ?? key.rawValue
        case .en: return tableEN[key] ?? key.rawValue
        }
    }

    public static func format(_ key: L10nKey, arguments: [CVarArg], lang: ResolvedLanguage? = nil) -> String {
        let resolved = lang ?? currentLanguage()
        let template = tr(key, lang: resolved)
        return String(format: template, locale: resolved.locale, arguments: arguments)
    }

    public static func monthLabels(lang: ResolvedLanguage? = nil) -> [String] {
        switch lang ?? currentLanguage() {
        case .es:
            return ["Ene", "Feb", "Mar", "Abr", "May", "Jun", "Jul", "Ago", "Sep", "Oct", "Nov", "Dic"]
        case .en:
            return ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        }
    }

    // MARK: - Tabla Español (ES)

    public static let tableES: [L10nKey: String] = [
        .langSystem: "Automático (Sistema)",
        .langSpanish: "Español",
        .langEnglish: "English",

        .menuNavigation: "Navegación",
        .menuImportCSV: "Importar CSV de Trade Republic…",
        .menuExportBackup: "Exportar backup (.json)…",
        .menuRestoreBackup: "Restaurar backup (.json)…",
        .menuRefreshPrices: "Actualizar precios",
        .menuSearchPositions: "Buscar en Posiciones",
        .menuEnablePrivacy: "Activar Modo Privacidad",
        .menuDisablePrivacy: "Desactivar Modo Privacidad",
        .menuCheckUpdates: "Buscar actualizaciones…",

        .sidebarSectionPortfolio: "Cartera",
        .sidebarSectionPlanning: "Planificación e IRPF",
        .sidebarResumen: "Resumen",
        .sidebarPosiciones: "Posiciones",
        .sidebarFiscalidad: "Fiscalidad",
        .sidebarRebalanceo: "Rebalanceo",
        .sidebarSimulador: "Simulador",
        .sidebarDividendos: "Dividendos",

        .toolbarCreateProfile: "Crear perfil",
        .toolbarNewProfile: "Nuevo perfil…",
        .toolbarImportCSV: "Importar CSV",
        .toolbarImportCSVHelp: "Importar uno o varios archivos CSV exportados de Trade Republic (⌘I)",
        .toolbarRefreshPrices: "Actualizar precios",
        .toolbarRefreshing: "Actualizando…",
        .toolbarSyncing: "Sincronizando…",
        .toolbarRefreshHelp: "Actualizar cotizaciones en EUR, históricos y splits desde Yahoo Finance (⌘R)",
        .toolbarMore: "Más",
        .toolbarMoreHelp: "Re-resolver tickers, ajustes y copias de seguridad JSON",
        .toolbarReResolveTickers: "Re-resolver tickers y divisas",
        .toolbarSettingsItem: "Ajustes (idioma, iCloud, alertas y barra de menú)…",
        .toolbarPrivacyEnableHelp: "Activar Modo Privacidad para ocultar importes en € (⌘P)",
        .toolbarPrivacyDisableHelp: "Desactivar Modo Privacidad (⌘P)",
        .welcomeTitle: "Bienvenido a TR Portfolio",
        .welcomeSubtitle: "Crea un perfil local para comenzar a importar tus CSV de Trade Republic de forma 100 % privada, o restaura un backup JSON existente.",
        .welcomeCreateFirstProfile: "Crear primer perfil",
        .welcomeRestoreBackup: "Restaurar backup (.json)",
        .dropCSVTitle: "Suelta tus archivos CSV de Trade Republic",
        .dropCSVSubtitleFmt: "Se importarán en el perfil «%@»",
        .commonClose: "Cerrar",
        .commonCancel: "Cancelar",
        .commonCreate: "Crear",
        .commonSave: "Guardar",
        .commonDelete: "Eliminar",
        .commonAdd: "Añadir",
        .commonShow: "Mostrar",
        .commonAccept: "Aceptar",
        .commonRetry: "Reintentar",
        .commonLater: "Más tarde",
        .commonQuit: "Salir",
        .commonClear: "Limpiar",

        .createProfileTitle: "Nuevo perfil",
        .createProfilePlaceholder: "Nombre del perfil (ej. Personal, Pareja, Ahorro…)",

        .rangeAllPill: "Todo",
        .range1DDesc: "Último día",
        .range1SDesc: "Última semana",
        .range1MDesc: "Último mes",
        .rangeYTDDesc: "Este año (YTD)",
        .range1ADesc: "Último año",
        .rangeAllDesc: "Desde el inicio",
        .chartModePerformance: "Rendimiento (€)",
        .chartModeTotalValue: "Valor total (€)",

        .benchNone: "Ninguno",
        .benchSP500: "S&P 500",
        .benchMSCIWorld: "MSCI World",
        .benchSelectorLabel: "Benchmark",
        .benchSelectorHelp: "Superponer un índice de referencia normalizado al inicio del rango",

        .navResumenFmt: "Resumen · %@",
        .overviewTotalWealth: "Patrimonio total · Valor actual",
        .overviewPressRefreshToValue: "Pulsa «Actualizar precios» para valorar tu cartera",
        .overviewHistoricalTotal: "Total histórico:",
        .overviewInvestedCapital: "Capital invertido",
        .overviewBuySingular: "compra",
        .overviewBuyPlural: "compras",
        .overviewAssetsCountFmt: "%d %@ · %d activos",
        .overviewPerksToggle: "Incluir Saveback / Stockperk como capital invertido",
        .overviewPerksToggleHelp: "Las participaciones de Saveback y Stockperk siempre se suman a tu patrimonio. Activa esta casilla para sumar también su importe al capital invertido.",
        .overviewUpdatedFmt: "Actualizado: %@",
        .overviewFeesTotal: "Comisiones totales",
        .overviewDividendsTotal: "Dividendos cobrados",
        .overviewInterestTotal: "Intereses de liquidez",
        .overviewValuedAssets: "Activos valorados",
        .overviewEmptyTitleFmt: "Sin operaciones en «%@»",
        .overviewEmptySubtitle: "Arrastra aquí uno o varios CSV de Trade Republic o pulsa el botón inferior para importarlos.",
        .overviewImportCSVButton: "Importar archivo CSV",
        .overviewTooltipPerformance: "Rendimiento",
        .overviewTooltipGain: "Ganancia",
        .overviewTooltipTotalValue: "Valor total",
        .overviewTooltipInvested: "Invertido",
        .overviewXIRRBadgeFmt: "TIR (XIRR): %@ anual",
        .overviewXIRRHelpFmt: "XIRR: rentabilidad anualizada personal ponderada por dinero sobre tus flujos de caja (%d días de histórico).",
        .overviewXIRRShortBadge: "TIR (XIRR): < 30 días",
        .overviewXIRRShortHelp: "Se necesitan al menos 30 días de histórico para anualizar la rentabilidad (XIRR).",
        .overviewTWRBadgeFmt: "TWR: %@",
        .overviewTWRAnnualizedFmt: " (%@ anualizado)",
        .overviewTWRHelpFmt: "TWR (Time-Weighted Return)%@: rendimiento real de tus activos independiente del ritmo de tus aportaciones. A diferencia de la XIRR (ponderada por dinero), elimina el efecto del calendario de compras.",
        .overviewDDBadgeFmt: "Max DD: %@ · %@",
        .overviewDDAtATH: "ATH",
        .overviewDDCurrentFmt: "Actual %@",
        .overviewDDPeakTroughFmt: " (pico %@ → valle %@)",
        .overviewDDAtATHNote: "Tu cartera está actualmente en máximos históricos (ATH).",
        .overviewDDFromATHNoteFmt: "Caída actual desde el máximo histórico (ATH): %@.",
        .overviewDDHelpFmt: "Drawdown máximo histórico: %@%@ calculado sobre la curva TWR sin efecto DCA. %@",
        .overviewExposureCurrencyTitle: "Exposición por divisa de cotización",
        .overviewExposureCurrencySubtitle: "Divisa original detectada en mercado",
        .overviewExposureTypeTitle: "Exposición por tipo de activo",
        .overviewExposureTypeSubtitle: "Clasificación automática (editable en detalle de activo)",

        .assetTypeETF: "ETF",
        .assetTypeStocks: "Acciones",
        .assetTypeCrypto: "Cripto",
        .assetTypeCommodities: "Materias primas / Oro",

        .navPosicionesFmt: "Posiciones (%d)",
        .positionsEmptyTitle: "Sin posiciones abiertas",
        .positionsEmptySubtitle: "Importa un CSV de Trade Republic para visualizar tus activos.",
        .positionsSearchPlaceholder: "Buscar activo, ISIN o ticker… (⌘F)",
        .positionsNoMatchesTitle: "Sin coincidencias",
        .positionsNoMatchesFmt: "Ningún activo coincide con «%@».",
        .positionsModeTable: "Tabla",
        .positionsModeMap: "Mapa",
        .colAsset: "Activo",
        .colSharesAvg: "Títulos / P. medio",
        .colCurrentPrice: "Precio actual",
        .colInvested: "Invertido",
        .colCurrentValue: "Valor actual",
        .colReturn: "Rentabilidad",
        .sortByFmt: "Ordenar por %@",
        .avgPricePrefixFmt: "P. medio: %@",
        .closeDatePrefixFmt: "Cierre: %@",
        .feesPrefixFmt: "Com: %@",
        .badgeCostAdjusted: "Coste ajustado",
        .badgeSplitFmt: "Split %d:1",
        .fxTooltipWithRateFmt: "Precio convertido automáticamente de %@ a EUR (1 %@ = %@ €)",
        .fxTooltipGenericFmt: "Precio convertido automáticamente de %@ a EUR",
        .costEditTooltipEdit: "Editar o eliminar el ajuste manual de coste",
        .costEditTooltipAdd: "Ajustar manualmente el coste de adquisición (€)",
        .treemapTitle: "Mapa de calor por valor actual (EUR)",
        .treemapLegendNegative: "Negativo",
        .treemapLegendNeutral: "0 % / sin precio",
        .treemapLegendPositive: "Positivo",
        .treemapNoPrice: "Sin precio",
        .treemapTooltipValue: "Valor actual",
        .treemapTooltipInvested: "Invertido",
        .treemapTooltipReturn: "Rentabilidad",
        .treemapTooltipWeight: "Peso",

        .costSheetTitle: "Ajustar coste de adquisición",
        .costSheetModeLabel: "Modo de ajuste",
        .costSheetModeTransferOnly: "Solo fila de transferencia (amount vacío)",
        .costSheetModeTotalInvested: "Capital invertido total de la posición",
        .costSheetAmountTransferLabel: "Coste real de la transferencia (€)",
        .costSheetAmountTotalLabel: "Capital invertido total (€)",
        .costSheetAmountPlaceholder: "Ej. 250,00",
        .costSheetNoteLabel: "Nota opcional",
        .costSheetNotePlaceholder: "Ej. Compra original en exchange externo",
        .costSheetInvalidAmount: "Introduce un importe válido en euros (≥ 0).",
        .costSheetDeleteButton: "Eliminar ajuste",

        .detailShares: "Títulos",
        .detailWeightFmt: "Peso: %@",
        .detailAvgPrice: "Precio medio",
        .detailInvestedFmt: "Invertido: %@",
        .detailCurrentValue: "Valor actual",
        .detailPriceFmt: "Precio: %@",
        .detailReturn: "Rentabilidad",
        .detailPriceEvolution: "Evolución del precio",
        .detailAvgPriceTagFmt: "P. medio %@",
        .detailAssetTypeTitle: "Tipo de activo (Exposición)",
        .detailAssetTypeSubtitle: "Clasificación usada en el panel de exposición de Resumen.",
        .detailPriceAlertsTitle: "Alertas de precio",
        .detailPriceAlertsSubtitle: "Notificación local al actualizar precios",
        .detailPricePlaceholder: "Precio (€)",
        .detailPriceAlertInvalid: "Introduce un precio objetivo válido (> 0 €).",
        .detailNoAlertsForAsset: "Sin alertas configuradas para este activo.",
        .detailAlertTriggered: "Disparada",
        .detailAlertRearm: "Re-armar",
        .detailAlertActive: "Activa",
        .detailAlertPaused: "Pausada",
        .detailAlertDeleteHelp: "Eliminar alerta",
        .detailMovementsTitleFmt: "Historial de movimientos (%d)",
        .detailNoMovements: "Sin movimientos registrados.",
        .detailColDate: "FECHA",
        .detailColType: "TIPO",
        .detailColShares: "TÍTULOS",
        .detailColPrice: "PRECIO",
        .detailColAmount: "IMPORTE",
        .txBuy: "Compra",
        .txSell: "Venta",
        .txDividend: "Dividendo",
        .txInterest: "Intereses",
        .txSaveback: "Saveback",
        .txStockperk: "Stockperk",
        .txTransferIn: "Transferencia +",
        .txTransferOut: "Transferencia -",

        .alertCondAbove: "Sube por encima de",
        .alertCondBelow: "Baja por debajo de",

        .navFiscalidadFmt: "Fiscalidad · %@",
        .fiscalTitle: "Resumen fiscal anual (IRPF · FIFO)",
        .fiscalSubtitle: "Ganancias/pérdidas patrimoniales cerradas e ingresos pasivos del ejercicio",
        .fiscalYearPicker: "Ejercicio",
        .fiscalAllYears: "Todos los años",
        .fiscalExportMenu: "Exportar informe",
        .fiscalExportPDF: "Exportar informe en PDF…",
        .fiscalExportCSV: "Exportar informe en CSV…",
        .fiscalExportHelp: "Exportar el resumen fiscal del ejercicio seleccionado en PDF o CSV",
        .fiscalKpiFIFOTitle: "Ganancia/Pérdida FIFO",
        .fiscalKpiFIFOLotSingular: "lote vendido",
        .fiscalKpiFIFOLotPlural: "lotes vendidos",
        .fiscalKpiFIFOSubFmt: "%d %@ · Adq: %@",
        .fiscalKpiDivTitle: "Dividendos (bruto)",
        .fiscalKpiIntTitle: "Intereses (bruto)",
        .fiscalKpiTaxNetFmt: "Ret: %@ · Neto: %@ (%d)",
        .fiscalKpiPassiveTotalTitle: "Total ingresos pasivos",
        .fiscalKpiPassiveSubFmt: "Retenciones: %@ · Neto: %@",
        .fiscalClosedSalesTitle: "Ventas cerradas (criterio FIFO)",
        .fiscalTotalTransmissionFmt: "Transmisión total: %@",
        .fiscalNoSales: "No hay ventas cerradas (SELL) en el ejercicio seleccionado.",
        .fiscalColBuySell: "COMPRA / VENTA",
        .fiscalColAsset: "ACTIVO",
        .fiscalColShares: "TÍTULOS",
        .fiscalColAcquisition: "ADQUISICIÓN",
        .fiscalColTransmission: "TRANSMISIÓN",
        .fiscalColResult: "RESULTADO",
        .fiscalBuyPrefixFmt: "C: %@",
        .fiscalDisclaimer: "Resumen informativo basado en método FIFO sobre tus CSV importados (incluyendo splits y comisiones). Verifica siempre con el informe fiscal oficial de Trade Republic antes de presentar el IRPF.",
        .fiscalExportPDFSuccessFmt: "Informe fiscal PDF exportado en %@",
        .fiscalExportPDFErrorFmt: "Error al exportar informe PDF: %@",
        .fiscalExportCSVSuccessFmt: "Informe fiscal CSV exportado en %@",
        .fiscalExportCSVErrorFmt: "Error al exportar informe CSV: %@",
        .pdfReportTitle: "TR Portfolio — Informe Fiscal Anual (IRPF · FIFO)",
        .pdfMetaFmt: "Perfil: %@   ·   Ejercicio: %@   ·   Generado: %@",
        .pdfSection1Title: "1. Ventas cerradas (criterio FIFO)",
        .pdfSection1ContTitle: "Ventas cerradas · criterio FIFO (continuación)",
        .pdfNoSalesBox: "No se registran ventas cerradas (SELL) en el ejercicio seleccionado.",
        .pdfColBuy: "COMPRA",
        .pdfColSell: "VENTA",
        .pdfColAssetISIN: "ACTIVO / ISIN",
        .pdfColFee: "COM.",
        .pdfTotalFIFO: "TOTAL FIFO",
        .pdfSection2Title: "2. Resumen anual de dividendos e intereses",
        .pdfColConcept: "CONCEPTO",
        .pdfColOperations: "OPERACIONES",
        .pdfColGross: "BRUTO (€)",
        .pdfColTax: "RETENCIÓN (€)",
        .pdfColNet: "NETO (€)",
        .pdfRowDividends: "Dividendos cobrados",
        .pdfRowInterest: "Intereses de liquidez",
        .pdfRowPassiveTotal: "Total ingresos pasivos",
        .pdfFooterDisclaimer: "Documento informativo generado localmente por TR Portfolio (método FIFO con splits y comisiones). Verifica siempre con el informe fiscal oficial de Trade Republic.",
        .pdfPageFmt: "Página %d",
        .csvHeaderTitle: "TR Portfolio - Informe Fiscal Anual (IRPF / FIFO)",
        .csvLabelProfile: "Perfil",
        .csvLabelYear: "Ejercicio",
        .csvLabelGenerated: "Generado",
        .csvSectionSales: "VENTAS CERRADAS (FIFO)",
        .csvSalesColumns: "Fecha Compra,Fecha Venta,Activo,ISIN,Titulos,Valor Adquisicion (EUR),Valor Transmision (EUR),Comisiones (EUR),Resultado (EUR)",
        .csvNoSalesRow: "Sin ventas cerradas en el ejercicio seleccionado,,,,,,,,",
        .csvSectionPassive: "RESUMEN DE INGRESOS PASIVOS",
        .csvPassiveColumns: "Concepto,Operaciones,Bruto (EUR),Retencion (EUR),Neto (EUR)",

        .navRebalanceoFmt: "Rebalanceo · %@",
        .rebalanceEmptyTitle: "Sin posiciones abiertas",
        .rebalanceEmptySubtitle: "Importa un CSV de Trade Republic para configurar tus objetivos de rebalanceo.",
        .rebalanceNextContribution: "Próxima aportación (€)",
        .rebalanceTargetSumFmt: "Suma objetivos: %@",
        .rebalanceMatchCurrent: "Igualar al actual",
        .rebalanceHintEmpty: "Define tus porcentajes objetivo (o pulsa «Igualar al actual») para calcular el reparto.",
        .rebalanceHintAdjustFmt: "La suma actual es %@; ajústala al 100 % para un reparto exacto.",
        .rebalanceTableTitle: "Reparto sin ventas (solo nuevas compras)",
        .rebalanceCurrentAfterFmt: "Cartera actual: %@ · Tras aportar: %@",
        .rebalanceColAsset: "ACTIVO",
        .rebalanceColCurrentPct: "% ACTUAL",
        .rebalanceColTargetPct: "% OBJETIVO",
        .rebalanceColDeviation: "DESVIACIÓN",
        .rebalanceColRecommended: "APORTACIÓN RECOM.",

        .navSimuladorFmt: "Simulador · %@",
        .simulatorTitle: "Simulador y proyección de cartera (1 a 60 años)",
        .simulatorConservative: "Conservador 5 %",
        .simulatorModerate: "Moderado 7 %",
        .simulatorHistoricalFmt: "Histórico (%@)",
        .simulatorReset: "Restablecer",
        .simulatorInitialCapital: "Capital inicial (€)",
        .simulatorInitialCapitalSub: "Precargado con el patrimonio actual del perfil",
        .simulatorMonthlyContrib: "Aportación mensual (€)",
        .simulatorPerMonthSuffix: "/mes",
        .simulatorPerYearSuffix: "/año",
        .simulatorExpectedReturn: "Rentabilidad anual esperada (%)",
        .simulatorExpectedReturnSub: "Capitalización mensual compuesta",
        .simulatorHorizonTitle: "Horizonte temporal (1–60 años)",
        .simulatorYearSingular: "año",
        .simulatorYearPlural: "años",
        .simulatorUntilFmt: "hasta %d",
        .simulatorHorizonSub: "Ajusta el horizonte hasta 60 años",
        .simulatorFinalValue: "Valor final estimado",
        .simulatorAfterYearsFmt: "al cabo de %d %@ (%d)",
        .simulatorTotalContributed: "Total aportado",
        .simulatorInitialPlusFmt: "Inicial + %@",
        .simulatorCompoundGain: "Beneficio interés compuesto",
        .simulatorOverContributedFmt: "%@ sobre aportado",
        .simulatorTooltipTodayFmt: "%d (Hoy)",
        .simulatorTooltipYearFmt: "%d · Año %d",
        .simulatorTooltipProjectedFmt: "Proyectado: %@",
        .simulatorTooltipContributedFmt: "Aportado: %@",
        .simulatorTooltipCompoundFmt: "Interés compuesto: %@",
        .simulatorDisclaimer: "Simulación teórica basada en rentabilidad anual constante con capitalización mensual. No incluye impuestos ni inflación.",
        .simulatorNoBuysSource: "Sin compras registradas",
        .simulatorLast12MSource: "Media mensual según compras reales (últimos 12 meses)",
        .simulatorYearSourceFmt: "Media mensual según compras reales de %d",
        .simulatorNoHistoryNote: "Sin histórico suficiente (≥ 6 meses); se usa 7 % por defecto.",
        .simulatorPreloadedXIRRNoteFmt: "Precargada con tu TIR real (XIRR: %@ anual).",
        .simulatorOutOfRangeXIRRNoteFmt: "TIR real actual (%@) fuera de rango típico; se usa 7 % por defecto.",
        .simulatorShortXIRRNoteFmt: "TIR actual %@ (< 6 meses de histórico); se usa 7 % por defecto.",

        .navDividendosFmt: "Dividendos e intereses · %@",
        .dividendsTitle: "Dividendos e intereses por mes",
        .dividendsSubtitle: "Comparativa mensual (Ene–Dic) agrupada por año",
        .dividendsFilterAll: "Todos",
        .dividendsFilterDividends: "Dividendos",
        .dividendsFilterInterest: "Intereses",
        .dividendsEmptyTitle: "Sin dividendos ni intereses registrados",
        .dividendsEmptySubtitle: "Cuando tu perfil contenga operaciones DIVIDEND o INTEREST_PAYMENT aparecerá aquí la comparativa mensual por años.",
        .dividendsMonthsFmt: "%d meses",
        .dividendsMonthlyAvgFmt: "Media mensual: %@/mes",

        .menuBarTopAssets: "PRINCIPALES ACTIVOS",
        .menuBarOpenApp: "Abrir TR Portfolio",
        .menuBarRefreshHelp: "Actualizar precios en EUR",
        .menuBarEmptyPrompt: "Abre la app para crear tu primer perfil e importar tus CSV de Trade Republic.",
        .menuBarTotalLabel: "· Total",
        .menuBarUpdatedFmt: "Actualizado: %@",

        .settingsTabGeneral: "General",
        .settingsTabAlerts: "Alertas",
        .settingsTabSync: "Sincronización",
        .settingsLanguageSection: "Idioma / Language",
        .settingsLanguagePicker: "Idioma de la aplicación",
        .settingsLanguageHint: "El cambio se aplica al instante en toda la interfaz, gráficos y barra de menú.",
        .settingsInterfaceSection: "Interfaz y barra de menú",
        .settingsShowMenuBarTitle: "Mostrar widget en la barra de menú",
        .settingsShowMenuBarSub: "Consulta patrimonio, variación 1D y top 3 activos desde la barra superior de macOS.",
        .settingsPrivacyTitle: "Modo Privacidad activo (⌘P)",
        .settingsPrivacySub: "Oculta todos los importes en euros (•••• €) manteniendo visibles porcentajes y gráficas.",
        .settingsUpdatesSection: "Actualizaciones",
        .settingsUpdatesSubtitle: "Comprueba manualmente si existe una versión más reciente para macOS.",
        .settingsCheckUpdatesButton: "Buscar actualizaciones",
        .settingsCheckingUpdates: "Buscando…",
        .settingsUpToDateFmt: "Tienes la última versión disponible (v%@ · último release %@).",
        .settingsNewVersionFmt: "Nueva versión disponible: %@",
        .settingsOpenGitHub: "Abrir en GitHub",
        .settingsRebalanceAlertSection: "Alerta de rebalanceo (Target Allocation)",
        .settingsRebalanceAlertToggle: "Avisar si algún activo se desvía de su % objetivo",
        .settingsRebalanceAlertSub: "Se evalúa localmente al actualizar precios (máximo un aviso cada 24 h por activo).",
        .settingsRebalanceThreshold: "Umbral de desviación:",
        .settingsPriceAlertsSection: "Alertas de precio en EUR",
        .settingsPriceAlertsNeedCSV: "Importa un CSV primero para configurar alertas sobre tus activos.",
        .settingsSelectAsset: "Seleccionar activo…",
        .settingsSelectAssetError: "Elige un activo.",
        .settingsNoPriceAlertsHint: "No tienes alertas de precio activas. También puedes añadirlas desde la vista de detalle de cualquier activo.",
        .settingsNotificationsFootnote: "Las notificaciones son 100 % locales (UserNotifications) y solo solicitan permiso a macOS cuando activas alguna alerta.",
        .settingsStorageSection: "Almacenamiento y sincronización",
        .settingsBadgeCustomFolder: "Carpeta personalizada",
        .settingsBadgeLocalDefault: "Local por defecto",
        .settingsStorageDescription: "Por defecto, tus datos se guardan localmente en Application Support. Si quieres sincronizar tu cartera entre varios Mac, selecciona una carpeta dentro de iCloud Drive (o cualquier carpeta sincronizada).",
        .settingsActiveLocation: "UBICACIÓN ACTIVA",
        .settingsChooseFolder: "Elegir carpeta (iCloud Drive…)",
        .settingsBackToLocal: "Volver a almacenamiento local",
        .settingsFolderOpenErrorFmt: "No se pudo abrir la carpeta: %@",

        .csvPreviewTitle: "Resumen antes de importar CSV",
        .csvPreviewSubtitleFmt: "Perfil destino: %@ · %@",
        .csvPreviewNewSingular: "transacción nueva",
        .csvPreviewNewPlural: "transacciones nuevas",
        .csvPreviewDupSingular: "duplicada omitida",
        .csvPreviewDupPlural: "duplicadas omitidas",
        .csvPreviewIssueSingular: "error / incompleta",
        .csvPreviewIssuePlural: "errores o incompletas",
        .csvPreviewNonInvFmt: "Se han filtrado automáticamente %d filas no relacionadas con inversión (pagos con tarjeta, ingresos de efectivo o canceladas).",
        .csvPreviewUnresolvedFmt: "Al confirmar, se resolverán automáticamente %d nuevos activos en EUR.",
        .csvPreviewShowIssuesSingular: "Ver 1 fila con incidencia",
        .csvPreviewShowIssuesPlural: "Ver %d filas con incidencias",
        .csvPreviewLineFmt: "%@ · Línea %d",
        .csvPreviewNothingNew: "No hay transacciones nuevas para añadir; todas las operaciones válidas ya existían en este perfil.",
        .csvPreviewConfirmFmt: "Importar %d nuevas",
        .csvPreviewConfirmSingular: "Importar 1 nueva",

        .updateCheckingTitle: "Buscando actualizaciones…",
        .updateCheckingSubFmt: "Consultando GitHub Releases para TR Portfolio v%@",
        .updateAvailableTitleFmt: "Nueva versión disponible: %@",
        .updateAvailableSubFmt: "Versión instalada: v%@ · Publicado en GitHub Releases",
        .updateOpenInGitHub: "Abrir release en GitHub",
        .updateUpToDateTitle: "TR Portfolio está actualizado",
        .updateUpToDateSubFmt: "Tienes la versión v%@ (último release publicado: %@).",
        .updateFailedTitle: "No se pudo comprobar actualizaciones",

        .statusImportSavingFmt: "Guardando %d operaciones nuevas…",
        .statusImportDoneFmt: "Importación lista: +%d nuevas (%d duplicadas omitidas)",
        .statusResolvingFmt: "Resolviendo %d/%d activos (%@)…",
        .statusNoAssetsToRefresh: "No hay activos todavía para actualizar precios.",
        .statusVerifyingTickerFmt: "Verificando ticker %d/%d (%@)…",
        .statusRefreshingPricesFmt: "Actualizando precios %d/%d (%@)…",
        .statusPricesUpdatedFmt: "Precios actualizados (%d/%d activos%@)",
        .statusFXSuffixFmt: " · %d con conversión FX a EUR",
        .statusCostSavedFmt: "Coste manual guardado para %@ (%@)",
        .statusCostDeletedFmt: "Ajuste manual eliminado para %@",
        .statusObjectivesMatched: "Objetivos igualados al peso actual de la cartera.",
        .statusObjectivesCleared: "Objetivos de rebalanceo limpiados.",
        .statusBackupRestoredFmt: "Backup restaurado: %d perfiles, %d operaciones y %d tickers.",
        .statusBackupExportedFmt: "Backup exportado en %@",
        .statusStorageSyncedExistingFmt: "Sincronizado con carpeta existente: %@ (%d perfiles)",
        .statusStorageSyncedNewFmt: "Datos guardados y sincronizados en %@",
        .statusStorageRestoredLocal: "Almacenamiento restaurado a carpeta local (Application Support).",
        .statusAlertCreatedFmt: "Alerta creada para %@: %@ %@",
        .notifPriceAlertTitleFmt: "Alerta de precio · %@",
        .notifPriceAlertBodyFmt: "Cotización actual: %@ (%@).",
        .notifRebalanceTitleFmt: "Desviación de rebalanceo · %@",
        .notifRebalanceSubFmt: "Desviación %@ (umbral ±%@)",
        .notifRebalanceBodyFmt: "Actual: %@ vs objetivo %@ (%@).",
        .notifOverweight: "sobreponderado",
        .notifUnderweight: "infraponderado",

        .seriesInsufficientHistory: "Sin datos históricos suficientes para este rango.",
        .seriesNoOpenPositions1D: "No hay posiciones abiertas para mostrar el rango 1D.",
        .seriesOpeningLabel: "Apertura",
        .seriesCurrentLabel: "Actual",
        .seriesPrevCloseTooltipFmt: "%@ · Cierre anterior",
        .seriesLastCloseTooltipFmt: "%@ · Último cierre",
        .seriesNoIntradayNoteFmt: "Sin velas intradía · Comparativa con último cierre (%@)",
        .seriesIntradayClosedNoteFmt: "Intradía %@ (%@–%@) · %d en último cierre",
        .seriesIntradayNoteFmt: "Intradía %@ (%@–%@)",
        .assetSeriesNoHistory: "Sin histórico de cotizaciones para este activo.",
        .assetSeriesNoIntradayFmt: "Sin velas intradía · Último cierre (%@)",

        .tickerGold: "Oro",
        .tickerOil: "Petróleo",
        .tickerRefreshing: "Cargando mercado…",
        .settingsShowMarketTickerTitle: "Mostrar tira de mercado superior (Market Ticker)",
        .settingsShowMarketTickerSub: "Muestra EUR/USD, BTC, Oro, S&P 500 y Petróleo en la parte superior de Resumen.",
        .settingsGoalSection: "Objetivo de patrimonio",
        .settingsGoalNameLabel: "Nombre del objetivo",
        .settingsGoalNamePlaceholder: "Ej. Objetivo 2027",
        .settingsGoalAmountLabel: "Meta en euros (€)",
        .settingsGoalHint: "Se muestra como tarjeta de progreso en Resumen. Déjalo en 0 para desactivar la meta.",
        .dashboardGoalDefaultTitle: "Mi Objetivo",
        .dashboardGoalCompletedFmt: "%@ completado",
        .dashboardGoalRemainingFmt: "Faltan %@",
        .dashboardGoalReached: "¡Objetivo alcanzado!",
        .dashboardGoalUnsetHint: "Define una meta de patrimonio para seguir tu progreso visualmente.",
        .dashboardGoalConfigure: "Configurar",
        .dashboardGoalEditHelp: "Editar objetivo de patrimonio",
        .dashboardGoalSheetTitle: "Editar objetivo de patrimonio",
        .dashboardGoalClear: "Quitar objetivo",
        .dashboardKPICost: "Coste (Invertido)",
        .dashboardKPIGainLoss: "Ganancia / Pérdida",
        .dashboardKPIXIRR: "XIRR (TIR)",
        .dashboardKPITWR: "TWR",
        .dashboardKPIDrawdown: "Drawdown máx.",
        .dashboardKPIDividendsYTD: "Dividendos YTD",
        .dashboardKPIDividendsAllFmt: "Total histórico: %@",
        .dashboardAllocationTitle: "Asignación",
        .dashboardAllocationTabType: "Tipo",
        .dashboardAllocationTabCurrency: "Divisa",
        .dashboardAllocationShowMore: "Ver más",
        .dashboardAllocationEmpty: "Sin activos valorados",
        .dashboardPositionsTitle: "Posiciones",
        .dashboardPositionsSearchPlaceholder: "Buscar por ticker o nombre…",
        .dashboardPositionsViewAll: "Ver todas",
        .dashboardPositionsNoMatches: "Sin activos que coincidan con el filtro.",
        .dashboardSortWeight: "Peso",
        .dashboardSortDaily: "Movimiento diario",
        .dashboardSortReturn: "Rentabilidad",
        .dashboardColDaily: "1D",
        .dashboardLastSyncFmt: "Última sincronización: %@",

        .simulatorParametersTitle: "Parámetros de proyección",
        .simulatorInflationToggle: "Ajustar a inflación (2,5 %)",
        .simulatorInflationSub: "Muestra el poder adquisitivo en euros de hoy",
        .simulatorRealFinalValue: "Valor real estimado (hoy)",
        .simulatorNominalCompareFmt: "Nominal: %@",
        .simulatorLegendContributed: "Capital aportado",
        .simulatorLegendInterest: "Interés compuesto",
        .simulatorLegendNominal: "Nominal",
        .simulatorTooltipColContributed: "Aportado",
        .simulatorTooltipColInterest: "Interés",
        .simulatorTooltipColTotal: "Total",
        .simulatorTooltipColNominal: "Nominal",
        .simulatorInflationActiveDisclaimer: "Simulación ajustada a una inflación constante del 2,5 % anual (poder adquisitivo equivalente en euros de hoy). No incluye impuestos.",

        .menuLoadDemo: "Cargar cartera de ejemplo (Demo)",
        .menuExitDemo: "Salir del modo Demo",
        .menuCommandPalette: "Paleta de comandos…",
        .demoBannerTitleFmt: "Modo Demo activo · %d operaciones (2024–2026)",
        .demoBannerSubtitle: "Tu cartera real está intacta y no se modifica mientras exploras la demo.",
        .demoExitButton: "Salir del modo Demo",
        .demoLoadButton: "Probar cartera Demo",
        .demoConfirmTitle: "¿Activar el modo Demo?",
        .demoConfirmMessage: "Se abrirá una cartera de ejemplo aislada (+60 operaciones entre 2024 y 2026). Tu cartera real no se borrará ni modificará y podrás volver en cualquier momento.",
        .demoConfirmProceed: "Abrir modo Demo",
        .demoStatusLoadedFmt: "Modo Demo activado (%d operaciones de ejemplo · 2024–2026).",
        .demoStatusExited: "Has salido del modo Demo y vuelto a tu cartera real.",
        .detailNotesTitle: "Notas / Tesis de inversión",
        .detailNotesSubtitle: "Guardado automático local en este perfil",
        .detailNotesPlaceholder: "Escribe aquí tus motivos de compra, precio objetivo mental, riesgos o recordatorios…",
        .detailNotesSaved: "Guardado",
        .detailNotesClear: "Borrar nota",
        .positionsHasNoteTooltipFmt: "Nota: %@",
        .cmdPalettePlaceholder: "Buscar comando o activo (nombre, ticker o ISIN)…",
        .cmdPaletteEmptyTitle: "Sin resultados para tu búsqueda.",
        .cmdPaletteSectionAssets: "ACTIVOS EN CARTERA",
        .cmdPaletteSectionNavigation: "NAVEGACIÓN",
        .cmdPaletteSectionActions: "ACCIONES RÁPIDAS",
        .cmdPaletteActionRefresh: "Actualizar precios",
        .cmdPaletteActionImportCSV: "Importar CSV de Trade Republic",
        .cmdPaletteActionTogglePrivacy: "Alternar Modo Privacidad",
        .cmdPaletteActionSwitchLanguage: "Cambiar idioma a English",
        .cmdPaletteActionLoadDemo: "Cargar cartera de ejemplo (Demo)",
        .cmdPaletteActionExitDemo: "Salir del modo Demo",
        .cmdPaletteNavSettings: "Ajustes",
        .cmdPaletteFooterHint: "↑↓ Navegar · ↵ Ejecutar · Esc Cerrar",

        .updateNowButton: "Actualizar ahora",
        .updateViewNotesGitHub: "Ver novedades en GitHub",
        .updaterDownloadingFmt: "Descargando actualización… %@",
        .updaterExtracting: "Descomprimiendo paquete de la aplicación…",
        .updaterInstalling: "Instalando nueva versión y reiniciando…",
        .updaterManualRequiredTitle: "Instalación manual en Finder",
        .updaterManualRequiredSub: "La app actual no está en una carpeta con permisos de escritura. Se ha abierto el archivo .zip descargado en Finder para que puedas arrastrar TR Portfolio.app a Aplicaciones.",
        .updaterRevealInFinder: "Mostrar .zip en Finder",
        .updaterExtractFailed: "No se pudo descomprimir el paquete de actualización (.zip).",
        .updaterAppNotFound: "No se encontró TR Portfolio.app dentro del archivo descargado.",
        .updaterDownloadFailedFmt: "Error al descargar la actualización: %@",
        .updaterUntrustedURL: "La URL de descarga no pertenece a GitHub Releases de sfrutosr/tr-portfolio.",
        .errGitHubInvalidURL: "URL de GitHub Releases inválida.",
        .errGitHubInvalidResponse: "Respuesta no válida de GitHub.",
        .errGitHubHTTPFmt: "GitHub devolvió HTTP %d.",
        .errGitHubCheckFailedFmt: "No se pudo comprobar actualizaciones: %@",
        .errYahooEmptySymbol: "El símbolo o ISIN está vacío.",
        .errYahooTickerNotFoundFmt: "No se encontró un ticker de Yahoo Finance para %@.",
        .errYahooNoValidPricesFmt: "Yahoo Finance no devolvió ningún cierre válido para %@.",
        .errYahooFXUnavailableFmt: "No se pudo obtener el tipo de cambio %@→EUR desde Yahoo Finance.",
        .errYahooHTTPFmt: "Error HTTP %d al consultar Yahoo Finance.",
        .errDiskSaveFailedFmt: "No se pudo guardar en disco: %@",
        .errCSVReadFailedFmt: "No se pudo leer el archivo UTF-8: %@",

        .toolbarDeleteProfileFmt: "Eliminar perfil «%@»…",
        .profileDeleteConfirmTitleFmt: "¿Eliminar el perfil «%@»?",
        .profileDeleteConfirmMessageFmt: "Se eliminarán permanentemente este perfil, sus %d operaciones, notas, ajustes de coste, objetivos de rebalanceo y caché huérfana asociada. Esta acción no se puede deshacer.",
        .profileDeleteButton: "Eliminar perfil",
        .profileCannotDeleteLastHint: "No puedes eliminar el único perfil existente.",
        .profileStatusDeletedFmt: "Perfil «%@» eliminado (%d operaciones borradas).",
        .settingsProfilesSection: "Perfiles",
        .settingsProfilesActiveBadge: "Activo",
        .settingsProfilesSwitchButton: "Usar",
        .settingsProfilesTxCountFmt: "%d operaciones",
        .settingsProfilesDemoNotice: "Sal del modo Demo para gestionar o eliminar tus perfiles reales.",
        .demoExitConfirmTitle: "Salir del modo Demo",
        .demoExitConfirmMessage: "Volverás a tu perfil real. ¿Quieres eliminar automáticamente el perfil Demo para mantener limpio el selector de perfiles?",
        .demoExitAndDeleteButton: "Volver y eliminar Demo",
        .demoExitKeepButton: "Conservar en el selector",
        .demoStatusExitedDeleted: "Has salido del modo Demo y se ha eliminado el perfil Demo.",
        .demoStatusExitedKept: "Has salido del modo Demo (Demo Portfolio conservado en el selector de perfiles).",
        .sidebarSearchButton: "Buscar…",
        .sidebarLocalBadge: "100 % local"
    ]

    // MARK: - English Table (EN)

    public static let tableEN: [L10nKey: String] = [
        .langSystem: "Automatic (System)",
        .langSpanish: "Español",
        .langEnglish: "English",

        .menuNavigation: "Navigation",
        .menuImportCSV: "Import Trade Republic CSV…",
        .menuExportBackup: "Export Backup (.json)…",
        .menuRestoreBackup: "Restore Backup (.json)…",
        .menuRefreshPrices: "Refresh Prices",
        .menuSearchPositions: "Search Positions",
        .menuEnablePrivacy: "Enable Privacy Mode",
        .menuDisablePrivacy: "Disable Privacy Mode",
        .menuCheckUpdates: "Check for Updates…",

        .sidebarSectionPortfolio: "Portfolio",
        .sidebarSectionPlanning: "Planning & Taxes",
        .sidebarResumen: "Overview",
        .sidebarPosiciones: "Positions",
        .sidebarFiscalidad: "Tax Report",
        .sidebarRebalanceo: "Rebalancing",
        .sidebarSimulador: "Simulator",
        .sidebarDividendos: "Dividends",

        .toolbarCreateProfile: "Create Profile",
        .toolbarNewProfile: "New Profile…",
        .toolbarImportCSV: "Import CSV",
        .toolbarImportCSVHelp: "Import one or more CSV files exported from Trade Republic (⌘I)",
        .toolbarRefreshPrices: "Refresh Prices",
        .toolbarRefreshing: "Refreshing…",
        .toolbarSyncing: "Syncing…",
        .toolbarRefreshHelp: "Refresh EUR quotes, daily history and splits from Yahoo Finance (⌘R)",
        .toolbarMore: "More",
        .toolbarMoreHelp: "Re-resolve tickers, settings and JSON backups",
        .toolbarReResolveTickers: "Re-resolve Tickers & Currencies",
        .toolbarSettingsItem: "Settings (language, iCloud, alerts & menu bar)…",
        .toolbarPrivacyEnableHelp: "Enable Privacy Mode to hide € amounts (⌘P)",
        .toolbarPrivacyDisableHelp: "Disable Privacy Mode (⌘P)",
        .welcomeTitle: "Welcome to TR Portfolio",
        .welcomeSubtitle: "Create a local profile to start importing your Trade Republic CSV files 100% privately, or restore an existing JSON backup.",
        .welcomeCreateFirstProfile: "Create First Profile",
        .welcomeRestoreBackup: "Restore Backup (.json)",
        .dropCSVTitle: "Drop your Trade Republic CSV files",
        .dropCSVSubtitleFmt: "They will be imported into profile “%@”",
        .commonClose: "Close",
        .commonCancel: "Cancel",
        .commonCreate: "Create",
        .commonSave: "Save",
        .commonDelete: "Delete",
        .commonAdd: "Add",
        .commonShow: "Reveal",
        .commonAccept: "OK",
        .commonRetry: "Retry",
        .commonLater: "Later",
        .commonQuit: "Quit",
        .commonClear: "Clear",

        .createProfileTitle: "New Profile",
        .createProfilePlaceholder: "Profile name (e.g. Personal, Partner, Savings…)",

        .rangeAllPill: "All",
        .range1DDesc: "Last day",
        .range1SDesc: "Last week",
        .range1MDesc: "Last month",
        .rangeYTDDesc: "Year to date (YTD)",
        .range1ADesc: "Last year",
        .rangeAllDesc: "Since inception",
        .chartModePerformance: "Return (€)",
        .chartModeTotalValue: "Total Value (€)",

        .benchNone: "None",
        .benchSP500: "S&P 500",
        .benchMSCIWorld: "MSCI World",
        .benchSelectorLabel: "Benchmark",
        .benchSelectorHelp: "Overlay a reference index normalized to the start of the selected range",

        .navResumenFmt: "Overview · %@",
        .overviewTotalWealth: "Total Portfolio · Market Value",
        .overviewPressRefreshToValue: "Click “Refresh Prices” to value your portfolio",
        .overviewHistoricalTotal: "All-time return:",
        .overviewInvestedCapital: "Invested Capital",
        .overviewBuySingular: "buy",
        .overviewBuyPlural: "buys",
        .overviewAssetsCountFmt: "%d %@ · %d assets",
        .overviewPerksToggle: "Include Saveback / Stockperk as invested capital",
        .overviewPerksToggleHelp: "Saveback and Stockperk shares always count toward your total portfolio value. Enable this option to also include their value in invested capital.",
        .overviewUpdatedFmt: "Updated: %@",
        .overviewFeesTotal: "Total Fees",
        .overviewDividendsTotal: "Dividends Received",
        .overviewInterestTotal: "Cash Interest",
        .overviewValuedAssets: "Priced Assets",
        .overviewEmptyTitleFmt: "No transactions in “%@”",
        .overviewEmptySubtitle: "Drag and drop one or more Trade Republic CSV files here, or click the button below to import them.",
        .overviewImportCSVButton: "Import CSV File",
        .overviewTooltipPerformance: "Return",
        .overviewTooltipGain: "Gain",
        .overviewTooltipTotalValue: "Total Value",
        .overviewTooltipInvested: "Invested",
        .overviewXIRRBadgeFmt: "XIRR: %@ / yr",
        .overviewXIRRHelpFmt: "XIRR (Money-Weighted Return): personal annualized return across your real cash flows (%d days of history).",
        .overviewXIRRShortBadge: "XIRR: < 30 days",
        .overviewXIRRShortHelp: "At least 30 days of history are required to annualize XIRR.",
        .overviewTWRBadgeFmt: "TWR: %@",
        .overviewTWRAnnualizedFmt: " (%@ annualized)",
        .overviewTWRHelpFmt: "TWR (Time-Weighted Return)%@: pure asset performance independent of your contribution schedule. Unlike XIRR (money-weighted), it removes the timing effect of deposits.",
        .overviewDDBadgeFmt: "Max DD: %@ · %@",
        .overviewDDAtATH: "ATH",
        .overviewDDCurrentFmt: "Current %@",
        .overviewDDPeakTroughFmt: " (peak %@ → trough %@)",
        .overviewDDAtATHNote: "Your portfolio is currently at its all-time high (ATH).",
        .overviewDDFromATHNoteFmt: "Current drawdown from all-time high (ATH): %@.",
        .overviewDDHelpFmt: "Historical max drawdown: %@%@ computed on the DCA-free TWR curve. %@",
        .overviewExposureCurrencyTitle: "Currency Exposure",
        .overviewExposureCurrencySubtitle: "Original listing currency detected in market",
        .overviewExposureTypeTitle: "Asset Type Exposure",
        .overviewExposureTypeSubtitle: "Automatic classification (editable in asset detail)",

        .assetTypeETF: "ETF",
        .assetTypeStocks: "Stocks",
        .assetTypeCrypto: "Crypto",
        .assetTypeCommodities: "Commodities / Gold",

        .navPosicionesFmt: "Positions (%d)",
        .positionsEmptyTitle: "No Open Positions",
        .positionsEmptySubtitle: "Import a Trade Republic CSV file to view your holdings.",
        .positionsSearchPlaceholder: "Search asset, ISIN or ticker… (⌘F)",
        .positionsNoMatchesTitle: "No Matches",
        .positionsNoMatchesFmt: "No asset matches “%@”.",
        .positionsModeTable: "Table",
        .positionsModeMap: "Heatmap",
        .colAsset: "Asset",
        .colSharesAvg: "Shares / Avg Price",
        .colCurrentPrice: "Current Price",
        .colInvested: "Invested",
        .colCurrentValue: "Market Value",
        .colReturn: "Return",
        .sortByFmt: "Sort by %@",
        .avgPricePrefixFmt: "Avg: %@",
        .closeDatePrefixFmt: "Close: %@",
        .feesPrefixFmt: "Fees: %@",
        .badgeCostAdjusted: "Adjusted Cost",
        .badgeSplitFmt: "Split %d:1",
        .fxTooltipWithRateFmt: "Automatically converted from %@ to EUR (1 %@ = %@ €)",
        .fxTooltipGenericFmt: "Automatically converted from %@ to EUR",
        .costEditTooltipEdit: "Edit or remove manual cost basis adjustment",
        .costEditTooltipAdd: "Manually adjust cost basis (€)",
        .treemapTitle: "Portfolio Heatmap by Market Value (EUR)",
        .treemapLegendNegative: "Negative",
        .treemapLegendNeutral: "0% / unpriced",
        .treemapLegendPositive: "Positive",
        .treemapNoPrice: "Unpriced",
        .treemapTooltipValue: "Market Value",
        .treemapTooltipInvested: "Invested",
        .treemapTooltipReturn: "Return",
        .treemapTooltipWeight: "Weight",

        .costSheetTitle: "Adjust Cost Basis",
        .costSheetModeLabel: "Adjustment Mode",
        .costSheetModeTransferOnly: "Transfer row only (empty amount)",
        .costSheetModeTotalInvested: "Total invested capital for this position",
        .costSheetAmountTransferLabel: "Actual cost of transfer (€)",
        .costSheetAmountTotalLabel: "Total invested capital (€)",
        .costSheetAmountPlaceholder: "e.g. 250.00",
        .costSheetNoteLabel: "Optional Note",
        .costSheetNotePlaceholder: "e.g. Original purchase on external exchange",
        .costSheetInvalidAmount: "Enter a valid amount in EUR (≥ 0).",
        .costSheetDeleteButton: "Remove Adjustment",

        .detailShares: "Shares",
        .detailWeightFmt: "Weight: %@",
        .detailAvgPrice: "Avg Buy Price",
        .detailInvestedFmt: "Invested: %@",
        .detailCurrentValue: "Market Value",
        .detailPriceFmt: "Price: %@",
        .detailReturn: "Return",
        .detailPriceEvolution: "Price History",
        .detailAvgPriceTagFmt: "Avg %@",
        .detailAssetTypeTitle: "Asset Type (Exposure)",
        .detailAssetTypeSubtitle: "Category used in the Overview exposure panel.",
        .detailPriceAlertsTitle: "Price Alerts",
        .detailPriceAlertsSubtitle: "Local notification on price refresh",
        .detailPricePlaceholder: "Price (€)",
        .detailPriceAlertInvalid: "Enter a valid target price (> 0 €).",
        .detailNoAlertsForAsset: "No alerts configured for this asset.",
        .detailAlertTriggered: "Triggered",
        .detailAlertRearm: "Re-arm",
        .detailAlertActive: "Active",
        .detailAlertPaused: "Paused",
        .detailAlertDeleteHelp: "Delete alert",
        .detailMovementsTitleFmt: "Transaction History (%d)",
        .detailNoMovements: "No recorded transactions.",
        .detailColDate: "DATE",
        .detailColType: "TYPE",
        .detailColShares: "SHARES",
        .detailColPrice: "PRICE",
        .detailColAmount: "AMOUNT",
        .txBuy: "Buy",
        .txSell: "Sell",
        .txDividend: "Dividend",
        .txInterest: "Interest",
        .txSaveback: "Saveback",
        .txStockperk: "Stockperk",
        .txTransferIn: "Transfer In",
        .txTransferOut: "Transfer Out",

        .alertCondAbove: "Rises above",
        .alertCondBelow: "Drops below",

        .navFiscalidadFmt: "Tax Report · %@",
        .fiscalTitle: "Annual Tax Summary (FIFO)",
        .fiscalSubtitle: "Realized capital gains/losses and passive income for the selected tax year",
        .fiscalYearPicker: "Tax Year",
        .fiscalAllYears: "All Years",
        .fiscalExportMenu: "Export Report",
        .fiscalExportPDF: "Export PDF Report…",
        .fiscalExportCSV: "Export CSV Report…",
        .fiscalExportHelp: "Export the tax summary for the selected year as PDF or CSV",
        .fiscalKpiFIFOTitle: "FIFO Gain / Loss",
        .fiscalKpiFIFOLotSingular: "lot sold",
        .fiscalKpiFIFOLotPlural: "lots sold",
        .fiscalKpiFIFOSubFmt: "%d %@ · Cost: %@",
        .fiscalKpiDivTitle: "Dividends (Gross)",
        .fiscalKpiIntTitle: "Interest (Gross)",
        .fiscalKpiTaxNetFmt: "Tax: %@ · Net: %@ (%d)",
        .fiscalKpiPassiveTotalTitle: "Total Passive Income",
        .fiscalKpiPassiveSubFmt: "Withholding: %@ · Net: %@",
        .fiscalClosedSalesTitle: "Closed Sales (FIFO Method)",
        .fiscalTotalTransmissionFmt: "Total proceeds: %@",
        .fiscalNoSales: "No closed sales (SELL) in the selected tax year.",
        .fiscalColBuySell: "BUY / SELL",
        .fiscalColAsset: "ASSET",
        .fiscalColShares: "SHARES",
        .fiscalColAcquisition: "COST BASIS",
        .fiscalColTransmission: "PROCEEDS",
        .fiscalColResult: "GAIN / LOSS",
        .fiscalBuyPrefixFmt: "B: %@",
        .fiscalDisclaimer: "Informational FIFO summary based on your imported CSVs (including splits and fees). Always verify against Trade Republic’s official annual tax report before filing.",
        .fiscalExportPDFSuccessFmt: "PDF tax report exported to %@",
        .fiscalExportPDFErrorFmt: "Failed to export PDF report: %@",
        .fiscalExportCSVSuccessFmt: "CSV tax report exported to %@",
        .fiscalExportCSVErrorFmt: "Failed to export CSV report: %@",
        .pdfReportTitle: "TR Portfolio — Annual Tax Report (FIFO)",
        .pdfMetaFmt: "Profile: %@   ·   Tax Year: %@   ·   Generated: %@",
        .pdfSection1Title: "1. Closed Sales (FIFO Method)",
        .pdfSection1ContTitle: "Closed Sales · FIFO Method (continued)",
        .pdfNoSalesBox: "No closed sales (SELL) recorded for the selected tax year.",
        .pdfColBuy: "BUY DATE",
        .pdfColSell: "SELL DATE",
        .pdfColAssetISIN: "ASSET / ISIN",
        .pdfColFee: "FEES",
        .pdfTotalFIFO: "FIFO TOTAL",
        .pdfSection2Title: "2. Annual Dividends & Interest Summary",
        .pdfColConcept: "CATEGORY",
        .pdfColOperations: "COUNT",
        .pdfColGross: "GROSS (€)",
        .pdfColTax: "TAX (€)",
        .pdfColNet: "NET (€)",
        .pdfRowDividends: "Dividends received",
        .pdfRowInterest: "Cash interest",
        .pdfRowPassiveTotal: "Total passive income",
        .pdfFooterDisclaimer: "Informational document generated locally by TR Portfolio (FIFO with splits and fees). Always verify against Trade Republic’s official tax statement.",
        .pdfPageFmt: "Page %d",
        .csvHeaderTitle: "TR Portfolio - Annual Tax Report (FIFO)",
        .csvLabelProfile: "Profile",
        .csvLabelYear: "Tax Year",
        .csvLabelGenerated: "Generated",
        .csvSectionSales: "CLOSED SALES (FIFO)",
        .csvSalesColumns: "Buy Date,Sell Date,Asset,ISIN,Shares,Cost Basis (EUR),Proceeds (EUR),Fees (EUR),Gain/Loss (EUR)",
        .csvNoSalesRow: "No closed sales in the selected tax year,,,,,,,,",
        .csvSectionPassive: "PASSIVE INCOME SUMMARY",
        .csvPassiveColumns: "Category,Count,Gross (EUR),Withholding Tax (EUR),Net (EUR)",

        .navRebalanceoFmt: "Rebalancing · %@",
        .rebalanceEmptyTitle: "No Open Positions",
        .rebalanceEmptySubtitle: "Import a Trade Republic CSV file to configure your target allocation.",
        .rebalanceNextContribution: "Next Contribution (€)",
        .rebalanceTargetSumFmt: "Target sum: %@",
        .rebalanceMatchCurrent: "Match Current",
        .rebalanceHintEmpty: "Set your target weights (or click “Match Current”) to calculate the buy allocation.",
        .rebalanceHintAdjustFmt: "Current target sum is %@; adjust it to 100% for an exact allocation.",
        .rebalanceTableTitle: "Buy-Only Allocation (No Selling)",
        .rebalanceCurrentAfterFmt: "Current portfolio: %@ · After contribution: %@",
        .rebalanceColAsset: "ASSET",
        .rebalanceColCurrentPct: "CURRENT %",
        .rebalanceColTargetPct: "TARGET %",
        .rebalanceColDeviation: "DEVIATION",
        .rebalanceColRecommended: "RECOMMENDED BUY",

        .navSimuladorFmt: "Simulator · %@",
        .simulatorTitle: "Portfolio Projection Simulator (1 to 60 Years)",
        .simulatorConservative: "Conservative 5%",
        .simulatorModerate: "Moderate 7%",
        .simulatorHistoricalFmt: "Historical (%@)",
        .simulatorReset: "Reset",
        .simulatorInitialCapital: "Initial Capital (€)",
        .simulatorInitialCapitalSub: "Preloaded from this profile’s current market value",
        .simulatorMonthlyContrib: "Monthly Contribution (€)",
        .simulatorPerMonthSuffix: "/mo",
        .simulatorPerYearSuffix: "/yr",
        .simulatorExpectedReturn: "Expected Annual Return (%)",
        .simulatorExpectedReturnSub: "Monthly compounding",
        .simulatorHorizonTitle: "Time Horizon (1–60 Years)",
        .simulatorYearSingular: "year",
        .simulatorYearPlural: "years",
        .simulatorUntilFmt: "until %d",
        .simulatorHorizonSub: "Adjust horizon up to 60 years",
        .simulatorFinalValue: "Estimated Final Value",
        .simulatorAfterYearsFmt: "after %d %@ (%d)",
        .simulatorTotalContributed: "Total Contributed",
        .simulatorInitialPlusFmt: "Initial + %@",
        .simulatorCompoundGain: "Compound Interest Gain",
        .simulatorOverContributedFmt: "%@ over contributed",
        .simulatorTooltipTodayFmt: "%d (Today)",
        .simulatorTooltipYearFmt: "%d · Year %d",
        .simulatorTooltipProjectedFmt: "Projected: %@",
        .simulatorTooltipContributedFmt: "Contributed: %@",
        .simulatorTooltipCompoundFmt: "Compound gain: %@",
        .simulatorDisclaimer: "Theoretical simulation assuming a constant annual return compounded monthly. Does not account for taxes or inflation.",
        .simulatorNoBuysSource: "No purchases recorded",
        .simulatorLast12MSource: "Monthly average from real purchases (last 12 months)",
        .simulatorYearSourceFmt: "Monthly average from real purchases in %d",
        .simulatorNoHistoryNote: "Not enough history (≥ 6 months); defaulting to 7%.",
        .simulatorPreloadedXIRRNoteFmt: "Preloaded with your real XIRR (%@ / yr).",
        .simulatorOutOfRangeXIRRNoteFmt: "Current XIRR (%@) is outside typical range; defaulting to 7%.",
        .simulatorShortXIRRNoteFmt: "Current XIRR %@ (< 6 months of history); defaulting to 7%.",

        .navDividendosFmt: "Dividends & Interest · %@",
        .dividendsTitle: "Monthly Dividends & Interest",
        .dividendsSubtitle: "Monthly comparison (Jan–Dec) grouped by year",
        .dividendsFilterAll: "All",
        .dividendsFilterDividends: "Dividends",
        .dividendsFilterInterest: "Interest",
        .dividendsEmptyTitle: "No Dividends or Interest Recorded",
        .dividendsEmptySubtitle: "Once your profile includes DIVIDEND or INTEREST_PAYMENT rows, your monthly year-over-year chart will appear here.",
        .dividendsMonthsFmt: "%d months",
        .dividendsMonthlyAvgFmt: "Monthly avg: %@/mo",

        .menuBarTopAssets: "TOP HOLDINGS",
        .menuBarOpenApp: "Open TR Portfolio",
        .menuBarRefreshHelp: "Refresh EUR prices",
        .menuBarEmptyPrompt: "Open the app to create your first profile and import your Trade Republic CSV files.",
        .menuBarTotalLabel: "· Total",
        .menuBarUpdatedFmt: "Updated: %@",

        .settingsTabGeneral: "General",
        .settingsTabAlerts: "Alerts",
        .settingsTabSync: "Sync",
        .settingsLanguageSection: "Language / Idioma",
        .settingsLanguagePicker: "App Language",
        .settingsLanguageHint: "Changes apply immediately across the entire app, charts and menu bar.",
        .settingsInterfaceSection: "Interface & Menu Bar",
        .settingsShowMenuBarTitle: "Show widget in menu bar",
        .settingsShowMenuBarSub: "Check total value, 1D change and top 3 holdings right from the macOS menu bar.",
        .settingsPrivacyTitle: "Privacy Mode Active (⌘P)",
        .settingsPrivacySub: "Masks all EUR amounts (•••• €) while keeping percentages and chart shapes visible.",
        .settingsUpdatesSection: "Updates",
        .settingsUpdatesSubtitle: "Manually check if a newer macOS release is available on GitHub.",
        .settingsCheckUpdatesButton: "Check for Updates",
        .settingsCheckingUpdates: "Checking…",
        .settingsUpToDateFmt: "You have the latest version (v%@ · latest release %@).",
        .settingsNewVersionFmt: "New version available: %@",
        .settingsOpenGitHub: "Open on GitHub",
        .settingsRebalanceAlertSection: "Rebalancing Alert (Target Allocation)",
        .settingsRebalanceAlertToggle: "Notify when an asset drifts from its target %",
        .settingsRebalanceAlertSub: "Evaluated locally when refreshing prices (at most one notification every 24h per asset).",
        .settingsRebalanceThreshold: "Drift threshold:",
        .settingsPriceAlertsSection: "EUR Price Alerts",
        .settingsPriceAlertsNeedCSV: "Import a CSV first to configure price alerts for your holdings.",
        .settingsSelectAsset: "Select asset…",
        .settingsSelectAssetError: "Please choose an asset.",
        .settingsNoPriceAlertsHint: "You have no active price alerts. You can also add them from any asset’s detail sheet.",
        .settingsNotificationsFootnote: "Notifications are 100% local (UserNotifications) and only request macOS permission when you enable an alert.",
        .settingsStorageSection: "Storage & Sync",
        .settingsBadgeCustomFolder: "Custom Folder",
        .settingsBadgeLocalDefault: "Local Default",
        .settingsStorageDescription: "By default, your data is stored locally in Application Support. To sync your portfolio across Macs, choose a folder inside iCloud Drive (or any synced folder).",
        .settingsActiveLocation: "ACTIVE LOCATION",
        .settingsChooseFolder: "Choose Folder (iCloud Drive…)",
        .settingsBackToLocal: "Switch Back to Local Storage",
        .settingsFolderOpenErrorFmt: "Could not open folder: %@",

        .csvPreviewTitle: "Review Before Importing CSV",
        .csvPreviewSubtitleFmt: "Target profile: %@ · %@",
        .csvPreviewNewSingular: "new transaction",
        .csvPreviewNewPlural: "new transactions",
        .csvPreviewDupSingular: "duplicate skipped",
        .csvPreviewDupPlural: "duplicates skipped",
        .csvPreviewIssueSingular: "error / incomplete",
        .csvPreviewIssuePlural: "errors or incomplete",
        .csvPreviewNonInvFmt: "%d non-investment rows (card payments, cash top-ups or canceled orders) were filtered out automatically.",
        .csvPreviewUnresolvedFmt: "%d new assets will be resolved automatically in EUR upon confirmation.",
        .csvPreviewShowIssuesSingular: "Show 1 row with issues",
        .csvPreviewShowIssuesPlural: "Show %d rows with issues",
        .csvPreviewLineFmt: "%@ · Line %d",
        .csvPreviewNothingNew: "No new transactions to add; all valid operations already exist in this profile.",
        .csvPreviewConfirmFmt: "Import %d New",
        .csvPreviewConfirmSingular: "Import 1 New",

        .updateCheckingTitle: "Checking for updates…",
        .updateCheckingSubFmt: "Querying GitHub Releases for TR Portfolio v%@",
        .updateAvailableTitleFmt: "New Version Available: %@",
        .updateAvailableSubFmt: "Installed version: v%@ · Published on GitHub Releases",
        .updateOpenInGitHub: "Open Release on GitHub",
        .updateUpToDateTitle: "TR Portfolio is Up to Date",
        .updateUpToDateSubFmt: "You are running v%@ (latest release: %@).",
        .updateFailedTitle: "Update Check Failed",

        .statusImportSavingFmt: "Saving %d new transactions…",
        .statusImportDoneFmt: "Import complete: +%d new (%d duplicates skipped)",
        .statusResolvingFmt: "Resolving %d/%d assets (%@)…",
        .statusNoAssetsToRefresh: "No assets available yet to refresh prices.",
        .statusVerifyingTickerFmt: "Checking ticker %d/%d (%@)…",
        .statusRefreshingPricesFmt: "Refreshing prices %d/%d (%@)…",
        .statusPricesUpdatedFmt: "Prices updated (%d/%d assets%@)",
        .statusFXSuffixFmt: " · %d with FX conversion to EUR",
        .statusCostSavedFmt: "Manual cost saved for %@ (%@)",
        .statusCostDeletedFmt: "Manual adjustment removed for %@",
        .statusObjectivesMatched: "Targets matched to current portfolio weights.",
        .statusObjectivesCleared: "Rebalancing targets cleared.",
        .statusBackupRestoredFmt: "Backup restored: %d profiles, %d transactions and %d tickers.",
        .statusBackupExportedFmt: "Backup exported to %@",
        .statusStorageSyncedExistingFmt: "Synced with existing folder: %@ (%d profiles)",
        .statusStorageSyncedNewFmt: "Data saved and synced to %@",
        .statusStorageRestoredLocal: "Storage restored to local folder (Application Support).",
        .statusAlertCreatedFmt: "Alert created for %@: %@ %@",
        .notifPriceAlertTitleFmt: "Price Alert · %@",
        .notifPriceAlertBodyFmt: "Current price: %@ (%@).",
        .notifRebalanceTitleFmt: "Rebalancing Drift · %@",
        .notifRebalanceSubFmt: "Drift %@ (threshold ±%@)",
        .notifRebalanceBodyFmt: "Current: %@ vs target %@ (%@).",
        .notifOverweight: "overweight",
        .notifUnderweight: "underweight",

        .seriesInsufficientHistory: "Not enough historical data for this range.",
        .seriesNoOpenPositions1D: "No open positions to display the 1D range.",
        .seriesOpeningLabel: "Open",
        .seriesCurrentLabel: "Current",
        .seriesPrevCloseTooltipFmt: "%@ · Previous close",
        .seriesLastCloseTooltipFmt: "%@ · Last close",
        .seriesNoIntradayNoteFmt: "No intraday candles · Compared to last close (%@)",
        .seriesIntradayClosedNoteFmt: "Intraday %@ (%@–%@) · %d at last close",
        .seriesIntradayNoteFmt: "Intraday %@ (%@–%@)",
        .assetSeriesNoHistory: "No price history available for this asset.",
        .assetSeriesNoIntradayFmt: "No intraday candles · Last close (%@)",

        .tickerGold: "Gold",
        .tickerOil: "Oil",
        .tickerRefreshing: "Loading market…",
        .settingsShowMarketTickerTitle: "Show top market ticker strip",
        .settingsShowMarketTickerSub: "Displays EUR/USD, BTC, Gold, S&P 500 and Oil at the top of Overview.",
        .settingsGoalSection: "Portfolio Goal",
        .settingsGoalNameLabel: "Goal name",
        .settingsGoalNamePlaceholder: "e.g. 2027 Goal",
        .settingsGoalAmountLabel: "Target amount (€)",
        .settingsGoalHint: "Shown as a progress card in Overview. Leave at 0 to disable the target.",
        .dashboardGoalDefaultTitle: "My Goal",
        .dashboardGoalCompletedFmt: "%@ completed",
        .dashboardGoalRemainingFmt: "%@ remaining",
        .dashboardGoalReached: "Goal reached!",
        .dashboardGoalUnsetHint: "Set a portfolio wealth target to track your progress visually.",
        .dashboardGoalConfigure: "Set goal",
        .dashboardGoalEditHelp: "Edit portfolio goal",
        .dashboardGoalSheetTitle: "Edit Portfolio Goal",
        .dashboardGoalClear: "Clear goal",
        .dashboardKPICost: "Cost Basis",
        .dashboardKPIGainLoss: "Gain / Loss",
        .dashboardKPIXIRR: "XIRR",
        .dashboardKPITWR: "TWR",
        .dashboardKPIDrawdown: "Max Drawdown",
        .dashboardKPIDividendsYTD: "Dividends YTD",
        .dashboardKPIDividendsAllFmt: "All-time total: %@",
        .dashboardAllocationTitle: "Allocation",
        .dashboardAllocationTabType: "Type",
        .dashboardAllocationTabCurrency: "Currency",
        .dashboardAllocationShowMore: "Show more",
        .dashboardAllocationEmpty: "No valued assets",
        .dashboardPositionsTitle: "Positions",
        .dashboardPositionsSearchPlaceholder: "Search by ticker or name…",
        .dashboardPositionsViewAll: "View all",
        .dashboardPositionsNoMatches: "No assets match your search.",
        .dashboardSortWeight: "Weight",
        .dashboardSortDaily: "Daily move",
        .dashboardSortReturn: "Return",
        .dashboardColDaily: "1D",
        .dashboardLastSyncFmt: "Last synced: %@",

        .simulatorParametersTitle: "Projection Parameters",
        .simulatorInflationToggle: "Adjust for inflation (2.5%)",
        .simulatorInflationSub: "Shows purchasing power in today's euros",
        .simulatorRealFinalValue: "Estimated Real Value (Today)",
        .simulatorNominalCompareFmt: "Nominal: %@",
        .simulatorLegendContributed: "Total Contributed",
        .simulatorLegendInterest: "Compound Interest",
        .simulatorLegendNominal: "Nominal",
        .simulatorTooltipColContributed: "Contributed",
        .simulatorTooltipColInterest: "Interest",
        .simulatorTooltipColTotal: "Total",
        .simulatorTooltipColNominal: "Nominal",
        .simulatorInflationActiveDisclaimer: "Simulation adjusted for a constant 2.5% annual inflation rate (purchasing power in today's euros). Does not include taxes.",

        .menuLoadDemo: "Load Sample Portfolio (Demo)",
        .menuExitDemo: "Exit Demo Mode",
        .menuCommandPalette: "Command Palette…",
        .demoBannerTitleFmt: "Demo Mode Active · %d transactions (2024–2026)",
        .demoBannerSubtitle: "Your real portfolio is safe and untouched while exploring the demo.",
        .demoExitButton: "Exit Demo Mode",
        .demoLoadButton: "Try Demo Portfolio",
        .demoConfirmTitle: "Enter Demo Mode?",
        .demoConfirmMessage: "An isolated sample portfolio (60+ transactions from 2024 to 2026) will open. Your real portfolio will never be overwritten and you can return at any time.",
        .demoConfirmProceed: "Open Demo Mode",
        .demoStatusLoadedFmt: "Demo Mode enabled (%d sample transactions · 2024–2026).",
        .demoStatusExited: "Exited Demo Mode and returned to your real portfolio.",
        .detailNotesTitle: "Notes / Investment Thesis",
        .detailNotesSubtitle: "Auto-saved locally for this profile",
        .detailNotesPlaceholder: "Write your investment thesis, mental price target, risks or reminders…",
        .detailNotesSaved: "Saved",
        .detailNotesClear: "Clear note",
        .positionsHasNoteTooltipFmt: "Note: %@",
        .cmdPalettePlaceholder: "Search command or asset (name, ticker or ISIN)…",
        .cmdPaletteEmptyTitle: "No results match your query.",
        .cmdPaletteSectionAssets: "PORTFOLIO ASSETS",
        .cmdPaletteSectionNavigation: "NAVIGATION",
        .cmdPaletteSectionActions: "QUICK ACTIONS",
        .cmdPaletteActionRefresh: "Refresh Prices",
        .cmdPaletteActionImportCSV: "Import Trade Republic CSV",
        .cmdPaletteActionTogglePrivacy: "Toggle Privacy Mode",
        .cmdPaletteActionSwitchLanguage: "Switch language to Español",
        .cmdPaletteActionLoadDemo: "Load Sample Portfolio (Demo)",
        .cmdPaletteActionExitDemo: "Exit Demo Mode",
        .cmdPaletteNavSettings: "Settings",
        .cmdPaletteFooterHint: "↑↓ Navigate · ↵ Run · Esc Close",

        .updateNowButton: "Update Now",
        .updateViewNotesGitHub: "View Release Notes on GitHub",
        .updaterDownloadingFmt: "Downloading update… %@",
        .updaterExtracting: "Extracting application bundle…",
        .updaterInstalling: "Installing new version and relaunching…",
        .updaterManualRequiredTitle: "Manual Installation in Finder",
        .updaterManualRequiredSub: "The running app is not in a writable folder. The downloaded .zip archive has been revealed in Finder so you can drag TR Portfolio.app into Applications.",
        .updaterRevealInFinder: "Reveal .zip in Finder",
        .updaterExtractFailed: "Failed to extract the downloaded update package (.zip).",
        .updaterAppNotFound: "TR Portfolio.app was not found inside the downloaded archive.",
        .updaterDownloadFailedFmt: "Failed to download update: %@",
        .updaterUntrustedURL: "Download URL is not a trusted sfrutosr/tr-portfolio GitHub Releases URL.",
        .errGitHubInvalidURL: "Invalid GitHub Releases URL.",
        .errGitHubInvalidResponse: "Invalid response from GitHub.",
        .errGitHubHTTPFmt: "GitHub returned HTTP %d.",
        .errGitHubCheckFailedFmt: "Failed to check for updates: %@",
        .errYahooEmptySymbol: "Symbol or ISIN is empty.",
        .errYahooTickerNotFoundFmt: "No Yahoo Finance ticker found for %@.",
        .errYahooNoValidPricesFmt: "Yahoo Finance returned no valid closing prices for %@.",
        .errYahooFXUnavailableFmt: "Could not fetch %@→EUR exchange rate from Yahoo Finance.",
        .errYahooHTTPFmt: "HTTP %d error while querying Yahoo Finance.",
        .errDiskSaveFailedFmt: "Could not save to disk: %@",
        .errCSVReadFailedFmt: "Could not read UTF-8 file: %@",

        .toolbarDeleteProfileFmt: "Delete Profile “%@”…",
        .profileDeleteConfirmTitleFmt: "Delete profile “%@”?",
        .profileDeleteConfirmMessageFmt: "This will permanently delete this profile along with its %d transactions, notes, cost adjustments, rebalancing targets, and orphaned cache. This action cannot be undone.",
        .profileDeleteButton: "Delete Profile",
        .profileCannotDeleteLastHint: "You cannot delete the only remaining profile.",
        .profileStatusDeletedFmt: "Profile “%@” deleted (%d transactions removed).",
        .settingsProfilesSection: "Profiles",
        .settingsProfilesActiveBadge: "Active",
        .settingsProfilesSwitchButton: "Switch",
        .settingsProfilesTxCountFmt: "%d transactions",
        .settingsProfilesDemoNotice: "Exit Demo Mode to manage or delete your real profiles.",
        .demoExitConfirmTitle: "Exit Demo Mode",
        .demoExitConfirmMessage: "You will return to your real portfolio. Do you want to automatically remove the Demo profile to keep the profile selector clean?",
        .demoExitAndDeleteButton: "Return & Delete Demo",
        .demoExitKeepButton: "Keep in Selector",
        .demoStatusExitedDeleted: "Exited Demo Mode and removed the Demo profile.",
        .demoStatusExitedKept: "Exited Demo Mode (Demo Portfolio kept in the profile selector).",
        .sidebarSearchButton: "Search…",
        .sidebarLocalBadge: "100% local"
    ]
}
