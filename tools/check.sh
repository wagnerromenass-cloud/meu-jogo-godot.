#!/usr/bin/env bash
# Pipeline de verificação. Uso: tools/check.sh [--lint]
#  1. importa o projeto (gera .godot/ e o cache de class_name)
#  2. valida todos os scripts e cenas (tools/validate_project.gd)
#  3. roda todos os testes (tests/framework/test_runner.gd)
#  4. (--lint) gdlint + gdformat --check, se o gdtoolkit estiver instalado
# Sai com código != 0 se qualquer etapa falhar.
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_godot_env.sh"
cd "$ROOT_DIR"

RUN_LINT=0
for arg in "$@"; do
  case "$arg" in
    --lint) RUN_LINT=1 ;;
    *) echo "Argumento desconhecido: $arg" >&2; exit 2 ;;
  esac
done

GODOT="$(resolve_godot)" || { echo "Godot não encontrado. Rode tools/setup_godot.sh ou defina GODOT_BIN." >&2; exit 2; }
echo "Godot: $GODOT ($("$GODOT" --version 2>/dev/null | head -n1))"

FAILED=()
WARNINGS=()
LOG="$(mktemp)"
trap 'rm -f "$LOG"' EXIT

engine_errors() {
  grep -E "SCRIPT ERROR|Parse Error|^ERROR:" "$LOG" || true
}

step() {
  local label="$1"; shift
  echo ""
  echo "──── $label"
  "$@" >"$LOG" 2>&1
  local status=$?
  cat "$LOG"
  local errs
  errs="$(engine_errors)"
  while IFS= read -r w; do
    [[ -n "$w" ]] && WARNINGS+=("[$label] $w")
  done < <(grep -E "^WARNING:" "$LOG" || true)
  if [[ $status -ne 0 || -n "$errs" ]]; then
    echo "✗ $label falhou (código $status)"
    FAILED+=("$label")
  else
    echo "✓ $label"
  fi
}

step "Importação" "$GODOT" --headless --path . --import
step "Validação de scripts e cenas" "$GODOT" --headless --path . -s res://tools/validate_project.gd
step "Testes" "$GODOT" --headless --path . -s res://tests/framework/test_runner.gd

if [[ $RUN_LINT -eq 1 ]]; then
  if command -v gdlint >/dev/null 2>&1; then
    mapfile -t GD_FILES < <(git ls-files --cached --others --exclude-standard '*.gd')
    if [[ ${#GD_FILES[@]} -gt 0 ]]; then
      step "gdlint" gdlint "${GD_FILES[@]}"
      step "gdformat --check" gdformat --check "${GD_FILES[@]}"
    fi
  else
    echo ""
    echo "──── Lint ignorado: gdtoolkit não instalado (pip install 'gdtoolkit==4.*')."
  fi
fi

echo ""
if [[ ${#WARNINGS[@]} -gt 0 ]]; then
  echo "⚠ ${#WARNINGS[@]} aviso(s) do motor — revise (aviso novo conta como problema):"
  printf '  %s\n' "${WARNINGS[@]}"
  echo ""
fi
if [[ ${#FAILED[@]} -eq 0 ]]; then
  echo "══ CHECK OK ══"
  exit 0
fi
echo "══ CHECK FALHOU: ${FAILED[*]} ══"
exit 1
