# ADR-0004: Direção de arte "realismo" no renderizador Mobile

- **Status:** Aceito (pedido do usuário em 2026-12-14)
- **Substitui:** o estilo do ADR-0003 ("estilizado semi-realista"). O pipeline do ADR-0003
  (download reproduzível, licenças, compressão de texturas, materiais do projeto) continua valendo.
- **Mantém:** ADR-0002 (renderizador Mobile/Vulkan com fallback OpenGL).
- **Detalhes:** `docs/VISUAL_STRATEGY.md` (estratégia), `docs/ART_STANDARDS.md` (padrões),
  `docs/ASSETS.md` (biblioteca e licenças).

## Contexto
O usuário quer um visual realista, próximo de jogos modernos de PC e console, sem aparência
low poly, com 60 FPS estáveis e temperatura controlada no POCO F6 (Snapdragon 8s Gen 3,
Adreno 735). Kenney e Quaternius são estilizados/low poly: servem para utensílios de interface,
não para o mundo realista. Os modelos fotogramétricos gratuitos (Poly Haven, CC0) têm qualidade
de cinema, mas 1–17 milhões de triângulos por árvore.

## Decisão
1. **Referência de qualidade:** o "realismo de celular de ponta" (jogos de tiro e sobrevivência
   realistas para Android em qualidade alta), não uma cópia 1:1 de um jogo de PC. O realismo vem de
   **assets fotogramétricos, materiais PBR, densidade de vegetação, iluminação e atmosfera
   coerentes** e de técnicas pré-calculadas, não de efeitos de tela caros.
2. **Renderizador:** continua o **Mobile**. O Forward+ só traria SDFGI/VoxelGI, SSR, SSAO, SSIL,
   névoa volumétrica e TAA, que custam caro demais para 60 FPS em GPU de celular. O Mobile usa
   subpasses adequados a GPUs por blocos (tile-based) e foi feito para esse hardware. Critério para
   reavaliar: se, ao fim da Fase 9, o preset Alto tiver mais de 35% de folga no tempo de frame no
   POCO F6, um teste de um preset opcional "Ultra (Forward+)" pode ser proposto, nunca como padrão.
3. **Bioma principal:** floresta temperada de coníferas (abetos e pinheiros), com clareiras,
   sub-bosque (mudas, samambaias, arbustos, urtigas, flores), musgo, rochas, troncos caídos, lago e
   montanhas. É a coleção "Pine Forest" e vizinhas do Poly Haven, o que dá coerência fotográfica.
4. **Assets realistas próprios de jogo:** os modelos de cinema passam pelo **pipeline de arte**
   (`tools/art/`, Blender 5.3 rodando como módulo Python, sem interface) que:
   - reduz troncos e rochas (decimação) com mapas de normal cozidos do original;
   - **converte folhagem modelada em cartões** (agrupa agulhas e folhas em blocos e cozinha cor,
     normal e transparência de cada bloco num atlas): árvore de milhões de triângulos → poucos
     milhares, com aparência fotográfica;
   - gera LODs e **impostores** (cartão que mostra a árvore de longe);
   - cozinha **oclusão de ambiente** em cor de vértice.
5. **Iluminação:** o sol e a lua são dinâmicos (o ciclo dia/noite é do escopo). O "pré-calculado"
   entra onde não conflita com o ciclo: AO cozida nos assets e no terreno, sombra de contato falsa sob
   árvores e rochas, impostores com sombreamento próprio, sondas de reflexão estáticas, céu com
   radiância incremental. `LightmapGI` não é usado ao ar livre (o sol se move); fica disponível
   para interiores fixos, se houver.
6. **Shaders próprios:** vegetação (vento em camadas, translucidez, AO, transição para impostor),
   terreno (camadas PBR com anti-repetição, AO cozida, triplanar só em encostas), água (absorção por
   profundidade, refração, fresnel, espuma, reflexo planar só no Alto), céu e atmosfera (dispersão
   aproximada, perspectiva aérea na névoa).
7. **Validação de desempenho só no aparelho:** cada melhoria gráfica sai num APK com o **modo de
   medição** (percurso fixo de câmera, tempo de frame médio e 1% pior, draw calls, triângulos,
   VRAM, queda de FPS ao longo de 10 minutos como indício de aquecimento). A renderização por
   software do contêiner só serve para conferir a imagem.
8. **Fontes:** CC0 primeiro (Poly Haven, ambientCG, MakeHuman/MPFB, OpenGameArt CC0). CC-BY só com
   crédito na tela de créditos. Assets pagos, NC (não comercial) ou "NoAI" não entram sem aprovação
   explícita do usuário.

## Consequências
- O visual da etapa 2.0 (Quaternius estilizado) será substituído espécie por espécie a partir da
  etapa 2.1. Os arquivos antigos ficam até a troca e depois saem do repositório com registro em
  `docs/ASSETS.md`.
- O pipeline em Blender passa a ser parte do projeto (scripts versionados, arquivos brutos fora do git).
- Personagem e animais realistas são os itens de maior risco de fonte gratuita (ver
  `docs/VISUAL_STRATEGY.md` §9); há caminho CC0 para os dois, com alternativas que dependem do usuário.
- Orçamentos de triângulos sobem (cartões e malhas densas) e são calibrados pelas medições do APK
  da etapa 2.1.
