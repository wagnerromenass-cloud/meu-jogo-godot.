# Fluxo de trabalho do agente

Todo trabalho de jogo passa por cinco fases. A skill `feature-workflow` executa este fluxo de ponta a ponta.

```
┌───────────┐   ┌──────────────┐   ┌─────────┐   ┌────────┐   ┌──────────┐
│ PLANEJAR  │──►│ DESENVOLVER  │──►│ REVISAR │──►│ TESTAR │──►│ ENTREGAR │
└───────────┘   └──────────────┘   └─────────┘   └────────┘   └──────────┘
 game-architect  godot-developer    qa-tester      qa-tester     commit +
                 world-designer         ▲              │         relatório
                                        └── CORRIGIR ◄─┘ (se falhar)
```

## 1. Planejar — `game-architect`
- Entrada: pedido do usuário, `docs/GDD.md`, `docs/BACKLOG.md`, ADRs.
- Saída: `docs/plans/<feature>.md` (template `docs/templates/FEATURE_PLAN.md`) e backlog atualizado.
- Decisões técnicas relevantes viram ADR em `docs/decisions/`.

## 2. Desenvolver — `godot-developer` / `world-designer`
- Uma etapa do plano por vez. Cada etapa termina com `tools/check.sh` verde.
- Lógica testável em classes puras; dados em `Resource`.

## 3. Revisar — `qa-tester`
- `git diff` contra o checklist do `CLAUDE.md` (seção 6).
- Achados: Bloqueante / Importante / Sugestão. Os dois primeiros são corrigidos.

## 4. Testar — `qa-tester`
- Testes em `tests/unit` e `tests/integration`.
- `tools/check.sh --lint`. Todo bug corrigido ganha teste de regressão.
- O que não dá para testar aqui (aparelho real, FPS real, sensação do toque) é listado explicitamente.

## 5. Entregar
- Plano e backlog atualizados; relatório em `docs/qa/` quando relevante.
- Commit em português, com o check verde.
- Resumo ao usuário com os resultados **reais** do check.

## Definição de pronto
- [ ] Critérios de aceitação verificados (ou marcados como não verificáveis aqui, com motivo)
- [ ] `tools/check.sh` verde (e `--lint` quando o gdtoolkit estiver disponível)
- [ ] Revisão sem pendências bloqueantes/importantes
- [ ] Documentação e backlog atualizados
- [ ] Commit feito
