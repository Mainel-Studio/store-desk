#!/usr/bin/env python3
"""Monta las capturas de tienda de Store Desk para escritorio.

Lee las pantallas que pinta capture_test.dart (raw/<idioma>-<aspecto>/) y
pone cada una en una ventana de macOS o de Windows 11, delante de un fondo
de escritorio (pintado aquí, sin imágenes de terceros), con la barra de
menús de macOS o la barra de tareas de Windows y un título encima:

  macOS   -> 2880x1800 (Mac App Store, 16:10)
  Windows -> 3840x2160 (Microsoft Store, 16:9)

    python3 tool/store_screenshots/compose.py [carpeta_de_salida]

Salida: <carpeta>/<macos|windows>/<idioma>/<aspecto>/NN-pantalla.png
"""

import pathlib
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
FONT = ROOT / "assets" / "fonts" / "Inter.ttf"
ICON = ROOT / "assets" / "branding" / "app_icon.png"
PT = 2.5  # píxeles por punto en las capturas (devicePixelRatio de capture_test)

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


WALLPAPERS = {
    # (capas de arriba abajo, cielo arriba y abajo, semilla)
    ("macos", "light"): ([(238, 150, 120), (214, 96, 112), (150, 70, 140),
                          (84, 52, 140), (40, 34, 100)],
                         [(255, 214, 170), (250, 170, 150)], 3),
    ("macos", "dark"): ([(120, 60, 110), (84, 44, 110), (52, 34, 96),
                         (30, 24, 70), (16, 14, 40)],
                        [(40, 30, 80), (90, 50, 100)], 3),
    ("windows", "light"): ([(140, 190, 250), (90, 150, 240), (50, 110, 225),
                            (30, 75, 190), (18, 45, 140)],
                           [(215, 232, 252), (170, 205, 248)], 11),
    ("windows", "dark"): ([(40, 80, 160), (30, 60, 140), (22, 44, 115),
                           (14, 30, 90), (8, 18, 60)],
                          [(10, 16, 40), (24, 40, 90)], 11),
}

MENUS = {
    "en": (["Store Desk", "Edit", "View", "Window", "Help"],
           "Wed Dec 16  9:41 AM", ("9:41 AM", "12/16/2026")),
    "es": (["Store Desk", "Edición", "Visualización", "Ventana", "Ayuda"],
           "mié 16 dic  9:41", ("9:41", "16/12/2026")),
}


def wallpaper(size, layers, sky, seed):
    """Fondo abstracto de capas onduladas, con luz y sombra en cada borde."""
    full_w, full_h = size
    w, h = full_w // 4, full_h // 4
    rng = np.random.default_rng(seed)
    x = np.linspace(0, 1, w)[None, :]
    y = np.linspace(0, 1, h)[:, None]
    top, bottom = np.array(sky[0], float), np.array(sky[1], float)
    img = (top * (1 - y[..., None]) + bottom * y[..., None]) * np.ones((h, w, 1))
    for k, color in enumerate(layers):
        base = 0.30 + 0.62 * k / (len(layers) - 1)
        ph = rng.uniform(0, 6.28, 3)
        fr = rng.uniform(0.8, 2.2, 3)
        edge = (base + 0.07 * np.sin(fr[0] * np.pi * x + ph[0])
                + 0.035 * np.sin(fr[1] * 2 * np.pi * x + ph[1])
                + 0.02 * np.sin(fr[2] * 3 * np.pi * x + ph[2]))
        d = y - edge
        inside = np.clip(d * h / 1.5 + 0.5, 0, 1)[..., None]
        below = np.clip(d, 0, None)
        shade = 1.0 + 0.18 * np.exp(-below * 14) - 0.25 * below
        layer = np.array(color, float) * shade[..., None]
        shadow = (np.exp(-np.clip(-d, 0, None) * 40) * 0.28 * (d < 0))[..., None]
        img = img * (1 - shadow)
        img = img * (1 - inside) + layer * inside
    im = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))
    im = im.resize(size, Image.BICUBIC).filter(ImageFilter.GaussianBlur(2))
    noise = np.random.default_rng(seed + 7).normal(0, 2.2, (full_h, full_w, 1))
    return Image.fromarray(
        np.clip(np.asarray(im, float) + noise, 0, 255).astype(np.uint8))


