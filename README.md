🇪🇸 Español | [🇬🇧 English](README.en.md)

# TR Portfolio — Análisis local y privado de carteras de Trade Republic

Proyecto Open Source **100 % local y privado** (sin backend ni servidores externos) para gestionar, visualizar y analizar carteras de inversión familiares a partir de los archivos CSV exportados de **Trade Republic**.

Incluye dos ediciones dentro del mismo repositorio:
1. **App nativa para macOS v1.6.5 (`macos/`):** escrita en **Swift, SwiftUI y Swift Charts** (macOS 14+), sin dependencias de Python ni servidores.
2. **Dashboard web local (`index.html`):** HTML, CSS y JavaScript puro con Chart.js que funciona directamente abriendo el archivo vía `file://`.

Todos tus datos permanecen únicamente en tu propio equipo. Ninguna operación, saldo o archivo CSV se envía nunca a ningún servidor.

---

## App nativa para macOS — v1.6.5 (`macos/`)

Disponible en su **versión 1.6.5** con **barra lateral moderna rediseñada** (cabecera de marca, selección en verde esmeralda con barra de acento y pie rápido `⌘K` / `⌘,`), **scroll optimizado en Metal/GPU (60–120 FPS)** y memoización `O(1)` de métricas, **auto-actualizador nativo en un clic** (sin Sparkle, con validación estricta de origen y bundle), **gestión y eliminación segura de perfiles** (con limpieza de caché huérfana y salida limpia de Demo), **cartera Demo interactiva de +60 operaciones (2024–2026)** para probar toda la app al instante sin CSV, **notas / diario de inversión por activo**, **paleta de comandos rápida (`⌘K`)**, **transparencias reales de macOS (glass/vibrancy)**, **Dashboard todo-en-uno de 2 columnas estilo Trefolio**, **Simulador a 60 años con ajuste a inflación (2,5 %)**, soporte **bilingüe completo (Español / Inglés)**, icono nativo `AppIcon.icns`, notificaciones locales y widget `MenuBarExtra`, lista para compilar y empaquetar como `.app` sin necesidad de instalar Xcode completo (basta con los Command Line Tools de Apple: `xcode-select --install`).

### Funcionalidades de la app macOS v1.6.5
- **Cartera Demo completa integrada (`Archivo → Cargar cartera de ejemplo`):** prueba todas las pantallas al instante (incluso sin conexión) con **64 operaciones realistas entre 2024 y 2026** (8 activos en EUR/USD/oro/cripto, DCA mensual, 7 ventas FIFO, dividendos, intereses, Saveback, objetivo patrimonial y rebalanceo al 100 %). Se ejecuta aislada en memoria sin sobrescribir tu cartera real y permite volver con un clic en **"Salir del modo Demo"**.
- **Paleta de comandos y búsqueda rápida global (`⌘K`):** modal flotante estilo Spotlight / Raycast manejable 100 % por teclado (`↑`/`↓`, `Enter`, `Esc`) para abrir la ficha de cualquier activo, navegar entre vistas o ejecutar acciones rápidas (*Actualizar precios*, *Importar CSV*, *Modo Privacidad*, *Cambiar idioma* o *Modo Demo*).
- **Notas / Diario de inversión por activo:** guarda tu tesis de inversión, precio objetivo mental o recordatorios directamente en la ficha de cada activo con guardado automático local (incluido en backups `.json`) e icono indicador discreto en `Posiciones`.
- **Nuevo Dashboard todo-en-uno en `Resumen` (estilo Trefolio):**
  - **Tira superior de mercado opcional (Market Ticker):** muestra `EUR/USD`, `BTC`, `Oro`, `S&P 500` y `Petróleo` con precio y variación diaria `%` en verde/rojo (activable/desactivable desde **Ajustes `⌘,`**).
  - **Layout adaptativo en 2 columnas asimétricas (≥ `980 pt`):** gráfico principal (`Valor | Rendimiento`, rangos `1D`–`Todo`, comparativa contra *benchmark* y timestamp de sincronización) + **mini-tabla integrada de posiciones** con búsqueda rápida, ordenación compacta (*Peso*, *Movimiento diario*, *Rentabilidad*) y acceso directo a la ficha de cada activo.
  - **Columna lateral derecha:** tarjeta de **Objetivo de patrimonio (*My Goal*)** con barra de progreso esmeralda y edición rápida (respetando Modo Privacidad), **grid compacto `2×3` de KPIs** (*Coste*, *Ganancia/Pérdida*, *XIRR*, *TWR*, *Drawdown máx.* y *Dividendos YTD*) y **gráfico Donut nativo (`SectorMark`) de Asignación** con pestañas **`Tipo | Divisa`** y salto rápido al Treemap.
