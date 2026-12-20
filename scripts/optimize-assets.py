import os
import json
from PIL import Image, ImageDraw, ImageFont, features

ROOT = os.getcwd()
IMAGE_DIR = os.path.join(ROOT, 'image')
WEBP_DIR = os.path.join(IMAGE_DIR, 'webp')
ASSETS_DIR = os.path.join(ROOT, 'assets')
OG_DIR = os.path.join(ASSETS_DIR, 'og')
DATA_DIR = os.path.join(ROOT, 'data')

os.makedirs(WEBP_DIR, exist_ok=True)
os.makedirs(OG_DIR, exist_ok=True)
os.makedirs(DATA_DIR, exist_ok=True)

print('PIL raqm (Arabic shaping) available:', features.check('raqm'))

image_meta = {}

# 1. Optimize profile avatar -> 320w and 640w WebP
avatar_src = os.path.join(ASSETS_DIR, 'amer_profile.jpg')
if os.path.exists(avatar_src):
    with Image.open(avatar_src) as im:
        im = im.convert('RGB')
        for size in (320, 640):
            resized = im.resize((size, size), Image.Resampling.LANCZOS)
            out_path = os.path.join(ASSETS_DIR, f'amer_profile-{size}.webp')
            resized.save(out_path, 'WEBP', quality=84, method=6)
            print(f'Saved {out_path} ({os.path.getsize(out_path)//1024} KB)')
        image_meta['assets/amer_profile.jpg'] = {'width': im.width, 'height': im.height}
        image_meta['assets/amer_profile-320.webp'] = {'width': 320, 'height': 320}
        image_meta['assets/amer_profile-640.webp'] = {'width': 640, 'height': 640}

# 2. Convert all raster images in image/ to image/webp/*.webp
total_before = 0
total_after = 0
count = 0

for fname in sorted(os.listdir(IMAGE_DIR)):
    src = os.path.join(IMAGE_DIR, fname)
    if not os.path.isfile(src):
        continue
    stem, ext = os.path.splitext(fname)
    if ext.lower() not in ('.png', '.jpg', '.jpeg'):
        continue
    out = os.path.join(WEBP_DIR, f'{stem}.webp')
    orig_size = os.path.getsize(src)
    total_before += orig_size
    with Image.open(src) as im:
        w, h = im.size
        if im.mode in ('RGBA', 'LA') or (im.mode == 'P' and 'transparency' in im.info):
            im = im.convert('RGBA')
        else:
            im = im.convert('RGB')
        im.save(out, 'WEBP', quality=82, method=6)
    new_size = os.path.getsize(out)
    total_after += new_size
    image_meta[f'image/webp/{stem}.webp'] = {'width': w, 'height': h}
    image_meta[f'image/{fname}'] = {'width': w, 'height': h}
    count += 1

print(f'Converted {count} images to WebP: {total_before//1024} KB -> {total_after//1024} KB ({(1 - total_after/max(1,total_before))*100:.1f}% smaller)')

with open(os.path.join(DATA_DIR, 'image-meta.json'), 'w', encoding='utf-8') as f:
    json.dump(image_meta, f, indent=2, ensure_ascii=False)

# 3. Generate 10 clean architectural Open Graph images (1200x630 PNG)
def load_font(size, bold=False):
    candidates = [
        r'C:\Windows\Fonts\segoeuib.ttf' if bold else r'C:\Windows\Fonts\segoeui.ttf',
        r'C:\Windows\Fonts\arialbd.ttf' if bold else r'C:\Windows\Fonts\arial.ttf',
        r'C:\Windows\Fonts\consolab.ttf' if bold else r'C:\Windows\Fonts\consola.ttf',
    ]
    for path in candidates:
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()

font_brand = load_font(28, bold=True)
font_title = load_font(64, bold=True)
font_sub = load_font(30, bold=False)
font_tag = load_font(22, bold=True)
font_url = load_font(24, bold=False)

