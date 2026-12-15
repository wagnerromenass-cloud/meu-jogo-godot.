# Setup do Godot e execução headless

Versão usada: **Godot 4.8-stable** (fonte da verdade: `tools/godot_version.txt`).
Para trocar de versão, edite esse arquivo e rode `tools/setup_godot.sh` — tudo o mais se ajusta.

## 1. Nas sessões em nuvem do Claude Code

O ambiente **"meu-jogo-godot"** tem um *setup script* que roda automaticamente quando o contêiner
é criado do zero, antes do Claude começar:

```bash
if [ -d meu-jogo-godot. ]; then
  bash meu-jogo-godot./tools/setup_godot.sh       # baixa o Godot do GitHub (≈50 MB)
  V=$(tr -d '[:space:]' < meu-jogo-godot./tools/godot_version.txt)
  ln -sf "$HOME/.local/share/godot/$V/godot" /usr/local/bin/godot
fi
pip install -q "gdtoolkit==4.*" || echo "gdtoolkit nao instalado (lint opcional)"
(apt-get update -q && apt-get install -y -q mesa-vulkan-drivers xvfb) || echo "renderizacao por software indisponivel"
```

Resultado: `godot` no PATH, binário em `~/.local/share/godot/<versão>/godot`, `gdlint`/`gdformat` instalados.
Se a sessão rodar em outro ambiente (ex.: Default), basta executar `tools/setup_godot.sh` manualmente.

## 2. Na sua máquina (Linux)

```bash
tools/setup_godot.sh                      # instala em ~/.local/share/godot/<versão>/
pip install "gdtoolkit==4.*"              # opcional: lint e formatação
```

Windows/macOS: instale o Godot 4.8 normalmente e aponte os scripts para ele:
`export GODOT_BIN=/caminho/para/godot`.

## 3. Comandos

| Comando | O que faz |
|---|---|
| `tools/setup_godot.sh` | Instala o Godot da versão fixada (idempotente). |
| `tools/smoke_test_godot.sh` | Verifica a instalação: cria um projeto temporário, importa e executa uma cena headless. Não toca no projeto. |
| `tools/check.sh` | Importa o projeto, valida **todos** os `.gd` e `.tscn` e roda os testes. Código ≠ 0 em qualquer erro. |
| `tools/check.sh --lint` | Idem + `gdlint` e `gdformat --check`. |
| `tools/run_tests.sh [filtro]` | Só os testes (ex.: `tools/run_tests.sh inventory`). |
| `tools/export_android.sh [saída.apk]` | Gera um APK **de depuração** (templates + SDK mínimo do Ubuntu, ver `docs/ANDROID_EXPORT.md`). Baixa ~1,35 GB de templates na primeira vez. |
| `tools/fetch_assets.sh` | Baixa os pacotes CC0 (Quaternius pelo espelho do OpenGameArt, texturas do Poly Haven) para o projeto, reduz texturas a ≤ 1024 px e configura a importação. Idempotente. |
| `tools/configure_texture_imports.py` | Força compressão VRAM (ETC2/ASTC) + mipmaps nos `.import` das texturas (normal maps marcados). |
| `tools/capture_sample.sh <pasta> [qualidade] [LxA]` | Screenshots da amostra visual em 9 combinações de vista e hora. |
| `tools/measure_sample.sh` | Draw calls, primitivas e VRAM da amostra nos 4 presets × 3 vistas (render por software: FPS não vale). |
| `tools/screenshot.sh [saída.png] [frames] [cena] [LxA]` | Roda o jogo com renderização real (Vulkan Mobile via lavapipe + Xvfb) e salva o último frame. Para conferir imagem, não para medir FPS. Ex.: `1600x720` simula a proporção 20:9 do POCO F6 (usa um `override.cfg` temporário). |

Comandos Godot equivalentes (para depuração manual):

```bash
godot --headless --path . --import                                   # importa / gera .godot e cache de class_name
godot --headless --path . -s res://tools/validate_project.gd         # valida scripts e cenas
godot --headless --path . -s res://tests/framework/test_runner.gd -- <filtro>   # testes
godot --headless --path . --quit-after 120                           # roda a cena principal por 120 frames
godot --headless --path . --check-only -s res://caminho/script.gd    # parse de um script SceneTree isolado
```

## 4. Variáveis

| Variável | Padrão | Uso |
|---|---|---|
| `GODOT_BIN` | — | Caminho de um binário Godot específico (tem prioridade). |
| `GODOT_INSTALL_DIR` | `~/.local/share/godot/<versão>` | Onde `setup_godot.sh` instala. |

Ordem de busca do binário: `GODOT_BIN` → instalação do `setup_godot.sh` → `godot4`/`godot` no PATH.

## 5. Limitações

- Sem GPU no contêiner: `tools/screenshot.sh` usa Vulkan por software (lavapipe). Sem o driver, o Godot
  cai automaticamente para OpenGL (llvmpipe) — o mesmo fallback do ADR-0002.

- Headless não renderiza: FPS, shaders e aparência só podem ser avaliados no editor ou no aparelho.
- `tools/export_android.sh` gera só APK de **depuração sem Gradle**: o SDK montado usa o build-tools do
  Ubuntu no lugar do 36.1.0 (dl.google.com é bloqueado aqui). Release assinado e Gradle: no seu computador.

## 6. Pipeline de arte realista (Blender como módulo Python)

A conversão dos modelos Poly Haven roda sem interface, com o pacote `bpy` (Blender 5.3) num venv
próprio. Os resultados já estão versionados; só é preciso rodar de novo para mudar um asset.

```bash
PY=$(tools/art/setup_blender.sh)                      # instala bpy + numpy + OpenEXR + pillow (uv)
$PY -I tools/art/fir_trees.py <fir_tree_01_1k.gltf> out/   # abetos: cartões, impostores, LOD (~8 min, ~10 GB RAM)
$PY -I tools/art/nature_assets.py ~/.cache/floresta-assets/polyhaven out/   # plantas, rochas, tocos (LOD0/LOD1, ORM)
$PY -I tools/art/grass_atlas.py ~/.cache/floresta-assets/polyhaven out/     # atlas de lâminas e touceiras de grama
$PY -I tools/art/terrain_textures.py ~/.cache/floresta-assets/polyhaven out/  # camadas do terreno (albedo + NRAO)
# copiar out/ para assets/models e assets/textures, depois:
godot --headless --path . --import && python3 tools/configure_texture_imports.py && godot --headless --path . --import
godot --headless --path . -s tools/art/build_realistic_resources.gd   # materiais e espécies (.tres)
```

Os downloads (Poly Haven, com User-Agent próprio) ficam em `~/.cache/floresta-assets/`.
Não rode o conversor dos abetos junto com renders do Godot: os dois juntos passam do limite de
memória do contêiner.
