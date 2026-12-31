# Portfolio TR — Dashboard local de inversiones para Trade Republic

Herramienta web **100 % local y privada** (HTML, CSS y JavaScript puro, sin backend ni servidores externos) diseñada para gestionar, visualizar y analizar carteras de inversión a partir de los archivos CSV exportados de **Trade Republic**.

Todos tus datos permanecen únicamente en el navegador (`localStorage`) y en tu propio equipo. Ninguna operación, saldo o archivo CSV se envía nunca a ningún servidor.

> **En desarrollo:** actualmente está en desarrollo una **app nativa para macOS en SwiftUI** que compartirá la misma filosofía local y privada.

---

## Características principales

- **Múltiples perfiles familiares aislados:** crea, renombra y elimina perfiles independientes sin mezclar nunca operaciones entre sí.
- **Importación incremental de CSV sin duplicados:** arrastra y suelta uno o varios archivos CSV de Trade Republic; filtra automáticamente tarjetas/ingresos de efectivo y evita duplicados mediante `transaction_id`.
- **Gráfico principal estilo Trade Republic:** curva lineal minimalista con rangos **`1D` | `1S` | `1M` | `YTD` | `1A` | `Todo`** y selector entre **Rendimiento (€)** (beneficio neto sin escalones de aportaciones DCA) y **Valor total (€)** (con curva discontinua de capital invertido).
- **Cotizaciones locales automáticas y respaldo manual:** script en Python (`actualizar_precios.py`) con `yfinance` que genera `precios.js` y `precios.json` (con histórico diario, intradía y detección automática de splits) para funcionar directamente abriendo `index.html` vía `file://`, más edición manual de precios desde la tabla.
- **Motor financiero FIFO:** cálculo exacto de posiciones abiertas, ventas parciales/totales, splits automáticos y manuales, ajuste manual de coste en transferencias externas y control opcional de `BENEFITS_SAVEBACK` / `STOCKPERK`.
- **Métricas avanzadas y visualizaciones:**
  - **TIR anualizada real (`XIRR`)** sobre flujos reales de caja.
  - **Treemap (mapa de calor)** por valor actual o capital invertido coloreado por rentabilidad.
  - **Comparativa mensual de dividendos e intereses** por año.
  - **Pestaña de Rebalanceo (*Target Allocation*):** sugiere en qué activos invertir la próxima aportación sin necesidad de vender.
  - **Pestaña de Fiscalidad / Cerradas:** resumen informativo de ventas cerradas por método FIFO e ingresos pasivos por ejercicio.
  - **Simulador de proyección de cartera:** interés compuesto con horizonte configurable de **1 a 60 años** precargado con tus datos reales.
- **Copias de seguridad locales:** exportación y restauración completa en `.json` (perfiles, transacciones, precios manuales, splits, ajustes de coste y objetivos de rebalanceo).
- **Diseño minimalista:** modo oscuro y modo claro de alto contraste.

---

## Primeros pasos

### 1. Configurar los tickers y precios locales

Copia el archivo de ejemplo y añade los ISIN de tus activos con su ticker correspondiente en Yahoo Finance:

```bash
cp tickers.example.json tickers.json
```

Si quieres probar la interfaz antes de descargar precios reales, puedes copiar el archivo de ejemplo:

```bash
cp precios.example.js precios.js
```

Para actualizar cotizaciones reales, históricos diarios/intradía y splits con Python:

```bash
python3 -m venv .venv
.venv/bin/pip install yfinance
.venv/bin/python actualizar_precios.py
```

En macOS también puedes hacer doble clic en `Actualizar_Precios.command`, que actualiza `precios.json` y `precios.js` y abre automáticamente `index.html`.

### 2. Abrir el dashboard

Abre `index.html` directamente en tu navegador (funciona mediante `file://`, sin necesidad de levantar ningún servidor local).

1. Crea tu primer perfil.
2. Arrastra tus CSV exportados de Trade Republic (o pulsa **"Cargar datos de prueba"** para explorar con datos ficticios).

---

## Privacidad y archivos ignorados

El archivo `.gitignore` excluye por defecto todos los archivos personales y de entorno (`*.csv`, `*backup*.json`, `tickers.json`, `precios.json`, `precios.js`, `.venv/`, etc.) para evitar subir información financiera privada por accidente.

---

## Licencia

Este proyecto se distribuye bajo la licencia **GNU General Public License v3.0 (GPL v3)**. Consulta el texto completo de la licencia en [gnu.org/licenses/gpl-3.0](https://www.gnu.org/licenses/gpl-3.0.html).
