#!/usr/bin/env python3
"""
Pipeline Studio V3.0 — Post-traitement des assets générés dans tools/raw_art/ :
1. Cartes pixel art (640x360) -> variantes _day.png & _white.png (+ gouttes cristallines)
2. Fonds cinématiques UI (1280x720) -> gacha_bg.png & title_bg.png
3. Détourage chroma-key vert néon sans halo (flood-fill + anti-spill NumPy)
4. Assemblage des spritesheets animées :
   - 24 Personnages : 64x64 px par frame (384x448, 6x7) avec animations idle, walk, dash, parry, attack, skill, ultimate, hurt, ko
   - 6 Ennemis : 64x64 px par frame (256x256, 4x4)
   - 8 Boss : 112x112 px par frame (448x448, 4x4) avec aura Phase 2 et éclats d'attaque
   - Props détourés (ghost_tram, memory_chest, diurne_frozen).
"""
import argparse
import json
import math
from collections import deque
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance

ROOT = Path(__file__).resolve().parent.parent
RAW_DIR = ROOT / "tools" / "raw_art"
PX_DIR = ROOT / "assets" / "pixel"
DATA_DIR = ROOT / "data"

DISC_COLORS = {
    "reliure": (200, 212, 230, 255),
    "dissonance": (217, 74, 56, 255),
    "transmutation": (223, 196, 140, 255),
    "horlogerie": (92, 225, 230, 255),
    "echo_pur": (124, 198, 254, 255),
}