_BACKGROUNDS = {}


def desktop_background(platform, dark, size):
    key = (platform, "dark" if dark else "light")
    if key not in _BACKGROUNDS:
        layers, sky, seed = WALLPAPERS[key]
        _BACKGROUNDS[key] = wallpaper(size, layers, sky, seed)
    return _BACKGROUNDS[key].copy()


def frosted(canvas, box, tint, alpha):
    """Barra translúcida: el fondo de debajo, desenfocado y teñido."""
    region = canvas.crop(box).filter(ImageFilter.GaussianBlur(30))
    region = Image.blend(region, Image.new("RGB", region.size, tint), alpha)
    canvas.paste(region, box[:2])


def draw_caption(canvas, caption, top, unit, dark):
    """Título y subtítulo centrados, con una sombra suave para leerse."""
    title, subtitle = caption
    cw = canvas.width
    tf = font(84 * unit, "Bold")
    sf = font(44 * unit, "Medium")
    sub_y = top + 112 * unit
    fg = (255, 255, 255) if dark else (24, 20, 40)
    sub = (225, 222, 240) if dark else (60, 56, 80)
    glow = Image.new("L", canvas.size, 0)
    g = ImageDraw.Draw(glow)
    g.text((cw / 2, top), title, font=tf, anchor="mt", fill=150)
    g.text((cw / 2, sub_y), subtitle, font=sf, anchor="mt", fill=150)
    glow = glow.filter(ImageFilter.GaussianBlur(18 * unit))
    canvas.paste((0, 0, 0) if dark else (255, 255, 255), (0, 0), glow)
    d = ImageDraw.Draw(canvas)
    d.text((cw / 2, top), title, font=tf, anchor="mt", fill=fg)
    d.text((cw / 2, sub_y), subtitle, font=sf, anchor="mt", fill=sub)


def place_window(canvas, win, radius, x, y, unit):
    shadow = Image.new("L", canvas.size, 0)
    ImageDraw.Draw(shadow).rounded_rectangle(
        (x, y + int(30 * unit), x + win.width, y + win.height + int(30 * unit)),
        radius=radius, fill=150)
    shadow = shadow.filter(ImageFilter.GaussianBlur(50 * unit))
    canvas.paste((0, 0, 0), (0, 0), shadow)
    canvas.paste(win, (x, y), rounded_mask(win.size, radius))


def mac_desktop(raw, lang, dark, caption):
    size = (2880, 1800)  # 1440x900 pt a 2x
    canvas = desktop_background("macos", dark, size)
    bar = 48
    frosted(canvas, (0, 0, size[0], bar),
            (30, 30, 30) if dark else (246, 246, 246), 0.55)
    d = ImageDraw.Draw(canvas)
    fg = (255, 255, 255) if dark else (20, 20, 20)
    menus, clock, _ = MENUS[lang]
    x = 44
    for i, label in enumerate(menus):
        f = font(27, "Bold" if i == 0 else "Medium")
        d.text((x, bar / 2), label, font=f, anchor="lm", fill=fg)
        x += d.textlength(label, font=f) + 42
    f = font(27, "Medium")
    d.text((size[0] - 40, bar / 2), clock, font=f, anchor="rm", fill=fg)

    win, radius = mac_window(raw, dark)
    draw_caption(canvas, caption, bar + 66, 1, dark)
    scale = 2100 / win.width
    win = win.resize((2100, int(win.height * scale)), Image.LANCZOS)
    x = (size[0] - win.width) // 2
    below = 290  # bajo los títulos
    y = below + (size[1] - below - win.height) // 2
    place_window(canvas, win, int(radius * scale), x, y, 1)
    return canvas


