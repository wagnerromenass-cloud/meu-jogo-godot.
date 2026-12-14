# ADR-0001: Godot 4.8, GDScript, Android e renderizador Compatibility

- **Status:** Aceito — o item "renderizador" foi substituído pelo ADR-0002 (jogo 3D)
- **Data:** 2026-12-14

## Contexto
O jogo tem como alvo principal celulares Android, incluindo aparelhos intermediários e antigos.
Precisamos de máxima compatibilidade e desempenho estável, e de um fluxo testável em modo headless.

## Decisão
- Godot **4.8-stable** (versão fixada em `tools/godot_version.txt`), linguagem **GDScript** com tipagem estática.
- Renderizador **Compatibility** (`gl_compatibility`, OpenGL ES 3.0) também no perfil mobile.
- Compressão de texturas ETC2/ASTC habilitada; janela base 1280×720, `canvas_items` + `expand`, paisagem por sensor.
- Testes automatizados com framework próprio leve (`tests/framework/`), sem dependência de addons.

## Alternativas consideradas
- **Renderizador Mobile (Vulkan)** — mais recursos visuais em 3D, mas exige Vulkan, que falha ou
  é instável em parte dos aparelhos Android mais baratos/antigos.
- **C#** — exportação para Android ainda é mais limitada e aumenta o tamanho do APK.
- **GUT (addon de testes)** — completo, mas adiciona dependência externa e acoplamento a versões;
  o framework próprio cobre o necessário e pode ser trocado depois.

## Consequências
- Efeitos 3D avançados (SDFGI, volumetria, sombras de alta qualidade) indisponíveis; o estilo visual deve
  considerar isso. Se o GDD exigir 3D pesado, revisar este ADR.
- Toda nova funcionalidade deve ser validada pelo `tools/check.sh`.
