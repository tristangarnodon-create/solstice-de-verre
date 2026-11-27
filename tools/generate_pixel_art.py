#!/usr/bin/env python3
"""
Générateur complet de pixel art chibi (40x48), ennemis, boss, tilesets des 6 quartiers,
props animés, VFX et icônes UI pour Solstice de Verre. (Idempotent)
"""
import json
import math
import random
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
DATA_DIR = ROOT / "data"
PX_DIR = ROOT / "assets" / "pixel"
for sub in ["characters", "enemies", "bosses", "tilesets", "props", "vfx", "ui"]:
    (PX_DIR / sub).mkdir(parents=True, exist_ok=True)


def hex_rgba(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def shade(col, factor):
    r = max(0, min(255, int(col[0] * factor)))
    g = max(0, min(255, int(col[1] * factor)))
    b = max(0, min(255, int(col[2] * factor)))
    return (r, g, b, col[3])


def mix(c1, c2, t):
    return tuple(int(c1[i] * (1 - t) + c2[i] * t) for i in range(4))


# Traits distinctifs par personnage (coiffure, peau, couleur cheveux, arme type, accessoire)
CHAR_LOOK = {
    "seraphine": {"hair": "#C8D4E6", "hair_style": "long", "skin": "#F2DDD0", "weapon": "rapier", "eye": "#7D74A8", "hat": "ribbon"},
    "cassien":   {"hair": "#20222C", "hair_style": "swept", "skin": "#E6CBB8", "weapon": "staff", "eye": "#C9A45C", "hat": "streak"},
    "eliott":    {"hair": "#6A5E58", "hair_style": "medium", "skin": "#EFE0D5", "weapon": "bowblade", "eye": "#C88A3B", "hat": "none"},
    "isolde":    {"hair": "#182030", "hair_style": "bun", "skin": "#F0DDD2", "weapon": "scissors", "eye": "#7AB3A8", "hat": "none"},
    "noemi":     {"hair": "#C85A38", "hair_style": "bob", "skin": "#F5DFD0", "weapon": "lantern", "eye": "#D49B54", "hat": "beret"},
    "kaelen":    {"hair": "#1C1D22", "hair_style": "spiky", "skin": "#E5C6B5", "weapon": "scythe", "eye": "#7F91A3", "hat": "scarf"},
    "lyra":      {"hair": "#16161B", "hair_style": "ponytail", "skin": "#F0D9CB", "weapon": "fans", "eye": "#D93829", "hat": "ribbon"},
    "darius":    {"hair": "#5E3E2A", "hair_style": "short", "skin": "#DFC0AB", "weapon": "claws", "eye": "#C9A75A", "hat": "glasses"},
    "soren":     {"hair": "#DDE2EA", "hair_style": "short", "skin": "#F2E0D4", "weapon": "shield", "eye": "#6AA2D4", "hat": "none"},
    "maelis":    {"hair": "#E2E6EC", "hair_style": "long", "skin": "#F5E3D8", "weapon": "harp", "eye": "#7BB4E0", "hat": "none"},
    "aurelia":   {"hair": "#EBDDB8", "hair_style": "wavy", "skin": "#F4E2D8", "weapon": "parasol", "eye": "#8C4B8F", "hat": "rose"},
    "julien":    {"hair": "#D8C29D", "hair_style": "swept", "skin": "#EFE0D4", "weapon": "cards", "eye": "#E5B842", "hat": "none"},
    "viktorien": {"hair": "#8B93A0", "hair_style": "short", "skin": "#DFC3B0", "weapon": "greatsword", "eye": "#B5945B", "hat": "fur"},
    "celeste":   {"hair": "#DFB4BC", "hair_style": "twin", "skin": "#F6E8E2", "weapon": "chains", "eye": "#B57C8E", "hat": "ribbon"},
    "malachie":  {"hair": "#5A5E6B", "hair_style": "short", "skin": "#E2CCBE", "weapon": "censer", "eye": "#9CA3B0", "hat": "hood"},
    "alaric":    {"hair": "#C4C8D0", "hair_style": "long", "skin": "#E8D2C2", "weapon": "astrolabe", "eye": "#D4AE5E", "hat": "blindfold"},
    "eleonore":  {"hair": "#1E222D", "hair_style": "bob", "skin": "#EFE0D4", "weapon": "compass", "eye": "#D9933B", "hat": "goggles"},
    "alba":      {"hair": "#EEF1F7", "hair_style": "bob", "skin": "#FAFAF8", "weapon": "blade", "eye": "#F0A840", "hat": "halo"},
    "hadrien":   {"hair": "#3D4454", "hair_style": "swept", "skin": "#EAD5C8", "weapon": "needles", "eye": "#52A7D9", "hat": "monocle"},
    "yuna":      {"hair": "#2B2220", "hair_style": "ponytail", "skin": "#F0DDD0", "weapon": "rod", "eye": "#E6A445", "hat": "none"},
    "orphee":    {"hair": "#D5DCE6", "hair_style": "long", "skin": "#EAEFF5", "weapon": "keyblade", "eye": "#E6D59C", "hat": "butterflies"},
    "iris":      {"hair": "#D6D8EE", "hair_style": "long", "skin": "#F4E8EE", "weapon": "musicbox", "eye": "#7CC6FE", "hat": "ribbon"},
    "dante":     {"hair": "#3E342D", "hair_style": "short", "skin": "#D8B59B", "weapon": "railkey", "eye": "#D98A3C", "hat": "cap"},
    "veronica":  {"hair": "#181B22", "hair_style": "ponytail", "skin": "#ECD6C8", "weapon": "rifle", "eye": "#35C2C9", "hat": "none"},
}

DISC_GLOW = {
    "reliure": "#C8D4E6",
    "dissonance": "#D94A38",
    "transmutation": "#DFC48C",
    "horlogerie": "#5CE1E6",
    "echo_pur": "#7CC6FE",
}


def draw_chibi_frame(c, state, frame_idx):
    """Dessine une frame 40x48 pixel art chibi expressive avec ombrage & arme."""
    img = Image.new("RGBA", (40, 48), (0, 0, 0, 0))
    px = img.load()
    d = ImageDraw.Draw(img)

    look = CHAR_LOOK[c["id"]]
    pal = c["palette"]
    coat = hex_rgba(pal[0])
    coat_hi = shade(coat, 1.35)
    coat_sh = shade(coat, 0.65)
    accent = hex_rgba(pal[2] if len(pal) > 2 else "#C9AE74")
    trim = hex_rgba(pal[1] if len(pal) > 1 else "#F4EFE6")
    hair = hex_rgba(look["hair"])
    hair_sh = shade(hair, 0.72)
    hair_hi = shade(hair, 1.22)
    skin = hex_rgba(look["skin"])
    skin_sh = shade(skin, 0.84)
    eye = hex_rgba(look["eye"])
    outline = (18, 20, 30, 255)
    glow = hex_rgba(DISC_GLOW[c["discipline"]], 210)

    # Offsets d'animation
    bob = 0
    step_l, step_r = 0, 0
    lean_x = 0
    arm_swing = 0
    slash_phase = -1
    tilt_ko = False

    if state == "idle":
        bob = [0, 0, 1, 0, 0, 1][frame_idx % 6]
    elif state == "walk":
        bob = [0, -1, 0, 0, -1, 0][frame_idx % 6]
        step_l = [-2, -1, 1, 2, 1, -1][frame_idx % 6]
        step_r = [2, 1, -1, -2, -1, 1][frame_idx % 6]
        arm_swing = step_l
    elif state == "dash":
        lean_x = 3
        bob = 1
        step_l, step_r = -3, 3
    elif state == "parry":
        lean_x = -1
        arm_swing = -3
    elif state == "attack":
        lean_x = 2 if frame_idx in (1, 3, 5) else 0
        arm_swing = -2 + (frame_idx % 2) * 5
        slash_phase = frame_idx
    elif state == "skill":
        bob = -2 if frame_idx in (1, 2, 3) else 0
        arm_swing = -4
        slash_phase = frame_idx
    elif state == "ultimate":
        bob = -3 if frame_idx in (1, 2, 3, 4) else -1
        arm_swing = -5
        slash_phase = frame_idx
    elif state == "hurt":
        lean_x = -2
        bob = 1
    elif state == "ko":
        tilt_ko = frame_idx >= 1

    # Ombre au sol
    d.ellipse([11, 41, 29, 46], fill=(8, 10, 18, 120))

    if tilt_ko:
        # Sprite couché
        d.rectangle([8, 36, 32, 43], fill=coat, outline=outline)
        d.ellipse([6, 33, 18, 43], fill=hair, outline=outline)
        d.rectangle([9, 36, 15, 41], fill=skin)
        return img

    cx = 20 + lean_x
    hy = 9 + bob  # Haut de la tête

    # Jambes & bottes
    lx = cx - 4 + step_l // 2
    rx = cx + 2 + step_r // 2
    d.rectangle([lx, 36 + bob, lx + 3, 42], fill=shade(coat, 0.55), outline=outline)
    d.rectangle([rx, 36 + bob, rx + 3, 42], fill=shade(coat, 0.55), outline=outline)
    d.rectangle([lx - 1, 41, lx + 3, 43], fill=outline)
    d.rectangle([rx, 41, rx + 4, 43], fill=outline)

    # Cheveux arrière si longs
    if look["hair_style"] in ("long", "wavy", "twin", "ponytail"):
        d.rectangle([cx - 8, hy + 5, cx + 8, hy + 23], fill=hair_sh, outline=outline)

    # Torse & manteau chibi cintré
    d.polygon([(cx - 6, hy + 14), (cx + 6, hy + 14), (cx + 8, hy + 29), (cx - 8, hy + 29)], fill=coat, outline=outline)
    d.rectangle([cx - 2, hy + 15, cx + 2, hy + 24], fill=trim)
    d.line([(cx - 4, hy + 15), (cx + 4, hy + 15)], fill=accent)
    d.line([(cx - 5, hy + 22), (cx + 5, hy + 22)], fill=accent)
    # Ombrage manteau
    d.line([(cx - 6, hy + 16), (cx - 7, hy + 28)], fill=coat_sh)
    d.line([(cx + 5, hy + 16), (cx + 6, hy + 28)], fill=coat_hi)

    # Tête chibi (15x14 environ)
    d.ellipse([cx - 8, hy, cx + 8, hy + 15], fill=skin, outline=outline)
    d.arc([cx - 7, hy + 8, cx + 7, hy + 14], 15, 165, fill=skin_sh)

    # Yeux expressifs pixel art (2px x 3px avec reflet blanc)
    if state in ("hurt",):
        d.line([(cx - 5, hy + 8), (cx - 2, hy + 9)], fill=outline)
        d.line([(cx + 2, hy + 9), (cx + 5, hy + 8)], fill=outline)
    elif look["hat"] == "blindfold":
        d.rectangle([cx - 7, hy + 7, cx + 7, hy + 10], fill=hex_rgba("#1B263B"), outline=accent)
    else:
        for ex in (cx - 4, cx + 3):
            px[ex, hy + 8] = eye
            px[ex, hy + 9] = eye
            px[ex + 1 if ex < cx else ex - 1, hy + 9] = shade(eye, 0.7)
            px[ex, hy + 7] = (255, 255, 255, 255)
        if look["hat"] == "monocle":
            d.rectangle([cx + 2, hy + 7, cx + 5, hy + 10], outline=accent)

    # Cheveux avant & mèche
    d.arc([cx - 8, hy - 1, cx + 8, hy + 11], 180, 360, fill=hair, width=4)
    d.rectangle([cx - 7, hy + 1, cx + 7, hy + 5], fill=hair)
    d.line([(cx - 4, hy + 2), (cx - 5, hy + 7)], fill=hair_hi)
    d.line([(cx + 1, hy + 1), (cx + 2, hy + 6)], fill=hair_hi)
    d.line([(cx + 4, hy + 2), (cx + 6, hy + 8)], fill=hair)
    if look["hat"] == "streak" or c["id"] in ("seraphine", "kaelen"):
        d.line([(cx + 1, hy + 1), (cx + 2, hy + 6)], fill=(242, 244, 248, 255))

    # Accessoires distinctifs
    if look["hat"] == "ribbon":
        d.rectangle([cx + 4, hy + 1, cx + 8, hy + 4], fill=accent, outline=outline)
    elif look["hat"] == "cap":
        d.rectangle([cx - 8, hy - 1, cx + 9, hy + 3], fill=coat, outline=outline)
    elif look["hat"] == "beret":
        d.ellipse([cx - 9, hy - 2, cx + 7, hy + 3], fill=coat, outline=outline)
    elif look["hat"] == "scarf":
        d.rectangle([cx - 6, hy + 13, cx + 6, hy + 16], fill=hex_rgba("#A63429"), outline=outline)
    elif look["hat"] == "rose":
        d.ellipse([cx + 4, hy + 1, cx + 8, hy + 5], fill=(20, 16, 22, 255), outline=accent)
    elif look["hat"] == "goggles":
        d.rectangle([cx - 6, hy + 1, cx - 1, hy + 4], fill=hex_rgba("#5CE1E6"), outline=outline)
        d.rectangle([cx + 1, hy + 1, cx + 6, hy + 4], fill=hex_rgba("#5CE1E6"), outline=outline)
    elif look["hat"] == "halo":
        d.rectangle([cx - 2, hy + 16, cx + 2, hy + 19], fill=hex_rgba("#F0A840"))

    # Bras & arme signature
    wx = cx + 7
    wy = hy + 18 + arm_swing // 2
    d.rectangle([cx - 8, hy + 16, cx - 6, hy + 22], fill=coat_sh, outline=outline)
    d.rectangle([wx - 1, wy, wx + 2, wy + 5], fill=skin, outline=outline)

    wtype = look["weapon"]
    if wtype in ("rapier", "blade", "compass", "keyblade", "needles"):
        d.line([(wx + 1, wy + 2), (wx + 10, wy - 7)], fill=trim, width=2)
        d.point([(wx + 1, wy + 2)], fill=accent)
    elif wtype in ("scythe", "staff", "greatsword", "parasol", "railkey"):
        d.line([(wx, wy + 6), (wx + 7, wy - 12)], fill=accent, width=2)
        if wtype == "scythe":
            d.arc([wx + 1, wy - 16, wx + 12, wy - 6], 200, 350, fill=trim, width=2)
        elif wtype == "greatsword":
            d.line([(wx + 2, wy + 2), (wx + 9, wy - 12)], fill=hex_rgba("#2A2D36"), width=3)
    elif wtype in ("lantern", "censer", "astrolabe", "musicbox"):
        d.ellipse([wx + 1, wy + 1, wx + 6, wy + 6], fill=glow, outline=accent)
    elif wtype in ("shield",):
        d.rectangle([cx - 11, hy + 14, cx - 5, hy + 25], fill=accent, outline=trim)
    elif wtype in ("rifle",):
        d.line([(wx, wy + 2), (wx + 11, wy + 1)], fill=hex_rgba("#1D6B73"), width=2)
    else:
        d.line([(wx + 1, wy + 1), (wx + 7, wy - 4)], fill=glow, width=2)

    # FX d'attaque / parade / dash / skill / ultime
    if state == "dash":
        d.line([(cx - 12, hy + 16), (cx - 5, hy + 16)], fill=glow)
        d.line([(cx - 14, hy + 22), (cx - 6, hy + 22)], fill=glow)
    elif state == "parry":
        d.arc([cx - 12, hy + 6, cx + 12, hy + 30], -70, 70, fill=accent, width=2)
    elif slash_phase >= 0:
        r = 12 + (slash_phase % 3) * 2
        d.arc([cx - 4, hy + 6, cx + r, hy + 30], -80, 80, fill=glow, width=2)
        if state in ("skill", "ultimate"):
            d.ellipse([cx - 15, hy + 2, cx + 15, hy + 34], outline=glow)
            if state == "ultimate" and frame_idx in (2, 3, 4):
                for angle in range(0, 360, 45):
                    ax = int(cx + math.cos(math.radians(angle)) * 16)
                    ay = int(hy + 18 + math.sin(math.radians(angle)) * 14)
                    px[max(0, min(39, ax)), max(0, min(47, ay))] = (255, 255, 255, 255)

    return img


def generate_character_sheets(chars):
    # 7 rows x 6 cols of 40x48 = 240x336
    rows = [
        ("idle", 6),
        ("walk", 6),
        ("dash_parry", 6),
        ("attack", 6),
        ("skill", 6),
        ("ultimate", 6),
        ("hurt_ko", 6),
    ]
    count = 0
    for c in chars:
        out = PX_DIR / "characters" / f"{c['slug']}_sheet.png"
        if out.exists():
            count += 1
            continue
        sheet = Image.new("RGBA", (240, 336), (0, 0, 0, 0))
        for r_idx, (r_name, cols) in enumerate(rows):
            for col in range(cols):
                if r_name == "dash_parry":
                    st = "dash" if col < 3 else "parry"
                    fi = col if col < 3 else col - 3
                elif r_name == "hurt_ko":
                    st = "hurt" if col < 2 else ("ko" if col < 5 else "idle")
                    fi = col if col < 2 else (col - 2 if col < 5 else 0)
                else:
                    st = r_name
                    fi = col
                fr = draw_chibi_frame(c, st, fi)
                sheet.paste(fr, (col * 40, r_idx * 48))
        sheet.save(out, optimize=True)
        count += 1
    print(f"Spritesheets personnages: {count}/24")


def generate_enemies_and_bosses():
    eb = json.loads((DATA_DIR / "enemies_bosses.json").read_text(encoding="utf-8"))
    # Ennemis : 4x4 frames de 40x48 (160x192) -> idle, walk, attack, hurt
    for e in eb["enemies"]:
        out = PX_DIR / "enemies" / f"{e['id']}_sheet.png"
        if out.exists():
            continue
        sheet = Image.new("RGBA", (160, 192), (0, 0, 0, 0))
        col = hex_rgba(e["color"])
        dark = shade(col, 0.45)
        outline = (14, 14, 22, 255)
        for r, st in enumerate(["idle", "walk", "attack", "hurt"]):
            for f in range(4):
                fr = Image.new("RGBA", (40, 48), (0, 0, 0, 0))
                d = ImageDraw.Draw(fr)
                bob = (f % 2) if st in ("idle", "walk") else (-2 if st == "attack" else 1)
                d.ellipse([10, 40, 30, 46], fill=(8, 10, 18, 110))
                if e["behavior"] == "ranged_turret":
                    d.rectangle([12, 14 + bob, 28, 38 + bob], fill=dark, outline=outline)
                    d.ellipse([15, 18 + bob, 25, 28 + bob], fill=col)
                else:
                    d.polygon([(20, 8 + bob), (30, 22 + bob), (27, 40), (13, 40), (10, 22 + bob)], fill=dark, outline=outline)
                    d.ellipse([15, 13 + bob, 25, 21 + bob], fill=col)
                    d.point([(18, 17 + bob), (22, 17 + bob)], fill=(255, 255, 255, 255))
                if st == "attack" and f in (1, 2):
                    d.arc([8, 10, 34, 36], -60, 60, fill=col, width=2)
                sheet.paste(fr, (f * 40, r * 48))
        sheet.save(out, optimize=True)

    # Boss : 4x4 frames de 64x64 (256x256)
    for b in eb["bosses"]:
        out = PX_DIR / "bosses" / f"{b['id']}_sheet.png"
        if out.exists():
            continue
        sheet = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        col = hex_rgba(b["color"])
        dark = shade(col, 0.42)
        outline = (12, 12, 20, 255)
        for r, st in enumerate(["idle", "walk", "attack", "phase2"]):
            for f in range(4):
                fr = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
                d = ImageDraw.Draw(fr)
                bob = -1 if f in (1, 2) else 0
                d.ellipse([14, 54, 50, 61], fill=(8, 10, 18, 135))
                # Couronne/aura de boss
                if st == "phase2" or r == 2:
                    d.ellipse([10, 6 + bob, 54, 52 + bob], outline=col)
                d.polygon([(32, 8 + bob), (48, 22 + bob), (45, 52), (19, 52), (16, 22 + bob)], fill=dark, outline=outline)
                d.ellipse([24, 12 + bob, 40, 26 + bob], fill=shade(col, 0.85), outline=outline)
                d.rectangle([27, 17 + bob, 30, 20 + bob], fill=(255, 240, 200, 255))
                d.rectangle([34, 17 + bob, 37, 20 + bob], fill=(255, 240, 200, 255))
                d.line([(44, 24 + bob), (56, 10 + bob)], fill=col, width=3)
                if st == "attack" and f in (1, 2):
                    d.arc([6, 8, 58, 56], -70, 70, fill=(255, 245, 220, 230), width=3)
                sheet.paste(fr, (f * 64, r * 64))
        sheet.save(out, optimize=True)
    print("Ennemis & Boss pixel art prêts.")


def generate_tilesets_and_props():
    districts = json.loads((DATA_DIR / "districts.json").read_text(encoding="utf-8"))["districts"]
    rng = random.Random(42)
    for dist in districts:
        for mode in ("day", "white"):
            out = PX_DIR / "tilesets" / f"{dist['id']}_{mode}.png"
            if out.exists():
                continue
            # 4x2 tuiles de 32x32 = 128x64 (sol1, sol2, pave, bordure, mur, pilier, eau/rail, plaque)
            ts = Image.new("RGBA", (128, 64), (0, 0, 0, 255))
            d = ImageDraw.Draw(ts)
            p0 = hex_rgba(dist["palette"][0])
            p1 = hex_rgba(dist["palette"][1])
            p2 = hex_rgba(dist["palette"][2])
            p3 = hex_rgba(dist["palette"][3])
            if mode == "white":
                p0 = mix(p0, (20, 26, 44, 255), 0.45)
                p1 = mix(p1, (130, 170, 220, 255), 0.25)

            # Tuile (0,0) & (1,0): Pavés variés
            for tx in (0, 32):
                d.rectangle([tx, 0, tx + 31, 31], fill=p0)
                for y in range(0, 32, 8):
                    off = 4 if (y // 8) % 2 else 0
                    for x in range(0, 32, 8):
                        c_var = shade(p0, 0.92 + rng.random() * 0.22)
                        d.rectangle([tx + (x + off) % 32, y, tx + ((x + off) % 32) + 6, y + 6], fill=c_var, outline=shade(p0, 0.65))
            # Tuile (2,0): Allée décorative
            d.rectangle([64, 0, 95, 31], fill=p1)
            d.rectangle([66, 2, 93, 29], outline=p2)
            # Tuile (3,0): Eau / Rails
            d.rectangle([96, 0, 127, 31], fill=shade(p1, 0.7))
            d.line([(96, 8), (127, 8)], fill=p3)
            d.line([(96, 22), (127, 22)], fill=p3)
            # Tuile (0,1): Mur extérieur
            d.rectangle([0, 32, 31, 63], fill=shade(p1, 0.65), outline=shade(p0, 0.4))
            d.rectangle([2, 34, 29, 44], fill=p2)
            # Tuile (1,1): Pilier / Verrière
            d.rectangle([32, 32, 63, 63], fill=p0)
            d.rectangle([38, 34, 57, 61], fill=p1, outline=p2)
            # Tuile (2,1): Sceau au sol
            d.rectangle([64, 32, 95, 63], fill=p0)
            d.ellipse([68, 36, 91, 59], outline=p2)
            # Tuile (3,1): Passerelle / Tapis
            d.rectangle([96, 32, 127, 63], fill=mix(p1, p2, 0.35))
            d.line([(96, 34), (127, 34)], fill=p3)
            d.line([(96, 61), (127, 61)], fill=p3)
            ts.save(out, optimize=True)

    # Props: Diurne figé, Coffre mnésique, Lanterne, Livre d'argent, Tramway, Portail
    props = {
        "diurne_frozen.png": (32, 40),
        "memory_chest.png": (32, 32),
        "street_lantern.png": (24, 48),
        "silver_book.png": (24, 24),
        "ghost_tram.png": (128, 64),
        "quest_portal.png": (48, 48),
    }
    for name, (w, h) in props.items():
        out = PX_DIR / "props" / name
        if out.exists():
            continue
        im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        if name == "diurne_frozen.png":
            d.ellipse([8, 34, 24, 39], fill=(10, 14, 24, 120))
            d.rectangle([11, 16, 21, 35], fill=(110, 125, 150, 210), outline=(210, 225, 245, 255))
            d.ellipse([11, 5, 21, 15], fill=(165, 185, 215, 220), outline=(230, 240, 255, 255))
        elif name == "memory_chest.png":
            d.rectangle([4, 10, 27, 27], fill=(42, 32, 54, 255), outline=(217, 182, 108, 255), width=2)
            d.line([(4, 17), (27, 17)], fill=(217, 182, 108, 255), width=2)
            d.rectangle([13, 14, 18, 20], fill=(124, 198, 254, 255))
        elif name == "street_lantern.png":
            d.rectangle([10, 14, 13, 45], fill=(28, 34, 48, 255))
            d.rectangle([6, 4, 17, 15], fill=(230, 180, 90, 235), outline=(201, 174, 116, 255))
        elif name == "silver_book.png":
            d.rectangle([4, 4, 19, 19], fill=(29, 38, 64, 255), outline=(226, 232, 245, 255), width=2)
            d.line([(12, 4), (12, 19)], fill=(201, 174, 116, 255))
        elif name == "ghost_tram.png":
            d.rectangle([6, 12, 121, 54], fill=(27, 42, 66, 235), outline=(124, 198, 254, 255), width=2)
            for wx in range(16, 106, 20):
                d.rectangle([wx, 20, wx + 12, 34], fill=(222, 192, 120, 210), outline=(240, 246, 255, 255))
            d.ellipse([16, 52, 28, 62], fill=(40, 44, 58, 255))
            d.ellipse([98, 52, 110, 62], fill=(40, 44, 58, 255))
        elif name == "quest_portal.png":
            d.ellipse([4, 4, 43, 43], outline=(124, 198, 254, 255), width=3)
            d.ellipse([11, 11, 36, 36], fill=(60, 110, 180, 140), outline=(222, 192, 120, 255), width=2)
        im.save(out, optimize=True)
    print("Tilesets & Props prêts.")


def generate_vfx_and_ui():
    # VFX sheets (4 frames horizontales de 32x32 = 128x32)
    vfx_defs = {
        "vfx_reliure.png": "#C8D4E6",
        "vfx_dissonance.png": "#D94A38",
        "vfx_transmutation.png": "#DFC48C",
        "vfx_horlogerie.png": "#5CE1E6",
        "vfx_echo_pur.png": "#7CC6FE",
        "vfx_parry.png": "#F2E29B",
        "vfx_hit.png": "#FFFFFF",
    }
    for name, hcol in vfx_defs.items():
        out = PX_DIR / "vfx" / name
        if out.exists():
            continue
        im = Image.new("RGBA", (128, 32), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        col = hex_rgba(hcol)
        for f in range(4):
            ox = f * 32
            r = 4 + f * 3
            d.ellipse([ox + 16 - r, 16 - r, ox + 16 + r, 16 + r], outline=col, width=2)
            d.line([(ox + 16 - r, 16), (ox + 16 + r, 16)], fill=(255, 255, 255, 200))
            d.line([(ox + 16, 16 - r), (ox + 16, 16 + r)], fill=col)
        im.save(out, optimize=True)

    # Icônes UI 32x32
    icons = {
        "pearl_currency.png": "#7CC6FE",
        "silver_shard.png": "#E2E8F5",
        "mnemonic_ink.png": "#C9AE74",
        "rarity_UR.png": "#E6B84C",
        "rarity_SSR.png": "#D99A4E",
        "rarity_SR.png": "#9B7AD6",
        "rarity_R.png": "#6B96CC",
    }
    for name, hcol in icons.items():
        out = PX_DIR / "ui" / name
        if out.exists():
            continue
        im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        col = hex_rgba(hcol)
        d.polygon([(16, 2), (29, 16), (16, 29), (3, 16)], fill=col, outline=(255, 255, 255, 230))
        d.polygon([(16, 7), (24, 16), (16, 24), (8, 16)], fill=shade(col, 1.2))
        im.save(out, optimize=True)
    print("VFX & UI prêts.")


def main():
    chars = json.loads((DATA_DIR / "characters.json").read_text(encoding="utf-8"))["characters"]
    generate_character_sheets(chars)
    generate_enemies_and_bosses()
    generate_tilesets_and_props()
    generate_vfx_and_ui()


if __name__ == "__main__":
    main()
