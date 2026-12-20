/**
 * i18n.js — Lightweight Arabic / English switcher (RTL <-> LTR)
 * Preserves original Arabic text automatically so toggling back is lossless.
 * Supports scoped translation via applyDictionary(lang, root) for hydrated JSON grids.
 */

import content from './content-en.js';
import generated from './generated.js';
const {totals,added}=generated;
const originalText=new WeakMap();
const originalAttrs=new WeakMap();
export function english(raw) {
  const text=raw.trim();
  if(!/[ء-ي]/.test(text)) return raw;
  const count=text.match(/^كافة البرامج \((\d+)\)$/);
  const translation=count ? 'All programs ('+count[1]+')' : added[text] || content[text];
  return translation ? raw.replace(text,()=>translation) : raw;
}

export function translateContent(root,lang=getLang()) {
  const walker=document.createTreeWalker(root,NodeFilter.SHOW_TEXT);
  while(walker.nextNode()){
    const node=walker.currentNode;
    if(node.parentElement.closest('script,style,[data-i18n],[data-lang-toggle],code,[data-count-target],#catalog-count')) continue;
    if(originalText.has(node)) {
      if(lang==='ar') {node.data=originalText.get(node);originalText.delete(node);}
    } else if(lang==='en' && /[ء-ي]/.test(node.data)){
      const en=english(node.data);
      if(en!==node.data){originalText.set(node,node.data);node.data=en;}
    }
  }
  for(const el of root.querySelectorAll('[aria-label],[alt],[title],[placeholder]')){
    if(el.matches('[data-lang-toggle],[data-theme-toggle],#theme-toggle')) continue;
    const saved=originalAttrs.get(el)||{};
    for(const attr of ['title','aria-label','alt','placeholder']){
      if(attr==='placeholder' && el.hasAttribute('data-i18n-placeholder')) continue;
      const value=el.getAttribute(attr);
      if(lang==='ar' && saved[attr]) el.setAttribute(attr,saved[attr]);
      if(lang==='en' && value && /[ء-ي]/.test(value)){
        saved[attr]=value;el.setAttribute(attr,english(value));
      }
    }
    if(lang==='en') originalAttrs.set(el,saved);
    else originalAttrs.delete(el);
  }
}

export const LANG_KEY = 'alhlhli-lang';

