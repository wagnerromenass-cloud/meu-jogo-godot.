# Floresta Perdida — Documento de Design (GDD)

- **Status:** Aprovado pelo usuário em 2026-12-14 (escopo integral, fases 0–9)
- **Plataforma:** Android (alvo de referência: POCO F6), paisagem, toque
- **Engine:** Godot 4.8, GDScript, renderizador Mobile (Vulkan) com fallback OpenGL — ver ADR-0002

## 1. Visão
O jogador acorda sozinho numa floresta isolada, cercada por montanhas e por um lago. Para sobreviver, explora,
coleta recursos, fabrica ferramentas e constrói um abrigo antes que a noite traga os lobos. Sessões de
10 a 30 minutos, pensadas para jogar no celular com uma mão de cada lado da tela.

## 2. Pilares
1. **Sobrevivência legível** — fome, sede e vida sempre visíveis; nunca morrer sem aviso.
2. **Exploração recompensadora** — algo interessante a cada 20–40 s de caminhada (recursos raros, ruínas, vistas).
3. **Um lar que cresce** — o abrigo é o centro do progresso: dormir, salvar, cozinhar, proteger-se.

## 3. Ciclos de jogo
- **30 s:** andar → ver recurso → coletar → conferir as barras.
- **5 min:** juntar material de uma receita → fabricar → beber no lago → voltar antes de escurecer.
- **Sessão:** sobreviver a um ciclo dia/noite, ampliar o abrigo, explorar uma área nova.

## 4. Controles (paisagem)
| Área | Função |
|---|---|
| Metade esquerda | Joystick virtual flutuante (aparece onde o dedo toca) |
| Metade direita (arrastar) | Girar a câmera em terceira pessoa |
| Botões à direita | Ação contextual (coletar, beber, comer, dormir, cozinhar), Atacar, Correr |
| Topo | Barras de vida/fome/sede, relógio, atalhos Inventário e Construção |
| Desktop (dev) | WASD, mouse, E (ação), clique (atacar), Shift (correr), Tab/I (inventário), B (construção) |

## 5. Sistemas
- **Coleta:** galhos e pedras soltas à mão; árvores e rochas grandes exigem machado de pedra; arbustos dão frutas.
  Recursos reaparecem após um tempo configurável.
- **Inventário:** 16 espaços com pilhas (madeira 20, pedra 20, galho 20, fruta 10, carne 10).
- **Fabricação:** machado de pedra, fogueira, abrigo simples.
- **Sobrevivência:** fome e sede caem com o tempo; em zero, causam dano à vida; vida regenera se fome e sede > 60%.
- **Água e comida:** beber no lago; comer frutas; cozinhar carne na fogueira.
- **Dia/noite:** dia de 20 min reais (14 de dia, 6 de noite). Dormir no abrigo pula a noite e salva.
- **Criaturas:** cervo (passivo, foge, dá carne crua); lobo (hostil, mais ativo à noite, teme fogo).
- **Combate:** corpo a corpo (punhos ou machado), alvo automático à frente.
- **Morte:** renasce no abrigo (ou no ponto inicial); os itens ficam numa bolsa no local da morte.
- **Salvamento:** automático a cada 2 min, ao pausar o app e ao dormir.

## 6. Balanceamento inicial (valores em `data/`, ajustáveis)
| Parâmetro | Valor | Intenção |
|---|---|---|
| Fome | 100 → 0 em ~25 min (4/min) | Comer 2–3 vezes por dia de jogo |
| Sede | 100 → 0 em ~15 min (≈6,67/min) | Forçar o retorno à água |
| Dano com fome ou sede zerada | 0,5 vida/s | ~3 min para reagir |
| Regeneração (fome e sede > 60%) | 0,25 vida/s | Recuperação lenta |
| Fruta / carne crua / carne cozida | +15 / +20 / +35 fome | Cozinhar compensa |
| Beber no lago | +25 sede | |
| Machado de pedra | 3 madeira + 2 pedra | Primeiro objetivo em ~2 min |
| Fogueira | 5 madeira + 3 pedra | |
| Abrigo simples | 15 madeira | Antes da 1ª noite (~14 min) |
| Vida: jogador / cervo / lobo | 100 / 30 / 40 | |
| Dano: punho / machado / lobo | 5 / 15 / 8 | |

## 7. Mundo
- 512 × 512 m, 8 × 8 chunks de 64 m; bordas fechadas por montanhas e água.
- Terreno gerado pela seed (FastNoiseLite) + marcos posicionados à mão (clareira inicial, lago, ruína, colina).
- Seed fixa no MVP: todos jogam o mesmo mapa.

## 8. Estilo visual e áudio
**Realismo** (ADR-0004, substitui o estilizado do ADR-0003): floresta temperada de coníferas
fotográfica (abetos, pinheiros, sub-bosque, musgo, rochas), terreno e materiais PBR, lago realista,
montanhas com perspectiva aérea, luz e névoa guiadas pela hora, personagem humano realista, animais
realistas e construções detalhadas. Estratégia e técnicas em `docs/VISUAL_STRATEGY.md`; padrões em
`docs/ART_STANDARDS.md`. Névoa de distância para atmosfera e
para esconder o limite de visão. Áudio ambiente (floresta dia/noite), passos, golpes, uivos. A arte de cada
sistema entra na fase do sistema (ver ROADMAP, "Arte por fase"); licenças em `docs/ASSETS.md`.

## 9. Escopo
**Incluído (fases 0–9):** tudo das seções 4–8.
**Expansões previstas após o MVP:** construção modular, baús, clima e temperatura, biomas, novas criaturas,
pesca, agricultura, minimapa.

## 10. Metas de desempenho (POCO F6)
60 FPS travado (modo Economia a 30), escala 3D a 75%, ≤ 150 draw calls, triângulos por preset
(Médio ≤ 650 mil, calibrado no aparelho — `docs/VISUAL_STRATEGY.md` §5), < 1 GB de RAM, APK < 150 MB. Detalhes em `docs/ARCHITECTURE.md` §8.

## 11. Riscos
| Risco | Mitigação |
|---|---|
| Aquecimento em sessões longas | 60 FPS travado, resolução 3D 70–75%, qualidade adaptativa |
| Travadas ao gerar chunks | Geração em threads, 1 chunk por frame entrando na cena |
| Colisão de milhares de árvores | Árvores como dados + proxies de colisão só perto do jogador |
| Sensação do toque | Validada pelo usuário no aparelho ao fim da Fase 1 |
| Arte realista no celular | Pipeline de arte próprio (cartões, LOD, impostores, AO cozida) e medição no APK a cada melhoria |
| Personagem e animais realistas gratuitos | Caminhos CC0 (MPFB, OpenGameArt) com alternativas decididas pelo usuário (`VISUAL_STRATEGY.md` §9) |
