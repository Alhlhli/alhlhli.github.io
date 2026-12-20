/**
 * main.js — Core lightweight ES module for alhlhli.github.io
 * Uses shared helpers from templates.js (zero duplication).
 */

import { initI18n, getLang, t } from './i18n.js';

const THEME_KEY = 'alhlhli-theme';
const REDUCED_MOTION = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
const FINE_POINTER = window.matchMedia('(hover: hover) and (pointer: fine)').matches;

export function showToast(message) {
  const region = document.getElementById('toast-region');
  if (!region) return;
  const el = document.createElement('div');
  el.className = 'toast-item';
  el.textContent = message;
  region.replaceChildren(el);
  window.setTimeout(() => {
    if (el.parentNode === region) el.remove();
  }, 3000);
}

function getEffectiveTheme() {
  const explicit = document.documentElement.getAttribute('data-theme');
  if (explicit === 'light' || explicit === 'dark') return explicit;
  return window.matchMedia('(prefers-color-scheme: light)').matches ? 'light' : 'dark';
}

function updateThemeButtons(theme) {
  const isDark = theme === 'dark';
  const labelText = isDark ? t('theme.light', 'فاتح') : t('theme.dark', 'داكن');
  const aria = isDark ? t('theme.toLight', 'التبديل إلى الوضع الفاتح') : t('theme.toDark', 'التبديل إلى الوضع الداكن');

  document.querySelectorAll('[data-theme-toggle], #theme-toggle').forEach((btn) => {
    btn.setAttribute('aria-pressed', String(isDark));
    btn.setAttribute('aria-label', aria);
    btn.setAttribute('title', aria);
    const useEl = btn.querySelector('use');
    if (useEl) {
      useEl.setAttribute('href', `assets/icons.svg#icon-${isDark ? 'sun' : 'moon'}`);
    }
    const labelEl = btn.querySelector('.theme-label');
    if (labelEl) {
      labelEl.textContent = labelText;
    }
  });
}

function initTheme() {
  const saved = (() => {
    try { return localStorage.getItem(THEME_KEY); } catch { return null; }
  })();
  if (saved === 'light' || saved === 'dark') {
    document.documentElement.setAttribute('data-theme', saved);
  }
  updateThemeButtons(getEffectiveTheme());

  document.addEventListener('click', (e) => {
    const btn = e.target.closest('[data-theme-toggle], #theme-toggle');
    if (!btn) return;
    const next = getEffectiveTheme() === 'dark' ? 'light' : 'dark';

    const apply = () => {
      document.documentElement.setAttribute('data-theme', next);
      try { localStorage.setItem(THEME_KEY, next); } catch { /* ignore */ }
      updateThemeButtons(next);
    };

    if (document.startViewTransition && !REDUCED_MOTION) {
      document.startViewTransition(apply);
    } else {
      apply();
    }

    document.querySelectorAll('.theme-pill').forEach((p) => {
      p.classList.remove('is-switching');
      void p.offsetWidth;
      p.classList.add('is-switching');
    });

    showToast(next === 'dark' ? t('toast.dark', 'تم تفعيل الوضع الداكن') : t('toast.light', 'تم تفعيل الوضع الفاتح'));
  });

  document.addEventListener('alhlhli:langchange', () => {
    updateThemeButtons(getEffectiveTheme());
  });
}

function initScrollEffects() {
  const header = document.querySelector('.site-header');
  const progressBar = document.querySelector('.reading-progress');
  const hasNativeTimeline = Boolean(window.CSS?.supports?.('animation-timeline: scroll()'));

  let ticking = false;
  const onScroll = () => {
    if (ticking) return;
    ticking = true;
    requestAnimationFrame(() => {
      const y = window.scrollY;
      header?.classList.toggle('is-scrolled', y > 18);
      if (progressBar && !hasNativeTimeline) {
        const max = Math.max(1, document.documentElement.scrollHeight - window.innerHeight);
        progressBar.style.setProperty('--scroll-progress', String(Math.min(1, y / max)));
      }
      ticking = false;
    });
  };
  onScroll();
  window.addEventListener('scroll', onScroll, { passive: true });

  if (!REDUCED_MOTION && 'IntersectionObserver' in window) {
    document.documentElement.classList.add('js-motion');
    const targets = document.querySelectorAll('[data-reveal]');
    const obs = new IntersectionObserver((entries, observer) => {
      let batchIdx = 0;
      for (const entry of entries) {
        if (!entry.isIntersecting) continue;
        const el = entry.target;
        el.style.setProperty('--stagger', String(Math.min(batchIdx, 6)));
        el.classList.add('is-visible');
        observer.unobserve(el);
        batchIdx += 1;
      }
    }, { threshold: 0.12, rootMargin: '0px 0px -30px 0px' });

    targets.forEach((el) => {
      const rect = el.getBoundingClientRect();
      if (rect.top < window.innerHeight * 0.92) {
        el.classList.add('is-visible');
      } else {
        obs.observe(el);
      }
    });
  }
}

