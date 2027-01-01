# TR Portfolio — App nativa para macOS (v1.6.5)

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

## Empaquetar como `.app` nativa (v1.6.5 Release)

El script `build_app.sh` compila en modo `release`, ensambla el paquete `build/TR Portfolio.app` (con icono nativo `AppIcon.icns` y firma ad-hoc local) y genera un `.zip` listo para GitHub Releases:

```bash
cd macos
./build_app.sh
```

Al terminar tendrás:
- `macos/build/TR Portfolio.app` → arrástralo directamente a `/Applications` o ejecútalo con `open "build/TR Portfolio.app"`.
- `macos/build/TR-Portfolio-v1.6.5-macOS.zip` → listo para subir a GitHub Releases.

---

## Novedades v1.6.5 y funcionalidades

- **Menú lateral (Sidebar) modernizado (`SidebarView.swift`):** cabecera de marca con icono `AppIcon.icns`, título `TR Portfolio` y versión actual; filas personalizadas con selección en cápsula verde esmeralda, barra vertical de acento (`3 pt`), iconos `.fill` en ítem activo y monocromos en inactivos con *hover* suave; encabezados discretos en mayúsculas pequeñas; y pie fijo con accesos **`Buscar… ⌘K`**, **`Ajustes ⌘,`** e indicador **`100 % local`** (bilingüe ES/EN), manteniendo la translucidez nativa `.sidebar` y la toolbar intacta.

- **Optimización de rendimiento y scroll fluido en `Resumen`:** eliminados los desenfoques anidados y sombras *offscreen* en `TRCardModifier`, memoización `O(1)` de `XIRR`/`TWR`/`Drawdown`/series/exposición/`1D` en `PortfolioCoordinator`, gráficos `Swift Charts` (evolución y Donut `SectorMark`) rasterizados en Metal con `.drawingGroup()` y subvistas aisladas con estado de *hover* local por fila.

- **Seguridad del auto-actualizador y Modo Privacidad reforzado:** validación estricta `https://github.com/sfrutosr/tr-portfolio/releases/...` en descargas y enlaces, sanitización de nombres de asset, verificación de `CFBundleIdentifier` antes de sustituir el `.app`, limpieza garantizada de temporales, ocultación de participaciones (`shares`) y objetivo en Modo Privacidad (`⌘P`) y errores internos localizados en `ES`/`EN`.

- **Gestión y eliminación segura de perfiles (`ProfileManager`):** elimina perfiles desde **Ajustes → General (`⌘,`)** o desde la toolbar con confirmación explícita, protección del último perfil, limpieza completa de transacciones/notas/caché huérfana y opción automática de eliminar `Demo Portfolio` al salir del modo Demo.

- **Auto-actualizador nativo en un clic (`UpdaterService`):** descarga el `.zip` del release oficial mostrando progreso, descomprime con `/usr/bin/ditto`, sustituye la app al cerrarse, limpia cuarentena (`xattr -cr`) y relanza automáticamente (o revela el `.zip` en Finder si la ubicación es de solo lectura).

- **Cartera Demo completa (+60 operaciones, 2024–2026):** accesible desde `Archivo → Cargar cartera de ejemplo (Demo)` o estado vacío, aislada en memoria con botón **"Salir del modo Demo"** para probar todas las vistas sin tocar tus datos reales.
- **Notas / Diario de inversión por activo:** editor con guardado automático local en la ficha de cada activo e icono indicador `note.text` en `Posiciones`.
- **Paleta de comandos rápida (`⌘K`):** búsqueda global estilo Spotlight/Raycast con navegación por teclado (`↑`/`↓`, `Enter`, `Esc`) para activos, vistas y acciones rápidas.

- **Toolbar unificada siempre visible y persistencia del gráfico (`@AppStorage`):** barra superior nativa restaurada en todas las vistas con transparencias reales `behindWindow` y guardado automático entre sesiones del rango (`1D`–`Todo`), modo (**Rendimiento** vs **Valor total**) y *benchmark* seleccionado.

- **Transparencias reales de macOS (Glass / Vibrancy) y Simulador rediseñado:** translucidez real `behindWindow` en ventana y barra lateral, tarjetas cristalinas con borde *hairline* en degradado, controles `ModernSlider`, barra de proporción capital vs interés compuesto, multiplicador de patrimonio y ajuste opcional a inflación (`2,5 %`).

- **Dashboard todo-en-uno en `Resumen` (estilo Trefolio):** layout adaptativo en 2 columnas (≥ `980 pt`), tira superior opcional de mercado (`EUR/USD`, `BTC`, `Oro`, `S&P 500`, `Petróleo`), mini-tabla integrada de posiciones con buscador y ordenación rápida, tarjeta de **Objetivo de patrimonio** (*My Goal*), grid compacto `2×3` de KPIs (incluyendo **Dividendos YTD**) y gráfico Donut nativo (**`SectorMark`**) de **Asignación (`Tipo | Divisa`)**.
- **Soporte bilingüe completo (Español / Inglés):** selector **Automático (Sistema) | Español | English** en **Ajustes (`⌘,`)** con aplicación instantánea en caliente en todas las vistas, gráficos, exportación PDF/CSV, notificaciones locales y `MenuBarExtra`.

- **Exposición por divisa y tipo de activo:** panel minimalista en **Resumen** con barras horizontales por divisa de cotización (`EUR`, `USD`, `HKD`…) y tipo de activo (`ETF`, `Acciones`, `Cripto`, `Materias primas / Oro`, editable por activo), respetando el Modo Privacidad.
- **Alertas locales (`UserNotifications`):** alertas de precio objetivo en `€` (en Ajustes o en el detalle de cada activo) y alerta de desviación de rebalanceo (`±%`), 100 % locales y sin repeticiones en bucle.
- **Drawdown máximo histórico y distancia al ATH:** badge discreto junto a `TWR` y `TIR (XIRR)` calculado sobre la curva TWR sin efecto DCA.
- **Resumen y detección de conflictos antes de importar CSV:** hoja modal de confirmación previa con `X nuevas`, `Y duplicadas omitidas` y `Z errores/incompletas` desplegables.
- **Comprobador de actualizaciones:** botón **Buscar actualizaciones** en **Ajustes (`⌘,`)** y en **TR Portfolio → Buscar actualizaciones…** conectado a GitHub Releases.
- **Todo lo de v1.0, v1.1 y v1.2:** exportación fiscal PDF/CSV, Treemap, TWR, MenuBarExtra, iCloud Drive opcional, resolución automática EUR vía OpenFIGI + Yahoo Finance, detalle por activo, benchmark, Modo Privacidad (`⌘P`), atajos nativos, auto-refresh, icono `AppIcon.icns`, Fiscalidad FIFO, Rebalanceo, Simulador a 60 años y Dividendos.
