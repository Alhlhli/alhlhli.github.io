import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';

const ROOT = process.cwd();
const HTML_FILES = [
  'custom.html', 'updates.html', 'index.html', 'engineering.html', 'islamic.html', 'lisps.html', 'windows.html',
  'programs.html', 'localization.html', 'telegram.html', 'articles.html', 'youtube.html'
];
const CSS_FILES = ['css/tokens.css', 'css/base.css', 'css/components.css', 'css/studio.css'];
const JS_FILES = [
  'js/villa.js', 'js/templates.js', 'js/main.js', 'js/i18n.js', 'js/catalog.js', 'js/search.js',
  'js/generated.js', 'js/content-en.js', 'scripts/sync-github.mjs', 'scripts/sync.test.mjs',
  'scripts/fetch-fonts.mjs', 'scripts/build-site.mjs', 'scripts/verify.mjs'
];
const DEAD_FILES = [
  'css/style.css', 'js/app.js', 'js/data.js', 'assets/fonts/fonts.css', 'scripts/extract-data.mjs'
];

let failed = false;

function report(label, ok, detail = '') {
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${label}${detail ? ` — ${detail}` : ''}`);
  if (!ok) failed = true;
}

function checkBalance(filePath, isCss = false) {
  const src = fs.readFileSync(path.join(ROOT, filePath), 'utf8');
  const stack = [];
  const pairs = { ')': '(', ']': '[', '}': '{' };
  let i = 0;
  let line = 1;
  while (i < src.length) {
    const ch = src[i];
    const next = src[i + 1];
    if (ch === '\n') { line++; i++; continue; }
    if (ch === '/' && next === '*') {
      i += 2;
      while (i < src.length && !(src[i] === '*' && src[i + 1] === '/')) {
        if (src[i] === '\n') line++;
        i++;
      }
      i += 2;
      continue;
    }
    if (!isCss && ch === '/' && next === '/') {
      while (i < src.length && src[i] !== '\n') i++;
      continue;
    }
    if (ch === '"' || ch === "'" || (!isCss && ch === '`')) {
      const quote = ch;
      i++;
      while (i < src.length && src[i] !== quote) {
        if (src[i] === '\\') { i += 2; continue; }
        if (src[i] === '\n') line++;
        i++;
      }
      i++;
      continue;
    }
    if (ch === '(' || ch === '[' || ch === '{') {
      stack.push({ ch, line });
    } else if (pairs[ch]) {
      const top = stack.pop();
      if (!top || top.ch !== pairs[ch]) {
        return { ok: false, msg: `Unmatched '${ch}' at line ${line}` };
      }
    }
    i++;
  }
  if (stack.length) {
    const top = stack[stack.length - 1];
    return { ok: false, msg: `Unclosed '${top.ch}' opened at line ${top.line}` };
  }
  return { ok: true };
}

console.log('\n--- 1. CSS Balance, RTL & Quality Rules ---');
for (const f of CSS_FILES) {
  const b = checkBalance(f, true);
  report(`Balance ${f}`, b.ok, b.msg || '');
  const text = fs.readFileSync(path.join(ROOT, f), 'utf8');
  const banned = [];
  if (/\bletter-spacing\s*:/.test(text)) banned.push('letter-spacing');
  if (/\btext-transform\s*:/.test(text)) banned.push('text-transform');
  if (/\b(margin|padding)-(left|right)\s*:/.test(text)) banned.push('physical margin/padding');
  if (/background-attachment\s*:\s*fixed/.test(text)) banned.push('background-attachment:fixed');
  if (/translate\(\s*50%\s*,\s*-50%\s*\)/.test(text)) banned.push('LTR-broken translate(50%,-50%)');
  report(`Quality & RTL ${f}`, banned.length === 0, banned.length ? banned.join(', ') : 'clean');
}

console.log('\n--- 2. JS Syntax (node --check) ---');
for (const f of JS_FILES) {
  try {
    execFileSync(process.execPath, ['--check', path.join(ROOT, f)], { stdio: 'pipe' });
    report(`node --check ${f}`, true);
  } catch (e) {
    report(`node --check ${f}`, false, e.stderr?.toString().trim() || e.message);
  }
}

