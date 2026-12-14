# VoiceDrive Music (iOS 17+)

Ponte nativa de comandos de voz (Siri + `SFSpeechRecognizer` no Modo Direção) para o aplicativo **Amazon Music**, projetada para uso automotivo com o iPhone desbloqueado no suporte do painel.

Consulte a especificação técnica completa em [SPEC.md](SPEC.md).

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
   - Siri hands-free (`"E aí Siri, tocar <atalho> no VoiceDrive Music"`).
   - Share Extension diretamente pelo botão *Compartilhar* do Amazon Music.
   - Ciclo `AVAudioSession` (`.record` / `.measurement` sem `.allowBluetooth` → `.notifyOthersOnDeactivation`) preservando os botões do volante Bluetooth (AVRCP).

## Modo de Simulação e Diagnóstico

- No Simulador iOS (ou passando o launch argument `-VDSimulationMode`, ou ativando em **Ajustes › Desenvolvimento › Modo de simulação**), os Universal Links são registrados em **Ajustes › Diagnóstico** em vez de sair do app, e o **Modo Direção** exibe um campo de comando simulado.
