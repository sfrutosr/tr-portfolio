/**
 * storage.js — Persistencia local (localStorage), gestión dinámica de perfiles aislados,
 * cotizaciones (precios.json + manuales), reglas de splits, backups JSON y reseteo seguro.
 */
(function (global) {
  'use strict';

  const TR = (global.TRDashboard = global.TRDashboard || {});

  const STORAGE_KEY = 'tr_portfolio_dashboard_v2';

  const PROFILE_COLORS = [
    '#3b82f6', '#10b981', '#f59e0b', '#8b5cf6',
    '#ec4899', '#06b6d4', '#f97316', '#14b8a6'
  ];

  function createInitialState() {
    return {
      version: 2,
      activeProfileId: null,
      settings: {
        theme: 'dark',
        includeInterest: false,
        includePerksAsInvested: false,
        donutMetric: 'marketValue', // 'marketValue' | 'invested'
        treemapMetric: 'marketValue', // 'marketValue' | 'invested'
        passiveChartMode: 'all', // 'all' | 'dividends' | 'interest'
        heroRange: '1M', // '1D' | '1S' | '1M' | 'YTD' | '1A' | 'ALL'
        heroChartMode: 'performance' // 'performance' | 'value'
      },
      profiles: [],
      transactionsByProfile: {},
      // Compartido entre todos los perfiles:
      marketPricesMeta: {
        ultimaActualizacion: null,
        source: null
      },
      marketPrices: {}, // { [ISIN]: { ticker, precio, moneda } }
      manualPrices: {}, // { [ISIN]: { precio, updatedAt } }
      stockSplits: [],  // [{ id, isin, effectiveDate, factor, note, createdAt }]
      costAdjustmentsByProfile: {}, // { [profileId]: { [ISIN]: { mode, amountEur, note, updatedAt } } }
      // Extensible para futuros objetivos de Asset Allocation:
      targetAllocationsByProfile: {}
    };
  }

  function normalizeProfileName(name) {
    return String(name || '').trim().replace(/\s+/g, ' ');
  }

  function normalizeISIN(isin) {
    return String(isin || '').trim().toUpperCase().replace(/\s+/g, '');
  }

  function isProfileNameDuplicate(state, name, excludeProfileId) {
    const target = normalizeProfileName(name).toLocaleLowerCase('es');
    if (!target) return false;
    return state.profiles.some(
      (p) => p.id !== excludeProfileId && normalizeProfileName(p.name).toLocaleLowerCase('es') === target
    );
  }

  function sanitizeMarketPrices(rawPrices) {
    const out = {};
    if (!rawPrices || typeof rawPrices !== 'object') return out;
    for (const [rawKey, val] of Object.entries(rawPrices)) {
      const isin = normalizeISIN(rawKey);
      if (!isin || !val || typeof val !== 'object') continue;
      const precio = Number(val.precio ?? val.price);
      if (!Number.isFinite(precio) || precio <= 0) continue;

      const rawSplits = Array.isArray(val.splits) ? val.splits : [];
      const splits = rawSplits
        .filter((s) => s && typeof s === 'object')
        .map((s) => ({
          fecha: String(s.fecha || s.effectiveDate || '').trim(),
          factor: Number(s.factor)
        }))
        .filter(
          (s) =>
            /^\d{4}-\d{2}-\d{2}$/.test(s.fecha) &&
            Number.isFinite(s.factor) &&
            s.factor > 0 &&
            s.factor !== 1
        );

      const rawDate = val.fecha_cierre ? String(val.fecha_cierre).trim() : '';
      const fecha_cierre = /^\d{4}-\d{2}-\d{2}$/.test(rawDate) ? rawDate : null;

      out[isin] = {
        ticker: val.ticker ? String(val.ticker).trim() : '',
        precio,
        moneda: val.moneda ? String(val.moneda).trim().toUpperCase() : 'EUR',
        fecha_cierre,
        splits
      };
    }
    return out;
  }

  function sanitizeManualPrices(rawManual) {
    const out = {};
    if (!rawManual || typeof rawManual !== 'object') return out;
    for (const [rawKey, val] of Object.entries(rawManual)) {
      const isin = normalizeISIN(rawKey);
      if (!isin || !val) continue;
      const precio = typeof val === 'number' ? val : Number(val.precio ?? val.price);
      if (!Number.isFinite(precio) || precio <= 0) continue;
      out[isin] = {
        precio,
        updatedAt: (val && val.updatedAt) || new Date().toISOString()
      };
    }
    return out;
  }

  function sanitizeStockSplits(rawSplits) {
    if (!Array.isArray(rawSplits)) return [];
    const seen = new Set();
    const valid = [];
    for (const item of rawSplits) {
      if (!item || typeof item !== 'object') continue;
      const isin = normalizeISIN(item.isin);
      const effectiveDate = String(item.effectiveDate || '').trim();
      const factor = Number(item.factor);
      if (!isin || !/^\d{4}-\d{2}-\d{2}$/.test(effectiveDate) || !Number.isFinite(factor) || factor <= 0 || factor === 1) {
        continue;
      }
      const key = `${isin}|${effectiveDate}`;
      if (seen.has(key)) continue;
      seen.add(key);
      valid.push({
        id: String(item.id || `split-${isin}-${effectiveDate}`),
        isin,
        effectiveDate,
        factor,
        note: item.note ? String(item.note).trim().slice(0, 80) : '',
        createdAt: item.createdAt || new Date().toISOString()
      });
    }
    valid.sort((a, b) => b.effectiveDate.localeCompare(a.effectiveDate));
    return valid;
  }

  function sanitizeCostAdjustmentsForProfile(rawMap) {
    const out = {};
    if (!rawMap || typeof rawMap !== 'object') return out;
    for (const [rawKey, val] of Object.entries(rawMap)) {
      const symbol = normalizeISIN(rawKey);
      if (!symbol || !val || typeof val !== 'object') continue;
      const mode = val.mode === 'transfer_only' ? 'transfer_only' : 'total_invested';
      const amountEur = Number(val.amountEur);
      if (!Number.isFinite(amountEur) || amountEur < 0) continue;
      out[symbol] = {
        mode,
        amountEur,
        note: val.note ? String(val.note).trim().slice(0, 80) : '',
        updatedAt: val.updatedAt || new Date().toISOString()
      };
    }
    return out;
  }

  function sanitizeTargetAllocationsForProfile(rawMap) {
    const out = {};
    if (!rawMap || typeof rawMap !== 'object') return out;
    for (const [rawKey, val] of Object.entries(rawMap)) {
      const symbol = normalizeISIN(rawKey);
      if (!symbol) continue;
      const pct = Number(val);
      if (!Number.isFinite(pct) || pct < 0 || pct > 100) continue;
      out[symbol] = Math.round(pct * 100) / 100;
    }
    return out;
  }

  function sanitizeState(raw) {
    const fallback = createInitialState();
    if (!raw || typeof raw !== 'object') return fallback;

    const profiles = Array.isArray(raw.profiles)
      ? raw.profiles
          .filter((p) => p && typeof p.id === 'string' && p.id.trim())
          .map((p, idx) => ({
            id: p.id.trim(),
            name: normalizeProfileName(p.name || p.id).slice(0, 40),
            color: typeof p.color === 'string' && p.color ? p.color : PROFILE_COLORS[idx % PROFILE_COLORS.length],
            createdAt: p.createdAt || new Date().toISOString()
          }))
      : [];

    const validProfileIds = new Set(profiles.map((p) => p.id));

    const transactionsByProfile = {};
    const costAdjustmentsByProfile = {};
    const targetAllocationsByProfile = {};
    profiles.forEach((p) => {
      const list = raw.transactionsByProfile && Array.isArray(raw.transactionsByProfile[p.id])
        ? raw.transactionsByProfile[p.id]
        : [];
      transactionsByProfile[p.id] = list;
      costAdjustmentsByProfile[p.id] = sanitizeCostAdjustmentsForProfile(
        raw.costAdjustmentsByProfile && raw.costAdjustmentsByProfile[p.id]
      );
      targetAllocationsByProfile[p.id] = sanitizeTargetAllocationsForProfile(
        raw.targetAllocationsByProfile && raw.targetAllocationsByProfile[p.id]
      );
    });

    const rawPassiveMode = raw.settings && raw.settings.passiveChartMode;
    const passiveChartMode = rawPassiveMode === 'dividends' || rawPassiveMode === 'interest' ? rawPassiveMode : 'all';
    const validRanges = ['1D', '1S', '1M', 'YTD', '1A', 'ALL'];
    const rawHeroRange = raw.settings && raw.settings.heroRange;
    const heroRange = validRanges.includes(rawHeroRange) ? rawHeroRange : '1M';
    const heroChartMode = raw.settings && raw.settings.heroChartMode === 'value' ? 'value' : 'performance';

    const settings = {
      theme: raw.settings && raw.settings.theme === 'light' ? 'light' : 'dark',
      includeInterest: Boolean(raw.settings && raw.settings.includeInterest),
      includePerksAsInvested: Boolean(raw.settings && raw.settings.includePerksAsInvested),
      donutMetric: raw.settings && raw.settings.donutMetric === 'invested' ? 'invested' : 'marketValue',
      treemapMetric: raw.settings && raw.settings.treemapMetric === 'invested' ? 'invested' : 'marketValue',
      passiveChartMode,
      heroRange,
      heroChartMode
    };

    let activeProfileId = raw.activeProfileId;
    if (!validProfileIds.has(activeProfileId)) {
      activeProfileId = profiles.length > 0 ? profiles[0].id : null;
    }

    const marketPricesMeta = {
      ultimaActualizacion:
        raw.marketPricesMeta && raw.marketPricesMeta.ultimaActualizacion
          ? String(raw.marketPricesMeta.ultimaActualizacion)
          : null,
      source: raw.marketPricesMeta && raw.marketPricesMeta.source ? String(raw.marketPricesMeta.source) : null
    };

    return {
      version: 2,
      activeProfileId,
      settings,
      profiles,
      transactionsByProfile,
      marketPricesMeta,
      marketPrices: sanitizeMarketPrices(raw.marketPrices),
      manualPrices: sanitizeManualPrices(raw.manualPrices),
      stockSplits: sanitizeStockSplits(raw.stockSplits),
      costAdjustmentsByProfile,
      targetAllocationsByProfile
    };
  }

  function loadState() {
    try {
      const raw = global.localStorage.getItem(STORAGE_KEY);
      if (!raw) {
        const initial = createInitialState();
        saveState(initial);
        return initial;
      }
      return sanitizeState(JSON.parse(raw));
    } catch (err) {
      console.error('[Storage] Error cargando estado local:', err);
      return createInitialState();
    }
  }

  function saveState(state) {
    try {
      global.localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
      return true;
    } catch (err) {
      console.error('[Storage] Error guardando en localStorage:', err);
      return false;
    }
  }

  function getNextDefaultColor(state) {
    return PROFILE_COLORS[state.profiles.length % PROFILE_COLORS.length];
  }

  function generateProfileId(name, existingProfiles) {
    const base = normalizeProfileName(name)
      .toLowerCase()
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .replace(/[^a-z0-9]+/g, '-')
      .replace(/^-+|-+$/g, '') || 'perfil';

    const existingIds = new Set(existingProfiles.map((p) => p.id));
    if (!existingIds.has(base)) return base;

    let idx = 2;
    while (existingIds.has(`${base}-${idx}`)) idx += 1;
    return `${base}-${idx}`;
  }

  function addProfile(state, name, color) {
    const cleanName = normalizeProfileName(name);
    if (!cleanName) throw new Error('Introduce un nombre para el perfil.');
    if (cleanName.length > 40) throw new Error('El nombre del perfil no puede superar los 40 caracteres.');
    if (isProfileNameDuplicate(state, cleanName, null)) {
      throw new Error(`Ya existe un perfil llamado «${cleanName}». Elige otro nombre.`);
    }

    const id = generateProfileId(cleanName, state.profiles);
    const profile = {
      id,
      name: cleanName,
      color: color || getNextDefaultColor(state),
      createdAt: new Date().toISOString()
    };

    state.profiles.push(profile);
    state.transactionsByProfile[id] = [];
    state.costAdjustmentsByProfile[id] = {};
    state.targetAllocationsByProfile[id] = {};
    state.activeProfileId = id;
    saveState(state);
    return profile;
  }

  function renameProfile(state, profileId, newName, newColor) {
    const profile = state.profiles.find((p) => p.id === profileId);
    if (!profile) throw new Error('Perfil no encontrado.');

    const cleanName = normalizeProfileName(newName);
    if (!cleanName) throw new Error('El nombre del perfil no puede estar vacío.');
    if (cleanName.length > 40) throw new Error('El nombre del perfil no puede superar los 40 caracteres.');
    if (isProfileNameDuplicate(state, cleanName, profileId)) {
      throw new Error(`Ya existe otro perfil llamado «${cleanName}».`);
    }

    profile.name = cleanName;
    if (newColor) profile.color = newColor;
    saveState(state);
    return profile;
  }

  function deleteProfile(state, profileId) {
    const idx = state.profiles.findIndex((p) => p.id === profileId);
    if (idx === -1) throw new Error('Perfil no encontrado.');

    const removed = state.profiles[idx];
    const removedCount = (state.transactionsByProfile[profileId] || []).length;

    state.profiles.splice(idx, 1);
    delete state.transactionsByProfile[profileId];
    delete state.costAdjustmentsByProfile[profileId];
    delete state.targetAllocationsByProfile[profileId];

    if (state.activeProfileId === profileId) {
      state.activeProfileId = state.profiles.length > 0 ? state.profiles[0].id : null;
    }
    saveState(state);
    return { profile: removed, removedTransactions: removedCount };
  }

  function clearProfileTransactions(state, profileId) {
    if (!profileId || !state.transactionsByProfile[profileId]) return 0;
    const count = state.transactionsByProfile[profileId].length;
    state.transactionsByProfile[profileId] = [];
    saveState(state);
    return count;
  }

  function resetAllData(state) {
    const currentTheme = state && state.settings ? state.settings.theme : 'dark';
    const fresh = createInitialState();
    fresh.settings.theme = currentTheme;
    saveState(fresh);
    return fresh;
  }

  function getProfileStats(state, profileId) {
    const list = (state.transactionsByProfile && state.transactionsByProfile[profileId]) || [];
    const investmentOps = list.filter((t) => t.recordKind !== 'PERK').length;
    return {
      totalRecords: list.length,
      investmentOps
    };
  }

  function getTotalAppStats(state) {
    let totalInvestmentOps = 0;
    let totalRecords = 0;
    for (const p of state.profiles) {
      const st = getProfileStats(state, p.id);
      totalInvestmentOps += st.investmentOps;
      totalRecords += st.totalRecords;
    }
    return {
      profileCount: state.profiles.length,
      totalInvestmentOps,
      totalRecords,
      splitsCount: (state.stockSplits || []).length
    };
  }

  function mergeTransactions(state, profileId, incomingTransactions) {
    if (!profileId || !state.profiles.some((p) => p.id === profileId)) {
      throw new Error('Debes crear o seleccionar un perfil válido antes de importar.');
    }
    if (!state.transactionsByProfile[profileId]) {
      state.transactionsByProfile[profileId] = [];
    }

    const existing = state.transactionsByProfile[profileId];
    const existingKeys = new Set(existing.map((tx) => tx.dedupKey));

    let added = 0;
    let duplicates = 0;
    let addedPerks = 0;

    for (const tx of incomingTransactions) {
      if (existingKeys.has(tx.dedupKey)) {
        duplicates += 1;
        continue;
      }
      existingKeys.add(tx.dedupKey);
      existing.push(tx);
      if (tx.recordKind === 'PERK') addedPerks += 1;
      else added += 1;
    }

    existing.sort((a, b) => (b.timestamp || 0) - (a.timestamp || 0));
    saveState(state);

    return { added, duplicates, addedPerks, totalInProfile: existing.length };
  }

  function getProfileTransactions(state, profileId) {
    const targetId = profileId || state.activeProfileId;
    if (!targetId) return [];
    return state.transactionsByProfile[targetId] || [];
  }

  // =========================================================================
  // Cotizaciones: precios.json + precios manuales por activo
  // =========================================================================
  function parseAndApplyPricesJSON(state, payload, sourceLabel) {
    let parsed = payload;
    if (typeof payload === 'string') {
      try {
        parsed = JSON.parse(payload);
      } catch (e) {
        throw new Error('El archivo de precios no es un JSON válido.');
      }
    }

    if (!parsed || typeof parsed !== 'object' || !parsed.activos || typeof parsed.activos !== 'object') {
      throw new Error('El archivo JSON debe contener el campo "activos" con el formato de precios.json.');
    }

    const sanitized = sanitizeMarketPrices(parsed.activos);
    const count = Object.keys(sanitized).length;
    if (count === 0) {
      throw new Error('No se encontraron activos con precios válidos dentro de "activos".');
    }

    state.marketPrices = {
      ...state.marketPrices,
      ...sanitized
    };
    state.marketPricesMeta = {
      ultimaActualizacion: parsed.ultima_actualizacion
        ? String(parsed.ultima_actualizacion)
        : new Date().toISOString().slice(0, 16).replace('T', ' '),
      source: sourceLabel || 'precios.json'
    };

    saveState(state);
    return {
      updatedCount: count,
      ultimaActualizacion: state.marketPricesMeta.ultimaActualizacion
    };
  }

  function setManualPrice(state, isin, priceValue) {
    const key = normalizeISIN(isin);
    if (!key) throw new Error('ISIN no válido.');
    const num = Number(priceValue);
    if (!Number.isFinite(num) || num <= 0) {
      throw new Error('Introduce un precio válido mayor que 0.');
    }
    state.manualPrices[key] = {
      precio: num,
      updatedAt: new Date().toISOString()
    };
    saveState(state);
    return state.manualPrices[key];
  }

  function clearManualPrice(state, isin) {
    const key = normalizeISIN(isin);
    if (!key || !state.manualPrices[key]) return false;
    delete state.manualPrices[key];
    saveState(state);
    return true;
  }

  // =========================================================================
  // Gestión de Splits de acciones (compartidos entre perfiles)
  // =========================================================================
  function addStockSplit(state, { isin, effectiveDate, factor, note }) {
    const cleanIsin = normalizeISIN(isin);
    const cleanDate = String(effectiveDate || '').trim();
    const numFactor = Number(factor);

    if (!cleanIsin) {
      throw new Error('Introduce o selecciona un ISIN válido.');
    }
    if (!/^\d{4}-\d{2}-\d{2}$/.test(cleanDate)) {
      throw new Error('Introduce una fecha efectiva válida (YYYY-MM-DD).');
    }
    if (!Number.isFinite(numFactor) || numFactor <= 0 || numFactor === 1) {
      throw new Error('El factor del split debe ser un número positivo distinto de 1 (ej. 3 o 4).');
    }

    const exists = (state.stockSplits || []).some(
      (s) => s.isin === cleanIsin && s.effectiveDate === cleanDate
    );
    if (exists) {
      throw new Error(`Ya existe un split registrado para ${cleanIsin} en la fecha ${cleanDate}.`);
    }

    const split = {
      id: `split-${Date.now()}-${Math.random().toString(36).slice(2, 7)}`,
      isin: cleanIsin,
      effectiveDate: cleanDate,
      factor: numFactor,
      note: note ? String(note).trim().slice(0, 80) : '',
      createdAt: new Date().toISOString()
    };

    state.stockSplits = state.stockSplits || [];
    state.stockSplits.push(split);
    state.stockSplits.sort((a, b) => b.effectiveDate.localeCompare(a.effectiveDate));
    saveState(state);
    return split;
  }

  function deleteStockSplit(state, splitId) {
    if (!Array.isArray(state.stockSplits)) return null;
    const idx = state.stockSplits.findIndex((s) => s.id === splitId);
    if (idx === -1) return null;
    const [removed] = state.stockSplits.splice(idx, 1);
    saveState(state);
    return removed;
  }

  /**
   * Devuelve todos los activos (ISIN + nombre) conocidos en el perfil activo y resto de perfiles
   * para poblar el selector de splits.
   */
  function getAllKnownAssets(state) {
    const map = new Map();
    const orderedIds = state.activeProfileId
      ? [state.activeProfileId, ...state.profiles.map((p) => p.id).filter((id) => id !== state.activeProfileId)]
      : state.profiles.map((p) => p.id);

    for (const pid of orderedIds) {
      const txs = state.transactionsByProfile[pid] || [];
      for (const tx of txs) {
        if (!tx.symbol || tx.recordKind === 'PERK') continue;
        if (!map.has(tx.symbol)) {
          map.set(tx.symbol, {
            isin: tx.symbol,
            name: tx.name || tx.symbol,
            assetClass: tx.assetClass || 'OTHER'
          });
        }
      }
    }

    // También incluir ISINs presentes en precios.json si no están aún en carteras
    for (const [isin, info] of Object.entries(state.marketPrices || {})) {
      if (!map.has(isin)) {
        map.set(isin, {
          isin,
          name: info.ticker ? `${info.ticker} (${isin})` : isin,
          assetClass: 'OTHER'
        });
      }
    }

    return Array.from(map.values()).sort((a, b) => a.name.localeCompare(b.name, 'es'));
  }

  // =========================================================================
  // Ajustes manuales de coste de adquisición (aislados por perfil)
  // =========================================================================
  function getProfileCostAdjustments(state, profileId) {
    const targetId = profileId || state.activeProfileId;
    if (!targetId || !state.costAdjustmentsByProfile) return {};
    return state.costAdjustmentsByProfile[targetId] || {};
  }

  function setCostAdjustment(state, profileId, symbol, { mode, amountEur, note }) {
    if (!profileId || !state.profiles.some((p) => p.id === profileId)) {
      throw new Error('Perfil no válido.');
    }
    const key = normalizeISIN(symbol);
    if (!key) throw new Error('Activo / ISIN no válido.');
    const resolvedMode = mode === 'transfer_only' ? 'transfer_only' : 'total_invested';
    const numAmount = Number(amountEur);
    if (!Number.isFinite(numAmount) || numAmount < 0) {
      throw new Error('Introduce un coste válido mayor o igual que 0 €.');
    }

    state.costAdjustmentsByProfile = state.costAdjustmentsByProfile || {};
    state.costAdjustmentsByProfile[profileId] = state.costAdjustmentsByProfile[profileId] || {};
    state.costAdjustmentsByProfile[profileId][key] = {
      mode: resolvedMode,
      amountEur: numAmount,
      note: note ? String(note).trim().slice(0, 80) : '',
      updatedAt: new Date().toISOString()
    };
    saveState(state);
    return state.costAdjustmentsByProfile[profileId][key];
  }

  function clearCostAdjustment(state, profileId, symbol) {
    const key = normalizeISIN(symbol);
    if (
      !profileId ||
      !key ||
      !state.costAdjustmentsByProfile ||
      !state.costAdjustmentsByProfile[profileId] ||
      !state.costAdjustmentsByProfile[profileId][key]
    ) {
      return false;
    }
    delete state.costAdjustmentsByProfile[profileId][key];
    saveState(state);
    return true;
  }

  // =========================================================================
  // Objetivos de Asset Allocation / Rebalanceo (aislados por perfil)
  // =========================================================================
  function getProfileTargetAllocations(state, profileId) {
    const targetId = profileId || state.activeProfileId;
    if (!targetId || !state.targetAllocationsByProfile) return {};
    return state.targetAllocationsByProfile[targetId] || {};
  }

  function setProfileTargetAllocation(state, profileId, symbol, targetPct) {
    if (!profileId || !state.profiles.some((p) => p.id === profileId)) {
      throw new Error('Perfil no válido.');
    }
    const key = normalizeISIN(symbol);
    if (!key) throw new Error('ISIN no válido.');
    const num = Number(targetPct);
    if (!Number.isFinite(num) || num < 0 || num > 100) {
      throw new Error('El porcentaje objetivo debe estar entre 0 y 100.');
    }
    state.targetAllocationsByProfile = state.targetAllocationsByProfile || {};
    state.targetAllocationsByProfile[profileId] = state.targetAllocationsByProfile[profileId] || {};
    if (num === 0) {
      delete state.targetAllocationsByProfile[profileId][key];
    } else {
      state.targetAllocationsByProfile[profileId][key] = Math.round(num * 100) / 100;
    }
    saveState(state);
    return state.targetAllocationsByProfile[profileId];
  }

  function setProfileTargetAllocationsBulk(state, profileId, map) {
    if (!profileId || !state.profiles.some((p) => p.id === profileId)) return {};
    state.targetAllocationsByProfile = state.targetAllocationsByProfile || {};
    state.targetAllocationsByProfile[profileId] = sanitizeTargetAllocationsForProfile(map);
    saveState(state);
    return state.targetAllocationsByProfile[profileId];
  }

  function clearProfileTargetAllocations(state, profileId) {
    if (!profileId || !state.targetAllocationsByProfile) return;
    state.targetAllocationsByProfile[profileId] = {};
    saveState(state);
  }

  // =========================================================================
  // Backup / Restore (.json) — incluye perfiles, precios, splits y ajustes de coste
  // =========================================================================
  function exportBackupPayload(state) {
    return {
      app: 'PortfolioTR',
      schemaVersion: 3,
      exportedAt: new Date().toISOString(),
      data: state
    };
  }

  function parseAndValidateBackup(jsonString) {
    let parsed;
    try {
      parsed = JSON.parse(jsonString);
    } catch (e) {
      throw new Error('El archivo no es un JSON válido.');
    }

    const candidate = parsed && parsed.data && Array.isArray(parsed.data.profiles) ? parsed.data : parsed;
    if (
      !candidate ||
      !Array.isArray(candidate.profiles) ||
      !candidate.transactionsByProfile ||
      typeof candidate.transactionsByProfile !== 'object'
    ) {
      throw new Error('El archivo JSON no tiene el formato de copia de seguridad esperado.');
    }

    return sanitizeState(candidate);
  }

  // =========================================================================
  // Formateo numérico es-ES con separador de miles siempre activo (incl. 4 dígitos)
  // =========================================================================
  function fallbackFormatEs(value, minDecimals, maxDecimals) {
    const num = Number.isFinite(Number(value)) ? Number(value) : 0;
    const neg = num < 0 ? '-' : '';
    const abs = Math.abs(num);
    const fixed = abs.toFixed(maxDecimals);
    const parts = fixed.split('.');
    let intPart = parts[0];
    let decPart = parts[1] || '';
    if (maxDecimals > minDecimals) {
      while (decPart.length > minDecimals && decPart.endsWith('0')) {
        decPart = decPart.slice(0, -1);
      }
    }
    intPart = intPart.replace(/\B(?=(\d{3})+(?!\d))/g, '.');
    return decPart.length > 0 ? `${neg}${intPart},${decPart}` : `${neg}${intPart}`;
  }

  function createEsNumberFormatter(minDecimals, maxDecimals, isCurrency) {
    try {
      const opts = {
        minimumFractionDigits: minDecimals,
        maximumFractionDigits: maxDecimals,
        useGrouping: 'always'
      };
      if (isCurrency) {
        opts.style = 'currency';
        opts.currency = 'EUR';
      }
      const nf = new Intl.NumberFormat('es-ES', opts);
      // Verificar que el motor realmente agrupa cifras de 4 dígitos (ej. 1.234)
      if (nf.format(1234.56).includes('1.234')) {
        return {
          format(val) {
            const num = Number.isFinite(Number(val)) ? Number(val) : 0;
            return nf.format(num);
          }
        };
      }
    } catch (_err) {
      // Fallback si el entorno no acepta useGrouping: 'always'
    }
    return {
      format(val) {
        const formatted = fallbackFormatEs(val, minDecimals, maxDecimals);
        return isCurrency ? `${formatted}\u00A0€` : formatted;
      }
    };
  }

  const fmtEur = createEsNumberFormatter(2, 2, true);
  const fmtIntEur = createEsNumberFormatter(0, 0, true);
  const fmtPct = createEsNumberFormatter(1, 2, false);
  const fmtShares = createEsNumberFormatter(0, 8, false);

  TR.Format = {
    eur: fmtEur,
    intEur: fmtIntEur,
    pct: fmtPct,
    shares: fmtShares,
    formatEur: (v) => fmtEur.format(v),
    formatIntEur: (v) => fmtIntEur.format(v),
    formatPct: (v) => fmtPct.format(v),
    formatShares: (v) => (!v ? '0' : fmtShares.format(v))
  };

  TR.Storage = {
    STORAGE_KEY,
    PROFILE_COLORS,
    createInitialState,
    normalizeProfileName,
    normalizeISIN,
    isProfileNameDuplicate,
    getNextDefaultColor,
    loadState,
    saveState,
    addProfile,
    renameProfile,
    deleteProfile,
    clearProfileTransactions,
    resetAllData,
    getProfileStats,
    getTotalAppStats,
    mergeTransactions,
    getProfileTransactions,
    parseAndApplyPricesJSON,
    setManualPrice,
    clearManualPrice,
    addStockSplit,
    deleteStockSplit,
    getAllKnownAssets,
    getProfileCostAdjustments,
    setCostAdjustment,
    clearCostAdjustment,
    getProfileTargetAllocations,
    setProfileTargetAllocation,
    setProfileTargetAllocationsBulk,
    clearProfileTargetAllocations,
    exportBackupPayload,
    parseAndValidateBackup
  };
})(typeof window !== 'undefined' ? window : globalThis);
