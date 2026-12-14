#!/usr/bin/env bash
# Roda somente os testes. Uso: tools/run_tests.sh [filtro-no-caminho-do-arquivo]
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_godot_env.sh"
cd "$ROOT_DIR"

GODOT="$(resolve_godot)" || { echo "Godot não encontrado. Rode tools/setup_godot.sh ou defina GODOT_BIN." >&2; exit 2; }

# Garante o cache de classes (class_name) antes dos testes.
if [[ ! -d .godot ]]; then
  "$GODOT" --headless --path . --import >/dev/null 2>&1 || true
fi

LOG="$(mktemp)"
trap 'rm -f "$LOG"' EXIT
"$GODOT" --headless --path . -s res://tests/framework/test_runner.gd -- "${1:-}" 2>&1 | tee "$LOG"
status=${PIPESTATUS[0]}

if grep -Eq "SCRIPT ERROR|Parse Error|^ERROR:" "$LOG"; then
  echo "!! Erros do motor apareceram durante os testes (ver log acima)." >&2
  [[ $status -eq 0 ]] && status=1
fi
exit "$status"
