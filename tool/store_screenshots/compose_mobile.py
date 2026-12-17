#!/usr/bin/env python3
"""Monta las capturas de Store Desk en iPhone y iPad para el App Store.

Lee raw-mobile/<dispositivo>-<idioma>-<aspecto>/ (mobile_capture_test.dart),
pinta la barra de estado, pone la pantalla dentro de un marco de dispositivo
y la coloca bajo un título, delante del mismo tipo de fondo que las de
escritorio:

  iPhone 6,9" -> 1320x2868
  iPad 13"    -> 2064x2752

    python3 tool/store_screenshots/compose_mobile.py [carpeta_de_salida]

Salida: <carpeta>/<iphone|ipad>/<idioma>/<aspecto>/NN-pantalla.png
"""

import pathlib
import sys

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from compose import CAPTIONS, font, rounded_mask, wallpaper  # noqa: E402

HERE = pathlib.Path(__file__).resolve().parent

DEVICES = {
    # lienzo, escala, alto de la barra de estado (pt), radio de pantalla (pt)
    "iphone": ((1320, 2868), 3, 62, 55),
    "ipad": ((2064, 2752), 2, 24, 18),
}

BACKGROUNDS = {
    "light": ([(238, 150, 120), (214, 96, 112), (150, 70, 140),
               (84, 52, 140), (40, 34, 100)],
              [(255, 214, 170), (250, 170, 150)], 5),
    "dark": ([(120, 60, 110), (84, 44, 110), (52, 34, 96),
              (30, 24, 70), (16, 14, 40)],
             [(40, 30, 80), (90, 50, 100)], 5),
}

_cache = {}


def background(size, appearance):
    key = (size, appearance)
    if key not in _cache:
        layers, sky, seed = BACKGROUNDS[appearance]
        _cache[key] = wallpaper(size, layers, sky, seed)
    return _cache[key].copy()


def status_bar(screen, scale, height, dark, phone):
    """Hora, cobertura, wifi y batería en la zona segura de arriba."""
    d = ImageDraw.Draw(screen)
    fg = (255, 255, 255) if dark else (0, 0, 0)
    w = screen.width
    cy = height * scale * (0.55 if phone else 0.5)
    f = font(17 * scale, "SemiBold")
    if phone:
        d.text((w * 0.17, cy), "9:41", font=f, anchor="mm", fill=fg)
        # Isla dinámica.
        iw, ih = 125 * scale, 37 * scale
        d.rounded_rectangle((w / 2 - iw / 2, 11 * scale, w / 2 + iw / 2,
                             11 * scale + ih), radius=ih / 2, fill=(0, 0, 0))
        right = w - 32 * scale
    else:
        d.text((20 * scale, cy), "9:41", font=font(13 * scale, "SemiBold"),
               anchor="lm", fill=fg)
        right = w - 20 * scale
    s = scale
    # Batería.
    bw, bh = 25 * s, 12 * s
    d.rounded_rectangle((right - bw, cy - bh / 2, right, cy + bh / 2),
                        radius=3.5 * s, outline=fg, width=max(1, int(s)))
    d.rounded_rectangle((right - bw + 2 * s, cy - bh / 2 + 2 * s,
                         right - 6 * s, cy + bh / 2 - 2 * s),
                        radius=2 * s, fill=fg)
    d.rounded_rectangle((right + 1.5 * s, cy - 2 * s, right + 3 * s,
                         cy + 2 * s), radius=s, fill=fg)
    # Wifi: tres arcos.
    wx = right - bw - 16 * s
    for i, r in enumerate((10, 6.5, 3)):
        r *= s
        if i < 2:
            d.arc((wx - r, cy + 4 * s - r, wx + r, cy + 4 * s + r),
                  225, 315, fill=fg, width=int(2.2 * s))
        else:
            d.pieslice((wx - r, cy + 4 * s - r, wx + r, cy + 4 * s + r),
                       225, 315, fill=fg)
    if phone:
        # Cobertura: cuatro barras.
        x = wx - 32 * s
        for i in range(4):
            h = (4 + i * 2.6) * s
            d.rounded_rectangle((x + i * 5 * s, cy + 5 * s - h,
                                 x + i * 5 * s + 3 * s, cy + 5 * s),
                                radius=s, fill=fg)
    # Indicador de inicio.
    hw = (140 if phone else 320) * s / (1 if phone else 1)
    hb = screen.height - 8 * s
    d.rounded_rectangle((w / 2 - hw / 2, hb - 5 * s, w / 2 + hw / 2, hb),
                        radius=2.5 * s, fill=fg)


