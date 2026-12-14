# Estratégia visual — Floresta Perdida (realismo no Android)

Documento do diretor técnico e artístico. Decisão de base: `docs/decisions/ADR-0004-realismo.md`.
Padrões de produção: `docs/ART_STANDARDS.md`. Biblioteca e licenças: `docs/ASSETS.md`.

## 1. Visão
Uma floresta temperada de coníferas fotográfica: abetos e pinheiros altos, sub-bosque denso,
musgo sobre rochas, troncos caídos, um lago calmo refletindo o céu e montanhas azuladas pela
distância. A luz conta a hora: neblina fria de manhã, sol duro ao meio-dia, pôr do sol dourado
atravessando as copas, noite azul de lua. O jogador é uma pessoa comum com roupa de trilha e mochila.

**Barra de qualidade:** o realismo dos jogos realistas de ponta para Android em qualidade alta.
**Não é** a meta copiar efeitos de PC (GI em tempo real, reflexos de tela, névoa volumétrica):
no celular eles custam o orçamento inteiro. O realismo vem de:
1. assets fotogramétricos (formas e texturas reais);
2. materiais PBR corretos e coerentes (mesma escala de cor, rugosidade e normal);
3. densidade e variação da vegetação;
4. luz e atmosfera fisicamente plausíveis (sol, céu, névoa e perspectiva aérea na mesma cor);
5. oclusão de ambiente pré-calculada (o que mais diferencia "realista" de "protótipo").

## 2. Renderização (Mobile/Vulkan)
| Recurso | Uso |
|---|---|
| Renderizador | Mobile; fallback Compatibilidade (OpenGL) automático. Forward+ descartado (ADR-0004 §2). |
| Escala 3D | 0,7–0,9 bilinear, UI nativa. |
| Antisserrilhado | MSAA 2× (Médio/Alto) + *alpha to coverage* na folhagem, para bordas de folhas sem cintilar. |
| Tonemap | AgX, exposição por hora (curva do `DayNightCurve`), glow leve, LUT de gradação de cor (3D). |
| Sombras | 1 luz direcional, PSSM 2 divisões, 20–50 m conforme o preset; à noite a lua sem sombra (ou com sombra curta no Alto). |
| Além da sombra | AO cozida + sombra de contato falsa (mancha escura no terreno sob árvores e rochas) + impostores com sombreamento próprio. |
| Reflexos | Sondas de reflexão estáticas (atualização única) para a água e materiais molhados; reflexo planar em 1/4 de resolução só no Alto. |
| Oclusão | `OccluderInstance3D` para montanhas e rochas grandes (o Mobile não tem pré-passe de profundidade, então a oclusão reduz *overdraw*); validar o custo de CPU no aparelho. |
| Proibido no Mobile | SDFGI, VoxelGI, SSR, SSAO, SSIL, névoa volumétrica, TAA, FSR 2. |

## 3. Iluminação e hora do dia
- Sol e lua dinâmicos, guiados pelo `WorldClock` e pelo `DayNightCurve`.
- Céu por shader próprio com dispersão Rayleigh/Mie aproximada (cor do céu depende da altura do sol),
  nuvens em camadas, estrelas e lua. Radiância com atualização incremental (barata).
- **Perspectiva aérea:** a névoa usa a cor do céu na direção do olhar (`fog_aerial_perspective`)
  + névoa de altura. Montanhas ganham profundidade sem custo extra.
- Luz ambiente vinda do céu com tom do chão (verde-terroso) no hemisfério de baixo: simula o rebote.
- Pré-cálculo onde não conflita com o ciclo: AO por vértice (assets), AO do terreno (horizonte
  amostrado na geração do chunk), impostores, sondas de reflexão. Sem lightmaps ao ar livre.
- Fogueiras (Fase 6): `OmniLight3D` sem sombra, máximo de 4 visíveis, cintilação por shader.

