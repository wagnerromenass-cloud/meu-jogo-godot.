# Plano: Etapa 2.0 — Pipeline de arte e amostra visual

- **Status:** Concluída — aguardando aprovação do usuário (QA: `docs/qa/2026-12-14-fase-02-0.md`)
- **Skills:** game-architect → world-designer / godot-developer → qa-tester
- **Relacionado:** GDD §8, ADR-0002 (renderizador), ADR-0003 (direção de arte), ROADMAP (Fase 2)

## Objetivo
Provar a direção de arte "estilizado semi-realista" antes da Fase 2: um trecho de floresta de
~128 × 128 m, com o personagem humano animado, que já usa as peças reutilizáveis da Fase 2
(gerador de terreno, distribuição de vegetação, shaders, atmosfera) e roda no orçamento do POCO F6.
O usuário aprova a amostra (screenshots + APK) antes de a Fase 2 começar.

## Critérios de aceitação
1. Pacotes CC0 baixados por script reproduzível (`tools/fetch_assets.sh`), licenças em
   `docs/ASSETS.md` e `LICENSE.txt` ao lado de cada pacote — **inspeção**.
2. Terreno gerado (determinístico pela semente) com colinas, montanhas ao redor e bacia do lago;
   textura PBR misturada por altura/inclinação (grama, folhas, rocha, areia) — **teste + screenshot**.
3. Vegetação variada (árvores comuns, pinheiros, árvores secas, arbustos, samambaias, flores,
   cogumelos, rochas, grama) distribuída por regras (inclinação, água, densidade), em MultiMesh —
   **teste + screenshot**.
4. Vento nas folhas e na grama por shader, sem custo de CPU — **screenshot/inspeção**.
5. Lago com shader de água (ondas, profundidade, fresnel, espuma, reflexo do céu) — **screenshot**.
6. Céu com nuvens, sol e lua; névoa de distância e de altura; cor e luz guiadas pelo `WorldClock`
   (amanhecer, dia, pôr do sol, noite) — **teste + screenshots em 4 horários**.
7. Personagem humano com roupas (provisórias, ver ADR-0003) e animações reais de parado, andar,
   correr e pular, ligado aos estados do jogador sem quebrar os testes da Fase 1 — **teste + screenshot**.
8. Presets Economia/Baixo/Médio/Alto controlam densidade, distâncias, sombras, água e nuvens —
   **teste**.
9. Orçamento: < 150 draw calls e < 256 MB de textura na amostra (Médio) — **medição no headless
   renderizado por software; confirmação final no aparelho**.
10. `tools/check.sh --lint` verde; APK de depuração gerado — **automatizado**.
11. Sensação visual e FPS no POCO F6 — **só no aparelho (usuário)**.

## Design técnico
- `scripts/world/terrain_config.gd` (`TerrainConfig`): parâmetros do relevo e do lago.
- `scripts/world/terrain_generator.gd` (`TerrainGenerator`): altura/normal puras e determinísticas
  (reutilizado pelos chunks da Fase 2).
- `scripts/world/terrain_mesh_builder.gd` (`TerrainMeshBuilder`): malha em grade + `HeightMapShape3D`.
- `scripts/world/scatter_generator.gd` (`ScatterGenerator`) + `scripts/resources/vegetation_species.gd`
  (`VegetationSpecies`): regras de distribuição → transformações → `MultiMeshInstance3D` por célula.
- `scenes/world/vegetation_layer.gd`: monta as células, aplica densidade/distância do preset.
- `scenes/world/atmosphere.gd` + `scripts/resources/day_night_curve.gd`: sol, lua, céu, névoa,
  luz ambiente por hora do `WorldClock`.
- Shaders em `assets/shaders/`: `terrain`, `foliage` (folhas/grama com vento), `bark`, `water`, `sky`.
  Vento por *global shader uniforms* (`wind_direction`, `wind_strength`).
- `scenes/world/visual_sample.tscn`: a amostra; `game.tscn` passa a usá-la como mundo
  (a arena de teste continua existindo e testada).
- `scenes/player/survivor_model.gd`: manequim da Universal Animation Library com roupa provisória
  (cores por região do esqueleto) + mochila e gorro; animações renomeadas para os nomes da Fase 1.

## Desempenho e Android
- Riscos: overdraw da folhagem (alpha scissor), radiância do céu animado, cópia de profundidade
  da água, sombras da vegetação.
- Mitigação: alpha scissor (sem blend); céu com radiância pequena e atualização incremental;
  grama sem sombra e encolhendo com a distância; sombras só das árvores e só no raio do preset;
  LOD automático das malhas; MultiMesh por célula com `visibility_range`.

## Etapas
- [x] 1. Baixar pacotes, `tools/fetch_assets.sh`, `docs/ASSETS.md`, ADR-0003 — architect
- [x] 2. Terreno (config, gerador, malha, colisão, shader) + testes — world/developer/qa
- [x] 3. Vegetação (espécies, distribuição, MultiMesh, vento) + testes — world/developer/qa
- [x] 4. Água, céu, névoa e atmosfera por hora + testes — world/developer/qa
- [x] 5. Personagem humano animado + testes — developer/qa
- [x] 6. Presets, orçamento, screenshots, APK, revisão e relatório — qa

## Fora de escopo
Chunks/streaming e os 512 m (Fase 2); árvores derrubáveis (Fase 3); dormir e ciclo completo
(Fase 5); roupa final do personagem (pacote Modular Outfits, ver ADR-0003); animais (Fase 7).

## Registro
- 2026-12-14: itch.io indisponível neste ambiente; pacotes da Quaternius baixados do espelho
  oficial no OpenGameArt (mesmos arquivos, CC0).
- 2026-12-14: "Ultimate Animated Character Pack" (CC0) avaliado e descartado: proporções chibi não
  combinam com o estilo semi-realista e não tem correr/pular.
- 2026-12-14: orçamento de draw calls estourado no Médio (140–188) → células de 48 m (detalhe 32 m),
  menos variantes por espécie; tufos de grama com 1 segmento. Resultado: Médio 69–107.
- 2026-12-14: folhas escuras → removida a inversão manual da normal (o Godot já inverte com
  `cull_disabled`); `shadows_disabled` deixava a folhagem preta no Mobile (revertido). Copas no lado da
  sombra recebem `foliage_fill` (emissão proporcional à luz ambiente, quase zero à noite).
- 2026-12-14: reflexo planar no Alto não implementado; Alto usa o mesmo reflexo do céu + profundidade
  do Médio, com ondas/espuma completas. Fica para a Fase 9 se o aparelho tiver folga.
