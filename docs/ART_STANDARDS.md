# Padrões de arte — modelos, materiais, texturas e animações

Vale para todo asset que entra no jogo a partir da etapa 2.1 (ADR-0004). Revisão de asset novo:
checklist no fim deste documento.

## 1. Pipeline
```
fonte (Poly Haven, ambientCG, MPFB…)          ~/.cache/floresta-assets/<fonte>/<id>/   (fora do git)
   └─ tools/art/polyhaven_fetch.py             download reproduzível pela API
   └─ tools/art/*.py (Blender 5.3 como módulo)  redução, cartões, LODs, AO, impostor, glb
        └─ assets/models/<categoria>/<id>/     glb + texturas finais + LICENSE.txt (no git)
             └─ data/…/*.tres                   espécies, materiais, configs (Godot)
```
- O Blender é instalado por `tools/art/setup_blender.sh` (pacote `bpy` do PyPI num venv). Nenhum
  arquivo `.blend` vai para o git: os scripts geram tudo de novo a partir da fonte.
- Cada script é determinístico (sementes fixas) e idempotente.

## 2. Modelos
- **Unidade:** metro. **Eixos:** +Y para cima, frente em -Z (padrão do Godot). Origem na base
  (árvores, rochas, construções) ou entre os pés (personagens, animais).
- **Nomes:** `snake_case`, `<categoria>_<espécie>_<variante>` (ex.: `tree_fir_a`).
- **Orçamento de triângulos:**

| Categoria | LOD0 | LOD1 | LOD2 / impostor | Distâncias típicas (Médio) |
|---|---|---|---|---|
| Árvore grande | ≤ 8 mil | ≤ 2,5 mil | impostor (2 tri) | 0–30 / 30–70 / 70–120 m |
| Muda / arbusto | ≤ 1,5 mil | ≤ 400 | — | 0–25 / 25–60 m |
| Tufo de grama | ≤ 60 | — | — | 0–30 m (encolhe no fim) |
| Samambaia, flor, musgo | ≤ 600 | ≤ 150 | — | 0–20 / 20–40 m |
| Rocha média | ≤ 2 mil | ≤ 600 | ≤ 150 | 0–20 / 20–60 / 60–120 m |
| Tronco caído, toco | ≤ 1,5 mil | ≤ 400 | — | 0–25 / 25–80 m |
| Personagem | ≤ 25 mil | ≤ 8 mil | ≤ 3 mil | 0–10 / 10–30 / 30+ m |
| Animal | ≤ 12 mil | ≤ 4 mil | ≤ 1,5 mil | idem |
| Peça de construção | ≤ 3 mil | ≤ 800 | — | 0–30 / 30–80 m |
| Item na mão / coletável | ≤ 1,5 mil | ≤ 300 | — | — |

- Normais cozidas do modelo original quando a malha é reduzida.
- AO cozida em `COLOR_0.r` (cor de vértice); `COLOR_0.g` livre para máscara de vento
  (0 = rígido, 1 = ponta flexível) em vegetação.
- Colisão: nunca a malha visual. Formas simples (cápsula, caixa, cilindro) definidas na cena.

## 3. Materiais
- **Shaders do projeto** (`assets/shaders/`) para tudo que é natural: `conifer_foliage` (cartões de
  agulhas), `plant` (sub-bosque, grama), `bark` (troncos), `impostor` (árvores distantes),
  `terrain_forest`, `water`, `sky`; rochas e madeira morta usam `ORMMaterial3D` compartilhado. `StandardMaterial3D` só para
  objetos simples (ferramentas, props) e sempre compartilhado.
- **Um material por espécie/categoria**, guardado em `data/…/materials/*.tres` e reaproveitado por todas
  as instâncias e LODs. Proibido criar material por instância; variação vem de `INSTANCE_CUSTOM` ou
  de *hash* da posição.
- Folhagem: `alpha scissor` (limiar 0,5) + *alpha to coverage* com MSAA; nunca `alpha blend`.
  Dupla face só em cartões.
- Valores físicos de referência (albedo em sRGB, sem luz cozida): casca 40–90, terra 50–110,
  folhas 40–110, rocha 90–160, neve 200–235. Metal = 0 em tudo que é natural.

## 4. Texturas
| Uso | Tamanho máximo | Mapas |
|---|---|---|
| Camada de terreno (repetível) | 1024 | albedo, normal (GL), ORM |
| Atlas de folhagem por espécie | 2048 | albedo + alfa, normal, ORM (ou só R=AO) |
| Casca/tronco (repetível) | 1024 | albedo, normal, ORM |
| Rocha / toco / tronco caído | 1024 | albedo, normal, ORM |
| Personagem | 2048 (corpo) + 1024 (roupas) | albedo, normal, ORM |
| Animal | 2048 | albedo, normal, ORM |
| Props e construções | 512–1024 | albedo, normal, ORM |
| Impostor | 2048 por espécie | albedo + alfa, normal |

- **ORM** = R: oclusão, G: rugosidade, B: metal (o formato `arm` do Poly Haven já é esse).
- Normal map em convenção OpenGL (Y+), como o Godot espera.
- Importação: compressão VRAM (ETC2/ASTC) + mipmaps sempre; normal maps com `normal_map=1`;
  folhagem com `preserve_alpha_test_coverage`. Aplicado por `tools/configure_texture_imports.py`.
- Lados em potência de 2. Nada acima de 2048 no repositório.

## 5. Animações
- Esqueletos humanoides mapeados para o `SkeletonProfileHumanoid` do Godot (`BoneMap` no import);
  assim qualquer animação humanoide (Universal Animation Library, MPFB) serve em qualquer personagem.
- Nomes de clipe do jogo: `idle`, `walk`, `run`, `air`, `land`, `interact`, `chop`, `mine`,
  `attack`, `hit`, `die`, `eat`, `drink`, `sleep` (aliases mapeiam os nomes da fonte).
- 30 fps de amostragem; *root motion* desligado (o movimento é do `CharacterBody3D`); compressão de
  animação ativada no import.
- Animais: ≤ 60 ossos; clipes `idle`, `walk`, `run`, `graze`/`eat`, `attack`, `hit`, `die`.
- Transições com `AnimationTree` ou `AnimationPlayer.play(…, blend)` de 0,15–0,25 s.

## 6. Pastas
```
assets/models/vegetation/<id>/      assets/models/rocks/<id>/      assets/models/props/<id>/
assets/models/characters/<id>/      assets/models/animals/<id>/    assets/models/buildables/<id>/
assets/textures/terrain/<camada>/   assets/textures/shared/        assets/shaders/
```
Cada pasta de asset tem `LICENSE.txt` (ou `LICENSE.md` com autor, fonte, licença e alterações).
Assets antigos de `assets/third_party/` migram para essa estrutura quando forem substituídos.

## 7. Checklist de asset novo
- [ ] Licença compatível registrada em `docs/ASSETS.md` + `LICENSE.txt` na pasta.
- [ ] Gerado por script reproduzível (`tools/art/` ou `tools/fetch_assets.sh`).
- [ ] Escala em metros, origem e eixos corretos.
- [ ] Triângulos dentro do orçamento por LOD; LODs/impostor presentes quando a tabela pede.
- [ ] Texturas no tamanho máximo da tabela, comprimidas, com mipmaps.
- [ ] Material compartilhado do projeto; sem material por instância.
- [ ] Screenshot conferido de dia e ao entardecer; medição no APK quando muda o orçamento.
