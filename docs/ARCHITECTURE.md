# Floresta Perdida — Arquitetura técnica

Referências: `docs/GDD.md`, ADR-0001, ADR-0002. Este documento é atualizado a cada fase.

## 1. Princípios
- Composição sobre herança (componentes como nós filhos).
- Sinais para cima, chamadas para baixo; eventos globais via `EventBus`.
- Lógica de regras em classes puras (`RefCounted`) testáveis sem cena.
- Dados de jogo em `Resource` (`.tres`) em `data/`.
- Nenhuma alocação/carregamento em laços quentes; pools para objetos frequentes.

## 2. Autoloads
| Autoload | Arquivo | Responsabilidade |
|---|---|---|
| `EventBus` | `autoload/event_bus.gd` | Sinais globais (`player_died`, `item_collected`, `night_started`, `structure_built`, `game_saved`…) |
| `GameState` | `autoload/game_state.gd` | Estado da partida em dados puros: seed, status do jogador, inventário, deltas do mundo, estruturas |
| `WorldClock` | `autoload/world_clock.gd` | Hora do jogo, avanço do tempo, sinais `hour_changed`, `day_started`, `night_started` |
| `SaveManager` | `autoload/save_manager.gd` | JSON versionado em `user://savegame.json`; salvamento automático e ao pausar o app |
| `Settings` | `autoload/settings.gd` | Preset de qualidade, sensibilidade da câmera; persistido em `user://settings.cfg` |

Ordem de carregamento: EventBus → Settings → GameState → WorldClock → SaveManager.

## 3. Lógica pura (`scripts/core`, `scripts/world`)
| Classe | Papel |
|---|---|
| `Inventory` | Espaços, pilhas, adicionar/remover/consultar, serialização |
| `SurvivalStats` | Fome, sede, vida em ticks de 1 s a partir de `SurvivalConfig` |
| `CraftingRules` | Verifica e aplica receitas sobre um `Inventory` |
| `DayNightCurve` | Hora → ângulo do sol, cor/energia da luz, cor da névoa e do céu |
| `TerrainGenerator` | Altura/normal/inclinação determinísticas (seed + FastNoiseLite: colinas, detalhe, anel de montanhas, bacia do lago, clareira) a partir de `TerrainConfig` |
| `TerrainMeshBuilder` | Malha em grade (UV = xz do mundo, tangentes, buraco opcional) e `HeightMapShape3D` |
| `GrassTuftBuilder` | Malha procedural de tufos de grama (3 triângulos por folha, cor por vértice) |
| `ScatterGenerator` | Transformações + variantes por espécie e retângulo, determinísticas (regras de `VegetationSpecies`: água, inclinação, ruído, clareira) |
| `ChunkCoords` | Conversões mundo ↔ chunk, vizinhança |
| `QualityPreset` | Parâmetros de renderização por nível (Baixo/Médio/Alto/Economia) |

## 4. Dados (`scripts/resources` → instâncias em `data/`)
`ItemData`, `RecipeData`, `ResourceNodeData`, `CreatureData`, `BuildableData`, `SurvivalConfig`,
`WorldConfig`, `QualityPreset`, `TerrainConfig`, `VegetationSpecies` (cenas/malhas + regras de
distribuição + troca de materiais), `DayNightCurve` (gradientes e curvas por hora).

## 5. Componentes (`scripts/components`)
`HealthComponent`, `HitboxComponent`, `HurtboxComponent`, `InteractableComponent`, `HarvestableComponent`.

## 6. Cenas
- `main/main.tscn` — raiz; troca de telas (menu ↔ jogo), overlay de depuração.
- `main/game.tscn` — mundo + jogador + HUD + controles de toque.
- `player/player.tscn` — `CharacterBody3D`, máquina de estados, `SpringArm3D` + `Camera3D`.
- `world/visual_sample.tscn` (etapa 2.0) — terreno 128 m + fundo de montanhas, lago, `VegetationLayer`
  (um `MultiMeshInstance3D` por célula de 48 m e variante; detalhe em 32 m), `Atmosphere` (sol, lua,
  céu por shader, névoa, vento global). A Fase 2 reaproveita essas peças nos chunks.
- `player/survivor_model.tscn` — manequim da Universal Animation Library com roupa provisória por
  cor de vértice, mochila e animações renomeadas para os estados do jogador.
- `world/world.tscn` — `ChunkManager`, céu/luz, água, marcos; `chunk.tscn` (terreno + MultiMesh por tipo).
- `creatures/` — `creature_base.gd`, cervo, lobo, `spawner.gd` com pool.
- `buildables/` — fogueira, abrigo, `build_placer.gd` (fantasma verde/vermelho).
- `ui/` — HUD, controles de toque, inventário, fabricação, pausa, menu principal, overlay de depuração.

