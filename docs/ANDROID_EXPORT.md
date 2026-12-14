# Gerar o APK e testar no celular (POCO F6)

O contêiner de desenvolvimento não tem Android SDK, então o APK é gerado **no seu computador**.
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
