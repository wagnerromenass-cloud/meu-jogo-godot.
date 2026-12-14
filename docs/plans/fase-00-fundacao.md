# Plano: Fase 0 — Fundação técnica

- **Status:** Concluído (2026-12-14)
- **Skills:** game-architect → godot-developer → qa-tester
- **Relacionado:** GDD, ARCHITECTURE §2/§8/§10, ADR-0002

## Objetivo
Deixar o projeto pronto para receber o jogo 3D: renderizador e física corretos para celular, mapa de entradas,
serviços globais (autoloads) testados, cena principal e uma tela de depuração de desempenho.

## Critérios de aceitação
1. `project.godot` usa renderizador Mobile com fallback OpenGL, Jolt, FPS máx. 60, escala 3D bilinear a 75% (FSR 1 indisponível no Mobile — ver ADR-0002) — **teste automatizado** (leitura de ProjectSettings).
2. Todas as ações do InputMap (ARCHITECTURE §10) existem e têm atalho de teclado/mouse para desenvolvimento — **teste automatizado**.
3. Autoloads `EventBus`, `Settings`, `GameState`, `WorldClock`, `SaveManager` carregam na ordem prevista — **teste automatizado**.
4. `Settings` aplica e persiste o preset de qualidade (Baixo/Médio/Alto/Economia) — **teste automatizado**.
5. `GameState` serializa/desserializa seu estado base sem perda — **teste automatizado**.
6. `SaveManager` salva e carrega um JSON versionado em `user://`, rejeita arquivo corrompido sem travar — **teste automatizado**.
7. `WorldClock` avança o tempo e emite `hour_changed` ao virar a hora — **teste automatizado**.
8. `main.tscn` é a cena principal, roda em headless sem erros e mostra o overlay de depuração (FPS, draw calls, memória) — **teste automatizado de carga** + **visual só no aparelho/editor**.
9. `tools/check.sh --lint` verde.

## Design técnico
- `scripts/resources/quality_preset.gd` (Resource) + `data/config/quality_*.tres`.
- `autoload/*.gd` conforme ARCHITECTURE §2. `WorldClock` e `SaveManager` recebem só o núcleo agora; ganham
  recursos nas fases 5 e 8.
- `scenes/main/main.tscn` + `main.gd`; `scenes/ui/debug_overlay.tscn` (CanvasLayer + Label atualizado a 2 Hz).

## Desempenho e Android
- Overlay atualiza 2×/s e reusa a mesma string formatada (sem alocações relevantes por frame).
- Settings lê/escreve `user://settings.cfg` (nunca `res://`).
- Main trata `NOTIFICATION_APPLICATION_PAUSED` delegando ao `SaveManager` (implementação completa na Fase 8).

## Etapas
- [x] 1. ADR-0002 + `project.godot` (renderer, Jolt, FPS, escala 3D, InputMap) + teste de configuração — developer
- [x] 2. `QualityPreset` + `Settings` + presets `.tres` + testes — developer
- [x] 3. `EventBus`, `GameState`, `WorldClock` (núcleo), `SaveManager` (núcleo) + testes — developer/qa
- [x] 4. `main.tscn`, overlay de depuração + teste de integração — developer/qa
- [x] 5. Revisão, `check.sh --lint`, relatório de QA, commit — qa

## Registro
- 2026-12-14: FSR 1 indisponível no renderizador Mobile do Godot 4.8 → escala bilinear (ADR-0002 corrigido).
- 2026-12-14: bug no framework de testes (`_end_test` com objeto liberado) corrigido com teste de regressão.
- 2026-12-14: verificação visual com Vulkan Mobile por software (lavapipe) e fallback OpenGL confirmado.

## Fora de escopo
Jogador, mundo, UI de jogo (fases 1+).
