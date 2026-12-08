"""Mejora la resolución de los assets extraídos con IA (Real-ESRGAN anime, x4) usando
spandrel + PyTorch en CPU. Se ejecuta en GitHub Actions (workflow arena-legends-upscale).

- Fotogramas, retratos y cabezas de personajes: x2 respecto a la extracción.
- Fondos de Templo / Santuario / Ciudad: desde el recorte original (_thumb) a 1800 px.
Uso: python3 upscale_assets.py <modelo.pth> <raiz_proyecto>"""
import sys, os, json, glob, time
import numpy as np
import torch
from PIL import Image
from scipy import ndimage
from spandrel import ModelLoader

torch.set_num_threads(os.cpu_count() or 2)
model = ModelLoader().load_from_file(sys.argv[1]).eval()
ROOT = sys.argv[2]


def sr_rgb(rgb):
    """rgb: HxWx3 uint8 -> (4H)x(4W)x3 uint8"""
    t = torch.from_numpy(rgb.astype(np.float32) / 255.0).permute(2, 0, 1).unsqueeze(0)
    with torch.no_grad():
        o = model(t)
    return (o.squeeze(0).permute(1, 2, 0).clamp(0, 1).numpy() * 255.0 + 0.5).astype(np.uint8)


def sr_rgba(arr, out_scale):
    """Escala una imagen RGBA con IA (x4) y la reduce a out_scale (Lanczos)."""
    a = arr[:, :, 3]
    rgb = arr[:, :, :3].copy()
    # rellena el RGB transparente con el color opaco más cercano (evita bordes oscuros)
    mask = a > 8
    if mask.any() and (~mask).any():
        idx = ndimage.distance_transform_edt(~mask, return_distances=False, return_indices=True)
        rgb = rgb[idx[0], idx[1]]
    up = sr_rgb(rgb)
    up_a = sr_rgb(np.dstack([a, a, a]))[:, :, 0]
    h, w = arr.shape[:2]
    img = Image.fromarray(np.dstack([up, up_a]), "RGBA")
    if out_scale != 4:
        img = img.resize((int(w * out_scale), int(h * out_scale)), Image.LANCZOS)
    return img


def upscale_sprite(path, scale=2, pad=6):
    im = np.array(Image.open(path).convert("RGBA"))
    H, W = im.shape[:2]
    out = Image.new("RGBA", (W * scale, H * scale))
    bb = Image.fromarray(im).getbbox()
    if bb:
        x0, y0 = max(0, bb[0] - pad), max(0, bb[1] - pad)
        x1, y1 = min(W, bb[2] + pad), min(H, bb[3] + pad)
        out.paste(sr_rgba(im[y0:y1, x0:x1], scale), (x0 * scale, y0 * scale))
    out.save(path, optimize=True)


t0 = time.time()
meta_path = f"{ROOT}/assets/characters/frames_meta.json"
meta = json.load(open(meta_path))
for ch in meta:
    files = sorted(glob.glob(f"{ROOT}/assets/characters/{ch}/*.png"))
    for f in files:
        upscale_sprite(f)
    meta[ch]["size"] = [v * 2 for v in meta[ch]["size"]]
    meta[ch]["anchor"] = [v * 2 for v in meta[ch]["anchor"]]
    print(ch, len(files), "archivos", round(time.time() - t0), "s", flush=True)
json.dump(meta, open(meta_path, "w"), indent=1)

for sid in ["templo_celestial", "santuario_nocturno", "ciudad_neon"]:
    src = np.array(Image.open(f"{ROOT}/assets/stages/{sid}_thumb.png").convert("RGB"))
    up = Image.fromarray(sr_rgb(src))
    up = up.resize((1800, int(1800 * up.height / up.width)), Image.LANCZOS)
    up.save(f"{ROOT}/assets/stages/{sid}.png", optimize=True)
    print(sid, up.size, round(time.time() - t0), "s", flush=True)
print("listo")