## 4. Técnicas por sistema
| # | Sistema | Técnica |
|---|---|---|
| 1 | Floresta e árvores | Abetos/pinheiros fotogramétricos convertidos em malha de jogo: tronco reduzido + folhagem em cartões cozidos. LOD0 → LOD1 → impostor octaédrico. MultiMesh por chunk e espécie. Vento em 3 camadas (tronco, galho, agulhas). |
| 2 | Vegetação rasteira | Grama em tufos de cartões fotográficos com densidade alta perto do jogador e encolhimento gradual; samambaias, mudas, urtigas, flores e musgo como MultiMesh; tudo alinhado ao terreno e com cor variando por ruído. |
| 3 | Terreno e rochas | Camadas PBR (solo de floresta, agulhas, musgo, rocha, lama/areia) com cor, normal e ORM; anti-repetição em duas escalas; triplanar só em encostas fortes; AO cozida. Rochas fotogramétricas reduzidas, com musgo por cima (máscara por normal). |
| 4 | Lago | Shader próprio: ondas pequenas, 2 normais em movimento, absorção por profundidade (Beer-Lambert), refração da cena, fresnel com o céu, espuma na margem, cáusticas baratas no fundo; reflexo planar no Alto. |
| 5 | Montanhas e horizonte | Anel de montanhas com malha de baixa resolução e textura de rocha/neve; perspectiva aérea; camadas de silhueta de floresta distante (impostores em faixas). |
| 6 | Iluminação e horários | Seção 3. |
| 7 | Materiais PBR | Materiais compartilhados por categoria (casca, madeira, pedra, terra, folhagem, água); texturas ORM (oclusão, rugosidade, metal) empacotadas; ver `ART_STANDARDS.md`. |
| 8 | Personagem | Humano realista gerado pelo MPFB/MakeHuman (CC0), com roupa de trilha, botas, mochila e equipamentos; reduzido para celular; animações da Universal Animation Library reaproveitadas pelo *retargeting* humanoide do Godot. |
| 9 | Animais | Cervo e lobo realistas (seção 9), com LOD e animações de andar, correr, comer, atacar e morrer; *skinning* barato (≤ 60 ossos). |
| 10 | Construções | Fogueira de pedra fotogramétrica + fogo por partículas com textura animada; abrigos de toras e lona com madeira PBR; fantasma de construção com shader. |

## 5. Presets (metas iniciais, calibradas no aparelho na etapa 2.1)
| Preset | FPS | Escala 3D | MSAA | Sombra | Vegetação visível | Grama | Água | Triângulos | Draw calls |
|---|---|---|---|---|---|---|---|---|---|
| Economia | 30 | 0,6 | — | não | 70 m, 60% | 15 m, 25% | simples | ≤ 250 mil | ≤ 70 |
| Baixo | 60 | 0,7 | — | 20 m | 90 m, 75% | 20 m, 50% | profundidade | ≤ 400 mil | ≤ 100 |
| Médio | 60 | 0,75 | 2× | 35 m | 120 m, 90% | 30 m, 100% | + refração | ≤ 650 mil | ≤ 150 |
| Alto | 60 | 0,9 | 2× | 50 m | 160 m, 100% | 40 m, 100% | + reflexo planar | ≤ 900 mil | ≤ 180 |

Texturas ≤ 256 MB de VRAM em todos. O orçamento antigo de 300 mil triângulos (GDD §10) virou
"por preset"; a amostra 2.0 já passava dele no Médio sem prejuízo visível, e o número final sai
do aparelho.

## 6. Desempenho e temperatura
- **Meta:** 60 FPS estáveis no Médio do POCO F6, com o 1% pior acima de 50 FPS, e menos de 10% de
  queda depois de 10 minutos (aquecimento).
- FPS travado em 60; qualidade adaptativa reduz a escala 3D se o frame passar de 18 ms por 5 s.
- Folhagem: *alpha scissor* (nunca *blend*), cartões justos ao conteúdo (menos *overdraw*),
  impostores cedo.
