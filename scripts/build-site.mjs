import fs from 'node:fs';
import path from 'node:path';
import { escapeHtml as esc, iconSvg as icon, renderCard } from '../js/templates.js';

const ROOT = process.cwd();
const readJson = (p) => JSON.parse(fs.readFileSync(path.join(ROOT, p), 'utf8'));

const site = readJson('data/site.json');
const lisps = readJson('data/lisps.json');
const programs = readJson('data/programs.json');
const windows = readJson('data/windows.json');
const localization = readJson('data/localization.json');
const engineering = readJson('data/engineering.json');
const islamic = readJson('data/islamic.json');
const telegram = readJson('data/telegram.json');
const articles = readJson('data/articles.json');
const youtube = readJson('data/youtube.json');
const imgMeta = readJson('data/image-meta.json');

const BASE_URL = 'https://alhlhli.github.io/';
const before=fs.readFileSync('data/site.json','utf8');
const totals = {programs:programs.length,localization:localization.length,islamic:islamic.length,
  engineering:engineering.length,lisps:lisps.length,windows:windows.length,telegram:telegram.length,youtube:youtube.videos.length};
for(const stat of site.stats) stat.value=totals[stat.href.split('.')[0]] ?? stat.value;
fs.writeFileSync('data/site.json',JSON.stringify(site,null,2)+'\n');
const added = Object.create(null);
for(const row of [...programs,...localization]) {
  if(!row.autoSync) continue;
  added[row.title]=row.english.title;
  added[row.description]=row.english.description;
}
fs.writeFileSync('js/generated.js','export default '+JSON.stringify({totals,added},null,2)+';\n');
const changes = [
  ...programs.filter(i=>i.source==='github' && i.updatedAt.length===10).map(i=>['programs',i]),
  ...islamic.filter(i=>i.updatedAt.length===10).map(i=>['islamic',i]),
  ...localization.filter(i=>i.contributionUrl).map(i=>['localization',i])
].sort((a,b)=>b[1].updatedAt.localeCompare(a[1].updatedAt));
const TODAY = new Date().toISOString().slice(0,10);

const imgDims = (src, fw = 640, fh = 400) => {
  const meta = imgMeta[src];
  return meta ? { w: meta.width, h: meta.height } : { w: fw, h: fh };
};

const card = (type, item) => renderCard(type, item, { imgDims });

function renderFaqSection(faqs) {
  return `
    <section class="section" data-reveal aria-labelledby="faq-heading">
      <div class="container">
        <div class="section-head">
          <div class="section-head-copy">
            <h2 id="faq-heading" data-i18n="faq.heading">أسئلة شائعة</h2>
            <p class="small muted" data-i18n="faq.sub">إجابات مباشرة وواضحة عن أكثر الأسئلة تداولًا حول هذا القسم.</p>
          </div>
        </div>
        <div class="faq-list">
          ${faqs.map((f) => `
            <details class="faq-item">
              <summary><span>${esc(f.q)}</span>${icon('chevron-down')}</summary>
              <div class="faq-body"><p>${esc(f.a)}</p></div>
            </details>
          `).join('')}
        </div>
      </div>
    </section>`;
}

function renderContactBand() {
  return `
    <section id="contact" class="section" data-reveal aria-labelledby="contact-heading">
      <div class="container">
        <div class="contact-band interactive-card">
          <div class="stack-sm">
            <span class="badge badge-brass" data-i18n="contact.badge">تواصل مباشر</span>
            <h2 id="contact-heading" data-i18n="contact.heading">كيف تتواصل مع م. عامر الحلحلي؟</h2>
            <p data-i18n="contact.desc">يمكنك التواصل مباشرة للاستفسارات الهندسية، إدارة المشاريع والمناقصات، طلبات أنظمة الويندوز، أو تطوير ليسبات الأوتوكاد المخصصة عبر واتساب أو تليجرام أو البريد الإلكتروني.</p>
          </div>
          <div class="cluster">
            <a href="${esc(site.contact.whatsappUrl)}" target="_blank" rel="noopener noreferrer" class="btn btn-whatsapp">${icon('whatsapp')}<span data-i18n="contact.wa">واتساب: ${esc(site.contact.whatsappUser)} (${esc(site.contact.phone)})</span></a>
            <a href="${esc(site.contact.telegramPrograms)}" target="_blank" rel="noopener noreferrer" class="btn btn-telegram">${icon('telegram')}<span data-i18n="contact.tgPro">قناة البرامج: @pro3mer</span></a>
            <a href="${esc(site.contact.telegramMain)}" target="_blank" rel="noopener noreferrer" class="btn btn-telegram">${icon('telegram')}<span data-i18n="contact.tgMain">حساب تليجرام: @alhlhli</span></a>
            <a href="${esc(site.contact.youtube)}" target="_blank" rel="noopener noreferrer" class="btn btn-youtube">${icon('youtube')}<span data-i18n="contact.yt">قناة اليوتيوب: @hlhli</span></a>
            <a href="mailto:${esc(site.contact.email)}" class="btn">${icon('mail')}<span>${esc(site.contact.email)}</span></a>
            <a href="${esc(site.contact.githubUrl)}" target="_blank" rel="noopener noreferrer" class="btn">${icon('github')}<span data-i18n="contact.gh">GitHub: alhlhli</span></a>
          </div>
        </div>
      </div>
    </section>`;
}

const buildFaqSchema = (faqs) => ({
  '@type': 'FAQPage',
  mainEntity: faqs.map((f) => ({
    '@type': 'Question',
    name: f.q,
    acceptedAnswer: { '@type': 'Answer', text: f.a }
  }))
});

const buildPersonSchema = () => ({
  '@type': 'Person',
  '@id': `${BASE_URL}#person`,
  name: site.brand.name,
  alternateName: [site.brand.fullName, site.brand.englishName, 'AL3MER', 'pro3mer'],
  jobTitle: site.brand.title,
  url: BASE_URL,
  image: `${BASE_URL}${site.brand.avatar}`,
  email: `mailto:${site.contact.email}`,
  telephone: site.contact.phone,
  sameAs: [
    site.contact.githubUrl,
    'https://www.youtube.com/@hlhli',
    site.contact.telegramPrograms,
    site.contact.telegramMain,
    site.contact.whatsappUrl
  ],
  memberOf: [
    { '@type': 'Organization', name: 'الهيئة السعودية للمهندسين', identifier: '422384' },
    { '@type': 'Organization', name: 'نقابة المهندسين اليمنيين' }
  ],
  alumniOf: [
    { '@type': 'CollegeOrUniversity', name: 'جامعة صنعاء' },
    { '@type': 'CollegeOrUniversity', name: 'جامعة العلوم والتكنولوجيا' }
  ]
});

