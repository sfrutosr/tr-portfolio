/**
 * treemap.js — Gráfico Treemap (mapa de calor de la cartera) en HTML/CSS/JS puro.
 * Algoritmo Squarified Treemap sin dependencias externas, escala de color accesible (dark/light)
 * y tooltip enriquecido al pasar el ratón.
 */
(function (global) {
  'use strict';

  const TR = (global.TRDashboard = global.TRDashboard || {});

  const fmtEur = TR.Format.eur;
  const fmtPct = TR.Format.pct;

  let tooltipEl = null;
  let activeObserver = null;
  let lastRenderArgs = null;

  function formatSignedEur(val) {
    const num = Number(val) || 0;
    return `${num > 0 ? '+' : ''}${fmtEur.format(num)}`;
  }

  function formatSignedPct(val) {
    const num = Number(val) || 0;
    return `${num > 0 ? '+' : ''}${fmtPct.format(num)} %`;
  }

  function escapeHtml(str) {
    return String(str ?? '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  function lerp(a, b, t) {
    return Math.round(a + (b - a) * t);
  }

  function lerpRgb(c1, c2, t) {
    const clamped = Math.max(0, Math.min(1, t));
    return `rgb(${lerp(c1[0], c2[0], clamped)}, ${lerp(c1[1], c2[1], clamped)}, ${lerp(c1[2], c2[2], clamped)})`;
  }

  /**
   * Calcula color de fondo y borde según rentabilidad % y tema activo (WCAG AA con texto blanco).
   */
  function getTileColors(pnlPct, isLight) {
    if (pnlPct === null || pnlPct === undefined || !Number.isFinite(pnlPct) || Math.abs(pnlPct) < 0.005) {
      return isLight
        ? { bg: '#64748b', border: '#475569' }
        : { bg: '#2d3748', border: '#475569' };
    }

    // Escala suave entre 0,1 % y 15 %+
    const intensity = Math.min(1, Math.max(0, Math.abs(pnlPct) / 15));

    if (pnlPct > 0) {
      if (isLight) {
        return {
          bg: lerpRgb([56, 128, 92], [20, 108, 56], intensity),
          border: lerpRgb([41, 102, 71], [15, 84, 43], intensity)
        };
      }
      return {
        bg: lerpRgb([24, 68, 50], [21, 128, 61], intensity),
        border: lerpRgb([36, 97, 72], [34, 158, 79], intensity)
      };
    }

    if (isLight) {
      return {
        bg: lerpRgb([176, 74, 74], [153, 27, 27], intensity),
        border: lerpRgb([145, 56, 56], [127, 29, 29], intensity)
      };
    }
    return {
      bg: lerpRgb([84, 32, 38], [185, 28, 28], intensity),
      border: lerpRgb([118, 45, 54], [214, 52, 52], intensity)
    };
  }

  /**
   * Algoritmo Squarified Treemap (Bruls, Huizing, van Wijk).
   * Recibe items ordenados descendentemente con propiedad `area` (>0) cuya suma == width * height.
   */
  function computeSquarifiedLayout(items, x, y, width, height) {
    const rects = [];
    if (!items.length || width <= 0 || height <= 0) return rects;

    function worstAspect(row, sideLength) {
      if (!row.length || sideLength <= 0) return Infinity;
      let sum = 0;
      let maxA = 0;
      let minA = Infinity;
      for (const item of row) {
        sum += item.area;
        if (item.area > maxA) maxA = item.area;
        if (item.area < minA) minA = item.area;
      }
      if (minA <= 0 || sum <= 0) return Infinity;
      const s2 = sideLength * sideLength;
      const sum2 = sum * sum;
      return Math.max((s2 * maxA) / sum2, sum2 / (s2 * minA));
    }

    let curX = x;
    let curY = y;
    let curW = width;
    let curH = height;
    let remaining = items.slice();

    while (remaining.length > 0) {
      const horizontal = curW >= curH;
      const side = horizontal ? curH : curW;
      const row = [remaining.shift()];

      while (remaining.length > 0) {
        const candidate = remaining[0];
        const currentWorst = worstAspect(row, side);
        const nextWorst = worstAspect([...row, candidate], side);
        if (nextWorst <= currentWorst) {
          row.push(remaining.shift());
        } else {
          break;
        }
      }

      const rowArea = row.reduce((acc, it) => acc + it.area, 0);
      const thickness = side > 0 ? rowArea / side : 0;

      let offset = 0;
      for (const item of row) {
        const len = thickness > 0 ? item.area / thickness : 0;
        if (horizontal) {
          rects.push({
            item,
            x: curX,
            y: curY + offset,
            w: thickness,
            h: len
          });
        } else {
          rects.push({
            item,
            x: curX + offset,
            y: curY,
            w: len,
            h: thickness
          });
        }
        offset += len;
      }

      if (horizontal) {
        curX += thickness;
        curW = Math.max(0, curW - thickness);
      } else {
        curY += thickness;
        curH = Math.max(0, curH - thickness);
      }
    }

    return rects;
  }

  function ensureTooltip() {
    if (tooltipEl) return tooltipEl;
    if (typeof document === 'undefined' || !document.body) return null;
    tooltipEl = document.createElement('div');
    tooltipEl.className = 'treemap-tooltip hidden';
    tooltipEl.setAttribute('role', 'tooltip');
    document.body.appendChild(tooltipEl);
    return tooltipEl;
  }

  function showTooltip(item, clientX, clientY) {
    const tip = ensureTooltip();
    if (!tip) return;

    const pnlClass = item.unrealizedPnL === null
      ? 'tm-tip-neutral'
      : (item.unrealizedPnL > 0 ? 'tm-tip-pos' : item.unrealizedPnL < 0 ? 'tm-tip-neg' : 'tm-tip-neutral');

    const marketValText = item.marketValue !== null
      ? fmtEur.format(item.marketValue)
      : 'Sin precio actual';

    const pnlText = item.unrealizedPnL !== null
      ? `${formatSignedEur(item.unrealizedPnL)} (${formatSignedPct(item.unrealizedPnLPct)})`
      : '— (sin precio)';

    const subHeader = [item.symbol, item.ticker].filter(Boolean).join(' · ');

    tip.innerHTML = `
      <div class="tm-tip-title">${escapeHtml(item.name)}</div>
      ${subHeader ? `<div class="tm-tip-sub">${escapeHtml(subHeader)}</div>` : ''}
      <div class="tm-tip-grid">
        <span>Valor actual</span><strong>${escapeHtml(marketValText)}</strong>
        <span>Capital invertido</span><strong>${escapeHtml(fmtEur.format(item.invested))}</strong>
        <span>Rentabilidad</span><strong class="${pnlClass}">${escapeHtml(pnlText)}</strong>
        <span>Peso en cartera</span><strong>${escapeHtml(fmtPct.format(item.treemapWeight))} %</strong>
      </div>
    `;

    tip.classList.remove('hidden');
    positionTooltip(clientX, clientY);
  }

  function positionTooltip(clientX, clientY) {
    if (!tooltipEl || tooltipEl.classList.contains('hidden')) return;
    const pad = 14;
    const rect = tooltipEl.getBoundingClientRect();
    const vw = global.innerWidth || 1280;
    const vh = global.innerHeight || 800;

    let left = clientX + pad;
    let top = clientY + pad;

    if (left + rect.width > vw - 12) {
      left = Math.max(12, clientX - rect.width - pad);
    }
    if (top + rect.height > vh - 12) {
      top = Math.max(12, clientY - rect.height - pad);
    }

    tooltipEl.style.left = `${left}px`;
    tooltipEl.style.top = `${top}px`;
  }

  function hideTooltip() {
    if (tooltipEl) tooltipEl.classList.add('hidden');
  }

  function getCompactLabel(pos) {
    if (pos.ticker) return pos.ticker.replace(/\.[A-Z]+$/, '');
    const words = String(pos.name || pos.symbol).trim().split(/\s+/);
    return words.slice(0, 2).join(' ');
  }

  /**
   * Prepara y filtra los items abiertos (participaciones > 0) para el treemap.
   */
  function prepareTreemapItems(positions, metricMode) {
    const useMarket = metricMode !== 'invested';
    const open = (Array.isArray(positions) ? positions : [])
      .filter((p) => p && Number(p.shares) > 0)
      .map((p) => {
        const sizeValue = useMarket
          ? (p.marketValue !== null && p.marketValue > 0 ? p.marketValue : p.invested)
          : p.invested;
        return {
          ...p,
          sizeValue: Number(sizeValue) || 0,
          isFallbackInvested: useMarket && p.marketValue === null
        };
      })
      .filter((p) => p.sizeValue > 0)
      .sort((a, b) => b.sizeValue - a.sizeValue);

    const total = open.reduce((acc, p) => acc + p.sizeValue, 0);
    return open.map((p) => ({
      ...p,
      treemapWeight: total > 0 ? (p.sizeValue / total) * 100 : 0
    }));
  }

  /**
   * Renderiza el Treemap dentro de `containerEl`.
   */
  function renderTreemap(containerEl, positions, metricMode) {
    if (!containerEl) return;
    lastRenderArgs = { containerEl, positions, metricMode };

    hideTooltip();
    containerEl.innerHTML = '';

    const items = prepareTreemapItems(positions, metricMode);
    if (items.length === 0) {
      containerEl.innerHTML = '<div class="treemap-empty">No hay posiciones abiertas (participaciones &gt; 0) en este periodo.</div>';
      return;
    }

    const width = containerEl.clientWidth || 800;
    const height = containerEl.clientHeight || 360;
    const totalVal = items.reduce((acc, it) => acc + it.sizeValue, 0);
    const totalArea = width * height;

    const scaledItems = items.map((it) => ({
      ...it,
      area: (it.sizeValue / totalVal) * totalArea
    }));

    const rects = computeSquarifiedLayout(scaledItems, 0, 0, width, height);
    const isLight = typeof document !== 'undefined' &&
      document.documentElement.getAttribute('data-theme') === 'light';

    const frag = document.createDocumentFragment();
    const gap = 4;

    for (const r of rects) {
      const tileW = Math.max(0, r.w - gap);
      const tileH = Math.max(0, r.h - gap);
      if (tileW <= 1 || tileH <= 1) continue;

      const pos = r.item;
      const colorPct = pos.unrealizedPnLPct !== null
        ? pos.unrealizedPnLPct
        : (pos.unrealizedPnL !== null && pos.unrealizedPnL > 0 ? 100 : null);
      const colors = getTileColors(colorPct, isLight);

      const tile = document.createElement('div');
      tile.className = 'treemap-tile';
      tile.style.left = `${r.x + gap / 2}px`;
      tile.style.top = `${r.y + gap / 2}px`;
      tile.style.width = `${tileW}px`;
      tile.style.height = `${tileH}px`;
      tile.style.backgroundColor = colors.bg;
      tile.style.borderColor = colors.border;

      const pctLabel = pos.unrealizedPnLPct !== null
        ? formatSignedPct(pos.unrealizedPnLPct)
        : '—';

      const displayValueEur = fmtEur.format(pos.sizeValue);
      const weightLabel = `${fmtPct.format(pos.treemapWeight)}%`;

      // Contenido adaptable al tamaño del recuadro para evitar desbordamientos
      let innerHtml = '';
      if (tileW >= 145 && tileH >= 84) {
        const displayTitle = pos.name.length > 28 ? `${pos.name.slice(0, 27)}…` : pos.name;
        innerHtml = `
          <div class="tm-name">${escapeHtml(displayTitle)}</div>
          <div class="tm-pct tabular-nums">${escapeHtml(pctLabel)}</div>
          <div class="tm-meta tabular-nums">${escapeHtml(displayValueEur)} · ${escapeHtml(weightLabel)}</div>
        `;
      } else if (tileW >= 90 && tileH >= 56) {
        innerHtml = `
          <div class="tm-name tm-name-sm">${escapeHtml(getCompactLabel(pos))}</div>
          <div class="tm-pct tm-pct-sm tabular-nums">${escapeHtml(pctLabel)}</div>
          ${tileH >= 74 ? `<div class="tm-meta tabular-nums">${escapeHtml(weightLabel)}</div>` : ''}
        `;
      } else if (tileW >= 54 && tileH >= 34) {
        innerHtml = `
          <div class="tm-name tm-name-xs">${escapeHtml(getCompactLabel(pos))}</div>
          ${tileH >= 46 ? `<div class="tm-pct tm-pct-xs tabular-nums">${escapeHtml(pctLabel)}</div>` : ''}
        `;
      }
      tile.innerHTML = innerHtml;

      tile.addEventListener('mouseenter', (e) => showTooltip(pos, e.clientX, e.clientY));
      tile.addEventListener('mousemove', (e) => positionTooltip(e.clientX, e.clientY));
      tile.addEventListener('mouseleave', hideTooltip);

      frag.appendChild(tile);
    }

    containerEl.appendChild(frag);

    // Observar cambios de tamaño del contenedor para recalcular sin recargar
    if (typeof global.ResizeObserver === 'function' && !activeObserver) {
      let resizeTimer = null;
      activeObserver = new global.ResizeObserver(() => {
        if (!lastRenderArgs) return;
        clearTimeout(resizeTimer);
        resizeTimer = setTimeout(() => {
          if (lastRenderArgs && lastRenderArgs.containerEl.clientWidth > 0) {
            renderTreemap(lastRenderArgs.containerEl, lastRenderArgs.positions, lastRenderArgs.metricMode);
          }
        }, 80);
      });
      activeObserver.observe(containerEl);
    }
  }

  function clearTreemap(containerEl) {
    hideTooltip();
    lastRenderArgs = null;
    if (containerEl) containerEl.innerHTML = '';
  }

  TR.Treemap = {
    getTileColors,
    computeSquarifiedLayout,
    prepareTreemapItems,
    renderTreemap,
    clearTreemap
  };
})(typeof window !== 'undefined' ? window : globalThis);
