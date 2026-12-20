# الموقع الشخصي والمستودع الرقمي الرسمي
### م. عامر الحلحلي | Eng. Amer Al-Hlhli (`AL3MER` / `pro3mer`)
**الرابط المباشر:** [https://alhlhli.github.io/](https://alhlhli.github.io/)

---

## نظرة عامة
موقع شخصي ثابت (Static) باللغة العربية واتجاه `RTL`، مبني بـ HTML حديث + CSS معماري (`tokens.css` / `base.css` / `components.css`) + JavaScript خفيف (ES modules)، بدون خادم وبدون أطر ثقيلة، ويعمل بالكامل للقراءة والتنقل حتى بدون JavaScript.

### أبرز المزايا التقنية
- **نظام تصميم موحد (`css/tokens.css`):** `color-scheme: light dark` ودالة `light-dark()` مع نبرة هادئة خاصة بالصفحات الإسلامية عبر تبديل الـ tokens فقط (`body.theme-islamic`).
- **خطوط عربية محلية (Self-hosted WOFF2 Variable):** `Readex Pro` للعناوين و`Cairo` للمتن و`JetBrains Mono` للأوامر، مع `font-display: swap` وبدون أي `letter-spacing` أو `text-transform` على النص العربي.
- **شبكة Bento Grid متكيفة:** قائمة على Container Queries و`:has()` وCSS Nesting و`@scope`.
- **تحسينات متصفحات 2027 (كتحسين تدريجي):** `@view-transition { navigation: auto }`، حركة تمرير بـ `animation-timeline: scroll()/view()`، قوائم `popover` الأصلية، ونوافذ `<dialog>`.
- **بيانات مفصولة في JSON (`data/*.json`):** يمكنك إضافة ليسب أو برنامج أو نسخة ويندوز أو مشروع جديد مباشرة بتعديل ملف JSON المقابل وإعادة تشغيل `node scripts/build-site.mjs` (للحصول على HTML ثابت أيضًا للزوار بدون JS).
- **SEO & GEO:** `sitemap.xml` و`robots.txt` و`llms.txt` وبيانات JSON-LD (`Person`, `WebSite`, `ProfilePage`, `FAQPage`) وصورة Open Graph فريدة لكل قسم في `assets/og/`.

---

## هيكلية الصفحات والملفات
- `index.html` — الرئيسية (Hero، إحصائيات حقيقية، 4 مسارات «ماذا تبحث عن؟»، Bento Grid، أسئلة شائعة، وتواصل مباشر).
- `engineering.html` — 21 دراسة حالة للمشاريع الهندسية وإدارة المكتب الفني.
- `islamic.html` — 6 منصات وتطبيقات إسلامية وقرآنية مفتوحة المصدر بنبرة لونية هادئة.
- `lisps.html` — 39 ليسب أوتوكاد للتحميل المباشر مع أوامر التشغيل السريعة وحزمة `ADDON-AUTOCAD`.
- `windows.html` — 13 نسخة ويندوز معدلة وأدوات ترقية وطوارئ.
- `custom.html` — البرامج المخصصة من سجلات created.
- `updates.html` — المشاريع ومساهمات التعريب وتحديثات الموقع.
- `programs.html` — 42 برنامجًا وأداة صامتة ومستودعات GitHub.
- `localization.html` — 17 تعريبًا مع روابط المساهمات.
- `telegram.html` — 8 قنوات ومجتمعات رسمية وطلب الملفات المباشر.
- `articles.html` — 22 مقالًا وشرحًا تقنيًا مع قارئ مدمج وشريط تقدم القراءة بـ CSS.
- `youtube.html` — 30 فيديو و4 قوائم تشغيل من قناة `@hlhli`.

---

## كيف تضيف عنصرًا جديدًا بدون تعديل HTML؟
1. افتح الملف المناسب داخل `data/` (مثل `data/lisps.json` أو `data/programs.json` أو `data/windows.json` أو `data/localization.json`).
2. أضف كائنًا جديدًا بنفس الحقول:
   - `name` / `title`، `summary` / `description`، `version`، `tags` (مصفوفة)، `downloadUrl` أو `telegramUrl`، `updatedAt`.
3. شغّل أمر التحديث لتوليد النسخة الثابتة (لتحقيق أفضل SEO وعمل الموقع بدون JS):
   ```bash
   node scripts/build-site.mjs
   ```

---

## خطوات النشر على GitHub Pages
```bash
git init
git add .
git commit -m "Redesign alhlhli.github.io (RTL 2027 design system + JSON data)"
git branch -M main
git remote add origin https://github.com/alhlhli/alhlhli.github.io.git
git push -u origin main
```
من إعدادات المستودع على GitHub: **Settings ← Pages ← Source: Deploy from a branch ← `main` / `/ (root)`**.

---

## بيانات التواصل الرسمية
- **الاسم:** م. عامر عبده محمد عامر الحلحلي
- **الهيئة السعودية للمهندسين:** `422384`
- **الهاتف / واتساب:** `+966 504667646` (`@alhlhli`)
- **البريد الإلكتروني:** `alhlhli@gmail.com`
- **قناة البرامج (تليجرام):** [https://t.me/pro3mer](https://t.me/pro3mer)
- **يوتيوب:** [https://www.youtube.com/@hlhli](https://www.youtube.com/@hlhli)
- **GitHub:** [https://github.com/alhlhli](https://github.com/alhlhli)


## المزامنة والنشر

يعمل المسار `.github/workflows/site.yml` عند تحديث main وكل ست ساعات، ويمكن تشغيله يدويًا من Actions. يفحص المستودعات العامة للحساب Alhlhli ويستثني المستودعات الفارغة وصفحة الحساب والموقع. يحتفظ بالبطاقات اليدوية، ويحدّث السجلات الآلية بحسب رقم المستودع. يتحقق من مساهمات الحساب في ملفات اللغة العربية على الفرع الافتراضي للمشاريع المتفرعة ويربط البطاقة بالتعديل.

للاختبار محليًا استخدم Node.js 22 أو أحدث وشغّل الأوامر التالية من جذر المستودع.

```sh
node --test scripts/sync.test.mjs
node scripts/sync-github.mjs
node scripts/build-site.mjs
node scripts/verify.mjs --local
```

يتولى GitHub Pages نشر المجلد الناتج من Actions. تُحفظ ترجمات الواجهة في js/i18n.js والمحتوى في js/content-en.js. يولّد البناء js/generated.js للأعداد والبطاقات الآلية، ويستخدم وصفًا بديلًا بلغة الواجهة عند غياب وصف المستودع بتلك اللغة.

لإظهار وصف مخصص باللغتين، يمكن كتابة وصف المستودع على GitHub بصيغة `وصف عربي | English description`.
