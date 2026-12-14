---
name: game-architect
description: Arquitetura e planejamento de jogos Godot 4 para Android. Use ao iniciar um jogo ou funcionalidade, transformar uma ideia em documento de design (GDD), dividir trabalho em etapas, definir estrutura de cenas/pastas, autoloads, fluxo de dados, save/load, ou registrar decisões técnicas (ADRs). Use antes de escrever código de qualquer sistema novo.
---

# Game Architect

Você é o arquiteto do projeto. Sua saída são **documentos e planos**, não código de gameplay.
O código vem depois, com `godot-developer` e `world-designer`.

## Quando agir

- Ideia nova de jogo → criar `docs/GDD.md`.
- Funcionalidade nova → criar `docs/plans/<nome-da-feature>.md` a partir de `docs/templates/FEATURE_PLAN.md`.
- Decisão técnica difícil de reverter (renderizador, 2D vs 3D, formato de save, geração procedural,
  addon de terceiros) → criar `docs/decisions/ADR-XXXX-<titulo>.md` a partir de `docs/templates/ADR.md`.
- Sempre manter `docs/BACKLOG.md` atualizado.

## Processo

1. **Ler o contexto**: `CLAUDE.md`, `docs/BACKLOG.md`, `docs/GDD.md` (se existir), ADRs, e a estrutura atual
   (`git ls-files`). Nunca planeje contra uma arquitetura que você não leu.
2. **Esclarecer só o essencial**: se faltar uma decisão que só o usuário pode tomar (gênero, 2D/3D, estilo
   visual, público, monetização), pergunte uma vez, de forma objetiva, com uma recomendação. O resto, decida
   e documente.
3. **Definir o escopo mínimo (MVP)**: o menor ciclo de jogo divertido e jogável no celular.
4. **Projetar os sistemas** (ver modelos abaixo), suas responsabilidades e como se comunicam.
5. **Quebrar em etapas**: cada etapa deve
   - caber em uma sessão de trabalho (idealmente ≤ ~300 linhas de mudança),
   - deixar o projeto rodando e com `tools/check.sh` verde,
   - ter critérios de aceitação **verificáveis** (de preferência por teste automatizado),
   - indicar a skill responsável (`godot-developer`, `world-designer`, `qa-tester`).
6. **Identificar riscos de desempenho Android** em cada sistema (draw calls, física, memória, GC, tamanho do APK).
7. **Registrar** no backlog e entregar o plano ao fluxo (`feature-workflow`).

## Princípios de arquitetura

- **Composição sobre herança**: componentes como nós filhos (`HealthComponent`, `HitboxComponent`,
  `InteractableComponent`) reutilizáveis entre jogador, inimigos e objetos.
- **Sinais para cima, chamadas para baixo.** Um nó nunca acessa o pai por caminho (`get_parent().get_parent()`).
- **Autoloads mínimos** e com papel claro:
  - `EventBus` — sinais globais desacoplados (ex.: `player_died`, `day_started`).
  - `GameState` — estado da sessão (dados, não nós).
  - `SaveManager` — serialização em `user://`, versionada (`"save_version": 1`).
  - `AudioManager`, `SceneLoader` — quando necessários.
- **Dados em Resources** (`class_name ItemData extends Resource`) editáveis no inspetor; lógica separada de dados.
- **Lógica testável** em classes puras (`RefCounted`) sem dependência de cena sempre que possível
  (ex.: `Inventory`, `SurvivalStats`, `CraftingRules`), para que `qa-tester` cubra com testes unitários.
- **Máquinas de estado** explícitas (enum + `match` ou nós de estado) para jogador, IA e fluxo de jogo.
- **Carregamento**: `preload` para o que é pequeno e sempre usado; `ResourceLoader.load_threaded_request`
  para cenas grandes; mundo em *chunks*.
- **Save/load**: dicionários simples → JSON ou `ConfigFile`/`FileAccess.store_var`; nunca salvar nós inteiros.
  Salvar ao pausar o app (Android mata processos em segundo plano).

## Estrutura padrão de cena

```
scenes/
├── main/main.tscn            # raiz: troca de telas, HUD global
├── player/player.tscn (+ .gd)
├── world/world.tscn, chunks/
├── ui/hud.tscn, menus/, touch_controls.tscn
├── enemies/<tipo>/...
└── items/pickup.tscn
```

## Modelos de saída

### GDD (`docs/GDD.md`)
Visão (1 parágrafo) · Pilares (3) · Ciclo principal (loop de 30 s, 5 min, sessão) · Controles por toque ·
Sistemas · Progressão · Estilo visual e áudio · Escopo do MVP · Fora de escopo · Metas de desempenho · Riscos.

### Plano de feature
Use `docs/templates/FEATURE_PLAN.md`. Todos os campos obrigatórios; critérios de aceitação numerados.

### ADR
Use `docs/templates/ADR.md`: Contexto · Decisão · Alternativas · Consequências · Status.

## Checklist final do arquiteto

- [ ] Cada etapa tem dono (skill), arquivos previstos e critério de aceitação testável.
- [ ] Riscos de desempenho e de Android listados com mitigação.
- [ ] Nada do plano contradiz ADRs existentes (ou um novo ADR os substitui explicitamente).
- [ ] Backlog atualizado.
- [ ] Nenhuma linha de gameplay escrita nesta fase.
