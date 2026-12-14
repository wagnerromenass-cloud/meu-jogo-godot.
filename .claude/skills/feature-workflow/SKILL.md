---
name: feature-workflow
description: Orquestra o ciclo completo de uma funcionalidade do jogo — planejar (game-architect), desenvolver (godot-developer / world-designer), revisar e testar (qa-tester), corrigir e entregar com commit. Use quando o usuário pedir uma funcionalidade, sistema ou mudança de gameplay, ou digitar /feature-workflow <descrição>.
---

# Feature Workflow

Ciclo obrigatório para qualquer funcionalidade. Siga as fases em ordem; não pule a revisão nem os testes.
Use a ferramenta de tarefas (TaskCreate/TaskUpdate) para acompanhar as etapas.

## Fase 0 — Preparação
- Ler `CLAUDE.md`, `docs/BACKLOG.md` e planos/ADRs relacionados.
- `tools/setup_godot.sh` e `tools/check.sh` para obter a linha de base. Se já estiver vermelho,
  anote o que estava quebrado antes de você começar (não esconda nem misture com o seu trabalho).

## Fase 1 — Planejar (skill `game-architect`)
- Criar `docs/plans/<feature>.md` (template `docs/templates/FEATURE_PLAN.md`).
- Critérios de aceitação numerados e testáveis; etapas pequenas, cada uma com skill responsável.
- Adicionar ao `docs/BACKLOG.md` em “Em andamento”.
- Só pergunte ao usuário se faltar uma decisão de design que é dele; caso contrário, siga.

## Fase 2 — Desenvolver (skills `godot-developer` e/ou `world-designer`)
Para cada etapa do plano:
1. Implementar só aquela etapa.
2. Escrever/atualizar os testes da etapa (skill `qa-tester`).
3. `tools/check.sh` → corrigir até verde.
4. Marcar a etapa como feita no plano.

## Fase 3 — Revisar (skill `qa-tester`)
- `git diff` completo da feature contra o checklist do `CLAUDE.md` (seção 6).
- Corrigir bloqueantes e importantes. Reexecutar o check.

## Fase 4 — Testar
- `tools/check.sh --lint` (se o gdtoolkit estiver disponível; senão, `tools/check.sh` e informe).
- Conferir cada critério de aceitação: coberto por teste automatizado, verificado manualmente por
  inspeção, ou **não verificável aqui** (ex.: sensação do toque em aparelho).

## Fase 5 — Entregar
- Atualizar plano (status), backlog (“Concluído”) e, se relevante, `docs/qa/` com o relatório.
- Commit com mensagem descritiva em português.
- Resposta final ao usuário, curta, com:
  - o que foi feito (arquivos principais);
  - resultado real do check (ex.: “12 testes, 12 aprovados”);
  - o que não pôde ser testado e como o usuário pode testar no celular;
  - próximo passo sugerido.

## Critério de “concluído”
Todos os critérios de aceitação verificados ou explicitamente marcados como não verificáveis,
check verde, revisão sem bloqueantes, documentação atualizada, commit feito.
