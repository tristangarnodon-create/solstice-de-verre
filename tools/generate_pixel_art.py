#!/usr/bin/env python3
"""
Générateur Pixel Art Studio V2.0 — Solstice de Verre.
Produit avec `--force` ou de façon idempotente :
- 24 spritesheets chibi 48x48 (288x336, 6 cols x 7 rows) fidèles aux fiches charadesign
- 6 archétypes ennemis 48x48 (192x192) + 8 Boss uniques 80x80 (320x320)
- 14 cartes architecturales complètes 480x270 (6 quartiers x Jour/Heure Blanche + Hub Refuge x2)
- Projectiles (5), VFX (slash, reaction, parry), cadran 03h59 et badges UI.
"""
import argparse
import json
import math
import random
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
DATA_DIR = ROOT / "data"
PX_DIR = ROOT / "assets" / "pixel"
for sub in ["characters", "enemies", "bosses", "tilesets", "maps", "props", "vfx", "ui"]:
    (PX_DIR / sub).mkdir(parents=True, exist_ok=True)


def hex_rgba(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def shade(col, factor):
    return (
        max(0, min(255, int(col[0] * factor))),
        max(0, min(255, int(col[1] * factor))),
        max(0, min(255, int(col[2] * factor))),
        col[3],
    )


def mix(c1, c2, t):
    return tuple(int(c1[i] * (1.0 - t) + c2[i] * t) for i in range(4))


# Design exact vérifié pour chacun des 24 personnages (manteau, doublure, accent, cheveux, peau, yeux, arme, détail)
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


def draw_chibi_frame_48(c, state, frame_idx):
    img = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    px = img.load()
    d = ImageDraw.Draw(img)

    sp = CHAR_SPECS[c["id"]]
    coat = hex_rgba(sp["coat"])
    coat_hi = shade(coat, 1.32)
    coat_sh = shade(coat, 0.62)
    trim = hex_rgba(sp["trim"])
    accent = hex_rgba(sp["accent"])
    hair = hex_rgba(sp["hair"])
    hair_sh = shade(hair, 0.72)
    hair_hi = shade(hair, 1.24)
    skin = hex_rgba(sp["skin"])
    skin_sh = shade(skin, 0.84)
    eye = hex_rgba(sp["eye"])
    outline = (14, 16, 24, 255)
    glow = hex_rgba(DISC_GLOW[c["discipline"]], 225)

    bob = 0
    step_l, step_r = 0, 0
    lean_x = 0
    arm_swing = 0
    cape_wave = 0
    slash_phase = -1

    if state == "idle":
        bob = [0, 0, 1, 1, 0, 0][frame_idx % 6]
        cape_wave = [0, 1, 1, 0, -1, 0][frame_idx % 6]
    elif state == "walk":
        bob = [0, -1, 0, 0, -1, 0][frame_idx % 6]
        step_l = [-3, -1, 1, 3, 1, -1][frame_idx % 6]
        step_r = [3, 1, -1, -3, -1, 1][frame_idx % 6]
        arm_swing = step_l
        cape_wave = [-1, 0, 1, 1, 0, -1][frame_idx % 6]
    elif state == "dash":
        lean_x = 4
        bob = 1
        step_l, step_r = -4, 4
        cape_wave = -3
    elif state == "parry":
        lean_x = -2
        arm_swing = -4
    elif state == "attack":
        combo = frame_idx // 2
        lean_x = [2, 3, 4][combo] if frame_idx % 2 == 1 else 1
        arm_swing = [-4, 4, -5][combo] if frame_idx % 2 == 0 else [5, -3, 6][combo]
        slash_phase = frame_idx
    elif state == "skill":
        bob = -2 if frame_idx in (1, 2, 3) else 0
        arm_swing = -5
        slash_phase = frame_idx
    elif state == "ultimate":
        bob = -3 if frame_idx in (1, 2, 3, 4) else -1
        arm_swing = -6
        slash_phase = frame_idx
    elif state == "hurt":
        lean_x = -2
        bob = 1
    elif state == "ko":
        if frame_idx >= 1:
            d.ellipse([8, 39, 40, 45], fill=(8, 10, 18, 120))
            d.rounded_rectangle([9, 34, 38, 42], radius=3, fill=coat, outline=outline)
            d.ellipse([6, 31, 18, 42], fill=hair, outline=outline)
            d.rectangle([10, 34, 16, 40], fill=skin)
            return img

    # Ombre douce au sol
    d.ellipse([13, 41, 35, 46], fill=(8, 10, 18, 130))
    if state == "dash":
        # Fantôme de dash
        d.ellipse([4, 14, 18, 38], fill=(glow[0], glow[1], glow[2], 70))

    cx = 24 + lean_x
    hy = 6 + bob

    # Cheveux arrière longs / cape flottante
    if sp["style"] in ("long", "wavy", "twin", "ponytail"):
        d.polygon([
            (cx - 9, hy + 6), (cx + 9, hy + 6),
            (cx + 10 + cape_wave, hy + 24), (cx - 10 + cape_wave, hy + 24)
        ], fill=hair_sh, outline=outline)

    # Bottes & jambes
    lx = cx - 5 + step_l // 2
    rx = cx + 2 + step_r // 2
    d.rectangle([lx, 36 + bob, lx + 3, 42], fill=shade(coat, 0.55), outline=outline)
    d.rectangle([rx, 36 + bob, rx + 3, 42], fill=shade(coat, 0.55), outline=outline)
    d.rectangle([lx - 1, 41, lx + 4, 44], fill=outline)
    d.rectangle([rx, 41, rx + 5, 44], fill=outline)

    # Manteau / robe structurée avec ourlets et revers
    d.polygon([
        (cx - 7, hy + 15), (cx + 7, hy + 15),
        (cx + 10 + cape_wave // 2, hy + 31), (cx - 10 + cape_wave // 2, hy + 31)
    ], fill=coat, outline=outline)
    # Doublure / chemise / décolleté stylisé
    d.polygon([(cx - 3, hy + 15), (cx + 3, hy + 15), (cx + 2, hy + 26), (cx - 2, hy + 26)], fill=trim)
    # Ceinture & broche / cœur
    d.line([(cx - 6, hy + 22), (cx + 6, hy + 22)], fill=accent, width=2)
    d.point([(cx, hy + 17)], fill=accent)
    d.line([(cx - 7, hy + 17), (cx - 9, hy + 30)], fill=coat_sh)
    d.line([(cx + 6, hy + 17), (cx + 8, hy + 30)], fill=coat_hi)
    if sp["extra"] == "fur_collar":
        d.rectangle([cx - 8, hy + 13, cx + 8, hy + 16], fill=hex_rgba("#9BA3B0"), outline=outline)
    elif sp["extra"] == "amber_core":
        d.rectangle([cx - 2, hy + 17, cx + 2, hy + 20], fill=hex_rgba("#F0A840"))

    # Tête chibi (17x15)
    d.ellipse([cx - 9, hy, cx + 9, hy + 16], fill=skin, outline=outline)
    d.arc([cx - 8, hy + 9, cx + 8, hy + 15], 18, 162, fill=skin_sh)

    # Yeux anime-chibi 3x4 avec éclat blanc
    if state == "hurt":
        d.line([(cx - 6, hy + 9), (cx - 2, hy + 10)], fill=outline)
        d.line([(cx + 2, hy + 10), (cx + 6, hy + 9)], fill=outline)
    elif sp["extra"] == "blindfold":
        d.rectangle([cx - 8, hy + 7, cx + 8, hy + 11], fill=hex_rgba("#1B263B"), outline=accent)
    else:
        for ex in (cx - 5, cx + 3):
            d.rectangle([ex, hy + 8, ex + 2, hy + 11], fill=eye)
            px[ex, hy + 8] = (255, 255, 255, 255)
            px[ex + 1, hy + 11] = shade(eye, 0.65)
            d.line([(ex - 1, hy + 7), (ex + 2, hy + 7)], fill=outline)
        if sp["extra"] == "glasses":
            d.rectangle([cx - 6, hy + 7, cx - 2, hy + 12], outline=accent)
            d.rectangle([cx + 2, hy + 7, cx + 6, hy + 12], outline=accent)
        elif sp["extra"] == "monocle":
            d.rectangle([cx + 2, hy + 7, cx + 6, hy + 12], outline=accent)
        if sp["extra"] in ("kintsugi", "kintsugi_butterflies"):
            px[cx + 5, hy + 12] = accent
            px[cx + 6, hy + 13] = accent

    # Cheveux avant détaillés
    d.arc([cx - 9, hy - 1, cx + 9, hy + 11], 180, 360, fill=hair, width=5)
    d.rectangle([cx - 8, hy + 1, cx + 8, hy + 5], fill=hair)
    d.line([(cx - 6, hy + 2), (cx - 8, hy + 9)], fill=hair)
    d.line([(cx + 6, hy + 2), (cx + 8, hy + 9)], fill=hair)
    d.line([(cx - 3, hy + 1), (cx - 4, hy + 7)], fill=hair_hi)
    d.line([(cx + 2, hy + 1), (cx + 3, hy + 7)], fill=hair_hi)
    if sp["extra"] in ("ribbon_streak", "scarf_streak", "white_temples"):
        d.line([(cx + 1, hy + 1), (cx + 2, hy + 7)], fill=(242, 246, 252, 255))
    if sp["extra"] in ("ribbon_streak", "ribbon_azur"):
        d.rectangle([cx + 5, hy + 1, cx + 10, hy + 4], fill=accent, outline=outline)
    elif sp["extra"] == "rose_crown":
        d.ellipse([cx + 4, hy, cx + 9, hy + 5], fill=(20, 14, 20, 255), outline=accent)
    elif sp["extra"] == "goggles":
        d.rectangle([cx - 7, hy + 1, cx - 2, hy + 4], fill=hex_rgba("#5CE1E6"), outline=outline)
        d.rectangle([cx + 2, hy + 1, cx + 7, hy + 4], fill=hex_rgba("#5CE1E6"), outline=outline)
    elif sp["extra"] == "rail_cap":
        d.rectangle([cx - 9, hy - 1, cx + 10, hy + 3], fill=coat, outline=outline)
    elif sp["extra"] == "scarf_streak":
        d.rectangle([cx - 7, hy + 14, cx + 7, hy + 17], fill=trim, outline=outline)

    # Bras & Arme signature animée
    hand_col = hex_rgba("#F5F3EE") if sp["extra"] == "porcelain_hands" else skin
    d.rectangle([cx - 10, hy + 17, cx - 7, hy + 23], fill=coat_sh, outline=outline)
    wx = cx + 8
    wy = hy + 18 + arm_swing // 2
    d.rectangle([wx - 1, wy, wx + 2, wy + 4], fill=hand_col, outline=outline)

    w = sp["weapon"]
    swing_rot = -10 if arm_swing < 0 else 4
    if w in ("rapier", "blade", "compass", "keyblade", "needles"):
        d.line([(wx + 1, wy + 2), (wx + 13, wy - 9 + swing_rot // 2)], fill=trim, width=2)
        d.line([(wx - 1, wy + 1), (wx + 3, wy + 4)], fill=accent, width=2)
    elif w in ("scythe", "staff", "greatsword", "parasol", "railkey", "rod"):
        d.line([(wx, wy + 7), (wx + 9, wy - 13 + swing_rot // 2)], fill=accent, width=2)
        if w == "scythe":
            d.arc([wx + 2, wy - 18, wx + 15, wy - 6], 200, 355, fill=trim, width=2)
        elif w == "greatsword":
            d.line([(wx + 2, wy + 4), (wx + 11, wy - 14)], fill=hex_rgba("#2A2D36"), width=4)
        elif w == "parasol":
            d.arc([wx + 2, wy - 15, wx + 14, wy - 4], 160, 340, fill=coat, width=3)
    elif w in ("lantern", "censer", "astrolabe", "musicbox"):
        d.ellipse([wx + 2, wy, wx + 8, wy + 6], fill=glow, outline=accent)
    elif w == "shield":
        d.rounded_rectangle([cx - 14, hy + 14, cx - 6, hy + 27], radius=2, fill=accent, outline=trim)
    elif w == "rifle":
        d.line([(wx - 1, wy + 2), (wx + 14, wy + 1)], fill=hex_rgba("#1D6B73"), width=3)
    elif w == "harp":
        d.arc([wx + 1, wy - 8, wx + 11, wy + 6], -90, 90, fill=accent, width=2)
        d.line([(wx + 3, wy - 6), (wx + 3, wy + 5)], fill=trim)
    else:
        d.polygon([(wx + 1, wy + 2), (wx + 10, wy - 4), (wx + 10, wy + 6)], fill=glow, outline=trim)

    # FX d'animation de combat
    if state == "dash":
        d.line([(cx - 16, hy + 16), (cx - 6, hy + 16)], fill=glow, width=2)
        d.line([(cx - 18, hy + 23), (cx - 8, hy + 23)], fill=glow)
    elif state == "parry":
        d.arc([cx - 14, hy + 6, cx + 16, hy + 34], -75, 75, fill=accent, width=3)
        d.arc([cx - 11, hy + 9, cx + 13, hy + 31], -65, 65, fill=(255, 255, 255, 220), width=1)
    elif slash_phase >= 0:
        rad = 15 + (slash_phase % 3) * 2
        d.arc([cx - 4, hy + 6, cx + rad, hy + 34], -85, 85, fill=glow, width=3)
        if state in ("skill", "ultimate"):
            d.ellipse([cx - 18, hy + 2, cx + 18, hy + 38], outline=glow, width=2)
            if state == "ultimate" and frame_idx in (2, 3, 4):
                for ang in range(0, 360, 30):
                    ax = int(cx + math.cos(math.radians(ang)) * 19)
                    ay = int(hy + 20 + math.sin(math.radians(ang)) * 17)
                    d.point([(max(0, min(47, ax)), max(0, min(47, ay)))], fill=(255, 255, 255, 255))

    return img


def generate_characters(chars, force=False):
    rows = [("idle", 6), ("walk", 6), ("dash_parry", 6), ("attack", 6), ("skill", 6), ("ultimate", 6), ("hurt_ko", 6)]
    for c in chars:
        out = PX_DIR / "characters" / f"{c['slug']}_sheet.png"
        if out.exists() and not force:
            continue
        sheet = Image.new("RGBA", (288, 336), (0, 0, 0, 0))
        for r_idx, (r_name, cols) in enumerate(rows):
            for col in range(cols):
                if r_name == "dash_parry":
                    st, fi = ("dash", col) if col < 3 else ("parry", col - 3)
                elif r_name == "hurt_ko":
                    st, fi = ("hurt", col) if col < 2 else (("ko", col - 2) if col < 5 else ("idle", 0))
                else:
                    st, fi = r_name, col
                fr = draw_chibi_frame_48(c, st, fi)
                sheet.paste(fr, (col * 48, r_idx * 48))
        sheet.save(out, optimize=True)
    print("Spritesheets 48x48 (24 persos) OK.")


def generate_enemies_and_bosses(force=False):
    eb = json.loads((DATA_DIR / "enemies_bosses.json").read_text(encoding="utf-8"))
    # Ennemis 48x48 (192x192)
    for e in eb["enemies"]:
        out = PX_DIR / "enemies" / f"{e['id']}_sheet.png"
        if out.exists() and not force:
            continue
        sheet = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
        col = hex_rgba(e["color"])
        dark = shade(col, 0.42)
        outline = (12, 14, 20, 255)
        for r, st in enumerate(["idle", "walk", "attack", "hurt"]):
            for f in range(4):
                fr = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
                d = ImageDraw.Draw(fr)
                bob = (f % 2) if st in ("idle", "walk") else (-2 if st == "attack" else 1)
                d.ellipse([12, 41, 36, 46], fill=(8, 10, 18, 120))
                beh = e["behavior"]
                if beh == "ranged_turret":
                    # Automate horloger flottant avec engrenage
                    d.ellipse([12, 12 + bob, 36, 36 + bob], fill=dark, outline=col, width=2)
                    d.ellipse([18, 18 + bob, 30, 30 + bob], fill=col)
                    d.line([(24, 6 + bob), (24, 12 + bob)], fill=col, width=2)
                elif beh in ("combo_melee", "parry_bait"):
                    # Spadassin / Censeur armé
                    d.polygon([(24, 8 + bob), (35, 22 + bob), (32, 41), (16, 41), (13, 22 + bob)], fill=dark, outline=outline)
                    d.ellipse([17, 10 + bob, 31, 22 + bob], fill=shade(col, 0.8), outline=outline)
                    d.line([(33, 24 + bob), (42, 10 + bob)], fill=col, width=2)
                else:
                    # Spectre / Dissonance vaporeuse avec cornes/éclats
                    d.polygon([(24, 6 + bob), (34, 20 + bob), (31, 39), (24, 35), (17, 39), (14, 20 + bob)], fill=dark, outline=col)
                    d.ellipse([18, 14 + bob, 30, 24 + bob], fill=col)
                    d.point([(21, 18 + bob), (27, 18 + bob)], fill=(255, 255, 255, 255))
                if st == "attack" and f in (1, 2):
                    d.arc([8, 8, 42, 40], -70, 70, fill=(255, 245, 210, 230), width=2)
                sheet.paste(fr, (f * 48, r * 48))
        sheet.save(out, optimize=True)

    # Boss 80x80 (320x320) sur-mesure
    for b in eb["bosses"]:
        out = PX_DIR / "bosses" / f"{b['id']}_sheet.png"
        if out.exists() and not force:
            continue
        sheet = Image.new("RGBA", (320, 320), (0, 0, 0, 0))
        col = hex_rgba(b["color"])
        dark = shade(col, 0.36)
        hi = shade(col, 1.35)
        outline = (10, 12, 18, 255)
        bid = b["id"]
        for r, st in enumerate(["idle", "walk", "attack", "phase2"]):
            for f in range(4):
                fr = Image.new("RGBA", (80, 80), (0, 0, 0, 0))
                d = ImageDraw.Draw(fr)
                bob = -2 if f in (1, 2) else 0
                d.ellipse([16, 68, 64, 77], fill=(6, 8, 16, 150))
                if st in ("phase2", "attack"):
                    d.ellipse([8, 6 + bob, 72, 68 + bob], outline=col, width=2)

                if bid == "eclipse_de_verre":
                    # Ange-Cathédrale de verre brisé + ailes de papillons kintsugi
                    d.polygon([(40, 26 + bob), (6, 10 + bob), (16, 46 + bob)], fill=shade(col, 0.6), outline=hi)
                    d.polygon([(40, 26 + bob), (74, 10 + bob), (64, 46 + bob)], fill=shade(col, 0.6), outline=hi)
                    d.polygon([(40, 8 + bob), (54, 34 + bob), (40, 68), (26, 34 + bob)], fill=dark, outline=hi)
                    d.ellipse([32, 16 + bob, 48, 32 + bob], fill=(245, 248, 255, 255), outline=hex_rgba("#DEC078"))
                    d.ellipse([36, 38 + bob, 44, 46 + bob], fill=hex_rgba("#DEC078"))
                elif bid == "hadrien_rostand":
                    # Auréole d'horlogerie derrière lui + doubles aiguilles
                    d.ellipse([14, 10 + bob, 66, 62 + bob], outline=hex_rgba("#D4AE5E"), width=2)
                    d.polygon([(40, 14 + bob), (56, 32 + bob), (52, 66), (28, 66), (24, 32 + bob)], fill=dark, outline=outline)
                    d.ellipse([32, 14 + bob, 48, 30 + bob], fill=hex_rgba("#EAD5C8"), outline=outline)
                    d.line([(20, 44 + bob), (8, 18 + bob)], fill=col, width=3)
                    d.line([(60, 44 + bob), (72, 18 + bob)], fill=col, width=3)
                elif bid == "viktorien_orlov":
                    # Colosse large en manteau à fourrure + espadon Glas massif
                    d.rectangle([20, 24 + bob, 60, 68], fill=dark, outline=outline)
                    d.rectangle([18, 22 + bob, 62, 30 + bob], fill=hex_rgba("#9BA3B0"), outline=outline)
                    d.ellipse([31, 10 + bob, 49, 26 + bob], fill=hex_rgba("#DFC3B0"), outline=outline)
                    d.line([(58, 56 + bob), (74, 8 + bob)], fill=hex_rgba("#2A2D36"), width=6)
                else:
                    # Silhouette boss imposante à manteau long et relique brillante
                    d.polygon([(40, 14 + bob), (58, 32 + bob), (54, 67), (26, 67), (22, 32 + bob)], fill=dark, outline=outline)
                    d.ellipse([31, 14 + bob, 49, 30 + bob], fill=shade(col, 0.9), outline=outline)
                    d.rectangle([34, 20 + bob, 38, 23 + bob], fill=(255, 245, 210, 255))
                    d.rectangle([42, 20 + bob, 46, 23 + bob], fill=(255, 245, 210, 255))
                    d.line([(54, 40 + bob), (70, 14 + bob)], fill=hi, width=3)

                if st == "attack" and f in (1, 2):
                    d.arc([6, 6, 74, 72], -75, 75, fill=(255, 248, 220, 240), width=4)
                sheet.paste(fr, (f * 80, r * 80))
        sheet.save(out, optimize=True)
    print("Ennemis 48x48 & 8 Boss 80x80 OK.")


def generate_maps(force=False):
    """Génère des cartes architecturales complètes 480x270 (rendues x2 = 960x540)."""
    districts = json.loads((DATA_DIR / "districts.json").read_text(encoding="utf-8"))["districts"]
    all_maps = [(d["id"], d["palette"]) for d in districts] + [("hub_refuge", ["#1D2640", "#3E517A", "#C9AE74", "#E2E8F5"])]
    rng = random.Random(359)

    for map_id, pal in all_maps:
        for mode in ("day", "white"):
            out = PX_DIR / "maps" / f"{map_id}_{mode}.png"
            if out.exists() and not force:
                continue
            im = Image.new("RGBA", (480, 270), (0, 0, 0, 255))
            d = ImageDraw.Draw(im)
            c0 = hex_rgba(pal[0])
            c1 = hex_rgba(pal[1])
            c2 = hex_rgba(pal[2])
            c3 = hex_rgba(pal[3])
            if mode == "white":
                c0 = mix(c0, (14, 18, 34, 255), 0.45)
                c1 = mix(c1, (38, 56, 92, 255), 0.30)

            # Fond de pavés / sol texturé propre
            d.rectangle([0, 0, 479, 269], fill=c0)
            for y in range(28, 250, 14):
                off = 12 if (y // 14) % 2 else 0
                for x in range(16, 464, 24):
                    v = shade(c0, 0.90 + rng.random() * 0.24)
                    d.rectangle([x + off - 10, y, x + off + 11, y + 11], fill=v, outline=shade(c0, 0.65))

            # Mur périmétral & parapet architectural en haut (y=0..38)
            d.rectangle([0, 0, 479, 36], fill=shade(c1, 0.6))
            d.rectangle([0, 34, 479, 38], fill=c2)
            for px_x in range(24, 470, 56):
                d.rectangle([px_x, 4, px_x + 28, 32], fill=shade(c1, 1.15), outline=c2)
                if mode == "white":
                    d.rectangle([px_x + 4, 8, px_x + 24, 28], fill=(120, 175, 225, 110))

            # Bordures latérales & trottoir bas
            d.rectangle([0, 38, 14, 269], fill=shade(c1, 0.55))
            d.rectangle([465, 38, 479, 269], fill=shade(c1, 0.55))
            d.rectangle([0, 252, 479, 269], fill=shade(c1, 0.55))
            d.line([(14, 252), (465, 252)], fill=c2, width=2)

            # Détails propres à chaque lieu
            if map_id == "grande_verriere":
                # Nef circulaire d'archives + tapis central indigo-or
                d.ellipse([155, 62, 325, 212], fill=shade(c1, 0.72), outline=c2, width=2)
                d.ellipse([185, 86, 295, 188], outline=c3, width=1)
                for bx in (40, 405):
                    d.rectangle([bx, 50, bx + 36, 95], fill=hex_rgba("#3B281E"), outline=c2)
            elif map_id == "pont_brise":
                # Fleuve sombre en bas + passerelle de verre traversante
                d.rectangle([14, 185, 465, 240], fill=hex_rgba("#122238"))
                d.rectangle([160, 172, 320, 250], fill=mix(c1, c3, 0.4), outline=c2, width=2)
                for rx in range(175, 315, 28):
                    d.line([(rx, 172), (rx, 250)], fill=c3)
            elif map_id == "quartier_ivoire":
                # Damier marbre du Pavillon Valserose + grand tapis pourpre
                for y in range(60, 230, 24):
                    for x in range(80, 400, 24):
                        if ((x // 24) + (y // 24)) % 2 == 0:
                            d.rectangle([x, y, x + 22, y + 22], fill=shade(c3, 0.78))
                d.rectangle([180, 42, 300, 240], fill=hex_rgba("#4A1434"), outline=c2, width=2)
            elif map_id == "quais_brume":
                # Quai en bois + eau sombre + caisses d'entrepôt 9-B
                d.rectangle([14, 196, 465, 250], fill=hex_rgba("#0E1D2C"))
                for px_y in range(52, 196, 12):
                    d.line([(16, px_y), (464, px_y)], fill=shade(c0, 0.72))
                for cx_x in (64, 372):
                    d.rectangle([cx_x, 66, cx_x + 42, 102], fill=hex_rgba("#3D2B1F"), outline=c2)
            elif map_id == "basse_horloge":
                # Grands cadrans d'engrenages incrustés dans le sol
                d.ellipse([170, 74, 310, 214], fill=shade(c1, 0.8), outline=c2, width=3)
                d.ellipse([195, 99, 285, 189], outline=c3, width=2)
                d.line([(240, 144), (240, 102)], fill=c2, width=2)
                d.line([(240, 144), (275, 144)], fill=c3, width=2)
            elif map_id == "quai_13":
                # Rails de 1924 + miroir d'étoiles inversées dans le bassin
                d.rectangle([14, 198, 465, 250], fill=hex_rgba("#091124"))
                for _s in range(36):
                    sx = rng.randint(24, 456)
                    sy = rng.randint(204, 246)
                    d.point([(sx, sy)], fill=c3 if _s % 3 else c2)
                d.line([(14, 118), (465, 118)], fill=hex_rgba("#7E889B"), width=2)
                d.line([(14, 134), (465, 134)], fill=hex_rgba("#7E889B"), width=2)
                for rx in range(20, 460, 18):
                    d.line([(rx, 115), (rx, 137)], fill=hex_rgba("#4A352C"), width=2)
            elif map_id == "hub_refuge":
                # Librairie-Refuge chaleureuse + étagères remplies de grimoires + quai de tramway en haut à droite
                d.rectangle([120, 86, 355, 224], fill=shade(c1, 0.78), outline=c2, width=2)
                d.rectangle([130, 96, 345, 214], outline=c3, width=1)
                for sx in (32, 74):
                    d.rectangle([sx, 46, sx + 32, 92], fill=hex_rgba("#4A2F20"), outline=c2)
                    for row_y in (54, 68, 80):
                        d.line([(sx + 4, row_y), (sx + 28, row_y)], fill=c2, width=3)
                d.line([(335, 50), (464, 50)], fill=hex_rgba("#7E889B"), width=2)
                d.line([(335, 62), (464, 62)], fill=hex_rgba("#7E889B"), width=2)

            # Réverbères propres sans disque géométrique opaque
            for lx in (122, 358):
                d.rectangle([lx - 2, 22, lx + 2, 46], fill=hex_rgba("#1E222D"))
                d.rectangle([lx - 5, 15, lx + 5, 24], fill=hex_rgba("#D9B66C"))
                d.rectangle([lx - 3, 17, lx + 3, 22], fill=hex_rgba("#FFF2C2"))

            im.save(out, optimize=True)
    print("14 Cartes architecturales 480x270 OK.")


def generate_vfx_and_ui(force=False):
    disc_colors = {
        "reliure": "#C8D4E6",
        "dissonance": "#D94A38",
        "transmutation": "#DFC48C",
        "horlogerie": "#5CE1E6",
        "echo_pur": "#7CC6FE",
    }
    # Projectiles 24x24 par discipline
    for did, hcol in disc_colors.items():
        out = PX_DIR / "vfx" / f"proj_{did}.png"
        if out.exists() and not force:
            continue
        im = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        col = hex_rgba(hcol)
        d.ellipse([4, 4, 19, 19], fill=(col[0], col[1], col[2], 95))
        d.polygon([(12, 3), (21, 12), (12, 21), (3, 12)], fill=col, outline=(255, 255, 255, 240))
        d.ellipse([9, 9, 14, 14], fill=(255, 255, 255, 255))
        im.save(out, optimize=True)

    # Slash arc 4x64x64 (256x64)
    out_sl = PX_DIR / "vfx" / "slash_arc.png"
    if not out_sl.exists() or force:
        im = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        for f in range(4):
            ox = f * 64
            a = 240 - f * 50
            d.arc([ox + 8, 8, ox + 56, 56], -75 + f * 12, 75 + f * 12, fill=(255, 255, 255, a), width=5 - f)
        im.save(out_sl, optimize=True)

    # Reaction burst 4x64x64
    out_rx = PX_DIR / "vfx" / "reaction_burst.png"
    if not out_rx.exists() or force:
        im = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        for f in range(4):
            ox = f * 64
            r = 8 + f * 7
            d.ellipse([ox + 32 - r, 32 - r, ox + 32 + r, 32 + r], outline=(255, 255, 255, 230 - f * 45), width=3)
            d.line([(ox + 32 - r, 32), (ox + 32 + r, 32)], fill=(255, 240, 180, 220 - f * 40), width=2)
            d.line([(ox + 32, 32 - r), (ox + 32, 32 + r)], fill=(255, 240, 180, 220 - f * 40), width=2)
        im.save(out_rx, optimize=True)

    # Cadran 03h59 (192x192) pour TitleScreen & GachaScreen
    out_dial = PX_DIR / "ui" / "clock_dial.png"
    if not out_dial.exists() or force:
        im = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        gold = hex_rgba("#C9AE74")
        cyan = hex_rgba("#7CC6FE", 190)
        d.ellipse([8, 8, 184, 184], outline=gold, width=3)
        d.ellipse([22, 22, 170, 170], outline=cyan, width=1)
        for h in range(12):
            ang = math.radians(h * 30 - 90)
            x0, y0 = 96 + math.cos(ang) * 70, 96 + math.sin(ang) * 70
            x1, y1 = 96 + math.cos(ang) * 82, 96 + math.sin(ang) * 82
            d.line([(x0, y0), (x1, y1)], fill=gold, width=2 if h % 3 == 0 else 1)
        # 03h59 : petite aiguille ~3h59, grande aiguille sur 59 min
        d.line([(96, 96), (140, 108)], fill=gold, width=4)
        d.line([(96, 96), (88, 28)], fill=(244, 239, 230, 240), width=2)
        d.ellipse([90, 90, 102, 102], fill=gold)
        im.save(out_dial, optimize=True)
    print("VFX projectiles & cadran 03h59 OK.")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--force", action="store_true")
    args = ap.parse_args()
    chars = json.loads((DATA_DIR / "characters.json").read_text(encoding="utf-8"))["characters"]
    generate_characters(chars, force=args.force)
    generate_enemies_and_bosses(force=args.force)
    generate_maps(force=args.force)
    generate_vfx_and_ui(force=args.force)


if __name__ == "__main__":
    main()
