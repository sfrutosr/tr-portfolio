/**
 * csvParser.js — Parseo RFC-4180, normalización y filtrado de CSV exportados de Trade Republic.
 */
(function (global) {
  'use strict';

  const TR = (global.TRDashboard = global.TRDashboard || {});

  const ALWAYS_IGNORED_TYPES = new Set([
    'CARD_TRANSACTION',
    'CUSTOMER_INPAYMENT',
    'GIFT'
  ]);

  const INVESTMENT_ASSET_CLASSES = new Set([
    'STOCK',
    'FUND',
    'ETF',
    'CRYPTO',
    'BOND'
  ]);

  const PERK_TYPES = new Set([
    'BENEFITS_SAVEBACK',
    'STOCKPERK'
  ]);

  const IGNORED_STATUSES = new Set([
    'CANCELED',
    'CANCELLED',
    'FAILED',
    'REJECTED',
    'DECLINED',
    'EXPIRED'
  ]);

  const TRADING_TYPES = new Set(['BUY', 'SELL']);

  /**
   * Parser CSV RFC-4180 (soporta comillas, comas dentro de campos, comillas escapadas "" y CRLF/LF).
   */
  function parseCSVRows(text) {
    const cleanText = String(text || '').replace(/^\uFEFF/, '');
    const rows = [];
    let currentRow = [];
    let currentField = '';
    let inQuotes = false;

    for (let i = 0; i < cleanText.length; i += 1) {
      const ch = cleanText[i];
      const next = cleanText[i + 1];

      if (inQuotes) {
        if (ch === '"' && next === '"') {
          currentField += '"';
          i += 1;
        } else if (ch === '"') {
          inQuotes = false;
        } else {
          currentField += ch;
        }
      } else if (ch === '"' && currentField.length === 0) {
        inQuotes = true;
      } else if (ch === ',') {
        currentRow.push(currentField);
        currentField = '';
      } else if (ch === '\r' && next === '\n') {
        currentRow.push(currentField);
        rows.push(currentRow);
        currentRow = [];
        currentField = '';
        i += 1;
      } else if (ch === '\n' || ch === '\r') {
        currentRow.push(currentField);
        rows.push(currentRow);
        currentRow = [];
        currentField = '';
      } else {
        currentField += ch;
      }
    }

    if (currentField.length > 0 || currentRow.length > 0) {
      currentRow.push(currentField);
      rows.push(currentRow);
    }

    return rows.filter((r) => r.some((cell) => cell.trim() !== ''));
  }

  /**
   * Convierte una cadena numérica a número flotante de forma segura.
   */
  function parseNumber(value) {
    if (value === null || value === undefined) return 0;
    let str = String(value).trim();
    if (!str) return 0;
    // Eliminar posibles símbolos de moneda y espacios
    str = str.replace(/[€$£\s]/g, '');
    // Si tiene coma y no tiene punto (formato europeo), convertir coma a punto
    if (str.includes(',') && !str.includes('.')) {
      str = str.replace(',', '.');
    } else if (str.includes(',') && str.includes('.')) {
      // Si la última coma está después del último punto: 1.234,56
      if (str.lastIndexOf(',') > str.lastIndexOf('.')) {
        str = str.replace(/\./g, '').replace(',', '.');
      } else {
        // 1,234.56
        str = str.replace(/,/g, '');
      }
    }
    const num = Number.parseFloat(str);
    return Number.isFinite(num) ? num : 0;
  }

  /**
   * Parsea fechas habituales de Trade Republic (ISO 8601, YYYY-MM-DD HH:mm:ss, DD/MM/YYYY).
   */
  function parseDateInfo(rawDate) {
    const str = String(rawDate || '').trim();
    if (!str) return null;

    // Intento 1: ISO o formato YYYY-MM-DD...
    let match = str.match(/^(\d{4})-(\d{2})-(\d{2})(?:[T\s](\d{2}):(\d{2})(?::(\d{2}))?)?/);
    if (match) {
      const year = Number(match[1]);
      const month = Number(match[2]) - 1;
      const day = Number(match[3]);
      const hour = Number(match[4] || 0);
      const min = Number(match[5] || 0);
      const sec = Number(match[6] || 0);
      const dt = new Date(year, month, day, hour, min, sec);
      if (!Number.isNaN(dt.getTime())) {
        return {
          raw: str,
          isoDate: `${match[1]}-${match[2]}-${match[3]}`,
          year,
          month,
          day,
          timestamp: dt.getTime()
        };
      }
    }

    // Intento 2: DD/MM/YYYY o DD.MM.YYYY
    match = str.match(/^(\d{2})[/.](\d{2})[/.](\d{4})(?:\s+(\d{2}):(\d{2})(?::(\d{2}))?)?/);
    if (match) {
      const day = Number(match[1]);
      const month = Number(match[2]) - 1;
      const year = Number(match[3]);
      const hour = Number(match[4] || 0);
      const min = Number(match[5] || 0);
      const sec = Number(match[6] || 0);
      const dt = new Date(year, month, day, hour, min, sec);
      if (!Number.isNaN(dt.getTime())) {
        return {
          raw: str,
          isoDate: `${year}-${String(month + 1).padStart(2, '0')}-${String(day).padStart(2, '0')}`,
          year,
          month,
          day,
          timestamp: dt.getTime()
        };
      }
    }

    // Intento 3: Date.parse nativo
    const parsedTs = Date.parse(str);
    if (!Number.isNaN(parsedTs)) {
      const dt = new Date(parsedTs);
      return {
        raw: str,
        isoDate: dt.toISOString().slice(0, 10),
        year: dt.getFullYear(),
        month: dt.getMonth(),
        day: dt.getDate(),
        timestamp: parsedTs
      };
    }

    return null;
  }

  function normalizeAssetClass(rawClass, type) {
    const cls = String(rawClass || '').trim().toUpperCase();
    if (cls) return cls;
    if (type === 'INTEREST_PAYMENT') return 'CASH';
    return 'OTHER';
  }

  function buildDedupKey(txId, dateRaw, type, symbol, rawAmount, rawShares) {
    const cleanId = String(txId || '').trim();
    if (cleanId) {
      return `id:${cleanId}`;
    }
    const amt = parseNumber(rawAmount).toFixed(4);
    const sh = parseNumber(rawShares).toFixed(8);
    return `cmp:${String(dateRaw || '').trim()}|${type}|${String(symbol || '').trim().toUpperCase()}|${amt}|${sh}`;
  }

  /**
   * Parsea un texto CSV de Trade Republic y devuelve las transacciones filtradas + estadísticas.
   */
  function parseTradeRepublicCSV(csvText, fileName) {
    const rows = parseCSVRows(csvText);
    if (rows.length < 2) {
      throw new Error(`El archivo "${fileName || 'CSV'}" está vacío o no contiene filas de datos.`);
    }

    const headers = rows[0].map((h) => h.trim().toLowerCase());
    const colIndex = {};
    headers.forEach((h, idx) => {
      colIndex[h] = idx;
    });

    // Verificación mínima de columnas esperadas
    if (colIndex.date === undefined || (colIndex.type === undefined && colIndex.category === undefined)) {
      throw new Error(
        `El archivo "${fileName || 'CSV'}" no parece tener las columnas esperadas de Trade Republic (se requiere al menos date y type/category).`
      );
    }

    const getField = (row, colName) => {
      const idx = colIndex[colName];
      return idx !== undefined && idx < row.length ? row[idx].trim() : '';
    };

    const transactions = [];
    const stats = {
      fileName: fileName || 'archivo.csv',
      totalRows: rows.length - 1,
      keptTrading: 0,
      keptDividends: 0,
      keptInterest: 0,
      detectedPerks: 0,
      ignoredNonInvestment: 0,
      invalidDateRows: 0,
      perkBreakdown: {
        BENEFITS_SAVEBACK: 0,
        STOCKPERK: 0
      }
    };

    for (let i = 1; i < rows.length; i += 1) {
      const row = rows[i];
      const transactionId = getField(row, 'transaction_id');
      const dateRaw = getField(row, 'date');
      const category = getField(row, 'category').toUpperCase();
      const type = getField(row, 'type').toUpperCase();
      const status = getField(row, 'status').toUpperCase();

      // 1. Ignorar explícitamente operaciones canceladas/fallidas o tipos estrictamente no inversión
      if (
        (status && IGNORED_STATUSES.has(status)) ||
        ALWAYS_IGNORED_TYPES.has(type) ||
        ALWAYS_IGNORED_TYPES.has(category)
      ) {
        stats.ignoredNonInvestment += 1;
        continue;
      }

      const rawAmount = parseNumber(getField(row, 'amount'));
      const rawFee = parseNumber(getField(row, 'fee'));
      const rawTax = parseNumber(getField(row, 'tax'));
      const rawShares = parseNumber(getField(row, 'shares'));
      const rawPrice = parseNumber(getField(row, 'price'));

      const symbol = getField(row, 'symbol').toUpperCase();
      const assetClass = normalizeAssetClass(getField(row, 'asset_class'), type);

      // 2. Clasificar según reglas del usuario (incluyendo transferencias entrantes/salientes de cripto o valores)
      let recordKind = null;
      let normalizedType = type;

      if (category === 'TRADING' && TRADING_TYPES.has(type)) {
        recordKind = 'TRADING';
      } else if (type === 'DIVIDEND') {
        recordKind = 'DIVIDEND';
      } else if (type === 'INTEREST_PAYMENT') {
        recordKind = 'INTEREST';
      } else if (PERK_TYPES.has(type)) {
        recordKind = 'PERK';
      } else if (
        symbol &&
        Math.abs(rawShares) > 0 &&
        (INVESTMENT_ASSET_CLASSES.has(assetClass) || category === 'TRADING' || category === 'CRYPTO')
      ) {
        // Transferencia de activos (ej. BTC entrante desde un exchange externo con amount vacío y shares > 0)
        // Nota: los ingresos de efectivo CUSTOMER_INBOUND tienen symbol vacío y shares === 0, por lo que siguen ignorándose.
        recordKind = 'TRADING';
        const isOutbound = rawShares < 0 || /(OUT|OUTBOUND|WITHDRAW|SEND)/.test(type);
        normalizedType = isOutbound ? 'TRANSFER_OUT' : 'TRANSFER_IN';
      } else {
        stats.ignoredNonInvestment += 1;
        continue;
      }

      const dateInfo = parseDateInfo(dateRaw);
      if (!dateInfo) {
        stats.invalidDateRows += 1;
        continue;
      }

      const name = getField(row, 'name') || (normalizedType === 'INTEREST_PAYMENT' ? 'Intereses de liquidez' : symbol || 'Activo sin nombre');
      const currency = getField(row, 'currency').toUpperCase() || 'EUR';

      // Normalización de signos:
      // En compras de Trade Republic `amount` y `fee` vienen negativos (ej. -15.00, -1.0).
      // Guardamos el importe absoluto normalizado y la comisión/impuesto en positivo.
      const absAmount = Math.abs(rawAmount);
      const absFee = Math.abs(rawFee);
      const absTax = Math.abs(rawTax);
      const absShares = Math.abs(rawShares);
      const absPrice = Math.abs(rawPrice);

      const dedupKey = buildDedupKey(transactionId, dateRaw, normalizedType, symbol, rawAmount, rawShares);

      const tx = {
        dedupKey,
        transactionId: transactionId || null,
        date: dateInfo.raw,
        isoDate: dateInfo.isoDate,
        year: dateInfo.year,
        month: dateInfo.month,
        day: dateInfo.day,
        timestamp: dateInfo.timestamp,
        category: category || recordKind,
        type: normalizedType,
        originalType: type,
        recordKind,
        assetClass,
        name,
        symbol,
        shares: absShares,
        price: absPrice,
        rawAmount,
        amount: absAmount,
        fee: absFee,
        tax: absTax,
        currency
      };

      transactions.push(tx);

      if (recordKind === 'TRADING') stats.keptTrading += 1;
      else if (recordKind === 'DIVIDEND') stats.keptDividends += 1;
      else if (recordKind === 'INTEREST') stats.keptInterest += 1;
      else if (recordKind === 'PERK') {
        stats.detectedPerks += 1;
        if (stats.perkBreakdown[type] !== undefined) {
          stats.perkBreakdown[type] += 1;
        }
      }
    }

    return { transactions, stats };
  }

  TR.CSVParser = {
    parseCSVRows,
    parseNumber,
    parseDateInfo,
    parseTradeRepublicCSV
  };
})(typeof window !== 'undefined' ? window : globalThis);
