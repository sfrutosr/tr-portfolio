/**
 * charts.js — Renderizado modular de gráficos Chart.js con soporte dinámico para modo oscuro/claro.
 */
(function (global) {
  'use strict';

  const TR = (global.TRDashboard = global.TRDashboard || {});

  const PALETTE = [
    '#00b464', '#e5e7eb', '#737373', '#a3a3a3', '#38bdf8',
    '#f59e0b', '#fb7185', '#a78bfa', '#2dd4bf', '#94a3b8',
    '#f97316', '#84cc16'
  ];

  const PALETTE_LIGHT = [
    '#009955', '#111827', '#6b7280', '#9ca3af', '#0284c7',
    '#d97706', '#e11d48', '#7c3aed', '#0d9488', '#4b5563',
    '#ea580c', '#65a30d'
  ];

  const instances = {
    heroPortfolio: null,
    evolution: null,
    donut: null,
    assetClass: null,
    passiveIncome: null
  };

  function isChartJsAvailable() {
    return typeof global.Chart !== 'undefined';
  }

  function formatEur(val) {
    return TR.Format.formatEur(val || 0);
  }

  function formatIntEur(val) {
    return TR.Format.formatIntEur(val || 0);
  }

  function formatCompactEur(val) {
    if (Math.abs(val) >= 1000) {
      return `${(val / 1000).toFixed(val % 1000 === 0 ? 0 : 1).replace('.', ',')} k€`;
    }
    return `${Math.round(val)} €`;
  }

  function getThemeColors() {
    const isLight = document.documentElement.getAttribute('data-theme') === 'light';
    return {
      isLight,
      text: isLight ? '#6b7280' : '#9ca3af',
      textStrong: isLight ? '#000000' : '#ffffff',
      grid: isLight ? '#f3f4f6' : 'rgba(255, 255, 255, 0.05)',
      barBg: isLight ? 'rgba(0, 0, 0, 0.14)' : 'rgba(255, 255, 255, 0.2)',
      barHover: isLight ? '#000000' : '#ffffff',
      lineColor: isLight ? '#009955' : '#00b464',
      lineFill: isLight ? 'rgba(0, 153, 85, 0.08)' : 'rgba(0, 180, 100, 0.1)',
      tooltipBg: isLight ? '#000000' : '#181818',
      tooltipBorder: isLight ? '#262626' : '#333333',
      surfaceBg: isLight ? '#ffffff' : '#121212'
    };
  }

  function destroyAll() {
    Object.keys(instances).forEach((key) => {
      if (instances[key]) {
        instances[key].destroy();
        instances[key] = null;
      }
    });
  }

  /**
   * 1. Gráfico de evolución temporal:
   *    - "Todos los años": capital invertido por año (barras) + acumulado histórico (línea).
   *    - Año concreto: capital invertido mes a mes Ene-Dic (barras) + acumulado anual (línea).
   */
  function renderEvolutionChart(canvasEl, timeSeries) {
    if (!isChartJsAvailable() || !canvasEl) return;
    if (instances.evolution) {
      instances.evolution.destroy();
      instances.evolution = null;
    }

    const theme = getThemeColors();
    const isYearly = timeSeries.mode === 'yearly';

    instances.evolution = new global.Chart(canvasEl, {
      type: 'bar',
      data: {
        labels: timeSeries.labels,
        datasets: [
          {
            type: 'bar',
            label: isYearly ? 'Invertido en el año' : 'Invertido en el mes',
            data: timeSeries.periodInvested,
            backgroundColor: theme.barBg,
            hoverBackgroundColor: theme.barHover,
            borderRadius: 6,
            maxBarThickness: 44,
            yAxisID: 'y',
            order: 2
          },
          {
            type: 'line',
            label: isYearly ? 'Acumulado histórico' : 'Acumulado anual',
            data: timeSeries.cumulativeInvested,
            borderColor: theme.lineColor,
            backgroundColor: theme.lineFill,
            borderWidth: 2.5,
            pointRadius: 3.5,
            pointHoverRadius: 5.5,
            pointBackgroundColor: theme.lineColor,
            pointBorderColor: theme.surfaceBg,
            pointBorderWidth: 1.5,
            tension: 0.25,
            fill: true,
            yAxisID: 'y1',
            order: 1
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
          legend: { display: false },
          tooltip: {
            backgroundColor: theme.tooltipBg,
            borderColor: theme.tooltipBorder,
            borderWidth: 1,
            padding: 10,
            titleColor: '#f8fafc',
            bodyColor: '#e2e8f0',
            callbacks: {
              label(ctx) {
                return ` ${ctx.dataset.label}: ${formatEur(ctx.parsed.y)}`;
              }
            }
          }
        },
        scales: {
          x: {
            grid: { display: false },
            ticks: { color: theme.text, font: { size: 12 } }
          },
          y: {
            type: 'linear',
            position: 'left',
            beginAtZero: true,
            grid: { color: theme.grid },
            ticks: {
              color: theme.text,
              font: { size: 11 },
              callback: (v) => formatCompactEur(v)
            }
          },
          y1: {
            type: 'linear',
            position: 'right',
            beginAtZero: true,
            grid: { drawOnChartArea: false },
            ticks: {
              color: theme.lineColor,
              font: { size: 11 },
              callback: (v) => formatCompactEur(v)
            }
          }
        }
      }
    });
  }

  /**
   * 2. Gráfico de donut: Distribución de la cartera por activo (name / ISIN).
   *    Soporta modo 'marketValue' (con fallback a capital invertido si falta precio) o 'invested'.
   */
  function renderDonutChart(canvasEl, positions, metricMode) {
    if (!isChartJsAvailable() || !canvasEl) return;
    if (instances.donut) {
      instances.donut.destroy();
      instances.donut = null;
    }

    const theme = getThemeColors();
    const useMarket = metricMode !== 'invested';

    const mapped = positions
      .map((p) => {
        const hasMarket = useMarket && p.marketValue !== null;
        const val = hasMarket ? p.marketValue : p.invested;
        return {
          name: p.name,
          symbol: p.symbol,
          value: val,
          isFallbackInvested: useMarket && p.marketValue === null
        };
      })
      .filter((item) => item.value > 0)
      .sort((a, b) => b.value - a.value);

    const total = mapped.reduce((acc, item) => acc + item.value, 0);
    const withWeight = mapped.map((item) => ({
      ...item,
      weight: total > 0 ? (item.value / total) * 100 : 0
    }));

    let slices = withWeight;
    if (withWeight.length > 10) {
      const top = withWeight.slice(0, 9);
      const rest = withWeight.slice(9);
      const restVal = rest.reduce((acc, p) => acc + p.value, 0);
      const restWeight = rest.reduce((acc, p) => acc + p.weight, 0);
      slices = [
        ...top,
        {
          name: `Otros (${rest.length} activos)`,
          symbol: '',
          value: Math.round(restVal * 100) / 100,
          weight: Math.round(restWeight * 100) / 100,
          isFallbackInvested: false
        }
      ];
    }

    const labels = slices.map((s) => truncateLabel(s.name, 26));
    const data = slices.map((s) => s.value);
    const activePalette = theme.isLight ? PALETTE_LIGHT : PALETTE;
    const colors = slices.map((_, i) => activePalette[i % activePalette.length]);

    instances.donut = new global.Chart(canvasEl, {
      type: 'doughnut',
      data: {
        labels,
        datasets: [
          {
            data,
            backgroundColor: colors,
            borderColor: theme.surfaceBg,
            borderWidth: 2,
            hoverOffset: 6
          }
        ]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        cutout: '64%',
        plugins: {
          legend: {
            position: 'right',
            labels: {
              color: theme.text,
              usePointStyle: true,
              pointStyle: 'circle',
              boxWidth: 8,
              padding: 12,
              font: { size: 11.5 }
            }
          },
          tooltip: {
            backgroundColor: theme.tooltipBg,
            borderColor: theme.tooltipBorder,
            borderWidth: 1,
            padding: 10,
            callbacks: {
              label(ctx) {
                const slice = slices[ctx.dataIndex];
                const isinStr = slice && slice.symbol ? ` (${slice.symbol})` : '';
                const pct = slice ? `${slice.weight.toFixed(1).replace('.', ',')}%` : '';
                const fallbackNote = slice && slice.isFallbackInvested ? ' · coste invertido' : '';
                return ` ${slice.name}${isinStr}: ${formatEur(ctx.parsed)} (${pct}${fallbackNote})`;
              }
            }
          }
        }
      }
    });
  }

  /**
   * 3. Gráfico de barras: Distribución por asset_class (STOCK vs FUND vs CRYPTO...).
   */
  function renderAssetClassChart(canvasEl, distribution) {
    if (!isChartJsAvailable() || !canvasEl) return;
    if (instances.assetClass) {
      instances.assetClass.destroy();
      instances.assetClass = null;
    }

    const theme = getThemeColors();
    const labels = distribution.map((d) => d.label);
    const values = distribution.map((d) => d.amount);
    const colors = distribution.map((d) => d.color);

    instances.assetClass = new global.Chart(canvasEl, {
      type: 'bar',
      data: {
        labels,
        datasets: [
          {
            label: 'Capital invertido',
            data: values,
            backgroundColor: colors,
            borderRadius: 8,
            maxBarThickness: 54
          }
        ]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        indexAxis: 'y',
        plugins: {
          legend: { display: false },
          tooltip: {
            backgroundColor: theme.tooltipBg,
            borderColor: theme.tooltipBorder,
            borderWidth: 1,
            padding: 10,
            callbacks: {
              label(ctx) {
                const item = distribution[ctx.dataIndex];
                const pct = item ? `${item.percentage.toFixed(1).replace('.', ',')}%` : '';
                return ` ${formatEur(ctx.parsed.x)} (${pct})`;
              }
            }
          }
        },
        scales: {
          x: {
            beginAtZero: true,
            grid: { color: theme.grid },
            ticks: {
              color: theme.text,
              font: { size: 11 },
              callback: (v) => formatCompactEur(v)
            }
          },
          y: {
            grid: { display: false },
            ticks: {
              color: theme.textStrong,
              font: { size: 12, weight: '500' }
            }
          }
        }
      }
    });
  }

  /**
   * 4. Gráfico comparativo mensual de dividendos e intereses entre años (Ene–Dic).
   */
  function renderPassiveIncomeChart(canvasEl, comparison, mode) {
    if (!isChartJsAvailable() || !canvasEl) return;
    if (instances.passiveIncome) {
      instances.passiveIncome.destroy();
      instances.passiveIncome = null;
    }

    const theme = getThemeColors();
    const years = (comparison && Array.isArray(comparison.years)) ? comparison.years : [];
    const labels = (comparison && comparison.labels) || ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'];

    const yearColorsDark = ['#52525b', '#a1a1aa', '#00b464', '#38bdf8', '#f59e0b'];
    const yearColorsLight = ['#9ca3af', '#374151', '#009955', '#0284c7', '#d97706'];
    const palette = theme.isLight ? yearColorsLight : yearColorsDark;

    // Si hay <= 3 años, asignar el verde Trade Republic al año más reciente
    const datasets = years.map((yObj, idx) => {
      const isLatest = idx === years.length - 1;
      const color = isLatest
        ? (theme.isLight ? '#009955' : '#00b464')
        : palette[idx % palette.length];

      const series = mode === 'dividends'
        ? yObj.dividendsMonthly
        : mode === 'interest'
          ? yObj.interestMonthly
          : yObj.totalMonthly;

      return {
        label: String(yObj.year),
        data: series,
        backgroundColor: color,
        borderRadius: 5,
        maxBarThickness: 26
      };
    });

    instances.passiveIncome = new global.Chart(canvasEl, {
      type: 'bar',
      data: {
        labels,
        datasets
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
            titleColor: '#ffffff',
            bodyColor: '#e5e7eb',
            callbacks: {
              label(ctx) {
                return ` ${ctx.dataset.label}: ${formatEur(ctx.parsed.y)}`;
              }
            }
          }
        },
        scales: {
          x: {
            grid: { display: false },
            ticks: { color: theme.text, font: { size: 11.5 } }
          },
          y: {
            beginAtZero: true,
            grid: { color: theme.grid },
            ticks: {
              color: theme.text,
              font: { size: 11 },
              callback: (v) => formatIntEur(v)
            }
          }
        }
      }
    });
  }

  /**
   * 0. Gráfico lineal minimalista estilo Trade Republic (Patrimonio Total: 1D | 1S | 1M | YTD | 1A | Todo)
   *    Soporta dos modos:
   *    - 'performance' (por defecto, estilo Trade Republic): grafica beneficio_neto(t) - beneficio_neto(inicio)
   *      con línea horizontal punteada en 0 €, eliminando el efecto escalón de las aportaciones DCA.
   *    - 'value': grafica el valor total de la cartera junto a la línea gris discontinua de capital invertido.
   */
  function renderHeroPortfolioChart(canvasEl, series, chartMode) {
    if (!isChartJsAvailable() || !canvasEl) return;
    if (instances.heroPortfolio) {
      instances.heroPortfolio.destroy();
      instances.heroPortfolio = null;
    }

    if (!series || !series.hasHistory || !Array.isArray(series.points) || series.points.length === 0) {
      return;
    }

    const mode = chartMode === 'value' ? 'value' : 'performance';
    const isPerfMode = mode === 'performance';
    const theme = getThemeColors();
    const isPositive = (series.deltaEur ?? 0) >= 0;
    const strokeColor = isPositive
      ? (theme.isLight ? '#009955' : '#00b464')
      : (theme.isLight ? '#e11d48' : '#ff3b30');
    const fillRgb = isPositive
      ? (theme.isLight ? '0, 153, 85' : '0, 180, 100')
      : (theme.isLight ? '225, 29, 72' : '255, 59, 48');
    const investedLineColor = theme.isLight ? '#9ca3af' : '#525252';
    const refLineColor = isPerfMode
      ? (theme.isLight ? 'rgba(107, 114, 128, 0.42)' : 'rgba(156, 163, 175, 0.38)')
      : (theme.isLight ? 'rgba(0, 0, 0, 0.22)' : 'rgba(255, 255, 255, 0.22)');
    const crosshairColor = theme.isLight ? 'rgba(0, 0, 0, 0.16)' : 'rgba(255, 255, 255, 0.18)';

    const showInvestedLine = !isPerfMode && !series.isIntraday && series.points.some((p) => Number.isFinite(p.invested));
    const primaryData = isPerfMode
      ? series.points.map((p) => (Number.isFinite(p.periodGain) ? p.periodGain : 0))
      : series.points.map((p) => p.value);
    const investedValues = showInvestedLine ? series.points.map((p) => p.invested) : [];

    const allY = isPerfMode
      ? [...primaryData, 0]
      : (showInvestedLine ? [...primaryData, ...investedValues] : primaryData);
    const minVal = Math.min(...allY);
    const maxVal = Math.max(...allY);
    const span = maxVal - minVal;
    const pad = span > 0 ? span * 0.14 : Math.max(10, Math.abs(maxVal) * 0.05 || 10);
    const yMin = isPerfMode ? (minVal - pad) : Math.max(0, minVal - pad);
    const yMax = maxVal + pad;

    const refValue = isPerfMode ? 0 : (series.isIntraday ? series.referenceValue : null);

    const trHeroGuidePlugin = {
      id: 'trHeroGuide',
      beforeDatasetsDraw(chart) {
        if (refValue === null || refValue === undefined || !Number.isFinite(refValue)) return;
        const { ctx, chartArea, scales } = chart;
        if (!chartArea || !scales || !scales.y) return;
        const yPx = scales.y.getPixelForValue(refValue);
        if (yPx < chartArea.top || yPx > chartArea.bottom) return;
        ctx.save();
        ctx.beginPath();
        ctx.setLineDash([4, 4]);
        ctx.lineWidth = 1;
        ctx.strokeStyle = refLineColor;
        ctx.moveTo(chartArea.left, yPx);
        ctx.lineTo(chartArea.right, yPx);
        ctx.stroke();
        ctx.restore();
      },
      afterDatasetsDraw(chart) {
        const active = chart.tooltip && chart.tooltip.getActiveElements ? chart.tooltip.getActiveElements() : [];
        if (!active || active.length === 0) return;
        const { ctx, chartArea } = chart;
        if (!chartArea) return;
        const xPx = active[0].element.x;
        ctx.save();
        ctx.beginPath();
        ctx.lineWidth = 1;
        ctx.strokeStyle = crosshairColor;
        ctx.moveTo(xPx, chartArea.top);
        ctx.lineTo(xPx, chartArea.bottom);
        ctx.stroke();
        ctx.restore();
      }
    };

    const primaryDataset = {
      label: isPerfMode ? 'Rendimiento del periodo' : 'Valor de la cartera',
      data: primaryData,
      borderColor: strokeColor,
      backgroundColor: isPerfMode
        ? `rgba(${fillRgb}, ${theme.isLight ? '0.06' : '0.08'})`
        : function (ctx) {
            const chart = ctx.chart;
            const area = chart.chartArea;
            if (!area) return `rgba(${fillRgb}, 0.08)`;
            const grad = chart.ctx.createLinearGradient(0, area.top, 0, area.bottom);
            grad.addColorStop(0, `rgba(${fillRgb}, ${theme.isLight ? '0.13' : '0.16'})`);
            grad.addColorStop(1, `rgba(${fillRgb}, 0)`);
            return grad;
          },
      borderWidth: isPerfMode ? 2.25 : 2,
      fill: isPerfMode
        ? {
            target: 'origin',
            above: `rgba(${fillRgb}, ${theme.isLight ? '0.065' : '0.085'})`,
            below: `rgba(${fillRgb}, ${theme.isLight ? '0.045' : '0.06'})`
          }
        : true,
      tension: 0.1,
      pointRadius: 0,
      pointHoverRadius: 5,
      pointHitRadius: 16,
      pointHoverBackgroundColor: strokeColor,
      pointHoverBorderColor: theme.surfaceBg,
      pointHoverBorderWidth: 2,
      order: 1
    };

    const datasets = [primaryDataset];

    if (showInvestedLine) {
      datasets.push({
        label: 'Capital invertido',
        data: investedValues,
        borderColor: investedLineColor,
        backgroundColor: 'transparent',
        borderWidth: 1.4,
        borderDash: [4, 4],
        fill: false,
        stepped: 'before',
        pointRadius: 0,
        pointHoverRadius: 3.5,
        pointHitRadius: 12,
        pointHoverBackgroundColor: investedLineColor,
        pointHoverBorderColor: theme.surfaceBg,
        pointHoverBorderWidth: 1.5,
        order: 2
      });
    }

    instances.heroPortfolio = new global.Chart(canvasEl, {
      type: 'line',
      data: {
        labels: series.points.map((p) => p.label),
        datasets
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        animation: { duration: 240 },
        interaction: {
          mode: 'index',
          intersect: false
        },
        layout: {
          padding: { top: 6, right: 4, bottom: 4, left: 4 }
        },
        plugins: {
          legend: { display: false },
          tooltip: {
            backgroundColor: theme.tooltipBg,
            borderColor: theme.tooltipBorder,
            borderWidth: 1,
            padding: 11,
            displayColors: false,
            titleColor: '#9ca3af',
            titleFont: { size: 11, weight: '500' },
            bodyColor: '#ffffff',
            bodyFont: { size: 12.5, weight: '600' },
            callbacks: {
              title(items) {
                const idx = items && items[0] ? items[0].dataIndex : -1;
                const pt = series.points[idx];
                return pt ? pt.tooltipLabel : '';
              },
              label(ctx) {
                if (ctx.datasetIndex !== 0) return null;
                const pt = series.points[ctx.dataIndex];
                if (!pt) return formatEur(ctx.parsed.y);

                if (isPerfMode) {
                  const pGain = Number.isFinite(pt.periodGain) ? pt.periodGain : 0;
                  const sign = pGain > 0 ? '+' : '';
                  const lines = [`Rendimiento: ${sign}${formatEur(pGain)}`];
                  lines.push(`Valor total: ${formatEur(pt.value)}`);
                  if (Number.isFinite(pt.invested)) {
                    lines.push(`Invertido: ${formatEur(pt.invested)}`);
                  }
                  return lines;
                }

                const lines = [`Cartera: ${formatEur(pt.value)}`];
                if (Number.isFinite(pt.invested)) {
                  lines.push(`Invertido: ${formatEur(pt.invested)}`);
                }
                if (Number.isFinite(pt.gain)) {
                  const sign = pt.gain > 0 ? '+' : '';
                  const pctPart = pt.gainPct !== null && Number.isFinite(pt.gainPct)
                    ? ` (${sign}${TR.Format.formatPct(pt.gainPct)} %)`
                    : '';
                  lines.push(`Ganancia: ${sign}${formatEur(pt.gain)}${pctPart}`);
                }
                return lines;
              }
            }
          }
        },
        scales: {
          x: {
            display: false,
            grid: { display: false }
          },
          y: {
            display: false,
            min: yMin,
            max: yMax,
            grid: { display: false }
          }
        }
      },
      plugins: [trHeroGuidePlugin]
    });
  }

  function truncateLabel(str, max) {
    const s = String(str || '');
    return s.length > max ? `${s.slice(0, max - 1)}…` : s;
  }

  TR.Charts = {
    isChartJsAvailable,
    renderHeroPortfolioChart,
    renderEvolutionChart,
    renderDonutChart,
    renderAssetClassChart,
    renderPassiveIncomeChart,
    destroyAll
  };
})(typeof window !== 'undefined' ? window : globalThis);