const EN_DICT = {
  'nav.custom': 'Custom software',
  'nav.updates': 'What’s new?',
  'nav.menu': 'Menu',
  'loc.change': 'Translation commit',
  'custom.lead': 'Tools I developed or customized, with links to the source or project notes.',
  'updates.lead': 'Explore new projects, Arabic translations and improvements to the site.',
  'updates.all': 'All updates',
  'updates.website': 'Site updates',
  'updates.open': 'All updates',
  'custom.search': 'Search custom software…',
  'updates.title': 'What’s new?',
  'updates.photos': 'Project photos',
  'updates.zoom': 'Enlarge photos from Masaken Al Jazeera',
  'updates.model': 'Interactive architectural model',
  'updates.drag': 'Separate the floors and drag to rotate',
  'studio.status': 'Available for projects and collaborations',
  'studio.role': 'Architect & digital tool developer',
  'studio.bio': 'I manage projects and the technical office at Masaken Al Jazeera Contracting Company. I build AutoCAD tools and software that help engineers work faster and more accurately.',
  'studio.work': 'Explore my projects',
  'studio.contact': 'Get in touch',
  'studio.paths': 'Explore the site',
  'studio.solid': 'Model',
  'studio.wire': 'Drawing',
  'studio.split': 'Floors',
  // Brand & Header
  'skip.main': 'Skip to main content',
  'brand.name': 'Eng. Amer Al-Hlhli',
  'brand.sub': 'AL3MER / pro3mer',
  'brand.footerTitle': 'Eng. Amer Al-Hlhli (AL3MER)',
  'brand.footerDesc': 'Senior Architect, Project Manager & Technical Office Director • Member of Saudi Council of Engineers (422384) & Yemeni Engineers Syndicate.',
  'nav.index': 'Home',
  'nav.engineering': 'Projects',
  'nav.lisps': 'AutoLISP',
  'nav.windows': 'Windows',
  'nav.programs': 'Software',
  'nav.localization': 'Localization',
  'nav.islamic': 'Islamic Apps',
  'nav.telegram': 'Telegram',
  'nav.articles': 'Articles',
  'nav.youtube': 'YouTube',
  'nav.mobileTitle': 'All Site Sections',
  'bnav.index': 'Home',
  'bnav.engineering': 'Projects',
  'bnav.lisps': 'LISPs',
  'bnav.programs': 'Software',

  // Theme & Controls
  'theme.dark': 'Dark',
  'theme.light': 'Light',
  'theme.toLight': 'Switch to light theme',
  'theme.toDark': 'Switch to dark theme',

  // Footer & Popovers & Dialogs
  'footer.quickLinks': 'Quick Links',
  'footer.channels': 'Channels & Resources',
  'footer.copy': 'All rights reserved © 2026 — Eng. Amer Abdo M. Amer Al-Hlhli',
  'footer.hosted': 'Hosted on GitHub Pages —',
  'contact.quickTitle': 'Quick Contact with Eng. Amer',
  'contact.quickWa': 'Direct WhatsApp (+966 504667646)',
  'contact.quickTg': 'Software Channel (@pro3mer)',
  'contact.quickReq': 'Request a File or Tool',
  'contact.copyPage': 'Copy Current Page Link',
  'search.dialogTitle': 'Global Site Search',
  'search.placeholder': 'Search LISPs, projects, software, Windows builds, articles, or videos...',
  'search.prompt': 'Type to search across all sections',
  'search.loading': 'Loading search index...',
  'search.error': 'Could not load search index in this mode. Use direct links or on-page filtering.',
  'details.title': 'Details',
  'popover.forumBtn': 'Open Forum',
  'popover.forumTitle': 'Choose a forum to continue',
  'popover.lispSupport': 'Telegram support',
  'popover.reqExplain': 'Request explanation',
  'popover.reqFeature': 'Suggest a feature',
  'popover.reportBug': 'Report an issue',
  'dialog.cmdRun': 'Command:',
  'dialog.cmdShort': 'Alias:',
  'dialog.lispHow': 'How to run in AutoCAD:',
  'dialog.close': 'Close',
  'dialog.openProof': 'Open Official Proof',
  'dialog.openYt': 'Open on YouTube',

  // Shared Contact Band
  'contact.badge': 'Direct Contact',
  'contact.heading': 'How to reach Eng. Amer Al-Hlhli?',
  'contact.desc': 'Feel free to reach out for architectural & project management inquiries, custom Windows builds, or bespoke AutoLISP development via WhatsApp, Telegram, or Email.',
  'contact.wa': 'WhatsApp: @alhlhli (+966 504667646)',
  'contact.tgPro': 'Software Channel: @pro3mer',
  'contact.tgMain': 'Telegram: @alhlhli',
  'contact.yt': 'YouTube: @hlhli',
  'contact.gh': 'GitHub: alhlhli',

  // Home Hero
  'hero.name': 'Eng. Amer Al-Hlhli',

  // Home Stats
  'stats.heading': 'Published Content & Work Summary',
  'stat.engineering': 'Architectural & engineering projects',
  'stat.lisps': 'AutoCAD LISP tools',
  'stat.programs': 'Programs, tools & tech repos',
  'stat.windows': 'Custom Windows builds & tools',
  'stat.localization': 'Localized global software',
  'stat.islamic': 'Islamic web platforms & apps',
  'stat.telegram': 'Telegram & YouTube channels',
  'stat.youtube': 'YouTube tutorials & videos',

  // Home 4 Paths
  'path.eng.title': 'Architecture & Projects',
  'path.eng.desc': 'Record of 21 architectural & management projects with Masaken Al-Jazeera and public/private clients.',
  'path.eng.cta': 'Browse Projects',
  'path.lisp.title': 'AutoLISP & AutoCAD',
  'path.lisp.desc': '39 ready-to-download AutoLISP tools with command shortcuts and the ADDON-AUTOCAD suite.',
  'path.lisp.cta': 'Open LISP Library',
  'path.tech.title': 'Windows, Tools & Arabic',
  'path.tech.desc': `Lightweight Windows 10/11 builds, ${totals.programs} tools & GitHub repos, and ${totals.localization} Arabic localizations.`,
  'path.tech.cta': 'Explore Tools',
  'path.isl.title': 'Islamic Platforms',
  'path.isl.desc': 'Quran Player, 24/7 Quran Radio, Quran Database, and Mihrab Ramadan web apps.',
  'path.isl.cta': 'Enter Section',

  // Home Bento Grid
  'bento.heading': 'More Sections & Digital Libraries',
  'bento.loc.badge': 'Verified Localization',
  'bento.loc.count': `${totals.localization} Apps`,
  'bento.loc.title': 'Global Software Arabic Localization Library',
  'bento.loc.desc': 'Accurate Arabic localization for PDF-XChange, Foxit PhantomPDF, Lumion, D5 Render, Camtasia, 7-Zip, MPC-BE, DuckLock, and FxSound.',
  'bento.loc.cta': 'Open Localization Library',
  'bento.tg.badge': 'Official Network',
  'bento.tg.count': '8 Channels',
  'bento.tg.title': 'Telegram Channels Network',
  'bento.tg.desc': '@pro3mer software, @apk3mer Android apps, @ppt3mer, @quran3mer, @eng3mer, @cod3mer, and @alhlhli.',
  'bento.tg.cta': 'Browse Channels',
  'bento.tg.req': 'Request File',
  'bento.win.badge': 'Stable Builds',
  'bento.win.count': '13 Builds & Tools',
  'bento.win.title': 'Custom Windows & Upgrade Tools',
  'bento.win.desc': 'Multilingual Windows 11 & 10 editions, Engineers builds, Lite versions, In-Place Upgrade, and WinPE recovery tools.',
  'bento.win.cta': 'Browse Windows Editions',
  'bento.yt.badge': 'Video Channel',
  'bento.yt.count': '30 Videos • 4 Playlists',
  'bento.yt.title': 'YouTube Tutorials (@hlhli)',
  'bento.yt.desc': 'Practical lessons on AutoCAD speed tips, 1001bit pro for SketchUp, Lumion localization, and system maintenance.',
  'bento.yt.cta': 'Browse Videos',
  'bento.art.badge': 'Tech Archive',
  'bento.art.count': '22 Articles',
  'bento.art.title': 'Technical Articles & Guides from Arabic Forums',
  'bento.art.desc': 'Archive of tutorials on Windows customization, CMD commands, printing fixes, Advanced Office Manager, and engineering tools.',
  'bento.art.cta': 'Read Articles',

  // FAQ Header
  'faq.heading': 'Frequently Asked Questions',
  'faq.sub': 'Direct answers to the most common questions about this section.',

  // Sub-page Titles / Leads / Badges / Callouts
  'eng.badge': 'Saudi Council of Engineers: 422384',
  'eng.title': 'Engineering Projects & Technical Office Management',
  'eng.lead': 'Documented record of 21 architectural and engineering projects in Saudi Arabia and Yemen in collaboration with Masaken Al-Jazeera Contracting Company and public/private entities.',
  'eng.eduTitle': 'Academic Qualifications',
  'eng.memTitle': 'Professional Memberships',
  'eng.searchPh': 'Search by project name, client, or city...',
  'eng.empty': 'No matching projects found.',

  'isl.badge': 'Open-Source Quran Projects',
  'isl.title': 'Islamic Pages, Platforms & Web Apps',
  'isl.lead': 'Ad-free, open-source Quran and Islamic web applications built for public benefit, working smoothly on mobile and desktop.',
  'isl.searchPh': 'Search Islamic platforms (player, radio, database, Ramadan)...',
  'isl.empty': 'No matching platforms found.',

  'lisp.badge': '39 AutoLISP Tools — Direct Download',
  'lisp.title': 'Smart AutoCAD LISP Library (AutoLISP)',
  'lisp.lead': 'AutoLISP routines built and curated to save hours of repetitive work in AutoCAD and Civil 3D: layouts, quantity takeoffs, CAD2MAP, blocks, and text tools.',
  'lisp.guideTitle': 'How to load and run AutoCAD LISPs?',
  'lisp.searchPh': 'Search by LISP name or command (e.g. AL3MERLG, SLY, DimTable, CAD2MAP, DBL)...',
  'lisp.empty': 'No matching LISP routines found.',
  'lisp.addonTitle': 'ADDON-AUTOCAD Suite',
  'lisp.addonDesc': 'Quick installer bundle containing 230 Arabic & decorative fonts, 20+ shortcuts in acad.pgp, 10 Plot Style presets, a metric template, and 31 ready-to-load LISPs.',
  'lisp.addonGh': 'Download from GitHub',
  'lisp.addonTg': 'Updates on @pro3mer',

  'win.badge': '13 Builds & System Tools',
  'win.title': 'Custom Windows Editions & System Tools',
  'win.lead': 'Curated Windows 11 & 10 editions free from bloatware, including lightweight builds, Engineers editions, In-Place Upgrade, and WinPE recovery tools.',
  'win.searchPh': 'Search by edition or version (26H1, Windows 11, Engineers, Tiny, Strelec)...',
  'win.empty': 'No matching Windows editions found.',

  'prog.badge': `${totals.programs} Programs, Tools & Repos`,
  'prog.title': 'Silent Software, Tools & GitHub Projects',
  'prog.lead': 'Software tools I developed, repackaged as silent installers, or documented to streamline work for Arab engineers and power users.',
  'prog.calloutTitle': 'Looking specifically for Arabic-localized global apps?',
  'prog.calloutBtn': 'Open Localization Page',
  'prog.calloutReq': 'Request Tool or File',
  'prog.searchPh': 'Search by app name or technology (pro3mer, AutoCAD, Foxit, AOM, TempCleaner)...',
  'prog.empty': 'No matching software found.',

  'loc.badge': `${totals.localization} Localized Apps`,
  'loc.title': 'Arabic Software Localization Library',
  'loc.lead': 'Arabic interface localizations for leading rendering, PDF, video editing, compression, and audio tools with accurate engineering terminology.',
  'loc.searchPh': 'Search localized apps (PDF-XChange, Lumion, D5, Camtasia, 7-Zip, MPC-BE)...',
  'loc.empty': 'No matching localized apps found.',
  'loc.calloutTitle': 'Need a localization or update for a newer release?',
  'loc.calloutDesc': 'Updates are regularly posted on @pro3mer. You can also reach out directly to request a localization.',
  'loc.calloutTg': '@pro3mer Channel',
  'loc.calloutWa': 'Ask About Localization',

  'tg.badge': '8 Official Channels & Communities',
  'tg.title': 'Telegram & YouTube Channels Network',
  'tg.lead': 'Join specialized channels for direct access to engineering software, Android apps, PowerPoint templates, Quran content, Saudi Building Code, and video tutorials.',
  'tg.reqBtn': 'Request a File or Program',
  'tg.proBtn': '@pro3mer Software Channel',
  'tg.bannerTitle': 'Need a file or LISP not listed in the channels?',
  'tg.bannerDesc': 'Send your request directly via Telegram (+966 504667646) or WhatsApp.',
  'tg.bannerBtn': 'Send Direct Request',

  'art.badge': '22 Technical Articles & Guides',
  'art.title': 'Technical Articles, Guides & Forum Topics',
  'art.lead': 'Archive of tutorials published on SharjahSoft, Absba, and Zyzoom forums covering Windows tuning, CMD tools, silent installs, and CAD fixes.',
  'art.searchPh': 'Search articles (AOM, SketchUp, Camtasia, PDF, CMD, printer)...',
  'art.empty': 'No matching articles found.',

  'yt.badge': 'Official Channel: @hlhli',
  'yt.title': 'AutoCAD, SketchUp, Lumion & Tech Tutorials',
  'yt.lead': 'Video library featuring 30 tutorials and 4 official playlists on YouTube with over 240K total views.',
  'yt.subBtn': 'Subscribe to @hlhli',
  'yt.tgBtn': '@pro3mer Channel',
  'yt.plHeading': 'Official Playlists (4)',
  'yt.plSub': 'Ordered video series to learn step by step.',
  'yt.vidHeading': 'Full Video Library (30)',
  'yt.vidSub': 'Search and filter lessons by tool or topic.',
  'yt.searchPh': 'Search videos (AutoCAD, SketchUp, Lumion, 1001bit, numbering)...',
  'yt.empty': 'No matching videos found.',

  // Dynamic card actions & labels (wired in js/templates.js)
  'card.download': 'Direct Download',
  'card.guide': 'Details',
  'card.support': 'Support',
  'card.client': 'Client',
  'card.location': 'Location',
  'card.scope': 'Scope:',
  'card.inquire': 'Inquire',
  'card.arch': 'Arch',
  'card.size': 'Size',
  'card.ram': 'Performance',
  'card.proof': 'Official Proof',
  'card.dlLoc': 'Download Localization',
  'card.dlTg': 'Download via Telegram',
  'card.quickRead': 'Quick read inline',
  'card.fullRead': 'Open full reader',
  'card.watchHere': 'Watch here',
  'card.onYt': 'On YouTube',
  'card.openLive': 'Open Live App',
  'card.openPlaylist': 'Open Playlist on YouTube',
  'card.joinChannel': 'Open Channel',
  'card.joinYt': 'Subscribe on YouTube',
  'card.joinQuran': 'Join Quran Channel',

  // Toasts
  'toast.dark': 'Dark theme enabled',
  'toast.light': 'Light theme enabled',
  'toast.copied': 'Copied:',
  'toast.pageCopied': 'Page link copied',
  'toast.langEn': 'Switched to English (LTR)',
  'toast.langAr': 'تم التبديل إلى العربية (RTL)'
};

