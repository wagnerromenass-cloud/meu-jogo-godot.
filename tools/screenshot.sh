#!/usr/bin/env bash
# Renderiza o jogo de verdade (Vulkan Mobile por software, via Xvfb) e salva um screenshot.
# Uso: tools/screenshot.sh [saida.png] [frames] [cena.tscn] [largura x altura]
#   ex.: tools/screenshot.sh /tmp/shot.png 60 res://scenes/main/main.tscn 1280x720
# Requer: xvfb-run e mesa-vulkan-drivers (lavapipe). Sem Vulkan, o Godot cai para OpenGL.
# Atenção: renderização por software — serve para conferir a imagem, NÃO para medir FPS.
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_godot_env.sh"
cd "$ROOT_DIR"

OUT="${1:-/tmp/godot_screenshot.png}"
FRAMES="${2:-60}"
SCENE="${3:-}"
SIZE="${4:-1280x720}"

GODOT="$(resolve_godot)" || { echo "Godot não encontrado. Rode tools/setup_godot.sh." >&2; exit 2; }
command -v xvfb-run >/dev/null || { echo "xvfb-run não instalado (apt-get install -y xvfb)." >&2; exit 2; }

TMP="$(mktemp -d)"
W="${SIZE%x*}"
H="${SIZE#*x}"
# O Movie Maker grava no tamanho da janela do projeto; para outra proporção (ex.: 20:9 do POCO F6)
# usa-se um override.cfg temporário. Um override.cfg do usuário é preservado e restaurado.
OVERRIDE="$ROOT_DIR/override.cfg"
[[ -f "$OVERRIDE" ]] && cp "$OVERRIDE" "$TMP/override.cfg.user"
cleanup() {
  rm -f "$OVERRIDE"
  [[ -f "$TMP/override.cfg.user" ]] && cp "$TMP/override.cfg.user" "$OVERRIDE"
  rm -rf "$TMP"
}
trap cleanup EXIT
{
  [[ -f "$TMP/override.cfg.user" ]] && cat "$TMP/override.cfg.user"
  printf '\n[display]\n\nwindow/size/window_width_override=%s\nwindow/size/window_height_override=%s\n' "$W" "$H"
} > "$OVERRIDE"
[[ -d .godot ]] || "$GODOT" --headless --path . --import >/dev/null 2>&1

# shellcheck disable=SC2086
timeout 300 xvfb-run -a -s "-screen 0 ${SIZE}x24" "$GODOT" --path . --audio-driver Dummy \
  --resolution "$SIZE" --fixed-fps 60 --write-movie "$TMP/frame.png" --quit-after "$FRAMES" $SCENE \
  >"$TMP/log.txt" 2>&1
STATUS=$?
grep -E "^(Vulkan|OpenGL)" "$TMP/log.txt" || true
if grep -Eq "SCRIPT ERROR|SHADER ERROR|^ERROR:" "$TMP/log.txt"; then
  grep -E -A2 "SCRIPT ERROR|SHADER ERROR|^ERROR:" "$TMP/log.txt"
fi
LAST="$(ls "$TMP"/frame*.png 2>/dev/null | sort | tail -n1)"
if [[ $STATUS -ne 0 || -z "$LAST" ]]; then
  cat "$TMP/log.txt"; echo "✗ falha ao capturar (código $STATUS)"; exit 1
fi
mkdir -p "$(dirname "$OUT")"
cp "$LAST" "$OUT"
echo "✓ screenshot: $OUT (frame $(basename "$LAST"))"