function buildLayout({
  id,
  title,
  description,
  keywords,
  canonicalPath,
  ogImage,
  bodyClass = '',
  schemas = [],
  content
}) {
  const canonical = canonicalPath ? `${BASE_URL}${canonicalPath}` : BASE_URL;
  const primaryNav = site.navigation.filter((n) => n.group === 'primary');
  const moreNav = site.navigation.filter((n) => n.group === 'more');

  const jsonLd = {
    '@context': 'https://schema.org',
    '@graph': [
      {
        '@type': 'WebSite',
        '@id': `${BASE_URL}#website`,
        url: BASE_URL,
        name: 'م. عامر الحلحلي | AL3MER',
        inLanguage: 'ar',
        publisher: { '@id': `${BASE_URL}#person` }
      },
      buildPersonSchema(),
      ...schemas
    ]
  };

  return `<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>${esc(title)}</title>
  <meta name="description" content="${esc(description)}">
  <meta name="keywords" content="${esc(keywords)}">
  <meta name="author" content="م. عامر الحلحلي (Amer Al-Hlhli)">
  <meta name="theme-color" content="#0c1118" media="(prefers-color-scheme: dark)">
  <meta name="theme-color" content="#f5f9ff" media="(prefers-color-scheme: light)">
  <link rel="canonical" href="${esc(canonical)}">

  <!-- Open Graph & Twitter -->
  <meta property="og:type" content="${id === 'index' ? 'profile' : 'website'}">
  <meta property="og:locale" content="ar_AR">
  <meta property="og:site_name" content="م. عامر الحلحلي | AL3MER">
  <meta property="og:url" content="${esc(canonical)}">
  <meta property="og:title" content="${esc(title)}">
  <meta property="og:description" content="${esc(description)}">
  <meta property="og:image" content="${BASE_URL}${esc(ogImage)}">
  <meta property="og:image:width" content="1200">
  <meta property="og:image:height" content="630">
  <meta name="twitter:card" content="summary_large_image">
  <meta name="twitter:title" content="${esc(title)}">
  <meta name="twitter:description" content="${esc(description)}">
  <meta name="twitter:image" content="${BASE_URL}${esc(ogImage)}">

  <link rel="icon" type="image/svg+xml" href="assets/logo.svg">

  <!-- Preload critical Arabic variable fonts -->
  <link rel="preload" href="assets/fonts/readex-pro-arabic.woff2" as="font" type="font/woff2" crossorigin>
  <link rel="preload" href="assets/fonts/cairo-arabic.woff2" as="font" type="font/woff2" crossorigin>

  <!-- Prevent theme & language direction flash before paint -->
  <script>
    (function(){try{var t=localStorage.getItem('alhlhli-theme');if(t==='light'||t==='dark')document.documentElement.setAttribute('data-theme',t);var l=localStorage.getItem('alhlhli-lang');if(l==='en'){document.documentElement.setAttribute('lang','en');document.documentElement.setAttribute('dir','ltr');}}catch(e){}})();
  </script>

  <link rel="stylesheet" href="css/tokens.css">
  <link rel="stylesheet" href="css/base.css">
  <link rel="stylesheet" href="css/components.css">
  <link rel="stylesheet" href="css/studio.css">
  <script type="speculationrules">{"prefetch":[{"source":"document","where":{"selector_matches":"header a[href$='.html']"},"eagerness":"moderate"}]}</script>

  <script type="application/ld+json">${JSON.stringify(jsonLd)}</script>
</head>
<body data-page="${esc(id)}"${bodyClass ? ` class="${esc(bodyClass)}"` : ''}>
  <a href="#main-content" class="skip-link" data-i18n="skip.main">تخطَّ إلى المحتوى الرئيسي</a>
  <div class="reading-progress" aria-hidden="true"></div>

  <header class="site-header">
    <div class="container header-inner">
      <a href="index.html" class="brand" aria-label="العودة إلى الرئيسية — م. عامر الحلحلي">
        <span class="brand-mark" aria-hidden="true"><svg viewBox="0 0 48 48" fill="currentColor"><path d="M3 42V16L23 4v38h-6V15l-8 5v22zm24-38 18 12v26h-6V20l-6-4v26h-6z"/><path d="M8 30l12-7v7L8 37zm22-7 12 7v7l-12-7z"/></svg></span>
        <span class="brand-copy">
          <span class="brand-title" data-i18n="brand.name">م. عامر الحلحلي</span>
          <span class="brand-sub" data-i18n="brand.sub">AL3MER / pro3mer</span>
        </span>
      </a>

      <nav class="desktop-nav" aria-label="التنقل الرئيسي">
        ${primaryNav.map((n) => `<a href="${esc(n.href)}" class="nav-link"${n.id === id ? ' aria-current="page"' : ''}>${icon(n.icon)}<span data-i18n="nav.${esc(n.id)}">${esc(n.shortLabel)}</span></a>`).join('\n        ')}
      </nav>

      <div class="header-actions">
        <button type="button" id="lang-toggle" class="btn lang-pill" data-lang-toggle aria-label="Switch language to English" aria-pressed="false" title="English (LTR)">
          ${icon('globe')}<span class="lang-label">EN</span>
        </button>
        <button type="button" id="theme-toggle" class="btn theme-pill" aria-label="تبديل المظهر" aria-pressed="false" title="تبديل المظهر">
          ${icon('sun')}<span class="theme-label">فاتح</span>
        </button>
        <button type="button" class="btn btn-ghost btn-icon" data-open-search aria-label="بحث شامل في الموقع" title="بحث (/)">
          ${icon('search')}
        </button>
        <button type="button" class="btn btn-ghost btn-icon menu-trigger" popovertarget="mobile-nav-popover" aria-label="فتح قائمة الأقسام" title="القائمة">
          ${icon('menu')}
        </button>
      </div>
    </div>
    <nav class="resource-nav" aria-label="المكتبات والقنوات">
      ${moreNav.map(n => `<a href="${esc(n.href)}"${n.id===id?' aria-current="page"':''}>${icon(n.icon)}<span data-i18n="nav.${n.id}">${esc(n.label)}</span></a>`).join('')}
    </nav>
  </header>

  <div id="mobile-nav-popover" class="popover-panel" popover>
    <div class="popover-controls">
      <button type="button" class="btn theme-pill" data-theme-toggle aria-label="تبديل المظهر" aria-pressed="false">
        ${icon('sun')}<span class="theme-label" style="display:inline;">فاتح</span>
      </button>
      <button type="button" class="btn lang-pill" data-lang-toggle aria-label="Switch language to English" aria-pressed="false">
        ${icon('globe')}<span class="lang-label">EN</span>
      </button>
    </div>
    <div class="popover-title" data-i18n="nav.mobileTitle">جميع أقسام الموقع</div>
    <nav class="popover-list" aria-label="قائمة الجوال">
      ${site.navigation.map((n) => `<a href="${esc(n.href)}" class="popover-item"${n.id === id ? ' aria-current="page"' : ''}><span class="popover-item-main">${icon(n.icon)}<span data-i18n="nav.${esc(n.id)}">${esc(n.label)}</span></span></a>`).join('\n      ')}
    </nav>
  </div>

  <main id="main-content">
    ${content}
  </main>

  <footer class="site-footer">
    <div class="container">
      <div class="footer-grid">
        <div class="stack-sm">
          <img src="assets/amer_profile-320.webp" width="72" height="72" loading="lazy" style="border-radius:50%" alt="عامر الحلحلي">
          <strong style="font-family: var(--font-display); font-size: var(--text-lg);" data-i18n="brand.footerTitle">م. عامر الحلحلي (AL3MER)</strong>
          <p class="small" data-i18n="brand.footerDesc">مهندس معماري أول ومدير مشاريع ومدير المكتب الفني • عضو الهيئة السعودية للمهندسين (422384) ونقابة المهندسين اليمنيين.</p>
          <p class="small muted"><a href="tel:+966504667646" class="mono" style="direction:ltr;unicode-bidi:isolate;">+966 504667646</a> • <a href="mailto:alhlhli@gmail.com">alhlhli@gmail.com</a></p>
        </div>
        <div>
          <h3 class="footer-col-title" data-i18n="footer.quickLinks">روابط سريعة</h3>
          <ul class="footer-list">
            <li><a href="engineering.html" data-i18n="nav.engineering">المشاريع الهندسية</a></li>
            <li><a href="lisps.html" data-i18n="nav.lisps">مكتبة ليسبات الأوتوكاد</a></li>
            <li><a href="windows.html" data-i18n="nav.windows">نسخ الويندوز</a></li>
            <li><a href="programs.html" data-i18n="nav.programs">البرامج ومشاريع GitHub</a></li>
            <li><a href="islamic.html" data-i18n="nav.islamic">الصفحات والمنصات الإسلامية</a></li>
          </ul>
        </div>
        <div>
          <h3 class="footer-col-title" data-i18n="footer.channels">القنوات والموارد</h3>
          <ul class="footer-list">
            <li><a href="https://wa.me/966504667646" target="_blank" rel="noopener noreferrer">WhatsApp: @alhlhli</a></li>
            <li><a href="https://t.me/pro3mer" target="_blank" rel="noopener noreferrer">Telegram: @pro3mer</a></li>
            <li><a href="https://www.youtube.com/@hlhli?sub_confirmation=1" target="_blank" rel="noopener noreferrer">YouTube: @hlhli</a></li>
            <li><a href="https://github.com/alhlhli" target="_blank" rel="noopener noreferrer">GitHub: alhlhli</a></li>
            <li><a href="telegram.html" data-i18n="nav.telegram">جميع قنوات التليجرام</a></li>
          </ul>
        </div>
      </div>
      <div class="footer-bottom">
        <span data-i18n="footer.copy">جميع الحقوق محفوظة &copy; 2026 — م. عامر عبده محمد عامر الحلحلي</span>
        <span><span data-i18n="footer.hosted">مستضاف عبر GitHub Pages —</span> <a href="https://alhlhli.github.io/">alhlhli.github.io</a></span>
      </div>
    </div>
  </footer>

  <nav class="mobile-bottom-nav" aria-label="تنقل الجوال السريع">
    <a href="index.html" class="bottom-nav-item"${id === 'index' ? ' aria-current="page"' : ''}>${icon('home')}<span data-i18n="bnav.index">الرئيسية</span></a>
    <a href="engineering.html" class="bottom-nav-item"${id === 'engineering' ? ' aria-current="page"' : ''}>${icon('building')}<span data-i18n="bnav.engineering">المشاريع</span></a>
    <a href="lisps.html" class="bottom-nav-item"${id === 'lisps' ? ' aria-current="page"' : ''}>${icon('compass')}<span data-i18n="bnav.lisps">الليسبات</span></a>
    <a href="programs.html" class="bottom-nav-item"${id === 'programs' ? ' aria-current="page"' : ''}>${icon('code')}<span data-i18n="bnav.programs">البرامج</span></a>
    <button type="button" class="bottom-nav-item" popovertarget="mobile-nav-popover" aria-label="قائمة الأقسام">${icon('menu')}<span data-i18n="nav.menu">القائمة</span></button>
  </nav>

  <div class="floating-contact">
    <button type="button" id="back-to-top" class="fab-top" aria-label="العودة لأعلى الصفحة" title="العودة لأعلى">${icon('arrow-up')}</button>
    <button type="button" class="fab-contact" popovertarget="quick-contact-popover" aria-label="تواصل سريع عبر واتساب أو تليجرام" title="تواصل سريع">${icon('whatsapp')}</button>
  </div>
  <div id="quick-contact-popover" class="popover-panel popover-sheet" popover>
    <div class="popover-title" data-i18n="contact.quickTitle">تواصل سريع مع م. عامر</div>
    <div class="popover-list">
      <a href="${esc(site.contact.whatsappUrl)}" target="_blank" rel="noopener noreferrer" class="popover-item"><span class="popover-item-main">${icon('whatsapp')}<span data-i18n="contact.quickWa">واتساب مباشر (+966 504667646)</span></span></a>
      <a href="${esc(site.contact.telegramPrograms)}" target="_blank" rel="noopener noreferrer" class="popover-item"><span class="popover-item-main">${icon('telegram')}<span data-i18n="contact.quickTg">قناة البرامج (@pro3mer)</span></span></a>
      <a href="${esc(site.contact.telegramRequestUrl)}" target="_blank" rel="noopener noreferrer" class="popover-item"><span class="popover-item-main">${icon('download')}<span data-i18n="contact.quickReq">طلب ملف أو برنامج</span></span></a>
      <button type="button" class="popover-item" data-copy-page-url><span class="popover-item-main">${icon('copy')}<span data-i18n="contact.copyPage">نسخ رابط الصفحة الحالية</span></span></button>
    </div>
  </div>

  <dialog id="site-search-dialog" class="site-dialog" aria-labelledby="global-search-title">
    <div class="dialog-shell">
      <div class="dialog-header">
        <h2 id="global-search-title" class="dialog-title" data-i18n="search.dialogTitle">بحث شامل في الموقع</h2>
        <button type="button" class="btn btn-ghost btn-icon" data-close-dialog aria-label="إغلاق البحث">${icon('x')}</button>
      </div>
      <div class="dialog-body">
        <div class="search-field">
          ${icon('search')}
          <input type="search" id="global-search-input" class="search-input" placeholder="ابحث عن ليسب، مشروع، برنامج، نسخة ويندوز، مقال، أو فيديو..." data-i18n-placeholder="search.placeholder" autocomplete="off">
        </div>
        <p id="global-search-count" class="results-count" aria-live="polite" data-i18n="search.prompt">اكتب للبحث في جميع أقسام الموقع</p>
        <div id="global-search-results" class="search-results-list"></div>
      </div>
    </div>
  </dialog>

  <dialog id="details-dialog" class="site-dialog" aria-labelledby="details-dialog-title">
    <div class="dialog-shell">
      <div class="dialog-header">
        <h2 id="details-dialog-title" class="dialog-title" data-i18n="details.title">تفاصيل</h2>
        <button type="button" class="btn btn-ghost btn-icon" data-close-dialog aria-label="إغلاق النافذة">${icon('x')}</button>
      </div>
      <div id="details-dialog-body" class="dialog-body"></div>
      <div id="details-dialog-footer" class="dialog-footer"></div>
    </div>
  </dialog>

  <div id="toast-region" class="toast-region" role="status" aria-live="polite"></div>

  <script type="module" src="js/main.js"></script>
</body>
</html>
`;
}

// ---------- Page 1: index.html ----------
const indexFaqs = [
  { q: 'من هو م. عامر الحلحلي وما أبرز مجالات عمله؟', a: 'م. عامر عبده محمد عامر الحلحلي مهندس معماري أول ومدير مشاريع ومدير المكتب الفني (عضو الهيئة السعودية للمهندسين رقم 422384 ونقابة المهندسين اليمنيين)، ومطور أدوات وأنظمة ويندوز ومبرمج ليسبات أوتوكاد ومؤسس قنوات تقنية وهندسية تحت الهوية AL3MER / pro3mer.' },
  { q: 'أين أجد أحدث ليسبات الأوتوكاد والبرامج المعربة؟', a: 'جميع الليسبات متاحة للتحميل المباشر في صفحة ليسبات كاد مع أوامر التشغيل المختصرة، كما تُنشر التحديثات والبرامج المعربة والصامتة باستمرار عبر قناة التليجرام الرسمية @pro3mer.' },
  { q: 'هل التطبيقات والمنصات الإسلامية مجانية وخالية من الإعلانات؟', a: 'نعم، جميع المشاريع والمنصات الإسلامية مفتوحة المصدر على GitHub ومستضافة على GitHub Pages مجانًا بالكامل وبدون أي إعلانات.' },
  { q: 'كيف أتواصل لطلب استشارة هندسية أو ليسب أوتوكاد خاص؟', a: 'يمكنك التواصل مباشرة عبر واتساب على الرقم ‎+966 504667646‎ (@alhlhli) أو عبر تليجرام @alhlhli أو البريد الإلكتروني alhlhli@gmail.com.' }
];

