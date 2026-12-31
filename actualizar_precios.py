import json
import math
import os
from datetime import datetime
import yfinance as yf

HISTORY_START_DATE = "2024-01-01"
INTRADAY_TZ = "Europe/Madrid"


def is_valid_price(val):
    try:
        num = float(val)
        return not math.isnan(num) and math.isfinite(num) and num > 0
    except (TypeError, ValueError):
        return False


def sanitize_price_map(raw_map):
    if not isinstance(raw_map, dict):
        return {}
    clean = {}
    for k, v in raw_map.items():
        if isinstance(k, str) and k.strip() and is_valid_price(v):
            clean[k.strip()] = round(float(v), 4)
    return clean


def load_previous_valid_prices(path="precios.json"):
    if not os.path.exists(path):
        return {}
    try:
        with open(path, "r", encoding="utf-8") as f:
            data = json.load(f)
        activos = data.get("activos", {}) if isinstance(data, dict) else {}
        valid = {}
        for isin, info in activos.items():
            if isinstance(info, dict) and is_valid_price(info.get("precio")):
                valid[isin] = info
        return valid
    except Exception:
        return {}


def extract_daily_history(hist_df):
    historico_diario = {}
    if hist_df is None or hist_df.empty or "Close" not in hist_df.columns:
        return historico_diario, None, None

    closes = hist_df["Close"].dropna()
    closes = closes[closes.apply(is_valid_price)]
    if closes.empty:
        return historico_diario, None, None

    for ts, val in closes.items():
        date_str = ts.strftime("%Y-%m-%d")
        if date_str >= HISTORY_START_DATE:
            historico_diario[date_str] = round(float(val), 4)

    if not historico_diario:
        last_price = round(float(closes.iloc[-1]), 4)
        last_date = closes.index[-1].strftime("%Y-%m-%d")
        historico_diario[last_date] = last_price
        return historico_diario, last_price, last_date

    sorted_dates = sorted(historico_diario.keys())
    ordered_daily = {d: historico_diario[d] for d in sorted_dates}
    last_date = sorted_dates[-1]
    return ordered_daily, ordered_daily[last_date], last_date


def extract_intraday_history(ticker_obj):
    try:
        intra_df = ticker_obj.history(period="5d", interval="15m", auto_adjust=False)
    except Exception:
        return {}, None

    if intra_df is None or intra_df.empty or "Close" not in intra_df.columns:
        return {}, None

    closes = intra_df["Close"].dropna()
    closes = closes[closes.apply(is_valid_price)]
    if closes.empty:
        return {}, None

    idx = closes.index
    try:
        if idx.tz is not None:
            idx = idx.tz_convert(INTRADAY_TZ)
    except Exception:
        pass

    last_day = idx[-1].strftime("%Y-%m-%d")
    historico_intradia = {}
    for ts, val in zip(idx, closes.values):
        if ts.strftime("%Y-%m-%d") == last_day:
            hhmm = ts.strftime("%H:%M")
            historico_intradia[hhmm] = round(float(val), 4)

    if not historico_intradia:
        return {}, None

    ordered_intra = {k: historico_intradia[k] for k in sorted(historico_intradia.keys())}
    return ordered_intra, last_day


with open("tickers.json", "r", encoding="utf-8") as f:
    tickers = json.load(f)

previous_activos = load_previous_valid_prices("precios.json")

precios = {
    "ultima_actualizacion": datetime.now().strftime("%Y-%m-%d %H:%M"),
    "activos": {}
}

