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
                # Ciel visible par les hautes verrières
                sky_top = (0.04, 0.07, 0.16) if white else (0.28, 0.39, 0.56)
                sky_bot = (0.11, 0.19, 0.34) if white else (0.58, 0.64, 0.72)
                fill_dither_grad(arr, 0, 128, 0, w, sky_top, sky_bot, 0.04)
                # Parquet chevrons chaleureux sur toute la salle (y: 120..360)
                wood_top = (0.14, 0.10, 0.09) if white else (0.24, 0.16, 0.12)
                wood_bot = (0.09, 0.07, 0.08) if white else (0.17, 0.11, 0.09)
                fill_dither_grad(arr, 120, h, 0, w, wood_top, wood_bot, 0.03)
                im = arr_to_im(arr)
                d = ImageDraw.Draw(im)

                # Lames de parquet texturées en chevrons doux
                plank_dark = (22, 16, 15, 255) if white else (38, 24, 18, 255)
                plank_hi = (54, 42, 46, 255) if white else (88, 60, 44, 255)
                for y in range(124, h, 12):
                    d.line([(0, y), (w, y)], fill=plank_dark)
                    off = (y // 12) % 2 * 24
                    for x in range(16 + off, w, 48):
                        d.line([(x, y), (x, min(h - 1, y + 11))], fill=plank_dark)
                        if (x + y) % 3 == 0:
                            d.line([(x + 4, y + 2), (x + 20, y + 2)], fill=plank_hi)

                # Mur boisé et arcade gothique (y: 0..124)
                wall_c = (26, 30, 46, 255) if white else (48, 38, 34, 255)
                trim_g = (196, 164, 102, 255)
                d.rectangle([0, 0, w, 20], fill=(16, 18, 28, 255))
                d.rectangle([0, 114, w, 124], fill=(42, 30, 26, 255), outline=trim_g)

                # Gauche : Hautes bibliothèques remplies de grimoires colorés (x: 10..216, y: 18..116)
                for bx in (14, 82, 150):
                    d.rectangle([bx, 18, bx + 62, 116], fill=(42, 26, 20, 255), outline=trim_g)
                    for row_y in range(28, 106, 18):
                        d.rectangle([bx + 4, row_y + 11, bx + 58, row_y + 14], fill=(74, 48, 34, 255))
                        cx = bx + 5
                        while cx < bx + 54:
                            bw = rng.randint(4, 7)
                            bh = rng.randint(9, 13)
                            bcol = rng.choice([(138, 42, 48, 255), (44, 76, 118, 255), (166, 136, 72, 255), (62, 92, 74, 255), (96, 56, 88, 255)])
                            if white:
                                bcol = mix_rgba(bcol, (20, 28, 52, 255), 0.25)
                            d.rectangle([cx, row_y + 12 - bh, cx + bw - 1, row_y + 11], fill=bcol)
                            cx += bw + 1

                # Centre : 3 hautes fenêtres cintrées donnant sur le ciel de Val-d'Orphée (x: 230..434, y: 14..114)
                d.rectangle([222, 16, 442, 114], fill=wall_c)
                for wx in (236, 306, 376):
                    win_col = (44, 72, 128, 255) if white else (165, 195, 224, 255)
                    d.chord([wx, 18, wx + 54, 60], 180, 360, fill=win_col, outline=trim_g, width=2)
                    d.rectangle([wx, 38, wx + 54, 112], fill=win_col, outline=trim_g, width=2)
                    d.line([(wx + 27, 22), (wx + 27, 112)], fill=trim_g, width=2)
                    d.line([(wx, 68), (wx + 54, 68)], fill=trim_g)

                # Droite : Alcôve vitrée du Tramway Fantôme (x: 458..630, y: 18..116)
                d.rectangle([456, 18, 632, 116], fill=(16, 22, 36, 255), outline=trim_g)
                d.line([(462, 82), (628, 82)], fill=(120, 136, 160, 255), width=2)
                d.line([(462, 96), (628, 96)], fill=(120, 136, 160, 255), width=2)
                for tx in range(472, 626, 16):
                    d.line([(tx, 78), (tx, 100)], fill=(78, 56, 40, 255), width=2)

                # Grand tapis central bordeaux & filigrane or (zone praticable y: 162..326)
                rug = (72, 24, 42, 255) if white else (106, 34, 52, 255)
                rug_in = (52, 20, 36, 255) if white else (82, 26, 44, 255)
                d.rounded_rectangle([146, 164, 494, 326], radius=8, fill=rug, outline=trim_g, width=2)
                d.rounded_rectangle([160, 176, 480, 314], radius=5, fill=rug_in, outline=(218, 186, 116, 255), width=1)
                d.ellipse([268, 196, 372, 294], outline=trim_g, width=2)
                d.polygon([(320, 206), (356, 245), (320, 284), (284, 245)], outline=(140, 184, 232, 255))

                # Plantes & lanternes murales
                for px in (22, 608):
                    d.ellipse([px - 10, 122, px + 10, 138], fill=(102, 74, 44, 255), outline=(22, 18, 18, 255))
                    d.ellipse([px - 16, 98, px + 16, 126], fill=(38, 84, 56, 255))
                    d.ellipse([px - 11, 94, px + 11, 118], fill=(58, 116, 74, 255))
                for lx in (226, 446):
                    draw_lantern_post(d, lx, 124, 44, (255, 208, 118, 255))

                arr = im_to_arr(im)
                fnoise = fbm_noise(h, w, 101 + (1 if white else 0), (10, 24, 56))
                apply_region_noise(arr, 124, h, 0, w, fnoise, 0.055)
                add_ao_band(arr, 124, 146, 0, w, 0.42)
                add_ao_band(arr, 326, 338, 146, 494, 0.36)
                # Projets de vitrail colorés sur le parquet comme dans La Grande Verrière
                for idx_w, wx in enumerate((263, 333, 403)):
                    beam_c = (0.42 + 0.1 * (idx_w == 1), 0.66, 1.0) if white else (1.0, 0.86, 0.58)
                    add_beam(arr, wx, 42, wx - 16, 285, 34, 92, beam_c, 0.20 if white else 0.26)
                    add_glow(arr, wx - 10, 148, 26, 14, (0.48, 0.68, 1.0) if idx_w != 1 else (0.95, 0.76, 0.44), 0.24)
                for lx in (226, 446, 110, 560):
                    add_glow(arr, lx, 84, 48, 38, (1.0, 0.72, 0.34), 0.40)
                if white:
                    add_crystal_rain(arr, 101, 52)
                add_vignette(arr, 0.28)

            elif mid == "pont_brise":
                # Ciel crépusculaire / nocturne + silhouette dôme lointain
                fill_dither_grad(arr, 0, 82, 0, w, (0.04, 0.06, 0.14) if white else (0.18, 0.25, 0.42), (0.11, 0.18, 0.34) if white else (0.44, 0.48, 0.62), 0.04)
                add_water_surface(arr, 260, h, 0, w, (0.03, 0.07, 0.15), (0.06, 0.13, 0.24), [110, 230, 410, 530], (1.0, 0.76, 0.38) if not white else (0.55, 0.82, 1.0), 302, white)
                im = arr_to_im(arr)
                d = ImageDraw.Draw(im)

                # Silhouette lointaine du Dôme de la Grande Verrière sur la ligne d'horizon
                sil = (18, 24, 44, 255) if white else (44, 52, 78, 255)
                d.chord([250, 14, 390, 96], 180, 360, fill=sil, outline=(120, 142, 186, 255))
                for tx in (80, 150, 470, 550):
                    d.rectangle([tx, 34, tx + 24, 78], fill=sil)
                    d.polygon([(tx - 3, 34), (tx + 12, 16), (tx + 27, 34)], fill=sil)

                # Tablier du Pont de pierre humide (y: 80..260)
                stone = hex_rgba("#273348") if white else hex_rgba("#465570")
                draw_stone_tiles(d, 0, 82, w, 256, stone, rng, step_y=15, step_x=30)

                # Faille de verre cristallin au milieu du pont (x: 256..384)
                glass_base = (38, 68, 108, 255) if white else (88, 134, 178, 255)
                d.polygon([(268, 82), (376, 82), (358, 256), (252, 256)], fill=glass_base, outline=(198, 224, 255, 255))
                for gx in range(264, 368, 22):
                    d.line([(gx, 84), (gx - 12, 254)], fill=(158, 206, 248, 255))
                d.line([(295, 110), (336, 175), (308, 232)], fill=(255, 244, 210, 255), width=2)

                # Parapets ouvragés haut et bas
                gold = (192, 162, 98, 255)
                for py in (70, 248):
                    d.rectangle([0, py, w, py + 12], fill=(24, 30, 44, 255), outline=gold)
                    for px in range(12, w, 24):
                        d.rectangle([px, py + 2, px + 8, py + 10], fill=(42, 54, 78, 255))

                for lx in (110, 230, 410, 530):
                    draw_lantern_post(d, lx, 82, 42, (255, 212, 126, 255))

                arr = im_to_arr(im)
                fnoise = fbm_noise(h, w, 303, (12, 30, 64))
                apply_region_noise(arr, 82, 248, 0, w, fnoise, 0.065)
                add_ao_band(arr, 82, 98, 0, w, 0.38)
                add_ao_band(arr, 236, 248, 0, w, 0.35, reverse=True)
                for lx in (110, 230, 410, 530):
                    add_glow(arr, lx, 44, 54, 44, (1.0, 0.74, 0.36), 0.45)
                add_glow(arr, 316, 170, 76, 70, (0.48, 0.85, 1.0), 0.34 if white else 0.18)
                add_crystal_rain(arr, 303, 95 if white else 28)
                add_vignette(arr, 0.28)

            elif mid == "quartier_ivoire":
                # Mur supérieur du Pavillon Valserose avec miroirs fêlés
                fill_dither_grad(arr, 0, 112, 0, w, (0.09, 0.06, 0.12) if white else (0.20, 0.14, 0.22), (0.14, 0.10, 0.18) if white else (0.28, 0.20, 0.30), 0.03)
                fill_dither_grad(arr, 112, h, 0, w, (0.14, 0.12, 0.19) if white else (0.26, 0.24, 0.31), (0.09, 0.08, 0.13) if white else (0.19, 0.17, 0.23), 0.03)
                im = arr_to_im(arr)
                d = ImageDraw.Draw(im)

                # Damier marbre ivoire / ardoise en perspective douce
                tile_w, tile_h = 32, 20
                ivory = (164, 156, 176, 255) if white else (218, 208, 198, 255)
                slate = (38, 36, 54, 255) if white else (62, 56, 72, 255)
                gold = (212, 178, 108, 255)
                for r_i, y in enumerate(range(114, h, tile_h)):
                    for c_i, x in enumerate(range(0, w, tile_w)):
                        col = ivory if (r_i + c_i) % 2 == 0 else slate
                        col = hue_shift_tone(col, 0.94 + rng.random() * 0.10)
                        d.rectangle([x, y, x + tile_w - 1, y + tile_h - 1], fill=col, outline=(26, 24, 34, 255))

                # Long tapis cramoisi brodé d'or au centre
                carm = (84, 20, 52, 255) if white else (118, 26, 62, 255)
                d.rectangle([238, 106, 402, h - 1], fill=carm, outline=gold, width=2)
                d.rectangle([248, 112, 392, h - 1], outline=(238, 210, 148, 255))

                # Colonnes et 5 Grands Miroirs dorés fêlés le long du mur supérieur
                d.rectangle([0, 106, w, 114], fill=(44, 28, 38, 255), outline=gold)
                for mx in (54, 174, 294, 414, 534):
                    mcol = (98, 86, 138, 255) if white else (164, 156, 196, 255)
                    d.chord([mx, 14, mx + 52, 52], 180, 360, fill=mcol, outline=gold, width=2)
                    d.rectangle([mx, 32, mx + 52, 104], fill=mcol, outline=gold, width=2)
                    # Fêlures dorées kintsugi dans les miroirs
                    d.line([(mx + 10, 38), (mx + 28, 66), (mx + 18, 94)], fill=(242, 224, 178, 255), width=1)
                    d.line([(mx + 28, 66), (mx + 44, 78)], fill=(242, 224, 178, 255), width=1)

                arr = im_to_arr(im)
                fnoise = fbm_noise(h, w, 404, (14, 32, 64))
                apply_region_noise(arr, 114, h, 0, w, fnoise, 0.055)
                add_ao_band(arr, 114, 134, 0, w, 0.36)
                for mx in (80, 200, 320, 440, 560):
                    add_beam(arr, mx, 40, mx, 250, 28, 62, (0.85, 0.72, 1.0) if white else (1.0, 0.88, 0.70), 0.16)
                    add_glow(arr, mx, 62, 42, 36, (0.88, 0.72, 0.98), 0.25)
                if white:
                    add_crystal_rain(arr, 404, 55)
                add_vignette(arr, 0.25)

            elif mid == "quais_brume":
                # Brume portuaire + entrepôt 9-B + eau sombre en bas
                fill_dither_grad(arr, 0, 88, 0, w, (0.04, 0.08, 0.13) if white else (0.16, 0.24, 0.31), (0.09, 0.16, 0.24) if white else (0.34, 0.42, 0.49), 0.05)
                add_water_surface(arr, 248, h, 0, w, (0.03, 0.06, 0.11), (0.05, 0.12, 0.20), [96, 260, 430, 560], (1.0, 0.72, 0.30), 505, white)
                im = arr_to_im(arr)
                d = ImageDraw.Draw(im)

                # Planches de bois vieillies du quai (y: 84..250)
                plank_base = (48, 38, 32, 255) if white else (76, 58, 46, 255)
                for py in range(84, 248, 10):
                    col = hue_shift_tone(plank_base, 0.88 + rng.random() * 0.24)
                    d.rectangle([0, py, w, py + 9], fill=col, outline=(22, 18, 16, 255))
                    for nx in range(24 + (py % 3) * 18, w, 64):
                        d.point([(nx, py + 3), (nx, py + 6)], fill=(18, 16, 18, 255))
                        d.line([(nx + 4, py), (nx + 4, py + 9)], fill=(22, 18, 16, 255))

                # Entrepôt 9-B (haut droite) & Caisses portuaires (haut gauche)
                d.rectangle([450, 14, 626, 98], fill=(24, 34, 46, 255), outline=(92, 178, 212, 255))
                d.rectangle([498, 42, 578, 98], fill=(12, 22, 34, 255), outline=(120, 224, 245, 255), width=2)
                for cx_x in (26, 78, 134):
                    d.rectangle([cx_x, 48, cx_x + 42, 92], fill=(68, 46, 30, 255), outline=(24, 18, 14, 255))
                    d.line([(cx_x, 48), (cx_x + 42, 92)], fill=(48, 32, 20, 255))
                    d.line([(cx_x + 42, 48), (cx_x, 92)], fill=(48, 32, 20, 255))

                # Pilotis en bois dans l'eau
                for px in (48, 178, 320, 462, 594):
                    d.rectangle([px - 6, 240, px + 6, 286], fill=(34, 24, 18, 255), outline=(14, 12, 12, 255))
                for lx in (96, 260, 430):
                    draw_lantern_post(d, lx, 88, 44, (255, 192, 96, 255))

                arr = im_to_arr(im)
                fnoise = fbm_noise(h, w, 606, (10, 26, 56))
                apply_region_noise(arr, 84, 248, 0, w, fnoise, 0.07)
                add_ao_band(arr, 84, 102, 0, w, 0.40)
                for lx in (96, 260, 430):
                    add_glow(arr, lx, 48, 56, 44, (1.0, 0.66, 0.25), 0.45)
                add_glow(arr, 538, 74, 78, 56, (0.35, 0.88, 1.0), 0.42)
                add_crystal_rain(arr, 606, 90 if white else 30)
                add_vignette(arr, 0.30)

            elif mid == "basse_horloge":
                # Arches de cuivre en haut + sol de verre obsidian laissant voir des rouages dorés
                fill_dither_grad(arr, 0, 96, 0, w, (0.04, 0.08, 0.14) if white else (0.12, 0.16, 0.24), (0.08, 0.14, 0.22), 0.03)
                fill_dither_grad(arr, 96, h, 0, w, (0.05, 0.10, 0.18), (0.03, 0.06, 0.12), 0.03)
                im = arr_to_im(arr)
                d = ImageDraw.Draw(im)

                # Immenses rouages de laiton enfouis sous le verre
                brass = (132, 98, 48, 255)
                brass_hi = (196, 158, 86, 255)
                for gx, gy, gr in [(140, 210, 68), (500, 210, 74), (320, 215, 112)]:
                    d.ellipse([gx - gr, gy - gr, gx + gr, gy + gr], outline=brass, width=6)
                    for a in range(0, 360, 20):
                        rad = math.radians(a)
                        d.line([(gx + math.cos(rad) * (gr - 6), gy + math.sin(rad) * (gr - 6)),
                                (gx + math.cos(rad) * (gr + 8), gy + math.sin(rad) * (gr + 8))], fill=brass_hi, width=3)
                        if gx == 320 and a % 40 == 0:
                            d.line([(gx, gy), (gx + math.cos(rad) * (gr - 10), gy + math.sin(rad) * (gr - 10))], fill=brass, width=2)

                # Grand astrolabe central 03h59 avec méridiens cyan
                cyan = (92, 225, 230, 255)
                d.ellipse([236, 131, 404, 299], fill=(12, 22, 38, 255), outline=brass_hi, width=3)
                d.ellipse([254, 149, 386, 281], outline=cyan, width=2)
                d.ellipse([284, 179, 356, 251], outline=brass_hi, width=1)
                # Aiguilles figées sur 03h59
                d.line([(320, 215), (368, 226)], fill=brass_hi, width=4)
                d.line([(320, 215), (312, 142)], fill=(240, 250, 255, 255), width=2)
                d.line([(32, 215), (236, 215)], fill=cyan, width=1)
                d.line([(404, 215), (608, 215)], fill=cyan, width=1)

                # Parapet de cuivre supérieur et réverbères
                d.rectangle([0, 0, w, 86], fill=(22, 26, 38, 255))
                d.rectangle([0, 84, w, 92], fill=brass_hi)
                for ax in range(40, w, 110):
                    d.chord([ax, 12, ax + 64, 68], 180, 360, fill=(18, 42, 62, 255), outline=brass_hi, width=2)
                    d.rectangle([ax, 40, ax + 64, 84], fill=(18, 42, 62, 255), outline=brass_hi, width=2)

                arr = im_to_arr(im)
                fnoise = fbm_noise(h, w, 707, (12, 30, 64))
                apply_region_noise(arr, 92, h, 0, w, fnoise, 0.055)
                add_ao_band(arr, 92, 114, 0, w, 0.42)
                add_glow(arr, 320, 215, 115, 95, (0.36, 0.88, 0.92), 0.35)
                add_glow(arr, 320, 215, 48, 44, (1.0, 0.85, 0.45), 0.38)
                for ax in range(72, w, 110):
                    add_glow(arr, ax, 52, 42, 34, (0.38, 0.86, 0.94), 0.28)
                if white:
                    add_crystal_rain(arr, 707, 50, tint=(0.55, 0.95, 1.0))
                add_vignette(arr, 0.28)

            elif mid == "quai_13":
                # Gare inondée de 1924 — bassin miroir étoilé en bas + double voie ferrée + quai lumineux
                fill_dither_grad(arr, 0, 86, 0, w, (0.03, 0.04, 0.11), (0.08, 0.12, 0.24), 0.04)
                add_water_surface(arr, 246, h, 0, w, (0.02, 0.04, 0.10), (0.05, 0.09, 0.20), [120, 320, 520], (0.98, 0.84, 0.56), 909, True)
                im = arr_to_im(arr)
                d = ImageDraw.Draw(im)

                # Quai de pierre 1924 (y: 84..246)
                stone = (36, 44, 64, 255) if white else (54, 62, 82, 255)
                draw_stone_tiles(d, 0, 84, w, 246, stone, rng, step_y=16, step_x=32)

                # Verrière de quai & poteaux en fonte en haut (y: 0..84)
                gold = (206, 174, 112, 255)
                d.rectangle([0, 78, w, 86], fill=(22, 24, 34, 255), outline=gold)
                for ax in range(28, w, 120):
                    d.chord([ax, 10, ax + 88, 66], 180, 360, outline=(120, 148, 198, 255), width=2)
                    d.line([(ax, 38), (ax, 82)], fill=(40, 48, 66, 255), width=4)

                # Double voie ferrée 1924 traversant horizontalement le quai
                for rx in range(8, w, 20):
                    d.rectangle([rx, 144, rx + 7, 190], fill=(64, 44, 34, 255), outline=(22, 18, 16, 255))
                for ry in (150, 180):
                    d.rectangle([0, ry, w, ry + 4], fill=(142, 156, 178, 255), outline=(28, 34, 46, 255))
                    d.line([(0, ry + 1), (w, ry + 1)], fill=(226, 236, 250, 255))

                for lx in (120, 320, 520):
                    draw_lantern_post(d, lx, 84, 44, (255, 220, 148, 255))

                # Pétales dorés dérivants sur les rails et l'eau
                for _ in range(42):
                    px = rng.randint(20, w - 20)
                    py = rng.randint(96, h - 18)
                    d.rectangle([px, py, px + 2, py + 1], fill=(242, 208, 126, 255))

                arr = im_to_arr(im)
                fnoise = fbm_noise(h, w, 1313, (10, 26, 58))
                apply_region_noise(arr, 84, 246, 0, w, fnoise, 0.07)
                add_ao_band(arr, 84, 102, 0, w, 0.44)
                add_ao_band(arr, 190, 206, 0, w, 0.36)
                # Reflet inversé du croissant de lune dans le bassin du bas
                add_glow(arr, 430, 304, 28, 20, (0.85, 0.92, 1.0), 0.58)
                for lx in (120, 320, 520):
                    add_glow(arr, lx, 46, 58, 44, (1.0, 0.80, 0.44), 0.44)
                add_crystal_rain(arr, 1313, 100 if white else 35, tint=(0.72, 0.88, 1.0))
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
    coat_hi = hue_shift_tone(coat, 1.28, 0.35)
    coat_sh = hue_shift_tone(coat, 0.64, -0.35)
    trim = hex_rgba(sp["trim"])
    accent = hex_rgba(sp["accent"])
    hair = hex_rgba(sp["hair"])
    hair_sh = hue_shift_tone(hair, 0.72, -0.3)
    hair_hi = hue_shift_tone(hair, 1.24, 0.35)
    skin = hex_rgba(sp["skin"])
    skin_sh = hue_shift_tone(skin, 0.84, -0.2)
    eye = hex_rgba(sp["eye"])
    outline = (16, 18, 28, 255)
    glow = hex_rgba(DISC_GLOW[c["discipline"]], 230)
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
            d.rounded_rectangle([14, 46, 50, 56], radius=4, fill=coat, outline=outline)
            d.ellipse([9, 41, 25, 55], fill=hair, outline=outline)
            d.ellipse([13, 44, 22, 52], fill=skin)
            return img

    # Ombre douce au sol
    d.ellipse([18, 54, 46, 61], fill=(6, 8, 16, 130))
    if state == "dash":
        d.ellipse([5, 19, 24, 52], fill=(glow[0], glow[1], glow[2], 78))

    cx = 32 + lean_x
    hy = 9 + bob

    # Arrière-plan cheveux longs / cape
    if sp["style"] in ("long", "wavy", "twin", "ponytail"):
        d.polygon([
            (cx - 12, hy + 9), (cx + 12, hy + 9),
            (cx + 14 + cape_wave, hy + 34), (cx - 14 + cape_wave, hy + 34),
        ], fill=hair_sh, outline=outline)
        if sp["style"] == "twin":
            d.ellipse([cx - 16 + cape_wave, hy + 10, cx - 9 + cape_wave, hy + 32], fill=hair, outline=outline)
            d.ellipse([cx + 9 + cape_wave, hy + 10, cx + 16 + cape_wave, hy + 32], fill=hair, outline=outline)

    # Bottes & jambes
    lx = cx - 7 + step_l // 2
    rx = cx + 2 + step_r // 2
    boot_col = hue_shift_tone(coat, 0.55, -0.3)
    d.rectangle([lx, 47 + bob, lx + 4, 55], fill=boot_col, outline=outline)
    d.rectangle([rx, 47 + bob, rx + 4, 55], fill=boot_col, outline=outline)
    d.rectangle([lx - 1, 53, lx + 5, 57], fill=outline)
    d.rectangle([rx, 53, rx + 6, 57], fill=outline)
    px[lx + 1, 54] = accent
    px[rx + 3, 54] = accent

    # Manteau / robe à 5 tons hue-shifted avec plis et revers
    d.polygon([
        (cx - 9, hy + 20), (cx + 9, hy + 20),
        (cx + 13 + cape_wave // 2, hy + 41), (cx - 13 + cape_wave // 2, hy + 41),
    ], fill=coat, outline=outline)
    d.polygon([(cx - 4, hy + 20), (cx + 4, hy + 20), (cx + 3, hy + 34), (cx - 3, hy + 34)], fill=trim)
    d.line([(cx - 8, hy + 30), (cx + 8, hy + 30)], fill=accent, width=2)
    d.rectangle([cx - 1, hy + 29, cx + 1, hy + 31], fill=(255, 245, 210, 255))
    d.line([(cx - 9, hy + 22), (cx - 11, hy + 39)], fill=coat_sh, width=2)
    d.line([(cx + 8, hy + 22), (cx + 10, hy + 39)], fill=coat_hi, width=2)
    if sp["extra"] == "fur_collar":
        d.rounded_rectangle([cx - 11, hy + 18, cx + 11, hy + 23], radius=2, fill=hex_rgba("#9BA3B0"), outline=outline)
    elif sp["extra"] == "amber_core":
        d.rectangle([cx - 2, hy + 23, cx + 2, hy + 27], fill=hex_rgba("#F0A840"), outline=outline)
    elif sp["extra"] == "capelet":
        d.polygon([(cx - 11, hy + 20), (cx + 11, hy + 20), (cx + 13, hy + 29), (cx - 13, hy + 29)], fill=coat_hi, outline=outline)
    elif sp["extra"] == "apron":
        d.rectangle([cx - 5, hy + 28, cx + 5, hy + 40], fill=trim, outline=outline)

    # Tête chibi 32-bit expressive (~24x22 px)
    d.ellipse([cx - 12, hy, cx + 12, hy + 22], fill=skin, outline=outline)
    d.arc([cx - 11, hy + 13, cx + 11, hy + 20], 18, 162, fill=skin_sh)
    # Roseur joue
    px[cx - 8, hy + 15] = mix_rgba(skin, (235, 130, 140, 255), 0.35)
    px[cx + 8, hy + 15] = mix_rgba(skin, (235, 130, 140, 255), 0.35)

    # Yeux 5x5 anime avec cils et éclat blanc
    if state == "hurt" or blink:
        d.line([(cx - 8, hy + 12), (cx - 3, hy + 13)], fill=outline, width=1)
        d.line([(cx + 3, hy + 13), (cx + 8, hy + 12)], fill=outline, width=1)
    elif sp["extra"] == "blindfold":
        d.rectangle([cx - 11, hy + 9, cx + 11, hy + 15], fill=hex_rgba("#1B263B"), outline=accent)
    else:
        for ex in (cx - 7, cx + 3):
            d.rectangle([ex, hy + 10, ex + 3, hy + 14], fill=eye)
            d.line([(ex - 1, hy + 9), (ex + 4, hy + 9)], fill=outline)
            px[ex, hy + 10] = (255, 255, 255, 255)
            px[ex + 2, hy + 13] = hue_shift_tone(eye, 1.35, 0.3)
            px[ex + 1, hy + 11] = hue_shift_tone(eye, 0.55, -0.3)
        if sp["extra"] == "glasses":
            d.rectangle([cx - 8, hy + 9, cx - 2, hy + 15], outline=accent)
            d.rectangle([cx + 2, hy + 9, cx + 8, hy + 15], outline=accent)
            d.line([(cx - 2, hy + 12), (cx + 2, hy + 12)], fill=accent)
        elif sp["extra"] == "monocle":
            d.rectangle([cx + 2, hy + 9, cx + 8, hy + 15], outline=accent)
        if sp["extra"] in ("kintsugi", "kintsugi_butterflies"):
            px[cx + 7, hy + 16] = accent
            px[cx + 8, hy + 17] = accent

    # Cheveux avant volumineux avec dégradé & mèches signature
    d.arc([cx - 12, hy - 2, cx + 12, hy + 14], 180, 360, fill=hair, width=6)
    d.rectangle([cx - 11, hy + 1, cx + 11, hy + 7], fill=hair)
    d.line([(cx - 10, hy + 3), (cx - 11, hy + 13)], fill=hair, width=2)
    d.line([(cx + 9, hy + 3), (cx + 10, hy + 13)], fill=hair, width=2)
    d.line([(cx - 5, hy + 2), (cx - 6, hy + 10)], fill=hair_hi)
    d.line([(cx + 3, hy + 2), (cx + 4, hy + 10)], fill=hair_hi)
    d.line([(cx - 8, hy + 1), (cx + 8, hy + 1)], fill=hair_hi)
    if sp["extra"] in ("ribbon_streak", "scarf_streak", "white_temples"):
        d.line([(cx + 1, hy + 1), (cx + 2, hy + 10)], fill=(242, 246, 252, 255), width=2)
    if sp["extra"] in ("ribbon_streak", "ribbon_azur"):
        d.rectangle([cx + 6, hy + 1, cx + 13, hy + 5], fill=accent, outline=outline)
    elif sp["extra"] == "rose_crown":
        d.ellipse([cx + 5, hy - 1, cx + 12, hy + 6], fill=(28, 16, 24, 255), outline=accent)
    elif sp["extra"] == "goggles":
        d.rectangle([cx - 9, hy + 1, cx - 2, hy + 5], fill=hex_rgba("#5CE1E6"), outline=outline)
        d.rectangle([cx + 2, hy + 1, cx + 9, hy + 5], fill=hex_rgba("#5CE1E6"), outline=outline)
    elif sp["extra"] == "rail_cap":
        d.rectangle([cx - 12, hy - 2, cx + 13, hy + 4], fill=coat, outline=outline)
    elif sp["extra"] == "scarf_streak":
        d.rectangle([cx - 9, hy + 19, cx + 9, hy + 23], fill=trim, outline=outline)

    # Bras & arme signature détaillée
    hand_col = hex_rgba("#F5F3EE") if sp["extra"] == "porcelain_hands" else skin
    d.rectangle([cx - 13, hy + 23, cx - 9, hy + 31], fill=coat_sh, outline=outline)
    wx = cx + 10
    wy = hy + 24 + arm_swing // 2
    d.rectangle([wx - 1, wy, wx + 3, wy + 5], fill=hand_col, outline=outline)

    w = sp["weapon"]
    swing_rot = -12 if arm_swing < 0 else 5
    if w in ("rapier", "blade", "compass", "keyblade", "needles"):
        d.line([(wx + 1, wy + 2), (wx + 17, wy - 13 + swing_rot // 2)], fill=trim, width=2)
        d.line([(wx + 2, wy + 1), (wx + 18, wy - 12 + swing_rot // 2)], fill=(255, 255, 255, 220))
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
        hi = hue_shift_tone(col, 1.32, 0.35)
        outline = (12, 14, 22, 255)
        beh = e["behavior"]
        for r, st in enumerate(["idle", "walk", "attack", "hurt"]):
            for f in range(4):
                fr = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
                d = ImageDraw.Draw(fr)
                bob = (f % 2) * 2 if st in ("idle", "walk") else (-3 if st == "attack" else 2)
                d.ellipse([16, 53, 48, 60], fill=(8, 10, 18, 130))
                if beh == "ranged_turret":
                    d.ellipse([14, 16 + bob, 50, 50 + bob], fill=dark, outline=hi, width=2)
                    d.ellipse([22, 24 + bob, 42, 42 + bob], fill=col, outline=outline)
                    d.ellipse([28, 30 + bob, 36, 36 + bob], fill=(240, 252, 255, 255))
                    d.line([(32, 8 + bob), (32, 16 + bob)], fill=hi, width=3)
                elif beh in ("combo_melee", "parry_bait"):
                    d.polygon([(32, 10 + bob), (46, 28 + bob), (42, 54), (22, 54), (18, 28 + bob)], fill=dark, outline=outline)
                    d.ellipse([23, 12 + bob, 41, 29 + bob], fill=hue_shift_tone(col, 0.85), outline=outline)
                    d.line([(42, 34 + bob), (56, 12 + bob)], fill=hi, width=3)
                    d.rectangle([26, 19 + bob, 30, 22 + bob], fill=(255, 240, 190, 255))
                    d.rectangle([34, 19 + bob, 38, 22 + bob], fill=(255, 240, 190, 255))
                else:
                    d.polygon([(32, 8 + bob), (46, 26 + bob), (42, 52), (32, 46), (22, 52), (18, 26 + bob)], fill=dark, outline=col)
                    d.ellipse([24, 18 + bob, 40, 34 + bob], fill=col)
                    d.ellipse([27, 23 + bob, 31, 27 + bob], fill=(255, 255, 255, 255))
                    d.ellipse([33, 23 + bob, 37, 27 + bob], fill=(255, 255, 255, 255))
                if st == "attack" and f in (1, 2):
                    d.arc([10, 10, 56, 54], -70, 70, fill=(255, 245, 200, 235), width=3)
                sheet.paste(fr, (f * 64, r * 64))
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
        outline = (10, 12, 20, 255)
        bid = b["id"]
        for r, st in enumerate(["idle", "walk", "attack", "phase2"]):
            for f in range(4):
                fr = Image.new("RGBA", (112, 112), (0, 0, 0, 0))
                d = ImageDraw.Draw(fr)
                bob = -3 if f in (1, 2) else 0
                d.ellipse([22, 95, 90, 107], fill=(6, 8, 16, 155))
                if st == "phase2":
                    d.ellipse([8, 8 + bob, 104, 100 + bob], outline=col, width=3)
                    d.ellipse([14, 14 + bob, 98, 94 + bob], outline=gold, width=1)

                if bid == "eclipse_de_verre":
                    # Ange-Cathédrale de verre fracturé + ailes vitrail kintsugi multi-facettes + couronne 03h59
                    flap = [-4, 0, 4, 0][f] if st in ("idle", "walk", "phase2") else (6 if f in (1, 2) else -2)
                    # Ailes vitrail composées (gauche & droite) avec facettes ombrées
                    d.polygon([(56, 40 + bob), (6, 10 + bob + flap), (16, 68 + bob)], fill=mid, outline=hi)
                    d.polygon([(56, 42 + bob), (14, 22 + bob + flap), (24, 58 + bob)], fill=col, outline=gold)
                    d.polygon([(56, 40 + bob), (106, 10 + bob + flap), (96, 68 + bob)], fill=mid, outline=hi)
                    d.polygon([(56, 42 + bob), (98, 22 + bob + flap), (88, 58 + bob)], fill=col, outline=gold)
                    # Nervures kintsugi
                    for wx in (-22, -36, 22, 36):
                        d.line([(56 + (wx // 3), 40 + bob), (56 + wx, 24 + bob + flap)], fill=gold, width=2)
                    # Halo double 03h59
                    d.ellipse([28, 6 + bob, 84, 62 + bob], outline=gold, width=2)
                    d.ellipse([34, 12 + bob, 78, 56 + bob], outline=hi, width=1)
                    # Robe prismatique à 3 facettes
                    d.polygon([(56, 14 + bob), (76, 48 + bob), (56, 95), (36, 48 + bob)], fill=dark, outline=hi)
                    d.polygon([(56, 18 + bob), (66, 48 + bob), (56, 90)], fill=mid)
                    d.line([(42, 46 + bob), (56, 68 + bob), (70, 46 + bob)], fill=gold, width=2)
                    # Tête / masque de porcelaine dorée + cœur kintsugi
                    d.ellipse([44, 21 + bob, 68, 43 + bob], fill=(244, 248, 255, 255), outline=gold, width=2)
                    d.line([(48, 24 + bob), (55, 34 + bob), (52, 42 + bob)], fill=gold, width=2)
                    d.ellipse([48, 30 + bob, 52, 33 + bob], fill=hi)
                    d.ellipse([60, 30 + bob, 64, 33 + bob], fill=hi)
                    d.ellipse([49, 52 + bob, 63, 66 + bob], fill=gold, outline=(255, 252, 230, 255))
                elif bid == "hadrien_rostand":
                    # Grand Horloger : roue d'astrolabe derrière lui + manteau structuré + cheveux & monocle
                    d.ellipse([18, 10 + bob, 94, 86 + bob], outline=gold, width=3)
                    for a in range(0, 360, 45):
                        ar = math.radians(a + f * 10)
                        d.line([(56, 48 + bob), (56 + math.cos(ar) * 38, 48 + bob + math.sin(ar) * 38)], fill=col, width=2)
                    d.rectangle([42, 84, 51, 96], fill=outline)
                    d.rectangle([61, 84, 70, 96], fill=outline)
                    d.polygon([(56, 28 + bob), (80, 46 + bob), (75, 90), (37, 90), (32, 46 + bob)], fill=dark, outline=outline)
                    d.polygon([(50, 34 + bob), (62, 34 + bob), (56, 66 + bob)], fill=mid)
                    d.line([(39, 64 + bob), (73, 64 + bob)], fill=gold, width=2)
                    d.ellipse([44, 18 + bob, 68, 40 + bob], fill=hex_rgba("#EAD5C8"), outline=outline)
                    d.arc([43, 15 + bob, 69, 32 + bob], 180, 360, fill=hex_rgba("#3D4454"), width=6)
                    d.rectangle([48, 25 + bob, 52, 29 + bob], fill=hi)
                    d.rectangle([60, 25 + bob, 65, 30 + bob], outline=gold)
                    d.line([(30, 62 + bob), (12, 22 + bob)], fill=hi, width=4)
                    d.line([(82, 62 + bob), (100, 22 + bob)], fill=hi, width=4)
                elif bid == "viktorien_orlov":
                    # Colosse impérial : manteau épaulé à fourrure, cheveux argentés balayés, espadon massif Glas
                    d.rectangle([38, 86, 51, 98], fill=outline)
                    d.rectangle([61, 86, 74, 98], fill=outline)
                    d.polygon([(26, 36 + bob), (86, 36 + bob), (90, 92), (22, 92)], fill=dark, outline=outline)
                    d.polygon([(46, 38 + bob), (66, 38 + bob), (56, 76 + bob)], fill=hex_rgba("#2A2D36"))
                    d.line([(26, 66 + bob), (86, 66 + bob)], fill=gold, width=3)
                    d.line([(28, 42 + bob), (25, 90)], fill=hex_rgba("#2A2D36"), width=3)
                    d.line([(84, 42 + bob), (87, 90)], fill=hex_rgba("#2A2D36"), width=3)
                    d.rounded_rectangle([22, 29 + bob, 90, 41 + bob], radius=5, fill=hex_rgba("#9BA3B0"), outline=outline)
                    d.ellipse([43, 13 + bob, 69, 35 + bob], fill=hex_rgba("#DFC3B0"), outline=outline)
                    d.arc([42, 10 + bob, 70, 27 + bob], 180, 360, fill=hex_rgba("#8B93A0"), width=7)
                    d.line([(44, 15 + bob), (42, 25 + bob)], fill=hex_rgba("#8B93A0"), width=3)
                    d.line([(68, 15 + bob), (70, 25 + bob)], fill=hex_rgba("#8B93A0"), width=3)
                    d.rectangle([48, 22 + bob, 52, 26 + bob], fill=hex_rgba("#D93829"))
                    d.rectangle([60, 22 + bob, 64, 26 + bob], fill=hex_rgba("#D93829"))
                    # Espadon Glas avec garde dorée
                    d.line([(76, 80 + bob), (105, 8 + bob)], fill=hex_rgba("#2E3440"), width=9)
                    d.line([(76, 80 + bob), (105, 8 + bob)], fill=gold, width=2)
                    d.line([(70, 68 + bob), (88, 76 + bob)], fill=gold, width=4)
                elif bid == "julien_delacroix":
                    # Maître de Gala blanc & pourpre + cheveux blonds + 3 cartes flottantes
                    d.polygon([(56, 26 + bob), (80, 46 + bob), (75, 93), (37, 93), (32, 46 + bob)], fill=hex_rgba("#EDEAE4"), outline=hex_rgba("#B01E28"))
                    d.polygon([(47, 28 + bob), (65, 28 + bob), (56, 66 + bob)], fill=hex_rgba("#B01E28"))
                    d.line([(36, 64 + bob), (76, 64 + bob)], fill=gold, width=2)
                    d.ellipse([44, 14 + bob, 68, 36 + bob], fill=hex_rgba("#EFE0D4"), outline=outline)
                    d.arc([43, 11 + bob, 69, 28 + bob], 180, 360, fill=hex_rgba("#D8C29D"), width=6)
                    d.rectangle([48, 21 + bob, 52, 25 + bob], fill=gold)
                    d.rectangle([60, 21 + bob, 64, 25 + bob], fill=gold)
                    for cx_c, cy_c in [(18, 34), (94, 34), (88, 62)]:
                        d.rectangle([cx_c - 6, cy_c + bob - 8, cx_c + 6, cy_c + bob + 8], fill=hex_rgba("#FAF8F2"), outline=gold)
                        d.polygon([(cx_c, cy_c + bob - 4), (cx_c + 3, cy_c + bob), (cx_c, cy_c + bob + 4), (cx_c - 3, cy_c + bob)], fill=hex_rgba("#B01E28"))
                elif bid == "isolde_keren":
                    # Grande Censeure aux ciseaux écarlates géants + chignon sombre
                    d.polygon([(56, 24 + bob), (78, 46 + bob), (74, 93), (38, 93), (34, 46 + bob)], fill=hex_rgba("#162E3B"), outline=hex_rgba("#5C162E"))
                    d.polygon([(49, 28 + bob), (63, 28 + bob), (56, 62 + bob)], fill=hex_rgba("#5C162E"))
                    d.ellipse([44, 14 + bob, 68, 36 + bob], fill=hex_rgba("#F0DDD2"), outline=outline)
                    d.arc([43, 11 + bob, 69, 28 + bob], 180, 360, fill=hex_rgba("#182030"), width=6)
                    d.ellipse([51, 6 + bob, 61, 15 + bob], fill=hex_rgba("#182030"), outline=gold)
                    d.rectangle([48, 21 + bob, 52, 25 + bob], fill=hex_rgba("#7AB3A8"))
                    d.rectangle([60, 21 + bob, 64, 25 + bob], fill=hex_rgba("#7AB3A8"))
                    d.line([(70, 68 + bob), (102, 16 + bob)], fill=hex_rgba("#D4DCE6"), width=4)
                    d.line([(68, 52 + bob), (96, 36 + bob)], fill=hex_rgba("#5C162E"), width=4)
                else:
                    # Silhouette boss souveraine à manteau structuré, cheveux/couronne & sceptre lumineux
                    d.rectangle([42, 86, 51, 97], fill=outline)
                    d.rectangle([61, 86, 70, 97], fill=outline)
                    d.polygon([(56, 24 + bob), (82, 48 + bob), (76, 93), (36, 93), (30, 48 + bob)], fill=dark, outline=hi)
                    d.polygon([(49, 30 + bob), (63, 30 + bob), (56, 66 + bob)], fill=mid)
                    d.line([(36, 66 + bob), (76, 66 + bob)], fill=gold, width=2)
                    d.ellipse([44, 14 + bob, 68, 36 + bob], fill=hue_shift_tone(mid, 1.35, 0.2), outline=outline)
                    d.arc([43, 11 + bob, 69, 27 + bob], 180, 360, fill=hue_shift_tone(dark, 0.75), width=6)
                    d.rectangle([48, 21 + bob, 52, 25 + bob], fill=(255, 245, 210, 255))
                    d.rectangle([60, 21 + bob, 64, 25 + bob], fill=(255, 245, 210, 255))
                    d.line([(76, 62 + bob), (98, 18 + bob)], fill=gold, width=4)
                    d.ellipse([89, 9 + bob, 105, 25 + bob], fill=col, outline=(255, 255, 255, 235))

                if st == "attack" and f in (1, 2):
                    d.arc([8, 8, 104, 100], -75, 75, fill=(255, 246, 205, 240), width=5)
                sheet.paste(sculpt_sprite_frame(fr), (f * 112, r * 112))
        sheet.save(out, optimize=True)
    print("6 Ennemis 64x64 & 8 Boss Studio 112x112 OK.")


# ---------------------------------------------------------------------------
# PROPS DÉTAILLÉS
# ---------------------------------------------------------------------------

def generate_studio_props(force: bool = False):
    # ghost_tram.png (160x88)
    out_tram = PX_DIR / "props" / "ghost_tram.png"
    if not out_tram.exists() or force:
        im = Image.new("RGBA", (160, 88), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        gold = (212, 178, 108, 255)
        body = (28, 42, 72, 235)
        d.rounded_rectangle([8, 16, 152, 72], radius=8, fill=body, outline=gold, width=2)
        d.rectangle([14, 10, 146, 18], fill=(42, 58, 92, 240), outline=gold)
        for wx in range(20, 140, 24):
            d.rectangle([wx, 24, wx + 16, 48], fill=(122, 198, 242, 210), outline=gold)
        d.ellipse([24, 68, 40, 82], fill=(24, 26, 36, 255), outline=gold)
        d.ellipse([120, 68, 136, 82], fill=(24, 26, 36, 255), outline=gold)
        d.ellipse([6, 48, 14, 58], fill=(255, 224, 142, 245))
        im.save(out_tram, optimize=True)

    # memory_chest.png (44x44)
    out_chest = PX_DIR / "props" / "memory_chest.png"
    if not out_chest.exists() or force:
        im = Image.new("RGBA", (44, 44), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        gold = (224, 190, 114, 255)
        d.ellipse([8, 32, 36, 40], fill=(8, 10, 18, 120))
        d.rounded_rectangle([6, 14, 38, 35], radius=4, fill=(38, 52, 88, 255), outline=gold, width=2)
        d.line([(6, 23), (38, 23)], fill=gold, width=2)
        d.rectangle([19, 19, 25, 27], fill=(124, 220, 255, 255), outline=gold)
        im.save(out_chest, optimize=True)

    # diurne_frozen.png (44x56)
    out_d = PX_DIR / "props" / "diurne_frozen.png"
    if not out_d.exists() or force:
        im = Image.new("RGBA", (44, 56), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        d.ellipse([10, 46, 34, 53], fill=(8, 10, 18, 100))
        d.polygon([(22, 18), (32, 30), (30, 49), (14, 49), (12, 30)], fill=(128, 152, 188, 185), outline=(210, 230, 252, 220))
        d.ellipse([15, 6, 29, 20], fill=(154, 178, 214, 190), outline=(224, 240, 255, 220))
        im.save(out_d, optimize=True)

    # quest_portal.png (56x56)
    out_p = PX_DIR / "props" / "quest_portal.png"
    if not out_p.exists() or force:
        im = Image.new("RGBA", (56, 56), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        d.ellipse([6, 6, 50, 50], fill=(24, 48, 86, 175), outline=(124, 212, 255, 245), width=3)
        d.ellipse([14, 14, 42, 42], outline=(232, 198, 118, 240), width=2)
        d.polygon([(28, 16), (37, 28), (28, 40), (19, 28)], fill=(168, 232, 255, 220))
        im.save(out_p, optimize=True)
    print("Props Studio OK.")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--force", action="store_true")
    args = ap.parse_args()

    chars = json.loads((DATA_DIR / "characters.json").read_text(encoding="utf-8"))["characters"]
    generate_studio_maps(force=args.force)
    generate_studio_ui_bgs(force=args.force)
    generate_studio_characters(chars, force=args.force)
    generate_studio_enemies_and_bosses(force=args.force)
    generate_studio_props(force=args.force)


if __name__ == "__main__":
    main()
