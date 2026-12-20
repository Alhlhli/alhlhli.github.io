/**
 * templates.js — Single Source of Truth for HTML card/popover/markdown rendering.
 * Pure ES module with zero DOM or Node dependencies; shared by:
 *   - scripts/build-site.mjs (static pre-rendering at build time)
 *   - js/catalog.js (live JSON hydration in the browser)
 *   - js/main.js (escapeHtml & iconSvg helpers)
 */

export function escapeHtml(value) {
  if (value === null || value === undefined) return '';
  return String(value)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

export function iconSvg(name, cls = 'icon') {
  return `<svg class="${cls}" aria-hidden="true"><use href="assets/icons.svg#icon-${escapeHtml(name)}"></use></svg>`;
}

export function renderMarkdown(md) {
  if (!md) return '';
  const blocks = String(md).trim().split(/\n\n+/);
  return blocks.map((block) => {
    const lines = block.trim().split('\n').map((line) => {
      const trimmed = line.trim();
      if (/^#{2,3}\s+/.test(trimmed)) {
        return `<h4>${escapeHtml(trimmed.replace(/^#{2,3}\s+/, ''))}</h4>`;
      }
      return escapeHtml(line)
        .replace(/\*\*([^*]+)\*\*/g, '<strong>$1</strong>')
        .replace(/`([^`]+)`/g, '<code>$1</code>');
    });
    if (lines.some((l) => l.startsWith('<h4>'))) {
      return lines.map((l) => (l.startsWith('<h4>') ? l : `<p>${l}</p>`)).join('');
    }
    return `<p>${lines.join('<br>')}</p>`;
  }).join('');
}

export function renderForumPopover(item, popId) {
  const forums = [];
  if (item.forums && typeof item.forums === 'object') {
    if (item.forums.sharjah) forums.push({ name: 'منتديات الشارقة سوفت', url: item.forums.sharjah });
    if (item.forums.absba) forums.push({ name: 'منتديات المشاغب', url: item.forums.absba });
    if (item.forums.zyzoom) forums.push({ name: 'منتدى زيزووم للأمن والحماية', url: item.forums.zyzoom });
  } else if (item.forumUrl) {
    const name = item.forumUrl.includes('absba.cc')
      ? 'منتديات المشاغب'
      : item.forumUrl.includes('zyzoom.net')
        ? 'منتدى زيزووم'
        : 'منتديات الشارقة سوفت';
    forums.push({ name, url: item.forumUrl });
  }
  if (!forums.length) return '';
  if (forums.length === 1) {
    return `<a href="${escapeHtml(forums[0].url)}" target="_blank" rel="noopener noreferrer" class="btn btn-sm">${iconSvg('external')}<span>${escapeHtml(forums[0].name)}</span></a>`;
  }
  return `
    <button type="button" class="btn btn-sm" popovertarget="${escapeHtml(popId)}">${iconSvg('message')}<span data-i18n="popover.forumBtn">قراءة في المنتدى (${forums.length})</span></button>
    <div id="${escapeHtml(popId)}" class="popover-panel inline-popover" popover>
      <div class="popover-title" data-i18n="popover.forumTitle">اختر المنتدى للمتابعة</div>
      <div class="popover-list">
        ${forums.map((f) => `<a href="${escapeHtml(f.url)}" target="_blank" rel="noopener noreferrer" class="popover-item"><span class="popover-item-main">${iconSvg('external')}<span>${escapeHtml(f.name)}</span></span></a>`).join('')}
      </div>
    </div>`;
}

export function renderCard(type, item, { imgDims = () => ({ w: 640, h: 360 }) } = {}) {
  const searchBlob = escapeHtml(
    [
      item.title, item.name, item.subtitle, item.summary, item.description,
      item.category, item.command, item.alias, item.client, item.role,
      item.location, item.year, item.tech, item.originalName, item.sourceName,
      ...(item.tags || [])
    ].filter(Boolean).join(' ').toLowerCase()
  );
  const tagsAttr = escapeHtml((item.tags || []).join('|').toLowerCase());

  if (type === 'lisps') {
    const popId = `pop-tg-${item.id}`;
    const phone = '966504667646';
    const urlExplain = `https://t.me/+${phone}?text=${encodeURIComponent(`السلام عليكم م. عامر، أود طلب شرح توضيحي لليسب: ${item.name} (أمر التشغيل: ${item.command})`)}`;
    const urlFeature = `https://t.me/+${phone}?text=${encodeURIComponent(`السلام عليكم م. عامر، أود اقتراح ميزة إضافية لليسب: ${item.name} (أمر التشغيل: ${item.command})`)}`;
    const urlBug = `https://t.me/+${phone}?text=${encodeURIComponent(`السلام عليكم م. عامر، أود الإبلاغ عن مشكلة في ليسب: ${item.name} (أمر التشغيل: ${item.command})`)}`;
    return `
      <div class="card-slot" data-item data-tags="${tagsAttr}" data-search="${searchBlob}" id="${escapeHtml(item.id)}">
        <article class="card interactive-card">
          <a href="${escapeHtml(item.downloadUrl)}" class="card-media" data-open-lisp="${escapeHtml(item.id)}" aria-label="تفاصيل ليسب ${escapeHtml(item.name)}">
            <img src="${escapeHtml(item.image)}" alt="${escapeHtml(item.name)}" width="480" height="300" loading="lazy">
          </a>
          <div class="card-body">
            <div class="card-top">
              <span class="badge">${escapeHtml(item.category)}</span>
              <span class="badge badge-neutral">${escapeHtml(item.version || 'متاح')}</span>
            </div>
            <h3 class="card-title">${escapeHtml(item.name)}</h3>
            <div class="card-cmd-row">
              <button type="button" class="cmd-btn" data-copy="${escapeHtml(item.command)}" title="نسخ أمر التشغيل">${iconSvg('copy')}<span>${escapeHtml(item.command)}</span></button>
              ${item.alias ? `<button type="button" class="cmd-btn cmd-btn-alias" data-copy="${escapeHtml(item.alias)}" title="نسخ الاختصار السريع">${iconSvg('copy')}<span>${escapeHtml(item.alias)}</span></button>` : ''}
            </div>
            <p class="card-desc">${escapeHtml(item.summary || item.description)}</p>
            <div class="card-tags">${(item.tags || []).map((t) => `<span class="badge badge-neutral">${escapeHtml(t)}</span>`).join('')}</div>
            <div class="card-actions">
              <a href="${escapeHtml(item.downloadUrl)}" download="${escapeHtml(item.file || 'lisp.lsp')}" class="btn btn-primary btn-sm">${iconSvg('download')}<span data-i18n="card.download">تحميل مباشر</span></a>
              <button type="button" class="btn btn-sm" data-open-lisp="${escapeHtml(item.id)}">${iconSvg('info')}<span data-i18n="card.guide">الشرح</span></button>
              <button type="button" class="btn btn-telegram btn-sm" popovertarget="${escapeHtml(popId)}">${iconSvg('telegram')}<span data-i18n="card.support">الدعم</span></button>
              <div id="${escapeHtml(popId)}" class="popover-panel inline-popover" popover>
                <div class="popover-title"><span data-i18n="popover.lispSupport">دعم عبر تليجرام</span> — ${escapeHtml(item.command)}</div>
                <div class="popover-list">
                  <a href="${urlExplain}" target="_blank" rel="noopener noreferrer" class="popover-item"><span class="popover-item-main">${iconSvg('play')}<span data-i18n="popover.reqExplain">طلب شرح الليسب</span></span></a>
                  <a href="${urlFeature}" target="_blank" rel="noopener noreferrer" class="popover-item"><span class="popover-item-main">${iconSvg('check')}<span data-i18n="popover.reqFeature">طلب ميزة إضافية</span></span></a>
                  <a href="${urlBug}" target="_blank" rel="noopener noreferrer" class="popover-item"><span class="popover-item-main">${iconSvg('info')}<span data-i18n="popover.reportBug">إبلاغ عن مشكلة</span></span></a>
                </div>
              </div>
            </div>
          </div>
        </article>
      </div>`;
  }

  if (type === 'engineering') {
    return `
      <div class="card-slot" data-item data-tags="${tagsAttr}" data-search="${searchBlob}" id="${escapeHtml(item.id)}">
        <article class="card interactive-card">
          ${item.image ? `<a class="card-media project-photo" href="${escapeHtml(item.image)}" data-open-image="${escapeHtml(item.image)}" data-image-title="${escapeHtml(item.imageNote)}" data-image-proof="${escapeHtml(item.imageSource)}">
            <img src="${escapeHtml(item.thumbnail || item.image)}" alt="${escapeHtml(item.imageNote)}" width="640" height="400" loading="lazy" decoding="async">
            <span>${iconSvg('image')} مساكن الجزيرة</span>
          </a>` : ''}
          <div class="card-body">
            <div class="card-top">
              <span class="badge">${escapeHtml(item.role)}</span>
              <span class="badge badge-brass">${escapeHtml(item.year)}</span>
            </div>
            <h3 class="card-title">${escapeHtml(item.title)}</h3>
            <div class="card-specs">
              <div class="spec-item"><span class="spec-label" data-i18n="card.client">الجهة</span><span class="spec-value">${escapeHtml(item.client)}</span></div>
              <div class="spec-item"><span class="spec-label" data-i18n="card.location">الموقع</span><span class="spec-value">${escapeHtml(item.location)}</span></div>
            </div>
            <p class="card-desc"><strong data-i18n="card.scope">نطاق العمل:</strong> ${escapeHtml(item.scope || item.description)}</p>
            <div class="card-actions">
              <a href="${escapeHtml(item.whatsappUrl)}" target="_blank" rel="noopener noreferrer" class="btn btn-whatsapp btn-sm">${iconSvg('whatsapp')}<span data-i18n="card.inquire">استفسار عن المشروع</span></a>
            </div>
          </div>
        </article>
      </div>`;
  }

  if (type === 'islamic') {
    const isTelegram = item.id === 'quran-telegram';
    return `
      <div class="card-slot" data-item data-tags="${tagsAttr}" data-search="${searchBlob}" id="${escapeHtml(item.id)}">
        <article class="card interactive-card">
          <div class="card-body">
            <div class="card-top">
              <span class="badge badge-success card-featured">${escapeHtml(item.badge)}</span>
              <span class="badge badge-neutral">${escapeHtml(item.category)}</span>
            </div>
            <h3 class="card-title">${escapeHtml(item.title)}</h3>
            <p class="card-subtitle">${escapeHtml(item.subtitle)}</p>
            <p class="card-desc">${escapeHtml(item.description)}</p>
            ${item.features?.length ? `<ul class="card-features">${item.features.map((f) => `<li>${iconSvg('check')}<span>${escapeHtml(f)}</span></li>`).join('')}</ul>` : ''}
            <div class="card-actions">
              ${item.liveUrl && !isTelegram ? `<a href="${escapeHtml(item.liveUrl)}" target="_blank" rel="noopener noreferrer" class="btn btn-primary btn-sm">${iconSvg('external')}<span data-i18n="card.openLive">فتح المنصة المباشرة</span></a>` : ''}
              ${item.githubUrl ? `<a href="${escapeHtml(item.githubUrl)}" target="_blank" rel="noopener noreferrer" class="btn btn-sm">${iconSvg('github')}<span>GitHub</span></a>` : ''}
              ${isTelegram && item.liveUrl ? `<a href="${escapeHtml(item.liveUrl)}" target="_blank" rel="noopener noreferrer" class="btn btn-telegram btn-sm">${iconSvg('telegram')}<span data-i18n="card.joinQuran">الاشتراك بقناة القرآن</span></a>` : ''}
              ${renderForumPopover(item, `pop-isl-${item.id}`)}
            </div>
          </div>
        </article>
      </div>`;
  }

  if (type === 'windows') {
    const d = imgDims(item.image, 640, 360);
    return `
      <div class="card-slot" data-item data-tags="${tagsAttr}" data-search="${searchBlob}" id="${escapeHtml(item.id)}">
        <article class="card interactive-card">
          ${item.image ? `<div class="card-media"><img src="${escapeHtml(item.image)}" alt="${escapeHtml(item.title)}" width="${d.w}" height="${d.h}" loading="lazy"></div>` : ''}
          <div class="card-body">
            <div class="card-top">
              <span class="badge ${item.badgeType === 'hot' ? 'badge-brass card-featured' : 'badge-success'}">${escapeHtml(item.badge)}</span>
              <span class="badge badge-neutral mono">${escapeHtml(item.version)}</span>
            </div>
            <h3 class="card-title">${escapeHtml(item.title)}</h3>
            <div class="card-specs">
              <div class="spec-item"><span class="spec-label" data-i18n="card.arch">المعمارية</span><span class="spec-value mono">${escapeHtml(item.architecture || 'x64')}</span></div>
              <div class="spec-item"><span class="spec-label" data-i18n="card.size">الحجم</span><span class="spec-value">${escapeHtml(item.isoSize || 'متغير')}</span></div>
              <div class="spec-item"><span class="spec-label" data-i18n="card.ram">الأداء</span><span class="spec-value">${escapeHtml(item.ramUsage || 'مستقر')}</span></div>
            </div>
            <p class="card-desc">${escapeHtml(item.description)}</p>
            ${item.features?.length ? `<ul class="card-features">${item.features.slice(0, 4).map((f) => `<li>${iconSvg('check')}<span>${escapeHtml(f)}</span></li>`).join('')}</ul>` : ''}
            <div class="card-actions">
              ${renderForumPopover(item, `pop-win-${item.id}`)}
              <a href="${escapeHtml(item.telegramUrl || 'https://t.me/pro3mer')}" target="_blank" rel="noopener noreferrer" class="btn btn-telegram btn-sm">${iconSvg('telegram')}<span>@pro3mer</span></a>
            </div>
          </div>
        </article>
      </div>`;
  }

  if (type === 'programs') {
    const isCreated = item.programType === 'created';
    const d = imgDims(item.image, 640, 360);
    return `
      <div class="card-slot" data-item data-github="${Boolean(item.githubUrl || item.contributionUrl)}" data-type="${escapeHtml(item.programType || '')}" data-tags="${tagsAttr}" data-search="${searchBlob}" id="${escapeHtml(item.id)}">
        <article class="card interactive-card">
          ${item.image ? `<a href="${escapeHtml(item.image)}" class="card-media" data-open-image="${escapeHtml(item.image)}" data-image-title="${escapeHtml(item.title)}" data-image-proof="${escapeHtml(item.githubUrl || item.forumUrl || '')}"><img src="${escapeHtml(item.image)}" alt="${escapeHtml(item.title)}" width="${d.w}" height="${d.h}" loading="lazy"></a>` : ''}
          <div class="card-body">
            <div class="card-top">
              <span class="badge ${isCreated ? 'badge-brass card-featured' : 'badge-neutral'}">${escapeHtml(item.typeLabel || item.category)}</span>
              <span class="badge">${escapeHtml(item.badge || 'برنامج')}</span>
            </div>
            <h3 class="card-title">${escapeHtml(item.title)}</h3>
            ${item.tech ? `<p class="card-subtitle mono">${escapeHtml(item.tech)}</p>` : ''}
            <p class="card-desc">${escapeHtml(item.description)}</p>
            <div class="card-tags">${(item.tags || []).slice(0, 4).map((t) => `<span class="badge badge-neutral">${escapeHtml(t)}</span>`).join('')}</div>
            <div class="card-actions">
              ${item.githubUrl ? `<a href="${escapeHtml(item.githubUrl)}" target="_blank" rel="noopener noreferrer" class="btn btn-sm">${iconSvg('github')}<span>GitHub</span></a>` : ''}
              ${renderForumPopover(item, `pop-prog-${item.id}`)}
              ${item.telegramUrl ? `<a href="${escapeHtml(item.telegramUrl || 'https://t.me/pro3mer')}" target="_blank" rel="noopener noreferrer" class="btn btn-telegram btn-sm">${iconSvg('telegram')}<span data-i18n="card.dlTg">التحميل عبر تليجرام</span></a>` : ''}
            </div>
          </div>
        </article>
      </div>`;
  }

  if (type === 'localization') {
    const d = imgDims(item.image, 640, 360);
    return `
      <div class="card-slot" data-item data-github="${Boolean(item.contributionUrl)}" data-tags="${tagsAttr}" data-search="${searchBlob}" id="${escapeHtml(item.id)}">
        <article class="card interactive-card">
          ${item.image ? `<a href="${escapeHtml(item.image)}" class="card-media" data-open-image="${escapeHtml(item.image)}" data-image-title="${escapeHtml(item.title)}" data-image-proof="${escapeHtml(item.officialProofUrl || '')}"><img src="${escapeHtml(item.image)}" alt="${escapeHtml(item.title)}" width="${d.w}" height="${d.h}" loading="lazy"></a>` : ''}
          <div class="card-body">
            <div class="card-top">
              <span class="badge badge-success ${item.officialProofUrl ? 'card-featured' : ''}">${escapeHtml(item.badge)}</span>
              <span class="badge badge-neutral">${escapeHtml(item.category)}</span>
            </div>
            <h3 class="card-title">${escapeHtml(item.title)}</h3>
            <p class="card-subtitle mono">${escapeHtml(item.originalName)} • ${escapeHtml(item.version)}</p>
            ${item.officialCredit ? `<div class="callout callout-success small">${escapeHtml(item.officialCredit)}</div>` : ''}
            <p class="card-desc">${escapeHtml(item.description)}</p>
            ${item.features?.length ? `<ul class="card-features">${item.features.slice(0, 3).map((f) => `<li>${iconSvg('check')}<span>${escapeHtml(f)}</span></li>`).join('')}</ul>` : ''}
            <div class="card-actions">
              ${item.githubUrl ? `<a href="${escapeHtml(item.githubUrl)}" class="btn btn-sm" target="_blank" rel="noopener noreferrer">GitHub</a>` : ''}
              ${item.contributionUrl ? `<a href="${escapeHtml(item.contributionUrl)}" target="_blank" rel="noopener noreferrer" class="btn btn-primary btn-sm">${iconSvg('github')}<span data-i18n="loc.change">مساهمة التعريب</span></a>` : ''}
              ${item.officialProofUrl ? `<a href="${escapeHtml(item.officialProofUrl)}" target="_blank" rel="noopener noreferrer" class="btn btn-primary btn-sm">${iconSvg('award')}<span data-i18n="card.proof">إثبات رسمي</span></a>` : ''}
              ${renderForumPopover(item, `pop-loc-${item.id}`)}
              ${item.telegramUrl ? `<a href="${escapeHtml(item.telegramUrl || 'https://t.me/pro3mer')}" target="_blank" rel="noopener noreferrer" class="btn btn-telegram btn-sm">${iconSvg('telegram')}<span data-i18n="card.dlLoc">تحميل التعريب</span></a>` : ''}
            </div>
          </div>
        </article>
      </div>`;
  }

  if (type === 'telegram') {
    const isYt = item.id === 'tg-youtube-channel';
    return `
      <div class="card-slot" data-item id="${escapeHtml(item.id)}">
        <article class="card interactive-card">
          <div class="card-body">
            <div class="card-top">
              <span class="badge ${isYt ? 'badge-youtube' : 'badge-telegram'}">${escapeHtml(item.badge)}</span>
              <span class="badge badge-neutral mono" style="direction:ltr;unicode-bidi:isolate;">${escapeHtml(item.username)}</span>
            </div>
            <h3 class="card-title">${escapeHtml(item.name)}</h3>
            <p class="card-desc">${escapeHtml(item.description)}</p>
            <div class="card-actions">
              <a href="${escapeHtml(item.link)}" target="_blank" rel="noopener noreferrer" class="btn ${isYt ? 'btn-youtube' : 'btn-telegram'} btn-sm">${iconSvg(isYt ? 'youtube' : 'telegram')}<span data-i18n="${isYt ? 'card.joinYt' : 'card.joinChannel'}">${isYt ? 'الاشتراك في قناة اليوتيوب' : 'الدخول إلى القناة'}</span></a>
            </div>
          </div>
        </article>
      </div>`;
  }

  if (type === 'articles') {
    return `
      <div class="card-slot" data-item data-tags="${tagsAttr}" data-search="${searchBlob}" id="${escapeHtml(item.id)}">
        <article class="card interactive-card">
          <div class="card-body">
            <div class="card-top">
              <span class="badge">${escapeHtml(item.category)}</span>
              <span class="badge badge-neutral">${escapeHtml(item.date)} • ${escapeHtml(item.readTime)}</span>
            </div>
            <h3 class="card-title">${escapeHtml(item.title)}</h3>
            <p class="card-desc">${escapeHtml(item.summary)}</p>
            <p class="card-subtitle">${escapeHtml(item.sourceName || 'أرشيف م. عامر الحلحلي')}</p>
            <details class="article-inline-reader">
              <summary>${iconSvg('file-text')}<span data-i18n="card.quickRead">قراءة سريعة داخل الصفحة</span></summary>
              <div class="article-content">${renderMarkdown(item.content)}</div>
            </details>
            <div class="card-actions">
              <button type="button" class="btn btn-primary btn-sm" data-open-article="${escapeHtml(item.id)}">${iconSvg('book')}<span data-i18n="card.fullRead">عرض القراءة الكاملة</span></button>
              ${renderForumPopover(item, `pop-art-${item.id}`)}
            </div>
          </div>
        </article>
      </div>`;
  }

  if (type === 'youtube-playlists') {
    return `
      <div class="card-slot" id="${escapeHtml(item.id)}">
        <article class="card interactive-card">
          <a href="${escapeHtml(item.url)}" target="_blank" rel="noopener noreferrer" class="card-media">
            <img src="${escapeHtml(item.thumbnail)}" alt="${escapeHtml(item.title)}" width="480" height="360" loading="lazy">
            <span class="yt-duration">${escapeHtml(item.videoCount)}</span>
          </a>
          <div class="card-body">
            <div class="card-top">
              <span class="badge badge-youtube">${escapeHtml(item.badge)}</span>
              <span class="badge badge-neutral">${escapeHtml(item.videoCount)}</span>
            </div>
            <h3 class="card-title">${escapeHtml(item.title)}</h3>
            <p class="card-desc">${escapeHtml(item.description)}</p>
            <div class="card-actions">
              <a href="${escapeHtml(item.url)}" target="_blank" rel="noopener noreferrer" class="btn btn-youtube btn-sm">${iconSvg('youtube')}<span data-i18n="card.openPlaylist">فتح القائمة في YouTube</span></a>
            </div>
          </div>
        </article>
      </div>`;
  }

  if (type === 'youtube-videos') {
    return `
      <div class="card-slot" data-item data-tags="${tagsAttr}" data-search="${searchBlob}" id="${escapeHtml(item.id)}">
        <article class="card interactive-card">
          <a href="${escapeHtml(item.url)}" class="card-media" data-open-youtube="${escapeHtml(item.id)}" aria-label="تشغيل ${escapeHtml(item.title)}">
            <img src="${escapeHtml(item.thumbnail)}" alt="${escapeHtml(item.title)}" width="480" height="360" loading="lazy">
            ${item.duration ? `<span class="yt-duration">${escapeHtml(item.duration)}</span>` : ''}
          </a>
          <div class="card-body">
            <div class="card-top">
              <span class="badge badge-youtube">${escapeHtml(item.category)}</span>
              <span class="badge badge-neutral">${escapeHtml(item.views || '')}${item.date ? ` • ${escapeHtml(item.date)}` : ''}</span>
            </div>
            <h3 class="card-title">${escapeHtml(item.title)}</h3>
            <p class="card-desc">${escapeHtml(item.description)}</p>
            <div class="card-actions">
              <button type="button" class="btn btn-primary btn-sm" data-open-youtube="${escapeHtml(item.id)}">${iconSvg('play')}<span data-i18n="card.watchHere">مشاهدة هنا</span></button>
              <a href="${escapeHtml(item.url)}" target="_blank" rel="noopener noreferrer" class="btn btn-youtube btn-sm">${iconSvg('youtube')}<span data-i18n="card.onYt">على يوتيوب</span></a>
            </div>
          </div>
        </article>
      </div>`;
  }

  return '';
}
