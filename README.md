# VoiceDrive Music (iOS 18+)

Ponte nativa de comandos de voz **Siri-first** (`AppIntents` / `AppShortcutsProvider`) para o aplicativo **Amazon Music**, projetada para uso hands-free no carro em **modo CarPlay** (via botão de voz do volante, `"E aí Siri"` ou `"Hey Siri"`).

Consulte a especificação técnica completa em [SPEC.md](SPEC.md).

## Fluxo Siri no CarPlay

No carro com CarPlay conectado, acione a Siri pelo botão de voz do volante ou diga `"E aí Siri"` / `"Hey Siri"`:

- **Pedidos livres (a Siri pergunta o que ouvir no Amazon Music):**
  - `"E aí Siri, pedir no VoiceDrive"`
  - `"E aí Siri, chamar VoiceDrive"`
  - `"E aí Siri, abrir som no VoiceDrive"`
  - `"Hey Siri, ask VoiceDrive"`
  - `"Hey Siri, launch VoiceDrive"`
- **Atalhos salvos (playlists/álbuns/artistas):**
  - `"E aí Siri, abrir <atalho> no VoiceDrive"`
  - `"E aí Siri, chamar <atalho> no VoiceDrive"`
  - `"Hey Siri, open <shortcut> in VoiceDrive"`

> **Por que não dizer `"tocar"`, `"play"` ou `"Amazon Music"` na frase inicial?** O domínio nativo de Mídia da Siri (`INPlayMediaIntent`) intercepta verbos de reprodução (`"tocar"`, `"play"`, `"música"`) e o nome `"Amazon Music"`, desviando o comando direto para o app Amazon Music antes do VoiceDrive executar. Por isso, `VoiceDriveShortcuts` usa verbos fora do domínio de mídia e `App/Info.plist` declara `INAlternativeAppNames` (`VoiceDrive`, `Voice Drive`) para responder sem precisar dizer `"Music"`.

### Comportamento da plataforma iOS no CarPlay

- **Sem entitlement CarPlay (`com.apple.developer.carplay-audio`)**: a Apple não concede esse entitlement para apps ponte/launcher sem reprodução de áudio própria. Por isso, o controle no carro ocorre via **Siri (`AppIntents`)**, com `PlayAmazonMusicIntent` (`openAppWhenRun = false`) encadeando o `OpenURLIntent` do sistema (iOS 18+): a Siri confirma em voz alta e repassa o Universal Link diretamente ao app oficial **Amazon Music** sem abrir o VoiceDrive Music em foreground.
- **Desbloqueio no handoff**: quando a Siri abre um Universal Link no Amazon Music, o iOS exige que o iPhone esteja desbloqueado.
- **Controles nativos do CarPlay**: assim que o Amazon Music inicia a reprodução, o app oficial do Amazon Music no CarPlay e os botões do volante (Play/Pause, Próxima, Anterior) funcionam nativamente.

## Como gerar o projeto e rodar os testes (macOS / CI)

1. Instale o [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).
2. Execute o script completo de build, testes e cobertura:
   ```bash
   chmod +x ./scripts/verify.sh
   ./scripts/verify.sh
   ```
   Ou gere apenas o `.xcodeproj` para abrir no Xcode:
   ```bash
   xcodegen generate
   open VoiceDriveMusic.xcodeproj
   ```

## Teste em iPhone físico / TestFlight

1. Em `VoiceDriveMusic.xcodeproj`, selecione seu **Team** nas abas *Signing & Capabilities* dos targets `VoiceDriveMusic` e `VoiceDriveMusicShareExtension`.
2. Ajuste o App Group (`group.com.voicedrivemusic.shared`) caso utilize um prefixo próprio no Apple Developer Portal (atualizando `Models/AppGroup.swift` e `Resources/*.entitlements`).
3. Instale no iPhone com o app **Amazon Music** presente para validar:
   - Siri hands-free no CarPlay (`"E aí Siri, pedir no VoiceDrive"`, `"E aí Siri, abrir treino no VoiceDrive"` ou `"Hey Siri, ask VoiceDrive"`).
   - Confirmação falada pela Siri (`"Abrindo <atalho> no Amazon Music."` / `"Buscando <termo> no Amazon Music."`).
   - Share Extension diretamente pelo botão *Compartilhar* do Amazon Music.

## Modo de Simulação e Diagnóstico

- No Simulador iOS (ou passando o launch argument `-VDSimulationMode`, ou ativando em **Ajustes › Desenvolvimento › Modo de simulação**), os Universal Links são registrados em **Ajustes › Diagnóstico** em vez de sair do app, e o **Modo Direção** exibe um campo de comando simulado.
- Em **Ajustes › Diagnóstico › Testar resolução (sem abrir)** é possível validar o termo normalizado, o diálogo falado da Siri e a URL gerada.
