#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""ساخت ویدیوهای معرفی اپ‌های پارسا اپس برای کانال یوتیوب.

ویدیوها از اسکرین‌شات‌های واقعی برنامه‌ها ساخته می‌شوند (اسلایدشو با
زوم ملایم روی تصاویر، عنوان و توضیح فارسی و موزیک پس‌زمینهٔ ساخته‌شده).
هیچ فیلم‌برداری یا ادعای ساختگی در ویدیو نیست؛ متن اسلایدها از معرفی
رسمی هر برنامه در وب‌سایت پارسا اپس و README همین مخزن گرفته شده است.

پیش‌نیاز:
    pip install -r tools/youtube/requirements.txt

اجرا:
    python3 tools/youtube/make_intro_videos.py            # همه ویدیوها
    python3 tools/youtube/make_intro_videos.py kartoniya  # فقط یک ویدیو

خروجی در docs/youtube/videos/ نوشته می‌شود (mp4 + thumbnail jpg).
"""
import math
import os
import random
import struct
import subprocess
import sys
import wave

from PIL import Image, ImageDraw, ImageFilter, ImageFont
try:
    import arabic_reshaper
    from bidi.algorithm import get_display
except ImportError:  # pragma: no cover
    arabic_reshaper = None
    get_display = None

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
FPS = 25
W, H = 1280, 720
SLIDE_SEC = 4.8
FADE_FRAMES = 12

FONT_BLACK = os.path.join(ROOT, "asset/fonts/Vazirmatn-Black.ttf")
FONT_BOLD = os.path.join(ROOT, "asset/fonts/Vazirmatn-Bold.ttf")
FONT_REG = os.path.join(ROOT, "asset/fonts/Vazirmatn-Regular.ttf")
LOGO = os.path.join(ROOT, "asset/images/branding/parsa_apps_logo.webp")
SRC = os.path.join(ROOT, "docs/youtube/assets/sources")
OUT = os.path.join(ROOT, "docs/youtube/videos")

NAVY_TOP = (9, 27, 52)
NAVY_BOT = (16, 52, 84)
GOLD = (232, 184, 96)
WHITE = (255, 255, 255)
SOFT = (203, 220, 235)

_fonts = {}


def font(path, size):
    key = (path, size)
    if key not in _fonts:
        _fonts[key] = ImageFont.truetype(path, size)
    return _fonts[key]


def fa(text):
    """شکل‌دهی و راست‌به‌چپ‌کردن متن فارسی برای Pillow."""
    if arabic_reshaper is None:
        return text
    return get_display(arabic_reshaper.reshape(text))


def text_size(draw, text, fnt):
    box = draw.textbbox((0, 0), text, font=fnt)
    return box[2] - box[0], box[3] - box[1]


def draw_rtl(draw, text, cx, y, fnt, fill, anchor_top=True):
    box = draw.textbbox((0, 0), text, font=fnt)
    w = box[2] - box[0]
    h = box[3] - box[1]
    draw.text((cx - w / 2 - box[0], y - box[1]), text, font=fnt, fill=fill)
    return h


def wrap(draw, text, fnt, max_w):
    words = text.split()
    lines, cur = [], ""
    for word in words:
        trial = f"{cur} {word}".strip()
        if text_size(draw, fa(trial), fnt)[0] <= max_w or not cur:
            cur = trial
        else:
            lines.append(cur)
            cur = word
    if cur:
        lines.append(cur)
    return lines


def background(accent):
    img = Image.new("RGB", (W, H), NAVY_TOP)
    px = img.load()
    for y in range(H):
        t = y / H
        c = tuple(int(NAVY_TOP[i] + (NAVY_BOT[i] - NAVY_TOP[i]) * t) for i in range(3))
        for x in range(0, W, 4):
            for dx in range(4):
                if x + dx < W:
                    px[x + dx, y] = c
    glow = Image.new("L", (W, H), 0)
    gd = ImageDraw.Draw(glow)
    gd.ellipse([W - 420, -260, W + 260, 420], fill=70)
    gd.ellipse([-320, H - 300, 220, H + 240], fill=45)
    glow = glow.filter(ImageFilter.GaussianBlur(90))
    tint = Image.new("RGB", (W, H), accent)
    img = Image.composite(tint, img, glow.point(lambda v: v // 3))
    d = ImageDraw.Draw(img, "RGBA")
    random.seed(7)
    for _ in range(60):
        x, y = random.randrange(W), random.randrange(H)
        r = random.choice([2, 2, 3])
        d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 255, 255, 26))
    return img


def rounded_mask(size, radius):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, size[0] - 1, size[1] - 1], radius, fill=255)
    return m


def fit_cover(img, box_w, box_h, zoom=1.0, pan=0.0):
    """برش پرکننده با زوم و حرکت افقی ملایم (Ken Burns)."""
    scale = max(box_w / img.width, box_h / img.height) * zoom
    nw, nh = max(box_w, int(img.width * scale)), max(box_h, int(img.height * scale))
    resized = img.resize((nw, nh), Image.LANCZOS)
    max_x = nw - box_w
    x = int(max_x * pan)
    y = (nh - box_h) // 2
    return resized.crop((x, y, x + box_w, y + box_h))


def load_rgba(path):
    return Image.open(os.path.join(SRC, path)).convert("RGBA")


# ---------------------------------------------------------------- slides
class Slide:
    def __init__(self, base, shot=None, shot_rect=None, accent=(255, 255, 255)):
        self.base = base
        self.shot = shot
        self.shot_rect = shot_rect  # (x, y, w, h)
        self.accent = accent

    def frame(self, t):  # t: 0..1 progress inside slide
        img = self.base.copy()
        if self.shot is not None:
            x, y, w, h = self.shot_rect
            zoomed = fit_cover(self.shot, w, h, zoom=1.0 + 0.07 * t, pan=t)
            mask = rounded_mask((w, h), 26)
            img.paste(zoomed, (x, y), mask)
            d = ImageDraw.Draw(img)
            d.rounded_rectangle([x, y, x + w - 1, y + h - 1], 26, outline=(255, 255, 255), width=3)
        return img


def title_slide(icon_path, app_fa, app_en, tagline, accent):
    img = background(accent)
    d = ImageDraw.Draw(img)
    if icon_path:
        icon = load_rgba(icon_path)
        icon.thumbnail((220, 220))
        x = (W - icon.width) // 2
        y = 78
        mask = rounded_mask(icon.size, 36)
        img.paste(icon, (x, y), mask)
        d.rounded_rectangle([x, y, x + icon.width - 1, y + icon.height - 1], 36,
                            outline=GOLD, width=4)
        top = y + icon.height + 26
    else:
        top = 180
    draw_rtl(d, fa(app_fa), W // 2, top, font(FONT_BLACK, 96), WHITE)
    draw_rtl(d, app_en, W // 2, top + 118, font(FONT_BOLD, 34), GOLD)
    draw_rtl(d, fa(tagline), W // 2, top + 178, font(FONT_REG, 38), SOFT)
    chip_w, chip_h = 380, 56
    cx, cy = W // 2 - chip_w // 2, top + 258
    d.rounded_rectangle([cx, cy, cx + chip_w, cy + chip_h], 28, outline=accent, width=3)
    draw_rtl(d, fa("از استودیو پارسا اپس"), W // 2, cy + 12, font(FONT_BOLD, 30), WHITE)
    return Slide(img, accent=accent)


def shot_slide(shot_path, title, caption, bullets, accent):
    img = background(accent)
    d = ImageDraw.Draw(img)
    # متن در سمت راست، تصویر در سمت چپ
    tx = W - 70
    y = 118
    for line in wrap(d, title, font(FONT_BLACK, 58), 640):
        draw_rtl(d, fa(line), tx - 320, y, font(FONT_BLACK, 58), WHITE)
        y += 76
    y += 6
    for line in wrap(d, caption, font(FONT_REG, 34), 620):
        draw_rtl(d, fa(line), tx - 320, y, font(FONT_REG, 34), SOFT)
        y += 50
    y += 16
    for b in bullets or []:
        draw_rtl(d, fa("•  " + b), tx - 320, y, font(FONT_BOLD, 31), GOLD)
        y += 48
    shot = load_rgba(shot_path)
    rect = (64, 56, 392, 608)
    return Slide(img, shot=shot, shot_rect=rect, accent=accent)


def outro_slide(line2, accent):
    img = background(accent)
    d = ImageDraw.Draw(img)
    logo = Image.open(LOGO).convert("RGBA")
    logo.thumbnail((240, 300))
    img.paste(logo, ((W - logo.width) // 2, 64), logo)
    y = 64 + logo.height + 18
    draw_rtl(d, fa("پارسا اپس"), W // 2, y, font(FONT_BLACK, 64), WHITE)
    y += 86
    draw_rtl(d, fa(line2), W // 2, y, font(FONT_REG, 36), SOFT)
    y += 62
    draw_rtl(d, fa("ویدیوهای معرفی برنامه‌های ما را در یوتیوب ببینید"), W // 2, y,
             font(FONT_BOLD, 34), GOLD)
    y += 58
    draw_rtl(d, "PARSA APPS  •  YOUTUBE", W // 2, y, font(FONT_BOLD, 30), SOFT)
    return Slide(img, accent=accent)


# ---------------------------------------------------------------- music
def make_music_wav(path, duration_sec):
    """موزیک ملایم جعبه‌موسیقی ساخته‌شده با موج سینوسی (بدون کپی‌رایت)."""
    sr = 22050
    total = int(duration_sec * sr)
    samples = [0.0] * total

    def add_note(freq, start, dur, vol):
        n = int(dur * sr)
        s0 = int(start * sr)
        for i in range(n):
            idx = s0 + i
            if idx >= total:
                break
            t = i / sr
            env = math.exp(-3.2 * t / dur)
            val = math.sin(2 * math.pi * freq * t) + 0.35 * math.sin(4 * math.pi * freq * t)
            samples[idx] += vol * env * val

    chords = [(261.63, 329.63, 392.0), (220.0, 261.63, 329.63),
              (174.61, 220.0, 261.63), (196.0, 246.94, 293.66)]
    bar = 2.4
    rng = random.Random(42)
    t0 = 0.4
    bar_i = 0
    while t0 < duration_sec - 1.0:
        chord = chords[bar_i % len(chords)]
        add_note(chord[0] / 2, t0, bar, 0.16)          # باس نرم
        for beat in range(4):
            f = chord[rng.randrange(3)] * rng.choice([1, 2])
            add_note(f, t0 + beat * (bar / 4), 0.55, 0.20)
        t0 += bar
        bar_i += 1
    # محو ابتدا و انتها
    fade = int(0.6 * sr)
    for i in range(min(fade, total)):
        samples[i] *= i / fade
        samples[total - 1 - i] *= i / fade
    peak = max(0.01, max(abs(s) for s in samples))
    gain = 0.55 / peak
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        frames = b"".join(
            struct.pack("<h", int(max(-1.0, min(1.0, s * gain)) * 32767))
            for s in samples
        )
        wf.writeframes(frames)


# ---------------------------------------------------------------- render
def render(slides, out_mp4):
    import imageio_ffmpeg
    ffmpeg = imageio_ffmpeg.get_ffmpeg_exe()
    total_frames = int(len(slides) * SLIDE_SEC * FPS)
    duration = total_frames / FPS
    wav_path = out_mp4 + ".wav"
    make_music_wav(wav_path, duration)
    cmd = [
        ffmpeg, "-y", "-f", "rawvideo", "-pix_fmt", "rgb24",
        "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-",
        "-i", wav_path,
        "-c:v", "libx264", "-preset", "medium", "-crf", "20",
        "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "128k",
        "-shortest", "-movflags", "+faststart", out_mp4,
    ]
    proc = subprocess.Popen(cmd, stdin=subprocess.PIPE,
                            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    frames_per_slide = int(SLIDE_SEC * FPS)
    try:
        for f in range(total_frames):
            si = min(len(slides) - 1, f // frames_per_slide)
            local = f - si * frames_per_slide
            t = local / max(1, frames_per_slide - 1)
            img = slides[si].frame(t)
            # کراس‌فید به اسلاید بعدی
            if si < len(slides) - 1 and local >= frames_per_slide - FADE_FRAMES:
                a = (local - (frames_per_slide - FADE_FRAMES) + 1) / FADE_FRAMES
                nxt = slides[si + 1].frame(0.0)
                img = Image.blend(img, nxt, a)
            # فید اول و آخر کل ویدیو
            if f < FADE_FRAMES:
                img = Image.blend(Image.new("RGB", (W, H), NAVY_TOP), img, f / FADE_FRAMES)
            elif f >= total_frames - FADE_FRAMES:
                a = (total_frames - f) / FADE_FRAMES
                img = Image.blend(Image.new("RGB", (W, H), NAVY_TOP), img, a)
            proc.stdin.write(img.tobytes())
    finally:
        proc.stdin.close()
        proc.wait()
        os.remove(wav_path)
    if proc.returncode != 0:
        raise RuntimeError(f"ffmpeg failed for {out_mp4}")


def thumbnail(slide_img_path, icon_path, title_lines, subtitle, accent, out_jpg):
    img = background(accent)
    d = ImageDraw.Draw(img)
    shot = load_rgba(slide_img_path)
    sw, sh = 430, 640
    x, y = 56, 40
    cropped = fit_cover(shot.convert("RGB"), sw, sh)
    mask = rounded_mask((sw, sh), 30)
    img.paste(cropped, (x, y), mask)
    d.rounded_rectangle([x, y, x + sw - 1, y + sh - 1], 30, outline=GOLD, width=5)
    tx = W - 60 - 330
    ty = 190
    for line in title_lines:
        draw_rtl(d, fa(line), tx, ty, font(FONT_BLACK, 92), WHITE)
        ty += 112
    ty += 8
    for line in wrap(d, subtitle, font(FONT_REG, 36), 620):
        draw_rtl(d, fa(line), tx, ty, font(FONT_REG, 36), SOFT)
        ty += 52
    chip_w, chip_h = 430, 60
    cx, cy = W - 60 - chip_w, 596
    d.rounded_rectangle([cx, cy, cx + chip_w, cy + chip_h], 30, fill=(255, 0, 51))
    draw_rtl(d, "PARSA APPS  ▶  YOUTUBE", W - 60 - chip_w // 2, cy + 14,
             font(FONT_BOLD, 30), WHITE)
    img.save(out_jpg, quality=90)


# ---------------------------------------------------------------- videos
def build_trailer():
    accent = GOLD
    slides = [
        title_slide(None, "پارسا اپس", "PARSA APPS", "ایده‌های بزرگ برای دنیای کوچک", accent),
        shot_slide("jazire/01-home.webp", "جزیره فندقی",
                   "بازی، یادگیری و قصه‌های کودکانه برای کودکان ۳ تا ۹ سال",
                   ["الفبا و اعداد", "قصه صوتی و لالایی"], (46, 168, 92)),
        shot_slide("kartoniya/02_home_top.png", "کارتونیا",
                   "دنیایی رنگارنگ برای کشف و تماشای امن کارتون‌ها",
                   ["جست‌وجوی فارسی", "بدون حساب کاربری"], (139, 92, 246)),
        shot_slide("nichmarket/home.webp", "نیچ‌مارکت",
                   "آمادگی هدفمند برای آزمون‌های استخدامی",
                   ["بانک پرسش‌ها", "برنامه‌ریزی مطالعه"], (59, 130, 246)),
        outro_slide("محصولات فارسی برای یادگیری، سرگرمی و رشد", accent),
    ]
    return slides, ("jazire/01-home.webp", ["پارسا اپس", "دنیای کوچک،"],
                    "ایده‌های بزرگ برای دنیای کوچک", accent)


def build_jazire():
    accent = (46, 168, 92)
    s = "jazire/"
    slides = [
        title_slide(s + "icon.webp", "جزیره فندقی", "JAZIRE FANDOQI",
                    "بازی و یادگیری کودکانه در یک جزیرهٔ سرسبز", accent),
        shot_slide(s + "01-home.webp", "خانهٔ جزیره",
                   "ماجراجویی فندقی از همین‌جا شروع می‌شود؛ محیطی شاد و امن برای کودک",
                   [], accent),
        shot_slide(s + "04-alphabet.webp", "الفبا و اعداد",
                   "یادگیری الفبای فارسی و شمارش، با بازی و تکرار دوست‌داشتنی", [], accent),
        shot_slide(s + "03-stories.webp", "قصه و لالایی",
                   "قصه‌های صوتی و سرگرمی شنیداری برای گوش‌دادن و آرامش کودک",
                   [], accent),
        shot_slide(s + "06-games.webp", "بازی‌های آموزشی",
                   "بازی‌هایی برای تمرین مهارت‌ها و یادگیری در کنار سرگرمی", [], accent),
        shot_slide(s + "08-cartoons.webp", "کارتون‌کده",
                   "تماشای کارتون در محیطی کودکانه و امن", [], accent),
        shot_slide(s + "11-achievements.webp", "پیشرفت کودک",
                   "دستاوردها و رکوردها؛ انگیزه‌ای برای ادامهٔ یادگیری",
                   ["بدون تبلیغ", "ویژهٔ کودکان ۳ تا ۹ سال"], accent),
        outro_slide("جزیره فندقی را در فروشگاه‌های اندرویدی ببینید", accent),
    ]
    return slides, (s + "01-home.webp", ["جزیره", "فندقی"],
                    "بازی و یادگیری برای کودکان ۳ تا ۹ سال", accent)


def build_kartoniya():
    accent = (139, 92, 246)
    s = "kartoniya/"
    slides = [
        title_slide(s + "02_home_top.png", "کارتونیا", "KARTONIYA",
                    "قصه‌های خوب، تماشای امن", accent),
        shot_slide(s + "02_home_top.png", "خانهٔ کارتونیا",
                   "منتخب هفته، تازه‌ها و ادامهٔ تماشا؛ همه‌چیز در یک نگاه ساده و فارسی",
                   [], accent),
        shot_slide(s + "04_categories.png", "دسته‌ها و جست‌وجو",
                   "۸ دستهٔ موضوعی و ۱۶ کارتون منتخب، با جست‌وجوی فارسی",
                   [], accent),
        shot_slide(s + "08_detail.png", "صفحهٔ هر کارتون",
                   "انتخاب قسمت و شروع تماشا در چند لمس؛ ساده برای کودک و خانواده",
                   [], accent),
        shot_slide(s + "01_splash.png", "برای والدین",
                   "بدون حساب کاربری و تبلیغ؛ تنظیمات با قفل ریاضی والدین محافظت می‌شود",
                   ["ذخیرهٔ محلی روی دستگاه", "حالت روشن و تاریک"], accent),
        outro_slide("کارتونیا؛ فضای امن و شاد کودکان", accent),
    ]
    return slides, (s + "02_home_top.png", ["کارتونیا"],
                    "قصه‌های خوب، تماشای امن برای کودکان", accent)


def build_nichmarket():
    accent = (59, 130, 246)
    s = "nichmarket/"
    slides = [
        title_slide(s + "icon.webp", "نیچ‌مارکت", "NICHMARKET",
                    "آمادگی هدفمند برای آزمون‌های استخدامی", accent),
        shot_slide(s + "home.webp", "بانک پرسش‌ها",
                   "بانک سوال‌های آزمون‌های استخدامی دستگاه‌های اجرایی، در دسترس شما",
                   [], accent),
        shot_slide(s + "planner.webp", "برنامه‌ریزی مطالعه",
                   "با برنامهٔ مطالعه، مسیر آمادگی‌تان را منظم و قابل پیگیری کنید",
                   [], accent),
        shot_slide(s + "hero-640.webp", "آزمون و مرور",
                   "آزمون بسازید، مرور کنید و پیشرفت‌تان را قدم‌به‌قدم ببینید",
                   ["آزمون‌ساز", "حساب اختیاری"], accent),
        outro_slide("نیچ‌مارکت را در فروشگاه‌های اندرویدی ببینید", accent),
    ]
    return slides, (s + "home.webp", ["نیچ‌مارکت"],
                    "آمادگی هدفمند برای آزمون‌های استخدامی", accent)


BUILDERS = {
    "parsa-apps-trailer": build_trailer,
    "jazire-fandoghi": build_jazire,
    "kartoniya": build_kartoniya,
    "nichmarket": build_nichmarket,
}


def main():
    names = sys.argv[1:] or list(BUILDERS)
    os.makedirs(OUT, exist_ok=True)
    for name in names:
        if name not in BUILDERS:
            print(f"unknown video: {name}", file=sys.stderr)
            sys.exit(2)
        print(f"=== {name} ===", flush=True)
        slides, (thumb_shot, thumb_title, thumb_sub, accent) = BUILDERS[name]()
        mp4 = os.path.join(OUT, f"{name}.mp4")
        render(slides, mp4)
        thumbnail(thumb_shot, None, thumb_title, thumb_sub, accent,
                  os.path.join(OUT, f"{name}-thumbnail.jpg"))
        size_mb = os.path.getsize(mp4) / 1e6
        print(f"  -> {mp4} ({size_mb:.1f} MB)", flush=True)


if __name__ == "__main__":
    main()
