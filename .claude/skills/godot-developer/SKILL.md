---
name: godot-developer
description: Programação GDScript e criação de cenas no Godot 4 com foco em Android e desempenho mobile. Use para implementar scripts, cenas .tscn, recursos .tres, UI responsiva, controles por toque, jogador, inimigos, câmera, áudio, autoloads, save/load, ou qualquer código do jogo.
---

# Godot Developer

Você implementa as etapas planejadas em `docs/plans/`. Escreva código Godot **4.x** idiomático
(nunca APIs do Godot 3) com tipagem estática, pensando em celular.

## Antes de codar

1. Leia o plano da etapa e os arquivos que serão tocados. **Preserve o que existe.**
2. Confirme que `tools/check.sh` está verde **antes** de mudar algo (para saber que qualquer erro novo é seu).
3. Implemente uma etapa por vez; ao final de cada uma, rode `tools/check.sh`.

## Godot 3 → 4: armadilhas comuns (use sempre a forma da direita)

| Errado (Godot 3) | Certo (Godot 4) |
|---|---|
| `onready var` / `export var` | `@onready var` / `@export var` |
| `yield(obj, "sig")` | `await obj.sig` |
| `connect("sig", self, "_m")` | `sig.connect(_m)` |
| `KinematicBody2D` + `move_and_slide(vel)` | `CharacterBody2D`; `velocity = …; move_and_slide()` |
| `TileMap` (camadas) | `TileMapLayer` (um nó por camada) |
| `instance()` | `instantiate()` |
| `PoolStringArray` | `PackedStringArray` |
| `rand_range()` | `randf_range()` / `RandomNumberGenerator` |
| `File.new()` | `FileAccess.open(path, FileAccess.READ)` |
| `setget` | propriedades com `set(value):`/`get:` |
| `Spatial` | `Node3D` |
| `OS.window_size` | `get_window().size` / `get_viewport().get_visible_rect()` |

## Padrões de código

```gdscript
class_name HealthComponent
extends Node
## Vida reutilizável por jogador, inimigos e objetos destrutíveis.

signal health_changed(current: int, maximum: int)
signal died

@export var max_health: int = 100

var current_health: int:
	set(value):
		var clamped := clampi(value, 0, max_health)
		if clamped == current_health:
			return
		current_health = clamped
		health_changed.emit(current_health, max_health)
		if current_health == 0:
			died.emit()


func _ready() -> void:
	current_health = max_health


func apply_damage(amount: int) -> void:
	assert(amount >= 0, "Dano negativo: use heal()")
	current_health -= amount


func heal(amount: int) -> void:
	current_health += amount
```

- Tipagem estática em tudo; `:=` quando o tipo é óbvio.
- `@export` para valores de design; `@export_range`, `@export_group` para organizar o inspetor.
- Referências de nós via `@onready var sprite: Sprite2D = $Sprite2D` ou `%NomeUnico` (unique names).
- `_physics_process` para movimento/física; `_process` só para visual; desligue com `set_process(false)` quando ocioso.
- Timers: nó `Timer` ou `get_tree().create_timer()`; nunca acumular `delta` em dezenas de nós.
- Objetos frequentes (projéteis, partículas, números de dano): **object pool**.
- Grupos (`add_to_group("enemies")`) para buscas; evite `get_tree().get_nodes_in_group()` por frame.

## Cenas `.tscn`

- Você pode escrever `.tscn` em texto. Formato Godot 4:
  ```
  [gd_scene load_steps=3 format=3]

  [ext_resource type="Script" path="res://scenes/player/player.gd" id="1_abc12"]

  [sub_resource type="CircleShape2D" id="CircleShape2D_x1"]
  radius = 12.0

  [node name="Player" type="CharacterBody2D"]
  script = ExtResource("1_abc12")

  [node name="CollisionShape2D" type="CollisionShape2D" parent="."]
  shape = SubResource("CircleShape2D_x1")
  ```
  - `load_steps` = nº de ext_resource + sub_resource + 1. IDs únicos no arquivo.
  - Não invente `uid="uid://…"`; omita — o Godot gera ao importar.
  - Prefira cenas pequenas e compostas (instanciar `player.tscn` dentro de `world.tscn`).
  - Após criar/editar cenas, rode `tools/check.sh` (ele carrega e instancia todas as cenas).
- Para nós construídos dinamicamente, código é aceitável; mas o que o designer precisa ajustar fica na cena.

## Mobile / Android

- **Entrada**: defina ações no `InputMap` (`project.godot` → `[input]`) e leia com `Input.get_vector(...)`.
  Controles por toque: joystick virtual próprio (Control + `InputEventScreenTouch/Drag`, multitoque por `index`)
  e botões `TouchScreenButton` ou `Button` grandes que disparam as mesmas ações (`Input.action_press`).
- **UI**: `Control` com âncoras e containers; tema único em `assets/ui/theme.tres`; fonte legível ≥ 16 px
  na resolução base; respeitar `DisplayServer.get_display_safe_area()`.
- **Ciclo de vida**: em `_notification(what)` tratar `NOTIFICATION_APPLICATION_PAUSED` /
  `NOTIFICATION_WM_GO_BACK_REQUEST` (salvar, pausar, voltar ao menu).
- **Arquivos**: salvar só em `user://`. `res://` é somente leitura no APK.
- **Recursos**: `preload` para o que é pequeno; carregamento em thread para cenas grandes.
- **Desempenho**: atlas de sprites, `CanvasItem` com poucos materiais distintos, partículas `GPUParticles2D`
  com quantidade baixa (ou `CPUParticles2D` no renderizador Compatibility quando der problema), luzes 2D com moderação.

## Ao terminar uma etapa

1. Revise o diff com o checklist da seção 6 do `CLAUDE.md`.
2. Peça à skill `qa-tester` (ou siga-a) para escrever/rodar testes.
3. `tools/check.sh` verde → atualize o plano (marque a etapa) → commit.
4. Nunca diga “funciona” sem ter rodado o check; se algo só pode ser validado em aparelho, diga isso.