def remove_greenscreen(im: Image.Image) -> Image.Image:
    """Détoure proprement un fond vert (#00FF00) OU un fond uni (blanc/noir/magenta) détecté aux 4 coins."""
    arr = np.array(im.convert("RGBA"), dtype=np.int16)
    h, w, _ = arr.shape
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]

    corners = [arr[0, 0, :3], arr[0, w - 1, :3], arr[h - 1, 0, :3], arr[h - 1, w - 1, :3]]
    green_corners = sum(1 for c in corners if int(c[1]) > 110 and (int(c[1]) - max(int(c[0]), int(c[2]))) > 30)
    if green_corners >= 2:
        is_bg = (g > 115) & ((g - np.maximum(r, b)) > 36)
        mode = "green"
    else:
        bg_ref = np.median(np.array(corners, dtype=np.float32), axis=0)
        dist = np.sqrt((r - bg_ref[0]) ** 2 + (g - bg_ref[1]) ** 2 + (b - bg_ref[2]) ** 2)
        is_bg = dist < 38.0
        mode = "uniform"

    visited = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_bg[y, x]:
                visited[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if is_bg[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_bg[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    if mode == "green":
        pure_neon = (g > 165) & ((g - np.maximum(r, b)) > 65)
        bg_mask = visited | pure_neon
    else:
        bg_mask = visited
    arr[bg_mask, 3] = 0

    edge_mask = np.zeros((h, w), dtype=bool)
    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        shifted = np.roll(np.roll(bg_mask, dy, axis=0), dx, axis=1)
        edge_mask |= shifted
    edge_mask &= (~bg_mask)

    if mode == "green":
        spill = edge_mask & ((g - np.maximum(r, b)) > 12)
        arr[spill, 1] = np.minimum(arr[spill, 1], np.maximum(arr[spill, 0], arr[spill, 2]))
        hard_fringe = edge_mask & ((g - np.maximum(r, b)) > 28)
        arr[hard_fringe, 3] = (arr[hard_fringe, 3] * 0.45).astype(np.int16)
    else:
        arr[edge_mask, 3] = (arr[edge_mask, 3] * 0.72).astype(np.int16)

    out = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    bbox = out.getbbox()
    if bbox:
        out = out.crop(bbox)
    return out


def fit_pixel_sprite(sprite: Image.Image, target_w: int, target_h: int, pad_bottom: int = 4) -> Image.Image:
    """Redimensionne proprement en pixel art crisp dans une toile target_w x target_h."""
    sw, sh = sprite.size
    max_w = target_w - 8
    max_h = target_h - 6 - pad_bottom
    scale = min(max_w / max(1, sw), max_h / max(1, sh))
    nw = max(1, int(round(sw * scale)))
    nh = max(1, int(round(sh * scale)))
    # D'abord LANCZOS si réduction forte (>2x) vers résolution pixel art, puis crisp
    resized = sprite.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
    ox = (target_w - nw) // 2
    oy = target_h - pad_bottom - nh
    canvas.alpha_composite(resized, (ox, oy))
    return canvas


def tint_image(im: Image.Image, tint_rgba, amount: float) -> Image.Image:
    arr = np.array(im.convert("RGBA"), dtype=np.float32)
    t = np.array(tint_rgba[:3], dtype=np.float32)
    alpha_mask = arr[:, :, 3] > 0
    arr[alpha_mask, :3] = arr[alpha_mask, :3] * (1.0 - amount) + t * amount
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def build_character_sheet_from_raw(raw_path: Path, out_path: Path, disc: str, force: bool = False):
    if out_path.exists() and not force:
        return
    clean = remove_greenscreen(Image.open(raw_path))
    base = fit_pixel_sprite(clean, 64, 64, pad_bottom=5)
    disc_col = DISC_COLORS.get(disc, (200, 212, 230, 255))

    # 6 cols x 7 rows de 64x64 = 384x448
    sheet = Image.new("RGBA", (384, 448), (0, 0, 0, 0))
    rows = [("idle", 6), ("walk", 6), ("dash_parry", 6), ("attack", 6), ("skill", 6), ("ultimate", 6), ("hurt_ko", 6)]

    for r_idx, (r_name, cols) in enumerate(rows):
        for col in range(cols):
            fr = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
            d = ImageDraw.Draw(fr)
            # Ombre douce au sol
            d.ellipse([20, 56, 44, 62], fill=(6, 8, 14, 130))

            sp = base.copy()
            ox, oy = 0, 0
            if r_name == "idle":
                oy = [0, 0, -1, -1, 0, 0][col]
            elif r_name == "walk":
                oy = [0, -2, 0, 0, -2, 0][col]
                ox = [-1, 0, 1, 1, 0, -1][col]
                sp = sp.rotate([-3, -1, 2, 3, 1, -2][col], resample=Image.Resampling.NEAREST)
            elif r_name == "dash_parry":
                if col < 3: # dash
                    ox = 4
                    oy = -1
                    sp = sp.rotate(-8, resample=Image.Resampling.NEAREST)
                    ghost = tint_image(sp, disc_col, 0.7)
                    ghost.putalpha(ghost.getchannel("A").point(lambda a: int(a * 0.35)))
                    fr.alpha_composite(ghost, (-5, 0))
                else: # parry
                    ox = -1
                    d.arc([10, 10, 54, 54], -75, 75, fill=(245, 224, 140, 220), width=3)
            elif r_name == "attack":
                ox = [1, 4, 2, 5, 1, 6][col]
                oy = [0, -1, 0, -2, 0, -2][col]
                sp = sp.rotate([4, -6, 3, -8, 5, -10][col], resample=Image.Resampling.NEAREST)
                d.arc([16, 12, 60, 54], -75 + col * 10, 75 + col * 10, fill=disc_col, width=3)
            elif r_name == "skill":
                oy = -2 if col in (1, 2, 3) else 0
                d.ellipse([10, 10, 54, 56], outline=disc_col, width=2)
            elif r_name == "ultimate":
                oy = -4 if col in (1, 2, 3, 4) else -1
                d.ellipse([6, 6, 58, 58], outline=disc_col, width=3)
                d.ellipse([12, 12, 52, 52], outline=(255, 245, 200, 210), width=2)
            elif r_name == "hurt_ko":
                if col < 2:
                    ox = -3
                    sp = tint_image(sp, (255, 110, 110, 255), 0.5)
                elif col < 5:
                    sp = sp.rotate(86, resample=Image.Resampling.NEAREST)
                    oy = 12
                else:
                    oy = 0

            fr.alpha_composite(sp, (ox, oy))
            sheet.paste(fr, (col * 64, r_idx * 64))
    sheet.save(out_path, optimize=True)


def build_mob_sheet_from_raw(raw_path: Path, out_path: Path, size: int, color_hex: str, is_boss: bool, force: bool = False):
    if out_path.exists() and not force:
        return
    clean = remove_greenscreen(Image.open(raw_path))
    base = fit_pixel_sprite(clean, size, size, pad_bottom=6 if is_boss else 4)
    hcol = color_hex.lstrip("#")
    glow = (int(hcol[0:2], 16), int(hcol[2:4], 16), int(hcol[4:6], 16), 220)

    sheet = Image.new("RGBA", (size * 4, size * 4), (0, 0, 0, 0))
    for r, st in enumerate(["idle", "walk", "attack", "phase2"]):
        for col in range(4):
            fr = Image.new("RGBA", (size, size), (0, 0, 0, 0))
            d = ImageDraw.Draw(fr)
            d.ellipse([int(size * 0.22), int(size * 0.85), int(size * 0.78), int(size * 0.96)], fill=(6, 8, 14, 140))
            sp = base.copy()
            ox, oy = 0, 0
            if st == "idle":
                oy = -1 if col in (1, 2) else 0
            elif st == "walk":
                oy = -2 if col % 2 == 1 else 0
                ox = [-2, 0, 2, 0][col]
            elif st == "attack":
                ox = 3 if col in (1, 2) else 0
                d.arc([6, 6, size - 6, size - 6], -70, 70, fill=(255, 240, 190, 220), width=3)
            elif st == "phase2":
                oy = -2 if col in (1, 2) else 0
                if is_boss:
                    d.ellipse([4, 4, size - 4, size - 4], outline=glow, width=3)
                else:
                    sp = tint_image(sp, (255, 95, 95, 255), 0.55)
            fr.alpha_composite(sp, (ox, oy))
            sheet.paste(fr, (col * size, r * size))
    sheet.save(out_path, optimize=True)


def process_maps(force: bool = False):
    raw_maps = RAW_DIR / "maps"
    if not raw_maps.exists():
        return
    rng = np.random.default_rng(359)
    for p in sorted(list(raw_maps.glob("*.png")) + list(raw_maps.glob("*.jpg")) + list(raw_maps.glob("*.jpeg"))):
        mid = p.stem
        out_day = PX_DIR / "maps" / f"{mid}_day.png"
        out_white = PX_DIR / "maps" / f"{mid}_white.png"
        if out_day.exists() and out_white.exists() and not force:
            continue
        im = Image.open(p).convert("RGBA")
        # Redimensionnement direct 640x360 sans passer par 320x180 pour préserver les vitraux/ferronneries
        base = im.resize((640, 360), Image.Resampling.LANCZOS)
        base = ImageEnhance.Sharpness(base).enhance(1.18)
        arr = np.array(base, dtype=np.float32) / 255.0
        yy, xx = np.mgrid[0:360, 0:640]

        if not out_day.exists() or force:
            # Grade chaud doré lumineux + éclat solaire doux sur le sol central
            day_arr = arr.copy()
            day_arr[:, :, 0] = np.clip(day_arr[:, :, 0] * 1.24 + 0.045, 0.0, 1.0)
            day_arr[:, :, 1] = np.clip(day_arr[:, :, 1] * 1.16 + 0.030, 0.0, 1.0)
            day_arr[:, :, 2] = np.clip(day_arr[:, :, 2] * 0.96 + 0.005, 0.0, 1.0)
            # Faisceau solaire chaud doux depuis la coupole centrale
            beam = np.exp(-((xx - 320.0 - (yy - 60.0) * 0.16) ** 2) / (2.0 * 95.0 ** 2)) * np.clip((yy - 25.0) / 140.0, 0.0, 1.0) * np.exp(-((yy - 210.0) ** 2) / (2.0 * 130.0 ** 2))
            day_arr[:, :, 0] = np.clip(day_arr[:, :, 0] + beam * 0.16, 0.0, 1.0)
            day_arr[:, :, 1] = np.clip(day_arr[:, :, 1] + beam * 0.12, 0.0, 1.0)
            day_arr[:, :, 2] = np.clip(day_arr[:, :, 2] + beam * 0.05, 0.0, 1.0)
            day_arr[:, :, 3] = 1.0
            day_im = Image.fromarray((day_arr * 255.0).astype(np.uint8), "RGBA")
            day_im = ImageEnhance.Contrast(day_im).enhance(1.06)
            day_im.save(out_day, optimize=True)

        if not out_white.exists() or force:
            # Grade nocturne saphir 03h59 + lueur lunaire + fines gouttes cristallines en compositing additif
            wh_arr = arr.copy()
            wh_arr[:, :, 0] = np.clip(wh_arr[:, :, 0] * 0.88, 0.0, 1.0)
            wh_arr[:, :, 1] = np.clip(wh_arr[:, :, 1] * 0.97 + 0.015, 0.0, 1.0)
            wh_arr[:, :, 2] = np.clip(wh_arr[:, :, 2] * 1.18 + 0.045, 0.0, 1.0)
            glow = np.exp(-(((xx - 320.0) / 160.0) ** 2 + ((yy - 185.0) / 110.0) ** 2))
            wh_arr[:, :, 1] = np.clip(wh_arr[:, :, 1] + glow * 0.04, 0.0, 1.0)
            wh_arr[:, :, 2] = np.clip(wh_arr[:, :, 2] + glow * 0.09, 0.0, 1.0)
            # Fines gouttes cristallines suspendues à 03h59 (additives, jamais opaques)
            for _ in range(95):
                rx = int(rng.integers(14, 626))
                ry = int(rng.integers(12, 344))
                rlen = int(rng.integers(2, 5))
                wh_arr[ry:ry + rlen, rx, 0] = np.clip(wh_arr[ry:ry + rlen, rx, 0] + 0.32, 0.0, 1.0)
                wh_arr[ry:ry + rlen, rx, 1] = np.clip(wh_arr[ry:ry + rlen, rx, 1] + 0.48, 0.0, 1.0)
                wh_arr[ry:ry + rlen, rx, 2] = np.clip(wh_arr[ry:ry + rlen, rx, 2] + 0.65, 0.0, 1.0)
                wh_arr[ry, rx, :3] = np.clip(wh_arr[ry, rx, :3] + 0.25, 0.0, 1.0)
            wh_arr[:, :, 3] = 1.0
            wh_im = Image.fromarray((wh_arr * 255.0).astype(np.uint8), "RGBA")
            wh_im = ImageEnhance.Contrast(wh_im).enhance(1.08)
            wh_im.save(out_white, optimize=True)
    print("Maps pixel art studio traitées.")


def process_ui_bgs(force: bool = False):
    ui_dir = RAW_DIR / "ui"
    if not ui_dir.exists():
        return
    for src_stem, dst_name in [("gacha_stage", "gacha_bg.png"), ("title_bg", "title_bg.png")]:
        matches = sorted(list(ui_dir.glob(f"{src_stem}.*")))
        if not matches:
            continue
        src = matches[0]
        dst = PX_DIR / "ui" / dst_name
        if not dst.exists() or force:
            im = Image.open(src).convert("RGBA").resize((1280, 720), Image.Resampling.LANCZOS)
            im = ImageEnhance.Sharpness(im).enhance(1.12)
            if dst_name == "title_bg.png":
                arr = np.array(im, dtype=np.float32) / 255.0
                yy, xx = np.mgrid[0:720, 0:1280]
                left_dim = np.clip(1.0 - np.exp(-((xx - 160.0) / 520.0) ** 2) * 0.42, 0.54, 1.0)[:, :, None]
                arr[:, :, :3] *= left_dim
                arr[:, :, 3] = 1.0
                im = Image.fromarray(np.clip(arr * 255.0, 0, 255).astype(np.uint8), "RGBA")
            im.save(dst, optimize=True)


def process_props(force: bool = False):
    raw_props = RAW_DIR / "props"
    if not raw_props.exists():
        return
    sizes = {"ghost_tram": (160, 88), "memory_chest": (44, 44), "diurne_frozen": (44, 56), "quest_portal": (56, 56)}
    for p in sorted(list(raw_props.glob("*.png")) + list(raw_props.glob("*.jpg")) + list(raw_props.glob("*.jpeg"))):
        out = PX_DIR / "props" / f"{p.stem}.png"
        if out.exists() and not force:
            continue
        clean = remove_greenscreen(Image.open(p))
        tw, th = sizes.get(p.stem, (48, 48))
        fitted = fit_pixel_sprite(clean, tw, th, pad_bottom=2)
        if p.stem == "diurne_frozen":
            fitted.putalpha(fitted.getchannel("A").point(lambda a: int(a * 0.78)))
        fitted.save(out, optimize=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--force", action="store_true")
    args = ap.parse_args()

    process_maps(force=args.force)
    process_ui_bgs(force=args.force)
    process_props(force=args.force)

    chars = json.loads((DATA_DIR / "characters.json").read_text(encoding="utf-8"))["characters"]
    c_done = 0
    for c in chars:
        raw_p = RAW_DIR / "characters" / f"{c['slug']}.png"
        if raw_p.exists():
            build_character_sheet_from_raw(raw_p, PX_DIR / "characters" / f"{c['slug']}_sheet.png", c["discipline"], force=args.force)
            c_done += 1

    eb = json.loads((DATA_DIR / "enemies_bosses.json").read_text(encoding="utf-8"))
    e_done, b_done = 0, 0
    for e in eb["enemies"]:
        raw_p = RAW_DIR / "enemies" / f"{e['id']}.png"
        if raw_p.exists():
            build_mob_sheet_from_raw(raw_p, PX_DIR / "enemies" / f"{e['id']}_sheet.png", 64, e["color"], False, force=args.force)
            e_done += 1
    for b in eb["bosses"]:
        raw_p = RAW_DIR / "bosses" / f"{b['id']}.png"
        if raw_p.exists():
            build_mob_sheet_from_raw(raw_p, PX_DIR / "bosses" / f"{b['id']}_sheet.png", 112, b["color"], True, force=args.force)
            b_done += 1

    print(f"Traitement Studio terminé -> Chars:{c_done}/24 | Enemies:{e_done}/6 | Bosses:{b_done}/8")


if __name__ == "__main__":
    main()
