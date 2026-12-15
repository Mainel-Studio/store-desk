#!/usr/bin/env python3
"""Monta las capturas de tienda de Store Desk para escritorio.

Lee las pantallas que pinta capture_test.dart (raw/<idioma>-<aspecto>/) y
pone cada una dentro de una ventana de macOS o de Windows 11, sobre el color
de la marca y con un título encima:

  macOS   -> 2880x1800 (Mac App Store, 16:10)
  Windows -> 3840x2160 (Microsoft Store, 16:9)

    python3 tool/store_screenshots/compose.py [carpeta_de_salida]

Salida: <carpeta>/<macos|windows>/<idioma>/<aspecto>/NN-pantalla.png
"""

import pathlib
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
FONT = ROOT / "assets" / "fonts" / "Inter.ttf"
ICON = ROOT / "assets" / "branding" / "app_icon.png"
BRAND = (0x2A, 0x1A, 0xAE)
PT = 2.5  # píxeles por punto en las capturas (devicePixelRatio de capture_test)

CAPTIONS = {
    "all-apps": {
        "en": ("All your apps at a glance",
               "Downloads, revenue and ads from the App Store and Google Play"),
        "es": ("Todas tus apps de un vistazo",
               "Descargas, ingresos y anuncios de App Store y Google Play"),
    },
    "app-overview": {
        "en": ("Both stores, side by side",
               "Each app with its App Store and Google Play figures"),
        "es": ("Las dos tiendas, lado a lado",
               "Cada app con sus datos de App Store y Google Play"),
    },
    "pricing": {
        "en": ("Fair prices in every country",
               "Adjust by purchasing power and apply them all at once"),
        "es": ("Precios justos en cada país",
               "Ajusta por poder adquisitivo y aplícalos de una vez"),
    },
    "texts": {
        "en": ("Your listing in every language",
               "Edit descriptions, keywords and promo text side by side"),
        "es": ("Tu ficha en todos los idiomas",
               "Edita descripciones, palabras clave y texto promocional"),
    },
    "screenshots": {
        "en": ("Screenshots under control",
               "See what is missing for each device and language"),
        "es": ("Capturas bajo control",
               "Ve qué falta en cada dispositivo e idioma"),
    },
    "screenshots-detail": {
        "en": ("Drop in images from your library",
               "Store Desk checks sizes before anything is sent"),
        "es": ("Añade imágenes desde tu biblioteca",
               "Store Desk comprueba las medidas antes de enviar nada"),
    },
    "versions": {
        "en": ("Prepare new versions in both stores",
               "Builds, tracks and release notes, ready for review"),
        "es": ("Prepara versiones en las dos tiendas",
               "Builds, pistas y novedades, listas para revisión"),
    },
    "history": {
        "en": ("Every change, on record",
               "Know what was applied, when and to which app"),
        "es": ("Cada cambio, registrado",
               "Sabe qué se aplicó, cuándo y en qué app"),
    },
}


def font(size, weight="Regular"):
    f = ImageFont.truetype(str(FONT), int(size))
    f.set_variation_by_name(weight)
    return f


def rounded_mask(size, radius):
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, size[0] - 1, size[1] - 1), radius=radius, fill=255)
    return mask


def mac_window(content, dark):
    w, h = content.size
    bar = int(28 * PT)
    win = Image.new("RGB", (w, h + bar), (40, 40, 42) if dark else (236, 236, 236))
    d = ImageDraw.Draw(win)
    d.line((0, bar - 1, w, bar - 1), fill=(20, 20, 20) if dark else (214, 214, 214),
           width=max(1, int(PT / 2)))
    r = 6 * PT
    for i, color in enumerate([(255, 95, 87), (254, 188, 46), (40, 200, 64)]):
        cx = (20 + i * 20) * PT
        cy = bar / 2
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=color)
    f = font(13 * PT, "SemiBold")
    title = "Store Desk"
    tw = d.textlength(title, font=f)
    d.text(((w - tw) / 2, bar / 2), title, font=f, anchor="lm",
           fill=(222, 222, 222) if dark else (77, 77, 77))
    win.paste(content, (0, bar))
    return win, int(10 * PT)


