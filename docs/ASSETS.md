# Recursos de terceiros (arte, áudio, fontes)

Direção de arte atual: **realismo** (ADR-0004). Padrões: `docs/ART_STANDARDS.md`.

## Política de licenças
| Licença | Uso |
|---|---|
| CC0 | Preferida. Uso comercial livre; creditamos mesmo assim. |
| CC-BY 3.0/4.0 | Permitida, com crédito na tela de créditos e registro aqui. |
| Gratuita com licença própria (ex.: Mixamo) | Só com aprovação do usuário e download feito por ele. |
| Paga | Só com aprovação do usuário (custo é decisão dele). |
| NC (não comercial), ND, "NoAI", sem licença clara | **Proibida.** |

## Biblioteca realista (ADR-0004)
| Fonte | Licença | O que usamos | Fases | Acesso |
|---|---|---|---|---|
| Poly Haven — modelos (coleções *Pine Forest*, *Verdant Trail*) | CC0 | abetos, pinheiros, mudas, grama, samambaia, musgo, rochas com musgo, pedregulhos, tocos, troncos mortos, raízes, galhos secos, arbustos, urtiga, flores (dente-de-leão, pervinca) | 2.1, 2, 3 | API `api.polyhaven.com` (liberada) |
| Poly Haven — props | CC0 | machados de madeira, facão, lanterna, fogueira de pedra, balde, caixote, barris | 3, 6 | idem |
| Poly Haven — texturas PBR | CC0 | solo de floresta, agulhas de pinheiro, musgo, rocha, lama, areia, madeira, casca | 2.1+ | idem |
| ambientCG | CC0 | texturas PBR complementares (neve, rocha de montanha, lona, cordas, madeira cortada) | 2, 6 | `ambientcg.com` (liberada) |
| MakeHuman / MPFB 2 | núcleo CC0 (código do plugin GPL, não distribuído) | humano realista, pele, olhos, cabelo, roupas CC0 | 2.2 | precisa liberar `files.makehumancommunity.org` / repositório do MPFB |
| Quaternius — Universal Animation Library | CC0 | animações humanoides (*retargeting*) | 2.2+ | já no projeto |
| OpenGameArt (CC0 verificados um a um) | CC0 | cervos com *rig* e animação (autor CDmir); lobo a localizar | 7 | liberada |
| Kenney | CC0 | ícones e elementos de interface (não modelos 3D do mundo) | 3, 6, 8 | liberada |

## No projeto — arte realista (etapa 2.1)
Fonte de todos: **Poly Haven** (https://polyhaven.com), **CC0 1.0**; creditamos "Poly Haven" na tela
de créditos. Convertidos por `tools/art/` (Blender como módulo Python; ver `docs/SETUP_GODOT.md`):
decimação, LOD feito à mão, cartões de folhagem, impostores, empacotamento de texturas. Cada pasta
tem `LICENSE.txt`. Recursos Godot gerados por `tools/art/build_realistic_resources.gd`.

| Asset(s) Poly Haven | Pasta | Conversão | Baixado em |
|---|---|---|---|
| fir_tree_01 (3 abetos) | `assets/models/vegetation/fir/` | madeira decimada + bake (atlas 2048), agulhas → cartões com atlas de 4 ramos reais, impostor 8 vistas, LOD0/LOD1 | 2026-12-14 |
| fern_02, shrub_02, shrub_04, nettle_plant, weed_plant_02, dandelion_01 | `assets/models/vegetation/<id>/` | LOD0/LOD1 decimados, albedo com alfa, normal, ORM | 2026-12-14 |
| tree_stump_01/02, dead_tree_trunk, dry_branches_medium_01 | `assets/models/vegetation/<id>/` | idem (sólidos) | 2026-12-14 |
| rock_moss_set_01/02, stone_01 | `assets/models/rocks/<id>/` | idem; ORM montado da rugosidade quando falta `arm` | 2026-12-14 |
| grass_medium_01, grass_medium_02 (texturas das lâminas) | `assets/models/vegetation/grass/` | atlas de lâminas e de touceiras recortadas da foto | 2026-12-14 |
| forest_ground_04, forest_leaves_04, leafy_grass, rock_face_03, brown_mud_02 | `assets/textures/terrain/` | 1024 px; NRAO = normal XY + rugosidade + AO | 2026-12-14 |

## No projeto — outros
Para baixar novamente: `tools/fetch_assets.sh` (idempotente). A pasta tem o `LICENSE.txt` original.

| Pacote | Autor | Origem | Licença | Pasta | Baixado em | Alterações |
|---|---|---|---|---|---|---|
| Universal Animation Library (Standard, Godot) | Quaternius | https://quaternius.com/packs/universalanimationlibrary.html (espelho https://opengameart.org/content/universal-animation-library) | CC0 1.0 | `assets/third_party/quaternius/universal_animation_library/` | 2026-12-14 | Renomeado para `animation_library.glb`; roupa provisória por cores de região (em tempo de carga) |

## Removidos (substituídos pela arte realista, etapa 2.1)
Da etapa 2.0 (estilo semi-realista, ADR-0003), removidos em 2026-12-15 junto com as espécies,
materiais e shaders que só eles usavam (`terrain.gdshader`, `foliage.gdshader`,
`vegetation_opaque.gdshader`, `data/world/terrain_material.tres`):
- *Stylized Nature MegaKit* (Quaternius, CC0) — árvores, arbustos, flores, cogumelos, pedrinhas.
  Cogumelos e pedrinhas voltam como itens coletáveis realistas na Fase 3.
- Texturas Poly Haven *grass_ground*, *forest_leaves_02*, *rocky_terrain_02*, *forrest_sand_01*
  (CC0) — trocadas pelas camadas de `assets/textures/terrain/`.

## Avaliados e não usados
- *Ultimate Animated Character Pack* (Quaternius, CC0): proporções chibi, sem correr/pular.

## Pendentes (fases seguintes)
- *Modular Character Outfits – Fantasy* + *Universal Base Characters* (Quaternius, CC0) — só no itch.io.
- Animais (Quaternius, CC0) — Fase 7. Kenney *Survival Kit* (CC0) — Fases 3 e 6.
- *Medieval Village MegaKit* / *Fantasy Props MegaKit* (Quaternius, CC0, OpenGameArt) — Fase 6.

## Código
Nenhum código de terceiros. Shaders do projeto são originais.