const PAGE_TITLES_EN = {
  custom: 'Custom Software | Eng. Amer Al-Hlhli',
  updates: 'What’s New | Eng. Amer Al-Hlhli',
  index: 'Eng. Amer Al-Hlhli | AL3MER — Architecture, AutoLISP & Digital Tools',
  engineering: 'Engineering Projects & Technical Office | Eng. Amer Al-Hlhli',
  islamic: 'Islamic Platforms & Quran Web Apps | Eng. Amer Al-Hlhli',
  lisps: 'AutoCAD LISP Library (AutoLISP) | Eng. Amer Al-Hlhli',
  windows: 'Custom Windows Editions & Tools | Eng. Amer Al-Hlhli',
  programs: 'Software, Silent Installers & GitHub | Eng. Amer Al-Hlhli',
  localization: 'Arabic Software Localization | Eng. Amer Al-Hlhli',
  telegram: 'Telegram & YouTube Channels | Eng. Amer Al-Hlhli',
  articles: 'Technical Articles & Guides | Eng. Amer Al-Hlhli',
  youtube: 'YouTube Tutorials (@hlhli) | Eng. Amer Al-Hlhli'
};

export function getLang() {
  return document.documentElement.getAttribute('lang') === 'en' ? 'en' : 'ar';
}

