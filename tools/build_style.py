#!/usr/bin/env python3
"""Builds the 1.2 style assets: cosmic gradient backdrops, the gradient call-to-action
nine-patch and the line icons. Requires pillow and numpy."""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "assets")

def backdrop(name, glows, base=(9, 8, 30)):
    w, h = 720, 1600
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    x /= w; y /= h
    img = np.zeros((h, w, 3), np.float32) + np.array(base, np.float32)
    for cx, cy, r, col, k in glows:
        d = np.sqrt(((x - cx) * (w / h)) ** 2 + (y - cy) ** 2) / r
        f = np.clip(1.0 - d, 0, 1) ** 2 * k
        img += f[..., None] * np.array(col, np.float32)
    img += np.random.default_rng(7).normal(0, 1.2, img.shape)   # dither against banding
    Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "bg", name), quality=93)

backdrop("night.jpg", [(0.05, 0.05, 0.55, (120, 30, 150), 0.75), (1.0, 0.33, 0.5, (10, 110, 170), 0.7),
                       (0.2, 0.62, 0.5, (60, 30, 140), 0.5), (0.85, 0.95, 0.5, (70, 20, 120), 0.45)])
backdrop("dusk.jpg", [(0.0, 0.1, 0.55, (10, 120, 150), 0.7), (1.0, 0.3, 0.5, (90, 40, 170), 0.7),
                      (0.3, 0.7, 0.5, (20, 60, 150), 0.5), (0.9, 1.0, 0.5, (10, 110, 120), 0.4)], base=(7, 10, 32))

# gradient pill for the primary button (nine-patch, 64 px margins)
def cta(name):
    S = 4
    w, h, r, lip = 256, 176, 60, 8
    grad = np.zeros((h * S, w * S, 4), np.float32)
    t = np.linspace(0, 1, w * S)[None, :, None]
    a, b = np.array([214, 200, 255, 255], np.float32), np.array([134, 208, 255, 255], np.float32)
    grad[:] = a * (1 - t) + b * t
    v = np.linspace(0, 1, h * S)[:, None]
    grad[..., :3] += (1 - v[..., None]) * 16          # lighter top
    low = grad.copy(); low[..., :3] *= 0.62           # darker lip under the pill
    mask = Image.new("L", (w * S, h * S), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, w * S - 1, (h - lip) * S - 1], r * S, fill=255)
    mlip = Image.new("L", (w * S, h * S), 0)
    ImageDraw.Draw(mlip).rounded_rectangle([0, lip * S, w * S - 1, h * S - 1], r * S, fill=255)
    top = Image.fromarray(np.clip(grad, 0, 255).astype(np.uint8), "RGBA"); top.putalpha(mask)
    bot = Image.fromarray(np.clip(low, 0, 255).astype(np.uint8), "RGBA"); bot.putalpha(mlip)
    bot.alpha_composite(top)
    bot.resize((w, h), Image.LANCZOS).save(os.path.join(OUT, "ui", name))
cta("cta.png")

LINE = '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 96 96" fill="none" stroke="#ffffff" stroke-width="7" stroke-linecap="round" stroke-linejoin="round">%s</svg>'
ICONS = {
    "l_target": '<circle cx="48" cy="48" r="36"/><circle cx="48" cy="48" r="20"/><circle cx="48" cy="48" r="5" fill="#ffffff"/>',
    "l_calendar": '<rect x="12" y="20" width="72" height="64" rx="12"/><path d="M12 42h72M32 10v18M64 10v18"/>',
    "l_gear": '<circle cx="48" cy="48" r="13"/><path d="M48 10l8 4 2 10 9 5 10-3 6 10-7 8v8l7 8-6 10-10-3-9 5-2 10-8 4-8-4-2-10-9-5-10 3-6-10 7-8v-8l-7-8 6-10 10 3 9-5 2-10z"/>',
    "l_grid": '<rect x="12" y="12" width="30" height="30" rx="8"/><rect x="54" y="12" width="30" height="30" rx="8"/><rect x="12" y="54" width="30" height="30" rx="8"/><rect x="54" y="54" width="30" height="30" rx="8"/>',
    "l_gift": '<rect x="12" y="38" width="72" height="46" rx="8"/><path d="M8 26h80v12H8zM48 26v58M48 26c-6-16-26-14-22-4 2 5 12 4 22 4zM48 26c6-16 26-14 22-4-2 5-12 4-22 4z"/>',
    "l_chest": '<path d="M12 44c0-16 10-26 24-26h24c14 0 24 10 24 26v36H12zM12 48h72"/><rect x="40" y="40" width="16" height="18" rx="4"/>',
    "l_play": '<path d="M30 18l44 30-44 30z" fill="#ffffff"/>',
}
for nm, body in ICONS.items():
    open(os.path.join(OUT, "ui", nm + ".svg"), "w").write(LINE % body)
print("style assets built")