fs.writeFileSync(path.join(ROOT, 'index.html'), buildLayout({
  id: 'index',
  title: 'م. عامر الحلحلي | Amer Al-Hlhli — هندسة معمارية، ليسبات أوتوكاد، وأدوات رقمية',
  description: 'الموقع الرسمي للمهندس عامر الحلحلي (AL3MER / pro3mer): سجل 21 مشروعًا معماريًا، مكتبة 39 ليسب أوتوكاد للتحميل المباشر، نسخ ويندوز معدلة، برامج معربة، ومنصات قرآنية مفتوحة المصدر.',
  keywords: 'عامر الحلحلي, Amer Al-Hlhli, alhlhli, AL3MER, pro3mer, ليسبات اوتوكاد, AutoLISP, ويندوز معدل, برامج معربة, مساكن الجزيرة',
  canonicalPath: '',
  ogImage: 'assets/og/og-index.png',
  schemas: [
    { '@type': 'ProfilePage', '@id': `${BASE_URL}#profile`, url: BASE_URL, mainEntity: { '@id': `${BASE_URL}#person` } },
    buildFaqSchema(indexFaqs)
  ],
  content: `
<section class="studio" aria-labelledby="hero-title">
    <div class="container spread">
      <div class="intro">
        <div class="available"><i></i><span data-i18n="studio.status">متاح للتعاون والمشاريع</span></div>
        <h1 id="hero-title" data-i18n="hero.name">م. عامر الحلحلي</h1>
        <h2 data-i18n="studio.role">مهندس معماري ومطوّر أدوات رقمية</h2>
        <p data-i18n="studio.bio">أدير المشاريع والمكتب الفني في شركة مساكن الجزيرة للمقاولات، وأطوّر أدوات للأوتوكاد وبرامج تساعد المهندسين على إنجاز أعمالهم بدقة وفي وقت أقل.</p>
        <div class="studio-actions">
          <a href="engineering.html" class="btn btn-primary"><svg class="icon" aria-hidden="true"><use href="assets/icons.svg#icon-building"></use></svg><span data-i18n="studio.work">استكشف مشاريعي</span></a>
          <a href="https://wa.me/966504667646" class="btn"><svg class="icon" aria-hidden="true"><use href="assets/icons.svg#icon-whatsapp"></use></svg><span data-i18n="studio.contact">تواصل معي</span></a>
        </div>
        <div class="networks"><a href="https://github.com/alhlhli" aria-label="github" title="github"><svg class="icon" aria-hidden="true"><use href="assets/icons.svg#icon-github"></use></svg></a><a href="https://t.me/pro3mer" aria-label="telegram" title="telegram"><svg class="icon" aria-hidden="true"><use href="assets/icons.svg#icon-telegram"></use></svg></a><a href="https://www.youtube.com/@hlhli" aria-label="youtube" title="youtube"><svg class="icon" aria-hidden="true"><use href="assets/icons.svg#icon-youtube"></use></svg></a><a href="mailto:alhlhli@gmail.com" aria-label="mail" title="mail"><svg class="icon" aria-hidden="true"><use href="assets/icons.svg#icon-mail"></use></svg></a></div>
      </div>
      <div class="drawing">
        <canvas width="1440" height="1040" aria-label="تصميم معماري تفاعلي"></canvas>
        <div class="views">
          <button aria-pressed="true" data-view="solid"><svg class="icon" aria-hidden="true"><use href="assets/icons.svg#icon-building"></use></svg><span data-i18n="studio.solid">مجسّم</span></button>
          <button aria-pressed="false" data-view="wire"><svg class="icon" aria-hidden="true"><use href="assets/icons.svg#icon-compass"></use></svg><span data-i18n="studio.wire">مخطط</span></button>
          <button aria-pressed="false" data-view="split"><svg class="icon" aria-hidden="true"><use href="assets/icons.svg#icon-layers"></use></svg><span data-i18n="studio.split">الطوابق</span></button>
        </div>
      </div>
    </div>
  </section>
  <script type="module" src="js/villa.js"></script>
  <section class="section" aria-labelledby="stats-heading">
    <div class="container">
      <h2 id="stats-heading" class="sr-only" data-i18n="stats.heading">ملخص الأعمال</h2>
      <div class="stats-grid">${site.stats.slice(0,4).map((st) => {
          const statKey = st.href.replace('.html', '');
          return `
          <a href="${esc(st.href)}" class="stat-tile">
            <span class="stat-value" data-count-target="${st.value}" data-count-prefix="${esc(st.prefix)}">${esc(st.prefix)}${st.value}</span>
            <span class="stat-label" data-i18n="stat.${esc(statKey)}">${esc(st.label)}</span>
          </a>`;
        }).join('')}</div>
    </div>
  </section>

  <section class="container updates" id="updates">
    <div class="section-head"><h2 data-i18n="updates.title">ما الجديد؟</h2><a class="btn btn-sm" href="updates.html" data-i18n="updates.open">كل التحديثات</a></div>
    <div class="update-list">
      ${changes.slice(0,3).map(([type,item])=>`<a href="${type}.html#${esc(item.id)}"><strong>${esc(item.title)}</strong><span>${esc(item.description)}</span></a>`).join('')}
    </div>
    <div class="update-list">
      <a href="engineering.html"><strong data-i18n="updates.photos">صور المشاريع الهندسية</strong><span data-i18n="updates.zoom">استعرض صور مساكن الجزيرة وكبّرها بنقرة</span></a>
      <a href="#hero-title" data-explode><strong data-i18n="updates.model">جولة في المجسّم المعماري</strong><span data-i18n="updates.drag">افصل الطوابق واسحب لتغيير زاوية العرض</span></a>
      <a href="custom.html"><strong data-i18n="nav.custom">البرامج المخصصة</strong><span>استكشف أدوات ويندوز والتصميم ومشاريع GitHub</span></a>
    </div>
  </section>
  <section class="section" aria-labelledby="paths-heading">
    <div class="container">
      <div class="section-head" data-reveal>
        <div class="section-head-copy">
          <h2 id="paths-heading" data-i18n="studio.paths">استكشف الأقسام</h2>
          
        </div>
      </div>
      <div class="paths-grid">
        <a href="engineering.html" class="path-card interactive-card" data-tone="accent" data-reveal>
          <div class="path-head"><span class="path-icon"><svg class="icon" aria-hidden="true"><use href="assets/icons.svg#icon-building"></use></svg></span><span class="path-num">01</span></div>
          <h3 data-i18n="path.eng.title">هندسة ومشاريع</h3>
          <p class="small" data-i18n="path.eng.desc">سجل 21 مشروعًا معماريًا وإداريًا مع مساكن الجزيرة والجهات الحكومية والخاصة.</p>
          <span class="path-cta"><span data-i18n="path.eng.cta">تصفح المشاريع</span><svg class="icon dir-flip" aria-hidden="true"><use href="assets/icons.svg#icon-arrow-left"></use></svg></span>
        </a>
        <a href="lisps.html" class="path-card interactive-card" data-tone="brass" data-reveal>
          <div class="path-head"><span class="path-icon"><svg class="icon" aria-hidden="true"><use href="assets/icons.svg#icon-compass"></use></svg></span><span class="path-num">02</span></div>
          <h3 data-i18n="path.lisp.title">ليسبات وأوتوكاد</h3>
          <p class="small" data-i18n="path.lisp.desc">39 أداة AutoLISP جاهزة للتحميل المباشر مع أوامر التشغيل وحزمة ADDON-AUTOCAD.</p>
          <span class="path-cta"><span data-i18n="path.lisp.cta">دخول المكتبة</span><svg class="icon dir-flip" aria-hidden="true"><use href="assets/icons.svg#icon-arrow-left"></use></svg></span>
        </a>
        <a href="programs.html" class="path-card interactive-card" data-tone="tech" data-reveal>
          <div class="path-head"><span class="path-icon"><svg class="icon" aria-hidden="true"><use href="assets/icons.svg#icon-windows"></use></svg></span><span class="path-num">03</span></div>
          <h3 data-i18n="path.tech.title">ويندوز وبرامج وتعريب</h3>
          <p class="small" data-i18n="path.tech.desc">نسخ ويندوز 10 و11 خفيفة، ${programs.length} برنامجًا ومشروع GitHub، و${localization.length} تعريبًا.</p>
          <span class="path-cta"><span data-i18n="path.tech.cta">استعراض الأدوات</span><svg class="icon dir-flip" aria-hidden="true"><use href="assets/icons.svg#icon-arrow-left"></use></svg></span>
        </a>
        <a href="islamic.html" class="path-card interactive-card" data-tone="islamic" data-reveal>
          <div class="path-head"><span class="path-icon"><svg class="icon" aria-hidden="true"><use href="assets/icons.svg#icon-moon-star"></use></svg></span><span class="path-num">04</span></div>
          <h3 data-i18n="path.isl.title">صفحات إسلامية</h3>
          <p class="small" data-i18n="path.isl.desc">مشغل القرآن الكريم، راديو البث المباشر 24/7، قاعدة البيانات، ومحراب رمضان.</p>
          <span class="path-cta"><span data-i18n="path.isl.cta">دخول القسم</span><svg class="icon dir-flip" aria-hidden="true"><use href="assets/icons.svg#icon-arrow-left"></use></svg></span>
        </a>
      </div>
    </div>
  </section>

  <section class="section" aria-labelledby="bento-heading">
    <div class="container">
      <div class="section-head" data-reveal>
        <div class="section-head-copy">
          <h2 id="bento-heading" data-i18n="bento.heading">بقية الأقسام والمكتبات الرقمية</h2>
          
        </div>
      </div>

      <div class="stats-grid secondary">${site.stats.slice(4).map((st) => {
          const statKey = st.href.replace('.html', '');
          return `
          <a href="${esc(st.href)}" class="stat-tile">
            <span class="stat-value" data-count-target="${st.value}" data-count-prefix="${esc(st.prefix)}">${esc(st.prefix)}${st.value}</span>
            <span class="stat-label" data-i18n="stat.${esc(statKey)}">${esc(st.label)}</span>
          </a>`;
        }).join('')}</div>
        <div class="bento-grid">
        <div class="bento-slot span-4" data-reveal>
          <article class="card interactive-card">
            <div class="card-media">
              <img src="image/webp/pdf-xchange-editor.webp" alt="تعريب برنامج PDF-XChange Editor Plus" width="800" height="480" loading="lazy">
            </div>
            <div class="card-body">
              <div class="card-top">
                <span class="badge badge-success card-featured" data-i18n="bento.loc.badge">تعريب موثق</span>
                <span class="badge badge-neutral" data-i18n="bento.loc.count">${localization.length} برنامجًا</span>
              </div>
              <h3 class="card-title" data-i18n="bento.loc.title">مكتبة تعريب البرمجيات العالمية</h3>
              <p class="card-desc" data-i18n="bento.loc.desc">تعريب وتكييف واجهات PDF-XChange وFoxit PhantomPDF وLumion وD5 Render وCamtasia و7-Zip وMPC-BE وDuckLock وFxSound لخدمة المهندس والمستخدم العربي.</p>
              <div class="card-actions">
                <a href="localization.html" class="btn btn-primary btn-sm"><svg class="icon dir-flip" aria-hidden="true"><use href="assets/icons.svg#icon-arrow-left"></use></svg><span data-i18n="bento.loc.cta">فتح مكتبة التعريب</span></a>
              </div>
            </div>
          </article>
        </div>

        <div class="bento-slot span-2" data-reveal>
          <article class="card interactive-card">
            <div class="card-body">
              <div class="card-top">
                <span class="badge badge-telegram" data-i18n="bento.tg.badge">قنوات رسمية</span>
                <span class="badge badge-neutral" data-i18n="bento.tg.count">8 قنوات</span>
              </div>
              <h3 class="card-title" data-i18n="bento.tg.title">شبكة قنوات التليجرام</h3>
              <p class="card-desc" data-i18n="bento.tg.desc">@pro3mer للبرامج، @apk3mer لتطبيقات أندرويد، @ppt3mer، @quran3mer، @eng3mer، @cod3mer، وحسابي @alhlhli.</p>
              <div class="card-actions">
                <a href="telegram.html" class="btn btn-telegram btn-sm"><svg class="icon" aria-hidden="true"><use href="assets/icons.svg#icon-telegram"></use></svg><span data-i18n="bento.tg.cta">استعراض القنوات</span></a>
                <a href="https://t.me/+966504667646?text=%D8%A7%D9%84%D8%B3%D9%84%D8%A7%D9%85%20%D8%B9%D9%84%D9%8A%D9%83%D9%85%20%D9%85.%20%D8%B9%D8%A7%D9%85%D8%B1%D8%8C%20%D8%A3%D9%88%D8%AF%20%D8%B7%D9%84%D8%A8%20%D9%85%D9%84%D9%81%20%D8%A3%D9%88%20%D8%A8%D8%B1%D9%86%D8%A7%D9%85%D8%AC%3A%20" target="_blank" rel="noopener noreferrer" class="btn btn-sm"><span data-i18n="bento.tg.req">طلب ملف</span></a>
              </div>
            </div>
          </article>
        </div>

        <div class="bento-slot span-3" data-reveal>
          <article class="card interactive-card">
            <div class="card-media">
              <img src="image/webp/windows-editions.webp" alt="نسخ الويندوز المعدلة والمطورة" width="640" height="360" loading="lazy">
            </div>
            <div class="card-body">
              <div class="card-top">
                <span class="badge badge-brass" data-i18n="bento.win.badge">إصدارات مستقرة</span>
                <span class="badge badge-neutral" data-i18n="bento.win.count">13 نسخة وأداة</span>
              </div>
              <h3 class="card-title" data-i18n="bento.win.title">نسخ الويندوز المعدلة وأدوات الترقية</h3>
              <p class="card-desc" data-i18n="bento.win.desc">ويندوز 11 و10 متعددة اللغات، إصدارات المهندسين والنسخ الخفيفة، وأدوات الترقية المباشرة والطوارئ WinPE.</p>
              <div class="card-actions">
                <a href="windows.html" class="btn btn-primary btn-sm"><svg class="icon dir-flip" aria-hidden="true"><use href="assets/icons.svg#icon-arrow-left"></use></svg><span data-i18n="bento.win.cta">تصفح نسخ الويندوز</span></a>
              </div>
            </div>
          </article>
        </div>

        <div class="bento-slot span-3" data-reveal>
          <article class="card interactive-card">
            <div class="card-body">
              <div class="card-top">
                <span class="badge badge-youtube" data-i18n="bento.yt.badge">قناة مرئية</span>
                <span class="badge badge-neutral" data-i18n="bento.yt.count">30 فيديو • 4 قوائم</span>
              </div>
              <h3 class="card-title" data-i18n="bento.yt.title">شروحات اليوتيوب (@hlhli)</h3>
              <p class="card-desc" data-i18n="bento.yt.desc">دروس تطبيقية في أسرار الأوتوكاد، سلسلة إضافات 1001bit pro لسكتش اب، تعريب وتثبيت لوميون، وحلول صيانة النظام.</p>
              <div class="card-actions">
                <a href="youtube.html" class="btn btn-youtube btn-sm"><svg class="icon" aria-hidden="true"><use href="assets/icons.svg#icon-youtube"></use></svg><span data-i18n="bento.yt.cta">تصفح الفيديوهات</span></a>
              </div>
            </div>
          </article>
        </div>

        <div class="bento-slot span-6" style="grid-column: 1 / -1;" data-reveal>
          <article class="card interactive-card">
            <div class="card-body">
              <div class="card-top">
                <span class="badge" data-i18n="bento.art.badge">أرشيف تقني</span>
                <span class="badge badge-neutral" data-i18n="bento.art.count">22 مقالًا وشرحًا</span>
              </div>
              <h3 class="card-title" data-i18n="bento.art.title">المقالات والشروحات المنشورة في المنتديات العربية</h3>
              <p class="card-desc" data-i18n="bento.art.desc">أرشيف مواضيعي وشروحاتي في منتديات الشارقة سوفت والمشاغب وزيزووم حول تخصيص الويندوز، أوامر CMD، إصلاح الطباعة، أداة Advanced Office Manager، وتثبيت البرامج الهندسية.</p>
              <div class="card-actions">
                <a href="articles.html" class="btn btn-sm"><svg class="icon dir-flip" aria-hidden="true"><use href="assets/icons.svg#icon-arrow-left"></use></svg><span data-i18n="bento.art.cta">قراءة المقالات</span></a>
              </div>
            </div>
          </article>
        </div>
      </div>
    </div>
  </section>

  
      ${renderFaqSection(indexFaqs)}
  ${renderContactBand()}`
}), 'utf8');

