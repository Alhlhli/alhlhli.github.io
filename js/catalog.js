/**
 * catalog.js — JSON-driven hydration, tag filtering, search, and native <dialog> viewers.
 * Reuses js/templates.js as the single source of truth (zero duplicated markup).
 */

import { escapeHtml, iconSvg, renderMarkdown, renderCard } from './templates.js';
import { translateContent, applyDictionary, getLang, t } from './i18n.js';

export function initCatalog() {
  const grids = document.querySelectorAll('[data-catalog]');
  const searchInput = document.getElementById('catalog-search');
  const filterBtns = document.querySelectorAll('.filter-pill[data-filter]');
  const countEl = document.getElementById('catalog-count');
  const emptyEl = document.getElementById('catalog-empty');
  const dialog = document.getElementById('details-dialog');
  const dialogTitle = document.getElementById('details-dialog-title');
  const dialogBody = document.getElementById('details-dialog-body');
  const dialogFooter = document.getElementById('details-dialog-footer');

  let activeFilter = 'all';
  let activeQuery = '';
  const dataCache = new Map();

  function openDialog(title, bodyHtml, footerHtml = '') {
    if (!dialog || !dialogTitle || !dialogBody) return;
    dialogTitle.removeAttribute('data-i18n'); dialogTitle.textContent = title;
    dialogBody.innerHTML = bodyHtml;
    if (dialogFooter) {
      dialogFooter.innerHTML = footerHtml || `<button type="button" class="btn btn-sm" data-close-dialog>${escapeHtml(t('dialog.close', 'إغلاق'))}</button>`;
    }
    translateContent(dialog);
    if (!dialog.open) dialog.showModal();
  }

  dialog?.addEventListener('click', (e) => {
    if (e.target === dialog || e.target.closest('[data-close-dialog]')) {
      dialog.close();
      if (dialogBody) dialogBody.innerHTML = '';
    }
  });

  function applyFilters() {
    const items = document.querySelectorAll('[data-item]');
    if (!items.length) return;
    const tokens = activeFilter === 'all'
      ? []
      : activeFilter.split(',').map((tok) => tok.trim().toLowerCase()).filter(Boolean);
    const q = activeQuery.trim().toLowerCase();

    let visible = 0;
    items.forEach((el) => {
      const searchText = (el.dataset.search || el.textContent || '').toLowerCase();
      const tagsText = (el.dataset.tags || '').toLowerCase();
      const typeAttr = (el.dataset.type || '').toLowerCase();

      const catOk = activeFilter === 'github' ? el.dataset.github === 'true' : activeFilter === 'all'
        ? true
        : (activeFilter === 'created' || activeFilter === 'tutorial')
          ? typeAttr === activeFilter
          : tokens.some((tok) => tagsText.includes(tok) || searchText.includes(tok));

      const qOk = !q || searchText.includes(q) || el.textContent.toLowerCase().includes(q);
      const show = catOk && qOk;
      el.hidden = !show;
      if (show) visible += 1;
    });

    if (countEl) {
      countEl.textContent = getLang() === 'en'
        ? `Showing ${visible} of ${items.length}`
        : `عرض ${visible} من أصل ${items.length}`;
    }
    if (emptyEl) {
      emptyEl.hidden = visible !== 0;
    }
  }

  document.addEventListener('alhlhli:langchange', () => {
    applyFilters();
  });

  // Hydrate catalog grids from data/*.json so adding JSON entries updates UI without HTML edits
  grids.forEach(async (grid) => {
    const jsonUrl = grid.dataset.json;
    const type = grid.dataset.catalog;
    if (!jsonUrl || !type) return;
    try {
      const res = await fetch(jsonUrl);
      if (!res.ok) throw new Error(`HTTP ${res.status}`);
      const payload = await res.json();
      const rows = grid.hasAttribute('data-custom') ? payload.filter(item => item.programType === 'created')
        : type === 'youtube-videos' ? (payload.videos || []) : payload;
      dataCache.set(type, rows);
      if (Array.isArray(rows) && rows.length) {
        // Preserve the browser's fragment target on direct links to a rendered card.
        const linked = document.getElementById(location.hash.slice(1));
        if (!linked || !grid.contains(linked)) {
          grid.innerHTML = rows.map(row => renderCard(type, row)).join('');
        }
        applyDictionary(getLang(), grid);
        applyFilters();
      }
    } catch {
      // Retain pre-rendered static HTML (works offline & on file://)
    }
  });

  searchInput?.addEventListener('input', (e) => {
    activeQuery = e.target.value;
    applyFilters();
  });

  filterBtns.forEach((btn) => {
    btn.addEventListener('click', () => {
      filterBtns.forEach((b) => b.setAttribute('aria-pressed', 'false'));
      btn.setAttribute('aria-pressed', 'true');
      activeFilter = btn.getAttribute('data-filter') || 'all';
      applyFilters();
    });
  });

  // Delegated modal triggers
  document.addEventListener('click', async (e) => {
    const lispTrigger = e.target.closest('[data-open-lisp]');
    if (lispTrigger) {
      e.preventDefault();
      const id = lispTrigger.getAttribute('data-open-lisp');
      let list = dataCache.get('lisps');
      if (!list) {
        try { list = await (await fetch('data/lisps.json')).json(); dataCache.set('lisps', list); } catch { return; }
      }
      const item = list.find((l) => l.id === id);
      if (!item) return;
      const body = `
        <img src="${escapeHtml(item.image)}" alt="${escapeHtml(item.name)}" style="border-radius:var(--radius-md);inline-size:100%;max-block-size:16rem;object-fit:contain;background:#15191f;">
        <div class="cluster">
          <button type="button" class="cmd-btn" data-copy="${escapeHtml(item.command)}">${iconSvg('copy')}<span>${escapeHtml(t('dialog.cmdRun', 'أمر التشغيل:'))} ${escapeHtml(item.command)}</span></button>
          ${item.alias ? `<button type="button" class="cmd-btn cmd-btn-alias" data-copy="${escapeHtml(item.alias)}">${iconSvg('copy')}<span>${escapeHtml(t('dialog.cmdShort', 'مختصر:'))} ${escapeHtml(item.alias)}</span></button>` : ''}
        </div>
        <p>${escapeHtml(item.description)}</p>
        <div class="callout">
          <strong>${escapeHtml(t('dialog.lispHow', 'طريقة التشغيل في الأوتوكاد:'))}</strong>
          <p class="small">${escapeHtml(item.usage)}</p>
        </div>
      `;
      const footer = `
        <a href="${escapeHtml(item.downloadUrl)}" download="${escapeHtml(item.file || 'lisp.lsp')}" class="btn btn-primary btn-sm">${iconSvg('download')}<span>${escapeHtml(t('card.download', 'تحميل مباشر'))}</span></a>
        <button type="button" class="btn btn-sm" data-close-dialog>${escapeHtml(t('dialog.close', 'إغلاق'))}</button>
      `;
      openDialog(item.name, body, footer);
      return;
    }

    const articleTrigger = e.target.closest('[data-open-article]');
    if (articleTrigger) {
      e.preventDefault();
      const id = articleTrigger.getAttribute('data-open-article');
      let list = dataCache.get('articles');
      if (!list) {
        try { list = await (await fetch('data/articles.json')).json(); dataCache.set('articles', list); } catch { return; }
      }
      const item = list.find((a) => a.id === id);
      if (!item) return;
      const body = `
        <div class="cluster"><span class="badge">${escapeHtml(item.category)}</span><span class="badge badge-neutral">${escapeHtml(item.date)} • ${escapeHtml(item.readTime)}</span></div>
        <div class="article-content">${renderMarkdown(item.content)}</div>
      `;
      openDialog(item.title, body);
      return;
    }

    const imgTrigger = e.target.closest('[data-open-image]');
    if (imgTrigger) {
      e.preventDefault();
      const src = imgTrigger.getAttribute('data-open-image');
      const title = imgTrigger.getAttribute('data-image-title') || t('details.title', 'تفاصيل');
      const proof = imgTrigger.getAttribute('data-image-proof');
      const body = `<img src="${escapeHtml(src)}" alt="${escapeHtml(title)}" style="border-radius:var(--radius-md);max-inline-size:100%;max-block-size:65svh;object-fit:contain;margin-inline:auto;">`;
      const footer = `
        ${proof ? `<a href="${escapeHtml(proof)}" target="_blank" rel="noopener noreferrer" class="btn btn-primary btn-sm">${iconSvg('external')}<span>${escapeHtml(t('dialog.openProof', 'فتح التوثيق الرسمي'))}</span></a>` : ''}
        <button type="button" class="btn btn-sm" data-close-dialog>${escapeHtml(t('dialog.close', 'إغلاق'))}</button>
      `;
      openDialog(title, body, footer);
      return;
    }

    const ytTrigger = e.target.closest('[data-open-youtube]');
    if (ytTrigger) {
      e.preventDefault();
      const id = ytTrigger.getAttribute('data-open-youtube');
      let list = dataCache.get('youtube-videos');
      if (!list) {
        try { const yt = await (await fetch('data/youtube.json')).json(); list = yt.videos || []; dataCache.set('youtube-videos', list); } catch { return; }
      }
      const v = list.find((x) => x.id === id);
      if (!v) return;
      const body = `
        <div class="yt-embed">
          <iframe src="https://www.youtube-nocookie.com/embed/${escapeHtml(v.id)}?autoplay=1&amp;rel=0" title="${escapeHtml(v.title)}" allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share" allowfullscreen></iframe>
        </div>
        <p>${escapeHtml(v.description)}</p>
      `;
      const footer = `
        <a href="${escapeHtml(v.url)}" target="_blank" rel="noopener noreferrer" class="btn btn-youtube btn-sm">${iconSvg('youtube')}<span>${escapeHtml(t('dialog.openYt', 'فتح في YouTube'))}</span></a>
        <button type="button" class="btn btn-sm" data-close-dialog>${escapeHtml(t('dialog.close', 'إغلاق'))}</button>
      `;
      openDialog(v.title, body, footer);
    }
  });

  applyFilters();
}

