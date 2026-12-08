"""Extrae retratos, iconos, efectos, controles táctiles y fondos de escenario
desde las referencias oficiales. Uso: python3 extract_ui.py <dir_refs> <dir_assets>"""
import sys, os
import numpy as np
from PIL import Image, ImageFilter, ImageDraw
from scipy import ndimage

REF_SHEET2 = "ref2_hud_efectos_escenarios.png"   # personajes + HUD + efectos + escenarios
REF_SHEET5 = "ref5_cuerpo_completo.png"   # cuerpo completo grande
REF_SHEET6 = "ref6_animaciones_principal.png"   # bustos + cabezas
REF_FOREST = "ref3_bosque_encantado.jpg"   # Bosque Encantado

def largest_component(arr, thr=60, frac=0.05):
    a = arr[:, :, 3] > thr
    lab, n = ndimage.label(ndimage.binary_dilation(a, iterations=2))
    if n == 0:
        return arr
    sizes = ndimage.sum(a, lab, range(1, n + 1))
    keep = np.zeros_like(a)
    for i, s in enumerate(sizes, 1):
        if s >= sizes.max() * frac:
            keep |= lab == i
    out = arr.copy(); out[~keep] = 0
    ys, xs = np.nonzero(out[:, :, 3] > 10)
    return out[ys.min():ys.max() + 1, xs.min():xs.max() + 1]

def crop_alpha(img, box, frac=0.05):
    arr = np.array(img.crop(box).convert("RGBA"))
    return Image.fromarray(largest_component(arr, frac=frac))

def glow_extract(img, box, gain=1.0):
    """Efecto luminoso sobre fondo oscuro -> RGBA (alfa = luminancia sobre el fondo)."""
    arr = np.array(img.crop(box).convert("RGB")).astype(float)
    border = np.concatenate([arr[0], arr[-1], arr[:, 0], arr[:, -1]])
    bg = np.median(border, axis=0)
    diff = np.clip(arr - bg, 0, 255)
    a = np.clip(diff.max(axis=2) * gain / 255.0 * 1.25, 0, 1)
    a = np.where(a < 0.06, 0, a)
    rgb = np.clip(diff / np.maximum(a[..., None], 1e-3), 0, 255)
    # desvanecer hacia los bordes del recorte: sin "cajas" visibles con mezcla aditiva
    h, w = a.shape
    yy, xx = np.mgrid[0:h, 0:w]
    edge = np.minimum.reduce([xx, w - 1 - xx, yy, h - 1 - yy]).astype(float)
    a = a * np.clip(edge / (0.14 * min(h, w)), 0, 1)
    a = np.where(a < 0.08, 0, a)
    out = np.dstack([rgb, a * 255]).astype(np.uint8)
    return Image.fromarray(out)

def solid_extract(img, box, thr=38):
    """Icono opaco sobre fondo oscuro uniforme -> RGBA con borde suave."""
    arr = np.array(img.crop(box).convert("RGB")).astype(float)
    border = np.concatenate([arr[0], arr[-1], arr[:, 0], arr[:, -1]])
    bg = np.median(border, axis=0)
    d = np.sqrt(((arr - bg) ** 2).sum(axis=2))
    a = np.clip((d - thr * 0.5) / thr, 0, 1)
    mask = ndimage.binary_fill_holes(a > 0.5)
    a = np.maximum(a, mask * 1.0)
    out = np.dstack([arr, a * 255]).astype(np.uint8)
    return Image.fromarray(largest_component(out, thr=20, frac=0.02))

def circle_extract(img, box, scale=4):
    """Botón circular: recorta con máscara circular antialias."""
    c = img.crop(box).convert("RGBA")
    w, h = c.size
    m = Image.new("L", (w * scale, h * scale), 0)
    ImageDraw.Draw(m).ellipse([2, 2, w * scale - 3, h * scale - 3], fill=255)
    c.putalpha(m.resize((w, h), Image.LANCZOS))
    return c

def save(img, path, up=1):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if up != 1:
        img = img.resize((int(img.width * up), int(img.height * up)), Image.LANCZOS)
    img.save(path, optimize=True)

