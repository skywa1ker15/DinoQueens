#!/usr/bin/env python3
"""Builds game art from art_source/ (sprites cut from the style sheet, backgrounds, icons).
Requires: pillow, numpy, opencv-python-headless, rembg."""
import os
import numpy as np, cv2
from PIL import Image, ImageFilter, ImageDraw
from rembg import remove, new_session

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "art_source")
OUT = os.path.join(ROOT, "assets")
sheet = Image.open(os.path.join(SRC, "style_sheet.webp")).convert("RGB")
sess = new_session("isnet-general-use")

BOXES = {
    "trex": (838, 40, 968, 168), "triceratops": (975, 48, 1115, 170), "stego": (1122, 50, 1262, 170),
    "bronto": (1285, 28, 1390, 170), "ptero": (1392, 35, 1520, 172),
    "royal": (832, 250, 945, 375), "astronaut": (952, 255, 1062, 375), "ninja": (1078, 256, 1180, 375),
    "wizard": (1185, 248, 1298, 375), "rainbow": (1298, 255, 1402, 375), "winter": (1408, 250, 1512, 375),
    "mascot": (560, 5, 775, 262), "logo": (25, 35, 565, 262),
}

def cutout(name, fill_top=0.0):
    im = sheet.crop(BOXES[name])
    im = im.resize((im.width * 3, im.height * 3), Image.LANCZOS)
    out = remove(im, session=sess, post_process_mask=True)
    a = np.array(out.getchannel("A"))
    if fill_top > 0:  # restore enclosed holes (e.g. the crown) in the top part
        m = (a > 100).astype(np.uint8) * 255
        ff = cv2.copyMakeBorder(m, 1, 1, 1, 1, cv2.BORDER_CONSTANT, value=0)
        cv2.floodFill(ff, None, (0, 0), 128)
        holes = (ff[1:-1, 1:-1] == 0)
        holes[int(a.shape[0] * fill_top):, :] = False
        a[holes] = 255
    # keep the largest blob only, drop specks
    m = (a > 100).astype(np.uint8)
    n, lab, stats, _ = cv2.connectedComponentsWithStats(m, 8)
    if n > 2:
        keep = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
        big = cv2.dilate((lab == keep).astype(np.uint8), np.ones((9, 9), np.uint8))
        a[big == 0] = 0
    out = im.convert("RGBA")  # original colours, matte from the model
    out.putalpha(Image.fromarray(a))
    bb = out.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
    return out.crop(bb)

def fit(im, size):
    im = im.copy(); im.thumbnail((size, size), Image.LANCZOS); return im