- Instâncias: MultiMesh por chunk e espécie, `visibility_range` com margem de transição, LOD do
  importador + LODs manuais para árvores.
- Texturas: compressão VRAM (ETC2/ASTC), mipmaps, atlas por espécie, materiais compartilhados.
- CPU: streaming de chunks em threads, física só perto do jogador, IA a 5 Hz.

## 7. Validação no aparelho (obrigatória para cada melhoria gráfica)
1. O Claude gera o APK com o **modo de medição** (botão no overlay de depuração): percurso de câmera
   fixo de 60 s no mundo, que registra tempo de frame médio e 1% pior, draw calls, triângulos e VRAM
   por preset, e mostra um resumo na tela; uma segunda opção roda 10 minutos para medir aquecimento.
2. O usuário roda no POCO F6 e envia uma foto/print do resumo.
3. O Claude ajusta orçamentos e presets com esses números. Screenshots por software só validam imagem.

## 8. Evolução gráfica dentro das fases (sem reduzir escopo)
| Etapa/Fase | Entrega gráfica | Validação |
|---|---|---|
| **2.1** Realismo — ambiente | Pipeline de arte (Blender); abetos com cartões cozidos; grama, samambaia, musgo, rochas e tocos fotogramétricos; terreno PBR de floresta; modo de medição. | APK + medição no aparelho (portão de desempenho) |
| **2.2** Realismo — personagem | Humano MPFB com roupa de trilha, mochila; *retargeting* das animações; LODs. | APK + screenshots |
| **Fase 2** Mundo | 512 m com chunks em threads; impostores; AO do terreno; oclusão; lago final; montanhas e floresta distante; sondas de reflexão. | APK + medição (percurso no mundo inteiro) |
| **Fase 3** Coleta | Recursos realistas (galhos secos, pedras, troncos, frutas), ferramentas (machado, facão); efeito de coleta. | APK |
| **Fase 4** Sobrevivência | Efeitos de tela leves (vinheta de fome/sede/dano), água potável no lago. | APK |
| **Fase 5** Dia e noite | Céu com dispersão, neblina matinal, noite com lua e estrelas, exposição por hora, LUT por período. | APK + medição noturna |
| **Fase 6** Construção | Fogueira de pedra + fogo e fumaça, luz com cintilação; abrigos de toras e lona; fantasma de construção. | APK + medição com 4 fogueiras |
| **Fase 7** Animais | Cervo e lobo realistas com LOD e animações. | APK + medição com 8 animais |
| **Fase 8** Save | — (sem mudança gráfica) | — |
| **Fase 9** Polimento | Clima opcional (chuva leve), ajuste fino de cor, áudio, rodada final de desempenho. | APK + medição longa |

## 9. Riscos e alternativas
| Risco | Plano |
|---|---|
| Árvores ainda pesadas no aparelho | Impostor mais cedo, menos cartões no LOD0, densidade por preset. |
| Personagem realista gratuito | MPFB/MakeHuman (núcleo CC0). Roupas: só assets CC0 do repositório oficial. Alternativa que depende do usuário: personagem pago ou do Mixamo (o usuário baixa com a conta dele). |
| Animais realistas gratuitos | OpenGameArt: cervos CC0 com *rig* e animação (autor CDmir); lobo CC0 a localizar. Alternativas que dependem do usuário: Sketchfab CC-BY (token de API do usuário) ou pacote pago. |
| Rede do contêiner | Hosts novos (ex.: `files.makehumancommunity.org`) pedidos ao usuário quando a fase chegar. |
| Aquecimento | Modo de medição de 10 min; presets mais conservadores; 30 FPS no Economia. |
| Tamanho do APK | Texturas ≤ 2048 (personagem) e ≤ 1024 (demais), ASTC, assets não usados fora da exportação. |
