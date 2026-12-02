"""Membuat ikon toolbar 64x64 secara prosedural (bebas lisensi).

Jalankan dari akar proyek:  python tools/generate_icons.py
Perlu Python 3 dan Pillow:  pip install pillow
"""
from pathlib import Path
from PIL import Image, ImageDraw

SIZE = 64
FG = (255, 236, 200, 255)
ACCENT = (255, 140, 190, 255)
OUT = Path(__file__).resolve().parent.parent / "assets" / "icons" / "toolbar"


def tembok(d):
    d.rectangle([8, 14, 56, 50], outline=FG, width=3)
    for y in (26, 38):
        d.line([8, y, 56, y], fill=FG, width=3)
    d.line([32, 14, 32, 26], fill=FG, width=3)
    d.line([20, 26, 20, 38], fill=FG, width=3)
    d.line([44, 26, 44, 38], fill=FG, width=3)
    d.line([32, 38, 32, 50], fill=FG, width=3)


def pohon(d):
    d.polygon([(32, 6), (14, 34), (50, 34)], fill=FG)
    d.polygon([(32, 18), (10, 46), (54, 46)], fill=FG)
    d.rectangle([28, 46, 36, 58], fill=ACCENT)


def batu(d):
    d.polygon([(10, 50), (16, 28), (30, 16), (46, 22), (56, 40), (52, 50)], fill=FG)
    d.line([30, 16, 34, 34, 52, 50], fill=ACCENT, width=2)


def tanaman(d):
    d.line([32, 58, 32, 32], fill=FG, width=3)
    d.ellipse([22, 44, 32, 50], fill=FG)
    for cx, cy in ((32, 18), (44, 28), (20, 28), (38, 12), (26, 12)):
        d.ellipse([cx - 7, cy - 7, cx + 7, cy + 7], fill=ACCENT)
    d.ellipse([26, 22, 38, 34], fill=FG)


def pagar(d):
    for x in (12, 30, 48):
        d.rectangle([x, 12, x + 6, 56], fill=FG)
        d.polygon([(x, 12), (x + 3, 6), (x + 6, 12)], fill=FG)
    d.rectangle([8, 24, 56, 29], fill=ACCENT)
    d.rectangle([8, 40, 56, 45], fill=ACCENT)


def tenda(d):
    d.polygon([(32, 8), (6, 54), (58, 54)], fill=FG)
    d.polygon([(32, 28), (22, 54), (42, 54)], fill=ACCENT)
    d.line([32, 8, 32, 28], fill=ACCENT, width=2)


def api(d):
    d.polygon([(32, 6), (46, 28), (50, 42), (42, 56), (22, 56), (14, 42), (20, 26), (28, 34)], fill=ACCENT)
    d.polygon([(32, 28), (40, 42), (38, 52), (26, 52), (24, 42)], fill=FG)


def lentera(d):
    d.arc([20, 4, 44, 24], 180, 360, fill=FG, width=3)
    d.rectangle([22, 14, 42, 20], fill=FG)
    d.rectangle([24, 20, 40, 48], outline=FG, width=3)
    d.rectangle([28, 26, 36, 42], fill=ACCENT)
    d.rectangle([22, 48, 42, 54], fill=FG)


def hapus(d):
    d.line([14, 14, 50, 50], fill=ACCENT, width=7)
    d.line([50, 14, 14, 50], fill=ACCENT, width=7)


ICONS = {
    "tembok": tembok, "pohon": pohon, "batu": batu, "tanaman": tanaman, "pagar": pagar,
    "tenda": tenda, "api": api, "lentera": lentera, "hapus": hapus,
}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, draw_fn in ICONS.items():
        img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
        draw_fn(ImageDraw.Draw(img))
        img.save(OUT / f"{name}.png")
        print("dibuat:", OUT / f"{name}.png")


if __name__ == "__main__":
    main()