DINOS = ["trex", "triceratops", "stego", "bronto", "ptero", "royal", "astronaut", "ninja", "wizard", "rainbow", "winter"]
cuts = {}
for d in DINOS:
    cuts[d] = cutout(d)
    c = fit(cuts[d], 300)
    canvas = Image.new("RGBA", (320, 320), (0, 0, 0, 0))
    canvas.paste(c, ((320 - c.width) // 2, 320 - c.height - 10), c)
    canvas.save(os.path.join(OUT, "dinos", d + ".png"))
mascot = cutout("mascot", fill_top=0.45)
# trim the rock the mascot stands on
ma = np.array(mascot); h = ma.shape[0]
mascot = mascot.crop((0, 0, mascot.width, int(h * 0.955)))
mascot.save(os.path.join(OUT, "ui", "mascot.png"))
logo = cutout("logo")
logo.thumbnail((1000, 1000), Image.LANCZOS)
logo.save(os.path.join(OUT, "ui", "logo.png"))

def portrait(src, x0, w, name):
    im = Image.open(os.path.join(SRC, src)).convert("RGB")
    hh = im.height
    im = im.crop((x0, 0, x0 + w, hh)).resize((1080, int(1080 * hh / w)), Image.LANCZOS)
    im = im.filter(ImageFilter.UnsharpMask(radius=2, percent=60, threshold=2))
    im.save(os.path.join(OUT, "bg", name), quality=88)
    return im
jungle = portrait("bg_jungle.jpg", 560, 484, "jungle.jpg")
sky = portrait("bg_sky.jpg", 224, 576, "sky.jpg")

# blurred copies used as the frosted-glass backdrop
for nm, im in (("jungle", jungle), ("sky", sky)):
    im.resize((360, 640), Image.LANCZOS).filter(ImageFilter.GaussianBlur(9)).save(os.path.join(OUT, "bg", nm + "_blur.jpg"), quality=85)

# ---- launcher / store icons ----
def icon_bg(size):
    y = np.linspace(0, 1, size)[:, None]; x = np.linspace(0, 1, size)[None, :]
    top = np.array([126, 224, 90]); bot = np.array([26, 140, 96])
    g = top[None, None, :] * (1 - y[..., None]) + bot[None, None, :] * y[..., None]
    g = np.repeat(g, size, axis=1)
    r = np.sqrt((x - 0.5) ** 2 + (y - 0.42) ** 2)
    g = g + (np.clip(0.55 - r, 0, 1) * 110)[..., None]
    return Image.fromarray(np.clip(g, 0, 255).astype(np.uint8), "RGB")

def with_shadow(im):
    sh = Image.new("RGBA", im.size, (0, 0, 0, 0))
    sh.putalpha(im.getchannel("A").point(lambda v: int(v * 0.35)))
    return sh.filter(ImageFilter.GaussianBlur(6))

def compose_icon(size, scale):
    bg = icon_bg(size).convert("RGBA")
    m = fit(mascot, int(size * scale))
    pos = ((size - m.width) // 2 + int(size * 0.01), (size - m.height) // 2)
    bg.alpha_composite(with_shadow(m), (pos[0], pos[1] + int(size * 0.02)))
    bg.alpha_composite(m, pos)
    return bg

icon_bg(432).save(os.path.join(OUT, "ui", "icon_bg.png"))
fg = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
m = fit(mascot, 262)
fg.alpha_composite(m, ((432 - m.width) // 2 + 4, (432 - m.height) // 2))
fg.save(os.path.join(OUT, "ui", "icon_fg.png"))
mono = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
mono.paste((255, 255, 255, 255), ((432 - m.width) // 2 + 4, (432 - m.height) // 2), m.getchannel("A"))
mono.save(os.path.join(OUT, "ui", "icon_mono.png"))
ic = compose_icon(512, 0.80).convert("RGB")
ic.save(os.path.join(ROOT, "store", "icon_512.png"))
mask = Image.new("L", (192, 192), 0); ImageDraw.Draw(mask).rounded_rectangle((0, 0, 191, 191), 44, fill=255)
i192 = compose_icon(768, 0.80).resize((192, 192), Image.LANCZOS); i192.putalpha(mask)
i192.save(os.path.join(OUT, "ui", "icon_192.png"))
i192.save(os.path.join(ROOT, "icon.png"))

# ---- boot splash ----
sp = Image.new("RGBA", (1080, 1080), (0, 0, 0, 0))
lg = fit(logo, 860); sp.alpha_composite(lg, ((1080 - lg.width) // 2, (1080 - lg.height) // 2))
sp.save(os.path.join(OUT, "ui", "splash.png"))

# ---- Play feature graphic 1024x500 ----
fgim = Image.open(os.path.join(SRC, "bg_jungle.jpg")).convert("RGB")
fgim = fgim.crop((0, 100, 1370, 100 + int(1370 * 500 / 1024))).resize((1024, 500), Image.LANCZOS).convert("RGBA")
dark = Image.new("RGBA", (1024, 500), (20, 16, 50, 70)); fgim.alpha_composite(dark)
lg = fit(logo, 560); fgim.alpha_composite(lg, (40, (500 - lg.height) // 2))
x = 600
for d, s in (("triceratops", 190), ("trex", 250), ("stego", 190)):
    c = fit(cuts[d], s); fgim.alpha_composite(with_shadow(c), (x, 440 - c.height + 8)); fgim.alpha_composite(c, (x, 440 - c.height)); x += int(s * 0.62)
fgim.convert("RGB").save(os.path.join(ROOT, "store", "feature_graphic_1024x500.png"))
print("assets built")