- **Interfaz 100 % bilingüe (Español / Inglés):** selector en **Ajustes (`⌘,`)** entre **Automático (Sistema)**, **Español** y **English** con cambio instantáneo en caliente en toda la app, gráficos, exportación PDF/CSV, notificaciones y barra de menú sin reiniciar.
- **100 % nativa y sin Python:** SwiftUI + Swift Charts + almacenamiento local atómico en JSON (`~/Library/Application Support/TRPortfolio/portfolio-store.json`) con **sincronización opcional mediante carpeta personalizada / iCloud Drive** desde **Ajustes (`⌘,`)** usando *security-scoped bookmarks*.
- **Widget en la barra de menú (`MenuBarExtra`):** panel compacto y translúcido en la barra superior de macOS con Patrimonio total (respetando Modo Privacidad), variación del día (`1D`), los 3 principales activos con su variación diaria y botones rápidos para abrir la app o actualizar precios (activable/desactivable desde Ajustes).
- **Múltiples perfiles aislados y previsualización antes de importar CSV:** crea perfiles independientes y arrastra tus CSV de Trade Republic; antes de guardar nada en disco, una hoja modal te muestra exactamente cuántas **transacciones nuevas**, **duplicadas omitidas** y **errores o filas incompletas** se han detectado para confirmar o cancelar con seguridad.
- **Resolución automática de ISINs en EUR (OpenFIGI + Yahoo Finance) y auto-refresh:** descubre automáticamente los tickers europeos en Xetra (`.DE`) y Fráncfort (`.F`) en **EUR** para cualquier ISIN (acciones, ADRs como `BY6.F` / `AHLA.DE` o ETFs, además de `<SIMBOLO>-EUR` para cripto), aplica conversión automática FX a **EUR** cuando no existe plaza europea, descarga velas diarias reales, evita el doble conteo de splits corporativos y actualiza discretamente en segundo plano al abrir si los precios tienen más de 4 horas o son de un día anterior.
- **Resumen estilo Trade Republic (`Swift Charts`) + Benchmark + XIRR, TWR, Drawdown y Exposición:**
  - Patrimonio total, variación real del rango (**`1D` | `1S` | `1M` | `YTD` | `1A` | `Todo`**) descontando aportaciones DCA, **TIR anualizada real (`XIRR`)**, **rentabilidad ponderada por tiempo (`TWR`)** y **Drawdown máximo histórico + distancia actual al ATH**.
  - **Exposición por divisa y tipo de activo:** barras horizontales limpias con el peso real por divisa de cotización (`EUR`, `USD`, `HKD`…) y tipo de activo (`ETF`, `Acciones`, `Cripto`, `Materias primas / Oro`, editable por activo), respetando el Modo Privacidad.
  - Selector entre **Rendimiento (€)** (beneficio neto con línea horizontal en `0 €`) y **Valor total (€)** (con segunda línea discontinua de capital invertido acumulado), con tooltip interactivo al pasar el ratón.
  - **Comparativa contra benchmark:** superpone en el gráfico principal **S&P 500** (`SXR8.DE`) o **MSCI World** (`EUNL.DE`) normalizado al inicio del rango seleccionado.
  - Opción rápida para incluir o excluir `BENEFITS_SAVEBACK` / `STOCKPERK` como capital invertido.
