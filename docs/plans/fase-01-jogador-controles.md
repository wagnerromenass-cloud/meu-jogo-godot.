# Plano: Fase 1 — Jogador e controles

- **Status:** Concluído (2026-12-14)
- **Skills:** game-architect → godot-developer → qa-tester
- **Relacionado:** GDD §4, ARCHITECTURE §6/§10, ROADMAP

## Objetivo
Andar e olhar ao redor numa arena de teste com controles de toque confortáveis no POCO F6 (e teclado/mouse/
controle no desktop), com a mesma base que o mundo aberto usará na Fase 2.

## Critérios de aceitação
1. Joystick virtual flutuante na metade esquerda: aparece onde o dedo toca, zona morta de 15%, saída
   analógica 0–1 que gera as ações `move_*` — **teste automatizado** (matemática + eventos de toque).
2. Arrastar na metade direita gira a câmera; funciona ao mesmo tempo que o joystick (multitoque) — **teste automatizado**.
3. Botões Interagir, Atacar, Pular e Correr (alternar) geram as ações do InputMap; alvos ≥ 80 px do viewport
   (≈ 48 dp no POCO F6) e posicionados dentro da área segura — **teste automatizado**.
4. Movimento relativo à câmera, com aceleração/desaceleração, corrida, pulo e gravidade; velocidade analógica
   proporcional ao joystick — **teste automatizado** (lógica pura + integração com física).
5. Máquina de estados do jogador: PARADO, ANDANDO, CORRENDO, NO_AR — **teste automatizado**.
6. Câmera em 3ª pessoa com `SpringArm3D` (não atravessa paredes), pitch limitado (−60° a +30°),
   sensibilidade de `Settings` — **teste automatizado** (yaw/pitch) + **visual** (screenshot).
7. Arena de teste com chão, rampas e obstáculos; `main.tscn` abre o jogo — **teste de integração + screenshot**.
8. Sensação do toque no aparelho — **só no aparelho (usuário)**.
9. Animações provisórias (parado, andar, correr, no ar) trocadas pelo estado, com velocidade de reprodução
   proporcional à velocidade real — **teste automatizado**.
10. Ganchos para sistemas futuros: `input_enabled`, `speed_multiplier`, sinais `interact_requested` e
    `attack_requested` — **teste automatizado**.
11. APK de depuração para o POCO F6, se o ambiente permitir — **exportação + verificação da assinatura**.

## Design técnico
- `scripts/core/joystick_math.gd` (`JoystickMath`, puro): deslocamento do dedo → vetor 0–1 com zona morta reescalada.
- `scripts/resources/player_movement_config.gd` + `data/config/player_movement.tres`: velocidades, aceleração,
  giro, pulo.
- `scripts/core/player_motor.gd` (`PlayerMotor`, puro): velocidade desejada → nova velocidade horizontal.
- `scenes/player/player.tscn` + `player.gd`: `CharacterBody3D`, cápsula 1,8 m, estados, lê só o InputMap.
- `scenes/player/player_camera.gd`: rig `top_level` que segue o jogador; `SpringArm3D` + `Camera3D`.
- `scenes/ui/touch_controls/`: `touch_controls.tscn/.gd` (CanvasLayer) — joystick (desenho próprio em
  `_draw`), arrasto de câmera, `TouchScreenButton`s com `action` (multitoque nativo).
  O toque gera ações (`Input.action_press` com força) → jogador não sabe se veio de toque ou teclado.
  Arrasto de câmera sai pelo sinal `look_dragged(relative)`, ligado à câmera pela cena do jogo.
- `scenes/world/test_arena.tscn`: chão 80 × 80 m, rampas, caixas, luz direcional, ambiente.
- `scenes/main/game.tscn`: arena + jogador + controles de toque; `main.tscn` instancia o jogo.

## Desempenho e Android
- Toque processado só em eventos (nenhum trabalho por frame quando parado); joystick redesenha só ao mudar.
- Física do jogador: uma cápsula; `SpringArm3D` com uma forma esférica pequena.
- Botões com texturas geradas uma vez (`GradientTexture2D`), sem arquivos de imagem.
- Mouse no desktop gera toque (`emulate_touch_from_mouse`), então a mesma lógica é testada nos dois.

## Etapas
- [x] 1. `JoystickMath`, `PlayerMovementConfig`, `PlayerMotor` + testes — developer/qa
- [x] 2. Jogador (cena, estados, física) + arena de teste + testes de integração — developer/qa
- [x] 3. Câmera em 3ª pessoa + testes — developer/qa
- [x] 4. Controles de toque (joystick, arrasto, botões, área segura) + testes — developer/qa
- [x] 5. `game.tscn`, `main.tscn`, screenshot, revisão, QA e entrega — qa
- [x] 6. Animações provisórias (`PlayerAnimator` + `AnimationPlayer` no nó `Visual`) e ganchos — developer/qa
- [x] 7. APK de depuração (`tools/export_android.sh`) — developer/qa

## Registro
- 2026-12-14: zona morta dupla no analógico corrigida (get_vector com deadzone 0).
- 2026-12-14: preset Android e guia `docs/ANDROID_EXPORT.md` adiantados para o teste de toque no aparelho.
- 2026-12-14: animações provisórias (idle/walk/run/air) por transformações do nó `Visual`; ganchos
  `input_enabled`, `speed_multiplier`, `interact_requested`, `attack_requested` para as fases seguintes.
- 2026-12-14: gerador da cena do jogador perdia as transformações (`reparent` fora da árvore) —
  restaurado do backup e refeito; transformações conferidas.
- 2026-12-14: APK de depuração gerado no contêiner (templates + SDK mínimo do Ubuntu) e verificado com
  `apksigner`/`aapt`. Faltava ícone do projeto (erro de exportação) → `assets/icons/icon.svg`.

## Fora de escopo
Interação real (Fase 3), ataque real (Fase 7), modelo e animações finais (Fase 9), HUD de status (Fase 4).
