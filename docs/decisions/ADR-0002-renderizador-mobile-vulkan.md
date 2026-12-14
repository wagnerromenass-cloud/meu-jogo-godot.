# ADR-0002: Renderizador Mobile (Vulkan) com fallback OpenGL para o jogo 3D

- **Status:** Aceito (aprovado pelo usuário em 2026-12-14). Substitui a parte "renderizador" do ADR-0001.
- **Data:** 2026-12-14

## Contexto
O ADR-0001 escolheu o renderizador Compatibility pensando em aparelhos fracos e num jogo ainda indefinido.
O jogo aprovado ("Floresta Perdida") é 3D de mundo aberto, e o aparelho de referência é o POCO F6
(Snapdragon 8s Gen 3, Adreno 735, Vulkan 1.3). O próprio ADR-0001 previa revisão se o jogo fosse 3D.

## Decisão
- `rendering/renderer/rendering_method = "mobile"` (Vulkan).
- `rendering/rendering_device/fallback_to_opengl3 = true`: aparelhos sem Vulkan usam Compatibility.
- Redimensionamento 3D **bilinear** a 75% (ajustável por preset de qualidade); UI em resolução nativa.
  *Correção (Fase 0):* o Godot 4.8 avisa "FSR1 3D scaling is only available when using the Forward+ renderer";
  por isso o FSR 1 previsto no planejamento foi trocado por bilinear. Nitidez extra, se necessária, virá de
  ajuste de escala por preset, não de FSR.
- Física 3D com Jolt.

## Alternativas consideradas
- **Manter Compatibility:** maior cobertura de aparelhos, mas sem FSR e com desempenho 3D inferior no alvo.
- **Forward+:** recursos de desktop (SDFGI, volumétricos) caros demais para celular.

## Consequências
- Melhor desempenho e recursos 3D no POCO F6; aparelhos antigos continuam rodando via fallback.
- Efeitos usados devem existir nos dois renderizadores ou degradar bem (evitar recursos só do Vulkan).
- Testes headless não renderizam: a validação visual e de FPS é feita no aparelho.
