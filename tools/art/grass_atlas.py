"""Atlas de grama realista a partir do Poly Haven (CC0).

Uso: python tools/art/grass_atlas.py <cache_polyhaven> <pasta_saida>

- `grass_blades_albedo.png` (+ normal): folhas de capim do `grass_medium_02` (1024 px);
  `grass_blades.json` lista o retângulo UV de cada folha (comprida e vertical).
- `grass_clumps_albedo.png` (+ normal): touceiras inteiras fotografadas do `grass_medium_01`
  (faixa de baixo da textura 2k, recortada para 1024 × 512); `grass_clumps.json` com os retângulos.
O Godot monta os tufos com esses retângulos (scripts/world/grass_tuft_builder.gd).
"""

import json
import os
import sys
from collections import deque

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from polyhaven_fetch import fetch_texture  # noqa: E402

GRID = 256  # resolução da máscara usada para achar as peças
CLUMP_RECTS = (
    (0.205, 0.11, 0.47, 0.53),
    (0.58, 0.125, 0.82, 0.51),
    (0.01, 0.52, 0.195, 1.0),
    (0.25, 0.62, 0.49, 1.0),
    (0.576, 0.55, 0.80, 1.0),
)


def components(mask: np.ndarray, min_pixels: int) -> list:
    """Retângulos (x0, y0, x1, y1) das peças conectadas de `mask` (vizinhança 8)."""
    h, w = mask.shape
    seen = np.zeros_like(mask, bool)
    boxes = []
    for y in range(h):
        for x in range(w):
            if not mask[y, x] or seen[y, x]:
                continue
            q = deque([(y, x)])
            seen[y, x] = True
            ys, xs = [], []
            while q:
                cy, cx = q.popleft()
                ys.append(cy)
                xs.append(cx)
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        ny, nx = cy + dy, cx + dx
                        if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not seen[ny, nx]:
                            seen[ny, nx] = True
                            q.append((ny, nx))
            if len(ys) >= min_pixels:
                boxes.append((min(xs), min(ys), max(xs) + 1, max(ys) + 1, len(ys)))
    return boxes


def bleed(rgb: np.ndarray, alpha: np.ndarray, iterations: int = 12) -> np.ndarray:
    rgb = rgb.copy()
    known = alpha > 0.5
    for _ in range(iterations):
        acc = np.zeros_like(rgb)
        cnt = np.zeros(known.shape, np.float32)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                k = np.roll(np.roll(known, dy, 0), dx, 1)
                acc += np.roll(np.roll(rgb, dy, 0), dx, 1) * k[..., None]
                cnt += k
        grow = (~known) & (cnt > 0)
        rgb[grow] = acc[grow] / cnt[grow][..., None]
        known |= grow
    return rgb


def save_rgba(path: str, rgb: np.ndarray, alpha: np.ndarray) -> None:
    data = np.concatenate([np.clip(rgb, 0, 1), np.clip(alpha, 0, 1)[..., None]], axis=-1)
    Image.fromarray((data * 255 + 0.5).astype(np.uint8)).save(path, optimize=True)


def load(paths: list, size: tuple, crop=None) -> list:
    out = []
    for p in paths:
        img = Image.open(p)
        if crop is not None:
            w, h = img.size
            img = img.crop((int(crop[0] * w), int(crop[1] * h), int(crop[2] * w), int(crop[3] * h)))
        out.append(img.resize(size, Image.LANCZOS))
    return out


def blades(cache: str, out: str) -> None:
    src = os.path.join(cache, "grass_medium_02")
    diff, alpha, nor = fetch_texture("grass_medium_02", "1k", src, ["Diffuse", "Alpha", "nor_gl"])
    d, a, n = load([diff, alpha, nor], (1024, 1024))
    rgb = np.asarray(d.convert("RGB"), np.float32) / 255.0
    al = np.asarray(a.convert("L"), np.float32) / 255.0
    small = np.asarray(a.convert("L").resize((GRID, GRID), Image.BILINEAR)) > 100
    rects = []
    for x0, y0, x1, y1, _n in components(small, 40):
        w, h = x1 - x0, y1 - y0
        if h >= 2.5 * w and h >= GRID * 0.25:
            pad = 1
            rects.append(
                [
                    max(x0 - pad, 0) / GRID,
                    max(y0 - pad, 0) / GRID,
                    min(x1 + pad, GRID) / GRID,
                    min(y1 + pad, GRID) / GRID,
                ]
            )
    rects.sort()
    save_rgba(os.path.join(out, "grass_blades_albedo.png"), bleed(rgb, al), al)
    n.convert("RGB").save(os.path.join(out, "grass_blades_normal.png"), optimize=True)
    with open(os.path.join(out, "grass_blades.json"), "w") as fh:
        json.dump({"source": "Poly Haven grass_medium_02 (CC0)", "rects": rects}, fh, indent=1)
    print(f"[grass] folhas: {len(rects)}")


def clumps(cache: str, out: str) -> None:
    src = os.path.join(cache, "grass_medium_01")
    diff, alpha, nor = fetch_texture("grass_medium_01", "2k", src, ["Diffuse", "Alpha", "nor_gl"])
    crop = (0.0, 0.72, 1.0, 1.0)
    d, a, n = load([diff, alpha, nor], (1024, 512), crop)
    rgb = np.asarray(d.convert("RGB"), np.float32) / 255.0
    al = np.asarray(a.convert("L"), np.float32) / 255.0
    # As 5 touceiras da faixa de baixo, conferidas à mão (a detecção automática junta as
    # folhas soltas do topo da textura). UV do recorte: x0, y0, x1, y1.
    rects = [list(r) for r in CLUMP_RECTS]
    rects.sort()
    save_rgba(os.path.join(out, "grass_clumps_albedo.png"), bleed(rgb, al), al)
    n.convert("RGB").save(os.path.join(out, "grass_clumps_normal.png"), optimize=True)
    with open(os.path.join(out, "grass_clumps.json"), "w") as fh:
        json.dump({"source": "Poly Haven grass_medium_01 (CC0)", "rects": rects}, fh, indent=1)
    print(f"[grass] touceiras: {len(rects)}")


def main() -> int:
    cache, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    blades(cache, out)
    clumps(cache, out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
