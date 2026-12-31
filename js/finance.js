/**
 * finance.js — Motor de cálculos financieros, splits de acciones (sin mutar CSV original),
 * valoración actual, rentabilidad no realizada (+/- € y %), agregación por activo/clase y series temporales.
 */
(function (global) {
  'use strict';

  const TR = (global.TRDashboard = global.TRDashboard || {});

  const MONTH_LABELS_ES = [
    'Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun',
    'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'
  ];

  const ASSET_CLASS_META = {
    STOCK: { label: 'Acciones (STOCK)', shortLabel: 'STOCK', color: '#3b82f6' },
    FUND: { label: 'Fondos / ETF (FUND)', shortLabel: 'FUND', color: '#10b981' },
    CRYPTO: { label: 'Cripto (CRYPTO)', shortLabel: 'CRYPTO', color: '#f59e0b' },
    BOND: { label: 'Renta fija (BOND)', shortLabel: 'BOND', color: '#06b6d4' },
    ETF: { label: 'ETF', shortLabel: 'ETF', color: '#14b8a6' },
    OTHER: { label: 'Otros', shortLabel: 'OTHER', color: '#8b5cf6' }
  };

  function getAssetClassMeta(code) {
    const key = String(code || 'OTHER').toUpperCase();
    return ASSET_CLASS_META[key] || {
      label: key,
      shortLabel: key,
      color: '#8b5cf6'
    };
  }

  /**
   * Extrae los años únicos disponibles en las transacciones del perfil (orden descendente).
   */
  function getAvailableYears(allTransactions, includeInterest) {
    const years = new Set();
    for (const tx of allTransactions) {
      if (tx.recordKind === 'PERK' && !(tx.shares > 0)) continue;
      if (tx.recordKind === 'INTEREST' && !includeInterest) continue;
      if (Number.isInteger(tx.year)) {
        years.add(tx.year);
      }
    }
    return Array.from(years).sort((a, b) => b - a);
  }

  function daysBetweenIsoDates(isoA, isoB) {
    const ma = String(isoA || '').match(/^(\d{4})-(\d{2})-(\d{2})$/);
    const mb = String(isoB || '').match(/^(\d{4})-(\d{2})-(\d{2})$/);
    if (!ma || !mb) return Infinity;
    const utcA = Date.UTC(Number(ma[1]), Number(ma[2]) - 1, Number(ma[3]));
    const utcB = Date.UTC(Number(mb[1]), Number(mb[2]) - 1, Number(mb[3]));
    return Math.abs(utcA - utcB) / 86400000;
  }

  /**
   * Combina splits manuales (localStorage) con splits automáticos de window.PRECIOS_DATA / marketPrices.
   * Si ya existe un split manual para el mismo ISIN en la misma fecha o a menos de 7 días de diferencia,
   * prevalece el manual y el automático no se duplica.
   */
  function mergeAutomaticAndManualSplits(manualSplits, marketPrices, embeddedPreciosData) {
    const manual = (Array.isArray(manualSplits) ? manualSplits : [])
      .filter((s) => s && s.isin && s.effectiveDate && Number(s.factor) > 0 && Number(s.factor) !== 1)
      .map((s) => ({
        id: s.id || `manual-${s.isin}-${s.effectiveDate}`,
        isin: String(s.isin).trim().toUpperCase(),
        effectiveDate: String(s.effectiveDate).trim(),
        factor: Number(s.factor),
        note: s.note || '',
        source: 'manual'
      }));

    // Recolectar splits automáticos (priorizando window.PRECIOS_DATA.activos y respaldando con marketPrices)
    const autoSeen = new Set();
    const autoCandidates = [];

    function collectFromAssetsObj(assetsObj) {
      if (!assetsObj || typeof assetsObj !== 'object') return;
      for (const [rawIsin, info] of Object.entries(assetsObj)) {
        if (!info || !Array.isArray(info.splits)) continue;
        const isin = String(rawIsin).trim().toUpperCase();
        for (const s of info.splits) {
          if (!s || typeof s !== 'object') continue;
          const fecha = String(s.fecha || s.effectiveDate || '').trim();
          const factor = Number(s.factor);
          if (!/^\d{4}-\d{2}-\d{2}$/.test(fecha) || !Number.isFinite(factor) || factor <= 0 || factor === 1) {
            continue;
          }
          const key = `${isin}|${fecha}`;
          if (autoSeen.has(key)) continue;
          autoSeen.add(key);
          autoCandidates.push({
            id: `auto-${isin}-${fecha}`,
            isin,
            effectiveDate: fecha,
            factor,
            note: 'Detectado automáticamente (yfinance)',
            source: 'auto'
          });
        }
      }
    }

    const preciosSource = embeddedPreciosData !== undefined ? embeddedPreciosData : global.PRECIOS_DATA;
    if (preciosSource && preciosSource.activos) {
      collectFromAssetsObj(preciosSource.activos);
    }
    collectFromAssetsObj(marketPrices);

    const effectiveAuto = autoCandidates.filter((autoRule) => {
      const duplicatedByManual = manual.some(
        (mRule) =>
          mRule.isin === autoRule.isin &&
          daysBetweenIsoDates(mRule.effectiveDate, autoRule.effectiveDate) < 7
      );
      return !duplicatedByManual;
    });

    return [...manual, ...effectiveAuto].sort((a, b) => b.effectiveDate.localeCompare(a.effectiveDate));
  }

  /**
   * Calcula el factor combinado de splits aplicable a una operación BUY/SELL
   * (todas las reglas de ese ISIN con fecha efectiva POSTERIOR a la fecha de la operación).
   * Nunca modifica la transacción original.
   */
  function getApplicableSplits(tx, stockSplits) {
    if (!tx || !tx.symbol || !tx.isoDate || !Array.isArray(stockSplits) || stockSplits.length === 0) {
      return { factor: 1, rules: [] };
    }
    if (
      tx.type !== 'BUY' &&
      tx.type !== 'SELL' &&
      tx.type !== 'TRANSFER_IN' &&
      tx.type !== 'TRANSFER_OUT' &&
      tx.type !== 'BENEFITS_SAVEBACK' &&
      tx.type !== 'STOCKPERK'
    ) {
      return { factor: 1, rules: [] };
    }

    let factor = 1;
    const rules = [];
    for (const rule of stockSplits) {
      if (rule.isin === tx.symbol && tx.isoDate < rule.effectiveDate) {
        factor *= rule.factor;
        rules.push(rule);
      }
    }
    return { factor, rules };
  }

  /**
   * Resuelve el precio actual efectivo para un ISIN dando prioridad al precio manual sobre precios.json.
   */
  function resolveAssetPrice(symbol, marketPrices, manualPrices) {
    const isin = String(symbol || '').toUpperCase();
    const fileEntry = marketPrices && marketPrices[isin] ? marketPrices[isin] : null;
    const manualEntry = manualPrices && manualPrices[isin] ? manualPrices[isin] : null;

    const filePrice = fileEntry && Number.isFinite(Number(fileEntry.precio)) && Number(fileEntry.precio) > 0
      ? Number(fileEntry.precio)
      : null;

    const manualPrice = manualEntry && Number.isFinite(Number(manualEntry.precio)) && Number(manualEntry.precio) > 0
      ? Number(manualEntry.precio)
      : null;

    const priceDate = fileEntry && fileEntry.fecha_cierre ? String(fileEntry.fecha_cierre) : null;

    if (manualPrice !== null) {
      return {
        currentPrice: manualPrice,
        priceSource: 'manual',
        filePrice,
        priceDate,
        ticker: fileEntry ? fileEntry.ticker : ''
      };
    }

    if (filePrice !== null) {
      return {
        currentPrice: filePrice,
        priceSource: 'file',
        filePrice,
        priceDate,
        ticker: fileEntry ? fileEntry.ticker : ''
      };
    }

    return {
      currentPrice: null,
      priceSource: 'none',
      filePrice: null,
      priceDate: null,
      ticker: ''
    };
  }

  /**
   * Calcula todas las métricas, posiciones (con splits + valoración actual), distribuciones y series.
   * @param {Array} allTransactions Transacciones originales del perfil (no se mutan)
   * @param {string|number} selectedYear 'ALL' o año numérico
   * @param {Object} options { includeInterest, marketPrices, manualPrices, stockSplits }
   */
  function computeDashboardMetrics(allTransactions, selectedYear, options) {
    const opts = options || {};
    const includeInterest = Boolean(opts.includeInterest);
    const includePerksAsInvested = Boolean(opts.includePerksAsInvested);
    const marketPrices = opts.marketPrices || {};
    const manualPrices = opts.manualPrices || {};
    const costAdjustments = opts.costAdjustments || {};
    const manualStockSplits = Array.isArray(opts.stockSplits) ? opts.stockSplits : [];
    const stockSplits = mergeAutomaticAndManualSplits(
      manualStockSplits,
      marketPrices,
      opts.embeddedPreciosData
    );

    const EPS = 1e-8;
    const isAllYears = selectedYear === 'ALL' || !selectedYear;
    const yearNum = isAllYears ? null : Number(selectedYear);

    // Deduplicar todo el histórico por dedupKey antes de ordenar cronológicamente
    const dedupedAll = [];
    const seenDedupKeys = new Set();
    for (const tx of allTransactions) {
      if (tx.dedupKey) {
        if (seenDedupKeys.has(tx.dedupKey)) continue;
        seenDedupKeys.add(tx.dedupKey);
      }
      dedupedAll.push(tx);
    }

    const visibleTransactions = [];
    const perksInPeriod = [];
    const fifoSourceTxs = [];

    for (const tx of dedupedAll) {
      const inPeriod = isAllYears || tx.year === yearNum;
      const isUpToPeriod = isAllYears || (Number.isInteger(tx.year) && tx.year <= yearNum);

      if (isUpToPeriod) {
        if (tx.recordKind === 'PERK') {
          if (tx.shares > 0 || includePerksAsInvested) {
            fifoSourceTxs.push({ tx, inPeriod });
          }
        } else if (tx.recordKind !== 'INTEREST' || includeInterest) {
          fifoSourceTxs.push({ tx, inPeriod });
        }
      }

      if (!inPeriod) continue;

      if (tx.recordKind === 'PERK') {
        perksInPeriod.push(tx);
        if (tx.shares > 0 || includePerksAsInvested) {
          visibleTransactions.push(tx);
        }
        continue;
      }
      if (tx.recordKind === 'INTEREST' && !includeInterest) {
        continue;
      }
      visibleTransactions.push(tx);
    }

    // Resumen de avisos BENEFITS_SAVEBACK / STOCKPERK
    const perksSummary = {
      count: perksInPeriod.length,
      savebackCount: 0,
      savebackAmount: 0,
      stockperkCount: 0,
      stockperkAmount: 0
    };
    for (const p of perksInPeriod) {
      if (p.type === 'BENEFITS_SAVEBACK') {
        perksSummary.savebackCount += 1;
        perksSummary.savebackAmount += p.amount;
      } else if (p.type === 'STOCKPERK') {
        perksSummary.stockperkCount += 1;
        perksSummary.stockperkAmount += p.amount;
      }
    }

    let totalInvested = 0;
    let totalSold = 0;
    let totalFees = 0;
    let totalSellFees = 0;
    let totalDividends = 0;
    let totalDividendTax = 0;
    let totalInterest = 0;
    let totalRealizedPnL = 0;
    let buyCount = 0;
    let sellCount = 0;
    let dividendCount = 0;
    let interestCount = 0;
    const sellErrors = [];

    // Procesar en orden cronológico ascendente (sin mutar los objetos originales)
    const chronologicalEntries = [...fifoSourceTxs].sort(
      (a, b) => (a.tx.timestamp || 0) - (b.tx.timestamp || 0)
    );
    const chronologicalPeriodTxs = chronologicalEntries
      .filter((e) => e.inPeriod)
      .map((e) => e.tx);

    const positionsMap = new Map();

    function getOrCreatePos(tx) {
      const key = tx.symbol || tx.name;
      if (!positionsMap.has(key)) {
        positionsMap.set(key, {
          symbol: tx.symbol || '—',
          name: tx.name || tx.symbol || 'Sin nombre',
          assetClass: tx.assetClass || 'OTHER',
          lots: [], // Cola FIFO: [{ shares, unitCost, cost, source }]
          shares: 0,
          boughtShares: 0,
          soldShares: 0,
          grossInvested: 0,
          grossSold: 0,
          costBasis: 0,
          realizedPnL: 0,
          fees: 0,
          dividends: 0,
          buyCount: 0,
          sellCount: 0,
          perkCount: 0,
          perkShares: 0,
          perkAmount: 0,
          operationCount: 0,
          hadActivityInPeriod: false,
          hasSellError: false,
          appliedSplitsMap: new Map(),
          breakdown: []
        });
      }
      const pos = positionsMap.get(key);
      if (tx.name && (!pos.name || pos.name === pos.symbol)) pos.name = tx.name;
      if (tx.assetClass && pos.assetClass === 'OTHER') pos.assetClass = tx.assetClass;
      return pos;
    }

    // Precalcular total de participaciones de transferencias con amount vacío por activo
    const emptyTransferSharesBySymbol = new Map();
    for (const { tx } of chronologicalEntries) {
      if ((tx.type === 'BUY' || tx.type === 'TRANSFER_IN') && tx.amount === 0 && tx.shares > 0) {
        const key = tx.symbol || tx.name;
        const { factor } = getApplicableSplits(tx, stockSplits);
        emptyTransferSharesBySymbol.set(key, (emptyTransferSharesBySymbol.get(key) || 0) + tx.shares * factor);
      }
    }

    function syncPosFromLots(pos) {
      let sh = 0;
      let cost = 0;
      for (const lot of pos.lots) {
        sh += lot.shares;
        cost += lot.cost;
      }
      if (sh <= EPS) {
        pos.lots = [];
        pos.shares = 0;
        pos.costBasis = 0;
      } else {
        pos.shares = sh;
        pos.costBasis = Math.max(0, cost);
      }
    }

    for (const { tx, inPeriod } of chronologicalEntries) {
      if (inPeriod) {
        totalFees += tx.fee || 0;
      }

      if (tx.type === 'BUY' || tx.type === 'TRANSFER_IN') {
        const pos = getOrCreatePos(tx);
        const { factor, rules } = getApplicableSplits(tx, stockSplits);
        if (inPeriod) rules.forEach((r) => pos.appliedSplitsMap.set(r.id, r));

        const adjustedShares = tx.shares * factor;
        const baseUnitPrice = tx.price > 0
          ? tx.price / factor
          : (adjustedShares > 0 ? tx.amount / adjustedShares : 0);

        const isEmptyAmountTransfer = tx.amount === 0 && adjustedShares > 0;
        const adj = costAdjustments[pos.symbol] || null;
        const useManualTransferCost = isEmptyAmountTransfer && adj && adj.mode === 'transfer_only';

        let effectiveAmount = tx.amount;
        let effectiveUnitPrice = baseUnitPrice;
        let estimatedFromPrice = false;
        let manualTransferApplied = false;

        if (useManualTransferCost) {
          const totalTransferShares = emptyTransferSharesBySymbol.get(pos.symbol) || adjustedShares;
          const shareRatio = totalTransferShares > 0 ? adjustedShares / totalTransferShares : 1;
          effectiveAmount = adj.amountEur * shareRatio;
          effectiveUnitPrice = adjustedShares > 0 ? effectiveAmount / adjustedShares : 0;
          manualTransferApplied = true;
          pos.transferAdjustmentApplied = true;
        } else if (isEmptyAmountTransfer && baseUnitPrice > 0) {
          effectiveAmount = adjustedShares * baseUnitPrice;
          estimatedFromPrice = true;
        }

        if (adjustedShares > EPS) {
          pos.lots.push({
            shares: adjustedShares,
            unitCost: effectiveAmount / adjustedShares,
            cost: effectiveAmount,
            source: tx.type
          });
        }
        syncPosFromLots(pos);

        if (inPeriod) {
          buyCount += 1;
          totalInvested += effectiveAmount;
          pos.hadActivityInPeriod = true;
          pos.boughtShares += adjustedShares;
          pos.grossInvested += effectiveAmount;
          pos.fees += tx.fee || 0;
          pos.buyCount += 1;
          pos.operationCount += 1;

          if (isEmptyAmountTransfer) {
            pos.emptyTransferCount = (pos.emptyTransferCount || 0) + 1;
            pos.emptyTransferShares = (pos.emptyTransferShares || 0) + adjustedShares;
            pos.emptyTransferDefaultCost = (pos.emptyTransferDefaultCost || 0) + (baseUnitPrice > 0 ? adjustedShares * baseUnitPrice : 0);
          }

          pos.breakdown.push({
            date: tx.date,
            isoDate: tx.isoDate,
            year: tx.year,
            type: tx.type,
            transactionId: tx.transactionId || tx.dedupKey || '—',
            rawShares: tx.shares,
            splitFactor: factor,
            appliedShares: roundTo(adjustedShares, 8),
            runningShares: roundTo(pos.shares, 8),
            price: roundTo(effectiveUnitPrice, 4),
            rawAmount: tx.amount,
            effectiveAmount: roundTo(effectiveAmount, 2),
            estimatedFromPrice,
            manualTransferApplied
          });
        }
      } else if (tx.type === 'BENEFITS_SAVEBACK' || tx.type === 'STOCKPERK') {
        if (tx.shares > 0 && (tx.symbol || tx.name)) {
          const pos = getOrCreatePos(tx);
          const { factor, rules } = getApplicableSplits(tx, stockSplits);
          if (inPeriod) rules.forEach((r) => pos.appliedSplitsMap.set(r.id, r));

          const adjustedShares = tx.shares * factor;
          const baseUnitPrice = tx.price > 0
            ? tx.price / factor
            : (adjustedShares > 0 ? tx.amount / adjustedShares : 0);
          const perkValueAmount = tx.amount > 0
            ? tx.amount
            : (baseUnitPrice > 0 ? adjustedShares * baseUnitPrice : 0);

          const countedAsInvested = includePerksAsInvested;
          const effectiveAmount = countedAsInvested ? perkValueAmount : 0;

          if (adjustedShares > EPS) {
            pos.lots.push({
              shares: adjustedShares,
              unitCost: effectiveAmount / adjustedShares,
              cost: effectiveAmount,
              source: tx.type
            });
          }
          syncPosFromLots(pos);

          if (inPeriod) {
            if (countedAsInvested) {
              totalInvested += effectiveAmount;
            }
            pos.hadActivityInPeriod = true;
            pos.boughtShares += adjustedShares;
            pos.perkShares += adjustedShares;
            pos.perkCount += 1;
            pos.perkAmount += perkValueAmount;
            pos.grossInvested += effectiveAmount;
            pos.fees += tx.fee || 0;
            pos.operationCount += 1;
            pos.breakdown.push({
              date: tx.date,
              isoDate: tx.isoDate,
              year: tx.year,
              type: tx.type,
              transactionId: tx.transactionId || tx.dedupKey || '—',
              rawShares: tx.shares,
              splitFactor: factor,
              appliedShares: roundTo(adjustedShares, 8),
              runningShares: roundTo(pos.shares, 8),
              price: roundTo(baseUnitPrice, 4),
              rawAmount: tx.amount,
              effectiveAmount: roundTo(effectiveAmount, 2),
              perkValueAmount: roundTo(perkValueAmount, 2),
              countedAsInvested,
              estimatedFromPrice: false,
              manualTransferApplied: false
            });
          }
        }
      } else if (tx.type === 'SELL' || tx.type === 'TRANSFER_OUT') {
        const isSale = tx.type === 'SELL';
        const pos = getOrCreatePos(tx);
        const { factor, rules } = getApplicableSplits(tx, stockSplits);
        if (inPeriod) rules.forEach((r) => pos.appliedSplitsMap.set(r.id, r));

        const adjustedSoldShares = tx.shares * factor;
        const availableShares = pos.shares;
        const isImpossible = adjustedSoldShares > availableShares + EPS;
        const sharesToConsume = isImpossible ? availableShares : adjustedSoldShares;

        if (isImpossible && inPeriod) {
          pos.hasSellError = true;
          sellErrors.push({
            symbol: pos.symbol,
            name: pos.name,
            date: tx.isoDate || tx.date,
            type: tx.type,
            soldShares: roundTo(adjustedSoldShares, 8),
            availableShares: roundTo(availableShares, 8),
            deficitShares: roundTo(adjustedSoldShares - availableShares, 8)
          });
        }

        // Consumo estricto de lotes FIFO (primero el lote más antiguo)
        let remainingToSell = sharesToConsume;
        let consumedCost = 0;
        while (remainingToSell > EPS && pos.lots.length > 0) {
          const lot = pos.lots[0];
          if (lot.shares <= remainingToSell + EPS) {
            consumedCost += lot.cost;
            remainingToSell = Math.max(0, remainingToSell - lot.shares);
            pos.lots.shift();
          } else {
            const ratio = remainingToSell / lot.shares;
            const partCost = lot.cost * ratio;
            consumedCost += partCost;
            lot.shares -= remainingToSell;
            lot.cost -= partCost;
            remainingToSell = 0;
          }
        }
        syncPosFromLots(pos);

        if (inPeriod) {
          pos.hadActivityInPeriod = true;
          pos.soldShares += sharesToConsume;
          pos.fees += tx.fee || 0;
          pos.sellCount += 1;
          pos.operationCount += 1;

          let tradeRealizedPnL = null;
          if (isSale) {
            sellCount += 1;
            totalSold += tx.amount;
            totalSellFees += tx.fee || 0;
            pos.grossSold += tx.amount;

            const matchedProceeds = isImpossible && adjustedSoldShares > 0
              ? tx.amount * (sharesToConsume / adjustedSoldShares)
              : tx.amount;
            tradeRealizedPnL = matchedProceeds - consumedCost;
            pos.realizedPnL += tradeRealizedPnL;
            totalRealizedPnL += tradeRealizedPnL;
          }

          pos.breakdown.push({
            date: tx.date,
            isoDate: tx.isoDate,
            year: tx.year,
            type: tx.type,
            transactionId: tx.transactionId || tx.dedupKey || '—',
            rawShares: tx.shares,
            splitFactor: factor,
            appliedShares: roundTo(-adjustedSoldShares, 8),
            runningShares: roundTo(pos.shares, 8),
            price: roundTo(tx.price > 0 ? tx.price / factor : 0, 4),
            rawAmount: tx.amount,
            effectiveAmount: roundTo(tx.amount, 2),
            consumedFifoCost: roundTo(consumedCost, 2),
            realizedPnL: tradeRealizedPnL !== null ? roundTo(tradeRealizedPnL, 2) : null,
            sellError: isImpossible,
            estimatedFromPrice: false,
            manualTransferApplied: false
          });
        }
      } else if (tx.type === 'DIVIDEND') {
        if (inPeriod) {
          dividendCount += 1;
          totalDividends += tx.amount;
          totalDividendTax += tx.tax || 0;

          if (tx.symbol) {
            const pos = getOrCreatePos(tx);
            pos.dividends += tx.amount;
            pos.fees += tx.fee || 0;
            pos.operationCount += 1;
          }
        }
      } else if (tx.type === 'INTEREST_PAYMENT') {
        if (inPeriod) {
          interestCount += 1;
          totalInterest += tx.amount;
        }
      }
    }

    // Posiciones abiertas únicamente (las vendidas totalmente desaparecen tras quedar en 0 participaciones)
    const allTrackedPositions = Array.from(positionsMap.values());
    const openPositionsRaw = allTrackedPositions.filter(
      (p) => p.shares > EPS && (isAllYears || p.hadActivityInPeriod)
    );

    // Primera pasada: aplicar ajustes manuales de tipo 'total_invested' y valorar cada posición abierta
    let totalMarketValue = 0;
    let valuedCostBasis = 0;
    let pricedPositionsCount = 0;
    let activeSharesPositionsCount = 0;
    let totalInvestedAdjustmentDelta = 0;

    const prelimPositions = openPositionsRaw.map((p) => {
      // Coste y precio medio calculados estrictamente sobre los lotes FIFO abiertos restantes
      const baseInvested = p.costBasis;
      const baseAvgBuyPrice = p.shares > EPS ? p.costBasis / p.shares : 0;

      const adj = costAdjustments[p.symbol] || null;
      let invested = baseInvested;
      let avgBuyPrice = baseAvgBuyPrice;
      let costAdjustmentApplied = Boolean(p.transferAdjustmentApplied);

      if (adj && adj.mode === 'total_invested') {
        invested = adj.amountEur;
        avgBuyPrice = p.shares > EPS ? adj.amountEur / p.shares : 0;
        totalInvestedAdjustmentDelta += invested - baseInvested;
        costAdjustmentApplied = true;
      }

      const priceInfo = resolveAssetPrice(p.symbol, marketPrices, manualPrices);
      const currentPrice = priceInfo.currentPrice;

      let marketValue = null;
      let unrealizedPnL = null;
      let unrealizedPnLPct = null;

      if (p.shares > EPS) {
        activeSharesPositionsCount += 1;
      }

      if (currentPrice !== null && p.shares > EPS) {
        marketValue = roundTo(p.shares * currentPrice, 2);
        unrealizedPnL = roundTo(marketValue - invested, 2);
        unrealizedPnLPct = invested > 0 ? roundTo((unrealizedPnL / invested) * 100, 2) : null;

        totalMarketValue += marketValue;
        valuedCostBasis += invested;
        pricedPositionsCount += 1;
      }

      const appliedSplits = Array.from(p.appliedSplitsMap.values());
      const combinedSplitFactor = appliedSplits.reduce((acc, r) => acc * r.factor, 1);

      return {
        symbol: p.symbol,
        name: p.name,
        ticker: priceInfo.ticker,
        assetClass: p.assetClass,
        shares: roundTo(p.shares, 8),
        boughtShares: roundTo(p.boughtShares, 8),
        soldShares: roundTo(p.soldShares, 8),
        avgBuyPrice: roundTo(avgBuyPrice, 4),
        invested: roundTo(invested, 2),
        originalInvested: roundTo(baseInvested, 2),
        grossInvested: roundTo(p.grossInvested, 2),
        grossSold: roundTo(p.grossSold, 2),
        realizedPnL: roundTo(p.realizedPnL, 2),
        fees: roundTo(p.fees, 2),
        dividends: roundTo(p.dividends, 2),
        currentPrice,
        priceSource: priceInfo.priceSource,
        filePrice: priceInfo.filePrice,
        priceDate: priceInfo.priceDate,
        marketValue,
        unrealizedPnL,
        unrealizedPnLPct,
        appliedSplits,
        combinedSplitFactor: roundTo(combinedSplitFactor, 4),
        costAdjustment: adj,
        costAdjustmentApplied,
        emptyTransferCount: p.emptyTransferCount || 0,
        emptyTransferShares: roundTo(p.emptyTransferShares || 0, 8),
        emptyTransferDefaultCost: roundTo(p.emptyTransferDefaultCost || 0, 2),
        buyCount: p.buyCount,
        sellCount: p.sellCount,
        perkCount: p.perkCount || 0,
        perkShares: roundTo(p.perkShares || 0, 8),
        perkAmount: roundTo(p.perkAmount || 0, 2),
        operationCount: p.operationCount,
        hasSellError: p.hasSellError,
        breakdown: p.breakdown
      };
    });

    totalInvested = Math.max(0, totalInvested + totalInvestedAdjustmentDelta);

    const adjustedTotalPositionInvested = prelimPositions.reduce((acc, p) => acc + p.invested, 0);

    // Segunda pasada: calcular pesos por capital invertido y por valor actual (con fallback a invertido si falta precio)
    const hasAnyMarketPrice = pricedPositionsCount > 0;
    const totalValuationBase = prelimPositions.reduce(
      (acc, p) => acc + (p.marketValue !== null ? p.marketValue : p.invested),
      0
    );

    const positions = prelimPositions.map((p) => {
      const weightInvested = adjustedTotalPositionInvested > 0
        ? roundTo((p.invested / adjustedTotalPositionInvested) * 100, 2)
        : 0;
      const valBase = p.marketValue !== null ? p.marketValue : p.invested;
      const weightMarket = totalValuationBase > 0
        ? roundTo((valBase / totalValuationBase) * 100, 2)
        : 0;

      return {
        ...p,
        weightInvested,
        weightMarket,
        weight: hasAnyMarketPrice ? weightMarket : weightInvested
      };
    });

    positions.sort((a, b) => {
      const va = a.marketValue !== null ? a.marketValue : a.invested;
      const vb = b.marketValue !== null ? b.marketValue : b.invested;
      return vb - va;
    });

    // Distribución por clase de activo (STOCK vs FUND vs CRYPTO...)
    const classTotalsMap = new Map();
    for (const pos of positions) {
      if (pos.invested <= 0) continue;
      const cls = pos.assetClass || 'OTHER';
      classTotalsMap.set(cls, (classTotalsMap.get(cls) || 0) + pos.invested);
    }

    const totalClassAmount = Array.from(classTotalsMap.values()).reduce((a, b) => a + b, 0);
    const assetClassDistribution = Array.from(classTotalsMap.entries())
      .map(([assetClass, amount]) => {
        const meta = getAssetClassMeta(assetClass);
        return {
          assetClass,
          label: meta.label,
          shortLabel: meta.shortLabel,
          color: meta.color,
          amount: roundTo(amount, 2),
          percentage: totalClassAmount > 0 ? roundTo((amount / totalClassAmount) * 100, 2) : 0
        };
      })
      .sort((a, b) => b.amount - a.amount);

    const timeSeries = isAllYears
      ? buildYearlySeries(chronologicalPeriodTxs, includePerksAsInvested)
      : buildMonthlySeries(chronologicalPeriodTxs, yearNum, includePerksAsInvested);

    const totalUnrealizedPnL = hasAnyMarketPrice
      ? roundTo(totalMarketValue - valuedCostBasis, 2)
      : null;
    const totalUnrealizedPnLPct = hasAnyMarketPrice && valuedCostBasis > 0
      ? roundTo((totalUnrealizedPnL / valuedCostBasis) * 100, 2)
      : null;

    // Calcular TIR anualizada real (XIRR) sobre los flujos reales de caja del periodo
    const unpricedOpenInvested = positions
      .filter((p) => p.shares > EPS && p.marketValue === null)
      .reduce((acc, p) => acc + p.invested, 0);
    const terminalPortfolioValue = hasAnyMarketPrice
      ? totalMarketValue + unpricedOpenInvested
      : 0;
    const xirr = computePortfolioXIRR(
      chronologicalPeriodTxs,
      positions,
      terminalPortfolioValue,
      { includePerksAsInvested, costAdjustments, stockSplits }
    );

    const kpis = {
      totalInvested: roundTo(totalInvested, 2),
      totalSold: roundTo(totalSold, 2),
      netInvested: roundTo(totalInvested - totalSold, 2),
      totalRealizedPnL: sellCount > 0 ? roundTo(totalRealizedPnL, 2) : null,
      totalSellFees: roundTo(totalSellFees, 2),
      totalFees: roundTo(totalFees, 2),
      feeRatioPct: totalInvested > 0 ? roundTo((totalFees / totalInvested) * 100, 2) : 0,
      totalDividends: roundTo(totalDividends, 2),
      totalDividendTax: roundTo(totalDividendTax, 2),
      totalInterest: roundTo(totalInterest, 2),
      assetCount: positions.length,
      operationCount: visibleTransactions.length,
      buyCount,
      sellCount,
      dividendCount,
      interestCount,
      // Valoración actual, rentabilidad no realizada y XIRR anualizada
      hasAnyMarketPrice,
      totalMarketValue: hasAnyMarketPrice ? roundTo(totalMarketValue, 2) : null,
      valuedCostBasis: roundTo(valuedCostBasis, 2),
      totalUnrealizedPnL,
      totalUnrealizedPnLPct,
      xirr,
      pricedPositionsCount,
      activeSharesPositionsCount,
      missingPriceCount: Math.max(0, activeSharesPositionsCount - pricedPositionsCount)
    };

    return {
      isAllYears,
      selectedYear: isAllYears ? 'ALL' : yearNum,
      includeInterest,
      includePerksAsInvested,
      kpis,
      positions,
      assetClassDistribution,
      timeSeries,
      transactions: visibleTransactions,
      perksSummary,
      sellErrors
    };
  }

  function buildYearlySeries(chronologicalTxs, includePerksAsInvested) {
    const yearMap = new Map();
    for (const tx of chronologicalTxs) {
      if (!Number.isInteger(tx.year)) continue;
      if (!yearMap.has(tx.year)) {
        yearMap.set(tx.year, { invested: 0, sold: 0, dividends: 0 });
      }
      const bucket = yearMap.get(tx.year);
      if (tx.type === 'BUY' || tx.type === 'TRANSFER_IN') {
        const effAmt = tx.amount > 0 ? tx.amount : (tx.shares > 0 && tx.price > 0 ? tx.shares * tx.price : 0);
        bucket.invested += effAmt;
      } else if (includePerksAsInvested && (tx.type === 'BENEFITS_SAVEBACK' || tx.type === 'STOCKPERK')) {
        const effAmt = tx.amount > 0 ? tx.amount : (tx.shares > 0 && tx.price > 0 ? tx.shares * tx.price : 0);
        bucket.invested += effAmt;
      } else if (tx.type === 'SELL') bucket.sold += tx.amount;
      else if (tx.type === 'DIVIDEND') bucket.dividends += tx.amount;
    }

    const sortedYears = Array.from(yearMap.keys()).sort((a, b) => a - b);
    const labels = [];
    const periodInvested = [];
    const cumulativeInvested = [];
    const dividends = [];

    let running = 0;
    for (const y of sortedYears) {
      const b = yearMap.get(y);
      running += b.invested;
      labels.push(String(y));
      periodInvested.push(roundTo(b.invested, 2));
      cumulativeInvested.push(roundTo(running, 2));
      dividends.push(roundTo(b.dividends, 2));
    }

    return {
      mode: 'yearly',
      labels,
      periodInvested,
      cumulativeInvested,
      dividends
    };
  }

  function buildMonthlySeries(chronologicalTxs, yearNum, includePerksAsInvested) {
    const monthlyInvested = new Array(12).fill(0);
    const monthlyDividends = new Array(12).fill(0);

    for (const tx of chronologicalTxs) {
      if (tx.year !== yearNum) continue;
      const m = tx.month;
      if (m < 0 || m > 11) continue;
      if (tx.type === 'BUY' || tx.type === 'TRANSFER_IN') {
        const effAmt = tx.amount > 0 ? tx.amount : (tx.shares > 0 && tx.price > 0 ? tx.shares * tx.price : 0);
        monthlyInvested[m] += effAmt;
      } else if (includePerksAsInvested && (tx.type === 'BENEFITS_SAVEBACK' || tx.type === 'STOCKPERK')) {
        const effAmt = tx.amount > 0 ? tx.amount : (tx.shares > 0 && tx.price > 0 ? tx.shares * tx.price : 0);
        monthlyInvested[m] += effAmt;
      } else if (tx.type === 'DIVIDEND') monthlyDividends[m] += tx.amount;
    }

    const periodInvested = [];
    const cumulativeInvested = [];
    const dividends = [];
    let running = 0;

    for (let m = 0; m < 12; m += 1) {
      const val = monthlyInvested[m];
      running += val;
      periodInvested.push(roundTo(val, 2));
      cumulativeInvested.push(roundTo(running, 2));
      dividends.push(roundTo(monthlyDividends[m], 2));
    }

    return {
      mode: 'monthly',
      year: yearNum,
      labels: MONTH_LABELS_ES,
      periodInvested,
      cumulativeInvested,
      dividends
    };
  }

  // =========================================================================
  // 2. Rentabilidad anualizada real (XIRR / TIR) — Newton-Raphson + Bisección
  // =========================================================================
  function computeXIRR(cashflows) {
    if (!Array.isArray(cashflows) || cashflows.length < 2) {
      return { ratePct: null, spanDays: 0, hasSixMonths: false, reason: 'insufficient_flows' };
    }

    const valid = cashflows
      .filter((cf) => cf && Number.isFinite(cf.timestamp) && Number.isFinite(cf.amount) && Math.abs(cf.amount) > 1e-6)
      .sort((a, b) => a.timestamp - b.timestamp);

    const hasNeg = valid.some((cf) => cf.amount < 0);
    const hasPos = valid.some((cf) => cf.amount > 0);
    if (!hasNeg || !hasPos) {
      return { ratePct: null, spanDays: 0, hasSixMonths: false, reason: 'one_sided_flows' };
    }

    const t0 = valid[0].timestamp;
    const tLast = valid[valid.length - 1].timestamp;
    const spanDays = Math.round((tLast - t0) / 86400000);
    const hasSixMonths = spanDays >= 180;

    if (spanDays < 30) {
      return { ratePct: null, spanDays, hasSixMonths: false, reason: 'short_history' };
    }

    const yearMs = 365.25 * 86400000;
    const flows = valid.map((cf) => ({
      amount: cf.amount,
      years: (cf.timestamp - t0) / yearMs
    }));

    function npv(r) {
      let sum = 0;
      const base = 1 + r;
      if (base <= 0) return NaN;
      for (const f of flows) {
        sum += f.amount / Math.pow(base, f.years);
      }
      return sum;
    }

    function dnpv(r) {
      let sum = 0;
      const base = 1 + r;
      if (base <= 0) return NaN;
      for (const f of flows) {
        if (f.years === 0) continue;
        sum += (-f.years * f.amount) / Math.pow(base, f.years + 1);
      }
      return sum;
    }

    // 1. Intento principal: Newton-Raphson
    let rate = 0.1;
    let converged = false;
    for (let iter = 0; iter < 60; iter += 1) {
      const val = npv(rate);
      const deriv = dnpv(rate);
      if (!Number.isFinite(val) || !Number.isFinite(deriv) || Math.abs(deriv) < 1e-12) {
        break;
      }
      const next = rate - val / deriv;
      if (!Number.isFinite(next) || next <= -0.9999 || next > 50) {
        break;
      }
      if (Math.abs(next - rate) < 1e-7 && Math.abs(npv(next)) < 1e-4) {
        rate = next;
        converged = true;
        break;
      }
      rate = next;
    }

    // 2. Fallback robusto: búsqueda de intervalo + bisección
    if (!converged) {
      const grid = [-0.99, -0.9, -0.75, -0.5, -0.25, -0.1, 0, 0.05, 0.15, 0.3, 0.6, 1.0, 2.0, 5.0, 10.0, 25.0];
      let low = null;
      let high = null;
      for (let i = 0; i < grid.length - 1; i += 1) {
        const a = grid[i];
        const b = grid[i + 1];
        const fa = npv(a);
        const fb = npv(b);
        if (!Number.isFinite(fa) || !Number.isFinite(fb)) continue;
        if (Math.abs(fa) < 1e-6) {
          rate = a;
          converged = true;
          break;
        }
        if (fa * fb <= 0) {
          low = a;
          high = b;
          break;
        }
      }

      if (!converged && low !== null && high !== null) {
        let fLow = npv(low);
        for (let iter = 0; iter < 80; iter += 1) {
          const mid = (low + high) / 2;
          const fMid = npv(mid);
          if (!Number.isFinite(fMid)) break;
          if (Math.abs(fMid) < 1e-6 || (high - low) < 1e-7) {
            rate = mid;
            converged = true;
            break;
          }
          if (fLow * fMid <= 0) {
            high = mid;
          } else {
            low = mid;
            fLow = fMid;
          }
        }
      }
    }

    if (!converged || !Number.isFinite(rate)) {
      return { ratePct: null, spanDays, hasSixMonths, reason: 'no_convergence' };
    }

    return {
      ratePct: roundTo(rate * 100, 2),
      spanDays,
      hasSixMonths,
      reason: 'ok'
    };
  }

  function computePortfolioXIRR(chronologicalPeriodTxs, positions, terminalPortfolioValue, opts) {
    const includePerksAsInvested = Boolean(opts && opts.includePerksAsInvested);
    const costAdjustments = (opts && opts.costAdjustments) || {};
    const stockSplits = (opts && opts.stockSplits) || [];

    // Precalcular shares de transferencia sin amount por símbolo
    const emptyTransferShares = new Map();
    for (const tx of chronologicalPeriodTxs) {
      if ((tx.type === 'BUY' || tx.type === 'TRANSFER_IN') && tx.amount === 0 && tx.shares > 0) {
        const key = tx.symbol || tx.name;
        const { factor } = getApplicableSplits(tx, stockSplits);
        emptyTransferShares.set(key, (emptyTransferShares.get(key) || 0) + tx.shares * factor);
      }
    }

    // Factor de escala si un activo tiene ajuste manual de tipo 'total_invested'
    const totalAdjScaleBySymbol = new Map();
    for (const pos of positions) {
      if (pos.costAdjustment && pos.costAdjustment.mode === 'total_invested' && pos.originalInvested > 0) {
        totalAdjScaleBySymbol.set(pos.symbol, pos.invested / pos.originalInvested);
      }
    }

    const flows = [];
    for (const tx of chronologicalPeriodTxs) {
      if (!Number.isFinite(tx.timestamp)) continue;

      if (tx.type === 'BUY' || tx.type === 'TRANSFER_IN') {
        const { factor } = getApplicableSplits(tx, stockSplits);
        const adjShares = tx.shares * factor;
        const basePrice = tx.price > 0 ? tx.price / factor : 0;
        const isEmptyTransfer = tx.amount === 0 && adjShares > 0;
        const adj = costAdjustments[tx.symbol] || null;

        let outflow = tx.amount;
        if (isEmptyTransfer && adj && adj.mode === 'transfer_only') {
          const totalTr = emptyTransferShares.get(tx.symbol) || adjShares;
          outflow = adj.amountEur * (totalTr > 0 ? adjShares / totalTr : 1);
        } else if (isEmptyTransfer && basePrice > 0) {
          outflow = adjShares * basePrice;
        }

        if (totalAdjScaleBySymbol.has(tx.symbol)) {
          outflow *= totalAdjScaleBySymbol.get(tx.symbol);
        }

        if (outflow > 0) {
          flows.push({ timestamp: tx.timestamp, amount: -outflow });
        }
      } else if (includePerksAsInvested && (tx.type === 'BENEFITS_SAVEBACK' || tx.type === 'STOCKPERK')) {
        const amt = tx.amount > 0 ? tx.amount : (tx.shares > 0 && tx.price > 0 ? tx.shares * tx.price : 0);
        if (amt > 0) {
          flows.push({ timestamp: tx.timestamp, amount: -amt });
        }
      } else if (tx.type === 'SELL' && tx.amount > 0) {
        flows.push({ timestamp: tx.timestamp, amount: tx.amount });
      } else if (tx.type === 'DIVIDEND' && tx.amount > 0) {
        flows.push({ timestamp: tx.timestamp, amount: tx.amount });
      }
    }

    if (terminalPortfolioValue > 0) {
      const lastTxTs = flows.length > 0 ? Math.max(...flows.map((f) => f.timestamp)) : Date.now();
      flows.push({ timestamp: Math.max(Date.now(), lastTxTs), amount: terminalPortfolioValue });
    }

    return computeXIRR(flows);
  }

  // =========================================================================
  // 3. Resumen fiscal anual / IRPF (Ventas cerradas FIFO + Ingresos pasivos)
  // =========================================================================
  function computeFiscalReport(allTransactions, fiscalYear, options) {
    const opts = options || {};
    const includePerksAsInvested = Boolean(opts.includePerksAsInvested);
    const costAdjustments = opts.costAdjustments || {};
    const marketPrices = opts.marketPrices || {};
    const stockSplits = mergeAutomaticAndManualSplits(
      opts.stockSplits,
      marketPrices,
      opts.embeddedPreciosData
    );

    const EPS = 1e-8;
    const isAll = fiscalYear === 'ALL' || !fiscalYear;
    const yearNum = isAll ? null : Number(fiscalYear);

    const deduped = [];
    const seen = new Set();
    for (const tx of allTransactions || []) {
      if (tx.dedupKey) {
        if (seen.has(tx.dedupKey)) continue;
        seen.add(tx.dedupKey);
      }
      deduped.push(tx);
    }

    const chronological = [...deduped].sort((a, b) => (a.timestamp || 0) - (b.timestamp || 0));

    // Precalcular transferencias sin amount por símbolo
    const emptyTransferShares = new Map();
    for (const tx of chronological) {
      if ((tx.type === 'BUY' || tx.type === 'TRANSFER_IN') && tx.amount === 0 && tx.shares > 0) {
        const key = tx.symbol || tx.name;
        const { factor } = getApplicableSplits(tx, stockSplits);
        emptyTransferShares.set(key, (emptyTransferShares.get(key) || 0) + tx.shares * factor);
      }
    }

    const lotsBySymbol = new Map();
    const closedSales = [];
    const dividendRows = [];
    const interestRows = [];

    for (const tx of chronological) {
      if (!isAll && Number.isInteger(tx.year) && tx.year > yearNum) continue;
      const inTargetYear = isAll || tx.year === yearNum;
      const sym = tx.symbol || tx.name;

      if (tx.type === 'BUY' || tx.type === 'TRANSFER_IN') {
        const { factor } = getApplicableSplits(tx, stockSplits);
        const adjShares = tx.shares * factor;
        if (adjShares <= EPS) continue;

        const basePrice = tx.price > 0 ? tx.price / factor : 0;
        const isEmptyTransfer = tx.amount === 0;
        const adj = costAdjustments[sym] || null;
        let cost = tx.amount;
        if (isEmptyTransfer && adj && adj.mode === 'transfer_only') {
          const totalTr = emptyTransferShares.get(sym) || adjShares;
          cost = adj.amountEur * (totalTr > 0 ? adjShares / totalTr : 1);
        } else if (isEmptyTransfer && basePrice > 0) {
          cost = adjShares * basePrice;
        }

        if (!lotsBySymbol.has(sym)) lotsBySymbol.set(sym, []);
        lotsBySymbol.get(sym).push({
          shares: adjShares,
          cost,
          buyFee: tx.fee || 0,
          buyDate: tx.isoDate || tx.date
        });
      } else if (tx.type === 'BENEFITS_SAVEBACK' || tx.type === 'STOCKPERK') {
        const { factor } = getApplicableSplits(tx, stockSplits);
        const adjShares = tx.shares * factor;
        if (adjShares <= EPS) continue;
        const perkVal = tx.amount > 0 ? tx.amount : (tx.price > 0 ? adjShares * (tx.price / factor) : 0);
        const cost = includePerksAsInvested ? perkVal : 0;
        if (!lotsBySymbol.has(sym)) lotsBySymbol.set(sym, []);
        lotsBySymbol.get(sym).push({
          shares: adjShares,
          cost,
          buyFee: tx.fee || 0,
          buyDate: tx.isoDate || tx.date
        });
      } else if (tx.type === 'SELL' || tx.type === 'TRANSFER_OUT') {
        const { factor } = getApplicableSplits(tx, stockSplits);
        const soldShares = tx.shares * factor;
        if (soldShares <= EPS) continue;

        const lots = lotsBySymbol.get(sym) || [];
        let remaining = soldShares;
        const matchedLots = [];

        while (remaining > EPS && lots.length > 0) {
          const lot = lots[0];
          if (lot.shares <= remaining + EPS) {
            matchedLots.push({
              buyDate: lot.buyDate,
              shares: lot.shares,
              cost: lot.cost,
              buyFee: lot.buyFee
            });
            remaining = Math.max(0, remaining - lot.shares);
            lots.shift();
          } else {
            const ratio = remaining / lot.shares;
            const partCost = lot.cost * ratio;
            const partFee = lot.buyFee * ratio;
            matchedLots.push({
              buyDate: lot.buyDate,
              shares: remaining,
              cost: partCost,
              buyFee: partFee
            });
            lot.shares -= remaining;
            lot.cost -= partCost;
            lot.buyFee -= partFee;
            remaining = 0;
          }
        }

        if (tx.type === 'SELL' && inTargetYear && matchedLots.length > 0) {
          const totalMatchedShares = matchedLots.reduce((a, l) => a + l.shares, 0);
          for (const ml of matchedLots) {
            const shareFraction = soldShares > 0 ? ml.shares / soldShares : 0;
            const grossProceeds = tx.amount * shareFraction;
            const sellFeeShare = (tx.fee || 0) * shareFraction;
            // Criterio IRPF España:
            // Valor de adquisición = importe compra + comisión proporcional de compra
            // Valor de transmisión = importe venta - comisión proporcional de venta
            const acquisitionValue = ml.cost + ml.buyFee;
            const transmissionValue = Math.max(0, grossProceeds - sellFeeShare);
            const resultEur = transmissionValue - acquisitionValue;

            closedSales.push({
              buyDate: ml.buyDate,
              sellDate: tx.isoDate || tx.date,
              year: tx.year,
              symbol: tx.symbol || '—',
              name: tx.name || tx.symbol || 'Activo',
              shares: roundTo(ml.shares, 8),
              acquisitionValue: roundTo(acquisitionValue, 2),
              transmissionValue: roundTo(transmissionValue, 2),
              feesIncluded: roundTo(ml.buyFee + sellFeeShare, 2),
              resultEur: roundTo(resultEur, 2),
              incompleteMatch: totalMatchedShares < soldShares - EPS
            });
          }
        }
      } else if (tx.type === 'DIVIDEND' && inTargetYear) {
        const gross = tx.amount || 0;
        const tax = tx.tax || 0;
        dividendRows.push({
          date: tx.isoDate || tx.date,
          symbol: tx.symbol || '—',
          name: tx.name || 'Dividendo',
          gross: roundTo(gross, 2),
          tax: roundTo(tax, 2),
          net: roundTo(Math.max(0, gross - tax), 2)
        });
      } else if (tx.type === 'INTEREST_PAYMENT' && inTargetYear) {
        const gross = tx.amount || 0;
        const tax = tx.tax || 0;
        interestRows.push({
          date: tx.isoDate || tx.date,
          name: tx.name || 'Intereses de liquidez',
          gross: roundTo(gross, 2),
          tax: roundTo(tax, 2),
          net: roundTo(Math.max(0, gross - tax), 2)
        });
      }
    }

    const totalAcquisition = roundTo(closedSales.reduce((a, r) => a + r.acquisitionValue, 0), 2);
    const totalTransmission = roundTo(closedSales.reduce((a, r) => a + r.transmissionValue, 0), 2);
    const totalCapitalGain = roundTo(closedSales.reduce((a, r) => a + r.resultEur, 0), 2);

    const divGross = roundTo(dividendRows.reduce((a, r) => a + r.gross, 0), 2);
    const divTax = roundTo(dividendRows.reduce((a, r) => a + r.tax, 0), 2);
    const divNet = roundTo(dividendRows.reduce((a, r) => a + r.net, 0), 2);

    const intGross = roundTo(interestRows.reduce((a, r) => a + r.gross, 0), 2);
    const intTax = roundTo(interestRows.reduce((a, r) => a + r.tax, 0), 2);
    const intNet = roundTo(interestRows.reduce((a, r) => a + r.net, 0), 2);

    // Años disponibles con cualquier operación fiscal (ventas, dividendos o intereses)
    const yearsSet = new Set();
    for (const tx of deduped) {
      if (Number.isInteger(tx.year) && (tx.type === 'SELL' || tx.type === 'DIVIDEND' || tx.type === 'INTEREST_PAYMENT' || tx.type === 'BUY')) {
        yearsSet.add(tx.year);
      }
    }

    return {
      fiscalYear: isAll ? 'ALL' : yearNum,
      availableYears: Array.from(yearsSet).sort((a, b) => b - a),
      closedSales: closedSales.reverse(), // más reciente primero
      summary: {
        salesCount: closedSales.length,
        totalAcquisition,
        totalTransmission,
        totalCapitalGain,
        dividends: { count: dividendRows.length, gross: divGross, tax: divTax, net: divNet },
        interest: { count: interestRows.length, gross: intGross, tax: intTax, net: intNet },
        passiveTotalGross: roundTo(divGross + intGross, 2),
        passiveTotalTax: roundTo(divTax + intTax, 2),
        passiveTotalNet: roundTo(divNet + intNet, 2)
      }
    };
  }

  // =========================================================================
  // 4. Rebalanceo objetivo (Target Allocation) — solo nuevas compras sin vender
  // =========================================================================
  function computeRebalancePlan(positions, targetAllocations, contributionEur) {
    const targets = targetAllocations || {};
    const contribution = Math.max(0, Number(contributionEur) || 0);

    const openPositions = (Array.isArray(positions) ? positions : []).filter((p) => p.shares > 1e-8);
    const totalCurrentValue = openPositions.reduce(
      (acc, p) => acc + (p.marketValue !== null ? p.marketValue : p.invested),
      0
    );

    const rows = openPositions.map((p) => {
      const currentValue = p.marketValue !== null ? p.marketValue : p.invested;
      const currentPct = totalCurrentValue > 0 ? (currentValue / totalCurrentValue) * 100 : 0;
      const targetPct = Number(targets[p.symbol] || 0);
      const targetValueCurrent = totalCurrentValue * (targetPct / 100);
      return {
        symbol: p.symbol,
        name: p.name,
        assetClass: p.assetClass,
        currentValue: roundTo(currentValue, 2),
        currentPct: roundTo(currentPct, 2),
        targetPct: roundTo(targetPct, 2),
        deviationPct: roundTo(currentPct - targetPct, 2),
        deviationEur: roundTo(currentValue - targetValueCurrent, 2),
        recommendedBuyEur: 0,
        projectedPctAfterBuy: roundTo(currentPct, 2)
      };
    });

    const totalTargetPct = roundTo(rows.reduce((acc, r) => acc + r.targetPct, 0), 2);
    const isBalancedTargetSum = Math.abs(totalTargetPct - 100) <= 0.05;

    if (contribution > 0 && totalTargetPct > 0) {
      const futureTotal = totalCurrentValue + contribution;
      const deficits = rows.map((r) => {
        const normalizedWeight = r.targetPct / totalTargetPct;
        const idealFuture = futureTotal * normalizedWeight;
        return Math.max(0, idealFuture - r.currentValue);
      });

      const sumDeficits = deficits.reduce((a, b) => a + b, 0);
      rows.forEach((r, idx) => {
        let buy = 0;
        if (sumDeficits > 0) {
          buy = contribution * (deficits[idx] / sumDeficits);
        } else {
          // Si ningún activo tiene déficit (caso raro), repartir según % objetivo
          buy = contribution * (r.targetPct / totalTargetPct);
        }
        r.recommendedBuyEur = roundTo(buy, 2);
        r.projectedPctAfterBuy = futureTotal > 0
          ? roundTo(((r.currentValue + r.recommendedBuyEur) / futureTotal) * 100, 2)
          : 0;
      });
    }

    return {
      totalCurrentValue: roundTo(totalCurrentValue, 2),
      totalTargetPct,
      isBalancedTargetSum,
      contributionEur: roundTo(contribution, 2),
      rows
    };
  }

  // =========================================================================
  // 5. Comparativa mensual de dividendos e intereses entre años (Ene–Dic)
  // =========================================================================
  function computePassiveIncomeComparison(allTransactions) {
    const deduped = [];
    const seen = new Set();
    for (const tx of allTransactions || []) {
      if (tx.dedupKey) {
        if (seen.has(tx.dedupKey)) continue;
        seen.add(tx.dedupKey);
      }
      deduped.push(tx);
    }

    const byYear = new Map();
    for (const tx of deduped) {
      if (tx.type !== 'DIVIDEND' && tx.type !== 'INTEREST_PAYMENT') continue;
      if (!Number.isInteger(tx.year) || tx.month < 0 || tx.month > 11) continue;
      if (!byYear.has(tx.year)) {
        byYear.set(tx.year, {
          year: tx.year,
          dividendsMonthly: new Array(12).fill(0),
          interestMonthly: new Array(12).fill(0),
          totalMonthly: new Array(12).fill(0)
        });
      }
      const b = byYear.get(tx.year);
      if (tx.type === 'DIVIDEND') b.dividendsMonthly[tx.month] += tx.amount;
      else b.interestMonthly[tx.month] += tx.amount;
      b.totalMonthly[tx.month] += tx.amount;
    }

    const now = new Date();
    const currentYear = now.getFullYear();
    const elapsedMonthsThisYear = Math.max(1, now.getMonth() + 1);

    const years = Array.from(byYear.values())
      .sort((a, b) => a.year - b.year)
      .map((b) => {
        const divTotal = roundTo(b.dividendsMonthly.reduce((x, y) => x + y, 0), 2);
        const intTotal = roundTo(b.interestMonthly.reduce((x, y) => x + y, 0), 2);
        const allTotal = roundTo(b.totalMonthly.reduce((x, y) => x + y, 0), 2);
        const divisor = b.year === currentYear ? elapsedMonthsThisYear : 12;
        return {
          year: b.year,
          dividendsMonthly: b.dividendsMonthly.map((v) => roundTo(v, 2)),
          interestMonthly: b.interestMonthly.map((v) => roundTo(v, 2)),
          totalMonthly: b.totalMonthly.map((v) => roundTo(v, 2)),
          dividendsTotal: divTotal,
          interestTotal: intTotal,
          total: allTotal,
          dividendsAvgMonthly: roundTo(divTotal / divisor, 2),
          interestAvgMonthly: roundTo(intTotal / divisor, 2),
          avgMonthly: roundTo(allTotal / divisor, 2),
          monthsDivisor: divisor
        };
      });

    return {
      labels: MONTH_LABELS_ES,
      years
    };
  }

  /**
   * Hook extensible: Calcula desviaciones respecto a objetivos de Asset Allocation por perfil.
   */
  function computeRebalancing(assetClassDistribution, targetAllocation) {
    const targets = targetAllocation || {};
    const total = assetClassDistribution.reduce((acc, item) => acc + item.amount, 0);
    const allClasses = new Set([
      ...assetClassDistribution.map((d) => d.assetClass),
      ...Object.keys(targets)
    ]);

    return Array.from(allClasses).map((cls) => {
      const current = assetClassDistribution.find((d) => d.assetClass === cls);
      const currentAmount = current ? current.amount : 0;
      const currentPct = total > 0 ? (currentAmount / total) * 100 : 0;
      const targetPct = Number(targets[cls] || 0);
      const targetAmount = (targetPct / 100) * total;
      return {
        assetClass: cls,
        currentPct: roundTo(currentPct, 2),
        targetPct: roundTo(targetPct, 2),
        diffPct: roundTo(currentPct - targetPct, 2),
        rebalanceDeltaEur: roundTo(targetAmount - currentAmount, 2)
      };
    });
  }

  function shiftIsoDateDays(isoDate, deltaDays) {
    const m = String(isoDate || '').match(/^(\d{4})-(\d{2})-(\d{2})$/);
    if (!m) return isoDate;
    const dt = new Date(Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3])));
    dt.setUTCDate(dt.getUTCDate() + deltaDays);
    const y = dt.getUTCFullYear();
    const mo = String(dt.getUTCMonth() + 1).padStart(2, '0');
    const d = String(dt.getUTCDate()).padStart(2, '0');
    return `${y}-${mo}-${d}`;
  }

  function formatIsoDateEs(isoDate) {
    const m = String(isoDate || '').match(/^(\d{4})-(\d{2})-(\d{2})$/);
    if (!m) return String(isoDate || '');
    return `${m[3]}/${m[2]}/${m[1]}`;
  }

  function formatShortDateEs(isoDate, includeYear) {
    const m = String(isoDate || '').match(/^(\d{4})-(\d{2})-(\d{2})$/);
    if (!m) return String(isoDate || '');
    const monthName = MONTH_LABELS_ES[Number(m[2]) - 1] || m[2];
    const day = Number(m[3]);
    return includeYear ? `${day} ${monthName} ${m[1].slice(2)}` : `${day} ${monthName}`;
  }

  function getPriceAtOrBefore(sortedEntries, targetDate) {
    if (!sortedEntries || sortedEntries.length === 0) return null;
    let lo = 0;
    let hi = sortedEntries.length - 1;
    let best = -1;
    while (lo <= hi) {
      const mid = (lo + hi) >> 1;
      if (sortedEntries[mid][0] <= targetDate) {
        best = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return best >= 0 ? sortedEntries[best][1] : null;
  }

  function getPriceStrictlyBefore(sortedEntries, targetDate) {
    if (!sortedEntries || sortedEntries.length === 0) return null;
    let lo = 0;
    let hi = sortedEntries.length - 1;
    let best = -1;
    while (lo <= hi) {
      const mid = (lo + hi) >> 1;
      if (sortedEntries[mid][0] < targetDate) {
        best = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return best >= 0 ? sortedEntries[best][1] : null;
  }

  function getSortedMapEntries(rawMap) {
    if (!rawMap || typeof rawMap !== 'object') return [];
    const entries = [];
    for (const [k, v] of Object.entries(rawMap)) {
      const num = Number(v);
      if (k && Number.isFinite(num) && num > 0) {
        entries.push([String(k).trim(), num]);
      }
    }
    entries.sort((a, b) => a[0].localeCompare(b[0]));
    return entries;
  }

  const HERO_RANGE_META = {
    '1D': { label: 'Último día', isIntraday: true },
    '1S': { label: 'Última semana', isIntraday: false },
    '1M': { label: 'Último mes', isIntraday: false },
    'YTD': { label: 'Este año (YTD)', isIntraday: false },
    '1A': { label: 'Último año', isIntraday: false },
    'ALL': { label: 'Desde el inicio', isIntraday: false }
  };

  /**
   * Calcula la serie temporal minimalista del valor de mercado y capital invertido de la cartera
   * estilo Trade Republic para los rangos: 1D | 1S | 1M | YTD | 1A | ALL.
   *
   * - Calcula día a día tanto el valor de la cartera como el capital invertido acumulado (FIFO),
   *   respetando ajustes manuales de coste (transfer_only y total_invested), splits automáticos/manuales
   *   y la opción de Saveback/Stockperk.
   * - La ganancia real del rango descuenta aportaciones:
   *     beneficio = valor_cartera - capital_invertido
   *     ganancia_rango = beneficio_final - beneficio_inicial (en Todo o si el rango empieza antes de la 1ª compra: beneficio_final)
   *     % rango = ganancia_rango / capital_invertido_final
   * - En 1D (intradía sin aportaciones) mantiene valor_final - valor_inicial respecto al inicio de la sesión.
   */
  function computePortfolioEvolutionSeries(allTransactions, rangeKey, options) {
    const opts = options || {};
    const key = HERO_RANGE_META[rangeKey] ? rangeKey : '1M';
    const rangeMeta = HERO_RANGE_META[key];
    const includePerksAsInvested = Boolean(opts.includePerksAsInvested);
    const costAdjustments = opts.costAdjustments || {};
    const marketPrices = opts.marketPrices || {};
    const manualPrices = opts.manualPrices || {};
    const manualStockSplits = Array.isArray(opts.stockSplits) ? opts.stockSplits : [];
    const preciosSource = opts.embeddedPreciosData !== undefined ? opts.embeddedPreciosData : global.PRECIOS_DATA;
    const embeddedActivos = preciosSource && preciosSource.activos ? preciosSource.activos : {};
    const stockSplits = mergeAutomaticAndManualSplits(manualStockSplits, marketPrices, preciosSource);

    const EPS = 1e-8;
    const emptyResult = {
      rangeKey: key,
      rangeLabel: rangeMeta.label,
      isIntraday: rangeMeta.isIntraday,
      points: [],
      startValue: null,
      endValue: null,
      startInvested: null,
      endInvested: null,
      deltaEur: null,
      deltaPct: null,
      referenceValue: null,
      hasHistory: false,
      note: 'Sin datos históricos suficientes para este rango.'
    };

    // 1. Deduplicar transacciones y precalcular transferencias con amount vacío (para transfer_only)
    const seenDedup = new Set();
    const rawEvents = [];
    const allSymbols = new Set();
    const emptyTransferSharesBySymbol = new Map();

    for (const tx of Array.isArray(allTransactions) ? allTransactions : []) {
      if (!tx || !tx.symbol || !tx.isoDate) continue;
      if (tx.dedupKey) {
        if (seenDedup.has(tx.dedupKey)) continue;
        seenDedup.add(tx.dedupKey);
      }

      const rawShares = Math.abs(Number(tx.shares) || 0);
      if (rawShares <= EPS) continue;

      if (
        tx.type !== 'BUY' &&
        tx.type !== 'TRANSFER_IN' &&
        tx.type !== 'BENEFITS_SAVEBACK' &&
        tx.type !== 'STOCKPERK' &&
        tx.type !== 'SELL' &&
        tx.type !== 'TRANSFER_OUT'
      ) {
        continue;
      }

      const sym = String(tx.symbol).trim().toUpperCase();
      const splitInfo = getApplicableSplits(tx, stockSplits);
      const factor = splitInfo.factor || 1;
      const adjustedShares = rawShares * factor;

      if ((tx.type === 'BUY' || tx.type === 'TRANSFER_IN') && (Number(tx.amount) || 0) === 0 && adjustedShares > EPS) {
        emptyTransferSharesBySymbol.set(sym, (emptyTransferSharesBySymbol.get(sym) || 0) + adjustedShares);
      }

      allSymbols.add(sym);
      rawEvents.push({
        tx,
        symbol: sym,
        isoDate: tx.isoDate,
        timestamp: tx.timestamp || 0,
        date: tx.date || tx.isoDate,
        factor,
        adjustedShares
      });
    }

    if (rawEvents.length === 0) {
      return emptyResult;
    }

    // Construir eventos enriquecidos con su importe efectivo exacto (igual que computeDashboardMetrics)
    const events = rawEvents.map((item) => {
      const { tx, symbol, isoDate, timestamp, date, factor, adjustedShares } = item;
      const isBuyLike = tx.type === 'BUY' || tx.type === 'TRANSFER_IN';
      const isPerk = tx.type === 'BENEFITS_SAVEBACK' || tx.type === 'STOCKPERK';
      const isSellLike = tx.type === 'SELL' || tx.type === 'TRANSFER_OUT';

      const txAmount = Math.abs(Number(tx.amount) || 0);
      const rawPrice = Number(tx.price) || 0;
      const baseUnitPrice = rawPrice > 0
        ? rawPrice / factor
        : (adjustedShares > EPS ? txAmount / adjustedShares : 0);

      let effectiveAmount = 0;
      if (isBuyLike) {
        const isEmptyAmountTransfer = txAmount === 0 && adjustedShares > EPS;
        const adj = costAdjustments[symbol] || null;
        if (isEmptyAmountTransfer && adj && adj.mode === 'transfer_only') {
          const totalTransferShares = emptyTransferSharesBySymbol.get(symbol) || adjustedShares;
          const shareRatio = totalTransferShares > EPS ? adjustedShares / totalTransferShares : 1;
          effectiveAmount = adj.amountEur * shareRatio;
        } else if (isEmptyAmountTransfer && baseUnitPrice > 0) {
          effectiveAmount = adjustedShares * baseUnitPrice;
        } else {
          effectiveAmount = txAmount;
        }
      } else if (isPerk) {
        const perkValueAmount = txAmount > 0
          ? txAmount
          : (baseUnitPrice > 0 ? adjustedShares * baseUnitPrice : 0);
        effectiveAmount = includePerksAsInvested ? perkValueAmount : 0;
      }

      return {
        isoDate,
        timestamp,
        date,
        symbol,
        kind: isSellLike ? 'OUT' : 'IN',
        adjustedShares,
        effectiveAmount,
        execPrice: baseUnitPrice > 0 ? baseUnitPrice : (adjustedShares > EPS ? effectiveAmount / adjustedShares : 0)
      };
    });

    events.sort((a, b) => {
      if (a.isoDate !== b.isoDate) return a.isoDate.localeCompare(b.isoDate);
      if (a.kind !== b.kind) return a.kind === 'IN' ? -1 : 1; // entradas antes que salidas el mismo día
      if (a.timestamp !== b.timestamp) return a.timestamp - b.timestamp;
      return String(a.date).localeCompare(String(b.date));
    });

    // Helper FIFO por símbolo para mantener participaciones y coste base exactos en cualquier instante
    function createFifoLedger() {
      const map = new Map();
      return {
        map,
        apply(ev) {
          let state = map.get(ev.symbol);
          if (!state) {
            state = { lots: [], shares: 0, costBasis: 0, lastExecPrice: 0 };
            map.set(ev.symbol, state);
          }
          if (ev.execPrice > 0) state.lastExecPrice = ev.execPrice;

          if (ev.kind === 'IN') {
            if (ev.adjustedShares > EPS) {
              state.lots.push({
                shares: ev.adjustedShares,
                cost: Math.max(0, ev.effectiveAmount)
              });
            }
          } else {
            let remaining = Math.min(ev.adjustedShares, state.shares);
            while (remaining > EPS && state.lots.length > 0) {
              const lot = state.lots[0];
              if (lot.shares <= remaining + EPS) {
                remaining = Math.max(0, remaining - lot.shares);
                state.lots.shift();
              } else {
                const ratio = remaining / lot.shares;
                lot.shares -= remaining;
                lot.cost -= lot.cost * ratio;
                remaining = 0;
              }
            }
          }

          let sh = 0;
          let cost = 0;
          for (const lot of state.lots) {
            sh += lot.shares;
            cost += lot.cost;
          }
          if (sh <= EPS) {
            state.lots = [];
            state.shares = 0;
            state.costBasis = 0;
          } else {
            state.shares = sh;
            state.costBasis = Math.max(0, cost);
          }
        }
      };
    }

    // Pasada completa previa para conocer estado final (necesario para escalar total_invested coherentemente)
    const finalLedger = createFifoLedger();
    for (const ev of events) {
      finalLedger.apply(ev);
    }

    function getAdjustedOpenCost(sym, ledgerState) {
      if (!ledgerState || ledgerState.shares <= EPS) return 0;
      const adj = costAdjustments[sym] || null;
      if (adj && adj.mode === 'total_invested') {
        const finalState = finalLedger.map.get(sym);
        if (finalState && finalState.shares > EPS) {
          if (Math.abs(ledgerState.shares - finalState.shares) <= EPS) {
            return adj.amountEur;
          }
          if (finalState.costBasis > EPS) {
            return ledgerState.costBasis * (adj.amountEur / finalState.costBasis);
          }
          return adj.amountEur * (ledgerState.shares / finalState.shares);
        }
        return adj.amountEur;
      }
      return ledgerState.costBasis;
    }

    // 2. Preparar estructuras de precios históricos (diario + intradía) por símbolo
    const priceInfoBySymbol = new Map();
    for (const sym of allSymbols) {
      const emb = embeddedActivos[sym] || {};
      const mkt = marketPrices[sym] || {};
      const resolved = resolveAssetPrice(sym, marketPrices, manualPrices);
      const dailyEntries = getSortedMapEntries(emb.historico_diario || mkt.historico_diario);
      const intradayEntries = getSortedMapEntries(emb.historico_intradia || mkt.historico_intradia);
      const intradayDate = emb.fecha_intradia || mkt.fecha_intradia || null;

      priceInfoBySymbol.set(sym, {
        resolved,
        dailyEntries,
        intradayEntries,
        intradayDate: intradayDate && /^\d{4}-\d{2}-\d{2}$/.test(String(intradayDate)) ? String(intradayDate) : null
      });
    }

    function buildPointMetrics(keyStr, label, tooltipLabel, value, invested) {
      const v = roundTo(value, 2);
      const inv = roundTo(invested, 2);
      const gain = roundTo(v - inv, 2);
      const gainPct = inv > 0 ? roundTo((gain / inv) * 100, 2) : null;
      return { key: keyStr, label, tooltipLabel, value: v, invested: inv, gain, gainPct };
    }

    // 3. MODO INTRADÍA (1D) — sin aportaciones intradía: variación valor_final - valor_inicial
    if (key === '1D') {
      const openSymbols = [];
      let currentTotalInvested = 0;
      for (const [sym, st] of finalLedger.map.entries()) {
        if (st.shares > EPS) {
          openSymbols.push(sym);
          currentTotalInvested += getAdjustedOpenCost(sym, st);
        }
      }

      if (openSymbols.length === 0) {
        return { ...emptyResult, note: 'No hay posiciones abiertas para mostrar el rango 1D.' };
      }

      let targetIntradayDate = null;
      for (const sym of openSymbols) {
        const info = priceInfoBySymbol.get(sym);
        if (info && info.intradayEntries.length > 0 && info.intradayDate) {
          if (!targetIntradayDate || info.intradayDate > targetIntradayDate) {
            targetIntradayDate = info.intradayDate;
          }
        }
      }

      const timeSet = new Set();
      let activeIntradayCount = 0;
      if (targetIntradayDate) {
        for (const sym of openSymbols) {
          const info = priceInfoBySymbol.get(sym);
          if (info && info.intradayDate === targetIntradayDate && info.intradayEntries.length > 0) {
            activeIntradayCount += 1;
            for (const [hhmm] of info.intradayEntries) {
              timeSet.add(hhmm);
            }
          }
        }
      }

      const sortedTimes = Array.from(timeSet).sort((a, b) => a.localeCompare(b));

      if (sortedTimes.length < 2) {
        let totalNow = 0;
        let totalPrev = 0;
        let latestDay = null;
        for (const sym of openSymbols) {
          const st = finalLedger.map.get(sym);
          const info = priceInfoBySymbol.get(sym);
          const curP = info.resolved.currentPrice !== null
            ? info.resolved.currentPrice
            : (info.dailyEntries.length > 0 ? info.dailyEntries[info.dailyEntries.length - 1][1] : (st.lastExecPrice || 0));
          const prevP = info.resolved.priceSource === 'manual'
            ? curP
            : (info.dailyEntries.length >= 2 ? info.dailyEntries[info.dailyEntries.length - 2][1] : curP);
          if (info.dailyEntries.length > 0) {
            const dLast = info.dailyEntries[info.dailyEntries.length - 1][0];
            if (!latestDay || dLast > latestDay) latestDay = dLast;
          }
          totalNow += st.shares * curP;
          totalPrev += st.shares * prevP;
        }
        const dayStr = latestDay ? formatIsoDateEs(latestDay) : 'Último cierre';
        const pts = [
          buildPointMetrics('open', 'Apertura', `${dayStr} · Cierre anterior`, totalPrev, currentTotalInvested),
          buildPointMetrics('close', 'Actual', `${dayStr} · Último cierre`, totalNow, currentTotalInvested)
        ];
        pts.forEach((pt) => {
          pt.periodGain = roundTo(pt.value - pts[0].value, 2);
        });
        const deltaEur = pts[1].periodGain;
        const deltaPct = pts[0].value > 0 ? roundTo((deltaEur / pts[0].value) * 100, 2) : null;
        return {
          rangeKey: key,
          rangeLabel: rangeMeta.label,
          isIntraday: true,
          points: pts,
          startValue: pts[0].value,
          endValue: pts[1].value,
          startInvested: pts[0].invested,
          endInvested: pts[1].invested,
          deltaEur,
          deltaPct,
          referenceValue: pts[0].value,
          hasHistory: true,
          note: `Sin velas intradía disponibles · Comparativa con último cierre (${dayStr})`
        };
      }

      const points = [];
      const dayFormatted = formatIsoDateEs(targetIntradayDate);

      for (const hhmm of sortedTimes) {
        let total = 0;
        for (const sym of openSymbols) {
          const st = finalLedger.map.get(sym);
          const info = priceInfoBySymbol.get(sym);
          let p = null;

          if (info.resolved.priceSource === 'manual' && info.resolved.currentPrice !== null) {
            p = info.resolved.currentPrice;
          } else if (info.intradayDate === targetIntradayDate && info.intradayEntries.length > 0) {
            p = getPriceAtOrBefore(info.intradayEntries, hhmm);
            if (p === null) {
              p = getPriceStrictlyBefore(info.dailyEntries, targetIntradayDate);
            }
            if (p === null) {
              p = info.intradayEntries[0][1];
            }
          } else {
            p = info.resolved.currentPrice !== null
              ? info.resolved.currentPrice
              : (info.dailyEntries.length > 0 ? info.dailyEntries[info.dailyEntries.length - 1][1] : (st.lastExecPrice || 0));
          }

          if (p !== null && Number.isFinite(p)) {
            total += st.shares * p;
          }
        }

        points.push(buildPointMetrics(hhmm, hhmm, `${dayFormatted} · ${hhmm}`, total, currentTotalInvested));
      }

      const startValue = points[0].value;
      const endValue = points[points.length - 1].value;
      points.forEach((pt) => {
        pt.periodGain = roundTo(pt.value - startValue, 2);
      });
      const deltaEur = points[points.length - 1].periodGain;
      const deltaPct = startValue > 0 ? roundTo((deltaEur / startValue) * 100, 2) : null;
      const closedCount = openSymbols.length - activeIntradayCount;
      const note = closedCount > 0
        ? `Intradía ${dayFormatted} (${sortedTimes[0]}–${sortedTimes[sortedTimes.length - 1]}) · ${closedCount} activo${closedCount === 1 ? '' : 's'} en último cierre`
        : `Intradía ${dayFormatted} (${sortedTimes[0]}–${sortedTimes[sortedTimes.length - 1]})`;

      return {
        rangeKey: key,
        rangeLabel: rangeMeta.label,
        isIntraday: true,
        points,
        startValue,
        endValue,
        startInvested: points[0].invested,
        endInvested: points[points.length - 1].invested,
        deltaEur,
        deltaPct,
        referenceValue: startValue,
        hasHistory: true,
        note
      };
    }

    // 4. MODOS DIARIOS (1S, 1M, YTD, 1A, ALL)
    const firstTxDate = events[0].isoDate;
    let latestDate = events[events.length - 1].isoDate;

    const candidateDateSet = new Set();
    for (const ev of events) {
      candidateDateSet.add(ev.isoDate);
    }

    for (const sym of allSymbols) {
      const info = priceInfoBySymbol.get(sym);
      if (!info) continue;
      for (const [d] of info.dailyEntries) {
        candidateDateSet.add(d);
        if (d > latestDate) latestDate = d;
      }
      if (info.resolved.priceDate && info.resolved.priceDate > latestDate) {
        latestDate = info.resolved.priceDate;
      }
    }
    candidateDateSet.add(latestDate);

    let rangeStartDate = firstTxDate;
    if (key === '1S') {
      rangeStartDate = shiftIsoDateDays(latestDate, -7);
    } else if (key === '1M') {
      rangeStartDate = shiftIsoDateDays(latestDate, -30);
    } else if (key === 'YTD') {
      rangeStartDate = `${latestDate.slice(0, 4)}-01-01`;
    } else if (key === '1A') {
      rangeStartDate = shiftIsoDateDays(latestDate, -365);
    } else {
      rangeStartDate = firstTxDate;
    }

    const startsFromZero = key === 'ALL' || rangeStartDate < firstTxDate;
    const effectiveStart = rangeStartDate < firstTxDate ? firstTxDate : rangeStartDate;
    const timelineDates = Array.from(candidateDateSet)
      .filter((d) => d >= effectiveStart && d <= latestDate)
      .sort((a, b) => a.localeCompare(b));

    if (timelineDates.length === 0) {
      return emptyResult;
    }

    // Barrer cronológicamente manteniendo lotes FIFO exactos (shares + capital invertido)
    const ledger = createFifoLedger();
    let evIdx = 0;

    while (evIdx < events.length && events[evIdx].isoDate < effectiveStart) {
      ledger.apply(events[evIdx]);
      evIdx += 1;
    }

    const includeYearInLabel = key === 'ALL' || key === '1A';
    const points = [];

    for (let i = 0; i < timelineDates.length; i += 1) {
      const d = timelineDates[i];
      const isLastPoint = i === timelineDates.length - 1;

      while (evIdx < events.length && events[evIdx].isoDate <= d) {
        ledger.apply(events[evIdx]);
        evIdx += 1;
      }

      let totalValue = 0;
      let totalInvested = 0;

      for (const [sym, st] of ledger.map.entries()) {
        if (st.shares <= EPS) continue;
        const info = priceInfoBySymbol.get(sym);
        let p = null;

        if (isLastPoint && info.resolved.currentPrice !== null) {
          // Garantizar coincidencia exacta con Patrimonio total actual en el último punto
          p = info.resolved.currentPrice;
        } else if (info.dailyEntries.length > 0) {
          p = getPriceAtOrBefore(info.dailyEntries, d);
          if (p === null) {
            p = st.lastExecPrice || info.dailyEntries[0][1];
          }
        } else if (info.resolved.currentPrice !== null) {
          p = info.resolved.currentPrice;
        } else {
          p = st.lastExecPrice || 0;
        }

        if (p !== null && Number.isFinite(p)) {
          totalValue += isLastPoint ? roundTo(st.shares * p, 2) : (st.shares * p);
        }
        totalInvested += getAdjustedOpenCost(sym, st);
      }

      points.push(
        buildPointMetrics(
          d,
          formatShortDateEs(d, includeYearInLabel),
          formatIsoDateEs(d),
          totalValue,
          totalInvested
        )
      );
    }

    if (points.length === 1) {
      points.push({ ...points[0] });
    }

    const firstPt = points[0];
    const lastPt = points[points.length - 1];
    const startGain = startsFromZero ? 0 : roundTo(firstPt.value - firstPt.invested, 2);
    points.forEach((pt) => {
      pt.periodGain = roundTo((pt.value - pt.invested) - startGain, 2);
    });
    const deltaEur = lastPt.periodGain;
    const deltaPct = lastPt.invested > 0 ? roundTo((deltaEur / lastPt.invested) * 100, 2) : null;

    return {
      rangeKey: key,
      rangeLabel: rangeMeta.label,
      isIntraday: false,
      points,
      startValue: firstPt.value,
      endValue: lastPt.value,
      startInvested: firstPt.invested,
      endInvested: lastPt.invested,
      deltaEur,
      deltaPct,
      referenceValue: null,
      hasHistory: true,
      note: `${formatIsoDateEs(timelineDates[0])} – ${formatIsoDateEs(timelineDates[timelineDates.length - 1])}`
    };
  }

  function roundTo(num, decimals) {
    const factor = Math.pow(10, decimals);
    return Math.round((Number(num) + Number.EPSILON) * factor) / factor;
  }

  TR.Finance = {
    ASSET_CLASS_META,
    getAssetClassMeta,
    getAvailableYears,
    daysBetweenIsoDates,
    mergeAutomaticAndManualSplits,
    getApplicableSplits,
    resolveAssetPrice,
    computeXIRR,
    computeDashboardMetrics,
    computeFiscalReport,
    computeRebalancePlan,
    computePassiveIncomeComparison,
    computePortfolioEvolutionSeries,
    computeRebalancing
  };
})(typeof window !== 'undefined' ? window : globalThis);
