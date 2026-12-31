/**
 * simulator.js — Motor de cálculo y gráfico Chart.js para el Simulador / Proyección de Cartera.
 * Precarga datos reales del perfil activo y proyecta interés compuesto en tiempo real.
 */
(function (global) {
  'use strict';

  const TR = (global.TRDashboard = global.TRDashboard || {});

  let simChartInstance = null;

  const fmtEur = TR.Format.eur;

  function formatCompactEur(val) {
    const abs = Math.abs(val);
    if (abs >= 1000000) {
      return `${(val / 1000000).toFixed(2).replace('.', ',')} M€`;
    }
    if (abs >= 1000) {
      return `${(val / 1000).toFixed(abs >= 10000 ? 0 : 1).replace('.', ',')} k€`;
    }
    return `${Math.round(val)} €`;
  }

  function roundTo(num, decimals) {
    const factor = Math.pow(10, decimals);
    return Math.round((Number(num) + Number.EPSILON) * factor) / factor;
  }

  function roundHalfStep(val) {
    return Math.round(val * 2) / 2;
  }

  /**
   * Calcula los parámetros iniciales reales a partir de todo el histórico del perfil activo.
   * @param {Array} allTransactions Todas las transacciones del perfil activo
   * @param {Object} fullMetrics Métricas de Finance.computeDashboardMetrics(allTransactions, 'ALL', ...)
   */
  function computeProfileBaseline(allTransactions, fullMetrics) {
    const kpis = (fullMetrics && fullMetrics.kpis) || {};
    const nowMs = Date.now();
    const oneYearMs = 365.25 * 86400000;

    // 1. Capital inicial: valor actual total de la cartera (posiciones abiertas), o invertido si falta precio
    let initialCapital = 0;
    if (kpis.hasAnyMarketPrice && kpis.totalMarketValue !== null) {
      // Si faltan precios en algún activo, sumar su coste invertido para no infravalorar el patrimonio inicial
      const unpricedInvested = (fullMetrics.positions || [])
        .filter((p) => p.shares > 0 && p.marketValue === null)
        .reduce((acc, p) => acc + p.invested, 0);
      initialCapital = roundTo(kpis.totalMarketValue + unpricedInvested, 2);
    } else {
      initialCapital = roundTo(
        (fullMetrics.positions || []).filter((p) => p.shares > 0).reduce((acc, p) => acc + p.invested, 0),
        2
      );
    }

    // 2. Aportación anual: suma de compras reales (BUY) de los últimos 12 meses,
    //    o del último año disponible con compras si en los últimos 12 meses no hubo ninguna.
    const realBuys = (Array.isArray(allTransactions) ? allTransactions : []).filter(
      (tx) => tx && tx.type === 'BUY' && tx.amount > 0 && Number.isFinite(tx.timestamp)
    );

    let annualContribution = 0;
    let contributionSourceLabel = 'Sin compras registradas';

    if (realBuys.length > 0) {
      const cutoffMs = nowMs - oneYearMs;
      const last12MonthsSum = realBuys
        .filter((tx) => tx.timestamp >= cutoffMs && tx.timestamp <= nowMs + 86400000)
        .reduce((acc, tx) => acc + tx.amount, 0);

      if (last12MonthsSum > 0) {
        annualContribution = roundTo(last12MonthsSum, 2);
        contributionSourceLabel = 'Compras reales (BUY) últimos 12 meses';
      } else {
        // Fallback: último año disponible con compras reales
        const latestYear = Math.max(...realBuys.map((tx) => tx.year).filter(Number.isInteger));
        const latestYearSum = realBuys
          .filter((tx) => tx.year === latestYear)
          .reduce((acc, tx) => acc + tx.amount, 0);
        annualContribution = roundTo(latestYearSum, 2);
        contributionSourceLabel = `Compras reales (BUY) del año ${latestYear}`;
      }
    }

    // 3. Rentabilidad anualizada real (priorizando XIRR / TIR si hay >= 6 meses de histórico)
    let realAnnualizedPct = null;
    let realReturnNote = 'Sin histórico suficiente (≥ 6 meses); se usa 7 % por defecto.';
    let defaultRatePct = 7;
    let hasEnoughHistory = false;

    const xirr = kpis.xirr || null;
    if (xirr && xirr.ratePct !== null && Number.isFinite(xirr.ratePct)) {
      realAnnualizedPct = roundTo(xirr.ratePct, 1);
      const sign = realAnnualizedPct > 0 ? '+' : '';
      if (xirr.hasSixMonths) {
        hasEnoughHistory = true;
        if (realAnnualizedPct >= 0.5 && realAnnualizedPct <= 25) {
          defaultRatePct = roundHalfStep(realAnnualizedPct);
          realReturnNote = `TIR anualizada real (XIRR): ${sign}${String(realAnnualizedPct).replace('.', ',')} % (${Math.round(xirr.spanDays / 30.4)} meses de histórico).`;
        } else if (realAnnualizedPct < 0.5) {
          defaultRatePct = 7;
          realReturnNote = `TIR anualizada real (XIRR): ${sign}${String(realAnnualizedPct).replace('.', ',')} % — se precarga 7 % por defecto.`;
        } else {
          defaultRatePct = 7;
          realReturnNote = `TIR anualizada real (XIRR): ${sign}${String(realAnnualizedPct).replace('.', ',')} % (muy elevada) — se precarga 7 % por defecto.`;
        }
      } else {
        defaultRatePct = 7;
        realReturnNote = `TIR (XIRR) actual: ${sign}${String(realAnnualizedPct).replace('.', ',')} % (< 6 meses de histórico) — se precarga 7 % por defecto.`;
      }
    } else if (kpis.hasAnyMarketPrice && kpis.valuedCostBasis > 0 && kpis.totalMarketValue !== null) {
      const simplePct = roundTo(((kpis.totalMarketValue - kpis.valuedCostBasis) / kpis.valuedCostBasis) * 100, 1);
      const sign = simplePct > 0 ? '+' : '';
      realReturnNote = `Histórico aún corto (rentabilidad acumulada ${sign}${String(simplePct).replace('.', ',')} %) — se precarga 7 % por defecto.`;
    }

    return {
      initialCapital,
      annualContribution,
      contributionSourceLabel,
      defaultRatePct,
      realAnnualizedPct,
      hasEnoughHistory,
      realReturnNote,
      defaultYears: 15
    };
  }

  /**
   * Proyecta la evolución de la cartera año a año usando capitalización mensual efectiva.
   */
  function computeProjection({ initialCapital, annualContribution, annualRatePct, years }) {
    const startVal = Math.max(0, Number(initialCapital) || 0);
    const annualContrib = Math.max(0, Number(annualContribution) || 0);
    const ratePct = Math.max(-50, Math.min(100, Number(annualRatePct) || 0));
    const horizon = Math.max(1, Math.min(60, Math.round(Number(years) || 15)));

    const monthlyContrib = annualContrib / 12;
    const annualRate = ratePct / 100;
    const monthlyRate = annualRate <= -1 ? -1 : Math.pow(1 + annualRate, 1 / 12) - 1;

    const currentYear = new Date().getFullYear();
    const labels = [String(currentYear)];
    const yearsIndex = [0];
    const projectedSeries = [roundTo(startVal, 2)];
    const contributedSeries = [roundTo(startVal, 2)];

    let balance = startVal;
    let contributed = startVal;

    for (let y = 1; y <= horizon; y += 1) {
      for (let m = 0; m < 12; m += 1) {
        balance = Math.max(0, balance * (1 + monthlyRate) + monthlyContrib);
        contributed += monthlyContrib;
      }
      labels.push(String(currentYear + y));
      yearsIndex.push(y);
      projectedSeries.push(roundTo(balance, 2));
      contributedSeries.push(roundTo(contributed, 2));
    }

    const finalValue = projectedSeries[projectedSeries.length - 1];
    const finalContributed = contributedSeries[contributedSeries.length - 1];
    const compoundGain = roundTo(finalValue - finalContributed, 2);
    const compoundGainPct = finalContributed > 0
      ? roundTo((compoundGain / finalContributed) * 100, 1)
      : 0;

    return {
      horizon,
      labels,
      yearsIndex,
      projectedSeries,
      contributedSeries,
      finalValue,
      finalContributed,
      compoundGain,
      compoundGainPct
    };
  }

  function getThemeColors() {
    const isLight = typeof document !== 'undefined' &&
      document.documentElement.getAttribute('data-theme') === 'light';
    return {
      text: isLight ? '#6b7280' : '#9ca3af',
      grid: isLight ? '#f3f4f6' : 'rgba(255, 255, 255, 0.05)',
      projectedLine: isLight ? '#009955' : '#00b464',
      projectedFill: isLight ? 'rgba(0, 153, 85, 0.08)' : 'rgba(0, 180, 100, 0.1)',
      contributedLine: isLight ? '#6b7280' : 'rgba(255, 255, 255, 0.55)',
      contributedFill: isLight ? 'rgba(0, 0, 0, 0.03)' : 'rgba(255, 255, 255, 0.04)',
      tooltipBg: isLight ? '#000000' : '#181818',
      tooltipBorder: isLight ? '#262626' : '#333333',
      surfaceBg: isLight ? '#ffffff' : '#121212'
    };
  }

  function renderProjectionChart(canvasEl, projection) {
    if (typeof global.Chart === 'undefined' || !canvasEl || !projection) return;
    if (simChartInstance) {
      simChartInstance.destroy();
      simChartInstance = null;
    }

    const theme = getThemeColors();
    const lastIdx = projection.labels.length - 1;
    const xStep = projection.horizon <= 12
      ? 1
      : (projection.horizon <= 20 ? 3 : (projection.horizon <= 35 ? 5 : 10));

    simChartInstance = new global.Chart(canvasEl, {
      type: 'line',
      data: {
        labels: projection.labels,
        datasets: [
          {
            label: 'Valor total proyectado',
            data: projection.projectedSeries,
            borderColor: theme.projectedLine,
            backgroundColor: theme.projectedFill,
            borderWidth: 2.5,
            pointRadius: projection.horizon <= 20 ? 3 : (projection.horizon <= 35 ? 1.5 : 0),
            pointHoverRadius: 5.5,
            pointHitRadius: 14,
            pointBackgroundColor: theme.projectedLine,
            pointBorderColor: theme.surfaceBg,
            pointBorderWidth: 1.5,
            tension: 0.28,
            fill: true,
            order: 1
          },
          {
            label: 'Capital total aportado',
            data: projection.contributedSeries,
            borderColor: theme.contributedLine,
            backgroundColor: theme.contributedFill,
            borderWidth: 2,
            borderDash: [6, 4],
            pointRadius: 0,
            pointHoverRadius: 4.5,
            pointBackgroundColor: theme.contributedLine,
            tension: 0.15,
            fill: true,
            order: 2
          }
        ]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        interaction: {
          mode: 'index',
          intersect: false
        },
        plugins: {
          legend: {
            position: 'top',
            align: 'end',
            labels: {
              color: theme.text,
              usePointStyle: true,
              boxWidth: 8,
              padding: 14,
              font: { size: 12 }
            }
          },
          tooltip: {
            backgroundColor: theme.tooltipBg,
            borderColor: theme.tooltipBorder,
            borderWidth: 1,
            padding: 10,
            titleColor: '#f8fafc',
            bodyColor: '#e2e8f0',
            callbacks: {
              title(items) {
                if (!items.length) return '';
                const idx = items[0].dataIndex;
                return idx === 0 ? `${items[0].label} (Hoy)` : `${items[0].label} (Año ${idx})`;
              },
              label(ctx) {
                return ` ${ctx.dataset.label}: ${fmtEur.format(ctx.parsed.y)}`;
              },
              afterBody(items) {
                if (items.length < 2) return '';
                const idx = items[0].dataIndex;
                const proj = projection.projectedSeries[idx] || 0;
                const contrib = projection.contributedSeries[idx] || 0;
                const diff = proj - contrib;
                const sign = diff > 0 ? '+' : '';
                return `\n Interés compuesto: ${sign}${fmtEur.format(diff)}`;
              }
            }
          }
        },
        scales: {
          x: {
            grid: { display: false },
            ticks: {
              color: theme.text,
              font: { size: 11.5 },
              autoSkip: false,
              maxRotation: 0,
              minRotation: 0,
              callback(_val, index) {
                if (xStep === 1 || index === 0 || index === lastIdx) {
                  return projection.labels[index];
                }
                const minGapToEnd = Math.ceil(xStep / 2);
                if (index % xStep === 0 && (lastIdx - index) >= minGapToEnd) {
                  return projection.labels[index];
                }
                return '';
              }
            }
          },
          y: {
            beginAtZero: true,
            grid: { color: theme.grid },
            ticks: {
              color: theme.text,
              font: { size: 11 },
              callback: (v) => formatCompactEur(v)
            }
          }
        }
      }
    });
  }

  function destroyChart() {
    if (simChartInstance) {
      simChartInstance.destroy();
      simChartInstance = null;
    }
  }

  TR.Simulator = {
    computeProfileBaseline,
    computeProjection,
    renderProjectionChart,
    destroyChart
  };
})(typeof window !== 'undefined' ? window : globalThis);
