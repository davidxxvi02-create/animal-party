"""Extrae los fotogramas de los personajes desde las hojas de referencia oficiales
(PNG con canal alfa real) y los guarda alineados (pies/centro del cuerpo) en lienzos
de tamaño fijo por personaje, listos para SpriteFrames de Godot.

Uso: python3 extract_sprites.py <dir_referencias> <dir_salida_assets> [contact_sheet.png]
"""
import sys, os, json
import numpy as np
from PIL import Image
from scipy import ndimage

SHEET6 = "ref6_animaciones_principal.png"   # hoja principal: básico / fuerte / salto / dodge

# banda: (x0, x1, y0, y1), n = nº de fotogramas, cuts = cortes manuales opcionales
CFG = {
 "kael": {
  "basic":  dict(sheet=SHEET6, band=(92, 760, 138, 234), n=6),
  "strong": dict(sheet=SHEET6, band=(84, 768, 236, 336), n=5, cuts=[188, 292, 404, 614]),
  "jump":   dict(sheet=SHEET6, band=(88, 720, 336, 442), n=6),
  "dodge":  dict(sheet=SHEET6, band=(86, 760, 440, 520), n=6),
 },
 "rayo": {
  "basic":  dict(sheet=SHEET6, band=(858, 1536, 145, 234), n=7, cuts=[940, 1020, 1092, 1186, 1310, 1403]),
  "strong": dict(sheet=SHEET6, band=(854, 1536, 236, 340), n=5),
  "jump":   dict(sheet=SHEET6, band=(858, 1460, 340, 444), n=6),
  "dodge":  dict(sheet=SHEET6, band=(855, 1500, 444, 522), n=5),
 },
 "drake": {
  "basic":  dict(sheet=SHEET6, band=(92, 768, 656, 752), n=6, cuts=[191, 285, 406, 518, 640]),
  "strong": dict(sheet=SHEET6, band=(86, 768, 754, 848), n=5),
  "jump":   dict(sheet=SHEET6, band=(90, 720, 846, 948), n=6),
  "dodge":  dict(sheet=SHEET6, band=(86, 760, 944, 1024), n=6),
 },
 "lyra": {
  "basic":  dict(sheet=SHEET6, band=(862, 1536, 666, 754), n=7, cuts=[950, 1020, 1100, 1192, 1305, 1375]),
  "strong": dict(sheet=SHEET6, band=(858, 1536, 756, 860), n=5, cuts=[942, 1088, 1190, 1312]),
  "jump":   dict(sheet=SHEET6, band=(860, 1460, 858, 952), n=6),
  "dodge":  dict(sheet=SHEET6, band=(852, 1520, 944, 1024), n=5, cuts=[940, 1032, 1142, 1270]),
 },
}

_cache = {}
def load(refdir, name):
    if name not in _cache:
        _cache[name] = np.array(Image.open(os.path.join(refdir, name)).convert("RGBA"))
    return _cache[name]

def auto_cuts(prof, x0, x1, n):
    w = (x1 - x0) / n
    sm = ndimage.uniform_filter1d(prof.astype(float), 9)
    cuts = []
    for k in range(1, n):
        c = int(k * w)
        lo, hi = max(1, int(c - w * 0.38)), min(len(sm) - 1, int(c + w * 0.38))
        cuts.append(x0 + lo + int(np.argmin(sm[lo:hi])))
    return cuts

def cut_row(arr, cfg):
    x0, x1, y0, y1 = cfg["band"]
    band = arr[y0:y1, x0:x1]
    prof = (band[:, :, 3] > 150).sum(axis=0)
    cuts = cfg.get("cuts") or auto_cuts(prof, x0, x1, cfg["n"])
    edges = [x0] + list(cuts) + [x1]
    frames = []
    for i in range(len(edges) - 1):
        cell = arr[y0:y1, edges[i]:edges[i + 1]].copy()
        # elimina restos de los fotogramas vecinos: conserva la componente principal
        # (y lo que esté cerca de ella: efectos que salen del personaje)
        solid = cell[:, :, 3] > 60
        lab, nl = ndimage.label(ndimage.binary_dilation(solid, iterations=3))
        if nl > 1:
            sizes = ndimage.sum(solid, lab, range(1, nl + 1))
            keep = np.zeros_like(solid)
            big = sizes.max()
            for li, s in enumerate(sizes, 1):
                if s >= big * 0.08:
                    keep |= lab == li
            cell[~keep] = 0
        frames.append(cell)
    return frames, cuts