function initInteractiveCards() {
  if (REDUCED_MOTION || !FINE_POINTER) return;

  let rafId = 0;
  let lastTarget = null;
  let lx = 0;
  let ly = 0;
  document.addEventListener('pointermove', (e) => {
    const card = e.target.closest('.interactive-card');
    if (!card) return;
    lastTarget = card;
    lx = e.clientX;
    ly = e.clientY;
    if (rafId) return;
    rafId = requestAnimationFrame(() => {
      rafId = 0;
      if (!lastTarget) return;
      const r = lastTarget.getBoundingClientRect();
      lastTarget.style.setProperty('--mx', `${(lx - r.left).toFixed(1)}px`);
      lastTarget.style.setProperty('--my', `${(ly - r.top).toFixed(1)}px`);
    });
  }, { passive: true });

  const portrait = document.querySelector('.hero-portrait-card');
  if (portrait) {
    portrait.addEventListener('pointermove', (e) => {
      const r = portrait.getBoundingClientRect();
      const px = (e.clientX - r.left) / r.width - 0.5;
      const py = (e.clientY - r.top) / r.height - 0.5;
      portrait.style.setProperty('--tilt-x', `${(-py * 5.5).toFixed(2)}deg`);
      portrait.style.setProperty('--tilt-y', `${(px * 5.5).toFixed(2)}deg`);
    });
    portrait.addEventListener('pointerleave', () => {
      portrait.style.setProperty('--tilt-x', '0deg');
      portrait.style.setProperty('--tilt-y', '0deg');
    });
  }
}

function initSpecialtyTicker() {
  const ticker = document.getElementById('specialty-ticker');
  if (!ticker) return;

  const items = [
    { ar: 'إدارة المشاريع والمكتب الفني', en: 'Project & Technical Office Management', href: 'engineering.html' },
    { ar: 'تطوير ليسبات أوتوكاد (AutoLISP)', en: 'AutoCAD LISP Automation (AutoLISP)', href: 'lisps.html' },
    { ar: 'تخصيص أنظمة الويندوز الخفيفة', en: 'Lightweight Custom Windows Builds', href: 'windows.html' },
    { ar: 'تعريب البرامج الهندسية العالمية', en: 'Arabic Engineering Software Localization', href: 'localization.html' },
    { ar: 'منصات وتطبيقات القرآن الكريم', en: 'Open-Source Quran Web Platforms', href: 'islamic.html' }
  ];

  let idx = 0;
  let paused = false;

  const render = () => {
    const item = items[idx];
    ticker.textContent = getLang() === 'en' ? item.en : item.ar;
    ticker.setAttribute('href', item.href);
  };

  render();
  document.addEventListener('alhlhli:langchange', render);
  ticker.addEventListener('mouseenter', () => { paused = true; });
  ticker.addEventListener('mouseleave', () => { paused = false; });

  if (!REDUCED_MOTION) {
    window.setInterval(() => {
      if (paused) return;
      ticker.classList.add('is-swapping');
      window.setTimeout(() => {
        idx = (idx + 1) % items.length;
        render();
        ticker.classList.remove('is-swapping');
      }, 220);
    }, 3200);
  }
}

