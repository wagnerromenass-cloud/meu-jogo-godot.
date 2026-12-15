#!/usr/bin/env bash
# Baixa os pacotes de arte CC0 e copia para assets/third_party/ só o que o jogo usa.
# Idempotente. Downloads brutos ficam em ~/.cache/floresta-assets (fora do repositório).
# Uso: tools/fetch_assets.sh            (registro de origem e licença: docs/ASSETS.md)
#
# Hosts usados: opengameart.org (espelho oficial dos pacotes da Quaternius). Requer: curl e unzip.
# A arte realista (abetos, plantas, rochas, terreno) vem do pipeline tools/art/ (Poly Haven,
# convertida no Blender) e fica versionada em assets/models e assets/textures (ADR-0004).
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CACHE="${FLORESTA_ASSET_CACHE:-$HOME/.cache/floresta-assets}"
DEST="$ROOT_DIR/assets/third_party"
UA="Mozilla/5.0 (compatible; floresta-assets)"
mkdir -p "$CACHE"

fetch() { # url arquivo
  if [[ ! -s "$CACHE/$2" ]]; then
    echo "  baixando $2"
    curl -fsSL --retry 3 -A "$UA" -o "$CACHE/$2.part" "$1"
    mv "$CACHE/$2.part" "$CACHE/$2"
  fi
}

OGA=https://opengameart.org/sites/default/files

echo "1/1 Quaternius — Universal Animation Library (Standard, versão Godot)"
fetch "$OGA/universal_animation_librarystandard.zip" ual.zip
U="$DEST/quaternius/universal_animation_library"
if [[ ! -f "$U/.done" ]]; then
  rm -rf "$U" && mkdir -p "$U"
  unzip -q -o -j "$CACHE/ual.zip" '*/Godot/AnimationLibrary_Godot_Standard.glb' '*/License.txt' -d "$U"
  mv "$U/AnimationLibrary_Godot_Standard.glb" "$U/animation_library.glb"
  mv "$U/License.txt" "$U/LICENSE.txt"
  touch "$U/.done"
fi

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