// ---------- Page 2: engineering.html ----------
const engFaqs = [
  { q: 'ما أبرز الجهات التي نُفّذت لها المشاريع في هذا السجل؟', a: 'يضم السجل مشاريع بالتعاون مع شركة مساكن الجزيرة للمقاولات لجهات حكومية وخاصة، منها جامعة سليمان الراجحي، وزارة الصحة، جمعية عزم، وأمانة منطقة القصيم ومشاريع تعليمية ومجتمعية.' },
  { q: 'ما الأدوار التي توليتها في المشاريع الهندسية؟', a: 'تنوعت الأدوار بين مدير المشروع، مدير المكتب الفني، ومصمم معماري وداخلي؛ وتشمل إعداد الجداول الزمنية، حصر الكميات، تدقيق المستخلصات، وتنسيق المخططات التنفيذية والاعتمادات.' }
];

fs.writeFileSync(path.join(ROOT, 'engineering.html'), buildLayout({
  id: 'engineering',
  title: 'المشاريع الهندسية وإدارة المكتب الفني | م. عامر الحلحلي',
  description: 'دراسات حالة لـ 21 مشروعًا معماريًا وهندسيًا منجزًا بقيادة م. عامر الحلحلي في إدارة المشاريع والمكتب الفني والتصميم المعماري بالقصيم واليمن.',
  keywords: 'عامر الحلحلي, مشاريع معمارية, مساكن الجزيرة, الهيئة السعودية للمهندسين, مدير مكتب فني, جامعة الراجحي, بريدة',
  canonicalPath: 'engineering.html',
  ogImage: 'assets/og/og-engineering.png',
  schemas: [buildFaqSchema(engFaqs)],
  content: `
    <section class="page-hero">
      <div class="container page-hero-inner">
        <nav class="breadcrumb" aria-label="مسار التنقل"><a href="index.html" data-i18n="nav.index">الرئيسية</a><span>/</span><span data-i18n="nav.engineering">المشاريع الهندسية</span></nav>
        <span class="badge badge-brass">${icon('award')}<span data-i18n="eng.badge">الهيئة السعودية للمهندسين: 422384</span></span>
        <h1 data-i18n="eng.title">المشاريع الهندسية وإدارة المكتب الفني</h1>
        <p class="lead" data-i18n="eng.lead">سجل موثق لـ 21 مشروعًا معماريًا وهندسيًا بالمملكة العربية السعودية واليمن بالتعاون مع شركة مساكن الجزيرة للمقاولات وجهات حكومية وخاصة. يشمل كل مشروع الجهة والدور والموقع ونطاق العمل.</p>
      </div>
    </section>

    <section class="section">
      <div class="container stack-lg">
        <div class="callout callout-brass">
          <h2 class="sr-only">المؤهلات والعضويات</h2>
          <div class="steps-grid">
            <div>
              <h3 data-i18n="eng.eduTitle">المؤهلات الأكاديمية</h3>
              <ul class="card-features">
                <li>${icon('check')}<span><strong>تمهيدي ماجستير:</strong> جامعة العلوم والتكنولوجيا (2015)</span></li>
                <li>${icon('check')}<span><strong>بكالوريوس هندسة معمارية:</strong> كلية الهندسة، جامعة صنعاء (2013)</span></li>
              </ul>
            </div>
            <div>
              <h3 data-i18n="eng.memTitle">العضويات المهنية</h3>
              <ul class="card-features">
                <li>${icon('check')}<span>عضو الهيئة السعودية للمهندسين (رقم: 422384)</span></li>
                <li>${icon('check')}<span>عضو نقابة المهندسين اليمنيين</span></li>
              </ul>
            </div>
          </div>
        </div>

        <div class="toolbar">
          <div class="search-field">
            ${icon('search')}
            <input type="search" id="catalog-search" class="search-input" placeholder="ابحث باسم المشروع أو الجهة أو المدينة..." data-i18n-placeholder="eng.searchPh">
          </div>
          <div class="filter-bar" role="group" aria-label="تصفية المشاريع حسب الدور">
            <button type="button" class="filter-pill" data-filter="all" aria-pressed="true">كافة المشاريع (${engineering.length})</button>
            <button type="button" class="filter-pill" data-filter="مدير المشروع" aria-pressed="false">مدير المشروع</button>
            <button type="button" class="filter-pill" data-filter="مدير المكتب الفني" aria-pressed="false">مدير المكتب الفني</button>
            <button type="button" class="filter-pill" data-filter="مصمم" aria-pressed="false">تصميم معماري وداخلي</button>
          </div>
          <p id="catalog-count" class="results-count" aria-live="polite">عرض ${engineering.length} من أصل ${engineering.length}</p>
        </div>

        <div class="catalog-grid" data-catalog="engineering" data-json="data/engineering.json">
          ${engineering.map((item) => card('engineering', item)).join('')}
        </div>
        <div id="catalog-empty" class="empty-state" hidden><p data-i18n="eng.empty">لم يتم العثور على مشاريع تطابق البحث الحالي.</p></div>
      </div>
    </section>
    ${renderFaqSection(engFaqs)}
    ${renderContactBand()}`
}), 'utf8');

// ---------- Page 3: islamic.html ----------
const islamicFaqs = [
  { q: 'هل تعمل هذه المنصات الإسلامية على الهواتف بدون تطبيق؟', a: 'نعم، جميعها تطبيقات ويب متجاوبة تعمل مباشرة من متصفح الجوال والحاسوب والأجهزة اللوحية، ومستضافة عبر GitHub Pages.' },
  { q: 'هل تتوفر الأكواد المصدرية للمشاريع الإسلامية؟', a: 'نعم، روابط مستودعات GitHub موجودة داخل كل بطاقة لمن يرغب بالاطلاع أو المساهمة أو الاستفادة في مشاريع خيرية.' }
];

fs.writeFileSync(path.join(ROOT, 'islamic.html'), buildLayout({
  id: 'islamic',
  title: 'الصفحات والمنصات والتطبيقات الإسلامية | م. عامر الحلحلي',
  description: 'منصات وتطبيقات قرآنية مفتوحة المصدر خالية من الإعلانات: مشغل القرآن الكريم الرقمي، راديو القرآن الكريم المباشر 24/7، قاعدة بيانات القرآن، ومحراب رمضان.',
  keywords: 'قرآن كريم, Quran Player, Quran Radio, محراب رمضان, إذاعة القرآن الكريم, عامر الحلحلي',
  canonicalPath: 'islamic.html',
  ogImage: 'assets/og/og-islamic.png',
  bodyClass: 'theme-islamic',
  schemas: [buildFaqSchema(islamicFaqs)],
  content: `
    <section class="page-hero">
      <div class="container page-hero-inner">
        <nav class="breadcrumb" aria-label="مسار التنقل"><a href="index.html" data-i18n="nav.index">الرئيسية</a><span>/</span><span data-i18n="nav.islamic">صفحات إسلامية</span></nav>
        <span class="badge badge-success">${icon('moon-star')}<span data-i18n="isl.badge">مشاريع قرآنية مفتوحة المصدر</span></span>
        <h1 data-i18n="isl.title">الصفحات والمنصات والتطبيقات الإسلامية</h1>
        <p class="lead" data-i18n="isl.lead">مشاريع ويب قرآنية وإسلامية أعددتها لوجه الله تعالى، مجانية وخالية تمامًا من الإعلانات، وتعمل بسلاسة على الجوال والحاسوب لخدمة كتاب الله وتيسير التلاوات والعلوم القرآنية.</p>
      </div>
    </section>

    <section class="section">
      <div class="container stack-lg">
        <div class="toolbar">
          <div class="search-field">
            ${icon('search')}
            <input type="search" id="catalog-search" class="search-input" placeholder="ابحث في المنصات الإسلامية (مشغل، راديو، قاعدة بيانات، رمضان)..." data-i18n-placeholder="isl.searchPh">
          </div>
          <div class="filter-bar" role="group" aria-label="تصفية المنصات الإسلامية">
            <button type="button" class="filter-pill" data-filter="all" aria-pressed="true">كافة المنصات (${islamic.length})</button>
            <button type="button" class="filter-pill" data-filter="تطبيقات القرآن الكريم" aria-pressed="false">مشغل القرآن</button>
            <button type="button" class="filter-pill" data-filter="بث مباشر وإذاعات" aria-pressed="false">راديو القرآن</button>
            <button type="button" class="filter-pill" data-filter="علوم القرآن والبيانات" aria-pressed="false">قواعد البيانات</button>
            <button type="button" class="filter-pill" data-filter="تطبيقات العبادات" aria-pressed="false">محراب رمضان</button>
            <button type="button" class="filter-pill" data-filter="قنوات تيليجرام" aria-pressed="false">قناة القرآن</button>
          </div>
          <p id="catalog-count" class="results-count" aria-live="polite">عرض ${islamic.length} من أصل ${islamic.length}</p>
        </div>

        <h2 class="sr-only">قائمة المنصات الإسلامية</h2>
        <div class="catalog-grid" data-catalog="islamic" data-json="data/islamic.json">
          ${islamic.map((item) => card('islamic', item)).join('')}
        </div>
        <div id="catalog-empty" class="empty-state" hidden><p data-i18n="isl.empty">لم يتم العثور على منصات مطابقة.</p></div>
      </div>
    </section>
    ${renderFaqSection(islamicFaqs)}
    ${renderContactBand()}`
}), 'utf8');