def windows_window(content, dark):
    w, h = content.size
    bar = int(32 * PT)
    bg = (32, 32, 32) if dark else (243, 243, 243)
    fg = (255, 255, 255) if dark else (26, 26, 26)
    win = Image.new("RGB", (w, h + bar), bg)
    d = ImageDraw.Draw(win)
    icon = Image.open(ICON).convert("RGBA").resize(
        (int(16 * PT), int(16 * PT)), Image.LANCZOS)
    win.paste(icon, (int(12 * PT), int((bar - icon.height) / 2)), icon)
    d.text((int(38 * PT), bar / 2), "Store Desk", font=font(12 * PT),
           anchor="lm", fill=fg)
    # Minimizar, maximizar y cerrar: 46 pt de ancho cada botón.
    bw = 46 * PT
    g = 5 * PT  # medio glifo
    line = max(1, int(PT * 0.6))
    for i in range(3):
        cx = w - bw * (2.5 - i)
        cy = bar / 2
        if i == 0:
            d.line((cx - g, cy, cx + g, cy), fill=fg, width=line)
        elif i == 1:
            d.rounded_rectangle((cx - g, cy - g, cx + g, cy + g), radius=PT,
                                outline=fg, width=line)
        else:
            d.line((cx - g, cy - g, cx + g, cy + g), fill=fg, width=line)
            d.line((cx - g, cy + g, cx + g, cy - g), fill=fg, width=line)
    win.paste(content, (0, bar))
    d.rectangle((0, 0, w - 1, h + bar - 1),
                outline=(70, 70, 70) if dark else (200, 200, 200), width=line)
    return win, int(8 * PT)


def compose(raw, canvas_size, window_fn, window_width, caption, dark):
    cw, ch = canvas_size
    canvas = Image.new("RGB", canvas_size, BRAND)
    win, radius = window_fn(raw, dark)
    scale = window_width / win.width
    win = win.resize((window_width, int(win.height * scale)), Image.LANCZOS)
    radius = int(radius * scale)

    title, subtitle = caption
    d = ImageDraw.Draw(canvas)
    unit = ch / 1800
    tf = font(92 * unit, "Bold")
    sf = font(46 * unit, "Regular")
    top = int(80 * unit)
    d.text((cw / 2, top), title, font=tf, anchor="mt", fill=(255, 255, 255))
    d.text((cw / 2, top + 125 * unit), subtitle, font=sf, anchor="mt",
           fill=(214, 210, 255))

    x = (cw - win.width) // 2
    y = ch - win.height - int(60 * unit)
    # Sombra suave bajo la ventana.
    shadow = Image.new("L", canvas_size, 0)
    ImageDraw.Draw(shadow).rounded_rectangle(
        (x, y + int(24 * unit), x + win.width, y + win.height + int(24 * unit)),
        radius=radius, fill=120)
    shadow = shadow.filter(ImageFilter.GaussianBlur(40 * unit))
    canvas.paste((10, 5, 60), (0, 0), shadow)
    canvas.paste(win, (x, y), rounded_mask(win.size, radius))
    return canvas


def main():
    out = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else HERE / "out"
    targets = {
        "macos": ((2880, 1800), mac_window, 2200),
        "windows": ((3840, 2160), windows_window, 2640),
    }
    count = 0
    for folder in sorted((HERE / "raw").iterdir()):
        lang, appearance = folder.name.split("-")
        for png in sorted(folder.glob("*.png")):
            screen = png.stem.split("-", 1)[1]
            raw = Image.open(png).convert("RGB")
            for platform, (size, fn, width) in targets.items():
                image = compose(raw, size, fn, width,
                                CAPTIONS[screen][lang], appearance == "dark")
                dest = out / platform / lang / appearance / png.name
                dest.parent.mkdir(parents=True, exist_ok=True)
                image.save(dest, optimize=True)
                count += 1
    print(f"{count} capturas en {out}")


if __name__ == "__main__":
    main()
