/**
 * app.js — Controlador principal de la interfaz, modales propios, precios.json + edición manual,
 * gestión de splits, importación drag-and-drop y tablas.
 * No utiliza ningún diálogo nativo del navegador (alert/confirm/prompt).
 */
(function (global) {
  'use strict';

  const TR = (global.TRDashboard = global.TRDashboard || {});
  const { Storage, CSVParser, Finance, Charts, Treemap, Simulator } = TR;

  const uiState = {
    appState: null,
    activeTab: 'overview', // 'overview' | 'rebalance' | 'fiscal'
    selectedYear: 'ALL',
    fiscalYear: 'ALL',
    rebalanceContributionEur: 500,
    positionsSort: { key: 'marketValue', dir: 'desc' },
    positionsSearch: '',
    txFilterAsset: 'ALL',
    txFilterType: 'ALL',
    txSearch: '',
    txVisibleLimit: 60,
    lastMetrics: null,
    simBaseline: null,
    simParams: {
      initialCapital: 0,
      annualContribution: 0,
      annualRatePct: 7,
      years: 15
    },
    simProfileId: null,
    simDirty: false,
    profileFormMode: 'create',
    editingProfileId: null,
    editingCostSymbol: null,
    confirmResolver: null
  };

  const dom = {};

  function cacheDom() {
    const ids = [
      'global-drop-overlay', 'drop-overlay-target',
      'prices-updated-badge',
      'profile-select-wrapper', 'profile-select', 'profile-dot',
      'btn-rename-active-profile', 'btn-new-profile-top',
      'year-control-group', 'year-select',
      'btn-reload-prices', 'btn-open-import', 'btn-theme-toggle', 'icon-sun', 'icon-moon', 'btn-open-settings',
      'welcome-no-profiles', 'btn-create-first-profile', 'btn-welcome-restore',
      'context-bar', 'context-badge', 'context-period', 'chk-include-interest', 'chk-include-perks-cost', 'btn-clear-history-bar',
      'perks-banner', 'perks-banner-text', 'sell-errors-banner', 'sell-errors-banner-text', 'chartjs-warning',
      'empty-state', 'empty-dropzone', 'empty-title', 'empty-subtitle', 'empty-profile-name',
      'btn-empty-upload', 'btn-load-demo',
      'dashboard-content', 'kpi-grid',
      'kpi-invested', 'kpi-invested-sub',
      'kpi-market-value', 'kpi-market-value-sub',
      'hero-range-row', 'hero-range-icon', 'hero-range-delta', 'hero-range-label',
      'hero-chart-wrap', 'chart-hero-portfolio', 'hero-chart-empty', 'hero-range-pills',
      'hero-mode-pills', 'btn-hero-mode-perf', 'btn-hero-mode-value', 'hero-chart-hint',
      'kpi-pnl', 'kpi-pnl-sub', 'kpi-pnl-icon', 'kpi-xirr-pill',
      'tab-btn-overview', 'tab-btn-rebalance', 'tab-btn-fiscal',
      'tab-panel-overview', 'tab-panel-rebalance', 'tab-panel-fiscal',
      'kpi-realized-card', 'kpi-realized', 'kpi-realized-sub', 'kpi-realized-icon',
      'kpi-fees', 'kpi-fees-sub',
      'kpi-dividends', 'kpi-dividends-sub',
      'kpi-interest-card', 'kpi-interest', 'kpi-interest-sub',
      'kpi-assets', 'kpi-ops-sub',
      'kpi-class-bar', 'kpi-class-legend',
      'evolution-chart-title', 'evolution-chart-subtitle',
      'donut-chart-subtitle', 'btn-donut-market', 'btn-donut-invested',
      'treemap-subtitle', 'btn-treemap-market', 'btn-treemap-invested', 'treemap-container',
      'passive-chart-card', 'passive-chart-subtitle', 'btn-passive-all', 'btn-passive-div', 'btn-passive-int',
      'passive-chart-wrap', 'chart-passive-income', 'passive-chart-empty', 'passive-summary-row',
      'chart-evolution', 'chart-donut', 'chart-asset-class',
      'positions-subtitle', 'btn-open-splits-quick', 'btn-splits-quick-label',
      'positions-search', 'positions-table', 'positions-tbody',
      'simulator-section', 'btn-sim-conservative', 'btn-sim-moderate', 'btn-sim-historical', 'btn-sim-reset',
      'sim-initial-input', 'sim-initial-slider', 'sim-initial-hint',
      'sim-contrib-input', 'sim-contrib-slider', 'sim-contrib-source', 'sim-contrib-monthly',
      'sim-rate-input', 'sim-rate-slider', 'sim-rate-note',
      'sim-years-input', 'sim-years-slider', 'sim-years-hint',
      'sim-res-final', 'sim-res-final-sub', 'sim-res-contributed', 'sim-res-contributed-sub',
      'sim-res-gain', 'sim-res-gain-sub', 'chart-simulator',
      'tx-count-subtitle', 'tx-filter-asset', 'tx-filter-type', 'tx-search',
      'tx-tbody', 'tx-pagination', 'tx-pagination-info', 'btn-tx-show-more',
      'btn-rebalance-match-current', 'btn-rebalance-clear', 'rebalance-contribution-input',
      'rebalance-sum-badge', 'rebalance-sum-warning', 'rebalance-sum-warning-text', 'rebalance-tbody',
      'fiscal-year-select', 'fiscal-kpi-gain', 'fiscal-kpi-gain-sub',
      'fiscal-kpi-div', 'fiscal-kpi-div-sub', 'fiscal-kpi-int', 'fiscal-kpi-int-sub',
      'fiscal-kpi-passive', 'fiscal-kpi-passive-sub', 'fiscal-sales-totals', 'fiscal-sales-tbody',
      'csv-file-input', 'backup-file-input',
      'modal-import', 'import-target-profile-name', 'modal-dropzone', 'import-result-box',
      'modal-profile-form', 'profile-form-title', 'profile-form',
      'profile-form-name', 'profile-form-error', 'profile-color-swatches', 'profile-form-color', 'profile-form-submit',
      'modal-settings', 'btn-new-profile-settings', 'profiles-list',
      'settings-splits-section', 'btn-new-split', 'splits-list',
      'btn-export-backup', 'btn-restore-backup',
      'btn-clear-profile', 'danger-profile-desc', 'btn-reset-all',
      'modal-split-form', 'split-form', 'split-isin-select', 'split-isin-manual-group', 'split-isin-manual',
      'split-effective-date', 'split-factor', 'split-note', 'split-form-error',
      'modal-asset-detail', 'asset-detail-title', 'asset-detail-subtitle',
      'asset-detail-summary', 'asset-detail-alert', 'asset-detail-tbody',
      'modal-cost-adjustment', 'cost-adj-title', 'cost-adj-subtitle', 'cost-adj-info',
      'cost-adj-form', 'cost-adj-mode-transfer', 'cost-adj-mode-total',
      'cost-adj-transfer-desc', 'cost-adj-amount-label', 'cost-adj-amount',
      'cost-adj-note', 'cost-adj-error', 'btn-cost-adj-remove',
      'modal-confirm', 'confirm-backdrop', 'confirm-icon', 'confirm-title',
      'confirm-message', 'confirm-details', 'btn-confirm-close', 'btn-confirm-cancel', 'btn-confirm-ok',
      'toast-container'
    ];
    ids.forEach((id) => {
      dom[id] = document.getElementById(id);
    });
  }

  // Formateadores es-ES (separador de miles siempre activo, incl. 4 dígitos)
  const fmtEur = TR.Format.eur;
  const fmtPct = TR.Format.pct;

  function formatSignedEur(val) {
    const num = Number(val) || 0;
    const prefix = num > 0 ? '+' : '';
    return `${prefix}${fmtEur.format(num)}`;
  }

  function formatSignedPct(val) {
    const num = Number(val) || 0;
    const prefix = num > 0 ? '+' : '';
    return `${prefix}${fmtPct.format(num)} %`;
  }

  function formatShares(val) {
    return TR.Format.formatShares(val);
  }

  function formatEditablePrice(val) {
    if (val === null || val === undefined || !Number.isFinite(val)) return '';
    // Mostrar hasta 4 decimales si hace falta (ej. 7.011), mínimo 2 para precios redondos
    const str = String(val);
    const decPart = str.includes('.') ? str.split('.')[1] : '';
    const decimals = Math.min(4, Math.max(2, decPart.length));
    return val.toFixed(decimals).replace('.', ',');
  }

  function parseUserPriceInput(raw) {
    const cleaned = String(raw || '').trim().replace(/[€\s]/g, '');
    if (!cleaned) return null;
    const normalized = cleaned.includes(',') && !cleaned.includes('.')
      ? cleaned.replace(',', '.')
      : cleaned.includes(',') && cleaned.includes('.') && cleaned.lastIndexOf(',') > cleaned.lastIndexOf('.')
        ? cleaned.replace(/\./g, '').replace(',', '.')
        : cleaned.replace(/,/g, '');
    const num = Number.parseFloat(normalized);
    return Number.isFinite(num) && num > 0 ? num : NaN;
  }

  function formatDateExact(tx) {
    if (!tx) return '—';
    const raw = String(tx.date || tx.isoDate || '');
    const m = raw.match(/^(\d{4})-(\d{2})-(\d{2})(?:[T\s](\d{2}):(\d{2}))?/);
    if (m) {
      const base = `${m[3]}/${m[2]}/${m[1]}`;
      return m[4] ? `${base} ${m[4]}:${m[5]}` : base;
    }
    return raw;
  }

  function formatIsoDateShort(isoDate) {
    const m = String(isoDate || '').match(/^(\d{4})-(\d{2})-(\d{2})$/);
    return m ? `${m[3]}/${m[2]}/${m[1]}` : isoDate;
  }

  function escapeHtml(str) {
    return String(str ?? '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  function plural(count, singular, pluralWord) {
    return `${count} ${count === 1 ? singular : pluralWord}`;
  }

  function showToast(message, type) {
    const el = document.createElement('div');
    el.className = `toast ${type ? `toast-${type}` : ''}`;
    el.textContent = message;
    dom['toast-container'].appendChild(el);
    setTimeout(() => {
      el.style.opacity = '0';
      el.style.transform = 'translateY(6px)';
      el.style.transition = 'opacity 180ms ease, transform 180ms ease';
      setTimeout(() => el.remove(), 200);
    }, 3800);
  }

  function applyTheme(theme) {
    const resolved = theme === 'light' ? 'light' : 'dark';
    document.documentElement.setAttribute('data-theme', resolved);
    if (resolved === 'dark') {
      dom['icon-sun'].classList.remove('hidden');
      dom['icon-moon'].classList.add('hidden');
    } else {
      dom['icon-sun'].classList.add('hidden');
      dom['icon-moon'].classList.remove('hidden');
    }
  }

  function getActiveProfile() {
    const state = uiState.appState;
    if (!state || !state.profiles.length || !state.activeProfileId) return null;
    return state.profiles.find((p) => p.id === state.activeProfileId) || state.profiles[0];
  }

  // =========================================================================
  // Carga automática de precios desde window.PRECIOS_DATA (precios.js)
  // =========================================================================
  function loadEmbeddedPricesData() {
    if (!global.PRECIOS_DATA || typeof global.PRECIOS_DATA !== 'object') {
      return false;
    }
    try {
      Storage.parseAndApplyPricesJSON(uiState.appState, global.PRECIOS_DATA, 'precios.js');
      return true;
    } catch (err) {
      console.warn('[Precios] No se pudo aplicar window.PRECIOS_DATA:', err);
      return false;
    }
  }

  // =========================================================================
  // Modales Propios: Confirmación, Crear/Renombrar Perfil y Añadir Split
  // =========================================================================
  function openConfirmModal(opts) {
    const {
      title = 'Confirmar acción',
      message = '',
      detailsHtml = '',
      confirmText = 'Confirmar',
      variant = 'danger'
    } = opts || {};

    dom['confirm-title'].textContent = title;
    dom['confirm-message'].textContent = message;

    if (detailsHtml) {
      dom['confirm-details'].innerHTML = detailsHtml;
      dom['confirm-details'].classList.remove('hidden');
    } else {
      dom['confirm-details'].innerHTML = '';
      dom['confirm-details'].classList.add('hidden');
    }

    dom['confirm-icon'].className = `confirm-icon ${variant === 'danger' ? 'confirm-icon-danger' : 'confirm-icon-info'}`;
    dom['confirm-icon'].textContent = variant === 'danger' ? '!' : 'i';

    dom['btn-confirm-ok'].textContent = confirmText;
    dom['btn-confirm-ok'].className = `btn ${variant === 'danger' ? 'btn-danger' : 'btn-primary'}`;

    dom['modal-confirm'].classList.remove('hidden');
    setTimeout(() => dom['btn-confirm-cancel'].focus(), 20);

    return new Promise((resolve) => {
      uiState.confirmResolver = resolve;
    });
  }

  function closeConfirmModal(result) {
    dom['modal-confirm'].classList.add('hidden');
    if (typeof uiState.confirmResolver === 'function') {
      const resolve = uiState.confirmResolver;
      uiState.confirmResolver = null;
      resolve(Boolean(result));
    }
  }

  function renderColorSwatches(selectedColor) {
    const container = dom['profile-color-swatches'];
    container.innerHTML = '';
    Storage.PROFILE_COLORS.forEach((hex) => {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = `color-swatch ${hex.toLowerCase() === String(selectedColor).toLowerCase() ? 'selected' : ''}`;
      btn.style.backgroundColor = hex;
      btn.setAttribute('aria-label', `Color ${hex}`);
      btn.addEventListener('click', () => {
        dom['profile-form-color'].value = hex;
        renderColorSwatches(hex);
      });
      container.appendChild(btn);
    });
  }

  function setProfileFormError(msg) {
    if (msg) {
      dom['profile-form-error'].textContent = msg;
      dom['profile-form-error'].classList.remove('hidden');
      dom['profile-form-name'].classList.add('input-error');
    } else {
      dom['profile-form-error'].textContent = '';
      dom['profile-form-error'].classList.add('hidden');
      dom['profile-form-name'].classList.remove('input-error');
    }
  }

  function openProfileModal(mode, profileId) {
    uiState.profileFormMode = mode === 'rename' ? 'rename' : 'create';
    uiState.editingProfileId = mode === 'rename' ? profileId : null;
    setProfileFormError('');

    if (uiState.profileFormMode === 'rename') {
      const profile = uiState.appState.profiles.find((p) => p.id === profileId);
      if (!profile) return;
      dom['profile-form-title'].textContent = 'Renombrar perfil';
      dom['profile-form-submit'].textContent = 'Guardar cambios';
      dom['profile-form-name'].value = profile.name;
      dom['profile-form-color'].value = profile.color || '#3b82f6';
      renderColorSwatches(profile.color || '#3b82f6');
    } else {
      const nextColor = Storage.getNextDefaultColor(uiState.appState);
      dom['profile-form-title'].textContent = 'Nuevo perfil';
      dom['profile-form-submit'].textContent = 'Crear perfil';
      dom['profile-form-name'].value = '';
      dom['profile-form-color'].value = nextColor;
      renderColorSwatches(nextColor);
    }

    dom['modal-profile-form'].classList.remove('hidden');
    setTimeout(() => {
      dom['profile-form-name'].focus();
      if (uiState.profileFormMode === 'rename') dom['profile-form-name'].select();
    }, 30);
  }

  function handleProfileFormSubmit(e) {
    e.preventDefault();
    const rawName = dom['profile-form-name'].value;
    const color = dom['profile-form-color'].value;
    const cleanName = Storage.normalizeProfileName(rawName);

    if (!cleanName) {
      setProfileFormError('El nombre del perfil no puede estar vacío.');
      dom['profile-form-name'].focus();
      return;
    }

    const excludeId = uiState.profileFormMode === 'rename' ? uiState.editingProfileId : null;
    if (Storage.isProfileNameDuplicate(uiState.appState, cleanName, excludeId)) {
      setProfileFormError(`Ya existe un perfil llamado «${cleanName}». Introduce otro nombre.`);
      dom['profile-form-name'].focus();
      return;
    }

    try {
      if (uiState.profileFormMode === 'rename') {
        const updated = Storage.renameProfile(uiState.appState, uiState.editingProfileId, cleanName, color);
        closeModal('modal-profile-form');
        showToast(`Perfil actualizado a «${updated.name}».`, 'success');
      } else {
        const created = Storage.addProfile(uiState.appState, cleanName, color);
        uiState.selectedYear = 'ALL';
        uiState.txFilterAsset = 'ALL';
        uiState.txFilterType = 'ALL';
        uiState.txSearch = '';
        uiState.positionsSearch = '';
        closeModal('modal-profile-form');
        showToast(`Perfil «${created.name}» creado.`, 'success');
      }

      if (!dom['modal-settings'].classList.contains('hidden')) {
        renderSettingsModal();
      }
      renderDashboard();
    } catch (err) {
      setProfileFormError(err.message || 'No se pudo guardar el perfil.');
    }
  }

  // Modal de Añadir Split
  function setSplitFormError(msg) {
    if (msg) {
      dom['split-form-error'].textContent = msg;
      dom['split-form-error'].classList.remove('hidden');
    } else {
      dom['split-form-error'].textContent = '';
      dom['split-form-error'].classList.add('hidden');
    }
  }

  function openSplitModal() {
    setSplitFormError('');
    const assets = Storage.getAllKnownAssets(uiState.appState);
    const select = dom['split-isin-select'];
    select.innerHTML = '';

    assets.forEach((a) => {
      const opt = document.createElement('option');
      opt.value = a.isin;
      opt.textContent = a.name !== a.isin ? `${a.name} (${a.isin})` : a.isin;
      select.appendChild(opt);
    });

    const manualOpt = document.createElement('option');
    manualOpt.value = '__MANUAL__';
    manualOpt.textContent = 'Otro ISIN (introducir manualmente)...';
    select.appendChild(manualOpt);

    if (assets.length === 0) {
      select.value = '__MANUAL__';
      dom['split-isin-manual-group'].classList.remove('hidden');
    } else {
      select.value = assets[0].isin;
      dom['split-isin-manual-group'].classList.add('hidden');
    }

    dom['split-isin-manual'].value = '';
    dom['split-effective-date'].value = new Date().toISOString().slice(0, 10);
    dom['split-factor'].value = '';
    dom['split-note'].value = '';

    dom['modal-split-form'].classList.remove('hidden');
    setTimeout(() => {
      if (assets.length === 0) dom['split-isin-manual'].focus();
      else dom['split-factor'].focus();
    }, 30);
  }

  function handleSplitFormSubmit(e) {
    e.preventDefault();
    setSplitFormError('');

    const selectVal = dom['split-isin-select'].value;
    const isin = selectVal === '__MANUAL__' ? dom['split-isin-manual'].value : selectVal;
    const effectiveDate = dom['split-effective-date'].value;
    const factor = dom['split-factor'].value;
    const note = dom['split-note'].value;

    try {
      const created = Storage.addStockSplit(uiState.appState, { isin, effectiveDate, factor, note });
      closeModal('modal-split-form');
      if (!dom['modal-settings'].classList.contains('hidden')) {
        renderSettingsModal();
      }
      renderDashboard();
      showToast(`Split ×${created.factor} registrado para ${created.isin} (${formatIsoDateShort(created.effectiveDate)}).`, 'success');
    } catch (err) {
      setSplitFormError(err.message || 'Revisa los campos del split.');
    }
  }

  async function confirmAndDeleteSplit(splitId) {
    const split = (uiState.appState.stockSplits || []).find((s) => s.id === splitId);
    if (!split) return;

    const confirmed = await openConfirmModal({
      title: 'Eliminar regla de split',
      message: `¿Seguro que quieres eliminar el split ×${split.factor} de ${split.isin}?`,
      detailsHtml: `
        <div><strong>ISIN:</strong> <code>${escapeHtml(split.isin)}</code></div>
        <div><strong>Fecha efectiva:</strong> ${escapeHtml(formatIsoDateShort(split.effectiveDate))}</div>
        <div><strong>Factor:</strong> ×${escapeHtml(split.factor)}</div>
        <div class="text-muted" style="margin-top:0.35rem;">Las participaciones y precio medio volverán a calcularse sin este ajuste. Los datos originales del CSV no se modifican.</div>
      `,
      confirmText: 'Eliminar split',
      variant: 'danger'
    });

    if (!confirmed) return;

    Storage.deleteStockSplit(uiState.appState, splitId);
    if (!dom['modal-settings'].classList.contains('hidden')) {
      renderSettingsModal();
    }
    renderDashboard();
    showToast(`Split de ${split.isin} eliminado.`, 'warning');
  }

  // =========================================================================
  // Acciones Destructivas con Modal de Confirmación Propio
  // =========================================================================
  async function confirmAndDeleteProfile(profileId) {
    const profile = uiState.appState.profiles.find((p) => p.id === profileId);
    if (!profile) return;

    const stats = Storage.getProfileStats(uiState.appState, profileId);
    const confirmed = await openConfirmModal({
      title: 'Eliminar perfil',
      message: `¿Seguro que quieres eliminar el perfil «${profile.name}»? Se borrarán el perfil y todas sus transacciones guardadas de forma permanente.`,
      detailsHtml: `
        <div><strong>Perfil:</strong> ${escapeHtml(profile.name)}</div>
        <div><strong>Operaciones que se eliminarán:</strong> ${plural(stats.investmentOps, 'operación', 'operaciones')}</div>
        <div class="text-muted" style="margin-top:0.35rem;">Esta acción no se puede deshacer. El resto de perfiles no se verán afectados.</div>
      `,
      confirmText: 'Eliminar perfil',
      variant: 'danger'
    });

    if (!confirmed) return;

    Storage.deleteProfile(uiState.appState, profileId);
    uiState.selectedYear = 'ALL';
    uiState.txFilterAsset = 'ALL';
    uiState.txFilterType = 'ALL';
    if (!dom['modal-settings'].classList.contains('hidden')) {
      renderSettingsModal();
    }
    renderDashboard();
    showToast(`Perfil «${profile.name}» eliminado.`, 'warning');
  }

  async function confirmAndClearProfileHistory(profileId) {
    const profile = uiState.appState.profiles.find((p) => p.id === profileId);
    if (!profile) return;

    const stats = Storage.getProfileStats(uiState.appState, profileId);
    if (stats.totalRecords === 0) {
      showToast(`El perfil «${profile.name}» no tiene operaciones que borrar.`, 'warning');
      return;
    }

    const confirmed = await openConfirmModal({
      title: 'Borrar histórico del perfil',
      message: `¿Seguro que quieres borrar todo el histórico de «${profile.name}»? Se eliminarán ${plural(stats.investmentOps, 'operación', 'operaciones')} y esta acción no se puede deshacer.`,
      detailsHtml: `
        <div><strong>Perfil afectado:</strong> ${escapeHtml(profile.name)}</div>
        <div><strong>Resultado:</strong> El perfil seguirá creado pero quedará vacío y listo para volver a importar CSVs desde cero.</div>
      `,
      confirmText: 'Borrar histórico',
      variant: 'danger'
    });

    if (!confirmed) return;

    Storage.clearProfileTransactions(uiState.appState, profileId);
    uiState.selectedYear = 'ALL';
    uiState.txFilterAsset = 'ALL';
    uiState.txFilterType = 'ALL';
    if (!dom['modal-settings'].classList.contains('hidden')) {
      renderSettingsModal();
    }
    renderDashboard();
    showToast(`Histórico de «${profile.name}» borrado correctamente.`, 'warning');
  }

  async function confirmAndResetAllData() {
    const totals = Storage.getTotalAppStats(uiState.appState);
    if (totals.profileCount === 0 && totals.splitsCount === 0 && Object.keys(uiState.appState.marketPrices || {}).length === 0) {
      showToast('No hay datos almacenados para borrar.', 'warning');
      return;
    }

    const confirmed = await openConfirmModal({
      title: 'Borrar todos los datos',
      message: '¿Seguro que quieres resetear por completo la aplicación? Se eliminarán todos los perfiles, operaciones, precios guardados y reglas de splits.',
      detailsHtml: `
        <div><strong>Perfiles a eliminar:</strong> ${plural(totals.profileCount, 'perfil', 'perfiles')}</div>
        <div><strong>Operaciones totales a eliminar:</strong> ${plural(totals.totalInvestmentOps, 'operación', 'operaciones')}</div>
        <div><strong>Splits registrados:</strong> ${totals.splitsCount}</div>
        <div class="text-muted" style="margin-top:0.35rem;">Te recomendamos exportar antes una copia de seguridad (.json). Esta acción no se puede deshacer.</div>
      `,
      confirmText: 'Borrar todos los datos',
      variant: 'danger'
    });

    if (!confirmed) return;

    uiState.appState = Storage.resetAllData(uiState.appState);
    uiState.selectedYear = 'ALL';
    uiState.txFilterAsset = 'ALL';
    uiState.txFilterType = 'ALL';
    uiState.txSearch = '';
    uiState.positionsSearch = '';
    closeModal('modal-settings');
    renderDashboard();
    showToast('Aplicación reseteada. Todos los datos han sido eliminados.', 'warning');
  }

  // =========================================================================
  // Renderizado de Barra Superior y Dashboard
  // =========================================================================
  function renderTopbarControls() {
    const state = uiState.appState;
    const hasProfiles = state.profiles.length > 0;
    const active = getActiveProfile();

    // Badge discreto de última actualización de precios
    const updatedAt = (global.PRECIOS_DATA && global.PRECIOS_DATA.ultima_actualizacion)
      || (state.marketPricesMeta && state.marketPricesMeta.ultimaActualizacion);
    const pricedFileCount = Object.keys(state.marketPrices || {}).length;
    if (updatedAt && pricedFileCount > 0) {
      dom['prices-updated-badge'].textContent = `Precios: ${updatedAt}`;
      dom['prices-updated-badge'].title = `${pricedFileCount} activos cargados desde precios.js · Actualizado: ${updatedAt}`;
      dom['prices-updated-badge'].classList.remove('hidden');
    } else {
      dom['prices-updated-badge'].classList.add('hidden');
    }

    dom['profile-select-wrapper'].classList.toggle('hidden', !hasProfiles);
    dom['btn-rename-active-profile'].classList.toggle('hidden', !hasProfiles);
    dom['year-control-group'].classList.toggle('hidden', !hasProfiles);
    dom['btn-open-import'].disabled = !hasProfiles;
    dom['btn-open-import'].title = hasProfiles
      ? `Importar CSV para ${active.name}`
      : 'Crea un perfil primero para importar CSV';

    if (!hasProfiles) return;

    const select = dom['profile-select'];
    select.innerHTML = '';

    state.profiles.forEach((p) => {
      const opt = document.createElement('option');
      opt.value = p.id;
      const stats = Storage.getProfileStats(state, p.id);
      opt.textContent = stats.investmentOps > 0 ? `${p.name} (${stats.investmentOps})` : p.name;
      select.appendChild(opt);
    });

    select.value = active.id;
    dom['profile-dot'].style.backgroundColor = active.color;
  }

  function renderYearSelector(availableYears) {
    const select = dom['year-select'];
    const currentSelection = uiState.selectedYear;

    select.innerHTML = '';
    const allOpt = document.createElement('option');
    allOpt.value = 'ALL';
    allOpt.textContent = 'Todos los años';
    select.appendChild(allOpt);

    availableYears.forEach((y) => {
      const opt = document.createElement('option');
      opt.value = String(y);
      opt.textContent = String(y);
      select.appendChild(opt);
    });

    if (currentSelection !== 'ALL' && availableYears.includes(Number(currentSelection))) {
      select.value = String(currentSelection);
    } else {
      uiState.selectedYear = 'ALL';
      select.value = 'ALL';
    }
  }

  function renderDashboard() {
    const state = uiState.appState;
    const activeProfile = getActiveProfile();

    renderTopbarControls();
    dom['chartjs-warning'].classList.toggle('hidden', Charts.isChartJsAvailable());

    if (!activeProfile) {
      dom['welcome-no-profiles'].classList.remove('hidden');
      dom['context-bar'].classList.add('hidden');
      dom['perks-banner'].classList.add('hidden');
      dom['sell-errors-banner'].classList.add('hidden');
      dom['empty-state'].classList.add('hidden');
      dom['dashboard-content'].classList.add('hidden');
      Charts.destroyAll();
      Treemap.clearTreemap(dom['treemap-container']);
      Simulator.destroyChart();
      return;
    }

    dom['welcome-no-profiles'].classList.add('hidden');
    dom['context-bar'].classList.remove('hidden');
    dom['chk-include-interest'].checked = Boolean(state.settings.includeInterest);
    dom['chk-include-perks-cost'].checked = Boolean(state.settings.includePerksAsInvested);

    const allTxs = Storage.getProfileTransactions(state, activeProfile.id);
    const availableYears = Finance.getAvailableYears(allTxs, state.settings.includeInterest);
    renderYearSelector(availableYears);

    dom['context-badge'].textContent = `Perfil: ${activeProfile.name}`;
    dom['context-badge'].style.setProperty('--profile-color', activeProfile.color);
    dom['context-badge'].style.color = activeProfile.color;
    dom['context-badge'].style.backgroundColor = `${activeProfile.color}22`;
    dom['context-period'].textContent = uiState.selectedYear === 'ALL'
      ? (availableYears.length > 0
          ? `Histórico completo (${availableYears[availableYears.length - 1]}–${availableYears[0]})`
          : 'Histórico completo')
      : `Año ${uiState.selectedYear} · Evolución mensual`;

    dom['btn-clear-history-bar'].classList.toggle('hidden', allTxs.length === 0);

    // Contador de splits (manuales + automáticos sin duplicar) en el botón rápido de la tabla de posiciones
    const effectiveSplits = Finance.mergeAutomaticAndManualSplits(
      state.stockSplits,
      state.marketPrices,
      global.PRECIOS_DATA
    );
    dom['btn-splits-quick-label'].textContent = effectiveSplits.length > 0 ? `Splits (${effectiveSplits.length})` : 'Splits';

    const metrics = Finance.computeDashboardMetrics(allTxs, uiState.selectedYear, {
      includeInterest: state.settings.includeInterest,
      includePerksAsInvested: state.settings.includePerksAsInvested,
      marketPrices: state.marketPrices,
      manualPrices: state.manualPrices,
      stockSplits: state.stockSplits,
      costAdjustments: Storage.getProfileCostAdjustments(state, activeProfile.id)
    });
    uiState.lastMetrics = metrics;

    renderPerksBanner(metrics.perksSummary, metrics.includePerksAsInvested);
    renderSellErrorsBanner(metrics.sellErrors);

    const hasAnyVisible = allTxs.some((t) => t.recordKind !== 'PERK' || t.shares > 0);
    if (!hasAnyVisible) {
      dom['empty-state'].classList.remove('hidden');
      dom['dashboard-content'].classList.add('hidden');
      dom['empty-profile-name'].textContent = activeProfile.name;
      dom['empty-title'].textContent = `Sin operaciones en «${activeProfile.name}»`;
      Charts.destroyAll();
      Treemap.clearTreemap(dom['treemap-container']);
      Simulator.destroyChart();
      return;
    }

    dom['empty-state'].classList.add('hidden');
    dom['dashboard-content'].classList.remove('hidden');

    renderKPIs(metrics);
    renderCharts(metrics, allTxs);
    renderPositionsTable(metrics.positions);
    syncSimulatorWithProfile(activeProfile, allTxs, metrics);
    populateTxAssetFilter(metrics.transactions);
    renderTransactionsTable(metrics.transactions);
    renderRebalanceTab(activeProfile, allTxs, metrics);
    renderFiscalTab(activeProfile, allTxs);
    applyActiveTab();
    logPositionsBreakdownToConsole(activeProfile, metrics);
  }

  function applyActiveTab() {
    const tab = uiState.activeTab || 'overview';
    const map = {
      overview: [dom['tab-btn-overview'], dom['tab-panel-overview']],
      rebalance: [dom['tab-btn-rebalance'], dom['tab-panel-rebalance']],
      fiscal: [dom['tab-btn-fiscal'], dom['tab-panel-fiscal']]
    };
    Object.entries(map).forEach(([key, [btn, panel]]) => {
      const isAct = key === tab;
      btn.classList.toggle('active', isAct);
      btn.setAttribute('aria-selected', isAct ? 'true' : 'false');
      panel.classList.toggle('hidden', !isAct);
    });
    if (tab === 'overview' && uiState.lastMetrics) {
      // Reajustar Treemap si cambió el ancho mientras la pestaña estaba oculta
      renderTreemapSection(uiState.lastMetrics);
    }
  }

  // =========================================================================
  // Pestaña: Rebalanceo objetivo (Target Allocation)
  // =========================================================================
  function renderRebalanceTab(activeProfile, allTxs, currentMetrics) {
    const state = uiState.appState;
    const fullMetrics = currentMetrics.isAllYears
      ? currentMetrics
      : Finance.computeDashboardMetrics(allTxs, 'ALL', {
          includeInterest: state.settings.includeInterest,
          includePerksAsInvested: state.settings.includePerksAsInvested,
          marketPrices: state.marketPrices,
          manualPrices: state.manualPrices,
          stockSplits: state.stockSplits,
          costAdjustments: Storage.getProfileCostAdjustments(state, activeProfile.id)
        });

    const targets = Storage.getProfileTargetAllocations(state, activeProfile.id);
    const plan = Finance.computeRebalancePlan(
      fullMetrics.positions,
      targets,
      uiState.rebalanceContributionEur
    );

    const badge = dom['rebalance-sum-badge'];
    badge.textContent = `${fmtPct.format(plan.totalTargetPct)} %`;
    badge.classList.remove('is-ok', 'is-warn');
    if (plan.totalTargetPct > 0) {
      badge.classList.add(plan.isBalancedTargetSum ? 'is-ok' : 'is-warn');
    }

    if (plan.totalTargetPct > 0 && !plan.isBalancedTargetSum) {
      const diff = Math.round((100 - plan.totalTargetPct) * 100) / 100;
      dom['rebalance-sum-warning-text'].innerHTML = diff > 0
        ? `<strong>Objetivo incompleto:</strong> tus pesos objetivo suman <strong>${fmtPct.format(plan.totalTargetPct)} %</strong> (faltan ${fmtPct.format(diff)} % para llegar al 100 %).`
        : `<strong>Objetivo excedido:</strong> tus pesos objetivo suman <strong>${fmtPct.format(plan.totalTargetPct)} %</strong> (sobran ${fmtPct.format(Math.abs(diff))} % sobre el 100 %).`;
      dom['rebalance-sum-warning'].classList.remove('hidden');
    } else {
      dom['rebalance-sum-warning'].classList.add('hidden');
    }

    const tbody = dom['rebalance-tbody'];
    tbody.innerHTML = '';

    if (plan.rows.length === 0) {
      tbody.innerHTML = '<tr><td colspan="9" class="text-muted" style="text-align:center;padding:1.5rem;">No hay posiciones abiertas para rebalancear.</td></tr>';
      return;
    }

    const frag = document.createDocumentFragment();
    plan.rows.forEach((r) => {
      const tr = document.createElement('tr');
      const devClass = Math.abs(r.deviationPct) < 0.2
        ? 'text-muted'
        : (r.deviationPct > 0 ? 'text-negative' : 'text-positive');
      const buyHtml = r.recommendedBuyEur > 0
        ? `<strong class="text-positive">${fmtEur.format(r.recommendedBuyEur)}</strong>`
        : '<span class="text-muted">0,00 €</span>';

      tr.innerHTML = `
        <td><div class="asset-cell"><span class="asset-name" title="${escapeHtml(r.name)}">${escapeHtml(r.name)}</span></div></td>
        <td><code>${escapeHtml(r.symbol)}</code></td>
        <td class="text-right tabular-nums">${fmtEur.format(r.currentValue)}</td>
        <td class="text-right tabular-nums">${fmtPct.format(r.currentPct)} %</td>
        <td class="text-right">
          <input
            type="number"
            min="0"
            max="100"
            step="0.5"
            class="target-pct-input"
            data-target-isin="${escapeHtml(r.symbol)}"
            value="${r.targetPct > 0 ? r.targetPct : ''}"
            placeholder="0"
            aria-label="Porcentaje objetivo de ${escapeHtml(r.name)}"
          />
        </td>
        <td class="text-right tabular-nums ${devClass}">${r.targetPct > 0 || r.currentPct > 0 ? escapeHtml(formatSignedPct(r.deviationPct)) : '—'}</td>
        <td class="text-right tabular-nums ${devClass}">${r.targetPct > 0 ? escapeHtml(formatSignedEur(r.deviationEur)) : '—'}</td>
        <td class="text-right tabular-nums">${buyHtml}</td>
        <td class="text-right tabular-nums text-muted">${fmtPct.format(r.projectedPctAfterBuy)} %</td>
      `;
      frag.appendChild(tr);
    });
    tbody.appendChild(frag);
  }

  // =========================================================================
  // Pestaña: Fiscalidad / Ventas Cerradas (IRPF · FIFO)
  // =========================================================================
  function renderFiscalTab(activeProfile, allTxs) {
    const state = uiState.appState;
    const baseReport = Finance.computeFiscalReport(allTxs, uiState.fiscalYear, {
      includePerksAsInvested: state.settings.includePerksAsInvested,
      marketPrices: state.marketPrices,
      stockSplits: state.stockSplits,
      costAdjustments: Storage.getProfileCostAdjustments(state, activeProfile.id)
    });

    // Poblar selector de año fiscal
    const sel = dom['fiscal-year-select'];
    sel.innerHTML = '';
    const allOpt = document.createElement('option');
    allOpt.value = 'ALL';
    allOpt.textContent = 'Todos los años';
    sel.appendChild(allOpt);
    baseReport.availableYears.forEach((y) => {
      const opt = document.createElement('option');
      opt.value = String(y);
      opt.textContent = String(y);
      sel.appendChild(opt);
    });
    if (uiState.fiscalYear !== 'ALL' && baseReport.availableYears.includes(Number(uiState.fiscalYear))) {
      sel.value = String(uiState.fiscalYear);
    } else {
      uiState.fiscalYear = 'ALL';
      sel.value = 'ALL';
    }

    const report = uiState.fiscalYear === baseReport.fiscalYear
      ? baseReport
      : Finance.computeFiscalReport(allTxs, uiState.fiscalYear, {
          includePerksAsInvested: state.settings.includePerksAsInvested,
          marketPrices: state.marketPrices,
          stockSplits: state.stockSplits,
          costAdjustments: Storage.getProfileCostAdjustments(state, activeProfile.id)
        });

    const s = report.summary;
    dom['fiscal-kpi-gain'].classList.remove('text-positive', 'text-negative');
    dom['fiscal-kpi-gain'].textContent = s.salesCount > 0 ? formatSignedEur(s.totalCapitalGain) : '0,00 €';
    if (s.salesCount > 0) {
      dom['fiscal-kpi-gain'].classList.add(s.totalCapitalGain >= 0 ? 'text-positive' : 'text-negative');
    }
    dom['fiscal-kpi-gain-sub'].textContent = `${plural(s.salesCount, 'lote vendido', 'lotes vendidos')} · Adq: ${fmtEur.format(s.totalAcquisition)} · Transm: ${fmtEur.format(s.totalTransmission)}`;

    dom['fiscal-kpi-div'].textContent = fmtEur.format(s.dividends.gross);
    dom['fiscal-kpi-div-sub'].textContent = `Retención: ${fmtEur.format(s.dividends.tax)} · Neto: ${fmtEur.format(s.dividends.net)} (${s.dividends.count} pagos)`;

    dom['fiscal-kpi-int'].textContent = fmtEur.format(s.interest.gross);
    dom['fiscal-kpi-int-sub'].textContent = `Retención: ${fmtEur.format(s.interest.tax)} · Neto: ${fmtEur.format(s.interest.net)} (${s.interest.count} abonos)`;

    dom['fiscal-kpi-passive'].textContent = fmtEur.format(s.passiveTotalGross);
    dom['fiscal-kpi-passive-sub'].textContent = `Retenciones: ${fmtEur.format(s.passiveTotalTax)} · Neto: ${fmtEur.format(s.passiveTotalNet)}`;

    dom['fiscal-sales-totals'].textContent = s.salesCount > 0
      ? `${plural(s.salesCount, 'operación cerrada', 'operaciones cerradas')} · Total: ${formatSignedEur(s.totalCapitalGain)}`
      : 'Sin ventas cerradas en este ejercicio';

    const tbody = dom['fiscal-sales-tbody'];
    tbody.innerHTML = '';

    if (report.closedSales.length === 0) {
      tbody.innerHTML = '<tr><td colspan="7" class="text-muted" style="text-align:center;padding:1.5rem;">No hay ventas cerradas (SELL) en el ejercicio seleccionado.</td></tr>';
      return;
    }

    const frag = document.createDocumentFragment();
    report.closedSales.forEach((row) => {
      const tr = document.createElement('tr');
      const resClass = row.resultEur >= 0 ? 'text-positive' : 'text-negative';
      tr.innerHTML = `
        <td class="tabular-nums" style="white-space:nowrap;">${escapeHtml(formatIsoDateShort(row.buyDate))}</td>
        <td class="tabular-nums" style="white-space:nowrap;">${escapeHtml(formatIsoDateShort(row.sellDate))}</td>
        <td>
          <div class="asset-cell">
            <span class="asset-name" title="${escapeHtml(row.name)}">${escapeHtml(row.name)}</span>
            <span class="asset-sub">${escapeHtml(row.symbol)}${row.feesIncluded > 0 ? ` · Comisiones incl.: ${fmtEur.format(row.feesIncluded)}` : ''}</span>
          </div>
        </td>
        <td class="text-right tabular-nums">${escapeHtml(formatShares(row.shares))}</td>
        <td class="text-right tabular-nums">${fmtEur.format(row.acquisitionValue)}</td>
        <td class="text-right tabular-nums">${fmtEur.format(row.transmissionValue)}</td>
        <td class="text-right tabular-nums"><strong class="${resClass}">${escapeHtml(formatSignedEur(row.resultEur))}</strong></td>
      `;
      frag.appendChild(tr);
    });
    tbody.appendChild(frag);
  }

  // =========================================================================
  // Simulador / Proyección de Cartera
  // =========================================================================
  function syncSimulatorWithProfile(activeProfile, allTxs, currentMetrics) {
    const state = uiState.appState;
    // Calcular siempre el baseline sobre el histórico completo del perfil activo
    const fullMetrics = currentMetrics.isAllYears
      ? currentMetrics
      : Finance.computeDashboardMetrics(allTxs, 'ALL', {
          includeInterest: state.settings.includeInterest,
          includePerksAsInvested: state.settings.includePerksAsInvested,
          marketPrices: state.marketPrices,
          manualPrices: state.manualPrices,
          stockSplits: state.stockSplits,
          costAdjustments: Storage.getProfileCostAdjustments(state, activeProfile.id)
        });

    const baseline = Simulator.computeProfileBaseline(allTxs, fullMetrics);
    uiState.simBaseline = baseline;

    const profileChanged = uiState.simProfileId !== activeProfile.id;
    if (profileChanged || !uiState.simDirty) {
      uiState.simProfileId = activeProfile.id;
      uiState.simDirty = false;
      uiState.simParams = {
        initialCapital: baseline.initialCapital,
        annualContribution: baseline.annualContribution,
        annualRatePct: baseline.defaultRatePct,
        years: baseline.defaultYears
      };
      syncSimulatorInputsFromParams();
    }

    // Actualizar notas y estado del botón "Histórico real"
    dom['sim-contrib-source'].textContent = baseline.contributionSourceLabel;
    dom['sim-rate-note'].textContent = baseline.realReturnNote;

    const histBtn = dom['btn-sim-historical'];
    if (baseline.hasEnoughHistory && baseline.realAnnualizedPct !== null) {
      const clampedHist = Math.max(-10, Math.min(30, Math.round(baseline.realAnnualizedPct * 2) / 2));
      const sign = baseline.realAnnualizedPct > 0 ? '+' : '';
      histBtn.disabled = false;
      histBtn.textContent = `Histórico real (${sign}${String(baseline.realAnnualizedPct).replace('.', ',')} %)`;
      histBtn.setAttribute('data-sim-rate', String(clampedHist));
      histBtn.title = `Aplicar rentabilidad anualizada real estimada del perfil (${sign}${baseline.realAnnualizedPct} %)`;
    } else {
      histBtn.disabled = true;
      histBtn.textContent = 'Histórico real';
      histBtn.removeAttribute('data-sim-rate');
      histBtn.title = 'Se necesitan al menos 3 meses de histórico medio y precios actuales';
    }

    renderSimulatorProjection();
  }

  function syncSimulatorInputsFromParams() {
    const p = uiState.simParams;
    const initMax = Math.max(100000, Math.ceil((p.initialCapital * 3 || 10000) / 5000) * 5000);
    const contribMax = Math.max(30000, Math.ceil((p.annualContribution * 3 || 5000) / 1000) * 1000);

    dom['sim-initial-slider'].max = String(initMax);
    dom['sim-initial-slider'].value = String(Math.min(initMax, Math.max(0, p.initialCapital)));
    dom['sim-initial-input'].value = String(Math.round(p.initialCapital * 100) / 100);

    dom['sim-contrib-slider'].max = String(contribMax);
    dom['sim-contrib-slider'].value = String(Math.min(contribMax, Math.max(0, p.annualContribution)));
    dom['sim-contrib-input'].value = String(Math.round(p.annualContribution * 100) / 100);

    dom['sim-rate-slider'].value = String(Math.max(-10, Math.min(30, p.annualRatePct)));
    dom['sim-rate-input'].value = String(p.annualRatePct);

    dom['sim-years-slider'].value = String(Math.max(1, Math.min(60, p.years)));
    dom['sim-years-input'].value = String(p.years);
  }

  function renderSimulatorProjection() {
    const p = uiState.simParams;
    const monthlyEquiv = (Number(p.annualContribution) || 0) / 12;
    dom['sim-contrib-monthly'].textContent = `≈ ${fmtEur.format(monthlyEquiv)}/mes`;
    dom['sim-years-hint'].textContent = `Proyección a ${plural(p.years, 'año', 'años')} (hasta ${new Date().getFullYear() + p.years})`;

    // Resaltar botón de escenario activo si coincide con la tasa actual
    [dom['btn-sim-conservative'], dom['btn-sim-moderate'], dom['btn-sim-historical']].forEach((btn) => {
      const btnRate = btn.getAttribute('data-sim-rate');
      const isMatch = !btn.disabled && btnRate !== null && Math.abs(Number(btnRate) - Number(p.annualRatePct)) < 0.01;
      btn.classList.toggle('active', isMatch);
    });

    const proj = Simulator.computeProjection(p);

    dom['sim-res-final'].textContent = fmtEur.format(proj.finalValue);
    dom['sim-res-final-sub'].textContent = `al cabo de ${plural(proj.horizon, 'año', 'años')} (${proj.labels[proj.labels.length - 1]})`;

    dom['sim-res-contributed'].textContent = fmtEur.format(proj.finalContributed);
    const addedContrib = Math.max(0, proj.finalContributed - p.initialCapital);
    dom['sim-res-contributed-sub'].textContent = `Inicial ${fmtEur.format(p.initialCapital)} + ${fmtEur.format(addedContrib)}`;

    dom['sim-res-gain'].classList.remove('text-positive', 'text-negative');
    const isPos = proj.compoundGain >= 0;
    dom['sim-res-gain'].textContent = formatSignedEur(proj.compoundGain);
    dom['sim-res-gain'].classList.add(isPos ? 'text-positive' : 'text-negative');
    dom['sim-res-gain-sub'].innerHTML = `<strong class="${isPos ? 'text-positive' : 'text-negative'}">${escapeHtml(formatSignedPct(proj.compoundGainPct))}</strong> sobre total aportado`;

    Simulator.renderProjectionChart(dom['chart-simulator'], proj);
  }

  function logPositionsBreakdownToConsole(activeProfile, metrics) {
    if (typeof console === 'undefined' || !metrics || !Array.isArray(metrics.positions)) return;
    const periodLabel = metrics.isAllYears ? 'Todos los años' : `Año ${metrics.selectedYear}`;
    if (typeof console.groupCollapsed === 'function') {
      console.groupCollapsed(`[Portfolio TR] Desglose de participaciones · ${activeProfile.name} (${periodLabel})`);
    }
    metrics.positions.forEach((pos) => {
      const rows = (pos.breakdown || []).map((row, idx) => ({
        '#': idx + 1,
        fecha: row.isoDate || row.date,
        año: row.year,
        tipo: row.type,
        tx_id: row.transactionId,
        shares_csv: row.rawShares,
        split: row.splitFactor,
        shares_sumadas: row.appliedShares,
        acumulado: row.runningShares,
        precio: row.price,
        importe_eur: row.effectiveAmount,
        coste_estimado: row.estimatedFromPrice ? 'Sí (amount vacío)' : 'No'
      }));
      console.log(`→ ${pos.name} (${pos.symbol}): ${pos.shares} participaciones (${rows.length} ops)`);
      if (typeof console.table === 'function' && rows.length > 0) {
        console.table(rows);
      }
    });
    if (typeof console.groupEnd === 'function') {
      console.groupEnd();
    }
  }

  function openAssetDetailModal(symbol) {
    if (!uiState.lastMetrics) return;
    const pos = uiState.lastMetrics.positions.find((p) => p.symbol === symbol);
    if (!pos) return;

    const periodLabel = uiState.lastMetrics.isAllYears
      ? 'Todos los años'
      : `Año ${uiState.lastMetrics.selectedYear}`;

    dom['asset-detail-title'].textContent = `${pos.name} (${pos.symbol})`;
    dom['asset-detail-subtitle'].textContent = `Desglose exacto de las operaciones que suman el total · Filtro: ${periodLabel}`;

    const rows = pos.breakdown || [];
    const yearsPresent = Array.from(new Set(rows.map((r) => r.year).filter(Boolean))).sort();

    dom['asset-detail-summary'].innerHTML = `
      <div class="detail-stat">
        <div class="detail-stat-label">Total participaciones</div>
        <div class="detail-stat-value tabular-nums">${escapeHtml(formatShares(pos.shares))}</div>
      </div>
      <div class="detail-stat">
        <div class="detail-stat-label">Operaciones sumadas</div>
        <div class="detail-stat-value tabular-nums">${rows.length} (${pos.buyCount} compras${pos.sellCount ? ` · ${pos.sellCount} ventas` : ''}${pos.perkCount ? ` · ${pos.perkCount} saveback/perk` : ''})</div>
      </div>
      <div class="detail-stat">
        <div class="detail-stat-label">Años incluidos</div>
        <div class="detail-stat-value tabular-nums">${yearsPresent.length ? yearsPresent.join(', ') : '—'}</div>
      </div>
    `;

    const warnings = [];
    if (yearsPresent.length > 1) {
      warnings.push(`Se están sumando operaciones de varios años (${yearsPresent.join(', ')}) porque el filtro superior está en «Todos los años».`);
    }
    if (pos.appliedSplits && pos.appliedSplits.length > 0) {
      warnings.push(`Hay un split activo (${formatSplitRatioLabel(pos.combinedSplitFactor)}) aplicado a operaciones anteriores a su fecha efectiva.`);
    }
    if (rows.some((r) => r.manualTransferApplied)) {
      warnings.push('Coste de la transferencia ajustado manualmente por el usuario.');
    } else if (rows.some((r) => r.estimatedFromPrice)) {
      warnings.push('Alguna operación tenía la columna amount vacía (ej. transferencia entrante); su coste base se estimó como shares × price.');
    }
    if (pos.costAdjustment && pos.costAdjustment.mode === 'total_invested') {
      warnings.push(`Capital invertido total sustituido manualmente a ${fmtEur.format(pos.costAdjustment.amountEur)}.`);
    }

    if (warnings.length > 0) {
      dom['asset-detail-alert'].innerHTML = `<div>${warnings.map((w) => `<div>• ${escapeHtml(w)}</div>`).join('')}</div>`;
      dom['asset-detail-alert'].classList.remove('hidden');
    } else {
      dom['asset-detail-alert'].classList.add('hidden');
    }

    const tbody = dom['asset-detail-tbody'];
    tbody.innerHTML = '';
    const frag = document.createDocumentFragment();
    rows.forEach((r, idx) => {
      const tr = document.createElement('tr');
      const isPerkRow = r.type === 'BENEFITS_SAVEBACK' || r.type === 'STOCKPERK';
      const isSellRow = r.type === 'SELL';
      const estTag = r.manualTransferApplied
        ? ' <span class="text-accent">(manual)</span>'
        : isPerkRow
          ? (r.countedAsInvested ? ' <span class="text-muted">(en capital)</span>' : ' <span class="text-muted">(0 € aportado)</span>')
          : isSellRow && r.realizedPnL !== null && r.realizedPnL !== undefined
            ? ` <span class="${r.realizedPnL >= 0 ? 'text-positive' : 'text-negative'}">(FIFO: ${escapeHtml(formatSignedEur(r.realizedPnL))})</span>`
            : (r.estimatedFromPrice ? ' <span class="text-muted">(est.)</span>' : '');
      tr.innerHTML = `
        <td class="tabular-nums text-muted">${idx + 1}</td>
        <td class="tabular-nums" style="white-space:nowrap;">
          <div>${escapeHtml(formatIsoDateShort(r.isoDate))}</div>
          <div class="asset-sub" title="${escapeHtml(r.transactionId)}">${escapeHtml(String(r.transactionId).slice(0, 18))}</div>
        </td>
        <td>${getTypeBadge(r.type)}</td>
        <td class="text-right tabular-nums">${escapeHtml(formatShares(r.rawShares))}</td>
        <td class="text-right tabular-nums">${r.splitFactor !== 1 ? `×${escapeHtml(r.splitFactor)}` : '—'}</td>
        <td class="text-right tabular-nums"><strong>${r.appliedShares > 0 ? '+' : ''}${escapeHtml(formatShares(r.appliedShares))}</strong></td>
        <td class="text-right tabular-nums">${escapeHtml(formatShares(r.runningShares))}</td>
        <td class="text-right tabular-nums">
          <div>${r.price > 0 ? fmtEur.format(r.price) : '—'}</div>
          <div class="asset-sub">${fmtEur.format(r.effectiveAmount)}${estTag}</div>
        </td>
      `;
      frag.appendChild(tr);
    });
    tbody.appendChild(frag);
    dom['modal-asset-detail'].classList.remove('hidden');
  }

  function renderSellErrorsBanner(sellErrors) {
    if (!Array.isArray(sellErrors) || sellErrors.length === 0) {
      dom['sell-errors-banner'].classList.add('hidden');
      return;
    }
    const itemsHtml = sellErrors
      .map((err) => {
        return `<li><strong>${escapeHtml(err.name)}</strong> (<code>${escapeHtml(err.symbol)}</code>) el ${escapeHtml(formatIsoDateShort(err.date))}: se venden <strong>${escapeHtml(formatShares(err.soldShares))}</strong> participaciones, pero solo había <strong>${escapeHtml(formatShares(err.availableShares))}</strong> disponibles (faltan <strong>${escapeHtml(formatShares(err.deficitShares))}</strong>).</li>`;
      })
      .join('');
    dom['sell-errors-banner-text'].innerHTML = `
      <strong>Error de consistencia en ventas:</strong> se han detectado ventas superiores a las participaciones compradas. Revisa si falta importar un CSV anterior o configurar un split:
      <ul style="margin:0.35rem 0 0;padding-left:1.2rem;">${itemsHtml}</ul>
    `;
    dom['sell-errors-banner'].classList.remove('hidden');
  }

  function renderPerksBanner(perks, includePerksAsInvested) {
    if (!perks || perks.count === 0) {
      dom['perks-banner'].classList.add('hidden');
      return;
    }
    const parts = [];
    if (perks.savebackCount > 0) {
      parts.push(`<strong>${perks.savebackCount}</strong> operaciones de <code>BENEFITS_SAVEBACK</code> (${fmtEur.format(perks.savebackAmount)})`);
    }
    if (perks.stockperkCount > 0) {
      parts.push(`<strong>${perks.stockperkCount}</strong> operaciones de <code>STOCKPERK</code> (${fmtEur.format(perks.stockperkAmount)})`);
    }
    const modeNote = includePerksAsInvested
      ? 'Sus participaciones están sumadas en tus posiciones y su importe está incluido como capital invertido (rentabilidad pura del activo).'
      : 'Sus participaciones sí se suman a tus posiciones y valor actual, pero su importe no se suma al capital aportado de tu bolsillo (el beneficio incluye este reembolso).';
    dom['perks-banner-text'].innerHTML =
      `<strong>Aviso informativo:</strong> Se han detectado ${parts.join(' y ')} en el periodo. ${modeNote}`;
    dom['perks-banner'].classList.remove('hidden');
  }

  function renderKPIs(metrics) {
    const { kpis, assetClassDistribution, includeInterest } = metrics;

    // 1. Capital invertido
    dom['kpi-invested'].textContent = fmtEur.format(kpis.totalInvested);
    if (kpis.sellCount > 0) {
      dom['kpi-invested-sub'].textContent =
        `${plural(kpis.buyCount, 'compra', 'compras')} · Ventas: ${fmtEur.format(kpis.totalSold)} (Neto: ${fmtEur.format(kpis.netInvested)})`;
    } else {
      dom['kpi-invested-sub'].textContent = `${plural(kpis.buyCount, 'compra', 'compras')} en el periodo`;
    }

    // 2. Valor actual de la cartera
    if (kpis.hasAnyMarketPrice && kpis.totalMarketValue !== null) {
      dom['kpi-market-value'].textContent = fmtEur.format(kpis.totalMarketValue);
      if (kpis.missingPriceCount > 0) {
        dom['kpi-market-value-sub'].textContent =
          `Valorados ${kpis.pricedPositionsCount}/${kpis.activeSharesPositionsCount} activos · Falta precio en ${kpis.missingPriceCount}`;
      } else {
        dom['kpi-market-value-sub'].textContent =
          `${plural(kpis.pricedPositionsCount, 'activo valorado', 'activos valorados')} · Base coste: ${fmtEur.format(kpis.valuedCostBasis)}`;
      }
    } else {
      dom['kpi-market-value'].textContent = '—';
      dom['kpi-market-value-sub'].textContent = 'Ejecuta actualizar_precios.py o edita precios en la tabla';
    }

    // 3. Rentabilidad no realizada (€ y %)
    dom['kpi-pnl'].classList.remove('text-positive', 'text-negative');
    if (kpis.hasAnyMarketPrice && kpis.totalUnrealizedPnL !== null) {
      const isPos = kpis.totalUnrealizedPnL >= 0;
      dom['kpi-pnl'].textContent = formatSignedEur(kpis.totalUnrealizedPnL);
      dom['kpi-pnl'].classList.add(isPos ? 'text-positive' : 'text-negative');
      dom['kpi-pnl-icon'].className = `kpi-icon tr-hero-pnl-icon-sm ${isPos ? 'kpi-icon-emerald' : 'kpi-icon-rose'}`;
      dom['kpi-pnl-icon'].textContent = isPos ? '↗' : '↘';

      const pctText = kpis.totalUnrealizedPnLPct !== null ? formatSignedPct(kpis.totalUnrealizedPnLPct) : '0,0 %';
      const missingHint = kpis.missingPriceCount > 0 ? ` (${kpis.pricedPositionsCount}/${kpis.activeSharesPositionsCount} con precio)` : ' sobre invertido';
      dom['kpi-pnl-sub'].innerHTML = `<strong class="${isPos ? 'text-positive' : 'text-negative'}">${escapeHtml(pctText)}</strong>${escapeHtml(missingHint)}`;
    } else {
      dom['kpi-pnl'].textContent = '—';
      dom['kpi-pnl-icon'].className = 'kpi-icon tr-hero-pnl-icon-sm kpi-icon-emerald';
      dom['kpi-pnl-icon'].textContent = '↗';
      dom['kpi-pnl-sub'].textContent = 'Sin cotizaciones cargadas';
    }

    // 3a. TIR anualizada real (XIRR)
    const xirr = kpis.xirr;
    const xirrEl = dom['kpi-xirr-pill'];
    xirrEl.classList.remove('text-positive', 'text-negative');
    if (xirr && xirr.ratePct !== null && Number.isFinite(xirr.ratePct)) {
      xirrEl.textContent = `TIR (XIRR): ${formatSignedPct(xirr.ratePct)} anual`;
      xirrEl.classList.add(xirr.ratePct >= 0 ? 'text-positive' : 'text-negative');
      xirrEl.title = `Rentabilidad anualizada real ponderada por fechas de caja (${xirr.spanDays} días de histórico)`;
      xirrEl.classList.remove('hidden');
    } else if (kpis.hasAnyMarketPrice && xirr && xirr.reason === 'short_history') {
      xirrEl.textContent = 'TIR (XIRR): < 30 días';
      xirrEl.title = 'Se necesitan al menos 30 días de histórico para anualizar la rentabilidad (XIRR)';
      xirrEl.classList.remove('hidden');
    } else {
      xirrEl.classList.add('hidden');
    }

    // 3b. Ganancia/Pérdida realizada (FIFO, separada de la no realizada)
    const hasRealized = kpis.sellCount > 0 && kpis.totalRealizedPnL !== null;
    dom['kpi-realized-card'].classList.toggle('hidden', !hasRealized);
    dom['kpi-realized'].classList.remove('text-positive', 'text-negative');
    if (hasRealized) {
      const isPosRealized = kpis.totalRealizedPnL >= 0;
      dom['kpi-realized'].textContent = formatSignedEur(kpis.totalRealizedPnL);
      dom['kpi-realized'].classList.add(isPosRealized ? 'text-positive' : 'text-negative');
      dom['kpi-realized-icon'].className = `kpi-icon ${isPosRealized ? 'kpi-icon-emerald' : 'kpi-icon-rose'}`;
      dom['kpi-realized-icon'].textContent = isPosRealized ? '↗' : '↘';
      const sellFeesNote = kpis.totalSellFees > 0 ? ` · Com. venta: ${fmtEur.format(kpis.totalSellFees)}` : '';
      dom['kpi-realized-sub'].textContent = `${plural(kpis.sellCount, 'venta', 'ventas')} antes de comisiones${sellFeesNote}`;
    }

    // 4. Comisiones
    dom['kpi-fees'].textContent = fmtEur.format(kpis.totalFees);
    dom['kpi-fees-sub'].textContent = `${fmtPct.format(kpis.feeRatioPct)} % sobre capital invertido`;

    // 5. Dividendos
    dom['kpi-dividends'].textContent = fmtEur.format(kpis.totalDividends);
    const taxNote = kpis.totalDividendTax > 0 ? ` · Retención: ${fmtEur.format(kpis.totalDividendTax)}` : '';
    dom['kpi-dividends-sub'].textContent = `${plural(kpis.dividendCount, 'dividendo', 'dividendos')}${taxNote}`;

    // 6. Intereses (condicional)
    dom['kpi-interest-card'].classList.toggle('hidden', !includeInterest);
    dom['kpi-grid'].classList.toggle('has-interest', includeInterest || hasRealized);
    if (includeInterest) {
      dom['kpi-interest'].textContent = fmtEur.format(kpis.totalInterest);
      dom['kpi-interest-sub'].textContent = `${plural(kpis.interestCount, 'abono', 'abonos')} de liquidez`;
    }

    // 7. Activos y operaciones
    dom['kpi-assets'].textContent = plural(kpis.assetCount, 'activo', 'activos');
    dom['kpi-ops-sub'].textContent = `${plural(kpis.operationCount, 'operación', 'operaciones')} registradas`;

    // 8. Distribución por clase
    const barEl = dom['kpi-class-bar'];
    const legendEl = dom['kpi-class-legend'];
    barEl.innerHTML = '';
    legendEl.innerHTML = '';

    if (assetClassDistribution.length === 0) {
      legendEl.innerHTML = '<span class="text-muted">Sin compras de activos en este periodo</span>';
    } else {
      assetClassDistribution.forEach((cls) => {
        const seg = document.createElement('div');
        seg.className = 'class-segment';
        seg.style.width = `${cls.percentage}%`;
        seg.style.backgroundColor = cls.color;
        seg.title = `${cls.label}: ${fmtEur.format(cls.amount)} (${fmtPct.format(cls.percentage)}%)`;
        barEl.appendChild(seg);

        const item = document.createElement('span');
        item.className = 'class-legend-item tabular-nums';
        item.innerHTML = `
          <span class="class-dot" style="background:${cls.color}"></span>
          <span>${escapeHtml(cls.shortLabel)}:</span>
          <strong>${fmtPct.format(cls.percentage)}%</strong>
          <span class="text-muted">(${fmtEur.format(cls.amount)})</span>
        `;
        legendEl.appendChild(item);
      });
    }
  }

  function renderHeroPortfolioSection(allTxsInput) {
    const state = uiState.appState;
    const activeProfile = getActiveProfile();
    if (!activeProfile) return;

    const allTxs = allTxsInput || Storage.getProfileTransactions(state, activeProfile.id);
    const rangeKey = (state.settings && state.settings.heroRange) || '1M';
    const chartMode = (state.settings && state.settings.heroChartMode) === 'value' ? 'value' : 'performance';

    dom['hero-range-pills'].querySelectorAll('.tr-range-pill').forEach((btn) => {
      btn.classList.toggle('active', btn.getAttribute('data-range') === rangeKey);
    });
    dom['btn-hero-mode-perf'].classList.toggle('active', chartMode === 'performance');
    dom['btn-hero-mode-value'].classList.toggle('active', chartMode === 'value');

    const series = Finance.computePortfolioEvolutionSeries(allTxs, rangeKey, {
      includePerksAsInvested: state.settings.includePerksAsInvested,
      costAdjustments: Storage.getProfileCostAdjustments(state, activeProfile.id),
      marketPrices: state.marketPrices,
      manualPrices: state.manualPrices,
      stockSplits: state.stockSplits,
      embeddedPreciosData: global.PRECIOS_DATA
    });

    const deltaEl = dom['hero-range-delta'];
    const iconEl = dom['hero-range-icon'];
    const labelEl = dom['hero-range-label'];
    deltaEl.classList.remove('text-positive', 'text-negative');

    if (series.hasHistory && series.deltaEur !== null) {
      const isPos = series.deltaEur >= 0;
      const pctPart = series.deltaPct !== null ? ` (${formatSignedPct(series.deltaPct)})` : '';
      deltaEl.textContent = `${formatSignedEur(series.deltaEur)}${pctPart}`;
      deltaEl.classList.add(isPos ? 'text-positive' : 'text-negative');
      iconEl.className = `kpi-icon tr-hero-pnl-icon ${isPos ? 'kpi-icon-emerald' : 'kpi-icon-rose'}`;
      iconEl.textContent = isPos ? '↗' : '↘';
      labelEl.textContent = `· ${series.rangeLabel}`;
      dom['hero-chart-empty'].classList.add('hidden');
      const legendHtml = chartMode === 'performance'
        ? '<span class="tr-hero-legend-item"><span class="tr-hero-legend-dash"></span>0 €</span>'
        : (!series.isIntraday
            ? '<span class="tr-hero-legend-item"><span class="tr-hero-legend-dash"></span>Invertido</span>'
            : '');
      dom['hero-chart-hint'].innerHTML = `${legendHtml}<span>${escapeHtml(series.note || '')}</span>`;
      Charts.renderHeroPortfolioChart(dom['chart-hero-portfolio'], series, chartMode);
    } else {
      deltaEl.textContent = '—';
      iconEl.className = 'kpi-icon tr-hero-pnl-icon kpi-icon-emerald';
      iconEl.textContent = '↗';
      labelEl.textContent = `· ${series.rangeLabel}`;
      dom['hero-chart-empty'].classList.remove('hidden');
      dom['hero-chart-hint'].textContent = series.note || '';
      Charts.renderHeroPortfolioChart(dom['chart-hero-portfolio'], null, chartMode);
    }
  }

  function renderCharts(metrics, allTxs) {
    renderHeroPortfolioSection(allTxs);
    if (metrics.isAllYears) {
      dom['evolution-chart-title'].textContent = 'Evolución anual de inversión';
      dom['evolution-chart-subtitle'].textContent = 'Capital invertido por año (barras) y acumulado histórico (línea)';
    } else {
      dom['evolution-chart-title'].textContent = `Evolución mensual · ${metrics.selectedYear}`;
      dom['evolution-chart-subtitle'].textContent = 'Capital invertido mes a mes (enero a diciembre) y acumulado anual';
    }

    const donutMode = uiState.appState.settings.donutMetric || 'marketValue';
    dom['btn-donut-market'].classList.toggle('active', donutMode === 'marketValue');
    dom['btn-donut-invested'].classList.toggle('active', donutMode === 'invested');

    if (donutMode === 'marketValue' && metrics.kpis.hasAnyMarketPrice) {
      dom['donut-chart-subtitle'].textContent = metrics.kpis.missingPriceCount > 0
        ? 'Peso según valor actual (coste invertido en activos sin precio)'
        : 'Peso según valor actual de mercado';
    } else {
      dom['donut-chart-subtitle'].textContent = 'Peso según capital invertido en el periodo';
    }

    Charts.renderEvolutionChart(dom['chart-evolution'], metrics.timeSeries);
    Charts.renderDonutChart(dom['chart-donut'], metrics.positions, donutMode);
    Charts.renderAssetClassChart(dom['chart-asset-class'], metrics.assetClassDistribution);
    renderPassiveIncomeSection(allTxs || Storage.getProfileTransactions(uiState.appState));
    renderTreemapSection(metrics);
  }

  function renderPassiveIncomeSection(allTxs) {
    const mode = uiState.appState.settings.passiveChartMode || 'all';
    dom['btn-passive-all'].classList.toggle('active', mode === 'all');
    dom['btn-passive-div'].classList.toggle('active', mode === 'dividends');
    dom['btn-passive-int'].classList.toggle('active', mode === 'interest');

    const comp = Finance.computePassiveIncomeComparison(allTxs);
    const hasData = comp.years.some((y) => {
      const total = mode === 'dividends' ? y.dividendsTotal : mode === 'interest' ? y.interestTotal : y.total;
      return total > 0;
    });

    dom['passive-chart-wrap'].classList.toggle('hidden', !hasData);
    dom['passive-chart-empty'].classList.toggle('hidden', hasData);
    dom['passive-summary-row'].innerHTML = '';

    if (!hasData) {
      dom['passive-summary-row'].classList.add('hidden');
      return;
    }

    dom['passive-summary-row'].classList.remove('hidden');
    Charts.renderPassiveIncomeChart(dom['chart-passive-income'], comp, mode);

    comp.years.forEach((y) => {
      const total = mode === 'dividends' ? y.dividendsTotal : mode === 'interest' ? y.interestTotal : y.total;
      const avg = mode === 'dividends' ? y.dividendsAvgMonthly : mode === 'interest' ? y.interestAvgMonthly : y.avgMonthly;
      if (total <= 0) return;

      const chip = document.createElement('div');
      chip.className = 'passive-year-chip tabular-nums';
      chip.innerHTML = `
        <strong>${y.year}</strong>
        <span>Total: <strong>${fmtEur.format(total)}</strong></span>
        <span>· Media: ${fmtEur.format(avg)}/mes</span>
      `;
      dom['passive-summary-row'].appendChild(chip);
    });
  }

  function renderTreemapSection(metrics) {
    const mode = uiState.appState.settings.treemapMetric || 'marketValue';
    dom['btn-treemap-market'].classList.toggle('active', mode === 'marketValue');
    dom['btn-treemap-invested'].classList.toggle('active', mode === 'invested');

    if (mode === 'marketValue') {
      dom['treemap-subtitle'].textContent = metrics.kpis.hasAnyMarketPrice
        ? (metrics.kpis.missingPriceCount > 0
            ? 'Tamaño según valor actual (coste invertido si falta precio) · Color según rentabilidad (%)'
            : 'Tamaño según valor actual (€) · Color según rentabilidad no realizada (%)')
        : 'Tamaño según capital invertido (sin precios cargados) · Color según rentabilidad (%)';
    } else {
      dom['treemap-subtitle'].textContent = 'Tamaño según capital invertido (€) · Color según rentabilidad no realizada (%)';
    }

    Treemap.renderTreemap(dom['treemap-container'], metrics.positions, mode);
  }

  function formatSplitRatioLabel(factor) {
    const f = Number(factor);
    if (!Number.isFinite(f) || f <= 0) return '';
    if (f >= 1 && Math.abs(f - Math.round(f)) < 1e-4) {
      return `${Math.round(f)}:1`;
    }
    if (f < 1) {
      const inv = 1 / f;
      if (Math.abs(inv - Math.round(inv)) < 1e-4) {
        return `1:${Math.round(inv)}`;
      }
    }
    return `×${String(f).replace('.', ',')}`;
  }

  // =========================================================================
  // Modal: Ajuste Manual de Coste de Adquisición por Activo
  // =========================================================================
  function setCostAdjError(msg) {
    if (msg) {
      dom['cost-adj-error'].textContent = msg;
      dom['cost-adj-error'].classList.remove('hidden');
      dom['cost-adj-amount'].classList.add('input-error');
    } else {
      dom['cost-adj-error'].textContent = '';
      dom['cost-adj-error'].classList.add('hidden');
      dom['cost-adj-amount'].classList.remove('input-error');
    }
  }

  function updateCostAdjAmountLabel() {
    const isTransfer = dom['cost-adj-mode-transfer'].checked;
    dom['cost-adj-amount-label'].textContent = isTransfer
      ? 'Coste manual de la transferencia (€)'
      : 'Capital invertido total de la posición (€)';
  }

  function openCostAdjustmentModal(symbol) {
    if (!uiState.lastMetrics) return;
    const active = getActiveProfile();
    if (!active) return;
    const pos = uiState.lastMetrics.positions.find((p) => p.symbol === symbol);
    if (!pos) return;

    uiState.editingCostSymbol = pos.symbol;
    setCostAdjError('');

    dom['cost-adj-title'].textContent = 'Ajustar coste de adquisición';
    dom['cost-adj-subtitle'].textContent = `${pos.name} (${pos.symbol})`;

    const existing = pos.costAdjustment;
    const hasEmptyTransfer = pos.emptyTransferCount > 0;

    // Resumen informativo
    const transferLine = hasEmptyTransfer
      ? `<div><strong>Transferencia sin importe:</strong> ${escapeHtml(formatShares(pos.emptyTransferShares))} participaciones (estimado CSV: ${fmtEur.format(pos.emptyTransferDefaultCost)})</div>`
      : `<div class="text-muted">Este activo no tiene filas de transferencia con <code>amount</code> vacío en este periodo.</div>`;

    dom['cost-adj-info'].innerHTML = `
      <div><strong>Participaciones actuales:</strong> ${escapeHtml(formatShares(pos.shares))}</div>
      <div><strong>Capital invertido actual:</strong> ${fmtEur.format(pos.invested)}</div>
      ${transferLine}
    `;

    dom['cost-adj-transfer-desc'].innerHTML = hasEmptyTransfer
      ? `Reemplaza solo el coste de la fila de transferencia (${escapeHtml(formatShares(pos.emptyTransferShares))}). Las compras posteriores hechas en Trade Republic se siguen sumando encima automáticamente.`
      : 'Reemplaza el coste de cualquier operación con <code>amount</code> vacío si existe. Las compras en Trade Republic se suman encima automáticamente.';

    // Seleccionar modo por defecto
    const initialMode = existing
      ? existing.mode
      : (hasEmptyTransfer ? 'transfer_only' : 'total_invested');

    dom['cost-adj-mode-transfer'].checked = initialMode === 'transfer_only';
    dom['cost-adj-mode-total'].checked = initialMode === 'total_invested';
    updateCostAdjAmountLabel();

    if (existing) {
      dom['cost-adj-amount'].value = formatEditablePrice(existing.amountEur);
      dom['cost-adj-note'].value = existing.note || '';
      dom['btn-cost-adj-remove'].classList.remove('hidden');
    } else {
      dom['cost-adj-amount'].value = '';
      dom['cost-adj-note'].value = '';
      dom['btn-cost-adj-remove'].classList.add('hidden');
    }

    dom['modal-cost-adjustment'].classList.remove('hidden');
    setTimeout(() => {
      dom['cost-adj-amount'].focus();
      if (existing) dom['cost-adj-amount'].select();
    }, 30);
  }

  function handleCostAdjFormSubmit(e) {
    e.preventDefault();
    setCostAdjError('');
    const active = getActiveProfile();
    const symbol = uiState.editingCostSymbol;
    if (!active || !symbol) return;

    const mode = dom['cost-adj-mode-transfer'].checked ? 'transfer_only' : 'total_invested';
    const raw = dom['cost-adj-amount'].value.trim();
    if (!raw) {
      setCostAdjError('Introduce el coste de adquisición en euros (ej. 250,00).');
      dom['cost-adj-amount'].focus();
      return;
    }

    // Permitir 0 € explícitamente (ej. activo recibido gratis / coste 0)
    const cleaned = raw.replace(/[€\s]/g, '');
    const normalized = cleaned.includes(',') && !cleaned.includes('.')
      ? cleaned.replace(',', '.')
      : cleaned.includes(',') && cleaned.includes('.') && cleaned.lastIndexOf(',') > cleaned.lastIndexOf('.')
        ? cleaned.replace(/\./g, '').replace(',', '.')
        : cleaned.replace(/,/g, '');
    const amountEur = Number.parseFloat(normalized);

    if (!Number.isFinite(amountEur) || amountEur < 0) {
      setCostAdjError('Introduce un importe numérico válido mayor o igual que 0.');
      dom['cost-adj-amount'].focus();
      return;
    }

    const note = dom['cost-adj-note'].value.trim();

    try {
      Storage.setCostAdjustment(uiState.appState, active.id, symbol, { mode, amountEur, note });
      closeModal('modal-cost-adjustment');
      renderDashboard();
      const modeLabel = mode === 'transfer_only' ? 'solo transferencia' : 'capital total';
      showToast(`Coste ajustado (${modeLabel}) para ${symbol}: ${fmtEur.format(amountEur)}.`, 'success');
    } catch (err) {
      setCostAdjError(err.message || 'No se pudo guardar el ajuste.');
    }
  }

  function handleRemoveCostAdjustment() {
    const active = getActiveProfile();
    const symbol = uiState.editingCostSymbol;
    if (!active || !symbol) return;

    Storage.clearCostAdjustment(uiState.appState, active.id, symbol);
    closeModal('modal-cost-adjustment');
    renderDashboard();
    showToast(`Ajuste manual eliminado para ${symbol}. Se restauró el cálculo del CSV.`, 'warning');
  }

  function buildCostAdjustedBadgeHtml(pos) {
    if (!pos.costAdjustmentApplied || !pos.costAdjustment) return '';
    const adj = pos.costAdjustment;
    const modeDesc = adj.mode === 'transfer_only' ? 'solo transferencia' : 'capital total';
    const notePart = adj.note ? ` · ${adj.note}` : '';
    const title = `Coste ajustado manualmente (${modeDesc}: ${fmtEur.format(adj.amountEur)})${notePart}`;
    return `<span class="pill pill-adjusted pill-compact" title="${escapeHtml(title)}">Coste ajustado</span>`;
  }

  function buildSplitBadgeHtml(pos) {
    if (!pos.appliedSplits || pos.appliedSplits.length === 0) return '';
    const ratio = formatSplitRatioLabel(pos.combinedSplitFactor);
    const details = pos.appliedSplits
      .map((s) => `${formatIsoDateShort(s.effectiveDate)} (${formatSplitRatioLabel(s.factor)}, ${s.source === 'auto' ? 'automático' : 'manual'})`)
      .join(' · ');
    return `<span class="pill pill-split pill-compact" title="Split aplicado: ${escapeHtml(details)}">Split ${escapeHtml(ratio)}</span>`;
  }

  // =========================================================================
  // Tablas: Posiciones Agregadas (con precio editable) e Histórico
  // =========================================================================
  function renderPositionsTable(positions) {
    const query = uiState.positionsSearch.trim().toLowerCase();
    let filtered = positions;

    if (query) {
      filtered = positions.filter(
        (p) =>
          p.name.toLowerCase().includes(query) ||
          p.symbol.toLowerCase().includes(query) ||
          p.assetClass.toLowerCase().includes(query)
      );
    }

    const { key, dir } = uiState.positionsSort;
    const multiplier = dir === 'asc' ? 1 : -1;
    const sorted = [...filtered].sort((a, b) => {
      const va = a[key];
      const vb = b[key];
      if (va === null && vb === null) return 0;
      if (va === null) return 1;
      if (vb === null) return -1;
      if (typeof va === 'string' && typeof vb === 'string') {
        return va.localeCompare(vb, 'es') * multiplier;
      }
      return ((Number(va) || 0) - (Number(vb) || 0)) * multiplier;
    });

    dom['positions-table'].querySelectorAll('th.sortable').forEach((th) => {
      const col = th.getAttribute('data-sort');
      const indicator = th.querySelector('.sort-indicator');
      if (col === key) {
        th.classList.add('sort-active');
        indicator.textContent = dir === 'asc' ? '▲' : '▼';
      } else {
        th.classList.remove('sort-active');
        indicator.textContent = '';
      }
    });

    const tbody = dom['positions-tbody'];
    tbody.innerHTML = '';

    if (sorted.length === 0) {
      tbody.innerHTML = '<tr><td colspan="6" class="text-muted" style="text-align:center;padding:1.5rem;">No hay posiciones que coincidan con el filtro.</td></tr>';
      return;
    }

    const frag = document.createDocumentFragment();
    sorted.forEach((pos) => {
      const tr = document.createElement('tr');
      const pillClass = getAssetClassPill(pos.assetClass);
      const splitBadge = buildSplitBadgeHtml(pos);
      const adjustedBadge = buildCostAdjustedBadgeHtml(pos);

      const isManual = pos.priceSource === 'manual';
      const priceInputValue = pos.currentPrice !== null ? formatEditablePrice(pos.currentPrice) : '';
      const priceTitle = isManual
        ? (pos.filePrice !== null
            ? `Precio manual (en precios.json: ${fmtEur.format(pos.filePrice)}). Edita o pulsa ↺ para restaurar.`
            : 'Precio introducido manualmente. Vacía o pulsa ↺ para borrar.')
        : (pos.priceSource === 'file'
            ? `Cargado desde precios.json${pos.ticker ? ` (${pos.ticker})` : ''}. Haz clic para corregir manualmente.`
            : 'Sin precio en precios.json. Introduce un precio manual en €.');

      const resetBtnHtml = isManual
        ? `<button type="button" class="btn-reset-price" data-reset-price="${escapeHtml(pos.symbol)}" title="${pos.filePrice !== null ? `Restaurar precio de precios.json (${fmtEur.format(pos.filePrice)})` : 'Quitar precio manual'}">↺</button>`
        : '';

      const pnlClass = pos.unrealizedPnL === null
        ? 'text-muted'
        : (pos.unrealizedPnL >= 0 ? 'text-positive' : 'text-negative');

      const marketValHtml = pos.marketValue !== null
        ? `<span class="pos-primary tabular-nums">${fmtEur.format(pos.marketValue)}</span>`
        : '<span class="pos-primary text-muted">—</span>';

      const pnlEurHtml = pos.unrealizedPnL !== null
        ? `<span class="pos-primary tabular-nums ${pnlClass}">${escapeHtml(formatSignedEur(pos.unrealizedPnL))}</span>`
        : '<span class="pos-primary text-muted">—</span>';

      const pnlPctHtml = pos.unrealizedPnLPct !== null
        ? `<span class="pos-secondary tabular-nums ${pnlClass}">${escapeHtml(formatSignedPct(pos.unrealizedPnLPct))}</span>`
        : '<span class="pos-secondary">—</span>';

      const costEditTitle = pos.costAdjustment
        ? `Editar ajuste manual de coste (${pos.costAdjustment.mode === 'transfer_only' ? 'solo transferencia' : 'capital total'}: ${fmtEur.format(pos.costAdjustment.amountEur)})`
        : 'Ajustar manualmente el coste de adquisición (€)';

      const closeDateSubHtml = isManual
        ? `<span class="pos-secondary">Manual${pos.priceDate ? ` · ${escapeHtml(formatIsoDateShort(pos.priceDate))}` : ''}</span>`
        : (pos.priceDate
            ? `<span class="pos-secondary">Cierre: ${escapeHtml(formatIsoDateShort(pos.priceDate))}</span>`
            : '<span class="pos-secondary">Sin fecha</span>');

      const feesSubText = pos.sellCount > 0
        ? `Com: ${fmtEur.format(pos.fees)} · Ventas: ${fmtEur.format(pos.grossSold)}`
        : `Com: ${fmtEur.format(pos.fees)}`;

      const tickerMeta = pos.ticker ? ` · ${pos.ticker}` : '';

      tr.innerHTML = `
        <td>
          <div class="asset-cell">
            <button type="button" class="asset-name-btn" data-inspect-symbol="${escapeHtml(pos.symbol)}" title="${escapeHtml(pos.name)} — Haz clic para ver el desglose de operaciones">${escapeHtml(pos.name)}</button>
            <div class="pos-asset-meta">
              <span class="pos-isin-code">${escapeHtml(pos.symbol)}${escapeHtml(tickerMeta)}</span>
              <span class="pill ${pillClass} pill-compact">${escapeHtml(pos.assetClass)}</span>
              ${splitBadge}${adjustedBadge}
            </div>
          </div>
        </td>
        <td class="text-right">
          <div class="pos-cell-stack">
            <span class="pos-primary tabular-nums">${formatShares(pos.shares)}</span>
            <span class="pos-secondary tabular-nums">P. medio: ${pos.avgBuyPrice > 0 ? fmtEur.format(pos.avgBuyPrice) : '—'}</span>
          </div>
        </td>
        <td class="text-right">
          <div class="price-cell-wrap">
            <div class="price-edit-cell">
              <input
                type="text"
                inputmode="decimal"
                class="price-input ${isManual ? 'is-manual' : ''}"
                data-price-isin="${escapeHtml(pos.symbol)}"
                value="${escapeHtml(priceInputValue)}"
                placeholder="Manual €"
                title="${escapeHtml(priceTitle)}"
                aria-label="Precio actual de ${escapeHtml(pos.name)}"
              />
              ${resetBtnHtml}
            </div>
            ${closeDateSubHtml}
          </div>
        </td>
        <td class="text-right">
          <div class="pos-cell-stack">
            <div class="invested-cell">
              <span class="pos-primary tabular-nums">${fmtEur.format(pos.invested)}</span>
              <button type="button" class="btn-edit-cost ${pos.costAdjustment ? 'is-adjusted' : ''}" data-edit-cost="${escapeHtml(pos.symbol)}" title="${escapeHtml(costEditTitle)}" aria-label="Ajustar coste de ${escapeHtml(pos.name)}">
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
                  <path d="M11 4H4a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2v-7"></path>
                  <path d="M18.5 2.5a2.121 2.121 0 0 1 3 3L12 15l-4 1 1-4 9.5-9.5z"></path>
                </svg>
              </button>
            </div>
            <span class="pos-secondary tabular-nums">${escapeHtml(feesSubText)}</span>
          </div>
        </td>
        <td class="text-right">
          <div class="pos-cell-stack">
            ${marketValHtml}
            <div class="weight-cell pos-secondary tabular-nums">
              <div class="weight-bar"><div class="weight-bar-fill" style="width:${Math.min(100, pos.weight)}%"></div></div>
              <span>${fmtPct.format(pos.weight)} %</span>
            </div>
          </div>
        </td>
        <td class="text-right">
          <div class="pos-cell-stack">
            ${pnlEurHtml}
            ${pnlPctHtml}
          </div>
        </td>
      `;
      frag.appendChild(tr);
    });
    tbody.appendChild(frag);
  }

  function handleInlinePriceCommit(inputEl) {
    const isin = inputEl.getAttribute('data-price-isin');
    if (!isin) return;
    const raw = inputEl.value.trim();

    if (!raw) {
      // Vaciar restaura precios.json o quita el precio manual
      const cleared = Storage.clearManualPrice(uiState.appState, isin);
      renderDashboard();
      if (cleared) showToast(`Precio manual eliminado para ${isin}.`, 'success');
      return;
    }

    const parsed = parseUserPriceInput(raw);
    if (Number.isNaN(parsed) || parsed === null) {
      showToast('Introduce un precio numérico válido mayor que 0 (ej. 123,45).', 'error');
      renderDashboard();
      return;
    }

    // Si coincide exactamente con el precio de precios.json, limpiar override manual para no marcarlo como manual
    const fileEntry = uiState.appState.marketPrices && uiState.appState.marketPrices[isin];
    if (fileEntry && Math.abs(fileEntry.precio - parsed) < 1e-6) {
      Storage.clearManualPrice(uiState.appState, isin);
      renderDashboard();
      return;
    }

    Storage.setManualPrice(uiState.appState, isin, parsed);
    renderDashboard();
    showToast(`Precio manual guardado para ${isin}: ${fmtEur.format(parsed)}.`, 'success');
  }

  function getAssetClassPill(assetClass) {
    const c = String(assetClass || '').toUpperCase();
    if (c === 'STOCK') return 'pill-stock';
    if (c === 'FUND' || c === 'ETF') return 'pill-fund';
    if (c === 'CRYPTO') return 'pill-crypto';
    return 'pill-other';
  }

  function getTypeBadge(type) {
    if (type === 'BUY') return '<span class="pill pill-buy">BUY</span>';
    if (type === 'SELL') return '<span class="pill pill-sell">SELL</span>';
    if (type === 'TRANSFER_IN') return '<span class="pill pill-crypto">TRANSFER IN</span>';
    if (type === 'TRANSFER_OUT') return '<span class="pill pill-sell">TRANSFER OUT</span>';
    if (type === 'BENEFITS_SAVEBACK') return '<span class="pill pill-other">SAVEBACK</span>';
    if (type === 'STOCKPERK') return '<span class="pill pill-other">STOCKPERK</span>';
    if (type === 'DIVIDEND') return '<span class="pill pill-dividend">DIVIDEND</span>';
    if (type === 'INTEREST_PAYMENT') return '<span class="pill pill-interest">INTEREST</span>';
    return `<span class="pill pill-other">${escapeHtml(type)}</span>`;
  }

  function populateTxAssetFilter(transactions) {
    const select = dom['tx-filter-asset'];
    const prevValue = uiState.txFilterAsset;
    const assetsMap = new Map();

    transactions.forEach((tx) => {
      const key = tx.symbol || tx.name;
      if (key && !assetsMap.has(key)) {
        assetsMap.set(key, tx.symbol ? `${tx.name} (${tx.symbol})` : tx.name);
      }
    });

    const sortedAssets = Array.from(assetsMap.entries()).sort((a, b) => a[1].localeCompare(b[1], 'es'));
    select.innerHTML = '<option value="ALL">Todos los activos</option>';
    sortedAssets.forEach(([key, label]) => {
      const opt = document.createElement('option');
      opt.value = key;
      opt.textContent = label.length > 48 ? `${label.slice(0, 47)}…` : label;
      select.appendChild(opt);
    });

    if (prevValue !== 'ALL' && assetsMap.has(prevValue)) {
      select.value = prevValue;
    } else {
      uiState.txFilterAsset = 'ALL';
      select.value = 'ALL';
    }
  }

  function renderTransactionsTable(transactions) {
    const assetFilter = uiState.txFilterAsset;
    const typeFilter = uiState.txFilterType;
    const query = uiState.txSearch.trim().toLowerCase();

    const filtered = transactions.filter((tx) => {
      if (assetFilter !== 'ALL') {
        const key = tx.symbol || tx.name;
        if (key !== assetFilter) return false;
      }
      if (typeFilter !== 'ALL' && tx.type !== typeFilter) return false;
      if (query) {
        const hay = `${tx.date} ${tx.isoDate} ${tx.name} ${tx.symbol} ${tx.type} ${tx.transactionId || ''}`.toLowerCase();
        if (!hay.includes(query)) return false;
      }
      return true;
    });

    dom['tx-count-subtitle'].textContent = `${plural(filtered.length, 'operación', 'operaciones')} mostradas`;

    const tbody = dom['tx-tbody'];
    tbody.innerHTML = '';

    if (filtered.length === 0) {
      tbody.innerHTML = '<tr><td colspan="8" class="text-muted" style="text-align:center;padding:1.5rem;">Sin operaciones para los filtros actuales.</td></tr>';
      dom['tx-pagination'].classList.add('hidden');
      return;
    }

    const slice = filtered.slice(0, uiState.txVisibleLimit);
    const frag = document.createDocumentFragment();
    slice.forEach((tx) => {
      const tr = document.createElement('tr');
      tr.innerHTML = `
        <td class="tabular-nums" style="white-space:nowrap;">${escapeHtml(formatDateExact(tx))}</td>
        <td>${getTypeBadge(tx.type)}</td>
        <td>
          <div class="asset-cell">
            <span class="asset-name" title="${escapeHtml(tx.name)}">${escapeHtml(tx.name)}</span>
            ${tx.symbol ? `<span class="asset-sub">${escapeHtml(tx.symbol)}</span>` : ''}
          </div>
        </td>
        <td><span class="pill ${getAssetClassPill(tx.assetClass)}">${escapeHtml(tx.assetClass)}</span></td>
        <td class="text-right tabular-nums">${tx.shares > 0 ? formatShares(tx.shares) : '—'}</td>
        <td class="text-right tabular-nums">${tx.price > 0 ? fmtEur.format(tx.price) : '—'}</td>
        <td class="text-right tabular-nums"><strong>${fmtEur.format(tx.amount)}</strong></td>
        <td class="text-right tabular-nums text-muted">${tx.fee > 0 ? fmtEur.format(tx.fee) : '0,00 €'}</td>
      `;
      frag.appendChild(tr);
    });
    tbody.appendChild(frag);

    if (filtered.length > slice.length) {
      dom['tx-pagination'].classList.remove('hidden');
      dom['tx-pagination-info'].textContent = `Mostrando ${slice.length} de ${filtered.length} operaciones`;
    } else {
      dom['tx-pagination'].classList.add('hidden');
    }
  }

  // =========================================================================
  // Importación CSV (Incremental + Deduplicación)
  // =========================================================================
  async function handleCSVFiles(fileList) {
    const files = Array.from(fileList || []).filter((f) => f && f.name.toLowerCase().endsWith('.csv'));
    if (files.length === 0) {
      showToast('Selecciona al menos un archivo .csv válido.', 'warning');
      return;
    }

    const activeProfile = getActiveProfile();
    if (!activeProfile) {
      showToast('Crea primero un perfil antes de importar un CSV.', 'warning');
      openProfileModal('create');
      return;
    }

    let totalAdded = 0;
    let totalDuplicates = 0;
    let totalIgnored = 0;
    let totalPerks = 0;
    const errors = [];

    for (const file of files) {
      try {
        const text = await file.text();
        const { transactions, stats } = CSVParser.parseTradeRepublicCSV(text, file.name);
        const mergeRes = Storage.mergeTransactions(uiState.appState, activeProfile.id, transactions);

        totalAdded += mergeRes.added;
        totalDuplicates += mergeRes.duplicates;
        totalIgnored += stats.ignoredNonInvestment;
        totalPerks += stats.detectedPerks;
      } catch (err) {
        errors.push(err.message || `Error procesando ${file.name}`);
      }
    }

    const summaryHtml = `
      <strong>Importación completada en «${escapeHtml(activeProfile.name)}»</strong>
      <ul>
        <li><strong>${totalAdded}</strong> operaciones nuevas añadidas (TRADING / DIVIDEND / INTEREST)</li>
        <li><strong>${totalDuplicates}</strong> duplicados omitidos automáticamente</li>
        <li><strong>${totalIgnored}</strong> filas no inversión ignoradas (tarjetas, ingresos, etc.)</li>
        ${totalPerks > 0 ? `<li><strong>${totalPerks}</strong> eventos de <code>BENEFITS_SAVEBACK</code> / <code>STOCKPERK</code> importados (participaciones sumadas a cartera)</li>` : ''}
        ${errors.map((e) => `<li style="color:var(--rose)">Error: ${escapeHtml(e)}</li>`).join('')}
      </ul>
    `;

    dom['import-result-box'].innerHTML = summaryHtml;
    dom['import-result-box'].classList.remove('hidden');

    if (errors.length > 0 && totalAdded === 0) {
      showToast(errors[0], 'error');
    } else if (totalAdded > 0) {
      showToast(`+${totalAdded} operaciones importadas en ${activeProfile.name} (${totalDuplicates} duplicados omitidos).`, 'success');
    } else {
      showToast(`No había operaciones nuevas (${totalDuplicates} duplicados omitidos).`, 'warning');
    }

    uiState.txVisibleLimit = 60;
    renderDashboard();
  }

  // =========================================================================
  // Modales: Importar y Configuración / Perfiles / Splits
  // =========================================================================
  function openModal(id) {
    const modal = dom[id];
    if (!modal) return;

    if (id === 'modal-import') {
      const active = getActiveProfile();
      if (!active) {
        openProfileModal('create');
        return;
      }
      dom['import-target-profile-name'].textContent = active.name;
      dom['import-result-box'].classList.add('hidden');
      dom['import-result-box'].innerHTML = '';
    } else if (id === 'modal-settings') {
      renderSettingsModal();
    }

    modal.classList.remove('hidden');
  }

  function closeModal(id) {
    const modal = dom[id];
    if (modal) modal.classList.add('hidden');
  }

  function renderSettingsModal() {
    const state = uiState.appState;

    // 1. Perfiles
    const listEl = dom['profiles-list'];
    listEl.innerHTML = '';

    if (state.profiles.length === 0) {
      listEl.innerHTML = '<div class="profile-item"><span class="text-muted">Todavía no has creado ningún perfil. Pulsa «+ Nuevo perfil» para empezar.</span></div>';
    } else {
      state.profiles.forEach((p) => {
        const stats = Storage.getProfileStats(state, p.id);
        const isActive = state.activeProfileId === p.id;
        const row = document.createElement('div');
        row.className = 'profile-item';
        row.innerHTML = `
          <div class="profile-item-left">
            <span class="class-dot" style="background:${escapeHtml(p.color)};width:11px;height:11px;border-radius:50%;"></span>
            <div>
              <div class="profile-item-name">
                <span>${escapeHtml(p.name)}</span>
                ${isActive ? '<span class="pill pill-buy">Activo</span>' : ''}
              </div>
              <div class="profile-item-meta">${plural(stats.investmentOps, 'operación', 'operaciones')} guardadas</div>
            </div>
          </div>
          <div class="profile-item-actions">
            ${!isActive ? `<button type="button" class="btn btn-ghost btn-sm" data-select-profile="${escapeHtml(p.id)}">Abrir</button>` : ''}
            <button type="button" class="btn btn-ghost btn-sm" data-rename-profile="${escapeHtml(p.id)}">Renombrar</button>
            <button type="button" class="btn btn-danger btn-sm" data-delete-profile="${escapeHtml(p.id)}">Eliminar perfil</button>
          </div>
        `;
        listEl.appendChild(row);
      });
    }

    // 2. Splits de acciones (manuales + automáticos desde precios.js)
    const splitsEl = dom['splits-list'];
    splitsEl.innerHTML = '';
    const effectiveSplits = Finance.mergeAutomaticAndManualSplits(
      state.stockSplits,
      state.marketPrices,
      global.PRECIOS_DATA
    );
    const knownAssetsMap = new Map(Storage.getAllKnownAssets(state).map((a) => [a.isin, a.name]));

    if (effectiveSplits.length === 0) {
      splitsEl.innerHTML = '<div class="profile-item"><span class="text-muted">No hay splits registrados ni detectados en precios.js. Puedes añadir uno manualmente si lo necesitas.</span></div>';
    } else {
      effectiveSplits.forEach((s) => {
        const assetName = knownAssetsMap.get(s.isin);
        const isAuto = s.source === 'auto';
        const noteStr = !isAuto && s.note ? ` · ${s.note}` : '';
        const sourceBadge = isAuto
          ? '<span class="pill pill-fund">Automático</span>'
          : '<span class="pill pill-buy">Manual</span>';
        const actionHtml = isAuto
          ? '<span class="text-muted" style="font-size:0.75rem;">Desde precios.js</span>'
          : `<button type="button" class="btn btn-danger btn-sm" data-delete-split="${escapeHtml(s.id)}">Eliminar</button>`;

        const row = document.createElement('div');
        row.className = 'profile-item';
        row.innerHTML = `
          <div class="profile-item-left">
            <span class="pill pill-crypto">${escapeHtml(formatSplitRatioLabel(s.factor))}</span>
            <div>
              <div class="profile-item-name">
                <code>${escapeHtml(s.isin)}</code>
                ${sourceBadge}
                ${assetName && assetName !== s.isin ? `<span class="text-muted" style="font-size:0.8rem;">${escapeHtml(assetName)}</span>` : ''}
              </div>
              <div class="profile-item-meta">Fecha efectiva: ${escapeHtml(formatIsoDateShort(s.effectiveDate))}${escapeHtml(noteStr)}</div>
            </div>
          </div>
          <div class="profile-item-actions">
            ${actionHtml}
          </div>
        `;
        splitsEl.appendChild(row);
      });
    }

    // 3. Zona de borrado y backup
    const active = getActiveProfile();
    if (!active) {
      dom['btn-clear-profile'].disabled = true;
      dom['btn-clear-profile'].textContent = 'Borrar histórico';
      dom['danger-profile-desc'].textContent = 'No hay ningún perfil activo.';
    } else {
      const stats = Storage.getProfileStats(state, active.id);
      dom['btn-clear-profile'].disabled = stats.totalRecords === 0;
      dom['btn-clear-profile'].textContent = `Borrar histórico (${stats.investmentOps})`;
      dom['danger-profile-desc'].textContent = `Elimina únicamente las operaciones guardadas de «${active.name}», manteniendo el perfil creado.`;
    }

    const totals = Storage.getTotalAppStats(state);
    const hasAnyAppState = totals.profileCount > 0 || totals.splitsCount > 0 || Object.keys(state.marketPrices || {}).length > 0;
    dom['btn-reset-all'].disabled = !hasAnyAppState;
    dom['btn-export-backup'].disabled = !hasAnyAppState;
  }

  function exportBackupJSON() {
    const payload = Storage.exportBackupPayload(uiState.appState);
    const blob = new Blob([JSON.stringify(payload, null, 2)], { type: 'application/json;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    const dateStamp = new Date().toISOString().slice(0, 10);
    a.href = url;
    a.download = `tr-portfolio-backup-${dateStamp}.json`;
    document.body.appendChild(a);
    a.click();
    a.remove();
    URL.revokeObjectURL(url);
    showToast('Copia de seguridad descargada (incluye perfiles, precios y splits).', 'success');
  }

  async function restoreBackupFile(file) {
    if (!file) return;
    try {
      const text = await file.text();
      const restoredState = Storage.parseAndValidateBackup(text);

      const profileLines = restoredState.profiles.length > 0
        ? restoredState.profiles
            .map((p) => {
              const st = Storage.getProfileStats(restoredState, p.id);
              return `<li><strong>${escapeHtml(p.name)}</strong>: ${plural(st.investmentOps, 'operación', 'operaciones')}</li>`;
            })
            .join('')
        : '<li>Sin perfiles</li>';

      const splitsCount = (restoredState.stockSplits || []).length;
      const pricesCount = Object.keys(restoredState.marketPrices || {}).length;
      const costAdjCount = Object.values(restoredState.costAdjustmentsByProfile || {}).reduce(
        (acc, map) => acc + Object.keys(map || {}).length,
        0
      );

      const confirmed = await openConfirmModal({
        title: 'Restaurar copia de seguridad',
        message: '¿Deseas restaurar esta copia de seguridad? Reemplazará los perfiles, transacciones, precios, splits y ajustes de coste actuales de este navegador.',
        detailsHtml: `
          <div><strong>Contenido del backup:</strong></div>
          <ul style="margin:0.35rem 0 0;padding-left:1.2rem;">
            ${profileLines}
            <li><strong>Splits registrados:</strong> ${splitsCount}</li>
            <li><strong>Precios guardados:</strong> ${pricesCount}</li>
            <li><strong>Ajustes manuales de coste:</strong> ${costAdjCount}</li>
          </ul>
        `,
        confirmText: 'Restaurar backup',
        variant: 'primary'
      });

      if (!confirmed) return;

      uiState.appState = restoredState;
      Storage.saveState(uiState.appState);
      applyTheme(uiState.appState.settings.theme);
      uiState.selectedYear = 'ALL';
      uiState.txFilterAsset = 'ALL';
      uiState.txFilterType = 'ALL';
      if (!dom['modal-settings'].classList.contains('hidden')) {
        renderSettingsModal();
      }
      renderDashboard();
      showToast('Copia de seguridad restaurada con éxito.', 'success');
    } catch (err) {
      showToast(err.message || 'No se pudo restaurar el backup.', 'error');
    }
  }

  function loadDemoCSVForActiveProfile() {
    const active = getActiveProfile();
    if (!active) return;

    const demoCSV = [
      'transaction_id,date,category,type,asset_class,name,symbol,shares,price,amount,fee,tax,currency',
      'tx-demo-001,2024-02-16T09:15:00+0100,TRADING,BUY,FUND,"iShares Core S&P 500 UCITS ETF USD (Acc)",IE00B5BMR087,1.0000,500.00,-500.00,0.00,0.00,EUR',
      'tx-demo-002,2024-04-16T09:15:00+0200,TRADING,BUY,FUND,"iShares Core S&P 500 UCITS ETF USD (Acc)",IE00B5BMR087,0.9524,525.00,-500.00,0.00,0.00,EUR',
      'tx-demo-003,2024-06-10T11:30:00+0200,TRADING,BUY,STOCK,"Apple, Inc.",US0378331005,2.0000,192.50,-385.00,-1.00,0.00,EUR',
      'tx-demo-004,2024-09-12T10:00:00+0200,INCOME,DIVIDEND,STOCK,"Apple, Inc.",US0378331005,0,0,1.45,0.00,-0.22,EUR',
      'tx-demo-005,2024-11-18T09:20:00+0100,TRADING,BUY,STOCK,"Microsoft Corp.",US5949181045,1.0000,395.00,-395.00,-1.00,0.00,EUR',
      'tx-demo-006,2024-12-01T08:00:00+0100,OTHER,CARD_TRANSACTION,CASH,"Supermercado Local",,0,0,-48.20,0.00,0.00,EUR',
      'tx-demo-007,2025-01-16T09:15:00+0100,TRADING,BUY,FUND,"iShares Physical Gold ETC",IE00B4ND3602,8.0000,56.25,-450.00,0.00,0.00,EUR',
      'tx-demo-008,2025-03-16T09:15:00+0100,TRADING,BUY,STOCK,"BYD Co. Ltd.",CNE100000296,10.0000,19.50,-195.00,-1.00,0.00,EUR',
      'tx-demo-009,2025-05-02T14:22:00+0200,TRADING,BUY,STOCK,"Apple, Inc.",US0378331005,1.5000,205.00,-307.50,-1.00,0.00,EUR',
      'tx-demo-010,2025-06-30T23:59:00+0200,INCOME,INTEREST_PAYMENT,CASH,"Intereses efectivo",,0,0,18.40,0.00,-3.50,EUR',
      'tx-demo-011,2025-08-15T10:00:00+0200,INCOME,DIVIDEND,STOCK,"Apple, Inc.",US0378331005,0,0,3.20,0.00,-0.48,EUR',
      'tx-demo-012,2025-10-02T09:00:00+0200,BENEFITS,BENEFITS_SAVEBACK,FUND,"iShares Core S&P 500 UCITS ETF USD (Acc)",IE00B5BMR087,0.0250,600.00,15.00,0.00,0.00,EUR',
      'tx-demo-013,2026-01-16T09:15:00+0100,TRADING,BUY,STOCK,"Tesla Inc.",US88160R1014,1.5000,320.00,-480.00,-1.00,0.00,EUR'
    ].join('\n');

    const { transactions } = CSVParser.parseTradeRepublicCSV(demoCSV, 'demo-trade-republic.csv');
    const res = Storage.mergeTransactions(uiState.appState, active.id, transactions);
    showToast(`Cargadas ${res.added} operaciones de prueba en «${active.name}».`, 'success');
    renderDashboard();
  }

  // =========================================================================
  // Binding de Eventos
  // =========================================================================
  function bindEvents() {
    // Selector de perfil
    dom['profile-select'].addEventListener('change', (e) => {
      uiState.appState.activeProfileId = e.target.value;
      Storage.saveState(uiState.appState);
      uiState.selectedYear = 'ALL';
      uiState.txFilterAsset = 'ALL';
      uiState.txFilterType = 'ALL';
      uiState.txSearch = '';
      uiState.positionsSearch = '';
      dom['tx-search'].value = '';
      dom['positions-search'].value = '';
      uiState.txVisibleLimit = 60;
      renderDashboard();
    });

    // Crear / Renombrar perfil
    dom['btn-new-profile-top'].addEventListener('click', () => openProfileModal('create'));
    dom['btn-create-first-profile'].addEventListener('click', () => openProfileModal('create'));
    dom['btn-new-profile-settings'].addEventListener('click', () => openProfileModal('create'));
    dom['btn-rename-active-profile'].addEventListener('click', () => {
      const active = getActiveProfile();
      if (active) openProfileModal('rename', active.id);
    });

    dom['profile-form'].addEventListener('submit', handleProfileFormSubmit);
    dom['profile-form-name'].addEventListener('input', () => setProfileFormError(''));
    dom['profile-form-color'].addEventListener('input', (e) => renderColorSwatches(e.target.value));

    // Recargar precios (recarga la página para releer precios.js tras ejecutar actualizar_precios.py)
    dom['btn-reload-prices'].addEventListener('click', () => {
      global.location.reload();
    });

    // Selector de pestañas (Resumen / Rebalanceo / Fiscalidad)
    [dom['tab-btn-overview'], dom['tab-btn-rebalance'], dom['tab-btn-fiscal']].forEach((btn) => {
      btn.addEventListener('click', () => {
        uiState.activeTab = btn.getAttribute('data-tab') || 'overview';
        applyActiveTab();
      });
    });

    // Toggle gráfico de ingresos pasivos (Todos / Dividendos / Intereses)
    [dom['btn-passive-all'], dom['btn-passive-div'], dom['btn-passive-int']].forEach((btn) => {
      btn.addEventListener('click', () => {
        uiState.appState.settings.passiveChartMode = btn.getAttribute('data-passive-mode') || 'all';
        Storage.saveState(uiState.appState);
        renderPassiveIncomeSection(Storage.getProfileTransactions(uiState.appState));
      });
    });

    // Controles de pestaña Rebalanceo (Target Allocation)
    dom['rebalance-contribution-input'].addEventListener('input', (e) => {
      uiState.rebalanceContributionEur = Math.max(0, Number(e.target.value) || 0);
      const active = getActiveProfile();
      if (active && uiState.lastMetrics) {
        renderRebalanceTab(active, Storage.getProfileTransactions(uiState.appState, active.id), uiState.lastMetrics);
      }
    });

    document.querySelectorAll('[data-rebalance-preset]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const val = Number(btn.getAttribute('data-rebalance-preset')) || 0;
        uiState.rebalanceContributionEur = val;
        dom['rebalance-contribution-input'].value = String(val);
        const active = getActiveProfile();
        if (active && uiState.lastMetrics) {
          renderRebalanceTab(active, Storage.getProfileTransactions(uiState.appState, active.id), uiState.lastMetrics);
        }
      });
    });

    dom['rebalance-tbody'].addEventListener('change', (e) => {
      if (!e.target || !e.target.classList.contains('target-pct-input')) return;
      const active = getActiveProfile();
      if (!active) return;
      const isin = e.target.getAttribute('data-target-isin');
      const val = Math.max(0, Math.min(100, Number(e.target.value) || 0));
      try {
        Storage.setProfileTargetAllocation(uiState.appState, active.id, isin, val);
        if (uiState.lastMetrics) {
          renderRebalanceTab(active, Storage.getProfileTransactions(uiState.appState, active.id), uiState.lastMetrics);
        }
      } catch (err) {
        showToast(err.message || 'Porcentaje objetivo no válido.', 'error');
      }
    });

    dom['btn-rebalance-match-current'].addEventListener('click', () => {
      const active = getActiveProfile();
      if (!active || !uiState.lastMetrics) return;
      const allTxs = Storage.getProfileTransactions(uiState.appState, active.id);
      const fullMetrics = Finance.computeDashboardMetrics(allTxs, 'ALL', {
        includeInterest: uiState.appState.settings.includeInterest,
        includePerksAsInvested: uiState.appState.settings.includePerksAsInvested,
        marketPrices: uiState.appState.marketPrices,
        manualPrices: uiState.appState.manualPrices,
        stockSplits: uiState.appState.stockSplits,
        costAdjustments: Storage.getProfileCostAdjustments(uiState.appState, active.id)
      });
      const map = {};
      let sum = 0;
      const open = fullMetrics.positions.filter((p) => p.shares > 1e-8);
      open.forEach((p, idx) => {
        if (idx === open.length - 1) {
          map[p.symbol] = Math.max(0, Math.round((100 - sum) * 100) / 100);
        } else {
          const w = Math.round(p.weight * 100) / 100;
          map[p.symbol] = w;
          sum += w;
        }
      });
      Storage.setProfileTargetAllocationsBulk(uiState.appState, active.id, map);
      renderRebalanceTab(active, allTxs, uiState.lastMetrics);
      showToast('Objetivos igualados a los pesos actuales de la cartera.', 'success');
    });

    dom['btn-rebalance-clear'].addEventListener('click', () => {
      const active = getActiveProfile();
      if (!active) return;
      Storage.clearProfileTargetAllocations(uiState.appState, active.id);
      if (uiState.lastMetrics) {
        renderRebalanceTab(active, Storage.getProfileTransactions(uiState.appState, active.id), uiState.lastMetrics);
      }
      showToast('Objetivos de rebalanceo reiniciados.', 'warning');
    });

    // Selector de año fiscal (pestaña Fiscalidad / Cerradas)
    dom['fiscal-year-select'].addEventListener('change', (e) => {
      uiState.fiscalYear = e.target.value;
      const active = getActiveProfile();
      if (active) {
        renderFiscalTab(active, Storage.getProfileTransactions(uiState.appState, active.id));
      }
    });

    // Toggle Donut (Valor actual vs Invertido)
    [dom['btn-donut-market'], dom['btn-donut-invested']].forEach((btn) => {
      btn.addEventListener('click', () => {
        const mode = btn.getAttribute('data-donut-mode');
        uiState.appState.settings.donutMetric = mode;
        Storage.saveState(uiState.appState);
        if (uiState.lastMetrics) renderCharts(uiState.lastMetrics);
      });
    });

    // Toggle Treemap (Valor actual vs Capital invertido)
    [dom['btn-treemap-market'], dom['btn-treemap-invested']].forEach((btn) => {
      btn.addEventListener('click', () => {
        const mode = btn.getAttribute('data-treemap-mode');
        uiState.appState.settings.treemapMetric = mode;
        Storage.saveState(uiState.appState);
        if (uiState.lastMetrics) renderTreemapSection(uiState.lastMetrics);
      });
    });

    // Splits: botón rápido en tabla posiciones + botón en Configuración + formulario modal
    dom['btn-open-splits-quick'].addEventListener('click', () => {
      openModal('modal-settings');
      setTimeout(() => {
        if (dom['settings-splits-section']) {
          dom['settings-splits-section'].scrollIntoView({ behavior: 'smooth', block: 'start' });
        }
      }, 60);
    });

    dom['btn-new-split'].addEventListener('click', openSplitModal);
    dom['split-isin-select'].addEventListener('change', (e) => {
      const isManual = e.target.value === '__MANUAL__';
      dom['split-isin-manual-group'].classList.toggle('hidden', !isManual);
      if (isManual) dom['split-isin-manual'].focus();
      setSplitFormError('');
    });
    dom['split-form'].addEventListener('submit', handleSplitFormSubmit);

    dom['splits-list'].addEventListener('click', (e) => {
      const btn = e.target.closest('button[data-delete-split]');
      if (!btn) return;
      confirmAndDeleteSplit(btn.getAttribute('data-delete-split'));
    });

    // Ajuste manual de coste de adquisición
    dom['cost-adj-form'].addEventListener('submit', handleCostAdjFormSubmit);
    dom['cost-adj-amount'].addEventListener('input', () => setCostAdjError(''));
    dom['cost-adj-mode-transfer'].addEventListener('change', updateCostAdjAmountLabel);
    dom['cost-adj-mode-total'].addEventListener('change', updateCostAdjAmountLabel);
    dom['btn-cost-adj-remove'].addEventListener('click', handleRemoveCostAdjustment);

    // Edición inline de precio actual + restauración de precio + desglose + ajuste de coste en tabla de posiciones
    dom['positions-tbody'].addEventListener('change', (e) => {
      if (e.target && e.target.classList.contains('price-input')) {
        handleInlinePriceCommit(e.target);
      }
    });

    dom['positions-tbody'].addEventListener('keydown', (e) => {
      if (e.key === 'Enter' && e.target && e.target.classList.contains('price-input')) {
        e.preventDefault();
        e.target.blur(); // dispara change si cambió
      }
    });

    dom['positions-tbody'].addEventListener('click', (e) => {
      const inspectBtn = e.target.closest('button[data-inspect-symbol]');
      if (inspectBtn) {
        openAssetDetailModal(inspectBtn.getAttribute('data-inspect-symbol'));
        return;
      }

      const editCostBtn = e.target.closest('button[data-edit-cost]');
      if (editCostBtn) {
        openCostAdjustmentModal(editCostBtn.getAttribute('data-edit-cost'));
        return;
      }

      const btn = e.target.closest('button[data-reset-price]');
      if (!btn) return;
      const isin = btn.getAttribute('data-reset-price');
      Storage.clearManualPrice(uiState.appState, isin);
      renderDashboard();
      const hasFile = Boolean(uiState.appState.marketPrices && uiState.appState.marketPrices[isin]);
      showToast(
        hasFile
          ? `Precio restaurado desde precios.json para ${isin}.`
          : `Precio manual borrado para ${isin}.`,
        'success'
      );
    });

    // Selector de año
    dom['year-select'].addEventListener('change', (e) => {
      uiState.selectedYear = e.target.value;
      uiState.txVisibleLimit = 60;
      renderDashboard();
    });

    // Checkbox intereses de liquidez
    dom['chk-include-interest'].addEventListener('change', (e) => {
      uiState.appState.settings.includeInterest = e.target.checked;
      Storage.saveState(uiState.appState);
      renderDashboard();
    });

    // Checkbox incluir Saveback/Stockperk como capital invertido
    dom['chk-include-perks-cost'].addEventListener('change', (e) => {
      uiState.appState.settings.includePerksAsInvested = e.target.checked;
      Storage.saveState(uiState.appState);
      renderDashboard();
    });

    // Borrar histórico desde barra de contexto
    dom['btn-clear-history-bar'].addEventListener('click', () => {
      const active = getActiveProfile();
      if (active) confirmAndClearProfileHistory(active.id);
    });

    // Toggle tema claro/oscuro
    dom['btn-theme-toggle'].addEventListener('click', () => {
      const next = uiState.appState.settings.theme === 'dark' ? 'light' : 'dark';
      uiState.appState.settings.theme = next;
      Storage.saveState(uiState.appState);
      applyTheme(next);
      if (uiState.lastMetrics) {
        renderCharts(uiState.lastMetrics);
        renderSimulatorProjection();
      }
    });

    // Controles interactivos del Simulador / Proyección de Cartera
    dom['sim-initial-slider'].addEventListener('input', (e) => {
      uiState.simDirty = true;
      uiState.simParams.initialCapital = Math.max(0, Number(e.target.value) || 0);
      dom['sim-initial-input'].value = String(uiState.simParams.initialCapital);
      renderSimulatorProjection();
    });
    dom['sim-initial-input'].addEventListener('input', (e) => {
      uiState.simDirty = true;
      const val = Math.max(0, Number(e.target.value) || 0);
      uiState.simParams.initialCapital = val;
      if (val > Number(dom['sim-initial-slider'].max)) {
        dom['sim-initial-slider'].max = String(Math.ceil((val * 1.5) / 5000) * 5000);
      }
      dom['sim-initial-slider'].value = String(val);
      renderSimulatorProjection();
    });

    dom['sim-contrib-slider'].addEventListener('input', (e) => {
      uiState.simDirty = true;
      uiState.simParams.annualContribution = Math.max(0, Number(e.target.value) || 0);
      dom['sim-contrib-input'].value = String(uiState.simParams.annualContribution);
      renderSimulatorProjection();
    });
    dom['sim-contrib-input'].addEventListener('input', (e) => {
      uiState.simDirty = true;
      const val = Math.max(0, Number(e.target.value) || 0);
      uiState.simParams.annualContribution = val;
      if (val > Number(dom['sim-contrib-slider'].max)) {
        dom['sim-contrib-slider'].max = String(Math.ceil((val * 1.5) / 1000) * 1000);
      }
      dom['sim-contrib-slider'].value = String(val);
      renderSimulatorProjection();
    });

    dom['sim-rate-slider'].addEventListener('input', (e) => {
      uiState.simDirty = true;
      uiState.simParams.annualRatePct = Number(e.target.value) || 0;
      dom['sim-rate-input'].value = String(uiState.simParams.annualRatePct);
      renderSimulatorProjection();
    });
    dom['sim-rate-input'].addEventListener('input', (e) => {
      uiState.simDirty = true;
      const val = Math.max(-10, Math.min(30, Number(e.target.value) || 0));
      uiState.simParams.annualRatePct = val;
      dom['sim-rate-slider'].value = String(val);
      renderSimulatorProjection();
    });

    dom['sim-years-slider'].addEventListener('input', (e) => {
      uiState.simDirty = true;
      uiState.simParams.years = Math.max(1, Math.min(60, Math.round(Number(e.target.value) || 15)));
      dom['sim-years-input'].value = String(uiState.simParams.years);
      renderSimulatorProjection();
    });
    dom['sim-years-input'].addEventListener('input', (e) => {
      uiState.simDirty = true;
      const val = Math.max(1, Math.min(60, Math.round(Number(e.target.value) || 15)));
      uiState.simParams.years = val;
      dom['sim-years-slider'].value = String(val);
      renderSimulatorProjection();
    });

    [dom['btn-sim-conservative'], dom['btn-sim-moderate'], dom['btn-sim-historical']].forEach((btn) => {
      btn.addEventListener('click', () => {
        const rateStr = btn.getAttribute('data-sim-rate');
        if (btn.disabled || rateStr === null) return;
        uiState.simDirty = true;
        const rate = Number(rateStr);
        uiState.simParams.annualRatePct = rate;
        dom['sim-rate-slider'].value = String(rate);
        dom['sim-rate-input'].value = String(rate);
        renderSimulatorProjection();
      });
    });

    dom['btn-sim-reset'].addEventListener('click', () => {
      if (!uiState.simBaseline) return;
      uiState.simDirty = false;
      uiState.simParams = {
        initialCapital: uiState.simBaseline.initialCapital,
        annualContribution: uiState.simBaseline.annualContribution,
        annualRatePct: uiState.simBaseline.defaultRatePct,
        years: uiState.simBaseline.defaultYears
      };
      syncSimulatorInputsFromParams();
      renderSimulatorProjection();
      showToast('Simulador restablecido a los datos reales del perfil.', 'success');
    });

    // Selectores de rango Trade Republic (1D | 1S | 1M | YTD | 1A | Todo)
    dom['hero-range-pills'].addEventListener('click', (e) => {
      const btn = e.target.closest('.tr-range-pill');
      if (!btn) return;
      const range = btn.getAttribute('data-range');
      if (!range) return;
      uiState.appState.settings.heroRange = range;
      Storage.saveState(uiState.appState);
      renderHeroPortfolioSection();
    });

    // Selector de vista del gráfico principal (Rendimiento € vs Valor total €)
    dom['hero-mode-pills'].addEventListener('click', (e) => {
      const btn = e.target.closest('.tr-mode-pill');
      if (!btn) return;
      const mode = btn.getAttribute('data-hero-mode') === 'value' ? 'value' : 'performance';
      uiState.appState.settings.heroChartMode = mode;
      Storage.saveState(uiState.appState);
      renderHeroPortfolioSection();
    });

    // Modales generales
    dom['btn-open-import'].addEventListener('click', () => openModal('modal-import'));
    dom['btn-open-settings'].addEventListener('click', () => openModal('modal-settings'));

    document.querySelectorAll('[data-close-modal]').forEach((el) => {
      el.addEventListener('click', () => closeModal(el.getAttribute('data-close-modal')));
    });

    // Modal de confirmación propio
    dom['btn-confirm-ok'].addEventListener('click', () => closeConfirmModal(true));
    dom['btn-confirm-cancel'].addEventListener('click', () => closeConfirmModal(false));
    dom['btn-confirm-close'].addEventListener('click', () => closeConfirmModal(false));
    dom['confirm-backdrop'].addEventListener('click', () => closeConfirmModal(false));

    // Escape cierra el modal más alto activo
    document.addEventListener('keydown', (e) => {
      if (e.key !== 'Escape') return;
      if (!dom['modal-confirm'].classList.contains('hidden')) {
        closeConfirmModal(false);
      } else if (!dom['modal-cost-adjustment'].classList.contains('hidden')) {
        closeModal('modal-cost-adjustment');
      } else if (!dom['modal-split-form'].classList.contains('hidden')) {
        closeModal('modal-split-form');
      } else if (!dom['modal-asset-detail'].classList.contains('hidden')) {
        closeModal('modal-asset-detail');
      } else if (!dom['modal-profile-form'].classList.contains('hidden')) {
        closeModal('modal-profile-form');
      } else if (!dom['modal-import'].classList.contains('hidden')) {
        closeModal('modal-import');
      } else if (!dom['modal-settings'].classList.contains('hidden')) {
        closeModal('modal-settings');
      }
    });

    // Subida de archivos CSV
    dom['btn-empty-upload'].addEventListener('click', () => dom['csv-file-input'].click());
    dom['btn-load-demo'].addEventListener('click', loadDemoCSVForActiveProfile);

    dom['modal-dropzone'].addEventListener('click', () => dom['csv-file-input'].click());
    dom['modal-dropzone'].addEventListener('keydown', (e) => {
      if (e.key === 'Enter' || e.key === ' ') {
        e.preventDefault();
        dom['csv-file-input'].click();
      }
    });

    dom['csv-file-input'].addEventListener('change', (e) => {
      if (e.target.files && e.target.files.length > 0) {
        handleCSVFiles(e.target.files);
        e.target.value = '';
      }
    });

    // Drag & Drop en dropzones locales
    [dom['modal-dropzone'], dom['empty-dropzone']].forEach((zone) => {
      ['dragenter', 'dragover'].forEach((evt) => {
        zone.addEventListener(evt, (e) => {
          e.preventDefault();
          e.stopPropagation();
          zone.classList.add('drag-over');
        });
      });
      ['dragleave', 'drop'].forEach((evt) => {
        zone.addEventListener(evt, (e) => {
          e.preventDefault();
          e.stopPropagation();
          zone.classList.remove('drag-over');
        });
      });
      zone.addEventListener('drop', (e) => {
        if (e.dataTransfer && e.dataTransfer.files) {
          handleCSVFiles(e.dataTransfer.files);
        }
      });
    });

    // Drag & Drop global sobre la ventana
    let dragCounter = 0;
    window.addEventListener('dragenter', (e) => {
      if (!e.dataTransfer || !Array.from(e.dataTransfer.types || []).includes('Files')) return;
      dragCounter += 1;
      const active = getActiveProfile();
      dom['drop-overlay-target'].textContent = active
        ? `Se importará en el perfil activo: ${active.name}`
        : 'Crea primero un perfil para importar archivos CSV';
      dom['global-drop-overlay'].classList.remove('hidden');
    });

    window.addEventListener('dragover', (e) => {
      e.preventDefault();
    });

    window.addEventListener('dragleave', () => {
      dragCounter = Math.max(0, dragCounter - 1);
      if (dragCounter === 0) {
        dom['global-drop-overlay'].classList.add('hidden');
      }
    });

    window.addEventListener('drop', (e) => {
      e.preventDefault();
      dragCounter = 0;
      dom['global-drop-overlay'].classList.add('hidden');
      if (e.dataTransfer && e.dataTransfer.files && e.dataTransfer.files.length > 0) {
        handleCSVFiles(e.dataTransfer.files);
      }
    });

    // Ordenación y búsqueda en tabla de posiciones
    dom['positions-table'].querySelectorAll('th.sortable').forEach((th) => {
      th.addEventListener('click', () => {
        const col = th.getAttribute('data-sort');
        if (uiState.positionsSort.key === col) {
          uiState.positionsSort.dir = uiState.positionsSort.dir === 'asc' ? 'desc' : 'asc';
        } else {
          uiState.positionsSort.key = col;
          uiState.positionsSort.dir = col === 'name' || col === 'symbol' || col === 'assetClass' ? 'asc' : 'desc';
        }
        if (uiState.lastMetrics) renderPositionsTable(uiState.lastMetrics.positions);
      });
    });

    dom['positions-search'].addEventListener('input', (e) => {
      uiState.positionsSearch = e.target.value;
      if (uiState.lastMetrics) renderPositionsTable(uiState.lastMetrics.positions);
    });

    // Filtros en histórico de operaciones
    dom['tx-filter-asset'].addEventListener('change', (e) => {
      uiState.txFilterAsset = e.target.value;
      uiState.txVisibleLimit = 60;
      if (uiState.lastMetrics) renderTransactionsTable(uiState.lastMetrics.transactions);
    });

    dom['tx-filter-type'].addEventListener('change', (e) => {
      uiState.txFilterType = e.target.value;
      uiState.txVisibleLimit = 60;
      if (uiState.lastMetrics) renderTransactionsTable(uiState.lastMetrics.transactions);
    });

    dom['tx-search'].addEventListener('input', (e) => {
      uiState.txSearch = e.target.value;
      uiState.txVisibleLimit = 60;
      if (uiState.lastMetrics) renderTransactionsTable(uiState.lastMetrics.transactions);
    });

    dom['btn-tx-show-more'].addEventListener('click', () => {
      uiState.txVisibleLimit += 100;
      if (uiState.lastMetrics) renderTransactionsTable(uiState.lastMetrics.transactions);
    });

    // Acciones de perfiles en Settings
    dom['profiles-list'].addEventListener('click', (e) => {
      const btn = e.target.closest('button');
      if (!btn) return;
      const selectId = btn.getAttribute('data-select-profile');
      const renameId = btn.getAttribute('data-rename-profile');
      const deleteId = btn.getAttribute('data-delete-profile');

      if (selectId) {
        uiState.appState.activeProfileId = selectId;
        Storage.saveState(uiState.appState);
        uiState.selectedYear = 'ALL';
        uiState.txFilterAsset = 'ALL';
        uiState.txFilterType = 'ALL';
        renderSettingsModal();
        renderDashboard();
      } else if (renameId) {
        openProfileModal('rename', renameId);
      } else if (deleteId) {
        confirmAndDeleteProfile(deleteId);
      }
    });

    // Backup / Restore / Borrado
    dom['btn-export-backup'].addEventListener('click', exportBackupJSON);
    dom['btn-restore-backup'].addEventListener('click', () => dom['backup-file-input'].click());
    dom['btn-welcome-restore'].addEventListener('click', () => dom['backup-file-input'].click());
    dom['backup-file-input'].addEventListener('change', (e) => {
      if (e.target.files && e.target.files[0]) {
        restoreBackupFile(e.target.files[0]);
        e.target.value = '';
      }
    });

    dom['btn-clear-profile'].addEventListener('click', () => {
      const active = getActiveProfile();
      if (active) confirmAndClearProfileHistory(active.id);
    });

    dom['btn-reset-all'].addEventListener('click', confirmAndResetAllData);
  }

  function init() {
    cacheDom();
    uiState.appState = Storage.loadState();
    loadEmbeddedPricesData();
    applyTheme(uiState.appState.settings.theme);
    bindEvents();
    renderDashboard();
  }

  document.addEventListener('DOMContentLoaded', init);
})(typeof window !== 'undefined' ? window : globalThis);