// ---------- Page 4: lisps.html ----------
const lispsFaqs = [
  { q: 'كيف أشغّل ملف الليسب (.lsp) داخل AutoCAD؟', a: 'اكتب أمر APPLOAD أو AP في سطر الأوامر واضغط Enter، ثم حدد ملف الليسب واضغط Load. ويمكن أيضًا إضافته في Startup Suite ليعمل تلقائيًا مع كل جلسة.' },
  { q: 'كيف أتفادى رسالة التحذير الأمنية عند تحميل الليسبات؟', a: 'من نافذة OPTIONS افتح تبويب Files ثم Trusted Locations وأضف مجلد الليسبات الذي وضعته على جهازك.' },
  { q: 'هل جميع الليسبات هنا قابلة للتحميل المباشر؟', a: 'نعم، كل بطاقة تحتوي زر تحميل مباشر لملف .lsp، بالإضافة لزر نسخ أمر التشغيل والاختصار السريع وزر طلب الشرح أو التعديل عبر تليجرام.' }
];

fs.writeFileSync(path.join(ROOT, 'lisps.html'), buildLayout({
  id: 'lisps',
  title: 'مكتبة ليسبات وأدوات الأوتوكاد الذكية (AutoLISP) | م. عامر الحلحلي',
  description: 'مكتبة 39 أداة وليسب أوتوكاد (AutoLISP) جاهزة للتحميل المباشر لحصر الكميات، توليد التخطيطات AL3MERLG، جداول الأبعاد DimTable، تصدير الإحداثيات لقوقل إيرث CAD2MAP، وإدارة البلوكات.',
  keywords: 'ليسبات اوتوكاد, AutoLISP, عامر الحلحلي, AL3MERLG, DimTable, CAD2MAP, BlockManager, حصر كميات',
  canonicalPath: 'lisps.html',
  ogImage: 'assets/og/og-lisps.png',
  schemas: [buildFaqSchema(lispsFaqs)],
  content: `
    <section class="page-hero">
      <div class="container page-hero-inner">
        <nav class="breadcrumb" aria-label="مسار التنقل"><a href="index.html" data-i18n="nav.index">الرئيسية</a><span>/</span><span data-i18n="nav.lisps">ليسبات أوتوكاد</span></nav>
        <span class="badge badge-brass">${icon('compass')}<span data-i18n="lisp.badge">39 أداة AutoLISP للتحميل المباشر</span></span>
        <h1 data-i18n="lisp.title">مكتبة ليسبات وأدوات أوتوكاد الذكية</h1>
        <p class="lead" data-i18n="lisp.lead">أوامر AutoLISP أعددتها وجمعتها لتوفير ساعات من العمل المتكرر في AutoCAD وCivil 3D: توليد التخطيطات، جداول الأبعاد وحصر الكميات، تصدير الإحداثيات لقوقل إيرث، وإدارة البلوكات والنصوص.</p>
      </div>
    </section>

    <section class="section">
      <div class="container stack-lg">
        <div class="callout">
          <h2 style="font-size: var(--text-lg); margin-block-end: var(--space-3);" data-i18n="lisp.guideTitle">كيف تحمّل وتشغّل ليسبات الأوتوكاد؟</h2>
          <div class="steps-grid">
            <div class="step-card">
              <span class="step-num">1</span>
              <strong>أمر APPLOAD</strong>
              <p class="small">اكتب <code>APPLOAD</code> أو <code>AP</code> واضغط Enter، ثم اختر ملف <code>.lsp</code> وانقر Load.</p>
            </div>
            <div class="step-card">
              <span class="step-num">2</span>
              <strong>التشغيل التلقائي (Startup Suite)</strong>
              <p class="small">من نافذة APPLOAD افتح Contents تحت Startup Suite وأضف ملفاتك لتعمل مع فتح الأوتوكاد دائمًا.</p>
            </div>
            <div class="step-card">
              <span class="step-num">3</span>
              <strong>السحب والإفلات</strong>
              <p class="small">اسحب ملف الليسب مباشرة داخل مساحة الرسم، ثم انسخ أمر التشغيل من البطاقة والصقه في سطر الأوامر.</p>
            </div>
          </div>
          <p class="small muted" style="margin-block-start: var(--space-3);">لتفادي رسائل الأمان: اكتب <code>OPTIONS</code> ← تبويب <code>Files</code> ← <code>Trusted Locations</code> وأضف مجلد الليسبات.</p>
        </div>

        <div class="toolbar">
          <div class="search-field">
            ${icon('search')}
            <input type="search" id="catalog-search" class="search-input" placeholder="ابحث باسم الليسب أو أمر التشغيل (مثل: AL3MERLG, SLY, DimTable, CAD2MAP, DBL)..." data-i18n-placeholder="lisp.searchPh">
          </div>
          <div class="filter-bar" role="group" aria-label="تصفية الليسبات بالوسوم">
            <button type="button" class="filter-pill" data-filter="all" aria-pressed="true">كل الليسبات (${lisps.length})</button>
            <button type="button" class="filter-pill" data-filter="حصر,كميات,بيانات" aria-pressed="false">حصر الكميات والجداول</button>
            <button type="button" class="filter-pill" data-filter="مساحة,أبعاد,تفاصيل" aria-pressed="false">المساحة والأبعاد</button>
            <button type="button" class="filter-pill" data-filter="رسم,تعديل" aria-pressed="false">الرسم والتعديل</button>
            <button type="button" class="filter-pill" data-filter="بلوك,رموز" aria-pressed="false">البلوكات والرموز</button>
            <button type="button" class="filter-pill" data-filter="gis,إيرث,خرائط" aria-pressed="false">قوقل إيرث وGIS</button>
            <button type="button" class="filter-pill" data-filter="لوحات,مخططات,ملفات" aria-pressed="false">إخراج اللوحات والملفات</button>
          </div>
          <p id="catalog-count" class="results-count" aria-live="polite">عرض ${lisps.length} من أصل ${lisps.length}</p>
        </div>

        <div class="catalog-grid" data-catalog="lisps" data-json="data/lisps.json">
          ${lisps.map((item) => card('lisps', item)).join('')}
        </div>
        <div id="catalog-empty" class="empty-state" hidden><p data-i18n="lisp.empty">لم يتم العثور على أي ليسب يطابق البحث الحالي.</p></div>

        <div class="callout callout-brass stack-md">
          <h2 data-i18n="lisp.addonTitle">حزمة إضافات الأوتوكاد (ADDON-AUTOCAD)</h2>
          <p class="small" data-i18n="lisp.addonDesc">تجميعة تثبيت سريعة للأوتوكاد تضم 230 خطًا عربيًا وزخرفيًا، أكثر من 20 اختصارًا هندسيًا لملف acad.pgp، 10 إعدادات طباعة Plot Style، قالب رسم متري، و31 ليسبًا جاهزًا بضغطة واحدة.</p>
          <div class="cluster">
            <a href="https://github.com/Alhlhli/ADDON-AUTOCAD" target="_blank" rel="noopener noreferrer" class="btn btn-primary btn-sm">${icon('github')}<span data-i18n="lisp.addonGh">تحميل الحزمة من GitHub</span></a>
            <a href="https://t.me/pro3mer" target="_blank" rel="noopener noreferrer" class="btn btn-telegram btn-sm">${icon('telegram')}<span data-i18n="lisp.addonTg">التحديثات عبر @pro3mer</span></a>
          </div>
        </div>
      </div>
    </section>
    ${renderFaqSection(lispsFaqs)}
    ${renderContactBand()}`
}), 'utf8');

// ---------- Page 5: windows.html ----------
const winFaqs = [
  { q: 'ما الفرق بين النسخ الخفيفة ونسخ المهندسين؟', a: 'النسخ الخفيفة موجهة للأجهزة الضعيفة والمتوسطة مع إزالة التطبيقات الزائدة، بينما نسخ المهندسين مجهزة بحزم التشغيل والأدوات المناسبة لبرامج CAD والرندر.' },
  { q: 'أين تُنشر روابط التحميل والتحديثات لنسخ الويندوز؟', a: 'تُنشر التحديثات والروابط في مواضيع المنتديات المرتبطة بكل بطاقة وكذلك عبر قناة التليجرام الرسمية @pro3mer.' }
];

fs.writeFileSync(path.join(ROOT, 'windows.html'), buildLayout({
  id: 'windows',
  title: 'نسخ الويندوز المعدلة والمطورة | م. عامر الحلحلي',
  description: 'إصدارات ويندوز 11 و10 المعدلة والخفيفة والمخصصة للمهندسين، بالإضافة إلى أدوات الترقية المباشرة والطوارئ WinPE من إعداد م. عامر الحلحلي.',
  keywords: 'ويندوز معدل, ويندوز 11, ويندوز 10 للمهندسين, 26H1, Tiny Windows, WinPE Strelec, عامر الحلحلي',
  canonicalPath: 'windows.html',
  ogImage: 'assets/og/og-windows.png',
  schemas: [buildFaqSchema(winFaqs)],
  content: `
    <section class="page-hero">
      <div class="container page-hero-inner">
        <nav class="breadcrumb" aria-label="مسار التنقل"><a href="index.html" data-i18n="nav.index">الرئيسية</a><span>/</span><span data-i18n="nav.windows">نسخ الويندوز</span></nav>
        <span class="badge">${icon('windows')}<span data-i18n="win.badge">${windows.length} نسخة وأداة أنظمة</span></span>
        <h1 data-i18n="win.title">نسخ الويندوز المعدلة وأدوات الأنظمة</h1>
        <p class="lead" data-i18n="win.lead">إصدارات ويندوز 11 و10 مجهزة بعناية وخالية من البرامج الدعائية، مع نسخ خفيفة للأجهزة المتوسطة وأدوات الترقية المباشرة والطوارئ.</p>
      </div>
    </section>

    <section class="section">
      <div class="container stack-lg">
        <div class="toolbar">
          <div class="search-field">
            ${icon('search')}
            <input type="search" id="catalog-search" class="search-input" placeholder="ابحث باسم النسخة أو الإصدار (26H1, ويندوز 11, مهندسين, Tiny, Strelec)..." data-i18n-placeholder="win.searchPh">
          </div>
          <div class="filter-bar" role="group" aria-label="تصفية نسخ الويندوز">
            <button type="button" class="filter-pill" data-filter="all" aria-pressed="true">كافة النسخ (${windows.length})</button>
            <button type="button" class="filter-pill" data-filter="ويندوز 11,11" aria-pressed="false">ويندوز 11</button>
            <button type="button" class="filter-pill" data-filter="ويندوز 10,10" aria-pressed="false">ويندوز 10</button>
            <button type="button" class="filter-pill" data-filter="خفيف,ضعيف,tiny,مخفف" aria-pressed="false">نسخ خفيفة</button>
            <button type="button" class="filter-pill" data-filter="ترقية,طوارئ,pe,strelec" aria-pressed="false">ترقية وطوارئ</button>
          </div>
          <p id="catalog-count" class="results-count" aria-live="polite">عرض ${windows.length} من أصل ${windows.length}</p>
        </div>

        <h2 class="sr-only">قائمة نسخ الويندوز</h2>
        <div class="catalog-grid" data-catalog="windows" data-json="data/windows.json">
          ${windows.map((item) => card('windows', item)).join('')}
        </div>
        <div id="catalog-empty" class="empty-state" hidden><p data-i18n="win.empty">لم يتم العثور على أي نسخة مطابقة للبحث.</p></div>
      </div>
    </section>
    ${renderFaqSection(winFaqs)}
    ${renderContactBand()}`
}), 'utf8');

