# Kartoniya image assets

All images in this folder are original AI-generated illustrations created for
this repository on 2026-10-18. No external image, stock pack, character, or
third-party model is included. Every file is committed with the app and loaded
as a local Flutter asset; nothing is fetched at runtime.

## Phase 5 — brand scenes and mascot

| Asset | Content | Pipeline | Runtime classification |
| --- | --- | --- | --- |
| `flak_3d.webp` | Felak, Kartoniya's cloud mascot | Original 3D-style render. Phase 6 re-matte: the generated grey checkerboard was flood-filled out, the silhouette was closed with a 5 px dilate/erode pass so no checkerboard bites the scarf or hands, and the alpha edge was softened 0.6 px before WebP encoding (alpha quality 100). | Pre-rendered 3D still (not a rigged model) |
| `flak_reading_scene.webp` | Felak reading a picture book | Original 3D-style scene rendered with the mascot as an identity reference, resized and compressed to WebP | Pre-rendered 3D still (alternate scene/pose) |
| `cloudworld_hero.webp` | Floating sky-island environment | Original 3D-style storybook diorama render, resized and compressed to WebP | Pre-rendered 3D still |
| `storybook_garden.webp` | Storybook garden environment | Original 3D-style felt-and-clay diorama render, resized and compressed to WebP | Pre-rendered 3D still |
| `twilight_library.webp` | Moonlit floating story library | Original 3D-style night diorama render, resized and compressed to WebP | Pre-rendered 3D still |

## Phase 6 — splash and catalogue posters

The nine Phase 6 images share one art direction: soft clay/felt diorama lighting,
pastel sky-blue, cream, coral, teal, violet and gold, no baked-in text, and a
centred 4:3 composition for posters. They were generated from the Phase 5
mascot and scene images as identity references, then center-cropped with
ImageMagick, resized and compressed to WebP.

| Asset | Used by | Content | Runtime classification |
| --- | --- | --- | --- |
| `posters/oscar.webp` | «ماجراهای اسکار» | Coral lizard hero in a cloud garden | Pre-rendered 3D still (poster) |
| `posters/alphabet.webp` | «الفبای جادویی» | Letter blocks and a smiling sun | Pre-rendered 3D still (poster) |
| `posters/counting.webp` | «شمارش شاد» | Number friends on a pastel hill | Pre-rendered 3D still (poster) |
| `posters/bedtime.webp` | «قصه‌های شب» | Cozy moonlit bedroom with a storybook | Pre-rendered 3D still (poster) |
| `posters/cooking.webp` | «آشپزخانهٔ کوچک» | Child-sized kitchen with a cake and fruit | Pre-rendered 3D still (poster) |
| `posters/animals.webp` | «دوستان حیوانات» | Farm and jungle animals together | Pre-rendered 3D still (poster) |
| `posters/science.webp` | «آزمایشگاه کوچک» | Bubbling flasks and a friendly robot arm | Pre-rendered 3D still (poster) |
| `posters/music.webp` | «آهنگ جنگل» | Forest music band with glowing notes | Pre-rendered 3D still (poster) |

Posters are 1080×810 WebP at quality 80 (35–86 KiB each, ~500 KiB total) and are
decoded with `cacheWidth` capped at the logical size × device pixel ratio so
large screens do not allocate full-resolution bitmaps. `fandaq_splash_night.webp`
is the splash backdrop (107 KiB, quality 82). `test/brand_visual_assets_test.dart` enforces
these budgets and checks that every catalogue entry resolves to a bundled file.

## Honesty notes

There is no GLB/GLTF mesh, skeleton, runtime 3D renderer, external asset
download, or live 3D camera. All "3D" imagery above is pre-rendered; the
`KartoniyaMascot` used across the app animates the pre-rendered walnut as a
layered 2D cut-out rig (body, leaf, arms, legs and face overlays), not a live
3D mesh. A transparent matte is used only for the isolated mascot; all scene,
splash and poster images are opaque.

## فندوقی (فایل‌های fandaq) — شخصیت اصلی (فاز ۶)

- **تصویر مرجع:** توسط مالک پروژه (Parsa Apps) ارائه شده است؛ پس‌زمینه در
  همان پروژه حذف و لبهٔ آلفا تمیز شده است.
