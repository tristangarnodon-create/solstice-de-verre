#!/usr/bin/env python3
"""
Générateur Studio Pixel Art 32-bit V3.0 (100 % Local — NumPy + PIL) — Solstice de Verre.
Produit :
- 6 cartes architecturales 640x360 (_day & _white) avec tramage Bayer, éclairage float additif/screen & reflets
- 2 fonds UI cinématiques 1280x720 (title_bg.png & gacha_bg.png)
- 24 spritesheets chibi anime 64x64/frame (384x448, 6x7) fidèles aux palettes et armes signatures
- 8 Boss uniques 112x112/frame (448x448, 4x4) + 6 Ennemis 64x64/frame (256x256, 4x4)
- Props détaillés (ghost_tram, memory_chest, diurne_frozen, quest_portal).
"""
import argparse
import json
import math
import random
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance

ROOT = Path(__file__).resolve().parent.parent
DATA_DIR = ROOT / "data"
PX_DIR = ROOT / "assets" / "pixel"
for sub in ["characters", "enemies", "bosses", "maps", "props", "vfx", "ui"]:
    (PX_DIR / sub).mkdir(parents=True, exist_ok=True)

BAYER_4X4 = (
    np.array([
        [0, 8, 2, 10],
        [12, 4, 14, 6],
        [3, 11, 1, 9],
        [15, 7, 13, 5],
    ], dtype=np.float32) / 16.0
    - 0.5
)


def hex_rgb01(h: str):
    h = h.lstrip("#")
    return np.array([int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)], dtype=np.float32) / 255.0


def hex_rgba(h: str, a: int = 255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def hue_shift_tone(rgba, factor: float, warm_cool: float = 0.0):
    """Ajuste luminosité + léger décalage chaud/froid (hue-shifting pixel art)."""
    r, g, b, a = rgba
    r2 = r * factor + warm_cool * 14.0
    g2 = g * factor + warm_cool * 4.0
    b2 = b * factor - warm_cool * 14.0
    return (
        max(0, min(255, int(r2))),
        max(0, min(255, int(g2))),
        max(0, min(255, int(b2))),
        a,
    )


def mix_rgba(c1, c2, t: float):
    return tuple(max(0, min(255, int(c1[i] * (1.0 - t) + c2[i] * t))) for i in range(4))


# ---------------------------------------------------------------------------
# COMPOSITING FLOAT & EFFETS LUMINEUX POUR CARTES 32-BIT
# ---------------------------------------------------------------------------

def tile_bayer(h: int, w: int) -> np.ndarray:
    return np.tile(BAYER_4X4, (math.ceil(h / 4), math.ceil(w / 4)))[:h, :w]


def fill_dither_grad(arr: np.ndarray, y0: int, y1: int, x0: int, x1: int, col_top, col_bot, dither_amp: float = 0.035):
    h, w, _ = arr.shape
    y0c, y1c = max(0, y0), min(h, y1)
    x0c, x1c = max(0, x0), min(w, x1)
    if y1c <= y0c or x1c <= x0c:
        return
    t = np.linspace(0.0, 1.0, y1c - y0c, dtype=np.float32)[:, None]
    b = tile_bayer(y1c - y0c, x1c - x0c) * dither_amp
    wgt = np.clip(t + b, 0.0, 1.0)[:, :, None]
    c1 = np.array(col_top, dtype=np.float32)[None, None, :]
    c2 = np.array(col_bot, dtype=np.float32)[None, None, :]
    arr[y0c:y1c, x0c:x1c, :3] = c1 * (1.0 - wgt) + c2 * wgt


def add_glow(arr: np.ndarray, cx: float, cy: float, rx: float, ry: float, col_rgb, strength: float = 0.45):
    h, w, _ = arr.shape
    x0 = max(0, int(cx - rx * 2.1))
    x1 = min(w, int(cx + rx * 2.1) + 1)
    y0 = max(0, int(cy - ry * 2.1))
    y1 = min(h, int(cy + ry * 2.1) + 1)
    if x1 <= x0 or y1 <= y0:
        return
    yy, xx = np.mgrid[y0:y1, x0:x1]
    d2 = ((xx - cx) / max(1.0, rx)) ** 2 + ((yy - cy) / max(1.0, ry)) ** 2
    fall = np.exp(-d2 * 1.4)[:, :, None] * strength
    col = np.array(col_rgb, dtype=np.float32)[None, None, :]
    # Screen + léger additif pour halo chaud naturel sans bord net
    src = np.clip(col * fall, 0.0, 1.0)
    dst = arr[y0:y1, x0:x1, :3]
    arr[y0:y1, x0:x1, :3] = np.clip(dst + src * (1.0 - dst * 0.45), 0.0, 1.0)


def add_beam(arr: np.ndarray, x_top: float, y_top: float, x_bot: float, y_bot: float, w_top: float, w_bot: float, col_rgb, strength: float = 0.22):
    h, w, _ = arr.shape
    y0, y1 = max(0, int(y_top)), min(h, int(y_bot))
    if y1 <= y0:
        return
    yy, xx = np.mgrid[y0:y1, 0:w]
    prog = np.clip((yy - y_top) / max(1.0, y_bot - y_top), 0.0, 1.0)
    cx = x_top + (x_bot - x_top) * prog
    half_w = (w_top + (w_bot - w_top) * prog) * 0.5
    horiz = np.exp(-((xx - cx) / np.maximum(1.0, half_w)) ** 2 * 2.2)
    vert = np.sin(prog * math.pi) ** 0.75
    mask = (horiz * vert * strength)[:, :, None]
    col = np.array(col_rgb, dtype=np.float32)[None, None, :]
    arr[y0:y1, :, :3] = np.clip(arr[y0:y1, :, :3] + col * mask, 0.0, 1.0)


def add_water_surface(arr: np.ndarray, y0: int, y1: int, x0: int, x1: int, col_deep, col_mid, lantern_xs, lantern_rgb, stars_seed: int, white_mode: bool):
    h, w, _ = arr.shape
    y0c, y1c = max(0, y0), min(h, y1)
    x0c, x1c = max(0, x0), min(w, x1)
    fill_dither_grad(arr, y0c, y1c, x0c, x1c, col_deep, col_mid, dither_amp=0.05)
    yy, xx = np.mgrid[y0c:y1c, x0c:x1c]
    # Ondulations horizontales pixel art
    ripple = 0.5 + 0.5 * np.sin((yy - y0c) * 0.55 + np.sin(xx * 0.07) * 2.2)
    wave_mask = (ripple > 0.78).astype(np.float32) * 0.055
    arr[y0c:y1c, x0c:x1c, 0] = np.clip(arr[y0c:y1c, x0c:x1c, 0] + wave_mask * 0.7, 0.0, 1.0)
    arr[y0c:y1c, x0c:x1c, 1] = np.clip(arr[y0c:y1c, x0c:x1c, 1] + wave_mask * 0.9, 0.0, 1.0)
    arr[y0c:y1c, x0c:x1c, 2] = np.clip(arr[y0c:y1c, x0c:x1c, 2] + wave_mask * 1.25, 0.0, 1.0)

    # Colonnes de reflets des réverbères sur l'eau
    for lx in lantern_xs:
        wobble = np.sin((yy - y0c) * 0.45 + lx * 0.1) * 4.5
        col_dist = np.abs(xx - (lx + wobble))
        band = np.exp(-(col_dist ** 2) / (2.0 * 9.0 ** 2))
        flicker = (0.45 + 0.55 * np.sin((yy - y0c) * 0.85 + lx) ** 2)
        fade = np.exp(-((yy - y0c) / max(10.0, (y1c - y0c) * 0.75)))
        ref = (band * flicker * fade * 0.42)[:, :, None]
        lcol = np.array(lantern_rgb, dtype=np.float32)[None, None, :]
        arr[y0c:y1c, x0c:x1c, :3] = np.clip(arr[y0c:y1c, x0c:x1c, :3] + lcol * ref, 0.0, 1.0)

    # Étoiles inversées / paillettes de lumière sur l'eau
    rng = np.random.default_rng(stars_seed)
    n_stars = 75 if white_mode else 30
    for _ in range(n_stars):
        sx = int(rng.integers(x0c + 4, max(x0c + 5, x1c - 4)))
        sy = int(rng.integers(y0c + 3, max(y0c + 4, y1c - 3)))
        br = float(rng.uniform(0.35, 0.95))
        arr[sy, sx, 0] = np.clip(arr[sy, sx, 0] + br * 0.75, 0.0, 1.0)
        arr[sy, sx, 1] = np.clip(arr[sy, sx, 1] + br * 0.88, 0.0, 1.0)
        arr[sy, sx, 2] = np.clip(arr[sy, sx, 2] + br * 1.0, 0.0, 1.0)


def add_crystal_rain(arr: np.ndarray, seed: int, count: int, tint=(0.65, 0.88, 1.0)):
    h, w, _ = arr.shape
    rng = np.random.default_rng(seed)
    for _ in range(count):
        rx = int(rng.integers(8, w - 8))
        ry = int(rng.integers(8, h - 12))
        ln = int(rng.integers(2, 6))
        for k in range(ln):
            if ry + k < h:
                fade = 0.25 + 0.55 * (1.0 - k / max(1, ln))
                arr[ry + k, rx, 0] = np.clip(arr[ry + k, rx, 0] + tint[0] * fade, 0.0, 1.0)
                arr[ry + k, rx, 1] = np.clip(arr[ry + k, rx, 1] + tint[1] * fade, 0.0, 1.0)
                arr[ry + k, rx, 2] = np.clip(arr[ry + k, rx, 2] + tint[2] * fade, 0.0, 1.0)


def add_vignette(arr: np.ndarray, strength: float = 0.28):
    h, w, _ = arr.shape
    yy, xx = np.mgrid[0:h, 0:w]
    nx = (xx / w - 0.5) * 2.0
    ny = (yy / h - 0.5) * 2.0
    r2 = nx ** 2 + ny ** 2
    vig = np.clip(1.0 - r2 * strength, 0.52, 1.0)[:, :, None]
    arr[:, :, :3] *= vig


def apply_relief_lighting(arr: np.ndarray, light_points: list, ambient_rgb=(0.82, 0.86, 0.96), bump_strength: float = 2.6, spec_strength: float = 0.24):
    """Passe d'éclairage normal-map 2D + spéculaire Blinn-Phong + micro-tramage Bayer 4x4."""
    h, w, _ = arr.shape
    rgb = arr[:, :, :3]
    luma = rgb[:, :, 0] * 0.299 + rgb[:, :, 1] * 0.587 + rgb[:, :, 2] * 0.114
    micro = fbm_noise(h, w, 731, (4, 10, 22)) * 0.08
    height_map = np.clip(luma + micro, 0.0, 1.0)
    dy, dx = np.gradient(height_map)
    nx = -dx * bump_strength
    ny = -dy * bump_strength
    nz = np.ones_like(nx)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-6)
    nx *= inv_len
    ny *= inv_len
    nz *= inv_len

    # Lumière directionnelle douce haut-gauche
    ldx, ldy, ldz = -0.42, -0.58, 0.695
    ndotl_dir = np.clip(nx * ldx + ny * ldy + nz * ldz, 0.0, 1.0)
    amb = np.array(ambient_rgb, dtype=np.float32)[None, None, :]
    lit = rgb * (amb * (0.76 + 0.34 * ndotl_dir[:, :, None]))
    spec_acc = np.zeros((h, w, 3), dtype=np.float32)

    yy, xx = np.mgrid[0:h, 0:w]
    hx_dir, hy_dir, hz_dir = ldx * 0.5, ldy * 0.5, (ldz + 1.0) * 0.5
    hn = math.sqrt(hx_dir * hx_dir + hy_dir * hy_dir + hz_dir * hz_dir)
    spec_dir = np.clip((nx * hx_dir + ny * hy_dir + nz * hz_dir) / max(1e-5, hn), 0.0, 1.0) ** 14
    spec_acc += spec_dir[:, :, None] * (spec_strength * 0.35) * np.array([0.85, 0.92, 1.0], dtype=np.float32)[None, None, :]

    for lp in light_points:
        lx, ly, rad, lcol, strength = lp
        vx = float(lx) - xx
        vy = float(ly) - yy
        dist2 = vx * vx + vy * vy
        rad_f = max(8.0, float(rad))
        atten = np.exp(-dist2 / (2.0 * rad_f * rad_f))
        vz = rad_f * 0.48
        vlen = np.sqrt(dist2 + vz * vz + 1e-6)
        ux, uy, uz = vx / vlen, vy / vlen, vz / vlen
        ndotl = np.clip(nx * ux + ny * uy + nz * uz, 0.0, 1.0)
        lc = np.array(lcol, dtype=np.float32)[None, None, :]
        lit += rgb * lc * (atten * (0.28 + 0.72 * ndotl) * float(strength))[:, :, None]
        # Reflet spéculaire local sur arêtes (pavés, métaux, moulures)
        sp_n = np.clip((nx * ux + ny * uy + nz * (uz + 1.0)) * 0.55, 0.0, 1.0) ** 16
        spec_acc += lc * (atten * sp_n * float(strength) * spec_strength)[:, :, None]

    # Micro-tramage Bayer 4x4 pour garder un grain pixel art 32-bit net
    dither = tile_bayer(h, w)[:, :, None] * 0.015
    arr[:, :, :3] = np.clip(lit + spec_acc * (0.35 + 0.65 * luma[:, :, None]) + dither, 0.0, 1.0)


def fbm_noise(h: int, w: int, seed: int, octaves=(12, 28, 64)) -> np.ndarray:
    """Bruit organique multi-octaves en NumPy/PIL retournant des valeurs dans [-0.5, 0.5]."""
    rng = np.random.default_rng(seed)
    acc = np.zeros((h, w), dtype=np.float32)
    weight_sum = 0.0
    for idx_o, cell in enumerate(octaves):
        gw = max(2, int(math.ceil(w / cell)) + 1)
        gh = max(2, int(math.ceil(h / cell)) + 1)
        grid = rng.uniform(0.0, 1.0, (gh, gw)).astype(np.float32)
        up = Image.fromarray((grid * 255.0).astype(np.uint8), "L").resize((w, h), Image.Resampling.BILINEAR)
        wgt = 0.55 ** idx_o
        acc += (np.array(up, dtype=np.float32) / 255.0 - 0.5) * wgt
        weight_sum += wgt
    return acc / max(1e-5, weight_sum)


def apply_region_noise(arr: np.ndarray, y0: int, y1: int, x0: int, x1: int, noise: np.ndarray, amp: float = 0.06):
    h, w, _ = arr.shape
    y0c, y1c = max(0, y0), min(h, y1)
    x0c, x1c = max(0, x0), min(w, x1)
    if y1c <= y0c or x1c <= x0c:
        return
    delta = (noise[y0c:y1c, x0c:x1c] * amp)[:, :, None]
    arr[y0c:y1c, x0c:x1c, :3] = np.clip(arr[y0c:y1c, x0c:x1c, :3] + delta, 0.0, 1.0)


def add_ao_band(arr: np.ndarray, y0: int, y1: int, x0: int, x1: int, strength: float = 0.34, vertical: bool = True, reverse: bool = False):
    """Ajoute une ombre d'occlusion ambiante douce sous un mur, tapis ou parapet."""
    h, w, _ = arr.shape
    y0c, y1c = max(0, y0), min(h, y1)
    x0c, x1c = max(0, x0), min(w, x1)
    if y1c <= y0c or x1c <= x0c:
        return
    if vertical:
        t = np.linspace(1.0, 0.0, y1c - y0c, dtype=np.float32)[:, None]
        if reverse:
            t = 1.0 - t
        mask = (1.0 - (t ** 1.4) * strength)[:, :, None]
    else:
        t = np.linspace(1.0, 0.0, x1c - x0c, dtype=np.float32)[None, :]
        if reverse:
            t = 1.0 - t
        mask = (1.0 - (t ** 1.4) * strength)[:, :, None]
    arr[y0c:y1c, x0c:x1c, :3] *= mask