// ---------- Page 6: programs.html ----------
const progFaqs = [
  { q: 'هل توجد برامج أنشأتها أو عدلتها بنفسي؟', a: 'نعم، استخدم زر التصفية «برامج أنشأتها أو عدلتها» لعرض الأدوات المطورة مباشرة مثل Advanced Office Manager وحزمة ADDON-AUTOCAD وأداة pro3mer وTempCleaner.' },
  { q: 'أين أجد البرامج المعربة بالكامل؟', a: 'أفردت صفحة مستقلة للبرامج العالمية المعربة مع إثباتات التوثيق الرسمي لبعضها في صفحة تعريب البرامج.' }
];

fs.writeFileSync(path.join(ROOT, 'programs.html'), buildLayout({
  id: 'programs',
  title: 'البرامج والمشاريع ومستودعات GitHub | م. عامر الحلحلي',
  description: `تجميعة ${programs.length} برنامجًا وأداة تثبيت صامت ومشروع GitHub من تطوير وشرح م. عامر الحلحلي: ADDON-AUTOCAD، pro3mer، برامج PDF، أوفيس، وصيانة النظام.`,
  keywords: 'برامج صامتة, برامج هندسية, pro3mer, ADDON-AUTOCAD, TempCleaner, Advanced Office Manager, عامر الحلحلي',
  canonicalPath: 'programs.html',
  ogImage: 'assets/og/og-programs.png',
  schemas: [buildFaqSchema(progFaqs)],
  content: `
    <section class="page-hero">
      <div class="container page-hero-inner">
        <nav class="breadcrumb" aria-label="مسار التنقل"><a href="index.html" data-i18n="nav.index">الرئيسية</a><span>/</span><span data-i18n="nav.programs">البرامج والمشاريع</span></nav>
        <span class="badge badge-brass">${icon('code')}<span data-i18n="prog.badge">${programs.length} برنامجًا وأداة ومشروعًا</span></span>
        <h1 data-i18n="prog.title">البرامج الصامتة والأدوات ومشاريع GitHub</h1>
        <p class="lead" data-i18n="prog.lead">الأدوات والبرمجيات التي قمت بتطويرها أو إعداد نسخها الصامتة أو شرحها وتكييفها لتسهيل عمل المهندس والمستخدم العربي.</p>
      </div>
    </section>

    <section class="section">
      <div class="container stack-lg">
        <div class="callout cluster" style="justify-content: space-between;">
          <div class="stack-sm">
            <strong data-i18n="prog.calloutTitle">هل تبحث عن البرامج العالمية المعربة تحديدًا؟</strong>
            <span class="small muted">PDF-XChange، Foxit PhantomPDF، Lumion، D5 Render، Camtasia، 7-Zip، MPC-BE، DuckLock، FxSound.</span>
          </div>
          <div class="cluster">
            <a href="localization.html" class="btn btn-primary btn-sm">${icon('globe')}<span data-i18n="prog.calloutBtn">فتح صفحة التعريب</span></a>
            <a href="https://t.me/+966504667646?text=%D8%A7%D9%84%D8%B3%D9%84%D8%A7%D9%85%20%D8%B9%D9%84%D9%8A%D9%83%D9%85%20%D9%85.%20%D8%B9%D8%A7%D9%85%D8%B1%D8%8C%20%D8%A3%D9%88%D8%AF%20%D8%B7%D9%84%D8%A8%20%D8%A8%D8%B1%D9%86%D8%A7%D9%85%D8%AC%20%D8%A3%D9%88%20%D9%85%D9%84%D9%81%3A%20" target="_blank" rel="noopener noreferrer" class="btn btn-telegram btn-sm">${icon('telegram')}<span data-i18n="prog.calloutReq">طلب برنامج أو ملف</span></a>
          </div>
        </div>

        <div class="toolbar">
          <div class="search-field">
            ${icon('search')}
            <input type="search" id="catalog-search" class="search-input" placeholder="ابحث باسم البرنامج أو التقنية (pro3mer, AutoCAD, Foxit, AOM, TempCleaner)..." data-i18n-placeholder="prog.searchPh">
          </div>
          <div class="filter-bar" role="group" aria-label="تصفية البرامج بالنوع والوسوم">
            <button type="button" class="filter-pill" data-filter="all" aria-pressed="true">كافة البرامج (${programs.length})</button>
            <button type="button" class="filter-pill" data-filter="github" aria-pressed="false">GitHub</button>
            <button type="button" class="filter-pill" data-filter="created" aria-pressed="false">برامج أنشأتها أو عدلتها</button>
            <button type="button" class="filter-pill" data-filter="tutorial" aria-pressed="false">شروحات ومواضيع</button>
            <button type="button" class="filter-pill" data-filter="كاد,هندس,رندر,معمار,طباعة" aria-pressed="false">هندسية وكاد</button>
            <button type="button" class="filter-pill" data-filter="pdf" aria-pressed="false">أدوات PDF</button>
            <button type="button" class="filter-pill" data-filter="أوفيس,إكسل,office,excel" aria-pressed="false">أوفيس وإكسل</button>
            <button type="button" class="filter-pill" data-filter="صيانة,تسريع,تنظيف,شبكات" aria-pressed="false">صيانة وتسريع</button>
          </div>
          <p id="catalog-count" class="results-count" aria-live="polite">عرض ${programs.length} من أصل ${programs.length}</p>
        </div>

        <h2 class="sr-only">قائمة البرامج والمشاريع</h2>
        <div class="catalog-grid" data-catalog="programs" data-json="data/programs.json">
          ${programs.map((item) => card('programs', item)).join('')}
        </div>
        <div id="catalog-empty" class="empty-state" hidden><p data-i18n="prog.empty">لم يتم العثور على برامج تطابق البحث الحالي.</p></div>
      </div>
    </section>
    ${renderFaqSection(progFaqs)}
    ${renderContactBand()}`
}), 'utf8');

// ---------- Page 7: localization.html ----------
const locFaqs = [
  { q: 'هل توجد تعريبات معتمدة رسميًا من الشركات المطورة؟', a: 'نعم، بعض المشاريع مثل PDF-XChange Editor تتضمن روابط توثيق رسمية مباشرة من موقع الشركة المطورة وتظهر داخل البطاقة بشارة «إثبات رسمي».' },
  { q: 'كيف أطلب تعريب برنامج جديد؟', a: 'يمكنك مراسلتي عبر قناة البرامج @pro3mer أو واتساب مباشر لاقتراح أي برنامج هندسي أو تقني يحتاج إلى تعريب.' }
];

fs.writeFileSync(path.join(ROOT, 'localization.html'), buildLayout({
  id: 'localization',
  title: 'تعريب البرمجيات العالمية وتخصيصها | م. عامر الحلحلي',
  description: `مكتبة تضم ${localization.length} تعريبًا لبرامج التصميم والوسائط وأدوات ويندوز.`,
  keywords: 'تعريب البرامج, تعريب PDF-XChange, تعريب Lumion, تعريب D5 Render, تعريب Camtasia, تعريب 7-Zip, عامر الحلحلي',
  canonicalPath: 'localization.html',
  ogImage: 'assets/og/og-localization.png',
  schemas: [buildFaqSchema(locFaqs)],
  content: `
    <section class="page-hero">
      <div class="container page-hero-inner">
        <nav class="breadcrumb" aria-label="مسار التنقل"><a href="index.html" data-i18n="nav.index">الرئيسية</a><span>/</span><span data-i18n="nav.localization">تعريب البرامج</span></nav>
        <span class="badge badge-success">${icon('globe')}<span data-i18n="loc.badge">${localization.length} برنامجًا معرّبًا</span></span>
        <h1 data-i18n="loc.title">مكتبة البرامج العالمية المعربة والمطورة</h1>
        <p class="lead" data-i18n="loc.lead">تعريب واجهات أشهر برامج الرندر المعماري وملفات PDF والمونتاج والضغط والصوتيات مع الحفاظ على دقة المصطلح الهندسي والتقني.</p>
      </div>
    </section>

    <section class="section">
      <div class="container stack-lg">
        <div class="toolbar">
          <div class="search-field">
            ${icon('search')}
            <input type="search" id="catalog-search" class="search-input" placeholder="ابحث في البرامج المعربة (PDF-XChange, Lumion, D5, Camtasia, 7-Zip, MPC-BE)..." data-i18n-placeholder="loc.searchPh">
          </div>
          <div class="filter-bar" role="group" aria-label="تصفية البرامج المعربة">
            <button type="button" class="filter-pill" data-filter="all" aria-pressed="true">كافة البرامج (${localization.length})</button>
            <button type="button" class="filter-pill" data-filter="github" aria-pressed="false">GitHub</button>
            <button type="button" class="filter-pill" data-filter="رندر,معمار,lumion,d5" aria-pressed="false">الرندر (Lumion / D5)</button>
            <button type="button" class="filter-pill" data-filter="pdf,xchange,phantom,foxit" aria-pressed="false">أدوات PDF</button>
            <button type="button" class="filter-pill" data-filter="مونتاج,camtasia" aria-pressed="false">المونتاج</button>
            <button type="button" class="filter-pill" data-filter="نظام,7zip,ducklock,حماية" aria-pressed="false">النظام والأمن</button>
            <button type="button" class="filter-pill" data-filter="ميديا,صوت,mpc,fxsound" aria-pressed="false">الميديا والصوتيات</button>
          </div>
          <p id="catalog-count" class="results-count" aria-live="polite">عرض ${localization.length} من أصل ${localization.length}</p>
        </div>

        <h2 class="sr-only">قائمة البرامج المعربة</h2>
        <div class="catalog-grid" data-catalog="localization" data-json="data/localization.json">
          ${localization.map((item) => card('localization', item)).join('')}
        </div>
        <div id="catalog-empty" class="empty-state" hidden><p data-i18n="loc.empty">لم يتم العثور على برامج معربة مطابقة.</p></div>

        <div class="callout callout-success cluster" style="justify-content: space-between;">
          <div class="stack-sm">
            <strong data-i18n="loc.calloutTitle">هل تحتاج تعريبًا أو تحديثًا لإصدار جديد؟</strong>
            <span class="small muted" data-i18n="loc.calloutDesc">يتم نشر التحديثات باستمرار في قناة @pro3mer، ويمكنك التواصل مباشرة للاستفسار عن تعريب البرامج.</span>
          </div>
          <div class="cluster">
            <a href="https://t.me/pro3mer" target="_blank" rel="noopener noreferrer" class="btn btn-telegram btn-sm">${icon('telegram')}<span data-i18n="loc.calloutTg">قناة @pro3mer</span></a>
            <a href="https://wa.me/966504667646?text=استفسار_عن_تعريب_البرامج" target="_blank" rel="noopener noreferrer" class="btn btn-whatsapp btn-sm">${icon('whatsapp')}<span data-i18n="loc.calloutWa">استفسار عن التعريب</span></a>
          </div>
        </div>
      </div>
    </section>
    ${renderFaqSection(locFaqs)}
    ${renderContactBand()}`
}), 'utf8');

// ---------- Page 8: telegram.html ----------
const tgFaqs = [
  { q: 'ما هي القناة الأساسية للبرامج والليسبات؟', a: 'قناة البرامج الهندسية @pro3mer هي القناة الرئيسية لتحديثات البرامج والليسبات وحزم التعريب ونسخ الويندوز.' },
  { q: 'كيف أطلب برنامجًا أو ملفًا غير موجود في القنوات؟', a: 'استخدم زر «طلب ملف أو برنامج» لتفتح محادثة تليجرام جاهزة مع م. عامر على الرقم ‎+966 504667646‎.' }
];