console.log('\n--- 3. Dead Files & Broken Interactive Wiring ---');
const remainingDead = DEAD_FILES.filter((f) => fs.existsSync(path.join(ROOT, f)));
report('No dead legacy code files', remainingDead.length === 0, remainingDead.join(', ') || '0 found');

const allHtml = HTML_FILES.map((f) => fs.readFileSync(path.join(ROOT, f), 'utf8')).join('\n');
const allJs = ['js/villa.js', 'js/templates.js', 'js/main.js', 'js/i18n.js', 'js/catalog.js', 'js/search.js']
  .map((f) => fs.readFileSync(path.join(ROOT, f), 'utf8')).join('\n');

const brokenSearchPages = HTML_FILES.filter((f) => {
  const h = fs.readFileSync(path.join(ROOT, f), 'utf8');
  if (h.includes('id="update-filters"')) {
    return !h.includes('data-entry=') || !allJs.includes("getElementById('update-filters')");
  }
  return (h.includes('id="catalog-search"') || h.includes('class="filter-pill"')) && !h.includes('data-catalog=');
});
report('Every search/filter page has a matching controller', brokenSearchPages.length === 0, brokenSearchPages.join(', ') || 'all wired');

// i18n 100% wiring audit
const i18nSrc = fs.readFileSync(path.join(ROOT, 'js', 'i18n.js'), 'utf8');
const dictKeys = [...i18nSrc.matchAll(/'([a-z0-9._-]+)'\s*:/gi)].map((m) => m[1]).filter((k) => k.includes('.'));
const htmlKeys = new Set([...allHtml.matchAll(/data-i18n(?:-placeholder)?="([^"]+)"/g)].map((m) => m[1]));
const jsKeys = new Set([
  ...[...allJs.matchAll(/\bt\('([^']+)'/g)].map((m) => m[1]),
  ...[...allJs.matchAll(/EN_DICT\['([^']+)'\]/g)].map((m) => m[1])
]);
const dynamicCardKeys = ['card.joinYt', 'card.joinChannel', 'popover.forumBtn', 'popover.forumTitle'];
const usedKeys = new Set([...htmlKeys, ...jsKeys, ...dynamicCardKeys]);
const unusedKeys = dictKeys.filter((k) => !usedKeys.has(k));
const missingKeys = [...usedKeys].filter((k) => !dictKeys.includes(k));
report('i18n EN_DICT 0 unused keys', unusedKeys.length === 0, unusedKeys.length ? `${unusedKeys.length}: ${unusedKeys.slice(0, 8).join(', ')}` : `${dictKeys.length}/${dictKeys.length} used`);
report('i18n 0 missing keys', missingKeys.length === 0, missingKeys.join(', ') || 'clean');

// SVG sprite audit
const sprite = fs.readFileSync(path.join(ROOT, 'assets', 'icons.svg'), 'utf8');
const symbols = [...sprite.matchAll(/id="icon-([^"]+)"/g)].map((m) => m[1]);
const combinedRefs = allHtml + '\n' + allJs;
const unusedSymbols = symbols.filter((s) => !combinedRefs.includes(`#icon-${s}`) && !combinedRefs.includes(`'${s}'`));
report('SVG sprite 0 unused symbols', unusedSymbols.length === 0, unusedSymbols.length ? unusedSymbols.join(', ') : `${symbols.length}/${symbols.length} used`);

console.log('\n--- 4. JSON Validation ---');
const jsonFiles = fs.readdirSync(path.join(ROOT, 'data')).filter((f) => f.endsWith('.json'));
for (const f of jsonFiles) {
  try {
    JSON.parse(fs.readFileSync(path.join(ROOT, 'data', f), 'utf8'));
    report(`JSON ${f}`, true);
  } catch (e) {
    report(`JSON ${f}`, false, e.message);
  }
}

console.log('\n--- 5. Local Asset References & Leaks Check ---');
const missingAssets = new Set();
const leakHits = [];
const allNewUrls = new Set();

for (const file of HTML_FILES) {
  const html = fs.readFileSync(path.join(ROOT, file), 'utf8');
  if (/D:\\ذكاء|D:\\AMER/i.test(html)) leakHits.push(`${file}: local Windows path`);
  if (/amer\.pdf/i.test(html)) leakHits.push(`${file}: amer.pdf`);
  (html.match(/https?:\/\/[^\s"'<>\\)]+/g) || []).forEach((u) => allNewUrls.add(u));

  const attrRegex = /(?:href|src)="([^"]+)"/g;
  let m;
  while ((m = attrRegex.exec(html)) !== null) {
    let ref = m[1].split('#')[0].split('?')[0];
    if (!ref || ref.startsWith('http://') || ref.startsWith('https://') || ref.startsWith('mailto:') || ref.startsWith('tel:') || ref.startsWith('data:')) continue;
    try { ref = decodeURI(ref); } catch { /* ignore */ }
    if (!fs.existsSync(path.join(ROOT, ref))) {
      missingAssets.add(`${file} -> ${ref}`);
    }
  }
}

for (const f of jsonFiles) {
  const s = fs.readFileSync(path.join(ROOT, 'data', f), 'utf8');
  (s.match(/https?:\/\/[^\s"'<>\\)]+/g) || []).forEach((u) => allNewUrls.add(u));
}

report('Public leaks removed (D:\\ paths & amer.pdf)', leakHits.length === 0, leakHits.join('; ') || '0 leaks');
report('All local assets exist', missingAssets.size === 0, missingAssets.size ? [...missingAssets].slice(0, 10).join(', ') : 'all found');

console.log('\n--- 6. Baseline URL & Numbers Preservation ---');
const baseline = JSON.parse(fs.readFileSync(path.join(ROOT, 'scripts', 'public-links.json'), 'utf8'));
const norm = (u) => u.replace('https://absba.cc/', 'https://forum.absba.cc/').replace(/[,;.)]+$/, '');
const newUrlSet = new Set([...allNewUrls].map(norm));
const missingUrls = baseline.urls.map(norm).filter((u) => u !== 'https://t3mir.com/m/amer.jpeg' && !newUrlSet.has(u));
report('Baseline URLs preserved', missingUrls.length === 0, missingUrls.length ? `missing ${missingUrls.length}: ${missingUrls.slice(0, 5).join(', ')}` : `${baseline.urls.length} checked`);

const indexHtml = fs.readFileSync(path.join(ROOT, 'index.html'), 'utf8');
for (const token of ['422384', '966504667646', 'alhlhli@gmail.com', '@pro3mer', '@alhlhli', '@hlhli', 'github.com/alhlhli']) {
  report(`Key identity token "${token}" in index.html`, indexHtml.includes(token));
}

console.log('\n--- 7. W3C Nu HTML Validator (quick check, graceful on 503) ---');
let w3cUnavailable = false;
if (!process.argv.includes('--local'))
for (const file of HTML_FILES) {
  const body = fs.readFileSync(path.join(ROOT, file), 'utf8');
  try {
    const res = await fetch('https://validator.w3.org/nu/?out=json', {
      method: 'POST',
      headers: {
        'Content-Type': 'text/html; charset=utf-8',
        'User-Agent': 'alhlhli-site-validator/1.0'
      },
      body
    });
    if (res.status === 503) {
      console.log(`WARN  W3C Validator returned HTTP 503 (service busy) — skipping remaining W3C checks.`);
      w3cUnavailable = true;
      break;
    }
    if (!res.ok) {
      report(`W3C ${file}`, false, `HTTP ${res.status}`);
      continue;
    }
    const json = await res.json();
    const errors = (json.messages || []).filter((msg) => msg.type === 'error');
    const warnings = (json.messages || []).filter((msg) => msg.type === 'info' && msg.subType === 'warning');
    if (errors.length === 0) {
      report(`W3C ${file}`, true, `0 errors, ${warnings.length} warnings`);
    } else {
      report(`W3C ${file}`, false, `${errors.length} errors, ${warnings.length} warnings`);
      errors.slice(0, 5).forEach((e) => console.log(`   line ${e.lastLine}: ${e.message}`));
    }
  } catch (e) {
    console.log(`WARN  W3C ${file} unreachable (${e.message})`);
    w3cUnavailable = true;
    break;
  }
}

console.log(`\nOverall: ${failed ? 'SOME CHECKS FAILED' : (w3cUnavailable ? 'ALL LOCAL CHECKS PASSED (W3C API unavailable)' : 'ALL CHECKS PASSED')}`);
process.exit(failed ? 1 : 0);

