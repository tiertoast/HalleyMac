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

W, H, SCALE = 600, 400, 4
PW, PH = W * SCALE, H * SCALE
rng = random.Random(20261010)


def pt(value: float) -> int:
    return round(value * SCALE)


def font(size: int, bold: bool = False):
    paths = [
        "/System/Library/Fonts/Supplemental/Futura.ttc",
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

    # Aloni diffusi intorno alle icone, senza riquadri invadenti.
    for cx in (145, 453):
        halo = Image.new("RGBA", (PW, PH))
        d = ImageDraw.Draw(halo)
        d.ellipse((pt(cx-88), pt(167), pt(cx+88), pt(293)),
                  fill=(212, 233, 255, 145))
        halo = halo.filter(ImageFilter.GaussianBlur(pt(26)))
        img.paste(halo, (0, 0), halo)

    # Finder sceglie il colore delle etichette, di solito nero: uno sfondo
    # chiaro esattamente dietro ai nomi garantisce contrasto senza alterare
    # l'atmosfera blu/viola dell'immagine.
    labels = Image.new("RGBA", (PW, PH))
    ld = ImageDraw.Draw(labels)
    for cx, width in [(145, 112), (455, 125)]:
        x0, x1 = pt(cx - width/2), pt(cx + width/2)
        y0, y1 = pt(265), pt(292)
        ld.rounded_rectangle((x0, y0, x1, y1), radius=pt(13),
                             fill=(237, 242, 253, 213))
    img.paste(labels, (0, 0), labels)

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
    heading = "HalleyMac"
    heading_font = font(32, True)
    bounds = draw.textbbox((0, 0), heading, font=heading_font)
    draw.text(((PW - (bounds[2] - bounds[0])) // 2, pt(24)),
              heading, font=heading_font, fill=(249, 252, 255, 255))

    # Freccia basata su curve Bézier arrotondate; disegno a 4x con
    # successivo antialiasing Lanczos per evitare spigoli poligonali.
    soft = (198, 219, 252, 238)
    cy = 206.0
    stroke = pt(5.4)
    radius = stroke / 2

    def cap(x: float, y: float):
        px, py = pt(x), pt(y)
        draw.ellipse((round(px-radius), round(py-radius),
                      round(px+radius), round(py+radius)), fill=soft)

    for x1, x2 in [(238, 246), (261, 274), (290, 348)]:
        draw.line((pt(x1), pt(cy), pt(x2), pt(cy)),
                  fill=soft, width=stroke)
        cap(x1, cy)
        cap(x2, cy)

    def cubic(p0, p1, p2, p3, samples=80):
        points = []
        for i in range(samples + 1):
            t = i / samples
            q = 1 - t
            x = q*q*q*p0[0] + 3*q*q*t*p1[0] + 3*q*t*t*p2[0] + t*t*t*p3[0]
            y = q*q*q*p0[1] + 3*q*q*t*p1[1] + 3*q*t*t*p2[1] + t*t*t*p3[1]
            points.append((pt(x), pt(y)))
        draw.line(points, fill=soft, width=stroke, joint="curve")

    # Due curve incontrano la punta con un raccordo organico.
    cubic((327, 182), (335, 187), (344, 199), (354, 206))
    cubic((354, 206), (344, 214), (334, 225), (327, 230))
    cap(327, 182)
    cap(327, 230)
    cap(354, 206)

    return img


def main(path_1x: str, path_2x: str):
    image_2x = background()
    one = image_2x.resize((W, H), Image.Resampling.LANCZOS)
    retina = image_2x.resize((W * 2, H * 2), Image.Resampling.LANCZOS)
    first = Path(path_1x)
    second = Path(path_2x)
    first.parent.mkdir(parents=True, exist_ok=True)
    second.parent.mkdir(parents=True, exist_ok=True)
    one.save(first, "PNG", optimize=True, dpi=(72, 72))
    retina.save(second, "PNG", optimize=True, dpi=(72, 72))
    print(f"DMG: sfondo {W}x{H} pt, Retina {2*W}x{2*H}, antialiasing 4x")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit("Uso: render_dmg_background.py <1x.png> <2x.png>")
    main(sys.argv[1], sys.argv[2])
