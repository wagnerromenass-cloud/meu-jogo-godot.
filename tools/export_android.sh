#!/usr/bin/env bash
# Gera um APK de DEPURAÇÃO do preset "Android" neste contêiner Linux (sem Android Studio).
# Uso: tools/export_android.sh [saida.apk]      (padrão: build/floresta-perdida-debug.apk)
#
# O que faz (idempotente):
#  1. instala os templates de exportação da versão fixada (baixa ~1,35 GB do GitHub só se faltarem;
#     ou use TEMPLATES_TPZ=/caminho/arquivo.tpz para reaproveitar um download);
#  2. instala pelo apt: android-sdk-platform-tools, android-sdk-build-tools, apksigner (e um JDK);
#  3. monta um SDK mínimo em ~/.local/share/godot/android-sdk.
#     O Godot 4.8 exige build-tools/36.1.0, platforms/android-36 e cmdline-tools/latest, que só
#     existem em dl.google.com (bloqueado aqui). Na exportação SEM Gradle (a do nosso preset) o Godot
#     só usa zipalign + apksigner do build-tools; por isso build-tools/36.1.0 aponta para o build-tools
#     do Ubuntu e as outras duas pastas são marcadores vazios. Com Gradle isso NÃO funcionaria.
#  4. exporta e verifica a assinatura (apksigner verify).
# Para uma build de produção/assinatura própria, use o editor no seu computador (docs/ANDROID_EXPORT.md).
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_godot_env.sh"
cd "$ROOT_DIR"

OUT="${1:-build/floresta-perdida-debug.apk}"
GODOT="$(resolve_godot)" || { echo "Godot não encontrado. Rode tools/setup_godot.sh." >&2; exit 2; }
TPL_VERSION="${GODOT_VERSION/-/.}"            # 4.8-stable → 4.8.stable
TPL_DIR="$HOME/.local/share/godot/export_templates/$TPL_VERSION"
SDK="$HOME/.local/share/godot/android-sdk"
UBUNTU_SDK=/usr/lib/android-sdk

echo "1/4 Templates de exportação ($TPL_VERSION)"
if [[ ! -f "$TPL_DIR/android_debug.apk" ]]; then
  TPZ="${TEMPLATES_TPZ:-}"
  if [[ -z "$TPZ" ]]; then
    TPZ="$(mktemp -d)/templates.tpz"
    curl -fsSL --retry 3 -o "$TPZ" \
      "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_export_templates.tpz"
  fi
  mkdir -p "$TPL_DIR"
  unzip -o -j -q "$TPZ" templates/android_debug.apk templates/android_release.apk templates/version.txt -d "$TPL_DIR"
fi
echo "   ok: $TPL_DIR"

echo "2/4 Pacotes Android do Ubuntu"
if ! command -v apksigner >/dev/null || [[ ! -x "$UBUNTU_SDK/platform-tools/adb" ]]; then
  apt-get update -q >/dev/null
  apt-get install -y -q android-sdk-platform-tools android-sdk-build-tools apksigner >/dev/null
fi
command -v java >/dev/null || apt-get install -y -q openjdk-21-jdk-headless >/dev/null
BUILD_TOOLS="$(ls -d "$UBUNTU_SDK"/build-tools/[0-9]* | sort -V | tail -n1)"
echo "   ok: $BUILD_TOOLS"

echo "3/4 SDK mínimo em $SDK"
[[ -L "$SDK" ]] && rm -f "$SDK"
mkdir -p "$SDK/build-tools" "$SDK/platforms/android-36" "$SDK/cmdline-tools/latest"
ln -sfn "$UBUNTU_SDK/platform-tools" "$SDK/platform-tools"
ln -sfn "$BUILD_TOOLS" "$SDK/build-tools/36.1.0"

echo "4/4 Exportando → $OUT"
mkdir -p "$(dirname "$OUT")"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
LOG="$(mktemp)"
if ! "$GODOT" --headless --path . --export-debug "Android" "$OUT" >"$LOG" 2>&1 || [[ ! -f "$OUT" ]]; then
  grep -E "ERROR|WARNING" "$LOG" || tail -20 "$LOG"
  echo "✗ exportação falhou"; exit 1
fi
if grep -Eq "^ERROR|SCRIPT ERROR" "$LOG"; then
  grep -E -A1 "^ERROR|SCRIPT ERROR" "$LOG"; echo "✗ exportação terminou com erros"; exit 1
fi
apksigner verify "$OUT" >/dev/null 2>&1 || { echo "✗ assinatura inválida"; exit 1; }
echo "✓ APK assinado (debug): $OUT ($(du -h "$OUT" | cut -f1))"
