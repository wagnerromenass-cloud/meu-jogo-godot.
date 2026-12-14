#!/usr/bin/env bash
# Resolve o binário do Godot. Usado por setup_godot.sh, check.sh e run_tests.sh.
# Prioridade: $GODOT_BIN > binário instalado por setup_godot.sh > godot/godot4 no PATH.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_VERSION="$(tr -d '[:space:]' < "$ROOT_DIR/tools/godot_version.txt")"
GODOT_INSTALL_DIR="${GODOT_INSTALL_DIR:-$HOME/.local/share/godot/$GODOT_VERSION}"
GODOT_LOCAL_BIN="$GODOT_INSTALL_DIR/godot"

resolve_godot() {
  if [[ -n "${GODOT_BIN:-}" && -x "${GODOT_BIN}" ]]; then
    echo "$GODOT_BIN"; return 0
  fi
  if [[ -x "$GODOT_LOCAL_BIN" ]]; then
    echo "$GODOT_LOCAL_BIN"; return 0
  fi
  for candidate in godot4 godot; do
    if command -v "$candidate" >/dev/null 2>&1; then
      command -v "$candidate"; return 0
    fi
  done
  return 1
}