export function t(key, arFallback = '') {
  if (getLang() === 'en' && key in EN_DICT) {
    return EN_DICT[key];
  }
  return arFallback;
}

export function applyDictionary(lang, root = document) {
  if (root === document) {
    if (!document.documentElement.dataset.titleAr) {
      document.documentElement.dataset.titleAr = document.title;
    }
    const pageId = document.body.dataset.page || '';
    if (lang === 'en' && PAGE_TITLES_EN[pageId]) {
      document.title = PAGE_TITLES_EN[pageId];
    } else if (document.documentElement.dataset.titleAr) {
      document.title = document.documentElement.dataset.titleAr;
    }
  }

  root.querySelectorAll('[data-i18n]').forEach((el) => {
    const key = el.getAttribute('data-i18n');
    if (el.dataset.i18nAr === undefined) {
      el.dataset.i18nAr = el.textContent;
    }
    el.textContent = (lang === 'en' && EN_DICT[key]) ? EN_DICT[key] : el.dataset.i18nAr;
  });

  root.querySelectorAll('[data-i18n-placeholder]').forEach((el) => {
    const key = el.getAttribute('data-i18n-placeholder');
    if (el.dataset.i18nPhAr === undefined) {
      el.dataset.i18nPhAr = el.getAttribute('placeholder') || '';
    }
    el.setAttribute('placeholder', (lang === 'en' && EN_DICT[key]) ? EN_DICT[key] : el.dataset.i18nPhAr);
  });

  translateContent(root===document?document.body:root,lang);
  if (root === document) {
    document.querySelectorAll('[data-lang-toggle]').forEach((btn) => {
      const label = btn.querySelector('.lang-label') || btn;
      label.textContent = lang === 'en' ? 'عربي' : 'EN';
      btn.setAttribute('aria-pressed', String(lang === 'en'));
      btn.setAttribute('aria-label', lang === 'en' ? 'التبديل إلى اللغة العربية' : 'Switch language to English');
      btn.setAttribute('title', lang === 'en' ? 'العربية (RTL)' : 'English (LTR)');
    });
  }
}

export function setLang(lang, { notify = true, onToast } = {}) {
  const next = lang === 'en' ? 'en' : 'ar';
  document.documentElement.setAttribute('lang', next);
  document.documentElement.setAttribute('dir', next === 'en' ? 'ltr' : 'rtl');
  try { localStorage.setItem(LANG_KEY, next); } catch { /* ignore */ }
  applyDictionary(next, document);
  document.dispatchEvent(new CustomEvent('alhlhli:langchange', { detail: { lang: next } }));
  if (notify && typeof onToast === 'function') {
    onToast(next === 'en' ? EN_DICT['toast.langEn'] : EN_DICT['toast.langAr']);
  }
}

export function initI18n({ onToast } = {}) {
  let saved = null;
  try { saved = localStorage.getItem(LANG_KEY); } catch { /* ignore */ }
  const initial = saved === 'en' ? 'en' : (document.documentElement.getAttribute('lang') === 'en' ? 'en' : 'ar');
  setLang(initial, { notify: false });

  document.addEventListener('click', (e) => {
    const btn = e.target.closest('[data-lang-toggle]');
    if (!btn) return;
    setLang(getLang() === 'en' ? 'ar' : 'en', { notify: true, onToast });
  });
}
