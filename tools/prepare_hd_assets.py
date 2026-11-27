#!/usr/bin/env python3
"""
Prépare et optimise les 24 illustrations HD et découpe les triptyques d'expressions
en 3 portraits individuels + 1 avatar carré par personnage. (Idempotent)
"""
import json
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC_HD = ROOT.parent / "illustrations" / "hd"
OUT_HD = ROOT / "assets" / "hd"
OUT_PORTRAITS = ROOT / "assets" / "portraits"
OUT_HD.mkdir(parents=True, exist_ok=True)
OUT_PORTRAITS.mkdir(parents=True, exist_ok=True)


def main():
    chars = json.loads((ROOT / "data" / "characters.json").read_text(encoding="utf-8"))["characters"]
    done = 0
    for c in chars:
        slug = c["slug"]
        src_full = SRC_HD / f"{slug}_hd.png"
        src_expr = SRC_HD / f"{slug}_expressions.png"
        dst_full = OUT_HD / f"{slug}_hd.png"
        dst_exprs = [OUT_PORTRAITS / f"{slug}_expr_{i}.png" for i in range(3)]
        dst_avatar = OUT_PORTRAITS / f"{slug}_avatar.png"

        if not dst_full.exists() and src_full.exists():
            im = Image.open(src_full).convert("RGBA")
            # Normalise à 640x1146 pour garder une excellente netteté tout en optimisant la RAM mobile
            im = im.resize((640, 1146), Image.Resampling.LANCZOS)
            im.save(dst_full, optimize=True)

        if src_expr.exists() and (not all(p.exists() for p in dst_exprs) or not dst_avatar.exists()):
            sheet = Image.open(src_expr).convert("RGBA")
            w, h = sheet.size
            panel_w = w / 3.0
            margin = max(6, int(w * 0.008))
            for i in range(3):
                if not dst_exprs[i].exists():
                    x0 = int(i * panel_w + (margin if i > 0 else 2))
                    x1 = int((i + 1) * panel_w - (margin if i < 2 else 2))
                    crop = sheet.crop((x0, 2, x1, h - 2))
                    crop = crop.resize((360, 600), Image.Resampling.LANCZOS)
                    crop.save(dst_exprs[i], optimize=True)

            if not dst_avatar.exists():
                # Avatar centré sur le visage du panneau 0
                p0 = Image.open(dst_exprs[0])
                pw, ph = p0.size
                av = p0.crop((int(pw * 0.10), int(ph * 0.06), int(pw * 0.90), int(ph * 0.06 + pw * 0.80)))
                av = av.resize((128, 128), Image.Resampling.LANCZOS)
                av.save(dst_avatar, optimize=True)

        done += 1
    print(f"HD & Portraits prêts pour {done}/24 personnages.")


if __name__ == "__main__":
    main()
