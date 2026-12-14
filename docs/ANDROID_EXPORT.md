# Gerar o APK e testar no celular (POCO F6)

## APK pronto (gerado pelo Claude no contêiner)
`tools/export_android.sh` gera `build/floresta-perdida-debug.apk` (depuração, assinado com a chave de
depuração do Godot). Como funciona:
1. Templates de exportação 4.8 em `~/.local/share/godot/export_templates/4.8.stable` (baixados do GitHub).
2. `apt install android-sdk-platform-tools android-sdk-build-tools apksigner` (+ JDK).
3. SDK mínimo em `~/.local/share/godot/android-sdk` (caminho padrão do Godot): `platform-tools` e
   `build-tools/36.1.0` são links para o SDK do Ubuntu; `platforms/android-36` e
   `cmdline-tools/latest` são pastas vazias que só satisfazem a checagem do Godot. Sem Gradle o Godot
   usa apenas `zipalign` e `apksigner`, por isso funciona; **com Gradle não funcionaria**.
4. Exporta e confere a assinatura.

### Instalar no POCO F6
- Copie o `.apk` para o celular (cabo, Drive, Telegram…), toque nele e permita
  **"Instalar apps desconhecidos"** para o app usado para abrir. Ou, com Depuração USB:
  `adb install -r floresta-perdida-debug.apk`.
- O HyperOS pode avisar que o app não é da loja/está assinado com chave de depuração — é esperado.
- Para uma versão nova, instale por cima (mesma chave de depuração). Se trocar de computador/chave,
  desinstale a anterior primeiro.

## Gerar no seu computador (para releases e depuração com um clique)
O projeto já traz o preset `Android` em `export_presets.cfg` (arm64-v8a, paisagem, tela cheia).

## Uma vez só (configuração)
1. Instale o **Godot 4.8-stable** (mesma versão do projeto) e abra `project.godot`.
2. **Editor → Gerenciar Modelos de Exportação → Baixar e Instalar** (templates 4.8).
3. Instale o **Android Studio** (ou só as command-line tools) com: *Android SDK Platform-Tools*,
   *Build-Tools* e uma *Platform* recente; e um **JDK 17**.
4. **Editor → Configurações do Editor → Exportar → Android**: preencha
   *Java SDK Path* e *Android SDK Path*. O keystore de depuração é criado automaticamente.
5. No POCO F6: **Configurações → Sobre o telefone → toque 7× em "Versão do MIUI/HyperOS"** →
   Opções do desenvolvedor → ative **Depuração USB** (e "Instalar via USB").

## A cada teste
- **Mais rápido:** conecte o celular por USB e clique no ícone do Android no canto superior direito do
  editor ("Implantação remota com um clique"). O jogo abre direto no aparelho.
- **Ou gere o arquivo:** Projeto → Exportar → Android → *Exportar Projeto* (com "Exportar com depuração")
  → `build/floresta-perdida.apk` → copie para o celular e instale.

## O que observar (Fase 1)
- Joystick: aparece onde o polegar toca? A zona morta (15%) e a sensibilidade parecem boas?
- Câmera: a velocidade do arrasto (0,25°/pixel) está confortável? Inverter algum eixo?
- Botões: tamanho e posição alcançáveis com o polegar direito? Algum fica sob a câmera frontal?
- Overlay (canto superior esquerdo): anote **FPS**, **draw calls** e **RAM** depois de 5 minutos andando.
- Toque com 3 dedos esconde/mostra o overlay.

Envie esses números e impressões: eles calibram os valores em `data/config/` e `touch_controls.tscn`.

## O que observar (etapa 2.0 — amostra visual)
- O jogo abre direto na amostra (floresta de 128 m com lago). A montagem do mundo leva ~2,5 s no
  desktop e é síncrona: no celular a tela pode ficar parada alguns segundos ao abrir (a Fase 2 move
  isso para threads).
- Anote no overlay **FPS**, **draw calls** e **VRAM** em cada preset (Economia, Baixo, Médio, Alto),
  parado na clareira e olhando para o lago. A meta é 60 FPS no Médio. O botão **Qualidade ▸** no
  overlay troca o preset (e o salva); toque com 3 dedos esconde/mostra o overlay.
- O relógio do mundo avança: observe amanhecer, pôr do sol e noite (cores, névoa, escuridão).
- Vento nas folhas e na grama, aparência da água, aquecimento do aparelho após ~10 min.
- Personagem: animações de parado, andar, correr e pular combinam com o movimento?
