#!/usr/bin/env bash
# Verifica a instalação do Godot sem tocar no projeto: cria um projeto temporário com
# uma cena + script, importa, executa a cena em modo headless e confere a saída.
# Uso: tools/smoke_test_godot.sh   (código 0 = instalação OK)
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_godot_env.sh"

GODOT="$(resolve_godot)" || { echo "Godot não encontrado. Rode tools/setup_godot.sh ou defina GODOT_BIN." >&2; exit 2; }
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

cat > "$TMP/project.godot" <<'PROJ'
config_version=5

[application]

config/name="SmokeTest"
run/main_scene="res://main.tscn"

[rendering]

renderer/rendering_method="gl_compatibility"
PROJ

cat > "$TMP/main.gd" <<'GD'
class_name SmokeMain
extends Node2D

var _frames: int = 0


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 3:
		var s := Sprite2D.new()
		add_child(s)
		print("SMOKE_OK frames=%d children=%d" % [_frames, get_child_count()])
		get_tree().quit(0)
GD

cat > "$TMP/main.tscn" <<'TSCN'
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://main.gd" id="1_main"]

[node name="Main" type="Node2D"]
script = ExtResource("1_main")
TSCN

echo "Godot: $GODOT ($("$GODOT" --version 2>/dev/null | head -n1))"
echo "1/2 Importando projeto temporário…"
if ! "$GODOT" --headless --path "$TMP" --import >"$TMP/import.log" 2>&1; then
  cat "$TMP/import.log"; echo "✗ importação falhou"; exit 1
fi
[[ -d "$TMP/.godot" ]] || { echo "✗ .godot/ não foi gerado"; exit 1; }

echo "2/2 Executando a cena principal em modo headless…"
OUT="$(timeout 60 "$GODOT" --headless --path "$TMP" 2>&1)"
STATUS=$?
echo "$OUT" | grep -E "SMOKE_OK|ERROR" || true
if [[ $STATUS -eq 0 ]] && grep -q "SMOKE_OK frames=3 children=1" <<<"$OUT" && ! grep -Eq "SCRIPT ERROR|^ERROR:" <<<"$OUT"; then
  echo "✓ Godot instalado e funcional (import + execução headless)"
  exit 0
fi
echo "$OUT"
echo "✗ execução falhou (código $STATUS)"
exit 1
