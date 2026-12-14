#!/usr/bin/env python3
"""Baixa um asset do Poly Haven (CC0) pela API oficial.

Uso:
  polyhaven_fetch.py model <id> <res> <saida>      # glTF + texturas (res: 1k, 2k, 4k)
  polyhaven_fetch.py texture <id> <res> <saida> [mapas...]   # jpg (padrão: diff nor_gl arm)

Idempotente: arquivos já baixados com o tamanho certo são mantidos.
"""

import json
import os
import sys
import urllib.request

API = "https://api.polyhaven.com"
HEADERS = {"User-Agent": "floresta-perdida-asset-pipeline/1.0"}


def _get(url: str) -> bytes:
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=120) as resp:
        return resp.read()


def _download(url: str, dest: str, size: int) -> None:
    if os.path.exists(dest) and (size <= 0 or os.path.getsize(dest) == size):
        return
    os.makedirs(os.path.dirname(dest) or ".", exist_ok=True)
    req = urllib.request.Request(url, headers=HEADERS)
    tmp = dest + ".part"
    with urllib.request.urlopen(req, timeout=600) as resp, open(tmp, "wb") as out:
        while True:
            chunk = resp.read(1 << 20)
            if not chunk:
                break
            out.write(chunk)
    os.replace(tmp, dest)


def fetch_model(asset: str, res: str, out_dir: str) -> str:
    files = json.loads(_get(f"{API}/files/{asset}"))
    entry = files["gltf"][res]["gltf"]
    gltf_path = os.path.join(out_dir, f"{asset}_{res}.gltf")
    _download(entry["url"], gltf_path, entry.get("size", 0))
    for rel, info in entry.get("include", {}).items():
        _download(info["url"], os.path.join(out_dir, rel), info.get("size", 0))
    return gltf_path


def fetch_texture(asset: str, res: str, out_dir: str, maps: list[str]) -> list[str]:
    files = json.loads(_get(f"{API}/files/{asset}"))
    keys = {k.lower(): k for k in files}
    result = []
    for m in maps:
        key = keys.get(m.lower())
        if key is None:
            raise KeyError(f"{asset}: mapa '{m}' inexistente ({sorted(files)})")
        info = files[key][res]["jpg"]
        dest = os.path.join(out_dir, f"{asset}_{m.lower()}_{res}.jpg")
        _download(info["url"], dest, info.get("size", 0))
        result.append(dest)
    return result


def main() -> int:
    if len(sys.argv) < 5:
        print(__doc__, file=sys.stderr)
        return 2
    kind, asset, res, out_dir = sys.argv[1:5]
    if kind == "model":
        print(fetch_model(asset, res, out_dir))
    elif kind == "texture":
        maps = sys.argv[5:] or ["Diffuse", "nor_gl", "arm"]
        for path in fetch_texture(asset, res, out_dir, maps):
            print(path)
    else:
        print(__doc__, file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