fs.writeFileSync(path.join(ROOT, 'telegram.html'), buildLayout({
  id: 'telegram',
  title: 'قنوات ومجتمعات التليجرام واليوتيوب | م. عامر الحلحلي',
  description: 'الشبكة الرسمية لقنوات م. عامر الحلحلي على تليجرام ويوتيوب: @pro3mer، @apk3mer، @ppt3mer، @quran3mer، @eng3mer، @cod3mer، @alhlhli، و@hlhli.',
  keywords: 'تليجرام عامر الحلحلي, pro3mer, apk3mer, eng3mer, quran3mer, cod3mer, ppt3mer',
  canonicalPath: 'telegram.html',
  ogImage: 'assets/og/og-telegram.png',
  schemas: [buildFaqSchema(tgFaqs)],
  content: `
    <section class="page-hero">
      <div class="container page-hero-inner">
        <nav class="breadcrumb" aria-label="مسار التنقل"><a href="index.html" data-i18n="nav.index">الرئيسية</a><span>/</span><span data-i18n="nav.telegram">قنوات التليجرام</span></nav>
        <span class="badge badge-telegram">${icon('telegram')}<span data-i18n="tg.badge">${telegram.length} قنوات ومجتمعات رسمية</span></span>
        <h1 data-i18n="tg.title">قنوات ومجتمعات التليجرام واليوتيوب</h1>
        <p class="lead" data-i18n="tg.lead">اشترك في القنوات المتخصصة للوصول المباشر إلى البرامج الهندسية، تطبيقات الأندرويد، ملفات الباوربوينت، القرآن الكريم، الكود السعودي، والشروحات المرئية.</p>
        <div class="cluster" style="margin-block-start: var(--space-2);">
          <a href="${esc(site.contact.telegramRequestUrl)}" target="_blank" rel="noopener noreferrer" class="btn btn-primary">${icon('download')}<span data-i18n="tg.reqBtn">طلب ملف أو برنامج</span></a>
          <a href="${esc(site.contact.telegramPrograms)}" target="_blank" rel="noopener noreferrer" class="btn btn-telegram">${icon('telegram')}<span data-i18n="tg.proBtn">قناة البرامج @pro3mer</span></a>
        </div>
      </div>
    </section>

    <section class="section">
      <div class="container stack-lg">
        <div class="callout cluster" style="justify-content: space-between;">
          <div class="stack-sm">
            <strong data-i18n="tg.bannerTitle">هل تحتاج ملفًا أو ليسبًا غير متوفر في القنوات؟</strong>
            <span class="small muted" data-i18n="tg.bannerDesc">أرسل طلبك مباشرة عبر تليجرام (+966 504667646) أو واتساب وسأوفره لك إن كان متاحًا.</span>
          </div>
          <a href="${esc(site.contact.telegramRequestUrl)}" target="_blank" rel="noopener noreferrer" class="btn btn-telegram btn-sm">${icon('telegram')}<span data-i18n="tg.bannerBtn">إرسال طلب مباشر</span></a>
        </div>

        <h2 class="sr-only">قائمة قنوات التليجرام واليوتيوب</h2>
        <div class="catalog-grid">
          ${telegram.map((item) => card('telegram', item)).join('')}
        </div>
      </div>
    </section>
    ${renderFaqSection(tgFaqs)}
    ${renderContactBand()}`
}), 'utf8');

// ---------- Page 9: articles.html ----------
const artFaqs = [
  { q: 'أين نُشرت هذه المقالات في الأصل؟', a: 'المقالات والشروحات أرشيف لمواضيعي المنشورة في منتديات الشارقة سوفت ومنتديات المشاغب ومنتدى زيزووم للأمن والحماية، مع روابط مباشرة للمواضيع الأصلية.' },
  { q: 'هل يمكن قراءة المقالات بدون JavaScript؟', a: 'نعم، يحتوي كل مقال على قسم «قراءة سريعة داخل الصفحة» يعمل بتقنية HTML الأصلية بدون أي سكربتات.' }
];

fs.writeFileSync(path.join(ROOT, 'articles.html'), buildLayout({
  id: 'articles',
  title: 'المواضيع والمقالات والشروحات التقنية | م. عامر الحلحلي',
  description: 'أرشيف 22 مقالًا وشرحًا تقنيًا للمهندس عامر الحلحلي في منتديات الشارقة سوفت والمشاغب وزيزووم: صيانة الويندوز، أوامر CMD، أتمتة الأوفيس، وبرامج الهندسة.',
  keywords: 'مقالات عامر الحلحلي, شروحات ويندوز, أوامر CMD, الشارقة سوفت, المشاغب, زيزووم',
  canonicalPath: 'articles.html',
  ogImage: 'assets/og/og-articles.png',
  schemas: [buildFaqSchema(artFaqs)],
  content: `
    <section class="page-hero">
      <div class="container page-hero-inner">
        <nav class="breadcrumb" aria-label="مسار التنقل"><a href="index.html" data-i18n="nav.index">الرئيسية</a><span>/</span><span data-i18n="nav.articles">المقالات</span></nav>
        <span class="badge">${icon('file-text')}<span data-i18n="art.badge">${articles.length} مقالًا وشرحًا تقنيًا</span></span>
        <h1 data-i18n="art.title">المواضيع والمقالات والشروحات التقنية</h1>
        <p class="lead" data-i18n="art.lead">أرشيف المقالات والشروحات المنشورة في منتديات الشارقة سوفت والمشاغب وزيزووم حول تخصيص الويندوز وصيانته، أوامر CMD، التثبيت الصامت، والحلول الهندسية.</p>
      </div>
    </section>

    <section class="section">
      <div class="container stack-lg">
        <div class="toolbar">
          <div class="search-field">
            ${icon('search')}
            <input type="search" id="catalog-search" class="search-input" placeholder="ابحث في المقالات (AOM, SketchUp, Camtasia, PDF, CMD, طابعة)..." data-i18n-placeholder="art.searchPh">
          </div>
          <div class="filter-bar" role="group" aria-label="تصفية المقالات">
            <button type="button" class="filter-pill" data-filter="all" aria-pressed="true">كافة المقالات (${articles.length})</button>
            <button type="button" class="filter-pill" data-filter="تخصيص,صيانة" aria-pressed="false">تخصيص وصيانة</button>
            <button type="button" class="filter-pill" data-filter="أنظمة,ترقية" aria-pressed="false">الويندوز والترقية</button>
            <button type="button" class="filter-pill" data-filter="تطوير,تفعيل,برمجيات" aria-pressed="false">تطوير وتفعيل</button>
            <button type="button" class="filter-pill" data-filter="صامتة,pdf" aria-pressed="false">صامتة وPDF</button>
            <button type="button" class="filter-pill" data-filter="كاد,هندسة,sketchup" aria-pressed="false">كاد وهندسة</button>
            <button type="button" class="filter-pill" data-filter="شبكات,واي فاي" aria-pressed="false">الشبكات</button>
          </div>
          <p id="catalog-count" class="results-count" aria-live="polite">عرض ${articles.length} من أصل ${articles.length}</p>
        </div>

        <h2 class="sr-only">أرشيف المقالات والشروحات</h2>
        <div class="catalog-grid" data-catalog="articles" data-json="data/articles.json">
          ${articles.map((item) => card('articles', item)).join('')}
        </div>
        <div id="catalog-empty" class="empty-state" hidden><p data-i18n="art.empty">لم يتم العثور على مقالات تطابق البحث الحالي.</p></div>
      </div>
    </section>
    ${renderFaqSection(artFaqs)}
    ${renderContactBand()}`
}), 'utf8');

// ---------- Page 10: youtube.html ----------
const ytFaqs = [
  { q: 'ما أبرز المواضيع في قناة اليوتيوب @hlhli؟', a: 'تركز القناة على أسرار تسريع العمل في الأوتوكاد، سلسلة إضافات 1001bit pro لبرنامج SketchUp، تثبيت وتعريب لوميون، وحلول تقنية وصيانة الحاسوب.' },
  { q: 'هل يمكن مشاهدة الفيديوهات دون مغادرة الموقع؟', a: 'نعم، اضغط زر «مشاهدة هنا» ليُفتح المشغل المدمج الصديق للخصوصية (youtube-nocookie.com) أو انتقل مباشرة إلى يوتيوب.' }
];

fs.writeFileSync(path.join(ROOT, 'youtube.html'), buildLayout({
  id: 'youtube',
  title: 'شروحات وفيديوهات اليوتيوب (@hlhli) | م. عامر الحلحلي',
  description: 'مكتبة مرئية تضم 30 فيديو و4 قوائم تشغيل رسمية للمهندس عامر الحلحلي على يوتيوب (@hlhli): أوتوكاد، سكتش اب 1001bit pro، لوميون، وصيانة النظام.',
  keywords: 'يوتيوب عامر الحلحلي, hlhli, شرح أوتوكاد, 1001bit pro سكتش اب, تعريب لوميون',
  canonicalPath: 'youtube.html',
  ogImage: 'assets/og/og-youtube.png',
  schemas: [buildFaqSchema(ytFaqs)],
  content: `
    <section class="page-hero">
      <div class="container page-hero-inner">
        <nav class="breadcrumb" aria-label="مسار التنقل"><a href="index.html" data-i18n="nav.index">الرئيسية</a><span>/</span><span data-i18n="nav.youtube">شروحات اليوتيوب</span></nav>
        <span class="badge badge-youtube">${icon('youtube')}<span data-i18n="yt.badge">القناة الرسمية: @hlhli</span></span>
        <h1 data-i18n="yt.title">شروحات الأوتوكاد وسكتش اب ولوميون والتقنية</h1>
        <p class="lead" data-i18n="yt.lead">مكتبة مرئية تضم ${youtube.videos.length} فيديو و${youtube.playlists.length} قوائم تشغيل متخصصة من إعدادي على يوتيوب بإجمالي يتجاوز 240K مشاهدة.</p>
        <div class="cluster" style="margin-block-start: var(--space-2);">
          <a href="${esc(site.contact.youtube)}" target="_blank" rel="noopener noreferrer" class="btn btn-youtube">${icon('youtube')}<span data-i18n="yt.subBtn">الاشتراك في القناة @hlhli</span></a>
          <a href="${esc(site.contact.telegramPrograms)}" target="_blank" rel="noopener noreferrer" class="btn btn-telegram">${icon('telegram')}<span data-i18n="yt.tgBtn">قناة البرامج @pro3mer</span></a>
        </div>
      </div>
    </section>

    <section class="section">
      <div class="container stack-lg">
        <div>
          <div class="section-head">
            <div class="section-head-copy">
              <h2 data-i18n="yt.plHeading">قوائم التشغيل الرسمية (${youtube.playlists.length})</h2>
              <p class="small muted" data-i18n="yt.plSub">سلاسل تعليمية مرتبة لمتابعة الدروس خطوة بخطوة.</p>
            </div>
          </div>
          <div class="catalog-grid">
            ${youtube.playlists.map((pl) => card('youtube-playlists', pl)).join('')}
          </div>
        </div>

        <div class="stack-md">
          <div class="section-head">
            <div class="section-head-copy">
              <h2 data-i18n="yt.vidHeading">مكتبة الفيديوهات الكاملة (${youtube.videos.length})</h2>
              <p class="small muted" data-i18n="yt.vidSub">ابحث وفلتر الدروس حسب البرنامج أو الموضوع.</p>
            </div>
          </div>

          <div class="toolbar">
            <div class="search-field">
              ${icon('search')}
              <input type="search" id="catalog-search" class="search-input" placeholder="ابحث في الفيديوهات (أوتوكاد، سكتش اب، لوميون، 1001bit، ترقيم)..." data-i18n-placeholder="yt.searchPh">
            </div>
            <div class="filter-bar" role="group" aria-label="تصفية الفيديوهات">
              <button type="button" class="filter-pill" data-filter="all" aria-pressed="true">كافة الفيديوهات (${youtube.videos.length})</button>
              <button type="button" class="filter-pill" data-filter="أوتوكاد,كاد,autocad" aria-pressed="false">أوتوكاد</button>
              <button type="button" class="filter-pill" data-filter="سكتش اب,sketchup,1001bit" aria-pressed="false">سكتش اب و1001bit</button>
              <button type="button" class="filter-pill" data-filter="لوميون,lumion,رندر" aria-pressed="false">لوميون ورندر</button>
              <button type="button" class="filter-pill" data-filter="كمبيوتر,تقنية,ويندوز,تعريب,band" aria-pressed="false">كمبيوتر وتعريب</button>
              <button type="button" class="filter-pill" data-filter="هندسة,مشاريع,تصميم" aria-pressed="false">هندسة وتصميم</button>
            </div>
            <p id="catalog-count" class="results-count" aria-live="polite">عرض ${youtube.videos.length} من أصل ${youtube.videos.length}</p>
          </div>

          <div class="catalog-grid" data-catalog="youtube-videos" data-json="data/youtube.json">
            ${youtube.videos.map((v) => card('youtube-videos', v)).join('')}
          </div>
          <div id="catalog-empty" class="empty-state" hidden><p data-i18n="yt.empty">لم يتم العثور على فيديوهات تطابق البحث الحالي.</p></div>
        </div>
      </div>
    </section>
    ${renderFaqSection(ytFaqs)}
    ${renderContactBand()}`
}), 'utf8');