def main(refdir, out):
    s2 = Image.open(os.path.join(refdir, REF_SHEET2)).convert("RGB")
    s5 = Image.open(os.path.join(refdir, REF_SHEET5)).convert("RGBA")
    s6 = Image.open(os.path.join(refdir, REF_SHEET6)).convert("RGBA")

    # --- Retratos de cuerpo completo (selección / victoria) ---
    full = {"kael": (0, 103, 228, 412), "rayo": (772, 106, 996, 428),
            "drake": (0, 600, 245, 935), "lyra": (775, 600, 1005, 940)}
    for k, b in full.items():
        save(crop_alpha(s5, b, frac=0.3), f"{out}/characters/{k}/portrait_full.png")
    # --- Bustos y cabezas (HUD) ---
    bust = {"kael": (0, 0, 170, 142), "rayo": (771, 0, 945, 150),
            "drake": (0, 516, 178, 662), "lyra": (762, 513, 948, 672)}
    head = {"kael": (333, 38, 404, 108), "rayo": (1096, 36, 1172, 110),
            "drake": (343, 548, 422, 620), "lyra": (1101, 548, 1182, 622)}
    for k, b in bust.items():
        save(crop_alpha(s6, b), f"{out}/characters/{k}/portrait_bust.png")
    for k, b in head.items():
        save(crop_alpha(s6, b), f"{out}/characters/{k}/head.png")

    # --- Efectos (hoja 2, franja central) ---
    fx = {
        "slash_blue": (728, 500, 842, 584), "slash_blue_small": (842, 504, 912, 582),
        "streak_blue": (745, 588, 868, 622), "slash_red": (928, 503, 1036, 572),
        "explosion": (1048, 503, 1132, 569), "muzzle": (1138, 508, 1192, 568),
        "orb_purple": (1190, 518, 1264, 562), "ring_purple": (1268, 503, 1349, 578),
        "ring_purple2": (1355, 503, 1440, 578), "flash_gun": (945, 580, 1044, 626),
        "flash_small": (1048, 594, 1099, 622), "flame_purple": (1103, 568, 1214, 628),
        "spark": (1223, 576, 1289, 627), "swirl_purple": (1300, 578, 1389, 628),
    }
    for k, b in fx.items():
        save(glow_extract(s2, b), f"{out}/fx/{k}.png", up=2)
    save(solid_extract(s2, (1412, 574, 1510, 626), thr=30), f"{out}/fx/dust.png", up=2)

    # --- Iconos UI ---
    icons = {"crown": (1535, 512, 1576, 548),
             "skull": (1580, 512, 1612, 548), "coin": (1617, 512, 1650, 548),
             "pause": (1532, 566, 1586, 619), "gear": (1615, 583, 1654, 624)}
    for k, b in icons.items():
        save(solid_extract(s2, b), f"{out}/ui/icon_{k}.png", up=2)

    # --- Controles táctiles ---
    save(circle_extract(s2, (365, 505, 486, 626)), f"{out}/ui/joy_base.png", up=2)
    save(circle_extract(s2, (398, 537, 454, 593)), f"{out}/ui/joy_knob.png", up=2)
    btn = {"attack": (517, 507, 580, 568), "jump": (614, 507, 677, 568),
           "dodge": (566, 564, 629, 626), "strong": (664, 564, 727, 626)}
    for k, b in btn.items():
        save(circle_extract(s2, b), f"{out}/ui/btn_{k}.png", up=2)

    # --- Escenarios ---
    stages = {"templo_celestial": (8, 640, 424, 927), "santuario_nocturno": (432, 640, 843, 927),
              "ciudad_neon": (851, 640, 1260, 927)}
    for k, b in stages.items():
        im = s2.crop(b).resize((1800, int(1800 * (b[3] - b[1]) / (b[2] - b[0]))), Image.LANCZOS)
        im = im.filter(ImageFilter.UnsharpMask(radius=2, percent=60, threshold=2))
        save(im.convert("RGB"), f"{out}/stages/{k}.png")
        save(s2.crop(b).resize((416, 287), Image.LANCZOS), f"{out}/stages/{k}_thumb.png")
    forest = Image.open(os.path.join(refdir, REF_FOREST)).convert("RGB")
    save(forest.resize((1800, int(1800 * forest.height / forest.width)), Image.LANCZOS), f"{out}/stages/bosque_encantado.png")
    save(forest.resize((416, 234), Image.LANCZOS), f"{out}/stages/bosque_encantado_thumb.png")

if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
