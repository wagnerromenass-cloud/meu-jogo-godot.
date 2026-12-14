# Roadmap — Floresta Perdida (fases 0–9, escopo aprovado integralmente)

Cada fase recebe um plano detalhado `docs/plans/fase-XX-<nome>.md` quando começa.
Cada etapa termina com `tools/check.sh` verde e um commit. Ao fim de cada fase, relatório em `docs/qa/`
e apresentação dos resultados ao usuário.

| Fase | Entrega | Etapas | Skills |
|---|---|---|---|
| 0. Fundação | Projeto pronto para 3D mobile | ADR-0002 e configuração do projeto; InputMap; autoloads (EventBus, Settings, GameState, WorldClock, SaveManager); presets de qualidade; `main.tscn`; overlay de depuração | architect, developer, qa |
| 1. Jogador e controles | Andar e olhar numa arena de teste | Jogador cápsula (`CharacterBody3D`) + estados; câmera 3ª pessoa (`SpringArm3D`); joystick virtual flutuante; arrastar câmera; botões de ação; arena de teste | developer, qa |
| 2.0 Amostra visual | Direção de arte aprovável (screenshots + APK) | Pipeline de assets CC0; terreno PBR; vegetação em MultiMesh com vento; água; céu, névoa e luz por hora; personagem animado; presets — `docs/plans/fase-02-0-amostra-visual.md` | architect, world-designer, developer, qa |
| 2.1 Realismo — ambiente | Bioma de coníferas fotográfico na amostra + medição no aparelho | Pipeline de arte em Blender; abetos com folhagem em cartões; grama, sub-bosque, musgo, rochas e tocos fotogramétricos; terreno PBR de floresta; modo de medição no APK | architect, world-designer, developer, qa |
| 2.2 Realismo — personagem | Humano realista com roupa de trilha e equipamentos | MPFB/MakeHuman CC0; *retargeting* das animações; LODs | developer, qa |
| 2. Mundo | Floresta de 512 m explorável | `TerrainGenerator`; `ChunkCoords` + `ChunkManager` com streaming em threads; malha/colisão de terreno; `ScatterGenerator` + MultiMesh; lago e água; névoa, céu e bordas; marcos | world-designer, developer, qa |
| 3. Coleta e inventário | Coletar madeira, pedra, galho, fruta | `ItemData`/`ResourceNodeData`; `Inventory`; pool de proxies + interação; tela de inventário; reaparecimento | world-designer, developer, qa |
| 4. Sobrevivência | Fome, sede, vida | `SurvivalConfig` + `SurvivalStats`; comer e beber; barras na HUD com avisos; morte, renascimento e bolsa | world-designer, developer, qa |
| 5. Dia e noite | Ciclo de 20 min | `WorldClock` completo; `DayNightCurve`; luz, céu e névoa; dormir no abrigo | world-designer, developer, qa |
| 6. Fabricação e construção | Machado, fogueira, abrigo | `RecipeData` + `CraftingRules`; tela de fabricação; ferramentas; `build_placer` com fantasma; fogueira (luz, cozinhar, afasta lobos); abrigo (dormir, renascer) | developer, world-designer, qa |
| 7. Animais e inimigos | Cervo e lobo, combate | Componentes de vida/hitbox/hurtbox; `creature_base` com estados; cervo; lobo; spawner com limites e pool; combate do jogador | developer, world-designer, qa |
| 8. Save e ciclo do app | Partida persistente | `SaveManager` completo + migração; salvamento automático; pausa/retomada do Android; botão Voltar; menu principal e de pausa; opções | developer, qa |
| 9. Polimento | Versão jogável no aparelho | Arte low poly (CC0); animações; áudio; qualidade adaptativa; rodada de desempenho no POCO F6 (roteiro para o usuário); passos de exportação do APK | todas |

## Arte por fase (ADR-0004 — realismo)
A direção de arte oficial é **realismo** (`docs/decisions/ADR-0004-realismo.md`). Cada fase entrega a
arte final realista dos seus sistemas, validada por APK com o modo de medição no POCO F6. Tabela
completa em `docs/VISUAL_STRATEGY.md` §8. Nenhuma funcionalidade do escopo aprovado foi retirada.