OG_PAGES = [
    ('index', 'AL3MER / PRO3MER', 'Eng. Amer Al-Hlhli', 'Architecture  •  AutoLISP  •  Windows  •  Quran Apps', (12, 17, 24), (96, 165, 250), (234, 179, 84), True),
    ('engineering', 'ENGINEERING PORTFOLIO', '21 Architectural Projects', 'Technical Office Management  •  Qassim & Yemen', (12, 18, 28), (96, 165, 250), (234, 179, 84), False),
    ('islamic', 'ISLAMIC PLATFORMS', 'Quran & Ramadan Web Apps', 'Open-Source  •  Ad-Free  •  Live 24/7 Radio', (10, 22, 18), (82, 207, 163), (223, 192, 106), False),
    ('lisps', 'AUTOLISP SUITE', '39 Smart AutoCAD LISPs', 'AL3MERLG  •  DimTable  •  CAD2MAP  •  BlockManager', (12, 17, 24), (56, 189, 248), (234, 179, 84), False),
    ('windows', 'CUSTOM WINDOWS', 'Windows 11 & 10 Editions', 'Engineers Edition  •  Lite Builds  •  Upgrade Tools', (11, 18, 30), (96, 165, 250), (148, 163, 184), False),
    ('programs', 'SOFTWARE & GITHUB', '37 Tools & Silent Installers', 'ADDON-AUTOCAD  •  pro3mer  •  AOM  •  TempCleaner', (13, 17, 26), (96, 165, 250), (234, 179, 84), False),
    ('localization', 'ARABIC LOCALIZATION', '9 Localized Global Tools', 'PDF-XChange  •  Foxit  •  Lumion  •  D5  •  7-Zip', (13, 18, 24), (82, 207, 163), (234, 179, 84), False),
    ('telegram', 'TELEGRAM & COMMUNITY', 'Official Channels Network', '@pro3mer  •  @eng3mer  •  @quran3mer  •  @cod3mer', (10, 18, 28), (56, 189, 248), (234, 179, 84), False),
    ('articles', 'TECHNICAL ARCHIVE', '22 Guides & Forum Articles', 'Windows  •  CMD  •  AutoCAD  •  SketchUp  •  PDF', (15, 17, 24), (167, 139, 250), (234, 179, 84), False),
    ('youtube', 'YOUTUBE @HLHLI', '30+ Tutorials & 4 Playlists', 'AutoCAD  •  1001bit Pro  •  Lumion  •  System Fixes', (22, 13, 15), (248, 113, 113), (234, 179, 84), False),
]

for slug, tag, title, sub, bg, accent, brass, show_avatar in OG_PAGES:
    W, H = 1200, 630
    img = Image.new('RGB', (W, H), bg)
    draw = ImageDraw.Draw(img)

    # Architectural blueprint grid
    grid_color = (bg[0] + 14, bg[1] + 16, bg[2] + 22)
    for x in range(0, W, 60):
        draw.line([(x, 0), (x, H)], fill=grid_color, width=1)
    for y in range(0, H, 60):
        draw.line([(0, y), (W, y)], fill=grid_color, width=1)

    # Outer architectural frame & corner ticks
    draw.rectangle([36, 36, W - 36, H - 36], outline=(accent[0]//3, accent[1]//3, accent[2]//3), width=2)
    # Corner brass brackets
    c_len = 28
    for (cx, cy, dx, dy) in [(36, 36, 1, 1), (W - 36, 36, -1, 1), (36, H - 36, 1, -1), (W - 36, H - 36, -1, -1)]:
        draw.line([(cx, cy), (cx + dx * c_len, cy)], fill=brass, width=4)
        draw.line([(cx, cy), (cx, cy + dy * c_len)], fill=brass, width=4)

    # Top accent bar
    draw.rectangle([36, 36, 260, 42], fill=accent)

    # Badge
    draw.rounded_rectangle([80, 96, 80 + len(tag) * 14 + 44, 142], radius=8, outline=accent, width=2, fill=(bg[0]+8, bg[1]+10, bg[2]+14))
    draw.text((102, 106), tag, font=font_tag, fill=accent)

    # Main title & subtitle
    max_text_x = 80
    draw.text((max_text_x, 210), title, font=font_title, fill=(241, 245, 249))
    draw.text((max_text_x, 305), sub, font=font_sub, fill=(168, 183, 204))

    # Divider line
    draw.line([(80, 395), (780 if show_avatar else 1120, 395)], fill=brass, width=3)

    # Brand mark & URL
    draw.rounded_rectangle([80, 440, 148, 508], radius=12, fill=accent)
    draw.text((92, 456), 'AH', font=font_brand, fill=(12, 17, 24))
    draw.text((168, 444), 'Eng. Amer Al-Hlhli  |  SCE #422384', font=font_brand, fill=(241, 245, 249))
    draw.text((168, 482), 'https://alhlhli.github.io/', font=font_url, fill=accent)

    # Optional circular avatar on index OG
    if show_avatar and os.path.exists(avatar_src):
        with Image.open(avatar_src) as av:
            av = av.convert('RGB').resize((260, 260), Image.Resampling.LANCZOS)
            mask = Image.new('L', (260, 260), 0)
            md = ImageDraw.Draw(mask)
            md.ellipse([0, 0, 260, 260], fill=255)
            draw.ellipse([852, 172, 1128, 448], outline=brass, width=5)
            img.paste(av, (860, 180), mask)

    # Small technical corner mark
    draw.text((W - 230, H - 78), 'alhlhli.github.io', font=font_tag, fill=(120, 136, 160))

    out_og = os.path.join(OG_DIR, f'og-{slug}.png')
    img.save(out_og, 'PNG', optimize=True)

print(f'Generated {len(OG_PAGES)} Open Graph images in assets/og/')
