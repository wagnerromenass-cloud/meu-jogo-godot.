# Plano: Etapa 2.1 — Realismo: ambiente

- **Status:** Implementada — aguardando a medição no POCO F6 (critério 9). QA: `docs/qa/2026-12-15-fase-02-1.md`
- **Skills:** game-architect → world-designer / godot-developer → qa-tester
- **Relacionado:** ADR-0004, `docs/VISUAL_STRATEGY.md`, `docs/ART_STANDARDS.md`, etapa 2.0

## Objetivo
Trocar o visual estilizado da amostra (128 m) pelo bioma realista de coníferas, com assets
fotogramétricos CC0 convertidos para o celular pelo pipeline de arte próprio, e entregar um APK com
**modo de medição** para o usuário validar 60 FPS e temperatura no POCO F6. É o portão de
desempenho do realismo: os números do aparelho calibram os orçamentos das fases seguintes.

## Critérios de aceitação
1. `tools/art/setup_blender.sh` instala o Blender (módulo `bpy`) de forma reproduzível; scripts de
   `tools/art/` regeneram todos os assets a partir das fontes — **inspeção + execução**.
2. Abeto realista (3 variantes do `fir_tree_01`): tronco reduzido, folhagem em cartões cozidos (cor,
   normal, alfa), AO por vértice, LOD0 ≤ 8 mil e LOD1 ≤ 2,5 mil triângulos, impostor — **teste
   (contagem de triângulos) + screenshot**.
3. Sub-bosque e chão realistas: grama, samambaia, mudas, musgo, rochas com musgo, pedregulho,
   tocos, tronco morto, galhos secos (Poly Haven), dentro do orçamento da tabela de
   `ART_STANDARDS.md` — **teste + screenshot**.
4. Terreno com camadas PBR de floresta (solo, agulhas, musgo, rocha, lama) com ORM — **screenshot**.
5. Os presets continuam controlando densidade, distância, sombras e água; nenhum teste anterior
   quebra — **teste**.
6. Modo de medição: botão no overlay roda um percurso fixo de 60 s (e um de 10 min) e mostra
   tempo de frame médio, 1% pior, draw calls, triângulos e VRAM — **teste (lógica) + APK**.
7. Licenças registradas; assets estilizados substituídos saem do jogo — **inspeção**.
8. `tools/check.sh --lint` verde; APK gerado e verificado — **automatizado**.
9. 60 FPS no Médio do POCO F6 e queda < 10% em 10 min — **só no aparelho (usuário)**.

## Etapas
- [x] 1. Pipeline: `setup_blender.sh`, `polyhaven_fetch.py`, biblioteca comum dos scripts — architect
- [x] 2. Abetos: cartões cozidos, LODs, AO, impostor; espécie no jogo + testes — world/developer/qa
- [x] 3. Sub-bosque, rochas e chão: redução + LODs; espécies + testes — world/developer/qa
- [x] 4. Terreno PBR de floresta e ajustes de luz/névoa para o bioma — world/developer
- [x] 5. Modo de medição + testes — developer/qa
- [x] 6. Screenshots, APK, revisão, relatório — qa

## Fora de escopo
Chunks/streaming e 512 m (Fase 2); personagem realista (2.2); animais (Fase 7); fogueira e abrigos (Fase 6).

## Registro
- 2026-12-14: `fir_tree_01` (Poly Haven) tem 3 árvores, 7,8 milhões de triângulos, sendo ~6,7 milhões
  de agulhas modeladas (material `twig`, sem textura de alfa). Decisão: cozinhar a folhagem em
  cartões (agrupamento das agulhas + cozimento "selected to active" no Cycles).
- 2026-12-15: madeira do abeto em milhares de ilhas minúsculas não decimava → `artlib.prune_islands`
  mantém só as maiores antes do *decimate*. O exportador glTF do Blender criava um `COLOR_0` branco
  (apagava a AO) → `export_all_vertex_colors=False`.
- 2026-12-15: folhagem com `ALPHA_ANTIALIASING_EDGE` sumia sem `ALPHA_TEXTURE_COORDINATE` (tamanho da
  textura em texels) → adicionado em `conifer_foliage` e `plant`.
- 2026-12-15: os normal maps cozidos dos cartões e do impostor deixavam a folhagem preta (achado por
  bisseção) → desligados (`use_normal_map = false`); a normal radial + AO por vértice já dá o volume.
  Os PNGs de normal não usados saíram do repositório.
- 2026-12-15: impostores sumiam: o `visibility_range` mede do centro da AABB, e uma AABB enorme
  escondia tudo → AABB unitária (a escala da instância dá o tamanho).
- 2026-12-15: impostores pretos só com a Atmosphere real: no Godot 4.8 Mobile, `ALPHA` + *alpha
  scissor* com reflexo vindo do céu (radiance) zerava a luz do material → recorte com `discard`
  (material opaco). Também se desfaz a inversão da normal na face de trás (`cull_disabled`).
- 2026-12-15: floresta distante (`firs_far`, só impostores) flutuava nos picos: a malha do fundo tem
  grade de 12 m e corta os cumes → `TerrainMeshBuilder.mesh_height_at` assenta as árvores na malha
  visível; linha das árvores em 55 m deixa os cumes nus.
- 2026-12-15: máscara de copas virava discos escuros de borda lisa → disco mais largo (1,3× a copa),
  queda suave, borda das agulhas quebrada por ruído em duas escalas, `canopy_ao` 0,3.
- 2026-12-15: células de abeto 32 → 48 m para o Médio ficar < 150 draw calls (144 na clareira).
