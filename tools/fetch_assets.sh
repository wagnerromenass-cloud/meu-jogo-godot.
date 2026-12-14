#!/usr/bin/env bash
# Baixa os pacotes de arte CC0 e copia para assets/third_party/ só o que o jogo usa.
# Idempotente. Downloads brutos ficam em ~/.cache/floresta-assets (fora do repositório).
# Uso: tools/fetch_assets.sh            (registro de origem e licença: docs/ASSETS.md)
#
# Hosts usados: opengameart.org (espelho oficial dos pacotes da Quaternius),
# api.polyhaven.com e dl.polyhaven.org. Texturas maiores que 1024 px são reduzidas
# (celular; ver ADR-0003). Requer: curl, unzip, python3 e ImageMagick (convert).
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CACHE="${FLORESTA_ASSET_CACHE:-$HOME/.cache/floresta-assets}"
DEST="$ROOT_DIR/assets/third_party"
UA="Mozilla/5.0 (compatible; floresta-assets)"
MAX_TEX=1024
mkdir -p "$CACHE"

fetch() { # url arquivo
  if [[ ! -s "$CACHE/$2" ]]; then
    echo "  baixando $2"
    curl -fsSL --retry 3 -A "$UA" -o "$CACHE/$2.part" "$1"
    mv "$CACHE/$2.part" "$CACHE/$2"
  fi
}

shrink() { # reduz PNG/JPG maiores que MAX_TEX (mantém proporção)
  local f
  for f in "$@"; do
    convert "$f" -resize "${MAX_TEX}x${MAX_TEX}>" "$f"
  done
}

OGA=https://opengameart.org/sites/default/files

echo "1/3 Quaternius — Stylized Nature MegaKit (Standard)"
fetch "$OGA/stylized_nature_megakitstandard.zip" nature_megakit.zip
N="$DEST/quaternius/stylized_nature_megakit"
if [[ ! -f "$N/.done" ]]; then
  rm -rf "$N" "$CACHE/nature_tmp" && mkdir -p "$N" "$CACHE/nature_tmp"
  unzip -q -o "$CACHE/nature_megakit.zip" 'glTF/*' License_Standard.txt -d "$CACHE/nature_tmp"
  cp "$CACHE/nature_tmp/glTF/"*.gltf "$CACHE/nature_tmp/glTF/"*.bin "$CACHE/nature_tmp/glTF/"*.png "$N/"
  cp "$CACHE/nature_tmp/License_Standard.txt" "$N/LICENSE.txt"
  shrink "$N"/*.png
  rm -rf "$CACHE/nature_tmp"
  touch "$N/.done"
fi

echo "2/3 Quaternius — Universal Animation Library (Standard, versão Godot)"
fetch "$OGA/universal_animation_librarystandard.zip" ual.zip
U="$DEST/quaternius/universal_animation_library"
if [[ ! -f "$U/.done" ]]; then
  rm -rf "$U" && mkdir -p "$U"
  unzip -q -o -j "$CACHE/ual.zip" '*/Godot/AnimationLibrary_Godot_Standard.glb' '*/License.txt' -d "$U"
  mv "$U/AnimationLibrary_Godot_Standard.glb" "$U/animation_library.glb"
  mv "$U/License.txt" "$U/LICENSE.txt"
  touch "$U/.done"
fi

echo "3/3 Poly Haven — texturas PBR do terreno (1k)"
# id: mapas albedo e normal (GL); rugosidade é constante por camada no shader
for id in grass_ground forest_leaves_02 rocky_terrain_02 forrest_sand_01; do
  P="$DEST/polyhaven/$id"
  [[ -f "$P/.done" ]] && continue
  mkdir -p "$P"
  fetch "https://api.polyhaven.com/files/$id" "ph_$id.json"
  python3 -I - "$CACHE/ph_$id.json" "$P" "$UA" <<'PY'
import json, sys, urllib.request
files = json.load(open(sys.argv[1]))
for key, name in (("Diffuse", "albedo"), ("nor_gl", "normal")):
    url = files[key]["1k"]["jpg"]["url"]
    req = urllib.request.Request(url, headers={"User-Agent": sys.argv[3]})
    with urllib.request.urlopen(req, timeout=60) as r, open(f"{sys.argv[2]}/{name}.jpg", "wb") as out:
        out.write(r.read())
PY
  printf 'CC0 1.0 — https://polyhaven.com/a/%s — https://polyhaven.com/license\n' "$id" > "$P/LICENSE.txt"
  touch "$P/.done"
done

echo "✓ Assets em $DEST ($(du -sh "$DEST" | cut -f1))"

# Importa e configura as texturas para celular (VRAM ETC2/ASTC + mipmaps).
source "$ROOT_DIR/tools/_godot_env.sh"
if GODOT="$(resolve_godot)"; then
  "$GODOT" --headless --path "$ROOT_DIR" --import >/dev/null 2>&1 || true
  python3 "$ROOT_DIR/tools/configure_texture_imports.py"
  "$GODOT" --headless --path "$ROOT_DIR" --import >/dev/null 2>&1 || true
else
  echo "Godot não encontrado: rode depois tools/configure_texture_imports.py + importação."
fi
