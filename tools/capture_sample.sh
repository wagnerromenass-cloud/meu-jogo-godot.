#!/usr/bin/env bash
# Screenshots da amostra visual em vários horários/vistas (renderização por software).
# Uso: tools/capture_sample.sh <pasta_saida> [qualidade] [WxH]
#   gera <vista>_<hora>.png para as combinações abaixo. Não mede FPS.
set -uo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT="${1:?pasta de saída}"
QUALITY="${2:-medium}"
SIZE="${3:-1600x720}"
mkdir -p "$OUT"
for spec in clearing:10 clearing:6.4 clearing:19.2 clearing:23 lake:12 lake:18.8 forest:9 vista:11 vista:19.3; do
  view="${spec%%:*}"; hour="${spec##*:}"
  CAPTURE_VIEW="$view" CAPTURE_HOUR="$hour" CAPTURE_QUALITY="$QUALITY" \
    "$DIR/screenshot.sh" "$OUT/${view}_${hour}.png" 40 res://tools/visual/visual_capture.tscn "$SIZE" \
    | grep -E "✓|✗|ERROR"
done