def sculpt_sprite_frame(im: Image.Image) -> Image.Image:
    """Ajoute un volume directionnel chaud haut-gauche / froid bas-droite tout en préservant les contours."""
    arr = np.array(im.convert("RGBA"), dtype=np.float32) / 255.0
    h, w, _ = arr.shape
    yy, xx = np.mgrid[0:h, 0:w]
    nx = (xx / max(1.0, w - 1)) * 2.0 - 1.0
    ny = (yy / max(1.0, h - 1)) * 2.0 - 1.0
    dir_light = np.clip((-nx * 0.45 - ny * 0.55), -1.0, 1.0)
    luma = arr[:, :, 0] * 0.299 + arr[:, :, 1] * 0.587 + arr[:, :, 2] * 0.114
    interior = (arr[:, :, 3] > 0.78) & (luma > 0.14) & (luma < 0.94)
    shift = dir_light * 0.055
    arr[interior, 0] = np.clip(arr[interior, 0] + shift[interior] * 1.15, 0.0, 1.0)
    arr[interior, 1] = np.clip(arr[interior, 1] + shift[interior] * 0.98, 0.0, 1.0)
    arr[interior, 2] = np.clip(arr[interior, 2] + shift[interior] * 0.75, 0.0, 1.0)
    return Image.fromarray(np.clip(arr * 255.0, 0, 255).astype(np.uint8), "RGBA")


def arr_to_im(arr: np.ndarray) -> Image.Image:
    out = np.clip(arr * 255.0, 0, 255).astype(np.uint8)
    out[:, :, 3] = 255
    return Image.fromarray(out, "RGBA")


def im_to_arr(im: Image.Image) -> np.ndarray:
    return np.array(im.convert("RGBA"), dtype=np.float32) / 255.0


