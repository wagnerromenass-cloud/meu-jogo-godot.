#!/usr/bin/env bash
# Instala o Godot (Linux x86_64, versão de tools/godot_version.txt) em ~/.local/share/godot/<versão>/.
# Idempotente: não baixa de novo se já estiver instalado. Fora do repositório (não é versionado).
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_godot_env.sh"

if [[ -x "$GODOT_LOCAL_BIN" ]]; then
  echo "Godot já instalado: $GODOT_LOCAL_BIN ($("$GODOT_LOCAL_BIN" --version 2>/dev/null | head -n1))"
  exit 0
fi

case "$(uname -s)-$(uname -m)" in
  Linux-x86_64) ARCH_SUFFIX="linux.x86_64" ;;
  Linux-aarch64) ARCH_SUFFIX="linux.arm64" ;;
  *) echo "Plataforma não suportada por este script: $(uname -s)-$(uname -m). Defina GODOT_BIN." >&2; exit 1 ;;
esac

NAME="Godot_v${GODOT_VERSION}_${ARCH_SUFFIX}"
URL="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/${NAME}.zip"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "Baixando $URL"
for attempt in 1 2 3 4; do
  if curl -fsSL --retry 2 -o "$TMP_DIR/godot.zip" "$URL"; then break; fi
  if [[ $attempt -eq 4 ]]; then echo "Falha ao baixar o Godot." >&2; exit 1; fi
  sleep $((attempt * 2))
done

mkdir -p "$GODOT_INSTALL_DIR"
unzip -q -o "$TMP_DIR/godot.zip" -d "$TMP_DIR/extract"
mv "$TMP_DIR/extract/$NAME" "$GODOT_LOCAL_BIN"
chmod +x "$GODOT_LOCAL_BIN"
echo "Instalado: $GODOT_LOCAL_BIN ($("$GODOT_LOCAL_BIN" --version | head -n1))"
