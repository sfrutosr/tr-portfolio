# Portfolio TR — Análisis local y privado de carteras de Trade Republic

Proyecto Open Source **100 % local y privado** (sin backend ni servidores externos) para gestionar, visualizar y analizar carteras de inversión familiares a partir de los archivos CSV exportados de **Trade Republic**.

Incluye dos ediciones dentro del mismo repositorio:
1. **App nativa para macOS v1.2.0 (`macos/`):** escrita en **Swift, SwiftUI y Swift Charts** (macOS 14+), sin dependencias de Python ni servidores.
2. **Dashboard web local (`index.html`):** HTML, CSS y JavaScript puro con Chart.js que funciona directamente abriendo el archivo vía `file://`.

Todos tus datos permanecen únicamente en tu propio equipo. Ninguna operación, saldo o archivo CSV se envía nunca a ningún servidor.

---

## App nativa para macOS — v1.2.0 (`macos/`)

Disponible en su **versión 1.2.0** con integración estética nativa de macOS (transparencias/vibrancy, barra de herramientas unificada, icono nativo `AppIcon.icns` y widget `MenuBarExtra`) lista para compilar y empaquetar como `.app` sin necesidad de instalar Xcode completo (basta con los Command Line Tools de Apple: `xcode-select --install`).

### Funcionalidades de la app macOS v1.2.0
- **100 % nativa y sin Python:** SwiftUI + Swift Charts + almacenamiento local atómico en JSON (`~/Library/Application Support/TRPortfolio/portfolio-store.json`) con **sincronización opcional mediante carpeta personalizada / iCloud Drive** desde **Ajustes (`⌘,`)** usando *security-scoped bookmarks*.
- **Widget en la barra de menú (`MenuBarExtra`):** panel compacto y translúcido en la barra superior de macOS con Patrimonio total (respetando Modo Privacidad), variación del día (`1D`), los 3 principales activos con su variación diaria y botones rápidos para abrir la app o actualizar precios (activable/desactivable desde Ajustes).
- **Múltiples perfiles aislados:** crea perfiles independientes y arrastra tus CSV de Trade Republic (con deduplicación automática por `transaction_id` y soporte para transferencias cripto con `amount` vacío).
- **Resolución automática de ISINs, conversión FX a EUR y auto-refresh:** detecta automáticamente el mejor ticker de Yahoo Finance (priorizando `.DE` Xetra, `.F` Fráncfort y bolsas `EUR`, además de `<SIMBOLO>-EUR` para cripto), convierte automáticamente cualquier divisa extranjera (`USD`, `HKD`, `GBP`/`GBp`) a **EUR**, y actualiza discretamente en segundo plano al abrir si los precios tienen más de 4 horas o son de un día anterior.
- **Resumen estilo Trade Republic (`Swift Charts`) + Benchmark + XIRR y TWR:**
  - Patrimonio total, variación real del rango (**`1D` | `1S` | `1M` | `YTD` | `1A` | `Todo`**) descontando aportaciones DCA, **TIR anualizada real (`XIRR`)** y **rentabilidad ponderada por tiempo (`TWR`)** con tooltip comparativo.
  - Selector entre **Rendimiento (€)** (beneficio neto con línea horizontal en `0 €`) y **Valor total (€)** (con segunda línea discontinua de capital invertido acumulado), con tooltip interactivo al pasar el ratón.
  - **Comparativa contra benchmark:** superpone en el gráfico principal **S&P 500** (`SXR8.DE`) o **MSCI World** (`EUNL.DE`) normalizado al inicio del rango seleccionado.
  - Opción rápida para incluir o excluir `BENEFITS_SAVEBACK` / `STOCKPERK` como capital invertido.
- **Posiciones ordenables, Treemap interactivo y vista de detalle por activo:** alterna con un clic entre **Tabla** (6 columnas ordenables, búsqueda enfocable con `⌘F`, ajuste manual de coste con icono de lápiz) y **Mapa** (**Treemap / mapa de calor nativo** proporcional al valor actual en EUR y coloreado por rentabilidad `%`, respetando Modo Privacidad). Hacer clic en cualquier fila o bloque abre la hoja modal de **detalle por activo** con gráfico individual (`1D`–`Todo`), línea horizontal punteada del precio medio de compra e historial completo de movimientos.
- **Modo Privacidad (`⌘P`) y atajos nativos:** botón de ojo en la barra superior para enmascarar todos los importes en `•••• €` manteniendo visibles `%` y formas de las gráficas; navegación instantánea con `⌘1`–`⌘6`, `⌘I` (Importar CSV), `⌘R` (Actualizar precios), `⌘F` (Buscar), `⌘,` (Ajustes) y `⇧⌘E` (Exportar backup).
- **Fiscalidad (IRPF · FIFO) con exportación en PDF y CSV:** ventas cerradas con método FIFO (incluyendo splits y comisiones), resumen anual de dividendos e intereses por ejercicio, y botón **Exportar informe** para generar un **PDF A4 nativo** maquetado o un **CSV** listo para la campaña de la Renta.
- **Rebalanceo objetivo (*Target Allocation*):** edición de `% objetivo` por activo y cálculo automático de la próxima aportación recomendada sin vender.
- **Simulador a 60 años:** proyección de interés compuesto (1 a 60 años) precargada con tu patrimonio real, compras mensuales y `XIRR`.
- **Dividendos e intereses:** gráfico de barras comparativo por mes (`Ene`–`Dic`) y año, con totales anuales y media mensual.
- **Copias de seguridad locales:** **Archivo → Exportar backup (.json)** (`⇧⌘E`) y **Restaurar backup (.json)**.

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

El script `macos/build_app.sh` genera `macos/build/TR Portfolio.app` (con firma ad-hoc local, icono nativo `AppIcon.icns`, lista para arrastrar a `/Applications`) y `macos/build/TR-Portfolio-v1.2.0-macOS.zip`. Más detalles en [macos/README.md](macos/README.md).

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
