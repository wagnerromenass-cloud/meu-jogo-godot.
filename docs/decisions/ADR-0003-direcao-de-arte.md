# ADR-0003: Direção de arte "estilizado semi-realista" e pipeline de assets

- **Status:** Substituído pelo ADR-0004 (realismo) quanto ao estilo; o pipeline (itens 2–4) continua valendo
- **Substitui:** GDD §8 ("low poly, cores chapadas, placeholders até a Fase 9")

## Contexto
O usuário quer um visual de jogo comercial de sobrevivência 3D no Android, com recursos gratuitos
(prioridade Kenney e Quaternius), mantendo o mundo de 512 × 512 m e 60 FPS no POCO F6.

## Decisão
1. **Estilo:** estilizado semi-realista — modelos estilizados da Quaternius com materiais PBR,
   paleta coesa, iluminação e névoa trabalhadas, vegetação densa com vento.
2. **Arte entra em cada fase**, começando pela etapa 2.0 (amostra visual), não só na Fase 9.
3. **Fontes CC0:** Quaternius (natureza, animações, personagens, animais), Kenney (utensílios,
   interface), Poly Haven / ambientCG (texturas PBR). Registro em `docs/ASSETS.md`.
4. **Pipeline:**
   - `tools/fetch_assets.sh` baixa para `~/.cache/floresta-assets` e copia para
     `assets/third_party/<autor>/<pacote>/` só o necessário, com `LICENSE.txt`.
   - Texturas limitadas a 1024 px no repositório; compressão VRAM (ETC2/ASTC) no import.
   - Os materiais dos pacotes são **substituídos pelos materiais do projeto** (shaders de
     `assets/shaders/`), por nome do material de origem, na hora de carregar a espécie —
     consistência de paleta e vento em tudo.
   - Malhas usam o LOD automático do importador do Godot.
5. **Personagem:** manequim da Universal Animation Library (proporções realistas, 46 animações,
   CC0) com **roupa provisória** gerada por regiões do esqueleto (camisa, calça, botas, pele) +
   mochila e gorro. A roupa final será o pacote *Modular Character Outfits – Fantasy* (CC0,
   mesmo esqueleto), disponível só pelo itch.io, que este ambiente não consegue baixar —
   o usuário pode enviar o .zip ou liberar o download.

## Consequências
- O repositório cresce (~40 MB de arte na etapa 2.0); downloads brutos ficam fora do git.
- Trocar um pacote exige só mapear os nomes de material para os materiais do projeto.
- Fotos PBR (Poly Haven) e modelos estilizados convivem porque o shader do terreno controla
  saturação/tonalidade; revisar no aparelho.