const custom = programs.filter(p => p.programType === 'created');
function collectionPage(id, title, description, body) {
  fs.writeFileSync(path.join(ROOT, id + '.html'), buildLayout({
    id, title: title + ' | م. عامر الحلحلي', description, keywords: title + ', GitHub, عامر الحلحلي',
    canonicalPath: id + '.html', ogImage: 'assets/og/og-programs.png',
    content: `<section class="page-hero"><div class="container page-hero-inner">
      <nav class="breadcrumb"><a href="index.html" data-i18n="nav.index">الرئيسية</a><span>/</span><span data-i18n="nav.${id}">${title}</span></nav>
      <h1 data-i18n="nav.${id}">${title}</h1>
      <p class="lead" data-i18n="${id}.lead">${description}</p>
    </div></section>
    <section class="section"><div class="container stack-lg">${body}</div></section>`
  }), 'utf8');
}

collectionPage('custom','البرامج المخصصة','أدوات طوّرتها أو عدّلتها، مع روابط الكود المصدري أو شرح كل برنامج.', `
  <div class="search-field">${icon('search')}<input id="catalog-search" class="search-input" type="search" aria-label="بحث في البرامج المخصصة" placeholder="ابحث في البرامج المخصصة…" data-i18n-placeholder="custom.search"></div>
  <div class="filter-bar">
    <button class="filter-pill" data-filter="all" aria-pressed="true">الكل</button>
    <button class="filter-pill" data-filter="github" aria-pressed="false">GitHub</button>
    <button class="filter-pill" data-filter="هندس,SketchUp,AutoCAD" aria-pressed="false">هندسة وتصميم</button>
    <button class="filter-pill" data-filter="صيانة,تنظيف,ويندوز" aria-pressed="false">صيانة ويندوز</button>
  </div>
  <p id="catalog-count" class="results-count" aria-live="polite">${custom.length} برنامجًا وأداة</p>
  <div class="catalog-grid" data-custom data-catalog="programs" data-json="data/programs.json">${custom.map(item=>card('programs',item)).join('')}</div>
  <div id="catalog-empty" class="empty-state" hidden data-i18n="prog.empty">لم يتم العثور على برامج تطابق البحث الحالي.</div>`);

const groups = {all:'الكل',programs:'البرامج',islamic:'المنصات الإسلامية',localization:'تعريب البرامج',website:'تحديثات الموقع'};
collectionPage('updates','ما الجديد؟','تابع المشاريع الجديدة ومساهمات التعريب وتحسينات الموقع.', `
  <div class="filter-bar" id="update-filters">${Object.entries(groups).map(([key,title])=>`
    <button class="filter-pill" data-group="${key}" aria-pressed="${key==='all'}" data-i18n="${['website','all'].includes(key)?'updates':'nav'}.${key}">${title}</button>`).join('')}
  </div>
  <div class="journal">
    <a href="custom.html" data-entry="website"><span class="badge">تحديث الموقع</span><div><h2>دليل البرامج المخصصة</h2><p>ابحث بالاسم أو صفِّ الأدوات حسب مجال الاستخدام، وانتقل مباشرة إلى مستودع البرنامج.</p></div>${icon('arrow-left','icon dir-flip')}</a>
    <a href="engineering.html" data-entry="website"><span class="badge">تحديث الموقع</span><div><h2>صور المشاريع الهندسية</h2><p>صور WebP محلية خفيفة للمعاينة، مع نسخة أكبر عند الضغط على الصورة.</p></div>${icon('arrow-left','icon dir-flip')}</a>
    ${changes.map(([type,item])=>`<a href="${type}.html#${esc(item.id)}" data-entry="${type}">
      <div><span class="badge">${groups[type]}</span><time dir="ltr" datetime="${item.updatedAt}">${item.updatedAt}</time></div>
      <div><h2>${esc(item.title)}</h2><p>${esc(item.description)}</p></div>${icon('arrow-left','icon dir-flip')}</a>`).join('')}
  </div>`);

// ---------- Regenerate data/search-index.json (single unified build pipeline) ----------
const searchIndex = [
  ...site.navigation.map((nav) => ({
    type: 'page',
    section: 'صفحات الموقع',
    title: nav.label,
    summary: `الانتقال مباشرة إلى صفحة ${nav.label}`,
    url: nav.href,
    tags: [nav.shortLabel, nav.id]
  })),
  ...engineering.map((p) => ({
    type: 'engineering',
    section: 'المشاريع الهندسية',
    title: p.title,
    summary: `${p.client} • ${p.role} • ${p.location} — ${p.description}`,
    url: `engineering.html#${p.id}`,
    tags: p.tags
  })),
  ...islamic.map((item) => ({
    type: 'islamic',
    section: 'صفحات إسلامية',
    title: item.title,
    summary: item.description,
    url: `islamic.html#${item.id}`,
    tags: item.tags
  })),
  ...lisps.map((l) => ({
    type: 'lisps',
    section: 'ليسبات أوتوكاد',
    title: `${l.name} (${l.command}${l.alias ? ' / ' + l.alias : ''})`,
    summary: l.summary,
    url: `lisps.html#${l.id}`,
    tags: [...l.tags, l.command, l.alias].filter(Boolean)
  })),
  ...windows.map((w) => ({
    type: 'windows',
    section: 'نسخ الويندوز',
    title: w.title,
    summary: w.description,
    url: `windows.html#${w.id}`,
    tags: [...w.tags, w.version].filter(Boolean)
  })),
  ...programs.map((p) => ({
    type: 'programs',
    section: 'البرامج والمشاريع',
    title: p.title,
    summary: p.description,
    url: `programs.html#${p.id}`,
    tags: p.tags
  })),
  ...localization.map((loc) => ({
    type: 'localization',
    section: 'تعريب البرامج',
    title: loc.title,
    summary: loc.description,
    url: `localization.html#${loc.id}`,
    tags: [...loc.tags, loc.originalName].filter(Boolean)
  })),
  ...telegram.map((tg) => ({
    type: 'telegram',
    section: 'قنوات التليجرام',
    title: `${tg.name} (${tg.username})`,
    summary: tg.description,
    url: `telegram.html#${tg.id}`,
    tags: [...tg.tags, tg.username]
  })),
  ...articles.map((art) => ({
    type: 'articles',
    section: 'المقالات والشروحات',
    title: art.title,
    summary: art.summary,
    url: `articles.html#${art.id}`,
    tags: art.tags
  })),
  ...youtube.playlists.map((pl) => ({
    type: 'youtube',
    section: 'قوائم تشغيل يوتيوب',
    title: pl.title,
    summary: pl.description,
    url: `youtube.html#${pl.id}`,
    tags: [pl.category, pl.videoCount]
  })),
  ...youtube.videos.map((v) => ({
    type: 'youtube',
    section: 'شروحات اليوتيوب',
    title: v.title,
    summary: v.description,
    url: `youtube.html#${v.id}`,
    tags: [v.category, v.badge].filter(Boolean)
  }))
];
fs.writeFileSync(path.join(ROOT, 'data', 'search-index.json'), JSON.stringify(searchIndex, null, 2), 'utf8');

// ---------- SEO & GEO Files: sitemap.xml, robots.txt, llms.txt ----------
const pages = [
  { path: 'custom.html', priority: '0.9' },
  { path: 'updates.html', priority: '0.9' },
  { path: '', priority: '1.0' },
  { path: 'engineering.html', priority: '0.9' },
  { path: 'lisps.html', priority: '0.9' },
  { path: 'programs.html', priority: '0.9' },
  { path: 'windows.html', priority: '0.8' },
  { path: 'localization.html', priority: '0.8' },
  { path: 'islamic.html', priority: '0.8' },
  { path: 'telegram.html', priority: '0.7' },
  { path: 'articles.html', priority: '0.8' },
  { path: 'youtube.html', priority: '0.8' }
];

const oldMap = fs.existsSync('sitemap.xml') ? fs.readFileSync('sitemap.xml','utf8') : '';
const previousDate = oldMap.match(/<lastmod>([^<]+)/)?.[1];
const changed = !previousDate || before.trim()!==JSON.stringify(site,null,2);
fs.writeFileSync(path.join(ROOT, 'sitemap.xml'), `<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
${pages.map((p) => `  <url>
    <loc>${BASE_URL}${p.path}</loc>
    <lastmod>${changed?TODAY:previousDate}</lastmod>
    <priority>${p.priority}</priority>
  </url>`).join('\n')}
</urlset>
`, 'utf8');

fs.writeFileSync(path.join(ROOT, 'robots.txt'), `User-agent: *\nAllow: /\n\nSitemap: ${BASE_URL}sitemap.xml\n`, 'utf8');

fs.writeFileSync(path.join(ROOT, 'llms.txt'), `# م. عامر الحلحلي (Eng. Amer Al-Hlhli | AL3MER / pro3mer)

> الموقع الرسمي للمهندس عامر الحلحلي: مهندس معماري أول ومدير مشاريع ومدير المكتب الفني (عضو الهيئة السعودية للمهندسين رقم 422384 ونقابة المهندسين اليمنيين)، ومطور أدوات AutoLISP ونسخ ويندوز معدلة وتعريب برامج ومنصات قرآنية مفتوحة المصدر.

## الصفحات الرئيسية
- [الرئيسية](${BASE_URL}): نبذة، مسارات التصفح، إحصائيات حقيقية، وتواصل مباشر.
- [المشاريع الهندسية](${BASE_URL}engineering.html): ${engineering.length} دراسة حالة لمشاريع معمارية وإدارة مكتب فني.
- [ليسبات أوتوكاد](${BASE_URL}lisps.html): ${lisps.length} أداة AutoLISP للتحميل المباشر مع أوامر التشغيل.
- [ما الجديد؟](${BASE_URL}updates.html)
- [البرامج المخصصة](${BASE_URL}custom.html)
- [البرامج والمشاريع](${BASE_URL}programs.html): ${programs.length} برنامجًا وأداة صامتة ومستودعات GitHub.
- [نسخ الويندوز](${BASE_URL}windows.html): ${windows.length} نسخة ويندوز وأداة ترقية وطوارئ.
- [تعريب البرامج](${BASE_URL}localization.html): ${localization.length} برنامجًا معرّبًا.
- [الصفحات الإسلامية](${BASE_URL}islamic.html): ${islamic.length} منصات قرآنية وإسلامية مفتوحة المصدر بدون إعلانات.
- [قنوات التليجرام](${BASE_URL}telegram.html): ${telegram.length} قنوات ومجتمعات رسمية.
- [المقالات والشروحات](${BASE_URL}articles.html): ${articles.length} مقالًا وشرحًا تقنيًا.
- [شروحات اليوتيوب](${BASE_URL}youtube.html): ${youtube.videos.length} فيديو و${youtube.playlists.length} قوائم تشغيل على قناة @hlhli.

## بيانات التواصل
- الهاتف وواتساب: +966 504667646 (@alhlhli)
- البريد: alhlhli@gmail.com
- قناة البرامج على تليجرام: https://t.me/pro3mer
- يوتيوب: https://www.youtube.com/@hlhli
- GitHub: https://github.com/alhlhli
`, 'utf8');

console.log(`Built 12 HTML pages + search-index.json (${searchIndex.length} entries) + sitemap.xml + robots.txt + llms.txt`);
