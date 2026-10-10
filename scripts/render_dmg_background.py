#!/usr/bin/env python3
"""Sfondo Finder 600 × 400 punti, alta densità Retina 1200 × 800.

La risoluzione logica del canvas coincide con la finestra Finder: niente
raddoppio/crop inatteso. Genera PNG 1x e @2x da uno stesso disegno.
Le icone HalleyMac e Applications sono vere icone Finder, NON dipinte.
"""
from __future__ import annotations

import math
import random
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H, SCALE = 600, 400, 2
PW, PH = W * SCALE, H * SCALE
rng = random.Random(20261010)


def pt(value: float) -> int:
    return round(value * SCALE)


def font(size: int, bold: bool = False):
    paths = [
        "/System/Library/Fonts/Supplemental/Arial Bold.ttf"
        if bold else "/System/Library/Fonts/Supplemental/Arial.ttf",
        "/System/Library/Fonts/Supplemental/Avenir Next.ttc",
        "/System/Library/Fonts/Helvetica.ttc",
    ]
    for path in paths:
        try:
            return ImageFont.truetype(path, pt(size))
        except OSError:
            continue
    return ImageFont.load_default()


def background() -> Image.Image:
    img = Image.new("RGB", (PW, PH), "#091739")
    draw = ImageDraw.Draw(img)
    for y in range(PH):
        t = y / PH
        # Distese di blu e viola, in linea con l'icona approvata.
        draw.line((0, y, PW, y),
                  fill=(int(8 + 18 * t), int(32 - 14 * t), int(82 + 25 * t)))

    for x, y, radius, color, blur in [
        (55, 115, 230, (20, 150, 250, 155), 54),
        (110, 365, 260, (132, 40, 200, 200), 65),
        (530, 130, 215, (25, 97, 245, 130), 52),
        (530, 405, 230, (105, 34, 173, 128), 60),
    ]:
        veil = Image.new("RGBA", (PW, PH))
        painter = ImageDraw.Draw(veil)
        r = pt(radius)
        cx, cy = pt(x), pt(y)
        painter.ellipse((cx-r, cy-r, cx+r, cy+r), fill=color)
        veil = veil.filter(ImageFilter.GaussianBlur(pt(blur)))
        img.paste(veil, (0, 0), veil)

    # Piccoli aloni per rendere leggibili le etichette nere del Finder
    # sotto le icone senza inserire banner o riquadri vistosi.
    for cx in (145, 453):
        halo = Image.new("RGBA", (PW, PH))
        d = ImageDraw.Draw(halo)
        d.ellipse((pt(cx-82), pt(171), pt(cx+82), pt(291)),
                  fill=(219, 235, 255, 145))
        halo = halo.filter(ImageFilter.GaussianBlur(pt(29)))
        img.paste(halo, (0, 0), halo)

    stars = Image.new("RGBA", (PW, PH))
    d = ImageDraw.Draw(stars)
    for i in range(90):
        x = rng.randrange(pt(12), PW-pt(12))
        y = rng.randrange(pt(14), PH-pt(10))
        r = 2 if i % 17 == 0 else 1
        a = rng.randrange(50, 150)
        d.ellipse((x-r, y-r, x+r, y+r), fill=(229, 237, 255, a))
    img.paste(stars, (0, 0), stars)

    draw = ImageDraw.Draw(img, "RGBA")
    # Titolo sobrio, NESSUNA scritta nel footer né sottotitolo.
    draw.text((pt(30), pt(27)), "HalleyMac", font=font(26, True),
              fill=(249, 252, 255, 255))

    # Freccia grafica come la reference: tratto tondo, due piccoli segmenti,
    # corpo arrotondato e punta ad angolo con giunzioni morbide.
    arrow = (179, 219, 247, 220)
    soft = (183, 209, 245, 229)
    cy = pt(206)
    thickness = pt(6)
    segments = [(239, 259), (271, 283), (297, 353)]
    for x1, x2 in segments:
        draw.line(((pt(x1), cy), (pt(x2), cy)), fill=soft, width=thickness)
        for x in (x1, x2):
            r = thickness // 2
            draw.ellipse((pt(x)-r, cy-r, pt(x)+r, cy+r), fill=soft)
    draw.line([(pt(332), pt(186)), (pt(353), cy), (pt(332), pt(226))],
              fill=soft, width=thickness, joint="curve")
    for x, y in [(332, 186), (353, 206), (332, 226)]:
        r = thickness // 2
        draw.ellipse((pt(x)-r, pt(y)-r, pt(x)+r, pt(y)+r), fill=soft)

    return img


def main(path_1x: str, path_2x: str):
    image_2x = background()
    one = image_2x.resize((W, H), Image.Resampling.LANCZOS)
    first = Path(path_1x)
    second = Path(path_2x)
    first.parent.mkdir(parents=True, exist_ok=True)
    second.parent.mkdir(parents=True, exist_ok=True)
    one.save(first, "PNG", optimize=True, dpi=(72, 72))
    image_2x.save(second, "PNG", optimize=True, dpi=(72, 72))
    print(f"DMG: sfondo {W}x{H} pt con Retina {PW}x{PH} px")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit("Uso: render_dmg_background.py <1x.png> <2x.png>")
    main(sys.argv[1], sys.argv[2])