- **لایه‌های ریگ‌شده** (`asset/images/fandaq/`): بدن، دست راست (سلام)، دست
  چپ، دو پا، برگ، پلک/چشم بسته و چهار جفت چهرهٔ حالت (خندان/هیجان‌زده،
  غمگین، کنجکاو، خواب‌آلود). این لایه‌ها با برش ماسک روی همان تصویر ساخته
  شده‌اند تا در Flutter واقعاً حرکت کنند.
- **حالت‌های چهره** با ویرایش تصویر روی همان شخصیت و با راهنمایی سه تصویر
  مرجع مالک پروژه ساخته شده‌اند؛ سپس فقط ناحیهٔ ابرو/چشم و دهان آن‌ها با
  ماسک نرم روی بدن اصلی جای‌گذاری شده است. نام فایل‌ها:
  `eyes_{laugh,sad,curious,sleepy}.webp` و
  `mouth_{laugh,sad,curious,sleepy}.webp`.
- **صحنه‌های تازه:** `fandaq_splash_night.webp` (پس‌زمینهٔ بدون شخصیت برای
  اسپلش)، `fandaq_scene_reading.webp` و `fandaq_scene_night.webp`؛ هر سه با
  همان زبان بصری نمدی/خمیری ساخته شده‌اند.
- **پرترهٔ برند:** `face_mark.webp` (۳۲۰×۳۲۰، ~۲۴KB) از همان تصویر مرجع
  برش خورده و لبه‌اش نرم شده است؛ داخل کاشی آسمانی نشان کارتونیا
  (`KartoniyaLogoMark`) استفاده می‌شود تا شخصیت، خودِ هویت برند باشد.
- **ادعای سه‌بعدی:** این‌ها رندرهای از پیش ساخته‌شده‌اند (نه مدل زنده). حرکت
  دست/پا/برگ/چشم در Flutter با تبدیل لایه‌ها انجام می‌شود.

## Branding — نشان استودیوی Parsa Apps

| Asset | Used by | Content | Runtime classification |
| --- | --- | --- | --- |
| `branding/parsa_apps_logo.webp` | پردهٔ آغازین `SplashPage` و `AboutUsPage` | نشان رسمی استودیوی Parsa Apps (تاج، مدالیون مدار، برگ‌های طلایی و نوشتار برند) | اثر دوبعدی برند (WebP شفاف، نه مدل سه‌بعدی) |

Source & license: the original transparent PNG (1254x1254, RGBA, alpha already
present) was provided by the brand owner (Parsa Apps studio) for this
repository on 2026-10-19. No redrawing, recoloring or reshaping was applied:
the pipeline only cropped the empty alpha margin (+6 px pad) and resized to
810x1024 with Lanczos. Phase J re-encoded the pixels at quality 90 with
`alpha-quality=100`: dimensions, the aspect ratio and **every alpha value** are
bit-identical to the previous lossless file (verified by comparing the alpha
channel's min/max/mean and the transparent corner), while the file went from
857 KiB to 231 KiB. No reshaping, recoloring or redrawing happened. All
rights to the mark remain with its owner; it ships inside the app as a local
asset and nothing is fetched at runtime.

- `kartoniya_guide.webp`: تصویرسازی کارتونی اختصاصی بر اساس مرجع تصویری ارائه‌شده توسط مالک پروژه؛ فقط خود استیکر شفاف در بستهٔ برنامه قرار دارد و عکس اصلی در مخزن نیست.

## App launcher icon & brand face mark (2.1.0)

- `fandaq/face_mark.webp` (320×320, <20 KiB) now carries the new Pishi Kocholo
  app-icon portrait (AI-illustrated from the project's 3D Pishi Kocholo Blender
  renders on the brand sky-blue glow background).
- Android launcher icons live in `android/app/src/main/res/mipmap-*/` as both
  legacy squircle PNGs and two-layer adaptive icons (`ic_launcher_background.png`
  + `ic_launcher_foreground.png` with Pishi Kocholo on transparency inside the
  72dp visible viewport). Play Store 512px artwork is in
  `scripts/store/kartoniya-icon-512.png`.
