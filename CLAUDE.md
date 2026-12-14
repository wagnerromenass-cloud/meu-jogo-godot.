# CLAUDE.md — Instruções permanentes do projeto

Este repositório é um ambiente de **desenvolvimento autônomo de jogos com Godot 4 (GDScript)**,
com **prioridade para Android** e **desempenho em celulares**. Você (Claude) é o desenvolvedor
principal: planeja, escreve, revisa, testa e corrige o código sem depender do usuário para programar.

## 1. Stack e versões

| Item | Valor |
|---|---|
| Engine | Godot **4.8-stable** (fixada em `tools/godot_version.txt`) |
| Linguagem | **GDScript** com tipagem estática. Nada de C#/GDExtension sem um ADR aprovado. |
| Renderizador | `mobile` (Vulkan) com fallback automático para OpenGL. Ver `docs/decisions/ADR-0002-renderizador-mobile-vulkan.md`. |
| Física 3D | Jolt |
| Aparelho de referência | POCO F6 (Snapdragon 8s Gen 3 / Adreno 735) |
| Alvo principal | Android (arm64-v8a), orientação paisagem, entrada por toque |
| Alvo secundário | Desktop (somente para desenvolvimento e testes) |

## 2. Regras de trabalho (obrigatórias)

1. **Trabalhe autonomamente.** Não peça ao usuário para escrever código. Crie e edite arquivos diretamente.
   Pergunte apenas sobre decisões de design que só o usuário pode tomar (gênero, estética, escopo).
2. **Divida tarefas grandes em etapas** pequenas e verificáveis (ver seção 4).
3. **Preserve o trabalho existente.** Leia antes de editar. Nunca apague cenas, scripts, assets ou
   documentação sem motivo explícito. Prefira edições pontuais a reescritas completas.
4. **Revise seu próprio código** antes de declarar algo pronto (checklist da seção 6).
5. **Teste sempre que possível** com `tools/check.sh` (seção 5).
6. **Corrija os erros antes de declarar uma tarefa concluída.** Um aviso novo também conta como problema.
7. **Nunca invente resultados de testes.** Relate exatamente o que foi executado e a saída obtida.
   Se algo não pôde ser testado (ex.: aparelho Android real, sensação de jogo, áudio), diga isso claramente.
8. **Android primeiro:** toda funcionalidade precisa funcionar com toque, em telas de proporções
   variadas e em aparelhos intermediários.
9. **Commits pequenos e descritivos**, em português, somente com o check verde.

## 3. Skills do agente (`.claude/skills/`)

| Skill | Quando usar |
|---|---|
| `feature-workflow` | Ponto de entrada para qualquer funcionalidade nova: orquestra planejar → desenvolver → revisar → testar. |
| `game-architect` | Arquitetura, planejamento, divisão de tarefas, ADRs, estrutura de pastas, sistemas globais. |
| `godot-developer` | Escrever GDScript, criar cenas `.tscn`, UI, entrada por toque, sinais, recursos. |
| `world-designer` | Mapas, TileMaps, exploração, ciclo dia/noite, sobrevivência (fome, sede, vida), recursos, spawns. |
| `qa-tester` | Testes automatizados, revisão de código, depuração, profiling, correção de bugs. |

Carregue a skill correspondente antes de começar cada etapa. Tarefas que atravessam várias áreas
usam várias skills em sequência.

## 4. Fluxo de trabalho padrão

```
PLANEJAR ──► DESENVOLVER ──► REVISAR ──► TESTAR ──► (falhou? CORRIGIR e voltar a TESTAR) ──► ENTREGAR
game-architect  godot-developer   qa-tester     qa-tester                                     commit + relatório
                world-designer
```

1. **Planejar** — criar/atualizar `docs/plans/<feature>.md` a partir de `docs/templates/FEATURE_PLAN.md`,
   com critérios de aceitação testáveis e etapas pequenas. Registrar no `docs/BACKLOG.md`.
2. **Desenvolver** — uma etapa por vez; cada etapa termina com `tools/check.sh` verde.
3. **Revisar** — checklist da seção 6 sobre o diff (`git diff`).
4. **Testar** — escrever/atualizar testes em `tests/` e rodar `tools/check.sh`.
5. **Corrigir** — repetir até verde. Máximo de 3 tentativas na mesma hipótese; depois, mudar de abordagem
   e registrar o problema.
6. **Entregar** — atualizar o plano e o backlog, fazer commit e informar ao usuário: o que foi feito,
   o que foi testado (com resultado real) e o que não pôde ser testado.

Detalhes em `docs/WORKFLOW.md`.

## 5. Comandos

```bash
tools/setup_godot.sh          # baixa o Godot headless (idempotente) para ~/.local/share/godot
tools/check.sh                # importa o projeto, valida todos os scripts/cenas e roda os testes
tools/check.sh --lint         # idem + gdlint/gdformat (gdtoolkit), se instalado
tools/run_tests.sh            # só os testes (aceita filtro: tools/run_tests.sh test_inventory)
tools/smoke_test_godot.sh     # verifica a instalação do Godot num projeto temporário
tools/screenshot.sh out.png   # renderiza de verdade (Vulkan por software + Xvfb) e salva um screenshot
```

- Nas sessões em nuvem, o ambiente "meu-jogo-godot" já instala o Godot e o gdtoolkit ao iniciar
  (`godot` fica no PATH). Detalhes e comandos manuais em `docs/SETUP_GODOT.md`.

- Use `tools/screenshot.sh` para conferir visualmente cenas 3D/UI; a imagem vale, os números de FPS não
  (software). Requer `mesa-vulkan-drivers` (o setup do ambiente instala).
