#!/usr/bin/env python3
"""Sfondo originale HalleyMac 0.5 per il Finder del DMG (1600x960, Retina).

Non contiene screenshot, loghi proprietari o immagini di atti amministrativi.
Il DMG stesso presenta le icone reali di HalleyMac e della cartella Applicazioni.
"""
from __future__ import annotations

import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

WIDTH, HEIGHT = 1600, 960
SCALE = 2
rng = random.Random(260509)


def font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for candidate in (
        "/System/Library/Fonts/Supplemental/Arial Bold.ttf" if bold
        else "/System/Library/Fonts/Supplemental/Arial.ttf",
        "/System/Library/Fonts/Supplemental/Avenir Next.ttc",
        "/System/Library/Fonts/Helvetica.ttc",
    ):
        try:
            return ImageFont.truetype(candidate, size)
        except OSError:
            pass
    return ImageFont.load_default(size=size)


def main(output: str) -> None:
    # Blu notte con leggera transizione verso il viola.
    image = Image.new("RGB", (WIDTH, HEIGHT), "#050d2c")
    draw = ImageDraw.Draw(image)
    for y in range(HEIGHT):
        t = y / HEIGHT
        draw.line((0, y, WIDTH, y),
                  fill=(int(5 + 16 * t), int(19 - 6 * t), int(56 + 27 * t)))

    # Nebulose soffuse, distribuite dietro alle icone del Finder.
    for x, y, rx, ry, color, blur in [
        (120, 300, 390, 310, (33, 123, 247, 138), 132),
        (180, 720, 500, 330, (177, 42, 236, 160), 160),
        (1330, 220, 390, 340, (29, 91, 224, 104), 150),
        (1170, 840, 480, 250, (130, 50, 206, 115), 140),
        (775, 520, 410, 190, (59, 48, 175, 65), 160),
    ]:
        veil = Image.new("RGBA", (WIDTH, HEIGHT))
        d = ImageDraw.Draw(veil)
        d.ellipse((x - rx, y - ry, x + rx, y + ry), fill=color)
        veil = veil.filter(ImageFilter.GaussianBlur(blur))
        image.paste(veil, (0, 0), veil)

    # Stelle fini e ripetibili: non interferiscono con i titoli di Finder.
    stars = Image.new("RGBA", (WIDTH, HEIGHT))
    sd = ImageDraw.Draw(stars)
    for index in range(220):
        x = rng.randrange(20, WIDTH - 20)
        y = rng.randrange(25, HEIGHT - 25)
        radius = 2 if index % 23 == 0 else 1
        alpha = rng.randrange(60, 176)
        sd.ellipse((x - radius, y - radius, x + radius, y + radius),
                   fill=(218, 233, 255, alpha))
    image.paste(stars, (0, 0), stars)

    draw = ImageDraw.Draw(image, "RGBA")
    # Tracciato sobrio che suggerisce un'orbita cometa nella zona superiore.
    orbit = []
    for i in range(101):
        t = i / 100
        x = 60 + 1460 * t
        y = 190 + 60 * math.sin((t + .2) * math.pi * 1.1)
        orbit.append((int(x), int(y)))
    draw.line(orbit, fill=(137, 151, 251, 47), width=3)

    # Etichetta alto-sinistra, freccia centrale e istruzione finale.
    draw.text((83, 62), "HALLEYMAC", font=font(48, bold=True),
              fill=(244, 247, 255, 248))
    draw.text((87, 125), "INSTALLAZIONE  ·  macOS", font=font(22),
              fill=(202, 213, 251, 190))

    cx, cy = 790, 555
    draw.line((cx - 145, cy, cx + 118, cy), fill=(189, 224, 255, 192),
              width=8, joint="curve")
    draw.polygon(((cx + 118, cy - 24), (cx + 171, cy),
                  (cx + 118, cy + 24)), fill=(189, 224, 255, 220))

    caption = "TRASCINA HALLEYMAC IN APPLICAZIONI"
    bounds = draw.textbbox((0, 0), caption, font=font(30, bold=True))
    draw.text(((WIDTH - (bounds[2] - bounds[0])) / 2, 829),
              caption, font=font(30, bold=True), fill=(245, 247, 255, 238))
    note = "Client macOS indipendente · Versione Beta"
    bounds = draw.textbbox((0, 0), note, font=font(20))
    draw.text(((WIDTH - (bounds[2] - bounds[0])) / 2, 881), note,
              font=font(20), fill=(206, 211, 240, 200))

    destination = Path(output)
    destination.parent.mkdir(parents=True, exist_ok=True)
    image.save(destination, "PNG", optimize=True)
    print(f"DMG: sfondo cosmico {WIDTH}x{HEIGHT} creato in {destination}")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("Uso: render_dmg_background.py <background.png>")
    main(sys.argv[1])
