/**
 * search.js — Global site search powered by data/search-index.json
 * Lazy-loads the index only when the search dialog is opened.
 */

import { escapeHtml } from './templates.js';
import { english, getLang, t } from './i18n.js';

export function initGlobalSearch() {
  const dialog = document.getElementById('site-search-dialog');
  const input = document.getElementById('global-search-input');
  const resultsEl = document.getElementById('global-search-results');
  const countEl = document.getElementById('global-search-count');
  const openBtns = document.querySelectorAll('[data-open-search]');
  const closeBtn = dialog?.querySelector('[data-close-dialog]');

  if (!dialog || !input || !resultsEl) return;

  let indexData = null;
  let loadError = false;

  async function ensureIndex() {
    if (indexData || loadError) return;
    if (countEl) countEl.textContent = t('search.loading', 'جارٍ تحميل الفهرس...');
    try {
      const res = await fetch('data/search-index.json', { cache: 'no-cache' });
      if (!res.ok) throw new Error(`HTTP ${res.status}`);
      indexData = (await res.json()).map(item=>({...item,en:{
        title:english(item.title),summary:english(item.summary||''),section:english(item.section)
      }}));
      renderResults(input.value);
    } catch {
      loadError = true;
      if (countEl) {
        countEl.textContent = t('search.error', 'تعذر تحميل فهرس البحث في هذا الوضع. استخدم الروابط المباشرة أو البحث داخل الصفحة.');
      }
    }
  }

  function openSearch() {
    if (!dialog.open) dialog.showModal();
    ensureIndex();
    window.setTimeout(() => input.focus(), 20);
  }

  function renderResults(rawQuery) {
    if (!indexData) return;
    const q = (rawQuery || '').trim().toLowerCase();
    const matches = q
      ? indexData.filter((item) => {
          const hay = `${item.title} ${item.summary} ${item.section} ${(item.tags || []).join(' ')}`.toLowerCase();
          return hay.includes(q) || Object.values(item.en).join(' ').toLowerCase().includes(q);
        })
      : indexData.filter((item) => item.type === 'page');

    const shown = matches.slice(0, 24).map(item=>getLang()==='en'?{...item,...item.en}:item);
    if (countEl) {
      countEl.textContent = getLang() === 'en'
        ? (q ? `Showing ${shown.length} of ${matches.length} results` : 'Quick site sections — type to search everything')
        : (q ? `عرض ${shown.length} من أصل ${matches.length} نتيجة` : 'أقسام الموقع السريعة — اكتب للبحث في كل المحتوى');
    }

    if (!shown.length) {
      const msg = getLang() === 'en'
        ? `No results found for “${escapeHtml(rawQuery)}”.`
        : `لم نجد نتائج مطابقة لـ «${escapeHtml(rawQuery)}».`;
      resultsEl.innerHTML = `<div class="empty-state"><p>${msg}</p></div>`;
      return;
    }

    resultsEl.innerHTML = shown.map((item) => `
      <a class="search-result-item" href="${escapeHtml(item.url)}">
        <div class="cluster" style="justify-content: space-between;">
          <strong>${escapeHtml(item.title)}</strong>
          <span class="badge badge-neutral">${escapeHtml(item.section)}</span>
        </div>
        <span>${escapeHtml(item.summary).slice(0, 140)}</span>
      </a>
    `).join('');
  }

  openBtns.forEach((btn) => btn.addEventListener('click', openSearch));
  closeBtn?.addEventListener('click', () => dialog.close());
  dialog.addEventListener('click', (e) => {
    if (e.target === dialog || e.target.closest('.search-result-item')) {
      dialog.close();
    }
  });

  input.addEventListener('input', (e) => renderResults(e.target.value));
  document.addEventListener('alhlhli:langchange', () => {
    if (indexData) renderResults(input.value);
  });

  document.addEventListener('keydown', (e) => {
    const tag = document.activeElement?.tagName;
    const inField = tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT';
    if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k') {
      e.preventDefault();
      openSearch();
    } else if (e.key === '/' && !inField && !dialog.open) {
      e.preventDefault();
      openSearch();
    }
  });
}
