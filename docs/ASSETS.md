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

Os pacotes da Quaternius abaixo (estilo da etapa 2.0) serão substituídos espécie por espécie
a partir da etapa 2.1.

Todos os recursos abaixo são **CC0 1.0** (domínio público): uso comercial livre, sem exigir crédito.
Mesmo assim, creditamos os autores na tela de créditos do jogo.
Para baixar novamente: `tools/fetch_assets.sh` (idempotente). Cada pasta tem o `LICENSE.txt` original.

| Pacote | Autor | Origem | Licença | Pasta | Baixado em | Alterações |
|---|---|---|---|---|---|---|
| Stylized Nature MegaKit (Standard) | Quaternius | https://quaternius.com/packs/stylizednaturemegakit.html (arquivo do espelho oficial https://opengameart.org/content/stylized-nature-megakit) | CC0 1.0 | `assets/third_party/quaternius/stylized_nature_megakit/` | 2026-12-14 | Só glTF; texturas reduzidas a 1024 px; materiais trocados pelos do projeto em tempo de carga |
| Universal Animation Library (Standard, Godot) | Quaternius | https://quaternius.com/packs/universalanimationlibrary.html (espelho https://opengameart.org/content/universal-animation-library) | CC0 1.0 | `assets/third_party/quaternius/universal_animation_library/` | 2026-12-14 | Renomeado para `animation_library.glb`; roupa provisória por cores de região (em tempo de carga) |
| Grass Ground | Charlotte Baglioni / Poly Haven | https://polyhaven.com/a/grass_ground | CC0 1.0 | `assets/third_party/polyhaven/grass_ground/` | 2026-12-14 | 1k JPG (albedo e normal GL) |
| Forest Leaves 02 | Poly Haven | https://polyhaven.com/a/forest_leaves_02 | CC0 1.0 | `assets/third_party/polyhaven/forest_leaves_02/` | 2026-12-14 | idem |
| Rocky Terrain 02 | Poly Haven | https://polyhaven.com/a/rocky_terrain_02 | CC0 1.0 | `assets/third_party/polyhaven/rocky_terrain_02/` | 2026-12-14 | idem |
| Forrest Sand 01 | Poly Haven | https://polyhaven.com/a/forrest_sand_01 | CC0 1.0 | `assets/third_party/polyhaven/forrest_sand_01/` | 2026-12-14 | idem |

## Avaliados e não usados
- *Ultimate Animated Character Pack* (Quaternius, CC0): proporções chibi, sem correr/pular.

## Pendentes (fases seguintes)
- *Modular Character Outfits – Fantasy* + *Universal Base Characters* (Quaternius, CC0) — só no itch.io.
- Animais (Quaternius, CC0) — Fase 7. Kenney *Survival Kit* (CC0) — Fases 3 e 6.
- *Medieval Village MegaKit* / *Fantasy Props MegaKit* (Quaternius, CC0, OpenGameArt) — Fase 6.

## Código
Nenhum código de terceiros. Shaders do projeto são originais.
