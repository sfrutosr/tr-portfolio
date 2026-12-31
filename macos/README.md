# TR Portfolio — App nativa para macOS (v1.2.0)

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

## Empaquetar como `.app` nativa (v1.2.0 Release)

El script `build_app.sh` compila en modo `release`, ensambla el paquete `build/TR Portfolio.app` (con icono nativo `AppIcon.icns` y firma ad-hoc local) y genera un `.zip` listo para GitHub Releases:

```bash
cd macos
./build_app.sh
```

Al terminar tendrás:
- `macos/build/TR Portfolio.app` → arrástralo directamente a `/Applications` o ejecútalo con `open "build/TR Portfolio.app"`.
- `macos/build/TR-Portfolio-v1.2.0-macOS.zip` → listo para subir a GitHub Releases.

---

## Novedades v1.2.0 y funcionalidades

- **Exportación fiscal en PDF y CSV:** genera un informe PDF A4 nativo maquetado o un CSV con las ventas cerradas FIFO y el resumen anual de dividendos e intereses desde **Fiscalidad → Exportar informe**.
- **Treemap / Mapa de calor (`Tabla | Mapa`):** visualiza tus posiciones como un treemap squarified nativo proporcional al valor actual en EUR y coloreado por rentabilidad `%` (con tooltip, Modo Privacidad y apertura de detalle al hacer clic).
- **Rentabilidad ponderada por tiempo (`TWR`):** badge junto a `TIR (XIRR)` en **Resumen** con tooltip comparativo para medir el rendimiento puro de tus activos independientemente del calendario de aportaciones.
- **Widget en la barra de menú (`MenuBarExtra`):** panel compacto y translúcido con Patrimonio total, variación diaria (`1D`), top 3 activos y acciones rápidas (activable/desactivable desde Ajustes).
- **Sincronización opcional con iCloud Drive (`Ajustes ⌘,`):** elige una carpeta personalizada (por ejemplo en iCloud Drive) mediante *security-scoped bookmark* o vuelve a almacenamiento local en cualquier momento.
- **Todo lo de v1.0 y v1.1:** detalle por activo, comparativa contra benchmark (`S&P 500` / `MSCI World`), Modo Privacidad (`⌘P`), atajos nativos (`⌘1`–`⌘6`, `⌘I`, `⌘R`, `⌘F`, `⌘,`), auto-refresh al abrir, icono `AppIcon.icns`, resolución automática de ISINs, conversión FX a EUR, ordenación clicable, Rebalanceo objetivo, Simulador a 60 años, Dividendos y backups `.json`.