def framed(screen, scale, radius, phone):
    """Pantalla dentro de un marco negro con canto metálico."""
    bezel = int((14 if phone else 22) * scale)
    edge = int(3 * scale)
    w, h = screen.width + 2 * bezel, screen.height + 2 * bezel
    outer = int(radius * scale + bezel)
    frame = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(frame)
    d.rounded_rectangle((0, 0, w - 1, h - 1), radius=outer,
                        fill=(58, 58, 64, 255))
    d.rounded_rectangle((edge, edge, w - 1 - edge, h - 1 - edge),
                        radius=outer - edge, fill=(8, 8, 10, 255))
    frame.paste(screen, (bezel, bezel),
                rounded_mask(screen.size, int(radius * scale)))
    return frame, outer


def compose(raw, device, lang, appearance, caption):
    size, scale, bar, radius = DEVICES[device]
    phone = device == "iphone"
    dark = appearance == "dark"
    screen = raw.copy()
    status_bar(screen, scale, bar, dark, phone)
    frame, outer = framed(screen, scale, radius, phone)

    canvas = background(size, appearance)
    unit = size[0] / (1320 if phone else 2064) * (1 if phone else 1.25)
    title, subtitle = caption
    d = ImageDraw.Draw(canvas)
    tf = font(96 * unit, "Bold")
    sf = font(50 * unit, "Medium")
    fg = (255, 255, 255) if dark else (24, 20, 40)
    sub = (225, 222, 240) if dark else (60, 56, 80)
    top = int(150 * unit)
    # El título puede ocupar dos líneas en el iPhone.
    lines = wrap(d, title, tf, size[0] * 0.86)
    y = top
    for line in lines:
        d.text((size[0] / 2, y), line, font=tf, anchor="mt", fill=fg)
        y += 112 * unit
    for line in wrap(d, subtitle, sf, size[0] * 0.84):
        d.text((size[0] / 2, y + 16 * unit), line, font=sf, anchor="mt",
               fill=sub)
        y += 64 * unit
    below = int(y + 70 * unit)

    # El marco ocupa el resto, y se sale por abajo como en las de tienda.
    target_w = int(size[0] * (0.80 if phone else 0.82))
    k = target_w / frame.width
    frame = frame.resize((target_w, int(frame.height * k)), Image.LANCZOS)
    x = (size[0] - frame.width) // 2
    shadow = Image.new("L", size, 0)
    ImageDraw.Draw(shadow).rounded_rectangle(
        (x, below + 30, x + frame.width, below + frame.height + 30),
        radius=int(outer * k), fill=160)
    shadow = shadow.filter(ImageFilter.GaussianBlur(45 * unit))
    canvas.paste((0, 0, 0), (0, 0), shadow)
    canvas.paste(frame, (x, below), frame)
    return canvas


def wrap(draw, text, fnt, width):
    words, lines, line = text.split(), [], ""
    for word in words:
        test = f"{line} {word}".strip()
        if draw.textlength(test, font=fnt) <= width or not line:
            line = test
        else:
            lines.append(line)
            line = word
    lines.append(line)
    return lines


def main():
    out = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else HERE / "out-mobile"
    count = 0
    for folder in sorted((HERE / "raw-mobile").iterdir()):
        device, lang, appearance = folder.name.split("-")
        for png in sorted(folder.glob("*.png")):
            screen = png.stem.split("-", 1)[1]
            raw = Image.open(png).convert("RGB")
            image = compose(raw, device, lang, appearance,
                            CAPTIONS[screen][lang]).convert("RGB")
            dest = out / device / lang / appearance / png.name
            dest.parent.mkdir(parents=True, exist_ok=True)
            image.save(dest, optimize=True)
            count += 1
    print(f"{count} capturas en {out}")


if __name__ == "__main__":
    main()
