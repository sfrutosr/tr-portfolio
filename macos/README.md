# Portfolio TR — App nativa para macOS (v1.0)

Aplicación **100 % nativa para macOS 14+** escrita en **Swift, SwiftUI y Swift Charts**, sin dependencias externas, sin Python y sin servidores de terceros.

Todos tus perfiles, transacciones, ajustes de coste, objetivos de rebalanceo y caché de cotizaciones se guardan localmente en:

```text
~/Library/Application Support/TRPortfolio/portfolio-store.json
```

---

## Requisitos

- **macOS 14 (Sonoma) o superior**
- **Command Line Tools de Apple** (`xcode-select --install`) — *no es necesario instalar Xcode completo*.

---

## Ejecutar en desarrollo y pasar tests

```bash
cd macos

# Ejecutar tests unitarios
swift test

# Compilar y abrir la app nativa
swift run TRPortfolioApp
```

---

## Empaquetar como `.app` nativa (v1.0 Release)

El script `build_app.sh` compila en modo `release`, ensambla el paquete `build/Portfolio TR.app` (con firma ad-hoc local) y genera un `.zip` listo para GitHub Releases:

```bash
cd macos
./build_app.sh
```

Al terminar tendrás:
- `macos/build/Portfolio TR.app` → arrástralo directamente a `/Applications` o ejecútalo con `open "build/Portfolio TR.app"`.
- `macos/build/Portfolio-TR-v1.0.0-macOS.zip` → listo para subir a GitHub Releases.

---

## Funcionalidades incluidas en v1.0

- **Resumen estilo Trade Republic:** Patrimonio total, variación real por rango (`1D`, `1S`, `1M`, `YTD`, `1A`, `Todo`) descontando aportaciones DCA, `TIR (XIRR)`, gráfico interactivo en `Swift Charts` (modo **Rendimiento (€)** con línea `0 €` y modo **Valor total (€)** con curva discontinua de capital invertido) y toggle de Saveback/Stockperk.
- **Resolución automática y conversión FX a EUR:** detecta ISINs y criptos (`BTC-EUR`, `.DE`, `.F`, `EUR`), descarga históricos diarios, velas 15m (`1D`) y splits, y convierte automáticamente cualquier divisa extranjera (`USD`, `HKD`, `GBP`/`GBp`) a **EUR** con badge `USD→EUR` / `HKD→EUR`.
- **Posiciones:** tabla compacta con precios, fecha de último cierre, splits aplicados y edición manual del coste de adquisición (transferencias con `amount` vacío o capital total).
- **Fiscalidad (IRPF · FIFO):** ventas cerradas con método FIFO (incluyendo splits y comisiones) y resumen anual de dividendos e intereses por ejercicio.
- **Rebalanceo objetivo:** definición de pesos objetivo persistidos por perfil y cálculo de próxima aportación recomendada sin vender.
- **Simulador a 60 años:** proyección de interés compuesto (1 a 60 años) precargada con tus datos reales y `XIRR`.
- **Dividendos e intereses:** gráfico de barras comparativo por mes (`Ene`–`Dic`) y año con totales anuales y media mensual.
- **Copias de seguridad (.json):** **Archivo → Exportar backup (.json)** (`⇧⌘E`) y **Restaurar backup (.json)** (también disponibles en el menú `⋯` de la barra superior).
