# Changelog

Todos los cambios relevantes de **TR Portfolio** (app nativa para macOS y referencia web local) se documentan en este archivo siguiendo el formato de [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/) y [Versionado Semántico](https://semver.org/lang/es/).

---

## [1.6.5] — 2027-01-01

### Diseño e interfaz (macOS)
- **Menú lateral (Sidebar) modernizado (`SidebarView.swift`):**
  - **Cabecera de marca:** mini icono nativo de la app (`AppIcon.icns`), título **`TR Portfolio`** en negrita y versión discreta (`v1.6.5`).
  - **Selección y filas personalizadas:** sustituye la selección azul sólida de serie por una cápsula suave en verde esmeralda (`#10B981` al 13–15 %), barra vertical de acento (`3 pt`), texto semibold e iconos SF Symbols en variante rellena (`.fill`) en el ítem activo; iconos monocromos `.secondary` y *hover* sutil en los inactivos.
  - **Encabezados de sección limpios:** `CARTERA` y `PLANIFICACIÓN E IRPF` en mayúsculas pequeñas (`10.5 pt`, semibold, baja opacidad) con espaciado generoso.
  - **Pie de accesos rápidos:** **`Buscar…`** (`⌘K`) para abrir la paleta de comandos, **`Ajustes`** (`⌘,`) y línea inferior discreta con punto verde y **`100 % local`** / **`100% local`** en `L10n` (`ES`/`EN`), manteniendo intacta la translucidez `.sidebar` y la toolbar unificada tanto en modo claro como en modo oscuro.

---

## [1.6.4] — 2027-01-01

### Rendimiento y fluidez (macOS)
- **Optimización de GPU en `ScrollView` (`TRTheme.swift`):** eliminados los 10 desenfoques gaussianos anidados (`.ultraThinMaterial`/`.thinMaterial`) y las sombras *offscreen* sobre el contenido de las tarjetas dentro del scroll, aprovechando la *vibrancy* `behindWindow` real de la ventana con superficies translúcidas ligeras y sombras analíticas únicamente en el `RoundedRectangle` de fondo (sin sombra en los 6 mini-KPIs).
- **Memoización `O(1)` de cálculos financieros (`PortfolioCoordinator.swift`):** cacheados `calcularResumen` (`XIRR`, `TWR`, `Drawdown`), `calcularSerieTemporal`, `calcularExposicion`, `calcularOverlayBenchmark` y `variacionDiariaPct` indexados por revisión de datos (`dataRevision`), eliminando recálculos innecesarios durante el scroll y el *hover*.
- **Aislamiento de subvistas y rasterización Metal (`.drawingGroup()`) en `OverviewView.swift`:**
  - Separada la curva base estática del gráfico principal (`.drawingGroup()`) de la capa ligera de *hover*/tooltip para evitar re-teselar ~700 puntos en cada fotograma.
  - Donut `SectorMark` aislado en `OverviewAllocationCard` y rasterizado con `.drawingGroup()`.
  - Mini-tabla de posiciones aislada en `OverviewMiniPositionsCard` (`LazyVStack`) con estado `isHovered` local por fila (`OverviewMiniPositionRow`), y `GeometryReader` movido a `.background` cuantizado para evitar recálculos de layout durante el desplazamiento.

---

## [1.6.3] — 2027-01-01

### Seguridad, privacidad y pulido
- **Endurecimiento del auto-actualizador (`UpdaterService` + `GitHubUpdateChecker`):**
  - Validación estricta de esquema `https`, host `github.com` y prefijo `/sfrutosr/tr-portfolio/releases/` en `html_url` y `browser_download_url`.
  - Sanitización del nombre de archivo de cada asset frente a *path traversal* (`../`, `/`, `\`, `\0`).
  - Verificación de `CFBundleIdentifier` (`es.sergiofrutos.tr-portfolio`) en el `.app` extraído antes de sustituir la instalación actual.
  - Limpieza garantizada de la carpeta temporal de descarga en fallos tempranos y en el modo de instalación manual cuando el `.zip` se copia a `~/Downloads`.
- **Modo Privacidad (`⌘P`) reforzado:** oculta también el número de participaciones (`shares` → `••••`) en **Posiciones**, **Detalle de activo** y **Fiscalidad** (impidiendo deducir el valor con `títulos × precio unitario`), y enmascara el campo de importe del objetivo patrimonial en **Ajustes (`⌘,`)**.
- **Localización completa de errores internos (`ES`/`EN`):** traducidos a `L10n` los mensajes de error de `GitHubUpdateChecker`, `YahooFinanceError` y persistencia/lectura de CSV en `PortfolioCoordinator`.
- **Higiene del repositorio y tests:** nuevos tests de seguridad y privacidad (**45/45** en 10 suites), ampliación de `.gitignore` con `portfolio-store.json` y `*.pdf`, actualización de `macos/README.md` y enlaces completos en `CHANGELOG.md`.

---

## [1.6.2] — 2027-01-01

### Añadido y mejorado
- **Gestión y eliminación segura de perfiles (`ProfileManager` + UI nativa):**
  - Nueva tarjeta **Perfiles** en **Ajustes → General (`⌘,`)** con listado de perfiles, contador de operaciones, cambio rápido (**Usar**), creación y botón de **Eliminar perfil** con diálogo de confirmación explícito.
  - Opción **Eliminar perfil «…»** añadida también al selector de perfiles de la toolbar superior.
  - **Protección del último perfil:** se impide borrar el único perfil existente para no dejar la app sin estado válido.
  - **Limpieza completa al eliminar un perfil:** borra sus transacciones, notas por activo, ajustes manuales de coste, objetivos de rebalanceo y cualquier caché/clasificación/alerta huérfana no usada por otros perfiles (conservando activos compartidos y *benchmarks*).
  - **Salida limpia del modo Demo:** al pulsar **Salir del modo Demo** (desde el banner, menú Archivo, toolbar, Ajustes o `⌘K`), permite volver al perfil real eligiendo entre **eliminar automáticamente el perfil Demo** para mantener limpio el selector o **conservarlo en el selector**.
  - Todas las cadenas añadidas en `L10n` (`ES`/`EN`) y cubiertas con tests unitarios (`Phase9V160Tests`).

---

## [1.6.1] — 2027-01-01

### Añadido y corregido
- **Auto-actualizador nativo en un clic (`UpdaterService`, sin Sparkle ni dependencias externas):**
  - El comprobador de actualizaciones ahora lee tanto el enlace exacto al release (`/releases/tag/<tag>`, sin abrir nunca el README) como el `browser_download_url` del `.zip` oficial adjunto (`TR-Portfolio-v*-macOS.zip`).
  - El diálogo de actualización y **Ajustes (`⌘,`)** muestran **"Actualizar ahora"** y **"Ver novedades en GitHub"**.
  - Al pulsar **"Actualizar ahora"**, descarga el `.zip` mostrando progreso en tiempo real, descomprime con `/usr/bin/ditto -xk`, comprueba permisos de escritura del `.app` actual (revelando el `.zip` en Finder si está en una ruta de solo lectura) y ejecuta un script desacoplado que espera a que finalice el PID actual, sustituye el `.app` de forma atómica, limpia cuarentena (`xattr -cr`) y relanza la aplicación.

---

## [1.6.0] — 2027-01-01

### Añadido
- **Cartera Demo completa y realista (+60 movimientos entre 2024 y 2026):**
  - Accesible desde **Archivo → Cargar cartera de ejemplo (Demo)**, desde el menú `•••`, desde la paleta `⌘K` y desde el estado vacío cuando aún no hay CSV importado.
  - Se carga completamente **aislada en memoria** (sin sobrescribir nunca tu cartera real ni tu `portfolio-store.json`), con confirmación previa si ya tienes datos y un banner superior con botón **"Salir del modo Demo"**.
  - Incluye **64 operaciones realistas** en 3 ejercicios fiscales (`2024`, `2025` y `2026`) sobre 8 activos variados (`VWCE.DE`, `SXR8.DE`, `AAPL`, `MSFT`, `NVDA`, `ASML.AS`, `4GLD.DE` y `BTC-EUR`), combinando DCA mensual, **7 ventas parciales FIFO** (ganancias y pérdidas), dividendos trimestrales, intereses, Saveback, objetivo patrimonial (`25.000 €`), pesos de rebalanceo (100 %), notas de ejemplo e históricos diarios/intradía locales para funcionar incluso sin conexión.
- **Notas / Diario de inversión por activo:** nueva sección **"Notas / Tesis de inversión"** en la ficha de detalle de cada activo con guardado automático local (debounce + al perder el foco) por perfil e `ISIN`, incluida en backups `.json`, e indicador discreto `note.text` junto al activo en `Posiciones` y en la mini-tabla de `Resumen`.
- **Paleta de comandos y búsqueda rápida global (`⌘K`):** modal flotante translúcido estilo Spotlight / Raycast navegable con teclado (`↑`/`↓`, `Enter`, `Esc`) para saltar a la ficha de cualquier activo en cartera, cambiar de vista (`Resumen`–`Fiscalidad`, `Ajustes`) o lanzar acciones rápidas (*Actualizar precios*, *Importar CSV*, *Modo Privacidad*, *Cambiar idioma ES/EN*, *Cargar/Salir de Demo*).
- **Tests:** añadido `Phase9V160Tests` verificando la integridad de la cartera Demo (≥ 55 operaciones, compras/ventas, 3 años, cero `NaN` en `XIRR`, `TWR`, `FIFO`, `Drawdown`, rebalanceo y series) y la persistencia/retrocompatibilidad de las notas por activo.

---

## [1.5.2] — 2027-01-01

### Corregido y mejorado
- **Toolbar unificada restaurada en todas las vistas (`Resumen` y resto de secciones):** corregido el conflicto de *z-order* en `NSThemeFrame` al combinar `.containerBackground(..., for: .window)` con binarios vinculados a `sdk 14.0`, manteniendo la barra superior nativa siempre en primer plano (selector de perfil + título, Modo Privacidad, **Importar CSV**, **Actualizar precios** y menú **`•••`**) junto con transparencias reales (`NSVisualEffectView` `.behindWindow`) y sin botón `↻` duplicado en la tira de mercado.
- **Persistencia del gráfico principal (`@AppStorage`):** la app recuerda automáticamente entre sesiones el último **rango temporal** (`1D`, `1S`, `1M`, `YTD`, `1A`, `Todo`), el **modo del gráfico** (**Rendimiento** vs **Valor total**) y el ***benchmark* seleccionado** (**Ninguno**, **S&P 500**, **MSCI World**).

---

## [1.5.1] — 2027-01-01

### Mejorado
- **Transparencias reales de macOS (Glass / Vibrancy):** configurada translucidez real `behindWindow` en la ventana principal y Ajustes (`NSVisualEffectView` `.sidebar` / `.underWindowBackground` + `.containerBackground(.ultraThinMaterial, for: .window)` en macOS 15+) junto con tarjetas cristalinas de borde *hairline* en degradado (`14 pt`).
- **Rediseño visual completo del Simulador (`SimuladorView`):**
  - Nuevo control reutilizable **`ModernSlider`** (pista fina `4,5 pt`, relleno verde esmeralda `#10B981`, tirador circular y valor editable a la derecha con `monospacedDigit()`), sustituyendo sliders con *tick marks* y `Stepper`s.
  - Selector de escenarios en cápsula animada (**Conservador 5 % | Moderado 7 % | Histórico**).
  - Cabecera KPI con **Valor final estimado**, badge multiplicador (`×2,1`) y **barra horizontal de proporción** (**Capital aportado** vs **Interés compuesto**).
  - Gráfico `Swift Charts` renovado diferenciando áreas de capital aportado (azul-grisáceo) e interés compuesto (esmeralda), *hover* interactivo con línea punteada y tooltip flotante, y nuevo toggle **"Ajustar a inflación (2,5 %)"** para comparar valor nominal frente a poder adquisitivo real.

---

## [1.5.0] — 2026-12-31

### Añadido
- **Nuevo Dashboard todo-en-uno en `Resumen` (estilo Trefolio):**
  - **Tira superior de mercado opcional (`Market Ticker`):** cotizaciones clave (`EUR/USD`, `BTC`, `Oro`, `S&P 500` y `Petróleo`) obtenidas en paralelo y cacheadas por `YahooFinanceService`, mostrando precio y variación porcentual diaria en verde/rojo, con opción para mostrarla u ocultarla en **Ajustes (`⌘,`)** (`showMarketTicker`).
  - **Layout adaptativo en 2 columnas asimétricas (≥ `980 pt`):** columna principal izquierda (~66 %) con el gráfico de evolución (`Valor | Rendimiento`, rangos `1D`–`Todo`, selector de *benchmark* y timestamp discreto de última sincronización) más una **mini-tabla integrada de posiciones** con buscador rápido, ordenación compacta (*Peso*, *Movimiento diario*, *Rentabilidad*), clic directo a la ficha de detalle del activo y enlace *"Ver todas"*.
  - **Tarjeta de Objetivo (*My Goal*):** meta de patrimonio configurable en `€` y nombre personalizado desde **Ajustes (`⌘,`)** o el icono de lápiz de la tarjeta, con barra de progreso en verde esmeralda y soporte para Modo Privacidad (`⌘P`).
  - **Grid compacto de KPIs (`2×3`):** *Coste (Invertido)*, *Ganancia / Pérdida*, *XIRR (TIR)*, *TWR*, *Drawdown máx.* y *Dividendos YTD*.
  - **Tarjeta de Asignación (*Allocation* — Donut nativo):** gráfico de anillo con **`SectorMark`** de `Swift Charts`, Patrimonio total en el centro (enmascarado en Modo Privacidad), pestañas **`Tipo | Divisa`**, leyenda compacta y enlace *"Ver más"* hacia el Treemap de `Posiciones`.
- **Localización y tests:** añadidas todas las nuevas claves en `L10n` (`ES`/`EN`) y tests unitarios (`Phase8V150DashboardTests`) para `PortfolioGoalEngine` (sin divisiones por cero/NaN), `MarketTickerEngine`, ordenación de mini-posiciones y `dividendosYTD`.

---

## [1.4.0] — 2026-12-31

### Añadido
- **Soporte multiidioma completo (Español / Inglés) en Swift puro:**
  - Nuevo gestor centralizado `LocalizationManager` / `L10n` con respaldo en `@AppStorage("appLanguage")` y 3 modos: **Automático (Sistema)**, **Español** y **English**.
  - Selector de idioma en **Ajustes (`⌘,`)** que aplica el cambio **en caliente** sin reiniciar la app en barra lateral, toolbar, todas las vistas (`Resumen`, `Posiciones`, Treemap, `Detalle de activo`, `Fiscalidad` + PDF/CSV, `Rebalanceo`, `Simulador`, `Dividendos`, previsualización CSV, alertas y actualizador) y `MenuBarExtra`.
  - Inyección reactiva de `Locale` (`es_ES` / `en_US`) para adaptar formatos numéricos y fechas, manteniendo el parser de CSV independiente del idioma de la interfaz.
- **Documentación bilingüe en GitHub:** nuevo [`README.en.md`](README.en.md) y selector de idioma en la cabecera de `README.md` y `README.en.md`.
- **Tests de integridad de localización:** test unitario que verifica que todas las claves de `L10nKey` existen en `es` y `en`, no están vacías y coinciden en especificadores de formato.

---

## [1.3.0] — 2026-12-31

### Añadido
- **Exposición por divisa y tipo de activo (`Resumen`):** panel minimalista con barras horizontales translúcidas que desglosa el peso real de la cartera por divisa original de cotización (`EUR`, `USD`, `HKD`…) y por tipo de activo (`ETF`, `Acciones`, `Cripto`, `Materias primas / Oro`), con clasificación editable en la ficha de cada activo y soporte para Modo Privacidad (`⌘P`).
- **Alertas discretas locales (`UserNotifications`):** alertas de **precio objetivo en €** (subida o bajada, configurables en **Ajustes `⌘,`** y en la ficha de detalle de cada activo) y **alerta de desviación de rebalanceo** (`±%` configurable), 100 % locales y protegidas contra repeticiones en bucle.
- **Drawdown máximo histórico y distancia al ATH:** cálculo del Drawdown máximo sobre la curva de riqueza TWR (sin distorsión por aportaciones DCA) y caída actual respecto al máximo histórico (`ATH`), mostrado como badge junto a `TWR` y `TIR (XIRR)`.
- **Resumen y detección de conflictos antes de importar CSV:** hoja modal previa al guardado en disco que muestra transacciones nuevas, duplicadas omitidas e incidencias/filas incompletas desplegables antes de confirmar.
- **Comprobador de actualizaciones desde GitHub Releases:** botón **Buscar actualizaciones** en **Ajustes (`⌘,`)** y en **TR Portfolio → Buscar actualizaciones…**.
- **Capturas reales en `README.md`:** galería en `docs/screenshots/` en modo oscuro y claro con Modo Privacidad activo.

---

## [1.2.2] — 2026-12-31

### Corregido y mejorado
- **Resolución universal de tickers europeos en EUR (`.DE` / `.F`) vía OpenFIGI:** consulta la API pública de OpenFIGI (`GY` Xetra / `GF` Fráncfort) para resolver automáticamente cualquier ISIN (como **Alibaba `US01609W1027` → `AHLA.DE`**, `APC.DE`, `MSF.DE`, `TL0.DE`, `1ANT.DE`, `BY6.F`, `PPFB.DE`) a su cotización nativa en euros.
- **Velas diarias reales en lugar de mensuales:** consulta explícita desde `2020-01-01` hasta hoy con `interval=1d`, evitando la degradación de `range=max` a velas mensuales en Yahoo Finance y mejorando la precisión de gráficos y TWR.

---

## [1.2.1] — 2026-12-31

### Corregido
- **Prioridad europea en EUR para ISINs con plaza extranjera:** corrige casos como **BYD (`CNE100000296` → `BY6.F`)** y **Physical Gold (`IE00B4ND3602` → `PPFB.DE`)** cuando Yahoo Finance solo devolvía `1211.HK` (HKD) o `PHYMF` (OTC USD).
- **Prevención de doble conteo en splits corporativos:** evita sumar dos veces acciones gratuitas de splits/bonus entregadas como `TRANSFER_IN` sin coste (`amount = 0`, `price = 0`) en el CSV cuando ya existe el evento automático de split en Yahoo Finance.
- **Neutralización de traspasos internos compensatorios:** ignora pares idénticos de `TRANSFER_OUT` + `TRANSFER_IN` en el mismo día con `amount = 0` (como migraciones de custodia/IBAN en Trade Republic), preservando fechas FIFO, costes históricos y transferencias externas reales (ej. traspasos cripto).

---

## [1.2.0] — 2026-12-31

### Añadido
- **Exportación del informe fiscal en PDF y CSV (`Fiscalidad`):** generador nativo de informes **PDF A4 multipágina** (cabecera, tarjetas KPI, tabla de ventas cerradas FIFO y resumen anual de ingresos pasivos) y exportación estructurada en **CSV** por ejercicio.
- **Treemap / Mapa de calor en Posiciones (`Tabla | Mapa`):** treemap *squarified* nativo en SwiftUI proporcional al valor actual en EUR y coloreado por rentabilidad `%`, respetando Modo Privacidad, con tooltip al pasar el ratón y clic directo al detalle del activo.
- **Rentabilidad ponderada por tiempo (`TWR`):** cálculo de *Time-Weighted Return* encadenando subperiodos entre flujos externos, mostrado junto a `TIR (XIRR)` en `Resumen`.
- **Widget en la barra de menú (`MenuBarExtra`):** panel compacto y translúcido con Patrimonio total, variación diaria (`1D`), top 3 activos y acciones rápidas (activable/desactivable desde Ajustes).
- **Sincronización opcional con iCloud Drive (`Ajustes ⌘,`):** permite guardar y leer automáticamente el archivo JSON de cartera en una carpeta personalizada mediante *security-scoped bookmark*, manteniendo `Application Support` como opción local por defecto.
- **Icono nativo `AppIcon.icns`:** icono minimalista de macOS integrado en `TR Portfolio.app`.

---

## [1.1.0] — 2026-12-31

### Añadido
- **Vista de detalle por activo:** hoja modal translúcida al hacer clic en cualquier fila de `Posiciones`, con gráfico individual (`1D`–`Todo`), línea horizontal punteada del precio medio de compra e historial completo de movimientos (con splits aplicados).
- **Comparativa contra *benchmark* en `Resumen`:** superposición normalizada de **S&P 500** (`SXR8.DE`) o **MSCI World** (`EUNL.DE`) sobre el gráfico principal.
- **Modo Privacidad (`⌘P` + icono de ojo):** enmascara todos los importes en `•••• €` manteniendo visibles porcentajes (`%`), nombres de activos y formas de las gráficas.
- **Atajos nativos de macOS:** `⌘1`–`⌘6` (secciones), `⌘I` (Importar CSV), `⌘R` (Actualizar precios), `⌘F` (Buscar en Posiciones), `⌘P` (Modo Privacidad) y `⇧⌘E` (Exportar backup).
- **Actualización automática discreta al abrir:** refresco silencioso en segundo plano si los precios cacheados tienen más de 4 horas o pertenecen a un día anterior.

---

## [1.0.0] — 2026-12-31

### Añadido
- **Primera versión estable de la app 100 % nativa para macOS 14+ (`macos/`):** Swift + SwiftUI + Swift Charts, sin Python ni servidores externos, empaquetable como `.app` con `macos/build_app.sh`.
- **Gestión de perfiles independientes e importación CSV de Trade Republic** (arrastrar y soltar o selector, deduplicación por `transaction_id`, soporte para transferencias cripto con `amount` vacío y opción para `BENEFITS_SAVEBACK`/`STOCKPERK`).
- **Cotizaciones automáticas desde Yahoo Finance con conversión FX a EUR y splits automáticos.**
- **Resumen estilo Trade Republic:** patrimonio total, gráfico interactivo `1D | 1S | 1M | YTD | 1A | Todo` en modo **Rendimiento (€)** (sin escalones DCA) y **Valor total (€)**, y **TIR anualizada (`XIRR`)**.
- **Secciones completas:** **Posiciones** (tabla compacta ordenable por columnas + ajuste manual de coste), **Fiscalidad (IRPF · FIFO)**, **Rebalanceo objetivo**, **Simulador a 60 años**, **Dividendos e intereses** y **Exportar / Restaurar backup (`.json`)**.
- **Integración estética nativa de macOS** con materiales translúcidos, barra lateral con vibrancy, soporte completo Claro/Oscuro y separador de miles en español desde `1.000`.

---

[1.6.5]: https://github.com/sfrutosr/tr-portfolio/releases/tag/v1.6.5
[1.6.4]: https://github.com/sfrutosr/tr-portfolio/releases/tag/v1.6.4
[1.6.3]: https://github.com/sfrutosr/tr-portfolio/releases/tag/v1.6.3
[1.6.2]: https://github.com/sfrutosr/tr-portfolio/releases/tag/v1.6.2
[1.6.1]: https://github.com/sfrutosr/tr-portfolio/releases/tag/v1.6.1
[1.6.0]: https://github.com/sfrutosr/tr-portfolio/releases/tag/v1.6.0
[1.5.2]: https://github.com/sfrutosr/tr-portfolio/releases/tag/v1.5.2
[1.5.1]: https://github.com/sfrutosr/tr-portfolio/releases/tag/v1.5.1
[1.5.0]: https://github.com/sfrutosr/tr-portfolio/releases/tag/v1.5.0
[1.4.0]: https://github.com/sfrutosr/tr-portfolio/releases/tag/v1.4.0
[1.3.0]: https://github.com/sfrutosr/tr-portfolio/releases/tag/v1.3.0
[1.2.2]: https://github.com/sfrutosr/tr-portfolio/releases/tag/v1.2.2
[1.2.1]: https://github.com/sfrutosr/tr-portfolio/releases/tag/v1.2.1
[1.2.0]: https://github.com/sfrutosr/tr-portfolio/releases/tag/v1.2.0
[1.1.0]: https://github.com/sfrutosr/tr-portfolio/releases/tag/v1.1.0
[1.0.0]: https://github.com/sfrutosr/tr-portfolio/releases/tag/v1.0.0