- **Alertas discretas locales (`UserNotifications`):** configura en **Ajustes (`⌘,`)** o en el detalle de cada activo alertas de **precio objetivo en €** (subida o bajada) y **desviación de rebalanceo** (`±%` configurable), 100 % locales y sin notificaciones repetidas en bucle.
- **Posiciones ordenables, Treemap interactivo y vista de detalle por activo:** alterna con un clic entre **Tabla** (6 columnas ordenables, búsqueda enfocable con `⌘F`, ajuste manual de coste con icono de lápiz) y **Mapa** (**Treemap / mapa de calor nativo** proporcional al valor actual en EUR y coloreado por rentabilidad `%`, respetando Modo Privacidad). Hacer clic en cualquier fila o bloque abre la hoja modal de **detalle por activo** con gráfico individual (`1D`–`Todo`), línea horizontal punteada del precio medio de compra, alertas de precio, clasificación manual e historial completo de movimientos.
- **Modo Privacidad (`⌘P`), atajos nativos y comprobador de actualizaciones:** botón de ojo en la barra superior para enmascarar todos los importes en `•••• €` manteniendo visibles `%` y formas de las gráficas; navegación instantánea con `⌘1`–`⌘6`, `⌘I` (Importar CSV), `⌘R` (Actualizar precios), `⌘F` (Buscar), `⌘,` (Ajustes), `⇧⌘E` (Exportar backup) y **TR Portfolio → Buscar actualizaciones…** conectado a GitHub Releases.
- **Fiscalidad (IRPF · FIFO) con exportación en PDF y CSV:** ventas cerradas con método FIFO (incluyendo splits y comisiones), resumen anual de dividendos e intereses por ejercicio, y botón **Exportar informe** para generar un **PDF A4 nativo** maquetado o un **CSV** listo para la campaña de la Renta.
- **Rebalanceo objetivo (*Target Allocation*):** edición de `% objetivo` por activo y cálculo automático de la próxima aportación recomendada sin vender.
- **Simulador a 60 años rediseñado:** controles modernos `ModernSlider` (sin *tick marks*), selector de escenarios en cápsula animada, multiplicador de patrimonio (`×2,1`), barra de proporción capital aportado vs interés compuesto, gráfico interactivo con *hover* y toggle **"Ajustar a inflación (2,5 %)"** para comparar valor nominal frente a poder adquisitivo real.
- **Dividendos e intereses:** gráfico de barras comparativo por mes (`Ene`–`Dic`) y año, con totales anuales y media mensual.
- **Copias de seguridad locales:** **Archivo → Exportar backup (.json)** (`⇧⌘E`) y **Restaurar backup (.json)**.

---

## Capturas

> Capturas reales de **TR Portfolio v1.3.0** en macOS con el **Modo Privacidad (`⌘P`)** activado para ocultar importes en `€`.

### Resumen (Modo Oscuro · Privacidad activa)
![Resumen en modo oscuro](docs/screenshots/resumen-dark.png)

### Resumen (Modo Claro · Privacidad activa)
![Resumen en modo claro](docs/screenshots/resumen-light.png)

### Posiciones — Treemap / Mapa de calor
![Treemap de posiciones](docs/screenshots/posiciones-treemap.png)

### Detalle por activo, alertas de precio y clasificación
![Detalle de activo](docs/screenshots/detalle-activo.png)

### Compilar, probar y empaquetar `.app`

```bash
cd macos

# Ejecutar tests unitarios
swift test

# Ejecutar en modo desarrollo
swift run TRPortfolioApp

# Compilar en modo release y generar build/TR Portfolio.app + ZIP para Releases
./build_app.sh
```

El script `macos/build_app.sh` genera `macos/build/TR Portfolio.app` (con firma ad-hoc local, icono nativo `AppIcon.icns`, lista para arrastrar a `/Applications`) y `macos/build/TR-Portfolio-v1.6.5-macOS.zip`. Más detalles en [macos/README.md](macos/README.md) y [CHANGELOG.md](CHANGELOG.md).

---

## Dashboard web local (referencia)

También se mantiene intacta la versión web 100 % local en la raíz del repositorio (`index.html`, `css/`, `js/`), con las mismas reglas financieras, Treemap, simulador a 60 años y modo oscuro/claro.

### Puesta en marcha rápida (versión web)

```bash
cp tickers.example.json tickers.json
cp precios.example.js precios.js
```

Para actualizar cotizaciones reales con Python en la versión web:

```bash
python3 -m venv .venv
.venv/bin/pip install yfinance
.venv/bin/python actualizar_precios.py
```

En macOS también puedes hacer doble clic en `Actualizar_Precios.command` y abrir `index.html` directamente en tu navegador (`file://`).

---

## Privacidad y archivos ignorados

Los archivos `.gitignore` (en la raíz y en `macos/`) excluyen por defecto todos los archivos personales y artefactos compilados (`*.csv`, `*backup*.json`, `tickers.json`, `precios.json`, `precios.js`, `.venv/`, `.build/`, `build/`, `DerivedData/`, `*.app`, `*.dmg`, `*.zip`, `.DS_Store`).

---

## Licencia

Este proyecto se distribuye bajo la licencia **GNU General Public License v3.0 (GPL v3)**. Consulta el texto completo en [LICENSE](LICENSE) o en [gnu.org/licenses/gpl-3.0](https://www.gnu.org/licenses/gpl-3.0.html).