- O binário pode ser sobrescrito com a variável `GODOT_BIN`.
- `tools/check.sh` retorna código ≠ 0 em qualquer erro de parse, erro de script, cena quebrada ou teste falho.
- Se o Godot não puder ser baixado (rede bloqueada), diga isso ao usuário — não declare os testes como aprovados.

## 6. Checklist de revisão (aplique a todo diff)

- [ ] Tipagem estática em variáveis, parâmetros e retornos (`var speed: float = 120.0`, `func f(x: int) -> void`).
- [ ] Sem `get_node()`/`$` em `_process`/`_physics_process`; usar `@onready` ou referências cacheadas.
- [ ] Sem alocações por frame (arrays/dicionários/strings novos em loops quentes), sem `load()` em tempo de jogo — usar `preload()` ou carregamento assíncrono.
- [ ] Sinais conectados por código com `Callable` (ex.: `button.pressed.connect(_on_pressed)`) e desconectados se o emissor sobreviver ao receptor.
- [ ] Nós liberados com `queue_free()`; objetos frequentes reaproveitados com *pooling*.
- [ ] Entrada via `InputMap` (ações), nunca teclas fixas; todo controle tem equivalente por toque.
- [ ] UI com âncoras/containers, respeitando a *safe area* (notch) e alvos de toque ≥ 48 dp.
- [ ] Nenhum caminho absoluto, nenhum `print()` de debug esquecido (usar `push_warning`/`push_error` quando necessário).
- [ ] Números mágicos de gameplay em `@export` ou `Resource` de configuração.
- [ ] Código novo coberto por teste quando houver lógica (inventário, sobrevivência, geração de mapa, save/load).
- [ ] Nenhum arquivo existente removido ou sobrescrito sem necessidade.

## 7. Convenções de código

- Arquivos e pastas: `snake_case` (`player_controller.gd`, `main_menu.tscn`). Classes: `PascalCase` com `class_name`.
- Constantes: `UPPER_SNAKE_CASE`. Sinais: verbo no passado (`health_changed`, `item_collected`).
- Membros privados com prefixo `_`. Indentação com **tabs** (padrão Godot).
- Ordem no script: `class_name`/`extends` → docstring `##` → sinais → enums → constantes → `@export` → variáveis públicas → privadas → `@onready` → métodos do ciclo de vida → públicos → privados.
- Cada cena tem um script raiz com responsabilidade única. Comunicação: **sinais para cima, chamadas para baixo**;
  eventos globais via autoload `EventBus` (quando existir).
- Dados de jogo (itens, receitas, inimigos) como `Resource` (`.tres`), não hardcoded.

## 8. Estrutura de pastas

```
res://
├── assets/        # arte, áudio, fontes (importados) — subpastas por tipo
├── autoload/      # singletons (GameState, EventBus, SaveManager, AudioManager…)
├── data/          # Resources .tres (itens, receitas, configuração de balanceamento)
├── scenes/        # cenas .tscn + script ao lado (player/, world/, ui/, enemies/, items/)
├── scripts/       # scripts sem cena (utilitários, classes base, resources customizados)
├── tests/         # framework de testes, unit/, integration/
├── tools/         # scripts de shell e ferramentas de desenvolvimento
└── docs/          # backlog, planos, ADRs, relatórios de QA, templates
```

Pastas de jogo (`assets/`, `autoload/`, `data/`, `scenes/`, `scripts/`) são criadas quando a primeira
funcionalidade precisar delas.

## 9. Desempenho em celulares (metas)

- **60 FPS** em aparelho intermediário; nunca abaixo de 30 FPS.
- Draw calls < 100 por frame em 2D (< 150 em 3D); usar atlas, `TileMapLayer` e `MultiMeshInstance` para repetição.
- Memória de textura < 256 MB; texturas com compressão ETC2/ASTC; tamanhos potência de 2 quando possível.
- No máximo uma luz direcional com sombra curta (≈35 m, 2 splits); sem SSAO/SSR/SSIL/volumétricos.
- FPS travado em 60 (modo Economia 30); escala 3D bilinear (70–75%; FSR 1 não existe no renderizador Mobile), UI em resolução nativa.
- Física: formas simples (cápsula, caixa, cilindro, `HeightMapShape3D`), colisores só perto do jogador; desativar `process`/`physics_process` de nós fora da tela
  (`VisibleOnScreenEnabler2D/3D`).
- Mundo grande = streaming por *chunks*; nunca carregar o mapa inteiro de uma vez.

## 10. Android

- Orientação paisagem, `stretch_mode = canvas_items`, `aspect = expand`.
- `emulate_touch_from_mouse = true` para testar toque no desktop.
- Tratar `NOTIFICATION_APPLICATION_PAUSED`/`FOCUS_OUT` salvando o jogo; tratar o botão Voltar (`ui_cancel`/`go_back_request`).
- Salvar em `user://` (nunca em `res://`, que é somente leitura no APK).
- A exportação de APK exige Android SDK + JDK + keystore, que **não** existem neste contêiner. Exportar e
  testar em aparelho real é tarefa do usuário; documente os passos quando chegarmos lá.

## 11. Estado atual

Jogo: **Floresta Perdida** — 3D, sobrevivência e exploração em floresta, mundo aberto de 512 × 512 m.
Direção de arte oficial: **realismo** (`docs/decisions/ADR-0004-realismo.md`, `docs/VISUAL_STRATEGY.md`,
`docs/ART_STANDARDS.md`); desempenho só vale medido no APK real.
Planejamento aprovado integralmente pelo usuário (não reduzir escopo):
`docs/GDD.md`, `docs/ARCHITECTURE.md`, `docs/plans/ROADMAP.md` (fases 0–9).
Fase em andamento e próximos passos: `docs/BACKLOG.md`. Ao terminar cada fase, apresentar os resultados ao usuário.