def anchor(cell):
    a = cell[:, :, 3]
    ys, xs = np.nonzero(a > 150)
    if len(xs) == 0:
        return cell.shape[1] // 2, cell.shape[0] - 1
    # centro del cuerpo: columnas más densas en píxeles opacos y OSCUROS (contorno/ropa)
    rgb = cell[:, :, :3].astype(int)
    # píxeles del personaje (contorno/ropa oscura), no de los efectos luminosos
    dark = (a > 200) & (rgb.max(axis=2) < 140)
    if dark.sum() < 50:
        return int(np.median(xs)), int(ys.max())
    prof = ndimage.uniform_filter1d(dark.sum(axis=0).astype(float), 35)
    cx = int(np.argmax(prof))
    dys = np.nonzero(dark.any(axis=1))[0]
    feet = int(dys.max())
    return cx, feet

GROUND_ROWS = {"basic", "strong", "dodge"}

def build(refdir, outdir, contact=None):
    os.makedirs(outdir, exist_ok=True)
    meta = {}
    sheet_rows = []
    for ch, anims in CFG.items():
        frames_all = {}
        for an, cfg in anims.items():
            fr, cuts = cut_row(load(refdir, cfg["sheet"]), cfg)
            anc = [anchor(f) for f in fr]
            if an in GROUND_ROWS:
                # todos los fotogramas de una fila de suelo comparten la línea del suelo
                base = int(np.median([ay for _, ay in anc]))
                anc = [(ax, base) for ax, _ in anc]
            frames_all[an] = [(f, a) for f, a in zip(fr, anc)]
            print(ch, an, "cuts", cuts)
        # lienzo común por personaje
        L = max(ax for v in frames_all.values() for f, (ax, ay) in v)
        R = max(f.shape[1] - ax for v in frames_all.values() for f, (ax, ay) in v)
        U = max(ay for v in frames_all.values() for f, (ax, ay) in v)
        D = max(f.shape[0] - ay for v in frames_all.values() for f, (ax, ay) in v)
        W, H = L + R, U + D
        chdir = os.path.join(outdir, ch)
        os.makedirs(chdir, exist_ok=True)
        meta[ch] = {"size": [W, H], "anchor": [L, U], "anims": {}}
        for an, v in frames_all.items():
            meta[ch]["anims"][an] = len(v)
            row = []
            for i, (f, (ax, ay)) in enumerate(v):
                canvas = Image.new("RGBA", (W, H))
                f = f.copy()
                # el interior del personaje venía con alfa ~0.9: se vuelve opaco
                # (y se eliminan los halos tenues que dejan las hojas alrededor)
                f[:, :, 3] = np.clip((f[:, :, 3].astype(float) - 28.0) * 255.0 / (215.0 - 28.0), 0, 255).astype(np.uint8)
                canvas.paste(Image.fromarray(f), (L - ax, U - ay))
                canvas.save(os.path.join(chdir, f"{an}_{i}.png"), optimize=True)
                row.append(canvas)
            sheet_rows.append(row)
    json.dump(meta, open(os.path.join(outdir, "frames_meta.json"), "w"), indent=1)
    if contact:
        cw = max(r[0].width for r in sheet_rows); chh = max(r[0].height for r in sheet_rows)
        nc = max(len(r) for r in sheet_rows)
        cs = Image.new("RGBA", (cw * nc, chh * len(sheet_rows)), (60, 60, 70, 255))
        for j, r in enumerate(sheet_rows):
            for i, c in enumerate(r):
                bgc = Image.new("RGBA", c.size, (90, 90, 110, 255) if (i + j) % 2 else (70, 70, 85, 255))
                bgc.alpha_composite(c)
                cs.paste(bgc, (i * cw, j * chh))
        cs.save(contact)
    return meta

if __name__ == "__main__":
    build(sys.argv[1], sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else None)