def windows_desktop(raw, lang, dark, caption):
    size = (3840, 2160)  # 1920x1080 a escala 200 %
    canvas = desktop_background("windows", dark, size)
    bar = 96
    top = size[1] - bar
    frosted(canvas, (0, top, size[0], size[1]),
            (32, 32, 32) if dark else (238, 238, 238), 0.8)
    d = ImageDraw.Draw(canvas)
    fg = (255, 255, 255) if dark else (20, 20, 20)
    d.line((0, top, size[0], top),
           fill=(60, 60, 60) if dark else (210, 210, 210), width=2)
    # Iconos centrados: Inicio, búsqueda y Store Desk abierta.
    cy = top + bar // 2
    slot = 88
    left = size[0] // 2 - slot * 2
    # Inicio: cuatro cuadros en degradado azul.
    s, g = 15, 3
    cx = left + slot // 2
    for i, (dx, dy) in enumerate([(-1, -1), (1, -1), (-1, 1), (1, 1)]):
        bx = cx + (0 if dx > 0 else -s - g) + (g if dx > 0 else 0)
        by = cy + (0 if dy > 0 else -s - g) + (g if dy > 0 else 0)
        d.rounded_rectangle((bx, by, bx + s, by + s), radius=2,
                            fill=[(0, 120, 212), (0, 150, 230), (0, 100, 200),
                                  (0, 130, 220)][i])
    # Búsqueda.
    cx += slot
    d.ellipse((cx - 14, cy - 16, cx + 8, cy + 6), outline=fg, width=3)
    d.line((cx + 5, cy + 3, cx + 15, cy + 13), fill=fg, width=3)
    # Explorador de archivos (carpeta).
    cx += slot
    d.rounded_rectangle((cx - 22, cy - 14, cx + 22, cy + 18), radius=4,
                        fill=(255, 196, 60))
    d.rounded_rectangle((cx - 22, cy - 20, cx - 2, cy - 8), radius=4,
                        fill=(240, 170, 40))
    # Store Desk, activa: fondo y raya bajo el icono.
    cx += slot
    d.rounded_rectangle((cx - 38, cy - 38, cx + 38, cy + 38), radius=8,
                        fill=(62, 62, 62) if dark else (252, 252, 252))
    icon = Image.open(ICON).convert("RGBA").resize((48, 48), Image.LANCZOS)
    canvas.paste(icon, (cx - 24, cy - 26), icon)
    d.rounded_rectangle((cx - 14, cy + 30, cx + 14, cy + 35), radius=3,
                        fill=(0, 103, 192) if not dark else (76, 194, 255))
    _, _, (hour, day) = MENUS[lang]
    f = font(24)
    d.text((size[0] - 40, cy - 16), hour, font=f, anchor="rm", fill=fg)
    d.text((size[0] - 40, cy + 18), day, font=f, anchor="rm", fill=fg)

    win, radius = windows_window(raw, dark)
    draw_caption(canvas, caption, 96, 1.2, dark)
    scale = 2400 / win.width
    win = win.resize((2400, int(win.height * scale)), Image.LANCZOS)
    x = (size[0] - win.width) // 2
    below = 330  # bajo los títulos
    y = below + (top - below - win.height) // 2
    place_window(canvas, win, int(radius * scale), x, y, 1.2)
    return canvas


def main():
    out = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else HERE / "out"
    targets = {"macos": mac_desktop, "windows": windows_desktop}
    count = 0
    for folder in sorted((HERE / "raw").iterdir()):
        lang, appearance = folder.name.split("-")
        for png in sorted(folder.glob("*.png")):
            raw = Image.open(png).convert("RGB")
            for platform, build in targets.items():
                screen = png.stem.split("-", 1)[1]
                image = build(raw, lang, appearance == "dark",
                              CAPTIONS[screen][lang])
                dest = out / platform / lang / appearance / png.name
                dest.parent.mkdir(parents=True, exist_ok=True)
                image.save(dest, optimize=True)
                count += 1
    print(f"{count} capturas en {out}")


if __name__ == "__main__":
    main()
