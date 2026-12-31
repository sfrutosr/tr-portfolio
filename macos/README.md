# TR Portfolio — App nativa para macOS (v1.1.0)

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

## Empaquetar como `.app` nativa (v1.1.0 Release)

El script `build_app.sh` compila en modo `release`, ensambla el paquete `build/TR Portfolio.app` (con firma ad-hoc local) y genera un `.zip` listo para GitHub Releases:

```bash
cd macos
./build_app.sh
```

Al terminar tendrás:
- `macos/build/TR Portfolio.app` → arrástralo directamente a `/Applications` o ejecútalo con `open "build/TR Portfolio.app"`.
- `macos/build/TR-Portfolio-v1.1.0-macOS.zip` → listo para subir a GitHub Releases.

---

## Novedades v1.1.0 y funcionalidades

- **Vista de detalle por activo:** haz clic en cualquier fila de **Posiciones** para abrir una hoja modal translúcida con gráfico individual (`1D`–`Todo`), línea horizontal punteada de tu precio medio de compra e historial completo de movimientos.
- **Comparativa contra benchmark:** superpone **S&P 500** o **MSCI World** normalizado al inicio del rango en el gráfico principal de **Resumen**.
- **Modo Privacidad (`⌘P` + icono de ojo):** enmascara todos los importes en `•••• €` manteniendo visibles `%`, nombres de activos y formas de las gráficas.
- **Atajos nativos de macOS:** `⌘1`–`⌘6` (secciones), `⌘I` (Importar CSV), `⌘R` (Actualizar precios), `⌘F` (Buscar en Posiciones), `⌘P` (Modo Privacidad) y `⇧⌘E` (Exportar backup).
- **Auto-refresh discreto al abrir:** actualiza cotizaciones en segundo plano si tienen más de 4 horas o son de un día anterior.
- **Motor completo v1.0:** resolución automática de ISINs, conversión FX a EUR, XIRR, ordenación clicable en Posiciones, Fiscalidad FIFO, Rebalanceo objetivo, Simulador a 60 años, Dividendos e intereses y backups `.json`.