## 7. Mundo aberto
- 512 × 512 m, 8 × 8 chunks de 64 m. Carregados: chunk do jogador + raio 2 (até 5 × 5).
- Geração de dados em `WorkerThreadPool`; no máximo 1 chunk por frame entra na árvore de cena.
- Terreno: malha por chunk com 2 LODs; colisão `HeightMapShape3D`.
- Vegetação: `MultiMeshInstance3D` por chunk e tipo; `visibility_range_end` ≈ 90 m, escondido por névoa.
- **Proxies:** recursos coletáveis são dados; num raio de ~30 m recebem colisão + `Interactable` de um pool.
  Coletar esconde a instância no MultiMesh e grava um *delta* `{chunk, índice, respawn_em}` no `GameState`.
- Marcos (clareira inicial, lago, ruína, colina) posicionados à mão, aplicados como modificadores do terreno.

## 8. Desempenho (POCO F6)
| Item | Meta |
|---|---|
| FPS | 60 travado (`application/run/max_fps`); modo Economia 30 |
| Frame | scripts ≤ 4 ms, física ≤ 2 ms, render ≤ 8 ms |
| Draw calls / triângulos | < 150 / Médio ≤ 650 mil (por preset, `VISUAL_STRATEGY.md` §5) |
| RAM / APK | < 1 GB / < 150 MB |

Técnicas: escala 3D bilinear a 70–75% com UI nativa (FSR 1 não existe no renderizador Mobile — ADR-0002); qualidade adaptativa (média > 18 ms por 5 s → reduz escala);
materiais compartilhados por categoria (ADR-0004); MultiMesh; LOD do importador + LODs manuais e
impostores para árvores; AO cozida nos assets e no terreno; uma luz direcional com sombra curta
(20–50 m por preset, 2 splits), sem sombra à noite; luzes de fogueira sem sombra (máx. 4); sem
SSAO/SSR/SSIL/volumétricos; céu por shader com radiância incremental, reflexo planar só no Alto;
oclusão (`OccluderInstance3D`) por montanhas e rochas grandes; Jolt com colisores só perto do jogador; IA a 5 Hz defasada;
sobrevivência a 1 Hz; texturas ASTC.

## 9. Save (JSON, `save_version`)
```json
{
  "save_version": 1,
  "seed": 1337,
  "time_of_day": 8.0, "day": 1,
  "player": {"position": [0, 0, 0], "health": 100, "hunger": 100, "thirst": 100},
  "inventory": [{"id": "wood", "count": 5}],
  "world_deltas": {"3,4": [{"index": 12, "respawn_at": 1234.5}]},
  "structures": [{"id": "campfire", "position": [0, 0, 0], "rotation": 0.0}],
  "death_bag": null
}
```
Saves de versões antigas são migrados por `SaveManager._migrate()`; nunca quebram o jogo.

## 10. Entrada (InputMap)
`move_forward/back/left/right`, `look_left/right/up/down`, `interact`, `attack`, `sprint`, `jump`,
`open_inventory`, `open_build`, `pause`, `toggle_debug`. O toque gera as mesmas ações
(`Input.action_press` com força analógica).

- `TouchControls` (CanvasLayer) usa `_unhandled_input`: painéis `Control` da UI recebem o toque antes.
  Metade esquerda = joystick flutuante; metade direita = arrasto de câmera (`look_dragged`);
  botões `TouchScreenButton` com `action`. Ao perder o foco do app, solta todas as ações.
- O jogador lê `Input.get_vector(..., deadzone = 0)`: o joystick aplica a própria zona morta e o InputMap
  filtra cada eixo do controle; uma segunda zona morta distorceria o analógico.
- Câmera: `PlayerCamera` (rig `top_level`) → `PitchPivot` → `SpringArm3D` → `Camera3D`; repassa o yaw ao
  `Player.camera_yaw` para o movimento relativo à câmera.
- Camadas de física: `PhysicsLayers` (world, player, creatures, interactables, structures, camera_blockers).

## 11. Testes
Unitários para toda lógica pura; integração para cenas (jogador, streaming de chunks, coleta, IA).
`tools/check.sh` executa tudo em headless.

## 12. Pipeline de arte (ADR-0004)
- `tools/art/` — scripts Python: `polyhaven_fetch.py` (API do Poly Haven) e scripts que rodam no
  Blender 5.3 como módulo (`bpy` num venv criado por `tools/art/setup_blender.sh`): redução de malha,
  folhagem em cartões cozidos, LODs, AO por vértice, impostores, exportação glb.
- Saída em `assets/models/<categoria>/<id>/`; os brutos ficam em `~/.cache/floresta-assets/` (fora do git).
- Godot consome os glb pelas `VegetationSpecies` (MultiMesh) e cenas de props; materiais do projeto.
- Modo de medição (`tools/benchmark/` + botão no overlay): percurso fixo e estatísticas de frame no
  aparelho; é a única validação de desempenho aceita (`docs/VISUAL_STRATEGY.md` §7).
