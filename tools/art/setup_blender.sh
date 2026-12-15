#!/usr/bin/env bash
# Instala o Blender como módulo Python (pacote `bpy` do PyPI) num venv próprio. Idempotente.
# Uso: tools/art/setup_blender.sh   → imprime o caminho do Python do venv
set -euo pipefail
BPY_VERSION="${BPY_VERSION:-5.3.1}"
PY_VERSION="${BPY_PYTHON:-3.13}"
VENV="${BPY_VENV:-$HOME/.local/share/bpy/venv}"
if [ -x "$VENV/bin/python" ] && "$VENV/bin/python" -c "import bpy,sys; import OpenEXR, PIL; sys.exit(0 if bpy.app.version_string=='$BPY_VERSION' else 1)" 2>/dev/null; then
  echo "$VENV/bin/python"; exit 0
fi
command -v uv >/dev/null || { echo "uv não encontrado (pip install uv)" >&2; exit 1; }
mkdir -p "$(dirname "$VENV")"
uv venv -q --python "$PY_VERSION" "$VENV"
uv pip install -q --python "$VENV/bin/python" "bpy==$BPY_VERSION" numpy OpenEXR pillow
"$VENV/bin/python" -c "import bpy; print('Blender', bpy.app.version_string)" >&2
echo "$VENV/bin/python"