function initCounters() {
  const counters = document.querySelectorAll('[data-count-target]');
  if (!counters.length || REDUCED_MOTION || !('IntersectionObserver' in window)) return;

  const frames = new WeakMap();
  const animate = (el) => {
    cancelAnimationFrame(frames.get(el));
    const target = Number(el.dataset.countTarget || '0');
    const prefix = el.dataset.countPrefix || '';
    if (!Number.isFinite(target) || target <= 0) return;

    const duration = 760;
    const start = performance.now();
    const tick = (now) => {
      const p = Math.min(1, (now - start) / duration);
      const eased = 1 - Math.pow(1 - p, 3);
      el.textContent = `${prefix}${Math.round(eased * target)}`;
      if (p < 1) frames.set(el, requestAnimationFrame(tick));
      else el.textContent = `${prefix}${target}`;
    };
    frames.set(el, requestAnimationFrame(tick));
  };

  const observer = new IntersectionObserver((entries, obs) => {
    for (const entry of entries) {
      if (entry.isIntersecting) {
        animate(entry.target);
        obs.unobserve(entry.target);
      }
    }
  }, { threshold: 0.4 });

  counters.forEach(el => {
    observer.observe(el);
    const tile = el.closest('.stat-tile');
    tile?.addEventListener('pointerenter', () => animate(el));
    tile?.addEventListener('focus', () => animate(el));
  });
}

function initBackToTop() {
  const btn = document.getElementById('back-to-top');
  if (!btn) return;

  const toggle = () => {
    btn.classList.toggle('is-visible', window.scrollY > 420);
  };
  toggle();
  window.addEventListener('scroll', toggle, { passive: true });
  btn.addEventListener('click', () => {
    window.scrollTo({ top: 0, behavior: REDUCED_MOTION ? 'auto' : 'smooth' });
  });
}

async function copyText(text, btn = null, toastMessage = null) {
  if (!text) return;
  try {
    if (navigator.clipboard?.writeText) {
      await navigator.clipboard.writeText(text);
    } else {
      const area = document.createElement('textarea');
      area.value = text;
      area.style.position = 'fixed';
      area.style.opacity = '0';
      document.body.appendChild(area);
      area.select();
      document.execCommand('copy');
      area.remove();
    }
    if (btn) {
      const useEl = btn.querySelector('use');
      if (useEl) {
        const orig = useEl.getAttribute('href');
        useEl.setAttribute('href', 'assets/icons.svg#icon-check');
        window.setTimeout(() => useEl.setAttribute('href', orig), 1500);
      }
    }
    showToast(toastMessage || `${t('toast.copied', 'تم النسخ:')} ${text}`);
  } catch {
    showToast(text);
  }
}

function initCopyDelegation() {
  document.addEventListener('click', (e) => {
    const copyPageBtn = e.target.closest('[data-copy-page-url]');
    if (copyPageBtn) {
      e.preventDefault();
      copyText(window.location.href, copyPageBtn, t('toast.pageCopied', 'تم نسخ رابط الصفحة'));
      return;
    }
    const btn = e.target.closest('[data-copy]');
    if (!btn) return;
    e.preventDefault();
    copyText(btn.getAttribute('data-copy'), btn);
  });
}

async function initOptionalModules() {
  if (document.querySelector('[data-catalog]')) {
    const mod = await import('./catalog.js');
    mod.initCatalog();
  }
  if (document.getElementById('site-search-dialog')) {
    const mod = await import('./search.js');
    mod.initGlobalSearch();
  }
}

function boot() {
  initI18n({ onToast: showToast });
  initTheme();
  initScrollEffects();
  initInteractiveCards();
  initSpecialtyTicker();
  initCounters();
  initBackToTop();
  initCopyDelegation();
  initOptionalModules().catch(() => { /* graceful degradation */ });
}

if (document.readyState === 'loading') {
  document.addEventListener('DOMContentLoaded', boot);
} else {
  boot();
}

// Keep the native pointer and add a trailing focus ring for mouse users.
if (FINE_POINTER && !REDUCED_MOTION) {
  const ring = document.createElement('div');
  ring.className = 'pointer-ring';
  document.body.append(ring);
  document.addEventListener('pointermove', e => {
    ring.style.translate = (e.clientX - 15) + 'px ' + (e.clientY - 15) + 'px';
    ring.classList.toggle('active', !!e.target.closest('a,button,summary,canvas,input'));
    ring.hidden = e.pointerType !== 'mouse';
  }, {passive:true});
  document.documentElement.addEventListener('pointerleave', () => ring.hidden = true);
  document.addEventListener('pointerdown', () => ring.animate(
    [{scale:0.65,opacity:1},{scale:2,opacity:0}], {duration:320}
  ));
}
