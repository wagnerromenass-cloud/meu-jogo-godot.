#!/usr/bin/env bash
# Mede draw calls, primitivas e memória de vídeo da amostra visual em cada preset e vista.
# Renderização por software: os NÚMEROS de draw calls/primitivas/memória valem; FPS não.
# Uso: tools/measure_sample.sh [WxH]
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_godot_env.sh"
cd "$ROOT_DIR"
SIZE="${1:-1600x720}"
GODOT="$(resolve_godot)" || { echo "Godot não encontrado." >&2; exit 2; }
for quality in economy low medium high; do
  for view in clearing forest vista; do
    CAPTURE_STATS=1 CAPTURE_VIEW="$view" CAPTURE_QUALITY="$quality" CAPTURE_HOUR=11 \
      timeout 300 xvfb-run -a -s "-screen 0 ${SIZE}x24" "$GODOT" --path . --audio-driver Dummy \
      --resolution "$SIZE" --quit-after 35 res://tools/visual/visual_capture.tscn 2>&1 \
      | grep -E "^STATS|SCRIPT ERROR|^ERROR" || echo "falhou: $quality/$view"
  done
done
