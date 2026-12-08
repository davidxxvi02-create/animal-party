"""Detecta fotogramas (componentes conexas del canal alfa) en una hoja de referencia
y genera una imagen anotada para mapear filas -> animaciones."""
import sys, json
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

def detect(path, alpha_thr=40, dilate=6, min_area=400):
    im = Image.open(path).convert("RGBA")
    a = np.array(im)[:, :, 3]
    mask = a > alpha_thr
    grown = ndimage.binary_dilation(mask, iterations=dilate)
    lab, n = ndimage.label(grown)
    boxes = []
    for i, sl in enumerate(ndimage.find_objects(lab)):
        ys, xs = sl
        area = int((mask[sl] & (lab[sl] == i + 1)).sum())
        if area < min_area:
            continue
        boxes.append([xs.start, ys.start, xs.stop, ys.stop, area])
    return im, boxes

if __name__ == "__main__":
    path, out = sys.argv[1], sys.argv[2]
    im, boxes = detect(path)
    boxes.sort(key=lambda b: (b[1] // 40, b[0]))
    bg = Image.new("RGBA", im.size, (255, 0, 255, 255)); bg.alpha_composite(im)
    d = ImageDraw.Draw(bg)
    for i, (x0, y0, x1, y1, ar) in enumerate(boxes):
        d.rectangle([x0, y0, x1, y1], outline=(0, 255, 0, 255), width=2)
        d.text((x0 + 2, y0 + 2), str(i), fill=(255, 255, 0, 255))
    bg.save(out)
    json.dump(boxes, open(out + ".json", "w"))
    print(len(boxes))
