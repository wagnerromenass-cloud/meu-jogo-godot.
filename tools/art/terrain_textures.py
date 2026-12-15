"""Camadas PBR do terreno (Poly Haven, CC0) empacotadas para o celular.

Uso: python tools/art/terrain_textures.py <cache_polyhaven> <pasta_saida>

Para cada camada grava (1024 px, repetível):
  <camada>_albedo.png   cor (sRGB)
  <camada>_nrao.png     R,G = normal XY (OpenGL, 0..1), B = rugosidade, A = oclusão
O shader do terreno reconstrói o Z da normal: 2 amostras por camada em vez de 4.
"""

import json
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from polyhaven_fetch import fetch_texture  # noqa: E402

# camada do jogo: textura do Poly Haven
LAYERS = {
    "forest_ground": "forest_ground_04",
    "needles": "forest_leaves_04",
    "grass": "leafy_grass",
    "rock": "rock_face_03",
    "mud": "brown_mud_02",
}
SIZE = 1024


def build(layer: str, asset: str, cache: str, out: str) -> dict:
    src = os.path.join(cache, asset)
    diff, nor, arm = fetch_texture(asset, "1k", src, ["Diffuse", "nor_gl", "arm"])
    albedo = Image.open(diff).convert("RGB").resize((SIZE, SIZE), Image.LANCZOS)
    albedo.save(os.path.join(out, f"{layer}_albedo.png"), optimize=True)
    n = np.asarray(Image.open(nor).convert("RGB").resize((SIZE, SIZE), Image.LANCZOS))
    a = np.asarray(Image.open(arm).convert("RGB").resize((SIZE, SIZE), Image.LANCZOS))
    nrao = np.stack([n[..., 0], n[..., 1], a[..., 1], a[..., 0]], axis=-1)
    Image.fromarray(nrao.astype(np.uint8), "RGBA").save(
        os.path.join(out, f"{layer}_nrao.png"), optimize=True
    )
    mean = np.asarray(albedo, np.float32).reshape(-1, 3).mean(axis=0)
    return {"source": asset, "mean_albedo": [round(float(x), 1) for x in mean]}


def main() -> int:
    cache, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    meta = {layer: build(layer, asset, cache, out) for layer, asset in LAYERS.items()}
    with open(os.path.join(out, "terrain_layers.json"), "w") as fh:
        json.dump(meta, fh, indent=2)
    for layer, info in meta.items():
        print(f"[terrain] {layer}: {info}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