for isin, ticker in tickers.items():
    prev = previous_activos.get(isin, {})
    try:
        t = yf.Ticker(ticker)
        # auto_adjust=False conserva precios ajustados por splits sin deflactar por dividendos pasados
        hist_daily = t.history(start=HISTORY_START_DATE, auto_adjust=False)
        historico_diario, precio, fecha_cierre = extract_daily_history(hist_daily)

        # Respaldo con period="1mo" si start="2024-01-01" devolviera vacío
        if not is_valid_price(precio):
            hist_fallback = t.history(period="1mo", auto_adjust=False)
            historico_diario, precio, fecha_cierre = extract_daily_history(hist_fallback)

        # Respaldo con fast_info si el histórico estuviera vacío
        if not is_valid_price(precio):
            for field in ("lastPrice", "previousClose", "regularMarketPreviousClose"):
                candidate = t.fast_info.get(field) if t.fast_info else None
                if is_valid_price(candidate):
                    precio = round(float(candidate), 4)
                    break

        historico_intradia, fecha_intradia = extract_intraday_history(t)
        if not historico_intradia and prev:
            historico_intradia = sanitize_price_map(prev.get("historico_intradia"))
            fecha_intradia = prev.get("fecha_intradia")

        # Si hoy hubo velas intradía más recientes que el último cierre diario, mantener coherencia
        if not historico_diario and prev:
            historico_diario = sanitize_price_map(prev.get("historico_diario"))

        moneda = (t.fast_info.get("currency") if t.fast_info else None) or prev.get("moneda") or "EUR"

        splits_series = t.splits
        splits_lista = [
            {"fecha": fecha.strftime("%Y-%m-%d"), "factor": round(float(factor), 4)}
            for fecha, factor in splits_series.items()
            if fecha.strftime("%Y-%m-%d") >= "2020-01-01" and is_valid_price(factor)
        ] if splits_series is not None and not splits_series.empty else []

        if is_valid_price(precio):
            precios["activos"][isin] = {
                "ticker": ticker,
                "precio": precio,
                "moneda": moneda,
                "fecha_cierre": fecha_cierre,
                "splits": splits_lista,
                "historico_diario": historico_diario,
                "fecha_intradia": fecha_intradia,
                "historico_intradia": historico_intradia
            }
            splits_info = f" | Splits: {splits_lista}" if splits_lista else ""
            date_info = f" (cierre {fecha_cierre})" if fecha_cierre else ""
            hist_info = f" | {len(historico_diario)}d / {len(historico_intradia)} intra"
            print(f"[OK] {isin} ({ticker}): {precio} {moneda}{date_info}{hist_info}{splits_info}")
        elif isin in previous_activos:
            precios["activos"][isin] = {
                "ticker": ticker,
                "precio": round(float(prev["precio"]), 4),
                "moneda": prev.get("moneda", moneda),
                "fecha_cierre": prev.get("fecha_cierre"),
                "splits": splits_lista if splits_lista else prev.get("splits", []),
                "historico_diario": sanitize_price_map(prev.get("historico_diario")),
                "fecha_intradia": prev.get("fecha_intradia"),
                "historico_intradia": sanitize_price_map(prev.get("historico_intradia"))
            }
            print(f"[AVISO] Sin dato nuevo válido para {ticker}; se conserva precio anterior: {prev['precio']} {prev.get('moneda', moneda)}")
        else:
            print(f"[AVISO] Sin precio válido para {ticker}; omitido para evitar NaN.")
    except Exception as e:
        if isin in previous_activos:
            precios["activos"][isin] = {
                "ticker": prev.get("ticker", ticker),
                "precio": round(float(prev["precio"]), 4),
                "moneda": prev.get("moneda", "EUR"),
                "fecha_cierre": prev.get("fecha_cierre"),
                "splits": prev.get("splits", []),
                "historico_diario": sanitize_price_map(prev.get("historico_diario")),
                "fecha_intradia": prev.get("fecha_intradia"),
                "historico_intradia": sanitize_price_map(prev.get("historico_intradia"))
            }
            print(f"[ERROR] {ticker}: {e} — se conserva precio anterior: {prev['precio']} {prev.get('moneda', 'EUR')}")
        else:
            print(f"[ERROR] {ticker}: {e}")

# allow_nan=False garantiza que nunca se escribirá NaN ni Infinity en los JSON/JS generados
json_pretty = json.dumps(precios, indent=2, ensure_ascii=False, allow_nan=False)
json_compact = json.dumps(precios, separators=(",", ":"), ensure_ascii=False, allow_nan=False)

with open("precios.json", "w", encoding="utf-8") as f:
    f.write(json_pretty + "\n")

with open("precios.js", "w", encoding="utf-8") as f:
    f.write(f"window.PRECIOS_DATA = {json_compact};\n")

size_kb = os.path.getsize("precios.js") / 1024
print(f"precios.json y precios.js generados correctamente ({size_kb:.1f} KB).")