def draw_stone_tiles(d: ImageDraw.ImageDraw, x0: int, y0: int, x1: int, y1: int, base_c, rng: random.Random, step_y: int = 16, step_x: int = 28):
    line_dark = hue_shift_tone(base_c, 0.58, -0.4)
    for idx_y, y in enumerate(range(y0, y1, step_y)):
        off = (step_x // 2) if idx_y % 2 else 0
        for x in range(x0 - step_x, x1, step_x):
            rx0, ry0 = max(x0, x + off), y
            rx1, ry1 = min(x1, x + off + step_x - 2), min(y1, y + step_y - 2)
            if rx1 <= rx0 + 2 or ry1 <= ry0 + 2:
                continue
            tone = 0.90 + rng.random() * 0.22
            col = hue_shift_tone(base_c, tone, (rng.random() - 0.5) * 0.3)
            hi = hue_shift_tone(col, 1.18, 0.25)
            d.rectangle([rx0, ry0, rx1, ry1], fill=col, outline=line_dark)
            d.line([(rx0 + 1, ry0 + 1), (rx1 - 1, ry0 + 1)], fill=hi)


def draw_lantern_post(d: ImageDraw.ImageDraw, x: int, y_base: int, height: int, lantern_col):
    iron = (24, 28, 38, 255)
    iron_hi = (52, 60, 78, 255)
    d.rectangle([x - 3, y_base - 6, x + 3, y_base], fill=iron)
    d.rectangle([x - 2, y_base - height, x + 1, y_base - 6], fill=iron)
    d.line([(x - 1, y_base - height), (x - 1, y_base - 6)], fill=iron_hi)
    # Tête de lanterne gothique
    ly = y_base - height
    d.polygon([(x - 6, ly - 2), (x + 6, ly - 2), (x, ly - 8)], fill=iron_hi)
    d.rectangle([x - 5, ly - 2, x + 5, ly + 8], fill=lantern_col, outline=iron)
    d.rectangle([x - 3, ly, x + 3, ly + 6], fill=(255, 246, 208, 255))


def draw_gothic_stained_window(d: ImageDraw.ImageDraw, x: int, y: int, w: int, h: int, glass_col, accent_col, trim_col, white: bool):
    """Dessine une haute verrière gothique en ogive avec meneaux, rosace et plombs en losanges."""
    stone_outer = (20, 26, 40, 255) if white else (44, 52, 68, 255)
    stone_hi = hue_shift_tone(stone_outer, 1.35, 0.2)
    mid_x = x + w // 2
    arch_y = y + w // 2
    # Encadrement pierre ogival + appui mouluré
    d.chord([x - 4, y - 3, x + w + 4, y + w + 4], 180, 360, fill=stone_outer, outline=stone_hi)
    d.rectangle([x - 4, arch_y, x + w + 4, y + h], fill=stone_outer, outline=stone_hi)
    d.rectangle([x - 7, y + h, x + w + 7, y + h + 5], fill=stone_hi, outline=trim_col)
    # Vitrage coloré
    g_dark = hue_shift_tone(glass_col, 0.72, -0.3)
    g_hi = hue_shift_tone(glass_col, 1.35, 0.35)
    d.chord([x, y, x + w, y + w], 180, 360, fill=g_dark, outline=trim_col, width=2)
    d.rectangle([x, arch_y, x + w, y + h], fill=glass_col, outline=trim_col, width=2)
    # Lueur intérieure du vitrage & losanges de plomb
    d.rectangle([x + 3, arch_y + 4, x + w - 3, y + h - 3], outline=g_hi)
    lead = (28, 34, 52, 255)
    for ly in range(arch_y + 10, y + h - 8, 14):
        d.line([(x + 2, ly), (x + w - 2, ly)], fill=lead)
        for lx in range(x + 8, x + w - 4, 14):
            d.line([(lx, ly - 7), (lx + 6, ly)], fill=lead)
            d.line([(lx + 6, ly), (lx, ly + 7)], fill=lead)
    # Meneaux verticaux + rosace trèfle en tête d'ogive
    d.line([(mid_x, y + 6), (mid_x, y + h)], fill=trim_col, width=2)
    if w >= 44:
        d.line([(x + w // 3, arch_y), (x + w // 3, y + h)], fill=trim_col)
        d.line([(x + (2 * w) // 3, arch_y), (x + (2 * w) // 3, y + h)], fill=trim_col)
    r_y = y + w // 4 + 2
    r_r = max(5, w // 6)
    d.ellipse([mid_x - r_r, r_y - r_r, mid_x + r_r, r_y + r_r], fill=accent_col, outline=trim_col, width=2)


def draw_fluted_column(d: ImageDraw.ImageDraw, x: int, y_top: int, y_bot: int, col_w: int, stone_col, trim_col):
    """Pilier cannelé néo-victorien avec socle, ombre au sol et chapiteau doré."""
    outline = (14, 18, 28, 255)
    hi = hue_shift_tone(stone_col, 1.32, 0.25)
    sh = hue_shift_tone(stone_col, 0.56, -0.35)
    hw = col_w // 2
    # Ombre portée au sol
    d.ellipse([x - hw - 6, y_bot - 4, x + hw + 10, y_bot + 6], fill=(8, 10, 18, 125))
    # Fût + cannelures
    d.rectangle([x - hw, y_top + 10, x + hw, y_bot - 8], fill=stone_col, outline=outline)
    for fx in range(x - hw + 3, x + hw - 1, 4):
        c_f = hi if fx < x else sh
        d.line([(fx, y_top + 12), (fx, y_bot - 9)], fill=c_f)
    # Chapiteau & bagues dorées
    d.polygon([(x - hw - 5, y_top), (x + hw + 5, y_top), (x + hw + 2, y_top + 10), (x - hw - 2, y_top + 10)], fill=hi, outline=trim_col)
    d.line([(x - hw - 2, y_top + 9), (x + hw + 2, y_top + 9)], fill=trim_col, width=2)
    # Socle
    d.rectangle([x - hw - 4, y_bot - 8, x + hw + 4, y_bot], fill=sh, outline=outline)
    d.line([(x - hw - 3, y_bot - 7), (x + hw + 3, y_bot - 7)], fill=trim_col)


def draw_potted_fern(d: ImageDraw.ImageDraw, cx: int, y_base: int, white: bool):
    """Fougère luxueuse en pot sculpté à feuillage en couches ombrées."""
    outline = (14, 18, 22, 255)
    pot_c = (86, 56, 38, 255) if white else (132, 78, 48, 255)
    pot_hi = hue_shift_tone(pot_c, 1.25, 0.2)
    d.ellipse([cx - 14, y_base - 5, cx + 14, y_base + 4], fill=(8, 10, 18, 125))
    d.polygon([(cx - 10, y_base - 18), (cx + 10, y_base - 18), (cx + 7, y_base), (cx - 7, y_base)], fill=pot_c, outline=outline)
    d.rectangle([cx - 12, y_base - 21, cx + 12, y_base - 16], fill=pot_hi, outline=(196, 164, 102, 255))
    greens = [(22, 54, 42, 255), (34, 80, 56, 255), (48, 110, 72, 255), (76, 148, 92, 255)]
    if white:
        greens = [mix_rgba(g, (18, 34, 56, 255), 0.25) for g in greens]
    fronds = [
        (-16, -24, 11, 0), (16, -24, 11, 0),
        (-12, -31, 10, 1), (12, -31, 10, 1),
        (-7, -37, 9, 2), (7, -37, 9, 2), (0, -41, 8, 3)
    ]
    for dx, dy, rad, gi in fronds:
        d.ellipse([cx + dx - rad, y_base + dy - rad // 2 - 2, cx + dx + rad, y_base + dy + rad // 2 + 2], fill=greens[gi], outline=outline)
        d.line([(cx, y_base - 20), (cx + dx, y_base + dy)], fill=greens[min(3, gi + 1)])


def draw_ornate_carpet(d: ImageDraw.ImageDraw, x0: int, y0: int, x1: int, y1: int, main_col, inner_col, gold_col, rng: random.Random):
    """Tapis persan / de cérémonie brodé d'or avec franges, bordure filigrane et rosace centrale."""
    d.rounded_rectangle([x0 - 2, y0 - 2, x1 + 2, y1 + 3], radius=6, fill=(10, 10, 16, 165))
    # Franges gauche/droite
    for fy in range(y0 + 4, y1 - 3, 4):
        d.line([(x0 - 5, fy), (x0, fy)], fill=(224, 208, 174, 255))
        d.line([(x1, fy), (x1 + 5, fy)], fill=(224, 208, 174, 255))
    d.rounded_rectangle([x0, y0, x1, y1], radius=4, fill=main_col, outline=gold_col, width=2)
    d.rounded_rectangle([x0 + 10, y0 + 10, x1 - 10, y1 - 10], radius=3, fill=inner_col, outline=gold_col, width=1)
    # Motifs de broderie sur la bordure
    for bx in range(x0 + 14, x1 - 12, 16):
        d.rectangle([bx, y0 + 4, bx + 4, y0 + 7], fill=gold_col)
        d.rectangle([bx, y1 - 7, bx + 4, y1 - 4], fill=gold_col)
    # Médaillons aux 4 coins
    for mx, my in [(x0 + 18, y0 + 18), (x1 - 18, y0 + 18), (x0 + 18, y1 - 18), (x1 - 18, y1 - 18)]:
        d.polygon([(mx, my - 5), (mx + 5, my), (mx, my + 5), (mx - 5, my)], fill=gold_col)
    # Texture tissée discrète
    for _ in range(180):
        tx = rng.randint(x0 + 14, max(x0 + 15, x1 - 14))
        ty = rng.randint(y0 + 14, max(y0 + 15, y1 - 14))
        d.point([(tx, ty)], fill=hue_shift_tone(inner_col, 1.15 if rng.random() > 0.5 else 0.85))
    # Rosace centrale
    cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
    rw = min((x1 - x0) // 4, 52)
    rh = min((y1 - y0) // 3, 44)
    d.ellipse([cx - rw, cy - rh, cx + rw, cy + rh], outline=gold_col, width=2)
    d.polygon([(cx, cy - rh + 4), (cx + rw - 6, cy), (cx, cy + rh - 4), (cx - rw + 6, cy)], outline=(140, 184, 232, 255))
    d.ellipse([cx - 8, cy - 8, cx + 8, cy + 8], fill=gold_col)


def draw_detailed_gear(d: ImageDraw.ImageDraw, cx: int, cy: int, r_outer: int, r_inner: int, teeth: int, brass_dark, brass_mid, brass_hi, spoke_count: int = 6):
    """Rouage 3D chanfreiné en laiton avec dents trapézoïdales, rayons et rivets."""
    tooth_h = max(6, r_outer // 9)
    for i in range(teeth):
        a0 = math.radians(i * (360.0 / teeth) - 4.0)
        a1 = math.radians(i * (360.0 / teeth) + 4.0)
        pts = [
            (cx + math.cos(a0) * (r_outer - 3), cy + math.sin(a0) * (r_outer - 3)),
            (cx + math.cos(a0 + 0.02) * (r_outer + tooth_h), cy + math.sin(a0 + 0.02) * (r_outer + tooth_h)),
            (cx + math.cos(a1 - 0.02) * (r_outer + tooth_h), cy + math.sin(a1 - 0.02) * (r_outer + tooth_h)),
            (cx + math.cos(a1) * (r_outer - 3), cy + math.sin(a1) * (r_outer - 3)),
        ]
        d.polygon(pts, fill=brass_mid, outline=brass_dark)
    d.ellipse([cx - r_outer, cy - r_outer, cx + r_outer, cy + r_outer], outline=brass_dark, width=10)
    d.ellipse([cx - r_outer + 2, cy - r_outer + 2, cx + r_outer - 2, cy + r_outer - 2], outline=brass_mid, width=6)
    d.arc([cx - r_outer + 2, cy - r_outer + 2, cx + r_outer - 2, cy + r_outer - 2], 195, 330, fill=brass_hi, width=2)
    for s in range(spoke_count):
        sa = math.radians(s * (360.0 / spoke_count))
        d.line([(cx, cy), (cx + math.cos(sa) * (r_outer - 6), cy + math.sin(sa) * (r_outer - 6))], fill=brass_dark, width=6)
        d.line([(cx, cy), (cx + math.cos(sa) * (r_outer - 6), cy + math.sin(sa) * (r_outer - 6))], fill=brass_mid, width=3)
    d.ellipse([cx - r_inner, cy - r_inner, cx + r_inner, cy + r_inner], fill=brass_dark, outline=brass_hi, width=2)
    d.ellipse([cx - 6, cy - 6, cx + 6, cy + 6], fill=brass_hi, outline=brass_dark)


def draw_wrought_balustrade(d: ImageDraw.ImageDraw, x0: int, x1: int, y: int, stone_col, gold_col):
    """Balustrade pierre + fer forgé à volutes."""
    outline = (14, 18, 28, 255)
    hi = hue_shift_tone(stone_col, 1.32, 0.2)
    d.rectangle([x0, y, x1, y + 12], fill=stone_col, outline=outline)
    d.line([(x0, y + 1), (x1, y + 1)], fill=hi)
    d.line([(x0, y + 11), (x1, y + 11)], fill=gold_col)
    for px in range(x0, x1, 20):
        d.rectangle([px + 6, y + 2, px + 14, y + 10], fill=(10, 14, 24, 255))
        d.arc([px + 7, y + 3, px + 13, y + 9], 0, 360, fill=(78, 92, 122, 255))
    for pier_x in range(x0 + 4, x1 - 4, 80):
        d.rectangle([pier_x - 5, y - 3, pier_x + 5, y + 13], fill=hi, outline=gold_col)


def add_puddle_reflections(arr: np.ndarray, y0: int, y1: int, x0: int, x1: int, seed: int, tint_rgb, count: int = 8):
    """Flaques d'eau pixel art nettes à reflets horizontaux ondulés (zéro flou gaussien)."""
    rng = np.random.default_rng(seed)
    h, w, _ = arr.shape
    for _ in range(count):
        px = float(rng.integers(x0 + 28, max(x0 + 29, x1 - 28)))
        py = float(rng.integers(y0 + 14, max(y0 + 15, y1 - 14)))
        rx = float(rng.uniform(12, 26))
        ry = float(rng.uniform(3.5, 6.5))
        ix0, ix1 = max(0, int(px - rx - 4)), min(w, int(px + rx + 5))
        iy0, iy1 = max(0, int(py - ry - 2)), min(h, int(py + ry + 3))
        if ix1 <= ix0 or iy1 <= iy0:
            continue
        yy, xx = np.mgrid[iy0:iy1, ix0:ix1]
        wobble = np.sin(yy * 0.8 + px) * 2.5
        d2 = ((xx - px + wobble) / rx) ** 2 + ((yy - py) / ry) ** 2
        inside = d2 < 1.0
        rim = inside & (d2 > 0.72)
        stripes = inside & ((yy % 2) == 0)
        tint = np.array(tint_rgb, dtype=np.float32)[None, None, :]
        arr[iy0:iy1, ix0:ix1, :3] = np.where(inside[:, :, None], arr[iy0:iy1, ix0:ix1, :3] * 0.74 + tint * 0.14, arr[iy0:iy1, ix0:ix1, :3])
        arr[iy0:iy1, ix0:ix1, :3] = np.where(stripes[:, :, None], np.clip(arr[iy0:iy1, ix0:ix1, :3] + tint * 0.08, 0.0, 1.0), arr[iy0:iy1, ix0:ix1, :3])
        arr[iy0:iy1, ix0:ix1, :3] = np.where(rim[:, :, None], np.clip(arr[iy0:iy1, ix0:ix1, :3] + tint * 0.12, 0.0, 1.0), arr[iy0:iy1, ix0:ix1, :3])


# ---------------------------------------------------------------------------
# GÉNÉRATION DES 6 CARTES 640x360 (_day & _white)
# ---------------------------------------------------------------------------

def generate_studio_maps(force: bool = False):
    rng = random.Random(359)
    specs = ["hub_refuge", "pont_brise", "quartier_ivoire", "quais_brume", "basse_horloge", "quai_13"]

    for mid in specs:
        for mode in ("day", "white"):
            out = PX_DIR / "maps" / f"{mid}_{mode}.png"
            if out.exists() and not force:
                continue
            w, h = 640, 360
            white = (mode == "white")
            arr = np.zeros((h, w, 4), dtype=np.float32)
            arr[:, :, 3] = 1.0

            if mid == "hub_refuge":
                # Ciel crépusculaire / Heure Blanche derrière les hautes verrières
                sky_top = (0.04, 0.07, 0.16) if white else (0.28, 0.40, 0.58)
                sky_bot = (0.11, 0.19, 0.35) if white else (0.58, 0.66, 0.76)
                fill_dither_grad(arr, 0, 128, 0, w, sky_top, sky_bot, 0.04)
                # Parquet chaud en chevrons / lames moulurées (y: 120..360)
                wood_top = (0.13, 0.09, 0.08) if white else (0.24, 0.16, 0.12)
                wood_bot = (0.08, 0.06, 0.07) if white else (0.17, 0.11, 0.09)
                fill_dither_grad(arr, 120, h, 0, w, wood_top, wood_bot, 0.03)
                im = arr_to_im(arr)
                d = ImageDraw.Draw(im)

                # Parquet détaillé en lames alternées avec veinage bois & reflet subtil
                plank_dark = (20, 14, 14, 255) if white else (40, 26, 20, 255)
                plank_hi = (56, 44, 48, 255) if white else (92, 62, 46, 255)
                for y in range(124, h, 10):
                    d.line([(0, y), (w, y)], fill=plank_dark)
                    off = (y // 10) % 2 * 22
                    for x in range(10 + off, w, 44):
                        d.line([(x, y), (x, min(h - 1, y + 9))], fill=plank_dark)
                        if (x + y) % 3 == 0:
                            d.line([(x + 3, y + 2), (x + 22, y + 2)], fill=plank_hi)

                # Mur supérieur & voûte néo-victorienne (y: 0..124)
                wall_c = (22, 27, 42, 255) if white else (46, 38, 36, 255)
                trim_g = (204, 170, 106, 255)
                stone_p = (46, 54, 76, 255) if white else (88, 78, 72, 255)
                d.rectangle([0, 0, w, 124], fill=wall_c)
                d.rectangle([0, 0, w, 14], fill=(14, 16, 26, 255))
                d.rectangle([0, 114, w, 125], fill=(42, 30, 26, 255), outline=trim_g, width=2)

                # Gauche : Hautes bibliothèques sculptées à corniches cintrées + échelle (x: 12..218)
                for bx in (14, 82, 150):
                    d.chord([bx - 2, 10, bx + 64, 34], 180, 360, fill=(58, 36, 26, 255), outline=trim_g)
                    d.rectangle([bx, 20, bx + 62, 116], fill=(38, 24, 19, 255), outline=trim_g)
                    for row_y in range(28, 106, 17):
                        d.rectangle([bx + 4, row_y + 11, bx + 58, row_y + 14], fill=(78, 50, 34, 255))
                        cx = bx + 5
                        while cx < bx + 54:
                            bw = rng.randint(4, 7)
                            bh = rng.randint(9, 12)
                            bcol = rng.choice([(138, 42, 48, 255), (44, 76, 118, 255), (174, 142, 74, 255), (62, 92, 74, 255), (104, 58, 92, 255)])
                            if white:
                                bcol = mix_rgba(bcol, (20, 28, 52, 255), 0.22)
                            d.rectangle([cx, row_y + 11 - bh, cx + bw - 1, row_y + 11], fill=bcol)
                            d.point([(cx + 1, row_y + 12 - bh)], fill=trim_g)
                            cx += bw + 1
                # Échelle de bibliothèque roulante
                d.line([(138, 24), (132, 120)], fill=trim_g, width=2)
                d.line([(148, 24), (144, 120)], fill=trim_g, width=2)
                for ry in range(34, 118, 14):
                    d.line([(133, ry), (145, ry)], fill=(142, 104, 58, 255), width=2)

                # Centre : 3 hautes verrières gothiques en ogive avec plombs + rosaces + piliers cannelés
                for wx in (238, 306, 374):
                    glass_c = (40, 68, 124, 255) if white else (142, 178, 214, 255)
                    rose_c = (94, 162, 224, 255) if white else (238, 206, 134, 255)
                    draw_gothic_stained_window(d, wx, 14, 48, 98, glass_c, rose_c, trim_g, white)
                for col_x in (225, 294, 362, 434):
                    draw_fluted_column(d, col_x, 16, 125, 14, stone_p, trim_g)

                # Droite : Alcôve voûtée du Tramway Fantôme (x: 454..630)
                d.rectangle([454, 14, 632, 118], fill=(14, 20, 34, 255), outline=trim_g, width=2)
                d.chord([462, 18, 624, 72], 180, 360, fill=(20, 30, 52, 255), outline=(110, 140, 186, 255))
                d.rectangle([504, 22, 582, 36], fill=(28, 38, 56, 255), outline=trim_g)
                d.line([(460, 82), (628, 82)], fill=(138, 152, 176, 255), width=2)
                d.line([(460, 96), (628, 96)], fill=(138, 152, 176, 255), width=2)
                for tx in range(470, 626, 14):
                    d.line([(tx, 78), (tx, 100)], fill=(78, 56, 40, 255), width=2)

                # Grand tapis de cérémonie bordeaux & or richement brodé (zone praticable)
                rug = (76, 22, 42, 255) if white else (112, 34, 54, 255)
                rug_in = (52, 18, 34, 255) if white else (84, 24, 42, 255)
                draw_ornate_carpet(d, 142, 166, 498, 324, rug, rug_in, trim_g, rng)

                # Fougères luxuriantes en pot & réverbères dorés intérieurs
                for px, py in [(34, 144), (608, 144), (34, 320), (608, 320)]:
                    draw_potted_fern(d, px, py, white)
                for lx in (224, 444):
                    draw_lantern_post(d, lx, 126, 46, (255, 212, 122, 255))

                arr = im_to_arr(im)
                fnoise = fbm_noise(h, w, 101 + (1 if white else 0), (10, 24, 56))
                apply_region_noise(arr, 124, h, 0, w, fnoise, 0.055)
                add_ao_band(arr, 124, 148, 0, w, 0.44)
                add_ao_band(arr, 322, 338, 142, 498, 0.36)
                for idx_w, wx in enumerate((262, 330, 398)):
                    beam_c = (0.44 + 0.14 * (idx_w == 1), 0.70, 1.0) if white else (1.0, 0.88, 0.60)
                    add_beam(arr, wx, 34, wx - 18, 290, 34, 96, beam_c, 0.24 if white else 0.30)
                    add_glow(arr, wx - 10, 148, 28, 15, (0.48, 0.72, 1.0) if idx_w != 1 else (0.98, 0.80, 0.46), 0.28)
                for lx in (224, 444, 112, 544):
                    add_glow(arr, lx, 84, 52, 40, (1.0, 0.74, 0.36), 0.42)
                if white:
                    add_crystal_rain(arr, 101, 56)
                apply_relief_lighting(
                    arr,
                    [
                        (224, 84, 95, (1.0, 0.76, 0.42), 0.36),
                        (444, 84, 95, (1.0, 0.76, 0.42), 0.36),
                        (330, 74, 130, (0.58, 0.80, 1.0) if white else (1.0, 0.88, 0.60), 0.34),
                        (535, 68, 95, (0.55, 0.85, 1.0), 0.28 if white else 0.14),
                    ],
                    ambient_rgb=(0.80, 0.84, 0.94) if white else (0.94, 0.92, 0.88),
                    bump_strength=2.5,
                    spec_strength=0.22,
                )
                add_vignette(arr, 0.26)

            elif mid == "pont_brise":
                # Ciel nocturne / crépusculaire stratifié par FBM + estuaire reflétant les réverbères
                fill_dither_grad(arr, 0, 86, 0, w, (0.03, 0.06, 0.14) if white else (0.16, 0.24, 0.42), (0.10, 0.18, 0.35) if white else (0.46, 0.52, 0.66), 0.04)
                sky_n = fbm_noise(h, w, 301, (16, 40, 84))
                apply_region_noise(arr, 0, 86, 0, w, sky_n, 0.08)
                add_water_surface(arr, 256, h, 0, w, (0.02, 0.06, 0.14), (0.05, 0.12, 0.23), [90, 210, 430, 550], (0.58, 0.86, 1.0) if white else (1.0, 0.76, 0.40), 302, white)
                im = arr_to_im(arr)
                d = ImageDraw.Draw(im)

                # Panorama lointain de Val-d'Orphée (flèches, mansardes éclairées, dôme nervuré)
                far_s = (14, 20, 36, 255) if white else (38, 46, 68, 255)
                gold = (204, 172, 106, 255)
                for bx, by, bw in [(24, 34, 46), (82, 22, 54), (154, 40, 48), (454, 26, 60), (534, 36, 52), (596, 18, 40)]:
                    d.rectangle([bx, by, bx + bw, 80], fill=far_s)
                    d.polygon([(bx - 2, by), (bx + bw // 2, by - 16), (bx + bw + 2, by)], fill=far_s)
                    for wy in range(by + 10, 68, 12):
                        for wx in range(bx + 8, bx + bw - 8, 12):
                            if (wx + wy) % 3 == 0:
                                d.rectangle([wx, wy, wx + 4, wy + 6], fill=(232, 186, 98, 255))
                # Dôme de la Grande Verrière à l'horizon
                d.chord([248, 10, 392, 92], 180, 360, fill=(22, 36, 68, 255), outline=(140, 172, 218, 255), width=2)
                for rx in (276, 300, 320, 340, 364):
                    d.arc([min(320, rx) - 10, 12, max(320, rx) + 10, 90], 180, 360, fill=(110, 142, 186, 255))

                # Tablier de pierre humide (y: 80..256)
                stone = hex_rgba("#243146") if white else hex_rgba("#465572")
                draw_stone_tiles(d, 0, 82, w, 256, stone, rng, step_y=15, step_x=30)

                # Faille suspendue de verre trempé au centre (x: 248..392) : câbles porteurs, verre brisé, abysse étoilé
                glass_base = (30, 60, 100, 255) if white else (78, 124, 172, 255)
                d.polygon([(264, 82), (378, 82), (358, 256), (246, 256)], fill=glass_base, outline=(204, 232, 255, 255))
                for gx in range(260, 370, 18):
                    d.line([(gx, 84), (gx - 14, 254)], fill=(142, 204, 248, 255))
                for gy in range(96, 250, 22):
                    d.line([(252, gy), (370, gy)], fill=(110, 176, 232, 255))
                # Fissures lumineuses d'éclat mnésique
                d.line([(292, 104), (334, 168), (304, 228)], fill=(255, 248, 215, 255), width=2)
                d.line([(334, 168), (356, 152)], fill=(182, 242, 255, 255), width=2)
                # Câbles métalliques de suspension haut/bas
                d.line([(160, 74), (264, 82), (320, 92), (378, 82), (480, 74)], fill=(186, 200, 224, 255), width=2)
                d.line([(160, 250), (246, 252), (304, 244), (358, 252), (480, 250)], fill=(186, 200, 224, 255), width=2)

                # Balustrades pierre & fer forgé haut et bas
                draw_wrought_balustrade(d, 0, w, 72, (30, 38, 56, 255), gold)
                draw_wrought_balustrade(d, 0, w, 246, (30, 38, 56, 255), gold)

                for lx in (90, 210, 430, 550):
                    draw_lantern_post(d, lx, 82, 44, (255, 214, 126, 255))

                arr = im_to_arr(im)
                fnoise = fbm_noise(h, w, 303, (12, 30, 64))
                apply_region_noise(arr, 82, 246, 0, w, fnoise, 0.065)
                add_puddle_reflections(arr, 90, 240, 24, 240, 304, (0.58, 0.84, 1.0), 5)
                add_puddle_reflections(arr, 90, 240, 390, 616, 305, (0.58, 0.84, 1.0), 5)
                add_ao_band(arr, 84, 102, 0, w, 0.40)
                add_ao_band(arr, 234, 246, 0, w, 0.36, reverse=True)
                for lx in (90, 210, 430, 550):
                    add_glow(arr, lx, 44, 58, 46, (1.0, 0.74, 0.36), 0.46)
                add_glow(arr, 314, 168, 84, 72, (0.48, 0.88, 1.0), 0.38 if white else 0.22)
                add_crystal_rain(arr, 303, 98 if white else 30)
                apply_relief_lighting(
                    arr,
                    [
                        (90, 44, 90, (1.0, 0.76, 0.40), 0.36),
                        (210, 44, 90, (1.0, 0.76, 0.40), 0.36),
                        (430, 44, 90, (1.0, 0.76, 0.40), 0.36),
                        (550, 44, 90, (1.0, 0.76, 0.40), 0.36),
                        (314, 168, 125, (0.48, 0.90, 1.0), 0.40 if white else 0.20),
                    ],
                    ambient_rgb=(0.76, 0.82, 0.96) if white else (0.92, 0.92, 0.90),
                    bump_strength=2.8,
                    spec_strength=0.26,
                )
                add_vignette(arr, 0.28)

            elif mid == "quartier_ivoire":
                # Salon néo-haussmannien du Pavillon Valserose : lambris dorés, 5 miroirs kintsugi & damier marbre
                fill_dither_grad(arr, 0, 114, 0, w, (0.08, 0.05, 0.12) if white else (0.20, 0.14, 0.22), (0.14, 0.09, 0.18) if white else (0.28, 0.20, 0.30), 0.03)
                fill_dither_grad(arr, 114, h, 0, w, (0.14, 0.12, 0.19) if white else (0.26, 0.24, 0.31), (0.09, 0.08, 0.13) if white else (0.19, 0.17, 0.23), 0.03)
                im = arr_to_im(arr)
                d = ImageDraw.Draw(im)

                # Damier marbre ivoire/onyx avec reflets et joints dorés
                tile_w, tile_h = 32, 20
                ivory = (168, 160, 182, 255) if white else (222, 212, 202, 255)
                slate = (34, 32, 48, 255) if white else (58, 52, 68, 255)
                gold = (218, 182, 110, 255)
                for r_i, y in enumerate(range(114, h, tile_h)):
                    for c_i, x in enumerate(range(0, w, tile_w)):
                        col = ivory if (r_i + c_i) % 2 == 0 else slate
                        col = hue_shift_tone(col, 0.94 + rng.random() * 0.10)
                        d.rectangle([x, y, x + tile_w - 1, y + tile_h - 1], fill=col, outline=(26, 24, 34, 255))
                        d.line([(x + 2, y + 2), (x + tile_w - 4, y + 2)], fill=hue_shift_tone(col, 1.15, 0.2))

                # Tapis cramoisi brodé d'or au centre + socles d'enchères & plantes
                carm = (86, 18, 48, 255) if white else (124, 24, 60, 255)
                draw_ornate_carpet(d, 232, 118, 408, h - 10, carm, (60, 14, 36, 255), gold, rng)

                # Lambris de boiserie et 5 Grands Miroirs rococo fêlés + pilastres cannelés
                d.rectangle([0, 106, w, 116], fill=(44, 26, 36, 255), outline=gold, width=2)
                for mx in (56, 176, 296, 416, 536):
                    mcol = (88, 76, 132, 255) if white else (158, 148, 192, 255)
                    d.chord([mx - 3, 10, mx + 55, 52], 180, 360, fill=(68, 48, 44, 255), outline=gold, width=2)
                    d.chord([mx, 14, mx + 52, 50], 180, 360, fill=mcol, outline=gold, width=2)
                    d.rectangle([mx, 32, mx + 52, 106], fill=mcol, outline=gold, width=2)
                    d.rectangle([mx + 4, 36, mx + 48, 102], outline=hue_shift_tone(mcol, 1.32, 0.3))
                    # Fêlures kintsugi dorées
                    d.line([(mx + 10, 38), (mx + 29, 66), (mx + 18, 96)], fill=(252, 234, 184, 255), width=2)
                    d.line([(mx + 29, 66), (mx + 45, 79)], fill=(252, 234, 184, 255), width=1)
                for cx_p in (24, 140, 260, 380, 500, 616):
                    draw_fluted_column(d, cx_p, 12, 114, 14, (64, 52, 74, 255) if white else (118, 102, 124, 255), gold)

                # Candélabres dorés aux flancs du tapis
                for cbx in (212, 428):
                    d.rectangle([cbx - 2, 120, cbx + 2, 152], fill=gold)
                    d.ellipse([cbx - 7, 115, cbx + 7, 123], fill=(255, 240, 178, 255), outline=gold)

                arr = im_to_arr(im)
                fnoise = fbm_noise(h, w, 404, (14, 32, 64))
                apply_region_noise(arr, 116, h, 0, w, fnoise, 0.055)
                add_ao_band(arr, 116, 138, 0, w, 0.40)
                for mx in (82, 202, 322, 442, 562):
                    add_beam(arr, mx, 42, mx, 256, 26, 62, (0.86, 0.72, 1.0) if white else (1.0, 0.88, 0.70), 0.19)
                    add_glow(arr, mx, 62, 42, 36, (0.90, 0.74, 1.0), 0.28)
                for cbx in (212, 428):
                    add_glow(arr, cbx, 118, 36, 28, (1.0, 0.82, 0.45), 0.42)
                if white:
                    add_crystal_rain(arr, 404, 56)
                apply_relief_lighting(
                    arr,
                    [
                        (212, 118, 95, (1.0, 0.82, 0.46), 0.38),
                        (428, 118, 95, (1.0, 0.82, 0.46), 0.38),
                        (322, 68, 120, (0.86, 0.72, 1.0) if white else (1.0, 0.90, 0.72), 0.28),
                    ],
                    ambient_rgb=(0.80, 0.80, 0.94) if white else (0.95, 0.92, 0.90),
                    bump_strength=2.5,
                    spec_strength=0.28,
                )
                add_vignette(arr, 0.25)

            elif mid == "quais_brume":
                # Port de Val-d'Orphée noyé dans la brume : grues, navire fantôme, Entrepôt 9-B & docks
                fill_dither_grad(arr, 0, 90, 0, w, (0.04, 0.08, 0.14) if white else (0.16, 0.24, 0.32), (0.09, 0.17, 0.25) if white else (0.36, 0.44, 0.52), 0.05)
                fog_n = fbm_noise(h, w, 501, (18, 42, 88))
                apply_region_noise(arr, 0, 90, 0, w, fog_n, 0.09)
                add_water_surface(arr, 246, h, 0, w, (0.02, 0.06, 0.11), (0.05, 0.12, 0.20), [96, 250, 410, 560], (1.0, 0.74, 0.32), 505, white)
                im = arr_to_im(arr)
                d = ImageDraw.Draw(im)

                # Silhouettes portuaire lointaine : grues à treillis & mâts d'un cargo fantôme
                ship_c = (18, 28, 42, 255) if white else (44, 58, 76, 255)
                # Coque de cargo + cheminée dans la brume (haut centre)
                d.polygon([(205, 68), (370, 68), (354, 86), (220, 86)], fill=ship_c)
                d.rectangle([258, 46, 318, 68], fill=ship_c)
                d.rectangle([280, 26, 294, 48], fill=(28, 36, 52, 255))
                d.line([(236, 22), (236, 68)], fill=(64, 84, 110, 255), width=2)
                d.line([(338, 22), (338, 68)], fill=(64, 84, 110, 255), width=2)
                d.line([(236, 26), (338, 38)], fill=(64, 84, 110, 255), width=1)
                # Grue portuaire gauche
                d.line([(162, 86), (178, 12)], fill=ship_c, width=3)
                d.line([(178, 12), (232, 32)], fill=ship_c, width=2)

                # Planches de chêne vieillies & boulonnées (y: 84..248)
                plank_base = (48, 38, 32, 255) if white else (78, 60, 48, 255)
                for py in range(84, 248, 10):
                    col = hue_shift_tone(plank_base, 0.88 + rng.random() * 0.22)
                    d.rectangle([0, py, w, py + 9], fill=col, outline=(22, 18, 16, 255))
                    for nx in range(24 + (py % 3) * 18, w, 64):
                        d.point([(nx, py + 3), (nx, py + 6)], fill=(18, 16, 18, 255))
                        d.line([(nx + 4, py), (nx + 4, py + 9)], fill=(22, 18, 16, 255))

                # Entrepôt 9-B détaillé (tôle ondulée, charpente & verrière cyan industrielle)
                d.rectangle([442, 10, 628, 96], fill=(24, 34, 48, 255), outline=(92, 178, 212, 255), width=2)
                for rx in range(446, 626, 12):
                    d.line([(rx, 12), (rx, 94)], fill=(32, 46, 64, 255))
                d.rectangle([490, 36, 584, 96], fill=(12, 24, 38, 255), outline=(126, 226, 248, 255), width=2)
                for wx in range(498, 580, 18):
                    d.line([(wx, 38), (wx, 94)], fill=(78, 152, 184, 255))
                # Caisses cerclées de fer + tonneaux & bittes d'amarrage
                for cx_x in (20, 74, 128):
                    d.rectangle([cx_x, 44, cx_x + 42, 90], fill=(72, 48, 30, 255), outline=(22, 18, 14, 255), width=2)
                    d.line([(cx_x + 2, cy) for cy in (46, 88)], fill=(46, 32, 20, 255))
                    d.line([(cx_x, 44), (cx_x + 42, 90)], fill=(48, 32, 20, 255), width=2)
                    d.line([(cx_x + 42, 44), (cx_x, 90)], fill=(48, 32, 20, 255), width=2)
                    d.rectangle([cx_x + 3, 47, cx_x + 39, 87], outline=(108, 86, 62, 255))

                # Bittes d'amarrage & pilotis moussus dans l'eau
                for px in (48, 178, 320, 462, 594):
                    d.rectangle([px - 5, 232, px + 5, 246], fill=(44, 48, 56, 255), outline=(14, 16, 20, 255))
                    d.rectangle([px - 6, 240, px + 6, 288], fill=(34, 24, 18, 255), outline=(14, 12, 12, 255))
                for lx in (96, 250, 410):
                    draw_lantern_post(d, lx, 88, 44, (255, 196, 98, 255))

                arr = im_to_arr(im)
                fnoise = fbm_noise(h, w, 606, (10, 26, 56))
                apply_region_noise(arr, 84, 248, 0, w, fnoise, 0.07)
                add_puddle_reflections(arr, 110, 230, 30, 610, 608, (0.48, 0.78, 0.94), 7)
                add_ao_band(arr, 84, 102, 0, w, 0.42)
                for lx in (96, 250, 410):
                    add_glow(arr, lx, 48, 56, 44, (1.0, 0.68, 0.28), 0.46)
                add_glow(arr, 538, 68, 84, 58, (0.38, 0.90, 1.0), 0.45)
                add_crystal_rain(arr, 606, 95 if white else 30)
                apply_relief_lighting(
                    arr,
                    [
                        (96, 48, 90, (1.0, 0.70, 0.32), 0.36),
                        (250, 48, 90, (1.0, 0.70, 0.32), 0.36),
                        (410, 48, 90, (1.0, 0.70, 0.32), 0.36),
                        (538, 68, 115, (0.42, 0.90, 1.0), 0.38),
                    ],
                    ambient_rgb=(0.78, 0.83, 0.94) if white else (0.92, 0.92, 0.90),
                    bump_strength=2.7,
                    spec_strength=0.22,
                )
                add_vignette(arr, 0.30)

            elif mid == "basse_horloge":
                # Observatoire octogonal du Méridien Zéro : arches laiton + rouages 3D chanfreinés sous verre fumé
                fill_dither_grad(arr, 0, 96, 0, w, (0.04, 0.08, 0.14) if white else (0.12, 0.16, 0.24), (0.08, 0.14, 0.22), 0.03)
                fill_dither_grad(arr, 96, h, 0, w, (0.05, 0.10, 0.18), (0.03, 0.06, 0.12), 0.03)
                im = arr_to_im(arr)
                d = ImageDraw.Draw(im)

                # Conduits de laiton & grille méridienne cyan sous le plancher de verre
                brass_dark = (72, 52, 26, 255)
                brass_mid = (148, 114, 54, 255)
                brass_hi = (218, 178, 96, 255)
                cyan = (92, 228, 234, 255)
                d.line([(0, 148), (w, 148)], fill=brass_dark, width=6)
                d.line([(0, 282), (w, 282)], fill=brass_dark, width=6)
                for gx in range(40, w, 80):
                    d.line([(gx, 92), (gx, h)], fill=(18, 42, 64, 255), width=1)

                # 3 grands rouages 3D chanfreinés engrenés
                draw_detailed_gear(d, 138, 215, 72, 22, 18, brass_dark, brass_mid, brass_hi, 6)
                draw_detailed_gear(d, 502, 215, 76, 24, 18, brass_dark, brass_mid, brass_hi, 6)
                draw_detailed_gear(d, 320, 215, 114, 36, 24, brass_dark, brass_mid, brass_hi, 8)

                # Grand cadran central de l'Observatoire (03h59) + chiffres romains stylisés
                d.ellipse([236, 131, 404, 299], fill=(12, 22, 38, 255), outline=brass_hi, width=3)
                d.ellipse([252, 147, 388, 283], outline=cyan, width=2)
                for hr in range(12):
                    ra = math.radians(hr * 30.0 - 90.0)
                    d.line([(320 + math.cos(ra) * 70, 215 + math.sin(ra) * 70),
                            (320 + math.cos(ra) * 80, 215 + math.sin(ra) * 80)], fill=brass_hi, width=3 if hr % 3 == 0 else 2)
                d.line([(320, 215), (368, 226)], fill=brass_hi, width=4)
                d.line([(320, 215), (313, 142)], fill=(242, 252, 255, 255), width=2)
                d.line([(20, 215), (236, 215)], fill=cyan, width=2)
                d.line([(404, 215), (620, 215)], fill=cyan, width=2)

                # Galerie supérieure cintrée + colonnes de laiton
                d.rectangle([0, 0, w, 92], fill=(20, 24, 38, 255))
                d.rectangle([0, 84, w, 94], fill=brass_mid, outline=brass_hi)
                for ax in range(28, w - 40, 108):
                    draw_gothic_stained_window(d, ax, 10, 60, 74, (22, 54, 78, 255), cyan, brass_hi, white)

                arr = im_to_arr(im)
                fnoise = fbm_noise(h, w, 707, (12, 30, 64))
                apply_region_noise(arr, 94, h, 0, w, fnoise, 0.055)
                add_ao_band(arr, 94, 118, 0, w, 0.44)
                add_glow(arr, 320, 215, 122, 98, (0.36, 0.88, 0.94), 0.36)
                add_glow(arr, 320, 215, 52, 46, (1.0, 0.85, 0.45), 0.40)
                for ax in range(58, w - 20, 108):
                    add_glow(arr, ax, 48, 44, 34, (0.40, 0.88, 0.96), 0.30)
                if white:
                    add_crystal_rain(arr, 707, 52, tint=(0.55, 0.95, 1.0))
                apply_relief_lighting(
                    arr,
                    [
                        (320, 215, 165, (0.40, 0.90, 0.96), 0.42),
                        (138, 215, 100, (1.0, 0.84, 0.44), 0.28),
                        (502, 215, 100, (1.0, 0.84, 0.44), 0.28),
                    ],
                    ambient_rgb=(0.78, 0.84, 0.95) if white else (0.90, 0.90, 0.94),
                    bump_strength=3.0,
                    spec_strength=0.32,
                )
                add_vignette(arr, 0.28)

            elif mid == "quai_13":
                # Gare souterraine inondée de 1924 : verrière métallique en arceaux, double voie ferrée & miroir étoilé
                fill_dither_grad(arr, 0, 86, 0, w, (0.03, 0.04, 0.11), (0.08, 0.12, 0.24), 0.04)
                add_water_surface(arr, 246, h, 0, w, (0.02, 0.04, 0.10), (0.05, 0.09, 0.20), [120, 320, 520], (0.98, 0.84, 0.56), 909, True)
                im = arr_to_im(arr)
                d = ImageDraw.Draw(im)

                # Quai de pierre 1924 fissuré (y: 84..246)
                stone = (34, 42, 62, 255) if white else (52, 60, 80, 255)
                draw_stone_tiles(d, 0, 84, w, 246, stone, rng, step_y=16, step_x=32)

                # Verrière ferroviaire cintrée & piliers cannelés de fonte (y: 0..84)
                gold = (212, 178, 114, 255)
                iron = (34, 42, 60, 255)
                d.rectangle([0, 76, w, 86], fill=(20, 22, 34, 255), outline=gold)
                for ax in range(20, w - 20, 120):
                    d.chord([ax, 8, ax + 96, 68], 180, 360, fill=(14, 22, 42, 255), outline=(124, 152, 204, 255), width=2)
                    d.line([(ax + 48, 8), (ax + 48, 42)], fill=gold)
                    d.line([(ax + 16, 20), (ax + 80, 40)], fill=(78, 102, 144, 255))
                    d.line([(ax + 80, 20), (ax + 16, 40)], fill=(78, 102, 144, 255))
                    d.rectangle([ax - 3, 38, ax + 3, 84], fill=iron, outline=(90, 108, 140, 255))
                    d.rectangle([ax - 5, 76, ax + 5, 85], fill=(56, 66, 92, 255), outline=gold)

                # Double voie ferrée 1924 sur traverses en chêne et éclisses boulonnées
                for rx in range(8, w, 20):
                    d.rectangle([rx, 144, rx + 7, 190], fill=(64, 44, 34, 255), outline=(22, 18, 16, 255))
                for ry in (150, 180):
                    d.rectangle([0, ry, w, ry + 4], fill=(142, 156, 178, 255), outline=(28, 34, 46, 255))
                    d.line([(0, ry + 1), (w, ry + 1)], fill=(226, 236, 250, 255))

                # Pendule suspendue de gare 1924 figée à 03h59 + banc de gare ouvragé en fer forgé
                d.ellipse([306, 14, 334, 42], fill=(238, 234, 218, 255), outline=gold, width=2)
                d.line([(320, 28), (329, 30)], fill=(20, 24, 36, 255), width=2)
                d.line([(320, 28), (319, 18)], fill=(20, 24, 36, 255), width=2)
                # Bancs 1924 ancrés au quai (gauche et droite, avec ombres portées et barreaux fer forgé)
                for bx in (176, 422):
                    d.ellipse([bx - 2, 102, bx + 54, 110], fill=(8, 10, 18, 145))
                    d.rectangle([bx, 88, bx + 52, 95], fill=(52, 36, 30, 255), outline=gold)
                    d.line([(bx + 2, 91), (bx + 50, 91)], fill=(96, 68, 50, 255))
                    d.rectangle([bx, 96, bx + 52, 101], fill=(38, 26, 24, 255), outline=(20, 18, 22, 255))
                    d.line([(bx + 4, 95), (bx + 4, 106)], fill=iron, width=2)
                    d.line([(bx + 48, 95), (bx + 48, 106)], fill=iron, width=2)

                for lx in (120, 320, 520):
                    draw_lantern_post(d, lx, 84, 44, (255, 220, 148, 255))

                # Croissant de lune inversé cristallin dans le bassin inférieur
                d.ellipse([416, 286, 446, 316], fill=(224, 238, 255, 230))
                d.ellipse([424, 282, 452, 310], fill=(10, 18, 38, 255))

                # Pétales dorés kintsugi dérivant sur les rails et l'eau
                for _ in range(48):
                    px = rng.randint(20, w - 20)
                    py = rng.randint(96, h - 18)
                    d.rectangle([px, py, px + 2, py + 1], fill=(242, 208, 126, 255))

                arr = im_to_arr(im)
                fnoise = fbm_noise(h, w, 1313, (10, 26, 58))
                apply_region_noise(arr, 84, 246, 0, w, fnoise, 0.07)
                add_puddle_reflections(arr, 96, 236, 24, 616, 1314, (0.62, 0.82, 1.0), 6)
                add_ao_band(arr, 84, 104, 0, w, 0.44)
                add_ao_band(arr, 190, 206, 0, w, 0.36)
                add_glow(arr, 430, 302, 34, 24, (0.85, 0.92, 1.0), 0.62)
                for lx in (120, 320, 520):
                    add_glow(arr, lx, 46, 58, 44, (1.0, 0.80, 0.44), 0.44)
                add_crystal_rain(arr, 1313, 105 if white else 35, tint=(0.72, 0.88, 1.0))
                apply_relief_lighting(
                    arr,
                    [
                        (120, 46, 105, (1.0, 0.82, 0.48), 0.38),
                        (320, 46, 115, (1.0, 0.82, 0.48), 0.40),
                        (520, 46, 105, (1.0, 0.82, 0.48), 0.38),
                        (430, 302, 85, (0.72, 0.88, 1.0), 0.32),
                    ],
                    ambient_rgb=(0.78, 0.82, 0.96) if white else (0.90, 0.90, 0.94),
                    bump_strength=2.9,
                    spec_strength=0.28,
                )
                add_vignette(arr, 0.30)

            arr_to_im(arr).save(out, optimize=True)
    print("6 Cartes Studio 640x360 (_day & _white) générées.")


# ---------------------------------------------------------------------------
# 2 FONDS CINÉMATIQUES UI (1280x720) : title_bg.png & gacha_bg.png
# ---------------------------------------------------------------------------

def generate_studio_ui_bgs(force: bool = False):
    # 1. title_bg.png (1280x720) — Panorama Gothique Néo-Victorien Val-d'Orphée 03h59
    out_t = PX_DIR / "ui" / "title_bg.png"
    if not out_t.exists() or force:
        w, h = 1280, 720
        arr = np.zeros((h, w, 4), dtype=np.float32)
        arr[:, :, 3] = 1.0
        fill_dither_grad(arr, 0, 470, 0, w, (0.03, 0.05, 0.12), (0.10, 0.16, 0.30), 0.03)
        # Nuages nocturnes stratifiés par FBM
        sky_noise = fbm_noise(h, w, 4242, (24, 56, 128))
        apply_region_noise(arr, 35, 360, 0, w, sky_noise, 0.10)
        add_water_surface(arr, 470, h, 0, w, (0.02, 0.05, 0.12), (0.05, 0.11, 0.22), [520, 760, 960, 1140], (1.0, 0.78, 0.40), 777, True)
        im = arr_to_im(arr)
        d = ImageDraw.Draw(im)

        # Lune & ciel étoilé
        rng_s = random.Random(2026)
        for _ in range(95):
            sx, sy = rng_s.randint(40, w - 30), rng_s.randint(20, 320)
            d.point([(sx, sy)], fill=(235, 245, 255, 255))
        d.ellipse([980, 76, 1054, 150], fill=(235, 244, 255, 255))
        d.ellipse([1000, 68, 1070, 138], fill=(12, 20, 44, 255))

        # Skyline gothique en 2 plans (arches, toits mansardés, flèches & dôme à nervures)
        far_sil = (10, 16, 30, 255)
        for bx, by, bw in [(360, 250, 70), (470, 205, 84), (720, 235, 96), (1055, 210, 110)]:
            d.rectangle([bx, by, bx + bw, 468], fill=far_sil)
            d.polygon([(bx - 4, by), (bx + bw // 2, by - 46), (bx + bw + 4, by)], fill=far_sil)

        sil = (15, 22, 38, 255)
        sil_hi = (42, 58, 92, 255)
        gold = (196, 166, 102, 255)
        buildings = [(410, 295, 92), (510, 245, 114), (636, 312, 126), (1105, 268, 146)]
        for bx, by, bw in buildings:
            d.rectangle([bx, by, bx + bw, 470], fill=sil, outline=sil_hi)
            # Toit mansardé + lucarne
            d.polygon([(bx - 4, by), (bx + 12, by - 26), (bx + bw - 12, by - 26), (bx + bw + 4, by)], fill=(22, 30, 52, 255), outline=sil_hi)
            d.line([(bx + bw // 2, by - 26), (bx + bw // 2, by - 48)], fill=gold, width=2)
            for wy in range(by + 24, 438, 32):
                for wx in range(bx + 16, bx + bw - 18, 24):
                    if (wx + wy) % 4 == 0:
                        d.chord([wx, wy - 4, wx + 8, wy + 4], 180, 360, fill=(238, 192, 108, 255))
                        d.rectangle([wx, wy, wx + 8, wy + 13], fill=(238, 192, 108, 255))

        # Grande Verrière : dôme néo-victorien à nervures + rosace centrale
        d.chord([806, 158, 1074, 398], 180, 360, fill=(24, 48, 86, 255), outline=gold, width=3)
        for rib_x in (848, 892, 940, 988, 1032):
            d.arc([min(940, rib_x) - 18, 162, max(940, rib_x) + 18, 396], 180, 360, fill=gold, width=1)
        d.rectangle([798, 278, 1082, 470], fill=sil, outline=gold, width=2)
        for wx in (824, 886, 948, 1010):
            d.chord([wx, 294, wx + 44, 336], 180, 360, fill=(38, 72, 126, 255), outline=gold, width=2)
            d.rectangle([wx, 314, wx + 44, 424], fill=(38, 72, 126, 255), outline=gold, width=2)

        # Pont en arche traversant le fleuve
        d.rectangle([410, 426, w, 470], fill=(22, 28, 44, 255), outline=(140, 124, 86, 255))
        for ax in range(470, w - 70, 156):
            d.chord([ax, 438, ax + 112, 502], 180, 360, fill=(6, 12, 26, 255), outline=(74, 90, 122, 255), width=2)
            draw_lantern_post(d, ax + 56, 426, 38, (255, 214, 132, 255))

        arr = im_to_arr(im)
        add_glow(arr, 940, 265, 190, 145, (0.45, 0.78, 1.0), 0.36)
        add_glow(arr, 940, 365, 110, 82, (1.0, 0.78, 0.38), 0.30)
        for lx in (526, 682, 838, 994, 1150):
            add_glow(arr, lx, 392, 48, 40, (1.0, 0.72, 0.34), 0.38)
        add_crystal_rain(arr, 888, 140, tint=(0.72, 0.90, 1.0))
        yy, xx = np.mgrid[0:h, 0:w]
        left_dim = np.clip(1.0 - np.exp(-((xx - 120.0) / 480.0) ** 2) * 0.45, 0.55, 1.0)[:, :, None]
        arr[:, :, :3] *= left_dim
        add_vignette(arr, 0.35)
        arr_to_im(arr).save(out_t, optimize=True)

    # 2. gacha_bg.png (1280x720) — Sanctuaire Céleste de Résonance 03h59
    out_g = PX_DIR / "ui" / "gacha_bg.png"
    if not out_g.exists() or force:
        w, h = 1280, 720
        arr = np.zeros((h, w, 4), dtype=np.float32)
        arr[:, :, 3] = 1.0
        fill_dither_grad(arr, 0, 520, 0, w, (0.03, 0.04, 0.10), (0.08, 0.13, 0.25), 0.035)
        add_water_surface(arr, 520, h, 0, w, (0.02, 0.04, 0.09), (0.05, 0.10, 0.21), [460, 640, 820], (0.58, 0.86, 1.0), 359, True)
        im = arr_to_im(arr)
        d = ImageDraw.Draw(im)

        cx, cy = 640, 310
        gold = (212, 178, 108, 255)
        cyan = (92, 225, 230, 255)
        for rad, col, wd in [(260, (68, 92, 142, 255), 2), (218, gold, 3), (176, cyan, 2), (112, gold, 2)]:
            d.ellipse([cx - rad, cy - rad, cx + rad, cy + rad], outline=col, width=wd)
        for a in range(0, 360, 30):
            r0 = math.radians(a)
            d.line([(cx + math.cos(r0) * 185, cy + math.sin(r0) * 185),
                    (cx + math.cos(r0) * 218, cy + math.sin(r0) * 218)], fill=gold, width=3 if a % 90 == 0 else 1)
        # Éclats géométriques fracturés en orbite
        rng = random.Random(359)
        for a in range(0, 360, 18):
            r0 = math.radians(a)
            dist = 232 + (a % 3) * 24
            sx, sy = int(cx + math.cos(r0) * dist), int(cy + math.sin(r0) * dist * 0.85)
            d.polygon([(sx, sy - 9), (sx + 6, sy), (sx, sy + 9), (sx - 6, sy)], fill=gold if a % 36 == 0 else cyan)

        # Étoiles célestes
        for _ in range(120):
            sx, sy = rng.randint(20, w - 20), rng.randint(15, 500)
            d.point([(sx, sy)], fill=(235, 245, 255, 255) if rng.random() > 0.3 else (255, 228, 156, 255))

        arr = im_to_arr(im)
        add_beam(arr, 640, 0, 640, 560, 90, 290, (0.45, 0.82, 1.0), 0.16)
        add_glow(arr, cx, cy, 240, 190, (0.36, 0.68, 0.98), 0.34)
        add_glow(arr, cx, cy, 110, 95, (1.0, 0.85, 0.45), 0.25)
        add_vignette(arr, 0.34)
        arr_to_im(arr).save(out_g, optimize=True)
    print("Fonds cinématiques UI 1280x720 (title_bg & gacha_bg) générés.")


# ---------------------------------------------------------------------------
# 24 CHIBIS STUDIO 64x64/frame (384x448, 6 cols x 7 rows)
# ---------------------------------------------------------------------------

CHAR_SPECS = {
    "seraphine": {"coat": "#1D2640", "trim": "#F4EFE6", "accent": "#D9B66C", "hair": "#C8D4E6", "style": "long", "skin": "#F2DDD0", "eye": "#7D74A8", "weapon": "rapier", "extra": "ribbon_streak"},
    "cassien":   {"coat": "#14151C", "trim": "#4A1826", "accent": "#C9A45C", "hair": "#1C1E26", "style": "swept", "skin": "#E6CBB8", "eye": "#C9A45C", "weapon": "staff", "extra": "white_temples"},
    "eliott":    {"coat": "#3A4E6C", "trim": "#F5F3EE", "accent": "#C59B48", "hair": "#6A5E58", "style": "medium", "skin": "#EFE0D5", "eye": "#C88A3B", "weapon": "bowblade", "extra": "porcelain_hands"},
    "isolde":    {"coat": "#162E3B", "trim": "#5C162E", "accent": "#D4DCE6", "hair": "#182030", "style": "bun", "skin": "#F0DDD2", "eye": "#7AB3A8", "weapon": "scissors", "extra": "high_collar"},
    "noemi":     {"coat": "#9BBCE0", "trim": "#FAF5EB", "accent": "#D49B54", "hair": "#C85A38", "style": "bob", "skin": "#F5DFD0", "eye": "#9B8DC4", "weapon": "lantern", "extra": "capelet"},
    "kaelen":    {"coat": "#1C1D22", "trim": "#A63429", "accent": "#B8BEC9", "hair": "#1A1B20", "style": "spiky", "skin": "#E5C6B5", "eye": "#7F91A3", "weapon": "scythe", "extra": "scarf_streak"},
    "lyra":      {"coat": "#16161B", "trim": "#D93829", "accent": "#E0A387", "hair": "#16161B", "style": "ponytail", "skin": "#F0D9CB", "eye": "#D93829", "weapon": "fans", "extra": "obi_ribbon"},
    "darius":    {"coat": "#23473C", "trim": "#DDD4C3", "accent": "#C9A75A", "hair": "#5E3E2A", "style": "short", "skin": "#DFC0AB", "eye": "#C9A75A", "weapon": "claws", "extra": "glasses"},
    "soren":     {"coat": "#435B78", "trim": "#DDE2EA", "accent": "#6AA2D4", "hair": "#DDE2EA", "style": "short", "skin": "#F2E0D4", "eye": "#6AA2D4", "weapon": "shield", "extra": "shoulder_guard"},
    "maelis":    {"coat": "#A3BAA8", "trim": "#F8F7F2", "accent": "#DEC278", "hair": "#E2E6EC", "style": "long", "skin": "#F5E3D8", "eye": "#7BB4E0", "weapon": "harp", "extra": "gold_ribbons"},
    "aurelia":   {"coat": "#4A1434", "trim": "#151218", "accent": "#DFC48C", "hair": "#EBDDB8", "style": "wavy", "skin": "#F4E2D8", "eye": "#8C4B8F", "weapon": "parasol", "extra": "rose_crown"},
    "julien":    {"coat": "#FAF9F6", "trim": "#B01E28", "accent": "#E5B842", "hair": "#D8C29D", "style": "swept", "skin": "#EFE0D4", "eye": "#E5B842", "weapon": "cards", "extra": "white_suit"},
    "viktorien": {"coat": "#0F1014", "trim": "#2A2D36", "accent": "#B5945B", "hair": "#8B93A0", "style": "short", "skin": "#DFC3B0", "eye": "#6E1F25", "weapon": "greatsword", "extra": "fur_collar"},
    "celeste":   {"coat": "#DFB4BC", "trim": "#1B171D", "accent": "#D9B25F", "hair": "#DFB4BC", "style": "twin", "skin": "#F6E8E2", "eye": "#B57C8E", "weapon": "chains", "extra": "kintsugi"},
    "malachie":  {"coat": "#141318", "trim": "#5A2B6E", "accent": "#EAE4D8", "hair": "#5A5E6B", "style": "short", "skin": "#E2CCBE", "eye": "#9CA3B0", "weapon": "censer", "extra": "stole"},
    "alaric":    {"coat": "#1B263B", "trim": "#F2ECE1", "accent": "#D4AE5E", "hair": "#C4C8D0", "style": "long", "skin": "#E8D2C2", "eye": "#D4AE5E", "weapon": "astrolabe", "extra": "blindfold"},
    "eleonore":  {"coat": "#22487A", "trim": "#F2EDE2", "accent": "#5CE1E6", "hair": "#1E222D", "style": "bob", "skin": "#EFE0D4", "eye": "#D9933B", "weapon": "compass", "extra": "goggles"},
    "alba":      {"coat": "#181920", "trim": "#FAFAF8", "accent": "#F0A840", "hair": "#EEF1F7", "style": "bob", "skin": "#FAFAF8", "eye": "#F0A840", "weapon": "blade", "extra": "amber_core"},
    "hadrien":   {"coat": "#171A21", "trim": "#4D7B9E", "accent": "#52A7D9", "hair": "#3D4454", "style": "swept", "skin": "#EAD5C8", "eye": "#52A7D9", "weapon": "needles", "extra": "monocle"},
    "yuna":      {"coat": "#1E2842", "trim": "#F6F2EA", "accent": "#E6A445", "hair": "#2B2220", "style": "ponytail", "skin": "#F0DDD0", "eye": "#E6A445", "weapon": "rod", "extra": "apron"},
    "orphee":    {"coat": "#586070", "trim": "#F2F5FA", "accent": "#DEC078", "hair": "#D5DCE6", "style": "long", "skin": "#EAEFF5", "eye": "#E6D59C", "weapon": "keyblade", "extra": "kintsugi_butterflies"},
    "iris":      {"coat": "#1E325C", "trim": "#F7FAFF", "accent": "#7CC6FE", "hair": "#D6D8EE", "style": "long", "skin": "#F4E8EE", "eye": "#7CC6FE", "weapon": "musicbox", "extra": "ribbon_azur"},
    "dante":     {"coat": "#1B2A42", "trim": "#8C6843", "accent": "#D98A3C", "hair": "#3E342D", "style": "short", "skin": "#D8B59B", "eye": "#D98A3C", "weapon": "railkey", "extra": "rail_cap"},
    "veronica":  {"coat": "#13151B", "trim": "#1D6B73", "accent": "#35C2C9", "hair": "#181B22", "style": "ponytail", "skin": "#ECD6C8", "eye": "#35C2C9", "weapon": "rifle", "extra": "harness"},
}

DISC_GLOW = {
    "reliure": "#C8D4E6",
    "dissonance": "#D94A38",
    "transmutation": "#DFC48C",
    "horlogerie": "#5CE1E6",
    "echo_pur": "#7CC6FE",
}


def draw_chibi_frame_64(c: dict, state: str, frame_idx: int) -> Image.Image:
    img = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    px = img.load()
    d = ImageDraw.Draw(img)

    sp = CHAR_SPECS[c["id"]]
    coat = hex_rgba(sp["coat"])
    coat_hi = hue_shift_tone(coat, 1.30, 0.35)
    coat_sh = hue_shift_tone(coat, 0.62, -0.35)
    trim = hex_rgba(sp["trim"])
    accent = hex_rgba(sp["accent"])
    hair = hex_rgba(sp["hair"])
    hair_sh = hue_shift_tone(hair, 0.70, -0.32)
    hair_hi = hue_shift_tone(hair, 1.28, 0.38)
    skin = hex_rgba(sp["skin"])
    skin_sh = hue_shift_tone(skin, 0.84, -0.22)
    eye = hex_rgba(sp["eye"])
    # Contours colorés hue-shifted V5.0 (jamais de noir plat brutal)
    out_coat = hue_shift_tone(coat, 0.28, -0.45)
    out_hair = hue_shift_tone(hair, 0.30, -0.42)
    out_skin = hue_shift_tone(skin, 0.44, -0.28)
    lash_col = hue_shift_tone(hair, 0.24, -0.45)
    glow = hex_rgba(DISC_GLOW[c["discipline"]], 235)
    glow_soft = (glow[0], glow[1], glow[2], 95)

    bob, step_l, step_r, lean_x, arm_swing, cape_wave = 0, 0, 0, 0, 0, 0
    slash_phase = -1
    blink = False

    if state == "idle":
        bob = [0, 0, 1, 1, 0, 0][frame_idx % 6]
        cape_wave = [0, 1, 1, 0, -1, 0][frame_idx % 6]
        blink = (frame_idx == 4)
    elif state == "walk":
        bob = [0, -2, 0, 0, -2, 0][frame_idx % 6]
        step_l = [-4, -2, 2, 4, 2, -2][frame_idx % 6]
        step_r = [4, 2, -2, -4, -2, 2][frame_idx % 6]
        arm_swing = step_l
        cape_wave = [-2, 0, 2, 2, 0, -2][frame_idx % 6]
    elif state == "dash":
        lean_x = 5
        bob = 1
        step_l, step_r = -5, 5
        cape_wave = -4
    elif state == "parry":
        lean_x = -2
        arm_swing = -5
    elif state == "attack":
        combo = frame_idx // 2
        lean_x = [2, 5, 6][combo] if frame_idx % 2 == 1 else 1
        arm_swing = [-5, 5, -6][combo] if frame_idx % 2 == 0 else [6, -4, 7][combo]
        slash_phase = frame_idx
    elif state == "skill":
        bob = -3 if frame_idx in (1, 2, 3) else 0
        arm_swing = -6
        slash_phase = frame_idx
    elif state == "ultimate":
        bob = -5 if frame_idx in (1, 2, 3, 4) else -2
        arm_swing = -7
        slash_phase = frame_idx
    elif state == "hurt":
        lean_x = -3
        bob = 1
    elif state == "ko":
        if frame_idx >= 1:
            d.ellipse([12, 52, 52, 59], fill=(8, 10, 18, 125))
            d.rounded_rectangle([14, 46, 50, 56], radius=4, fill=coat, outline=out_coat)
            d.ellipse([9, 41, 25, 55], fill=hair, outline=out_hair)
            d.ellipse([13, 44, 22, 52], fill=skin)
            return img

    # Ombre de contact douce + halo spectral lors du dash
    d.ellipse([17, 54, 47, 61], fill=(8, 10, 20, 130))
    if state == "dash":
        d.ellipse([5, 19, 24, 52], fill=(glow[0], glow[1], glow[2], 84))

    cx = 32 + lean_x
    hy = 9 + bob

    # Arrière-plan cheveux longs / pans de cape fluides
    if sp["style"] in ("long", "wavy", "twin", "ponytail"):
        d.polygon([
            (cx - 12, hy + 8), (cx + 12, hy + 8),
            (cx + 14 + cape_wave, hy + 34), (cx + 4 + cape_wave, hy + 36),
            (cx - 4 + cape_wave, hy + 36), (cx - 14 + cape_wave, hy + 34),
        ], fill=hair_sh, outline=out_hair)
        d.line([(cx - 8 + cape_wave // 2, hy + 18), (cx - 9 + cape_wave, hy + 32)], fill=hair)
        if sp["style"] == "twin":
            d.ellipse([cx - 16 + cape_wave, hy + 10, cx - 9 + cape_wave, hy + 33], fill=hair, outline=out_hair)
            d.ellipse([cx + 9 + cape_wave, hy + 10, cx + 16 + cape_wave, hy + 33], fill=hair, outline=out_hair)

    # Bottes & jambes ombrées avec boucles dorées
    lx = cx - 7 + step_l // 2
    rx = cx + 2 + step_r // 2
    boot_col = hue_shift_tone(coat, 0.54, -0.32)
    out_boot = hue_shift_tone(boot_col, 0.42, -0.4)
    d.rectangle([lx, 47 + bob, lx + 4, 55], fill=boot_col, outline=out_boot)
    d.rectangle([rx, 47 + bob, rx + 4, 55], fill=boot_col, outline=out_boot)
    d.rectangle([lx - 1, 53, lx + 5, 57], fill=out_boot)
    d.rectangle([rx, 53, rx + 6, 57], fill=out_boot)
    d.line([(lx, 55), (lx + 4, 55)], fill=hue_shift_tone(boot_col, 0.8))
    d.line([(rx + 1, 55), (rx + 5, 55)], fill=hue_shift_tone(boot_col, 0.8))
    px[lx + 1, 54] = accent
    px[rx + 3, 54] = accent

    # Manteau / tenue tailleur 32-bit à revers, boutons & plis d'ombre
    d.polygon([
        (cx - 9, hy + 20), (cx + 9, hy + 20),
        (cx + 13 + cape_wave // 2, hy + 41), (cx + 5 + cape_wave // 2, hy + 42),
        (cx - 5 + cape_wave // 2, hy + 42), (cx - 13 + cape_wave // 2, hy + 41),
    ], fill=coat, outline=out_coat)
    # Revers de col & gilet contrasté
    d.polygon([(cx - 4, hy + 20), (cx + 4, hy + 20), (cx + 3, hy + 34), (cx - 3, hy + 34)], fill=trim)
    d.line([(cx - 6, hy + 20), (cx - 2, hy + 27)], fill=coat_hi, width=2)
    d.line([(cx + 6, hy + 20), (cx + 2, hy + 27)], fill=coat_hi, width=2)
    d.line([(cx - 8, hy + 30), (cx + 8, hy + 30)], fill=accent, width=2)
    d.rectangle([cx - 1, hy + 29, cx + 1, hy + 31], fill=(255, 245, 210, 255))
    d.line([(cx - 9, hy + 23), (cx - 11, hy + 39)], fill=coat_sh, width=2)
    d.line([(cx + 8, hy + 23), (cx + 10, hy + 39)], fill=coat_hi, width=2)
    if sp["extra"] == "fur_collar":
        d.rounded_rectangle([cx - 11, hy + 18, cx + 11, hy + 23], radius=2, fill=hex_rgba("#A2AAB8"), outline=out_coat)
    elif sp["extra"] == "amber_core":
        d.rectangle([cx - 2, hy + 23, cx + 2, hy + 27], fill=hex_rgba("#F0A840"), outline=out_coat)
    elif sp["extra"] == "capelet":
        d.polygon([(cx - 11, hy + 20), (cx + 11, hy + 20), (cx + 13, hy + 29), (cx - 13, hy + 29)], fill=coat_hi, outline=out_coat)
    elif sp["extra"] == "apron":
        d.rectangle([cx - 5, hy + 28, cx + 5, hy + 40], fill=trim, outline=out_coat)

    # Tête chibi anime expressive à menton adouci & blush
    d.ellipse([cx - 12, hy, cx + 12, hy + 21], fill=skin, outline=out_skin)
    d.arc([cx - 10, hy + 13, cx + 10, hy + 20], 22, 158, fill=skin_sh)
    px[cx - 8, hy + 15] = mix_rgba(skin, (238, 128, 142, 255), 0.38)
    px[cx + 8, hy + 15] = mix_rgba(skin, (238, 128, 142, 255), 0.38)
    if state in ("attack", "skill", "ultimate"):
        d.line([(cx - 1, hy + 17), (cx + 1, hy + 17)], fill=hue_shift_tone(skin, 0.55, 0.2))
    elif state == "hurt":
        px[cx, hy + 17] = out_skin

    # Yeux 5x5 anime sculptés (cils courbes, gradient iris, éclat blanc + croissant bas)
    if state == "hurt" or blink:
        d.line([(cx - 8, hy + 12), (cx - 3, hy + 13)], fill=lash_col, width=1)
        d.line([(cx + 3, hy + 13), (cx + 8, hy + 12)], fill=lash_col, width=1)
    elif sp["extra"] == "blindfold":
        d.rectangle([cx - 11, hy + 9, cx + 11, hy + 15], fill=hex_rgba("#1B263B"), outline=accent)
    else:
        for ex in (cx - 7, cx + 3):
            d.rectangle([ex, hy + 10, ex + 3, hy + 14], fill=eye)
            d.line([(ex - 1, hy + 9), (ex + 4, hy + 9)], fill=lash_col)
            px[ex, hy + 10] = (255, 255, 255, 255)
            px[ex + 1, hy + 10] = (240, 248, 255, 255)
            px[ex + 2, hy + 13] = hue_shift_tone(eye, 1.38, 0.32)
            px[ex + 1, hy + 11] = hue_shift_tone(eye, 0.48, -0.35)
        if sp["extra"] == "glasses":
            d.rectangle([cx - 8, hy + 9, cx - 2, hy + 15], outline=accent)
            d.rectangle([cx + 2, hy + 9, cx + 8, hy + 15], outline=accent)
            d.line([(cx - 2, hy + 12), (cx + 2, hy + 12)], fill=accent)
        elif sp["extra"] == "monocle":
            d.rectangle([cx + 2, hy + 9, cx + 8, hy + 15], outline=accent)
        if sp["extra"] in ("kintsugi", "kintsugi_butterflies"):
            px[cx + 7, hy + 16] = accent
            px[cx + 8, hy + 17] = accent

    # Cheveux avant sculptés en mèches effilées + halo spéculaire anime
    d.arc([cx - 12, hy - 3, cx + 12, hy + 14], 180, 360, fill=hair, width=6)
    # Frange découpée en 3 mèches au lieu d'un bloc carré
    d.polygon([(cx - 11, hy + 2), (cx + 11, hy + 2), (cx + 9, hy + 8), (cx + 3, hy + 5), (cx, hy + 9), (cx - 4, hy + 5), (cx - 9, hy + 8)], fill=hair)
    d.line([(cx - 11, hy + 3), (cx - 12, hy + 14)], fill=hair_sh, width=2)
    d.line([(cx + 10, hy + 3), (cx + 11, hy + 14)], fill=hair_sh, width=2)
    # Reflet spéculaire anime en arceau sur la couronne
    d.arc([cx - 9, hy, cx + 9, hy + 6], 195, 345, fill=hair_hi, width=2)
    d.line([(cx - 5, hy + 3), (cx - 6, hy + 9)], fill=hair_hi)
    d.line([(cx + 4, hy + 3), (cx + 5, hy + 9)], fill=hair_hi)
    if sp["extra"] in ("ribbon_streak", "scarf_streak", "white_temples"):
        d.line([(cx + 1, hy + 1), (cx + 2, hy + 10)], fill=(242, 246, 252, 255), width=2)
    if sp["extra"] in ("ribbon_streak", "ribbon_azur"):
        d.rectangle([cx + 6, hy + 1, cx + 13, hy + 5], fill=accent, outline=out_hair)
    elif sp["extra"] == "rose_crown":
        d.ellipse([cx + 5, hy - 1, cx + 12, hy + 6], fill=(28, 16, 24, 255), outline=accent)
    elif sp["extra"] == "goggles":
        d.rectangle([cx - 9, hy + 1, cx - 2, hy + 5], fill=hex_rgba("#5CE1E6"), outline=out_hair)
        d.rectangle([cx + 2, hy + 1, cx + 9, hy + 5], fill=hex_rgba("#5CE1E6"), outline=out_hair)
    elif sp["extra"] == "rail_cap":
        d.rectangle([cx - 12, hy - 2, cx + 13, hy + 4], fill=coat, outline=out_coat)
    elif sp["extra"] == "scarf_streak":
        d.rectangle([cx - 9, hy + 19, cx + 9, hy + 23], fill=trim, outline=out_coat)

    # Bras & manchette + arme signature multi-tons
    hand_col = hex_rgba("#F5F3EE") if sp["extra"] == "porcelain_hands" else skin
    d.rectangle([cx - 13, hy + 23, cx - 9, hy + 31], fill=coat_sh, outline=out_coat)
    d.line([(cx - 12, hy + 29), (cx - 10, hy + 29)], fill=trim)
    wx = cx + 10
    wy = hy + 24 + arm_swing // 2
    d.rectangle([wx - 1, wy, wx + 3, wy + 5], fill=hand_col, outline=out_skin)

    w = sp["weapon"]
    swing_rot = -12 if arm_swing < 0 else 5
    if w in ("rapier", "blade", "compass", "keyblade", "needles"):
        d.line([(wx + 1, wy + 2), (wx + 17, wy - 13 + swing_rot // 2)], fill=trim, width=2)
        d.line([(wx + 2, wy + 1), (wx + 18, wy - 12 + swing_rot // 2)], fill=(255, 255, 255, 225))
        d.line([(wx - 1, wy + 1), (wx + 4, wy + 5)], fill=accent, width=2)
    elif w in ("scythe", "staff", "greatsword", "parasol", "railkey", "rod"):
        d.line([(wx, wy + 9), (wx + 12, wy - 18 + swing_rot // 2)], fill=accent, width=2)
        if w == "scythe":
            d.arc([wx + 2, wy - 24, wx + 20, wy - 8], 195, 355, fill=trim, width=3)
        elif w == "greatsword":
            d.line([(wx + 2, wy + 6), (wx + 15, wy - 19)], fill=hex_rgba("#383E4C"), width=5)
            d.line([(wx + 2, wy + 6), (wx + 15, wy - 19)], fill=accent, width=1)
        elif w == "parasol":
            d.arc([wx + 2, wy - 20, wx + 18, wy - 6], 160, 340, fill=coat, width=4)
        elif w == "staff":
            d.ellipse([wx + 9, wy - 21, wx + 15, wy - 15], fill=glow, outline=accent)
    elif w in ("lantern", "censer", "astrolabe", "musicbox"):
        d.line([(wx + 2, wy + 1), (wx + 6, wy + 4)], fill=accent)
        d.ellipse([wx + 3, wy + 3, wx + 11, wy + 11], fill=glow, outline=accent)
    elif w == "shield":
        d.rounded_rectangle([cx - 18, hy + 19, cx - 8, hy + 36], radius=3, fill=accent, outline=trim)
    elif w == "rifle":
        d.line([(wx - 2, wy + 2), (wx + 19, wy + 1)], fill=hex_rgba("#1D6B73"), width=3)
    elif w == "harp":
        d.arc([wx + 2, wy - 11, wx + 15, wy + 8], -90, 90, fill=accent, width=3)
        d.line([(wx + 4, wy - 9), (wx + 4, wy + 7)], fill=trim)
    else:
        d.polygon([(wx + 1, wy + 2), (wx + 14, wy - 5), (wx + 14, wy + 8)], fill=glow, outline=trim)

    # FX de mouvement / attaque / compétence / ultime
    if state == "dash":
        d.line([(cx - 22, hy + 22), (cx - 8, hy + 22)], fill=glow, width=2)
        d.line([(cx - 24, hy + 31), (cx - 10, hy + 31)], fill=glow_soft, width=2)
    elif state == "parry":
        d.arc([cx - 18, hy + 8, cx + 22, hy + 46], -78, 78, fill=accent, width=3)
        d.arc([cx - 14, hy + 12, cx + 18, hy + 42], -65, 65, fill=(255, 255, 240, 230), width=1)
    elif slash_phase >= 0:
        rad = 22 + (slash_phase % 3) * 3
        d.arc([cx - 6, hy + 8, cx + rad, hy + 46], -85, 85, fill=glow, width=4)
        d.arc([cx - 4, hy + 10, cx + rad - 2, hy + 44], -75, 75, fill=(255, 255, 255, 210), width=1)
        if state in ("skill", "ultimate"):
            d.ellipse([cx - 24, hy + 4, cx + 24, hy + 52], outline=glow, width=2)
            if state == "ultimate" and frame_idx in (2, 3, 4):
                d.ellipse([cx - 28, hy, cx + 28, hy + 56], outline=(255, 245, 200, 180), width=1)
                for ang in range(0, 360, 30):
                    ax = int(cx + math.cos(math.radians(ang)) * 26)
                    ay = int(hy + 28 + math.sin(math.radians(ang)) * 24)
                    px[max(0, min(63, ax)), max(0, min(63, ay))] = (255, 255, 255, 255)

    return img


def generate_studio_characters(chars, force: bool = False):
    rows = [("idle", 6), ("walk", 6), ("dash_parry", 6), ("attack", 6), ("skill", 6), ("ultimate", 6), ("hurt_ko", 6)]
    for c in chars:
        out = PX_DIR / "characters" / f"{c['slug']}_sheet.png"
        if out.exists() and not force:
            continue
        sheet = Image.new("RGBA", (384, 448), (0, 0, 0, 0))
        for r_idx, (r_name, cols) in enumerate(rows):
            for col in range(cols):
                if r_name == "dash_parry":
                    st, fi = ("dash", col) if col < 3 else ("parry", col - 3)
                elif r_name == "hurt_ko":
                    st, fi = ("hurt", col) if col < 2 else (("ko", col - 2) if col < 5 else ("idle", 0))
                else:
                    st, fi = r_name, col
                fr = draw_chibi_frame_64(c, st, fi)
                sheet.paste(sculpt_sprite_frame(fr), (col * 64, r_idx * 64))
        sheet.save(out, optimize=True)
    print("24 Spritesheets Chibi Studio 64x64 (384x448) OK.")


# ---------------------------------------------------------------------------
# 6 ENNEMIS (64x64) & 8 BOSS (112x112)
# ---------------------------------------------------------------------------

def generate_studio_enemies_and_bosses(force: bool = False):
    eb = json.loads((DATA_DIR / "enemies_bosses.json").read_text(encoding="utf-8"))

    # 6 Ennemis 64x64 (256x256, 4x4)
    for e in eb["enemies"]:
        out = PX_DIR / "enemies" / f"{e['id']}_sheet.png"
        if out.exists() and not force:
            continue
        sheet = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        col = hex_rgba(e["color"])
        dark = hue_shift_tone(col, 0.42, -0.35)
        mid_e = hue_shift_tone(col, 0.72, -0.1)
        hi = hue_shift_tone(col, 1.35, 0.35)
        outline = hue_shift_tone(dark, 0.45, -0.4)
        beh = e["behavior"]
        for r, st in enumerate(["idle", "walk", "attack", "hurt"]):
            for f in range(4):
                fr = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
                d = ImageDraw.Draw(fr)
                bob = (f % 2) * 2 if st in ("idle", "walk") else (-3 if st == "attack" else 2)
                d.ellipse([15, 53, 49, 60], fill=(8, 10, 18, 130))
                if beh == "ranged_turret":
                    d.ellipse([13, 15 + bob, 51, 51 + bob], fill=dark, outline=hi, width=2)
                    d.ellipse([20, 22 + bob, 44, 44 + bob], fill=mid_e, outline=outline)
                    d.ellipse([27, 29 + bob, 37, 37 + bob], fill=(242, 252, 255, 255), outline=hi)
                    d.line([(32, 7 + bob), (32, 16 + bob)], fill=hi, width=3)
                    d.ellipse([29, 5 + bob, 35, 11 + bob], fill=col)
                elif beh in ("combo_melee", "parry_bait"):
                    d.polygon([(32, 10 + bob), (47, 28 + bob), (42, 54), (32, 50), (22, 54), (17, 28 + bob)], fill=dark, outline=outline)
                    d.polygon([(32, 16 + bob), (42, 30 + bob), (32, 48), (22, 30 + bob)], fill=mid_e)
                    d.ellipse([23, 12 + bob, 41, 29 + bob], fill=hue_shift_tone(col, 0.85), outline=outline)
                    d.line([(42, 34 + bob), (56, 12 + bob)], fill=hi, width=3)
                    d.line([(43, 33 + bob), (55, 13 + bob)], fill=(255, 252, 232, 240))
                    d.rectangle([26, 19 + bob, 30, 22 + bob], fill=(255, 240, 190, 255))
                    d.rectangle([34, 19 + bob, 38, 22 + bob], fill=(255, 240, 190, 255))
                else:
                    d.polygon([(32, 8 + bob), (47, 26 + bob), (43, 52), (32, 46), (21, 52), (17, 26 + bob)], fill=dark, outline=hi)
                    d.ellipse([22, 17 + bob, 42, 36 + bob], fill=mid_e, outline=col)
                    d.ellipse([25, 20 + bob, 39, 32 + bob], fill=col)
                    d.ellipse([27, 23 + bob, 31, 27 + bob], fill=(255, 255, 255, 255))
                    d.ellipse([33, 23 + bob, 37, 27 + bob], fill=(255, 255, 255, 255))
                if st == "attack" and f in (1, 2):
                    d.arc([10, 10, 56, 54], -70, 70, fill=(255, 245, 200, 235), width=3)
                sheet.paste(sculpt_sprite_frame(fr), (f * 64, r * 64))
        sheet.save(out, optimize=True)

    # 8 Boss uniques 112x112 (448x448, 4x4)
    for b in eb["bosses"]:
        out = PX_DIR / "bosses" / f"{b['id']}_sheet.png"
        if out.exists() and not force:
            continue
        sheet = Image.new("RGBA", (448, 448), (0, 0, 0, 0))
        col = hex_rgba(b["color"])
        dark = hue_shift_tone(col, 0.38, -0.35)
        mid = hue_shift_tone(col, 0.78, -0.1)
        hi = hue_shift_tone(col, 1.32, 0.35)
        gold = (224, 192, 118, 255)
        outline = hue_shift_tone(dark, 0.42, -0.4)
        bid = b["id"]
        for r, st in enumerate(["idle", "walk", "attack", "phase2"]):
            for f in range(4):
                fr = Image.new("RGBA", (112, 112), (0, 0, 0, 0))
                d = ImageDraw.Draw(fr)
                bob = -3 if f in (1, 2) else 0
                d.ellipse([20, 95, 92, 108], fill=(6, 8, 16, 155))
                if st == "phase2":
                    d.ellipse([6, 6 + bob, 106, 102 + bob], outline=col, width=3)
                    d.ellipse([13, 13 + bob, 99, 95 + bob], outline=gold, width=2)
                    for sh_a in range(0, 360, 45):
                        ar = math.radians(sh_a + f * 15)
                        sx, sy = int(56 + math.cos(ar) * 48), int(52 + bob + math.sin(ar) * 44)
                        d.polygon([(sx, sy - 4), (sx + 4, sy), (sx, sy + 4), (sx - 4, sy)], fill=gold if sh_a % 90 == 0 else hi)

                if bid == "eclipse_de_verre":
                    # Ange-Cathédrale de verre fracturé + ailes vitrail kintsugi multi-facettes + couronne 03h59
                    flap = [-4, 0, 4, 0][f] if st in ("idle", "walk", "phase2") else (6 if f in (1, 2) else -2)
                    d.polygon([(56, 40 + bob), (4, 8 + bob + flap), (16, 70 + bob)], fill=dark, outline=hi)
                    d.polygon([(56, 42 + bob), (12, 20 + bob + flap), (24, 60 + bob)], fill=mid, outline=gold)
                    d.polygon([(56, 44 + bob), (20, 30 + bob + flap), (30, 54 + bob)], fill=col, outline=gold)
                    d.polygon([(56, 40 + bob), (108, 8 + bob + flap), (96, 70 + bob)], fill=dark, outline=hi)
                    d.polygon([(56, 42 + bob), (100, 20 + bob + flap), (88, 60 + bob)], fill=mid, outline=gold)
                    d.polygon([(56, 44 + bob), (92, 30 + bob + flap), (82, 54 + bob)], fill=col, outline=gold)
                    for wx in (-22, -36, 22, 36):
                        d.line([(56 + (wx // 3), 40 + bob), (56 + wx, 24 + bob + flap)], fill=gold, width=2)
                    d.ellipse([26, 4 + bob, 86, 64 + bob], outline=gold, width=2)
                    d.ellipse([32, 10 + bob, 80, 58 + bob], outline=hi, width=2)
                    d.polygon([(56, 14 + bob), (77, 48 + bob), (56, 96), (35, 48 + bob)], fill=dark, outline=hi)
                    d.polygon([(56, 18 + bob), (66, 48 + bob), (56, 91)], fill=mid)
                    d.line([(42, 46 + bob), (56, 68 + bob), (70, 46 + bob)], fill=gold, width=2)
                    d.ellipse([44, 21 + bob, 68, 43 + bob], fill=(244, 248, 255, 255), outline=gold, width=2)
                    d.line([(48, 24 + bob), (55, 34 + bob), (52, 42 + bob)], fill=gold, width=2)
                    d.ellipse([48, 30 + bob, 52, 33 + bob], fill=hi)
                    d.ellipse([60, 30 + bob, 64, 33 + bob], fill=hi)
                    d.ellipse([48, 51 + bob, 64, 67 + bob], fill=gold, outline=(255, 252, 230, 255), width=2)
                elif bid == "hadrien_rostand":
                    d.ellipse([16, 8 + bob, 96, 88 + bob], outline=gold, width=3)
                    d.ellipse([22, 14 + bob, 90, 82 + bob], outline=hi, width=1)
                    for a in range(0, 360, 45):
                        ar = math.radians(a + f * 10)
                        d.line([(56, 48 + bob), (56 + math.cos(ar) * 40, 48 + bob + math.sin(ar) * 40)], fill=col, width=2)
                    d.rectangle([42, 84, 51, 96], fill=outline)
                    d.rectangle([61, 84, 70, 96], fill=outline)
                    d.polygon([(56, 28 + bob), (81, 46 + bob), (76, 90), (36, 90), (31, 46 + bob)], fill=dark, outline=hi)
                    d.polygon([(50, 34 + bob), (62, 34 + bob), (56, 66 + bob)], fill=mid)
                    d.line([(39, 64 + bob), (73, 64 + bob)], fill=gold, width=2)
                    d.ellipse([44, 18 + bob, 68, 40 + bob], fill=hex_rgba("#EAD5C8"), outline=outline)
                    d.arc([43, 15 + bob, 69, 32 + bob], 180, 360, fill=hex_rgba("#3D4454"), width=6)
                    d.rectangle([48, 25 + bob, 52, 29 + bob], fill=hi)
                    d.rectangle([60, 25 + bob, 65, 30 + bob], outline=gold)
                    d.line([(30, 62 + bob), (11, 20 + bob)], fill=hi, width=4)
                    d.line([(82, 62 + bob), (101, 20 + bob)], fill=hi, width=4)
                elif bid == "viktorien_orlov":
                    d.rectangle([38, 86, 51, 98], fill=outline)
                    d.rectangle([61, 86, 74, 98], fill=outline)
                    d.polygon([(26, 36 + bob), (86, 36 + bob), (90, 92), (22, 92)], fill=dark, outline=outline)
                    d.polygon([(46, 38 + bob), (66, 38 + bob), (56, 76 + bob)], fill=hex_rgba("#2A2D36"))
                    d.line([(26, 66 + bob), (86, 66 + bob)], fill=gold, width=3)
                    d.line([(28, 42 + bob), (25, 90)], fill=hex_rgba("#4A5060"), width=3)
                    d.line([(84, 42 + bob), (87, 90)], fill=hex_rgba("#4A5060"), width=3)
                    d.rounded_rectangle([21, 29 + bob, 91, 41 + bob], radius=5, fill=hex_rgba("#9BA3B0"), outline=outline)
                    d.ellipse([43, 13 + bob, 69, 35 + bob], fill=hex_rgba("#DFC3B0"), outline=outline)
                    d.arc([42, 10 + bob, 70, 27 + bob], 180, 360, fill=hex_rgba("#8B93A0"), width=7)
                    d.line([(44, 15 + bob), (42, 25 + bob)], fill=hex_rgba("#8B93A0"), width=3)
                    d.line([(68, 15 + bob), (70, 25 + bob)], fill=hex_rgba("#8B93A0"), width=3)
                    d.rectangle([48, 22 + bob, 52, 26 + bob], fill=hex_rgba("#D93829"))
                    d.rectangle([60, 22 + bob, 64, 26 + bob], fill=hex_rgba("#D93829"))
                    d.line([(76, 80 + bob), (105, 8 + bob)], fill=hex_rgba("#2E3440"), width=9)
                    d.line([(76, 80 + bob), (105, 8 + bob)], fill=gold, width=2)
                    d.line([(77, 79 + bob), (105, 9 + bob)], fill=(235, 245, 255, 200), width=1)
                    d.line([(70, 68 + bob), (88, 76 + bob)], fill=gold, width=4)
                elif bid == "julien_delacroix":
                    d.polygon([(56, 26 + bob), (80, 46 + bob), (75, 93), (37, 93), (32, 46 + bob)], fill=hex_rgba("#EDEAE4"), outline=hex_rgba("#B01E28"), width=2)
                    d.polygon([(47, 28 + bob), (65, 28 + bob), (56, 66 + bob)], fill=hex_rgba("#B01E28"))
                    d.line([(36, 64 + bob), (76, 64 + bob)], fill=gold, width=2)
                    d.ellipse([44, 14 + bob, 68, 36 + bob], fill=hex_rgba("#EFE0D4"), outline=outline)
                    d.arc([43, 11 + bob, 69, 28 + bob], 180, 360, fill=hex_rgba("#D8C29D"), width=6)
                    d.rectangle([48, 21 + bob, 52, 25 + bob], fill=gold)
                    d.rectangle([60, 21 + bob, 64, 25 + bob], fill=gold)
                    for cx_c, cy_c in [(17, 32), (95, 32), (89, 64)]:
                        d.rectangle([cx_c - 6, cy_c + bob - 9, cx_c + 6, cy_c + bob + 9], fill=hex_rgba("#FAF8F2"), outline=gold, width=2)
                        d.polygon([(cx_c, cy_c + bob - 4), (cx_c + 3, cy_c + bob), (cx_c, cy_c + bob + 4), (cx_c - 3, cy_c + bob)], fill=hex_rgba("#B01E28"))
                elif bid == "isolde_keren":
                    d.polygon([(56, 24 + bob), (79, 46 + bob), (75, 93), (37, 93), (33, 46 + bob)], fill=hex_rgba("#162E3B"), outline=hex_rgba("#7A203E"), width=2)
                    d.polygon([(49, 28 + bob), (63, 28 + bob), (56, 62 + bob)], fill=hex_rgba("#5C162E"))
                    d.line([(40, 62 + bob), (72, 62 + bob)], fill=gold, width=2)
                    d.ellipse([44, 14 + bob, 68, 36 + bob], fill=hex_rgba("#F0DDD2"), outline=outline)
                    d.arc([43, 11 + bob, 69, 28 + bob], 180, 360, fill=hex_rgba("#182030"), width=6)
                    d.ellipse([51, 6 + bob, 61, 15 + bob], fill=hex_rgba("#182030"), outline=gold)
                    d.rectangle([48, 21 + bob, 52, 25 + bob], fill=hex_rgba("#7AB3A8"))
                    d.rectangle([60, 21 + bob, 64, 25 + bob], fill=hex_rgba("#7AB3A8"))
                    d.line([(70, 68 + bob), (103, 15 + bob)], fill=hex_rgba("#E4ECF4"), width=4)
                    d.line([(68, 52 + bob), (98, 34 + bob)], fill=hex_rgba("#7C1E3E"), width=4)
                elif bid == "dissonance_quai":
                    # L'Écho Écorché du Viaduc : spectre flottant de cendre & câbles rompus + cœur incandescent + masque fendu
                    hover = -4 + (f % 2) * 3
                    for dx_c, x_end in [(-24, 12), (24, 100)]:
                        d.line([(56 + dx_c // 2, 56 + bob + hover), (x_end, 26 + bob + (f * 3) % 8)], fill=(96, 108, 128, 255), width=2)
                        d.polygon([(x_end - 4, 26 + bob), (x_end, 20 + bob), (x_end + 4, 26 + bob), (x_end, 32 + bob)], fill=hi, outline=gold)
                    d.polygon([(56, 20 + bob + hover), (84, 52 + bob + hover), (70, 88 + hover), (56, 76 + hover), (42, 88 + hover), (28, 52 + bob + hover)], fill=(28, 14, 18, 255), outline=col, width=2)
                    d.polygon([(56, 30 + bob + hover), (72, 54 + bob + hover), (56, 78 + hover), (40, 54 + bob + hover)], fill=dark, outline=hi)
                    # Cœur de braise fissuré visible dans le torse
                    d.ellipse([48, 44 + bob + hover, 64, 60 + bob + hover], fill=(255, 84, 62, 255), outline=(255, 224, 140, 255), width=2)
                    # Masque de porcelaine brisé à œil dissymétrique
                    d.ellipse([43, 10 + bob + hover, 69, 34 + bob + hover], fill=(232, 226, 220, 255), outline=col, width=2)
                    d.line([(56, 11 + bob + hover), (53, 22 + bob + hover), (60, 32 + bob + hover)], fill=col, width=2)
                    d.ellipse([47, 19 + bob + hover, 53, 25 + bob + hover], fill=(255, 72, 52, 255))
                    d.ellipse([59, 19 + bob + hover, 65, 25 + bob + hover], fill=(255, 215, 130, 255))
                elif bid == "pere_malachie":
                    # Père Malachie Vernet : soutane austère noir/améthyste, étole d'or & encensoir-fléau oscillant sur chaîne
                    d.rectangle([42, 86, 51, 98], fill=outline)
                    d.rectangle([61, 86, 70, 98], fill=outline)
                    d.polygon([(56, 24 + bob), (82, 46 + bob), (79, 94), (33, 94), (30, 46 + bob)], fill=(18, 15, 26, 255), outline=(126, 74, 168, 255), width=2)
                    # Étole sacerdotale pourpre & croix dorées
                    d.polygon([(47, 26 + bob), (65, 26 + bob), (69, 92), (43, 92)], fill=(78, 32, 104, 255), outline=gold)
                    d.line([(56, 32 + bob), (56, 86)], fill=gold, width=2)
                    d.line([(49, 44 + bob), (63, 44 + bob)], fill=gold, width=2)
                    # Tête, col haut blanc & cheveux cendrés
                    d.rectangle([47, 24 + bob, 65, 31 + bob], fill=(238, 234, 226, 255), outline=outline)
                    d.ellipse([45, 11 + bob, 67, 31 + bob], fill=hex_rgba("#E2CCBE"), outline=outline)
                    d.arc([44, 8 + bob, 68, 24 + bob], 180, 360, fill=hex_rgba("#6E7484"), width=6)
                    d.rectangle([49, 18 + bob, 53, 22 + bob], fill=(212, 168, 255, 255))
                    d.rectangle([59, 18 + bob, 63, 22 + bob], fill=(212, 168, 255, 255))
                    # Encensoir-fléau sur chaîne animée + fumerolles violettes
                    swing = [-5, 0, 5, 0][f]
                    d.line([(74, 48 + bob), (96 + swing, 74 + bob)], fill=(186, 194, 212, 255), width=2)
                    d.ellipse([86 + swing, 68 + bob, 106 + swing, 88 + bob], fill=(42, 34, 54, 255), outline=gold, width=2)
                    d.ellipse([91 + swing, 73 + bob, 101 + swing, 83 + bob], fill=(208, 128, 255, 255))
                    d.arc([84 + swing, 46 + bob, 108 + swing, 70 + bob], 200, 350, fill=(218, 180, 255, 190), width=2)
                else:
                    # Maître Cassien Vane : manteau cathédrale noir/cramoisi, grimoire ouvert en auréole & Sceptre-Sablier d'or
                    d.rectangle([41, 86, 51, 98], fill=outline)
                    d.rectangle([61, 86, 71, 98], fill=outline)
                    # Grimoire ouvert flottant en halo derrière sa tête
                    d.polygon([(28, 14 + bob), (56, 22 + bob), (56, 46 + bob), (24, 38 + bob)], fill=(238, 228, 206, 255), outline=gold, width=2)
                    d.polygon([(84, 14 + bob), (56, 22 + bob), (56, 46 + bob), (88, 38 + bob)], fill=(224, 212, 188, 255), outline=gold, width=2)
                    d.polygon([(56, 25 + bob), (85, 48 + bob), (79, 94), (33, 94), (27, 48 + bob)], fill=(18, 18, 26, 255), outline=gold, width=2)
                    d.polygon([(47, 29 + bob), (65, 29 + bob), (56, 68 + bob)], fill=(86, 22, 38, 255), outline=gold)
                    d.line([(35, 67 + bob), (77, 67 + bob)], fill=gold, width=2)
                    d.ellipse([44, 12 + bob, 68, 34 + bob], fill=hex_rgba("#E6CBB8"), outline=outline)
                    d.arc([43, 9 + bob, 69, 25 + bob], 180, 360, fill=(26, 28, 38, 255), width=6)
                    # Mèches blanches aux tempes (Effacement Blanc)
                    d.line([(44, 16 + bob), (43, 24 + bob)], fill=(242, 246, 252, 255), width=2)
                    d.line([(68, 16 + bob), (69, 24 + bob)], fill=(242, 246, 252, 255), width=2)
                    d.rectangle([48, 20 + bob, 52, 24 + bob], fill=gold)
                    d.rectangle([60, 20 + bob, 64, 24 + bob], fill=gold)
                    # Sceptre-Sablier d'ébène et sable d'or lumineux
                    d.line([(82, 88), (94, 16 + bob)], fill=gold, width=4)
                    d.polygon([(84, 10 + bob), (104, 10 + bob), (94, 22 + bob)], fill=(255, 224, 120, 255), outline=gold, width=2)
                    d.polygon([(94, 22 + bob), (104, 34 + bob), (84, 34 + bob)], fill=(230, 184, 88, 255), outline=gold, width=2)

                if st == "attack" and f in (1, 2):
                    d.arc([8, 8, 104, 100], -75, 75, fill=(255, 246, 205, 240), width=5)
                sheet.paste(sculpt_sprite_frame(fr), (f * 112, r * 112))
        sheet.save(out, optimize=True)
    print("6 Ennemis 64x64 & 8 Boss Studio 112x112 OK.")


# ---------------------------------------------------------------------------
# PROPS DÉTAILLÉS
# ---------------------------------------------------------------------------

def generate_studio_props(force: bool = False):
    # ghost_tram.png (160x88) — Tramway 1924 néo-victorien indigo & laiton, pantographe, phare doré & roues à rayons
    out_tram = PX_DIR / "props" / "ghost_tram.png"
    if not out_tram.exists() or force:
        im = Image.new("RGBA", (160, 88), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        gold = (224, 188, 114, 255)
        brass_sh = (138, 106, 54, 255)
        body_top = (36, 52, 86, 245)
        body_bot = (20, 30, 56, 245)
        # Ombre portée sous les rails
        d.ellipse([10, 74, 150, 85], fill=(6, 10, 20, 140))
        # Pantographe sur le toit
        d.line([(66, 10), (76, 2), (86, 10)], fill=gold, width=2)
        d.line([(68, 2), (84, 2)], fill=(242, 232, 198, 255), width=2)
        # Toiture clerestory bombée
        d.rounded_rectangle([16, 10, 144, 19], radius=4, fill=(44, 62, 100, 248), outline=gold, width=2)
        # Caisse du tramway à deux tons & moulures laiton
        d.rounded_rectangle([8, 18, 152, 72], radius=6, fill=body_top, outline=gold, width=2)
        d.rectangle([10, 50, 150, 70], fill=body_bot)
        d.line([(9, 50), (151, 50)], fill=gold, width=2)
        # Fenêtres cintrées illuminées + reflets diagonaux
        for wx in range(18, 136, 22):
            d.chord([wx, 22, wx + 16, 32], 180, 360, fill=(138, 212, 252, 230), outline=gold)
            d.rectangle([wx, 27, wx + 16, 46], fill=(138, 212, 252, 220), outline=gold)
            d.line([(wx + 3, 29), (wx + 11, 43)], fill=(238, 250, 255, 220), width=2)
        # Plaques dorées "13" aux flancs & bogies à rayons
        d.rectangle([66, 54, 94, 66], fill=brass_sh, outline=gold)
        for bx in (32, 126):
            d.ellipse([bx - 9, 66, bx + 9, 82], fill=(20, 22, 32, 255), outline=gold, width=2)
            d.line([(bx - 6, 74), (bx + 6, 74)], fill=brass_sh)
            d.line([(bx, 68), (bx, 80)], fill=brass_sh)
        # Phare frontal doré + halo lumineux
        d.ellipse([3, 46, 14, 58], fill=(255, 234, 158, 255), outline=gold, width=2)
        im.save(out_tram, optimize=True)

    # memory_chest.png (44x44) — Coffret reliquaire acajou & laiton à fermoir cristallin cyan
    out_chest = PX_DIR / "props" / "memory_chest.png"
    if not out_chest.exists() or force:
        im = Image.new("RGBA", (44, 44), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        gold = (228, 194, 118, 255)
        mahog = (58, 34, 48, 255)
        mahog_hi = (88, 52, 72, 255)
        d.ellipse([7, 33, 37, 41], fill=(8, 10, 18, 140))
        d.chord([6, 10, 38, 26], 180, 360, fill=mahog_hi, outline=gold, width=2)
        d.rounded_rectangle([6, 18, 38, 36], radius=3, fill=mahog, outline=gold, width=2)
        # Sangles métalliques verticales + bande horizontale
        d.line([(13, 13), (13, 35)], fill=gold, width=2)
        d.line([(31, 13), (31, 35)], fill=gold, width=2)
        d.line([(6, 22), (38, 22)], fill=gold, width=2)
        # Fermoir cristallin lumineux + fumerolles d'argent
        d.polygon([(22, 17), (27, 23), (22, 29), (17, 23)], fill=(124, 226, 255, 255), outline=gold)
        d.point([(21, 21), (10, 8), (34, 7), (22, 5)], fill=(230, 248, 255, 235))
        im.save(out_chest, optimize=True)

    # diurne_frozen.png (44x56) — Silhouette néo-victorienne Diurne figée en verre de porcelaine bleuté
    out_d = PX_DIR / "props" / "diurne_frozen.png"
    if not out_d.exists() or force:
        im = Image.new("RGBA", (44, 56), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        ice_edge = (212, 234, 255, 230)
        ice_body = (120, 148, 188, 190)
        ice_dark = (74, 98, 138, 195)
        # Halo givré au sol
        d.ellipse([9, 46, 35, 54], fill=(10, 16, 30, 120), outline=(140, 200, 245, 110))
        # Manteau long drapé figé & écharpe
        d.polygon([(22, 19), (33, 30), (31, 50), (13, 50), (11, 30)], fill=ice_body, outline=ice_edge)
        d.polygon([(22, 20), (30, 32), (28, 49), (22, 49)], fill=ice_dark)
        d.polygon([(16, 20), (28, 20), (25, 27), (14, 27)], fill=(168, 198, 234, 210), outline=ice_edge)
        # Tête + cheveux/chapeau suggérés
        d.ellipse([15, 6, 29, 20], fill=(158, 184, 222, 205), outline=ice_edge)
        d.arc([15, 5, 29, 14], 180, 360, fill=(224, 242, 255, 220), width=2)
        # Cristaux de pluie suspendus autour du Diurne
        for px, py in [(8, 14), (35, 18), (6, 34), (37, 36)]:
            d.line([(px, py), (px, py + 3)], fill=(190, 232, 255, 220))
        im.save(out_d, optimize=True)

    # quest_portal.png (56x56) — Faille sablier gothique à anneaux runiques or/cyan & éclats en lévitation
    out_p = PX_DIR / "props" / "quest_portal.png"
    if not out_p.exists() or force:
        im = Image.new("RGBA", (56, 56), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        d.ellipse([4, 4, 52, 52], fill=(16, 34, 68, 165), outline=(114, 216, 255, 245), width=2)
        d.ellipse([11, 11, 45, 45], outline=(232, 198, 118, 245), width=2)
        d.ellipse([17, 17, 39, 39], fill=(24, 56, 98, 190), outline=(168, 236, 255, 225))
        # Motif sablier & noyau losange central
        d.polygon([(20, 14), (36, 14), (28, 28)], outline=(232, 198, 118, 235))
        d.polygon([(28, 28), (36, 42), (20, 42)], outline=(232, 198, 118, 235))
        d.polygon([(28, 16), (36, 28), (28, 40), (20, 28)], fill=(176, 238, 255, 235))
        d.polygon([(28, 21), (32, 28), (28, 35), (24, 28)], fill=(255, 248, 220, 245))
        im.save(out_p, optimize=True)
    print("Props Studio V5.0 OK.")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--only", type=str, default="all", help="Comma-separated: maps,ui,chars,bosses,props or all")
    args = ap.parse_args()

    targets = {t.strip().lower() for t in args.only.split(",") if t.strip()}
    run_all = ("all" in targets)

    chars = json.loads((DATA_DIR / "characters.json").read_text(encoding="utf-8"))["characters"]
    if run_all or "maps" in targets:
        generate_studio_maps(force=args.force)
    if run_all or "ui" in targets:
        generate_studio_ui_bgs(force=args.force)
    if run_all or "chars" in targets:
        generate_studio_characters(chars, force=args.force)
    if run_all or "bosses" in targets:
        generate_studio_enemies_and_bosses(force=args.force)
    if run_all or "props" in targets:
        generate_studio_props(force=args.force)


if __name__ == "__main__":
    main()
