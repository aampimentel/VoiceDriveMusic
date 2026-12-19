# SPEC.md — VoiceDrive Music (iOS 18+)

> **Versão:** 1.0 (MVP)  
> **Plataforma:** iOS 18.0+ | Swift 5.9+ | SwiftUI | SwiftData | AppIntents | Speech | AVFAudio  
> **Status:** Implementado (pronto para build/teste em macOS / GitHub Actions)  

---

## 1. Visão Geral e Decisões de Arquitetura Fechadas

O **VoiceDrive Music** é um aplicativo iOS nativo **Siri-first** que atua como ponte de comandos de voz (`AppIntents` / `AppShortcutsProvider`) para o aplicativo **Amazon Music**, projetado para uso hands-free em **modo CarPlay** (via botão de voz do volante, `"E aí Siri"` ou `"Hey Siri"`), acompanhado de uma interface de alto contraste (**Driving Mode**) com `SiriTipView`, `ShortcutsLink` e grade de atalhos rápidos.

### 1.1 Premissas e Restrições Inegociáveis (Platform Constraints)
1. **Sem entitlement oficial do CarPlay (`com.apple.developer.carplay-audio`)**: A Apple não concede `com.apple.developer.carplay-audio` para apps ponte/launcher sem reprodução própria. O controle no carro em modo CarPlay é entregue por **voz via Siri (`AppIntents`)**, acionada pelo botão do volante ou `"E aí Siri"` / `"Hey Siri"`, que repassa o Universal Link ao aplicativo oficial **Amazon Music**. Assim que o Amazon Music toca, o app do Amazon Music no CarPlay e os botões do volante funcionam nativamente.
2. **Sem sequestro de mídia (`MPRemoteCommandCenter` / `MPMusicPlayerController`)**:
   - O VoiceDrive **não** instancia `MPMusicPlayerController` (exclusivo do Apple Music) nem registra comandos no `MPRemoteCommandCenter`.
   - Em repouso e no Modo Direção Siri-first, o VoiceDrive **não ativa** `AVAudioSession`. Assim, os botões físicos do volante (CarPlay / Bluetooth AVRCP: Play/Pause, Próxima, Anterior) continuam controlando o Amazon Music nativamente.
3. **Desbloqueio do iPhone no handoff de URL**:
   - O Driving Mode mantém a tela acesa via `UIApplication.shared.isIdleTimerDisabled = true` enquanto a tela estiver ativa em foreground (resetando para `false` ao sair de foreground).
   - Se o iPhone estiver bloqueado ao acionar a Siri no CarPlay, o iOS exigirá desbloqueio (Face ID / senha) quando `OpenURLIntent` abrir o Universal Link no Amazon Music — comportamento nativo aceito pelo produto.
4. **Pós-handoff**: Ao disparar um Universal Link, o Amazon Music assume o foreground; no CarPlay, o controle de reprodução segue nativamente no Amazon Music.
5. **Conformidade App Store (preparado desde o MVP)**:
   - Foco inicial em uso pessoal / TestFlight, mas sem uso indevido das marcas "CarPlay" ou "Amazon Music" no nome/ícone e com aviso claro de não-afiliação nas configurações.
   - Valor standalone claro (gerenciador de atalhos de voz, Share Extension, histórico recente, Driving Mode Siri-first de alto contraste e integração AppIntents).

### 1.2 Fluxos de Arquitetura Fechados

#### Fluxo A — Comando via Siri no CarPlay (Fluxo Principal, Handoff Direto)
```mermaid
flowchart LR
    A["Motorista (CarPlay / Volante / Hey Siri)"] --> B["VoiceDriveShortcuts (AppShortcutsProvider PT-BR & EN)"]
    B --> C["PlayAmazonMusicIntent (AppIntent, openAppWhenRun = false)"]
    C --> D["CommandParser (verbos, qualificadores e sufixos Amazon Music)"]
    D --> E["ShortcutMatcher (SwiftData via App Group)"]
    E --> F["AmazonMusicBridge + IntentCommandHandler (diálogo falado)"]
    F --> G["ProvidesDialog + OpenURLIntent(url) (OpensIntent do sistema)"]
    G --> H["Siri confirma em voz alta e iOS abre Universal Link no Amazon Music"]
```
- `VoiceDriveShortcuts` registra frases em PT-BR e EN **fora do domínio de Mídia** (sem `"Amazon Music"`, `"tocar"`, `"play"`, `"música"` ou `"music"`) e `shortTitle: "Pedir no VoiceDrive"` para evitar que o `INPlayMediaIntent` da Siri sequestre o comando para o app Amazon Music:
  - Pedidos livres (primeira frase sem parâmetros para o `SiriTipView` funcionar imediatamente): `"Pedir no \(.applicationName)"`, `"Chamar \(.applicationName)"`, `"Abrir som no \(.applicationName)"`, `"Ask \(.applicationName)"`, `"Launch \(.applicationName)"`.
  - Atalhos salvos (`\(\.$shortcut)`): `"Abrir \(\.$shortcut) no \(.applicationName)"`, `"Chamar \(\.$shortcut) no \(.applicationName)"`, `"Open \(\.$shortcut) in \(.applicationName)"`.
- `App/Info.plist` mantém `CFBundleDisplayName = "VoiceDrive Music"` e declara `INAlternativeAppNames` (`VoiceDrive`, `Voice Drive`) para que `\(.applicationName)` aceite `"VoiceDrive"` sem exigir a palavra `"Music"`.
- `VoiceDriveShortcuts.updateAppShortcutParameters()` é chamado na inicialização do app (`.task` em `RootView`), ao voltar para foreground (`scenePhase == .active`) e ao criar/excluir atalhos.
- `PlayAmazonMusicIntent` usa `openAppWhenRun = false` e retorna `some IntentResult & OpensIntent & ProvidesDialog`, falando `"Abrindo <alias> no Amazon Music."` (atalho salvo) ou `"Buscando <query> no Amazon Music."` (busca livre) enquanto encadeia o intent de sistema `OpenURLIntent(url)` (**iOS 18.0+**), entregando o Universal Link diretamente ao Amazon Music sem abrir o VoiceDrive Music em foreground (compatível com Siri no CarPlay).
- O comando executado é registrado no histórico (`RecentCommand`, `source = .siri`) no container compartilhado do App Group antes do handoff do Universal Link.

#### Fluxo B — Modo Direção Siri-First (Painel de Referência e Atalhos Rápidos)
- A tela `DrivingModeView` prioriza a Siri no CarPlay com `SiriTipView(intent: PlayAmazonMusicIntent())`, frases de exemplo em PT-BR/EN, `ShortcutsLink()`, grade de atalhos salvos/recentes (`ShortcutGridView`) e entrada simulada no modo de simulação — sem acionar `SFSpeechRecognizer` nem `AVAudioSession` em uso normal.
- Os serviços `SpeechRecognitionService` e `AudioSessionCoordinator` permanecem isolados e testados para compatibilidade do projeto.

#### Fluxo C — Cadastro de Playlists Pessoais (Share Extension & Colar Link)
```mermaid
flowchart LR
    A["App Amazon Music: Botão Compartilhar"] --> B["VoiceDrive Share Extension"]
    B --> C["ShareURLValidator (valida music.amazon.*)"]
    C --> D["Usuário define Apelido de Voz"]
    D --> E["Salva VoiceShortcut no SwiftData (App Group)"]
    E --> F["Disponível imediatamente no Driving Mode e na Siri"]
```

### 1.3 Injeção de Dependências e Testabilidade
Todos os efeitos colaterais de sistema são isolados atrás de protocolos Swift (`Sendable`):
- `URLOpening` (produção: `UIApplication.shared.open`; testes: `MockURLOpener`).
- `SpeechRecognizing` (produção: `SFSpeechRecognizer` + `AVAudioEngine`; testes: `MockSpeechRecognizer`).
- `AudioSessionManaging` (produção: `AVAudioSession.sharedInstance()`; testes: `MockAudioSessionManager`).
- `ShortcutRepositoryProtocol` (produção: `SwiftData` em App Group; testes: `SwiftData` em memória `isStoredInMemoryOnly: true`).

---

## 2. Contrato de Deep Links, Parsing de Voz e Fallback

### 2.1 Domínio Regional Configurável (`AmazonMusicRegion`)
Armazenado em `UserDefaults(suiteName: "group.com.voicedrivemusic.shared")`:
- `.br`: `https://music.amazon.com.br` (padrão inicial quando `Locale.current.region?.identifier == "BR"`)
- `.us`: `https://music.amazon.com` (padrão fallback para demais regiões)

### 2.2 Regras Determinísticas de Normalização (`CommandParser`)
Dado um texto bruto `rawInput: String`:
1. Aplicar `trimmingCharacters(in: .whitespacesAndNewlines)` e remover pontuação das extremidades.
2. Normalizar palavras para comparação via `folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: Locale(identifier: "pt_BR"))` e `lowercased()`.
3. Remover prefixos de comando (em ordem do mais longo para o mais curto, PT-BR e EN):
   - Verbos: `"quero ouvir"`, `"coloca para tocar"`, `"coloca pra tocar"`, `"tocar"`, `"toca"`, `"colocar"`, `"coloca"`, `"ouvir"`, `"abrir"`, `"abre"`, `"play"`, `"listen to"`, `"open"`.
   - Qualificadores opcionais (extraídos como `QueryHint` mas removidos do termo de busca): `"minha playlist"`, `"a playlist"`, `"playlist"`, `"o album"`, `"album"`, `"o artista"`, `"artista"`.
4. Remover sufixos opcionais de serviço no final da frase (matching insensível a maiúsculas/acentos em limite de palavra, do mais longo para o mais curto):
   - PT-BR: `"no amazon music"`, `"na amazon music"`, `"pelo amazon music"`, `"com amazon music"`.
   - EN: `"on amazon music"`, `"in amazon music"`, `"with amazon music"`, `"via amazon music"`.
5. Colapsar espaços múltiplos em um único espaço.
6. Se o resultado final for vazio (`""`) — incluindo comandos que contenham apenas verbo + sufixo de serviço (ex.: `"play on amazon music"`, `"tocar no amazon music"`) — retornar `.empty` para que a Siri pergunte o que tocar sem buscar por `"amazon music"`.

### 2.3 Ordem Determinística de Resolução (`ShortcutMatcher`)
1. **Match Exato**: `normalizedQuery == normalizedAlias` em `VoiceShortcut.voiceAlias` ou `VoiceShortcut.alternateAliases`.
2. **Match Aproximado (Fuzzy)**: distância de Levenshtein normalizada (`similarity >= 0.80`) ou correspondência por prefixo inequívoco quando houver apenas 1 candidato acima do limiar; em caso de empate, vence o atalho com `lastPlayedAt` mais recente.
3. **Fallback de Busca Aberta**: caso nenhum atalho salvo atinja o limiar, gera Universal Link de busca no catálogo geral do Amazon Music.

### 2.4 Tabela de Contrato: Padrão de Voz → URL Gerada → Fallback

| Cenário / Padrão de Voz | Entrada Normalizada | Tipo de Resolução | URL Gerada (Exemplo região `.br`) | Comportamento Esperado e Fallback |
| :--- | :--- | :--- | :--- | :--- |
| **Playlist pessoal salva** (`"Tocar treino pesado"`) | `"treino pesado"` | Match em `VoiceShortcut` | `https://music.amazon.com.br/user-playlists/<playlistId>` (URL canônica salva) | Abre diretamente a playlist no app Amazon Music. Se o app não estiver instalado, o Universal Link abre no Safari. |
| **Álbum/Artista salvo** (`"Coloca rock anos 80"`) | `"rock anos 80"` | Match em `VoiceShortcut` | `https://music.amazon.com.br/albums/<asin>` (ou `/artists/<asin>`) | Abre diretamente o destino exato no Amazon Music. Fallback para Safari se app ausente. |
| **Comando livre (artista/música)** (`"Tocar Legião Urbana"`) | `"legiao urbana"` | Busca no catálogo | `https://music.amazon.com.br/search/Legi%C3%A3o%20Urbana` (preserva acento no encoding UTF-8 da query limpa) | Abre a tela de resultados de busca no Amazon Music (1 toque do usuário no resultado). Fallback para Safari se app ausente. |
| **Comando livre com caracteres especiais** (`"Tocar AC/DC & Guns N' Roses"`) | `"ac/dc & guns n' roses"` | Busca no catálogo | `https://music.amazon.com.br/search/AC%2FDC%20%26%20Guns%20N%27%20Roses` | Percent-encoding rigoroso de segmento de path (`urlPathAllowed` excluindo `/`, `?`, `#`, `&`). |
| **Entrada vazia ou ruído** (`"tocar"`, `""`, `"   "`) | `""` | `.empty` | *(Nenhuma URL gerada)* | Não abre o Amazon Music. Em Driving Mode, desativa `AVAudioSession` com `.notifyOthersOnDeactivation` (retoma música atual) e exibe feedback visual/háptico. Na Siri, responde diálogo pedindo repetição. |
| **URL inválida na Share Extension / Colar** (`"https://youtube.com/..."`) | N/A | Rejeitado por `ShareURLValidator` | *(Nenhuma URL salva)* | Exibe erro inline determinístico: `"Link inválido. Compartilhe um link do Amazon Music (music.amazon.*)."` |

### 2.5 Sanitização de URLs Importadas (`ShareURLValidator`)
- **Aceita**: esquema `https` (promove `http` para `https`) com host que corresponda exatamente a `music.amazon.<tld>` (ex: `music.amazon.com`, `music.amazon.com.br`, `music.amazon.co.uk`, `music.amazon.de`, `music.amazon.es`, `music.amazon.fr`, `music.amazon.it`, `music.amazon.ca`, `music.amazon.co.jp`).
- **Sanitiza**: remove parâmetros de rastreamento (`ref`, `ref_`, `do`, `marketplaceId`, `musicTerritory`), preservando `path` e o parâmetro `trackAsin` (quando presente).
- **Rejeita**: qualquer outro host, URLs sem path útil (`/`), ou strings não parseáveis.

---

## 3. Estrutura de Diretórios e Responsabilidades

```text
VoiceDriveMusic/
├── SPEC.md
├── README.md
├── project.yml                           # Especificação determinística XcodeGen (.xcodeproj)
├── .github/workflows/ios-ci.yml          # Pipeline GitHub Actions (macOS + XcodeGen + XCTest + cobertura)
├── scripts/
│   ├── verify.sh                         # Geração XcodeGen, xcodebuild test e validação de cobertura >= 85%
│   └── verify_static.ps1                 # Auditoria estática multiplataforma (arquivos, XML/plist, APIs proibidas)
├── App/
│   ├── VoiceDriveMusicApp.swift          # Entry point SwiftUI, configura ModelContainer (App Group) e DI container
│   ├── AppEnvironment.swift              # Composition Root + modo de simulação (-VDSimulationMode)
│   └── Info.plist                        # Permissões de Microfone, Speech e orientações
├── Intents/
│   ├── VoiceDriveShortcuts.swift         # AppShortcutsProvider com frases em PT-BR e EN
│   ├── PlayAmazonMusicIntent.swift       # AppIntent (openAppWhenRun = false) -> OpenURLIntent (OpensIntent do sistema)
│   └── ShortcutAppEntity.swift           # AppEntity + EntityStringQuery para expor playlists salvas à Siri
├── Services/
│   ├── CommandParser.swift               # Normalização de texto, remoção de verbos/fillers e extração de QueryHint
│   ├── ShortcutMatcher.swift             # Resolução determinística (exato -> fuzzy Levenshtein >= 0.80 -> prefixo -> nil)
│   ├── AmazonMusicBridge.swift           # Montagem de Universal Links regionais, encoding e fallback de busca
│   ├── ShareURLValidator.swift           # Validação e sanitização de links music.amazon.*
│   ├── AudioSessionCoordinator.swift     # Ciclo de vida AVAudioSession (.record -> .notifyOthersOnDeactivation)
│   ├── SpeechRecognitionService.swift    # Wrapper SFSpeechRecognizer (on-device prioritário + silence timer 2.0s)
│   ├── ShortcutRepository.swift          # Abstração SwiftData (CRUD de VoiceShortcut e RecentCommand)
│   └── URLOpener.swift                   # URLOpening, SystemURLOpener, SimulatedURLOpener e SimulationLog
├── Views/
│   ├── RootView.swift                    # TabView principal + sincronização de AppShortcuts ao ativar cena
│   ├── DrivingMode/
│   │   ├── DrivingModeView.swift         # Tela principal automotiva (alto contraste, idle timer, botão gigante voz)
│   │   ├── DrivingModeViewModel.swift    # Estado de escuta, transcrição ao vivo, disparo de URL e histórico
│   │   ├── VoiceButtonView.swift         # Botão de microfone >= 120pt com estado visual (idle/listening/busy)
│   │   └── ShortcutGridView.swift        # Grade de atalhos grandes (>= 80pt altura) + histórico recente
│   ├── Shortcuts/
│   │   ├── ShortcutListView.swift        # Gerenciamento (criar/editar/excluir) de playlists e apelidos
│   │   └── AddShortcutSheet.swift        # Formulário com PasteButton e sinalização de link na área de transferência
│   └── Settings/
│       ├── SettingsView.swift            # Seletor de região (.com / .com.br), modo de simulação e aviso legal
│       └── DiagnosticsView.swift         # Status de permissões, dry-run do bridge e log de links simulados
├── Models/
│   ├── AppGroup.swift                    # Identificador e helpers de container/UserDefaults do App Group
│   ├── VoiceShortcut.swift               # @Model SwiftData: id, title, voiceAlias, alternateAliases, canonicalURL, kind, lastPlayedAt
│   ├── RecentCommand.swift               # @Model SwiftData: id, rawTranscript, resolvedURL, matchedShortcutID, executedAt, source
│   ├── AmazonMusicRegion.swift           # Enum de domínios regionais + persistência em App Group UserDefaults
│   └── ParsedCommand.swift               # Value types: ParsedCommand, QueryHint, ShortcutCandidate, BridgeResolution
├── ShareExtension/
│   ├── ShareViewController.swift         # Recebe NSItemProvider (URL/texto) do Amazon Music e hospeda SwiftUI
│   ├── ShareExtensionModel.swift         # Ingestão de itens compartilhados, sugestão de título/apelido e persistência
│   ├── ShareExtensionView.swift          # UI SwiftUI compacta para nomear o apelido de voz e confirmar
│   └── Info.plist                        # NSExtensionActivationRule para URLs/texto
├── Resources/
│   ├── VoiceDriveMusic.entitlements      # App Group do app principal
│   └── ShareExtension.entitlements       # App Group da Share Extension
└── Tests/
    ├── Mocks/
    │   ├── MockURLOpener.swift
    │   ├── MockSpeechRecognizer.swift
    │   ├── MockAudioSessionManager.swift
    │   └── TestSupport.swift
    ├── CommandParserTests.swift
    ├── ShortcutMatcherTests.swift
    ├── AmazonMusicBridgeTests.swift
    ├── ShareURLValidatorTests.swift
    ├── AudioSessionCoordinatorTests.swift
    ├── PlayAmazonMusicIntentTests.swift
    ├── DrivingModeViewModelTests.swift
    └── ShortcutRepositoryAndShareTests.swift
```

---

## 4. Requisitos de Configuração

### 4.1 Targets e Bundle Identifiers
| Target | Tipo | Bundle Identifier | Deployment Target |
| :--- | :--- | :--- | :--- |
| `VoiceDriveMusic` | iOS App | `com.voicedrivemusic.app` | iOS 18.0 |
| `VoiceDriveMusicShareExtension` | App Extension (Share) | `com.voicedrivemusic.app.ShareExtension` | iOS 18.0 |
| `VoiceDriveMusicTests` | Unit Test Bundle | `com.voicedrivemusic.app.tests` | iOS 18.0 |

### 4.2 Entitlements
- **App Principal (`VoiceDriveMusic.entitlements`)**:
  ```xml
  <key>com.apple.security.application-groups</key>
  <array>
      <string>group.com.voicedrivemusic.shared</string>
  </array>
  ```
- **Share Extension (`ShareExtension.entitlements`)**:
  - Mesmo App Group: `group.com.voicedrivemusic.shared`.
- **Proibição explícita**: Não incluir `com.apple.developer.carplay-audio` nem `UIBackgroundModes` de `audio` (evita rejeição na App Store e garante que o app não dispute sessão de áudio em background).

### 4.3 Chaves Obrigatórias de `Info.plist`
- **App Principal (`App/Info.plist`)**:
  - `INAlternativeAppNames`: `[ { INAlternativeAppName: "VoiceDrive" }, { INAlternativeAppName: "Voice Drive" } ]` *(permite acionar `\(.applicationName)` na Siri sem dizer `"Music"`).*
  - `NSMicrophoneUsageDescription`: `"O VoiceDrive Music usa o microfone do iPhone para ouvir seus comandos de voz no Modo Direção."`
  - `NSSpeechRecognitionUsageDescription`: `"O VoiceDrive Music converte sua voz em texto para abrir playlists e buscas no Amazon Music."`
  - `UISupportedInterfaceOrientations`: `Portrait`, `LandscapeLeft`, `LandscapeRight`.
  - `LSApplicationQueriesSchemes`: `["amznmp3"]` *(opcional, apenas para diagnóstico em Configurações; o fluxo principal usa Universal Links)*.
- **Share Extension (`ShareExtension/Info.plist`)**:
  - `NSExtensionPointIdentifier`: `com.apple.share-services`
  - `NSExtensionActivationRule`:
    - `NSExtensionActivationSupportsWebURLWithMaxCount = 1`
    - `NSExtensionActivationSupportsText = true` *(o Amazon Music frequentemente compartilha texto + URL juntos no Share Sheet)*.

### 4.4 Especificação Estrita de `AVAudioSession`
| Estado do App | Ação no `AVAudioSession` | Category | Mode | Options | Motivo Técnico |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Repouso / Driving Mode ocioso** | Nenhuma (não ativar) | — | — | — | Mantém o Amazon Music como dono da sessão `Now Playing` e preserva botões do volante (AVRCP). |
| **Escuta ativa (`SFSpeechRecognizer`)** | `setCategory` + `setActive(true)` | `.record` | `.measurement` | `[]` *(sem `.allowBluetooth`)* | Pausa o Amazon Music com áudio limpo e força uso do microfone do iPhone, evitando troca A2DP → HFP no som do carro. |
| **Fim da escuta / Cancelamento / Erro** | `setActive(false, options: .notifyOthersOnDeactivation)` | — | — | `.notifyOthersOnDeactivation` | Sinaliza ao iOS para o Amazon Music retomar a reprodução caso nenhuma nova URL seja aberta. |

---

## 5. Plano de Testes Unitários (`XCTest`) e Definition of Done (DoD)

### 5.1 Suíte de Testes Unitários (`VoiceDriveMusicTests`)

| Arquivo de Teste | Casos Obrigatórios Verificados |
| :--- | :--- |
| `CommandParserTests` | Remoção de verbos/prefixos PT-BR e EN (`"Tocar Legião Urbana"` → `"Legião Urbana"`), preservação de acentos para busca vs. folding para matching, extração de `QueryHint` (`"minha playlist treino"` → `.playlist` + `"treino"`), entradas vazias/espaços retornando `.empty`. |
| `ShortcutMatcherTests` | Match exato (case/accent-insensitive), match em `alternateAliases`, match fuzzy acima do limiar (`>= 0.80`), rejeição abaixo do limiar (`< 0.80`), desempate determinístico por `lastPlayedAt` mais recente. |
| `AmazonMusicBridgeTests` | Resolução para URL canônica de atalho salvo, fallback para `https://music.amazon.com.br/search/<encoded>` e `.com`, encoding correto de `/`, `&`, `?`, `#`, acentos e emojis, retorno de erro tipado para comando `.empty`. |
| `ShareURLValidatorTests` | Aceite de `music.amazon.com`, `music.amazon.com.br` e demais domínios válidos; remoção de parâmetros de tracking (`ref`, `do`); preservação de `trackAsin`; extração de URL embutida em texto compartilhado; rejeição de domínios externos (Spotify, YouTube, etc.). |
| `AudioSessionCoordinatorTests` | Verifica via `MockAudioSessionManager` que `activateForRecording()` configura exatamente `.record`, `.measurement`, `options: []` e `setActive(true)`; verifica que `deactivateAndNotifyOthers()` chama `setActive(false, options: .notifyOthersOnDeactivation)`; garante que estado ocioso nunca ativa sessão. |
| `PlayAmazonMusicIntentTests` | Execução do intent com atalho existente resolve URL canônica, encadeia `OpenURLIntent` (com `openAppWhenRun = false`) e persiste `RecentCommand` (source `.siri`); execução com termo livre retorna URL de busca; entrada vazia lança erro amigável sem abrir URL. |
| `DrivingModeViewModelTests` | Ciclo completo de escuta via `MockSpeechRecognizer` + `MockURLOpener` + `MockAudioSessionManager`: iniciar escuta ativa `.record`, transcrição final desativa áudio e chama `URLOpener.open(url)`, cancelamento desativa áudio com `.notifyOthersOnDeactivation` e **não** chama `URLOpener`. |
| `ShortcutRepositoryAndShareTests` | CRUD SwiftData em memória, rejeição de apelidos duplicados/vazios, poda de histórico (> 50), `ModeAwareURLOpener`/`SimulationLog`, fluxo completo do `ShareExtensionModel` e configuração do `AppEnvironment`. |

### 5.2 Verificação Automatizada via CLI (`xcodebuild`)
Todos os testes unitários devem executar de forma determinística no Simulador iOS via CLI:

```bash
xcodebuild test \
  -scheme VoiceDriveMusic \
  -destination 'platform=iOS Simulator,name=iPhone 15,OS=latest' \
  -enableCodeCoverage YES \
  -resultBundlePath ./build/TestResults.xcresult
```

### 5.3 Critérios Objetivos de Aceitação (Definition of Done)

#### A. Critérios Automatizados (Verificáveis via CLI / Simulador)
- [ ] **Build limpo**: `xcodebuild build` para `VoiceDriveMusic` e `VoiceDriveMusicShareExtension` conclui com `exit code 0` e **0 erros**.
- [ ] **100% dos testes passando**: `xcodebuild test` (via `./scripts/verify.sh`) executa todas as 8 suítes de `VoiceDriveMusicTests` com `0 failures` e `0 skipped`.
- [ ] **Cobertura mínima**: cobertura de linhas `>= 85%` na lógica de `Services/`, `Models/` e `Intents/` (excluindo apenas o adaptador de hardware de áudio `SpeechRecognitionService.swift`, validado em dispositivo físico) verificada via `xcrun xccov view --report ./build/TestResults.xcresult`.
- [ ] **Ausência de APIs proibidas**: verificação estática (grep/CI) confirma zero referências a `MPRemoteCommandCenter`, `MPMusicPlayerController` e `com.apple.developer.carplay-audio` no codebase.

#### B. Critérios de Validação em Dispositivo Físico (iPhone com Amazon Music instalado)
- [ ] **Siri Handoff**: com o iPhone desbloqueado, comando de voz da Siri aciona `PlayAmazonMusicIntent` e abre o Amazon Music diretamente (sem abrir a UI do VoiceDrive).
- [ ] **Share Extension**: no app Amazon Music, compartilhar uma playlist pessoal → escolher "VoiceDrive Music" → salvar apelido → atalho aparece imediatamente no Driving Mode e responde na Siri.
- [ ] **Ciclo de Áudio Automotivo**: com música tocando no Amazon Music via Bluetooth do carro, abrir Driving Mode não interrompe o áudio e os botões do volante (Próxima/Play/Pause) continuam funcionando; tocar no botão de voz pausa o Amazon Music sem trocar o carro para perfil de ligação HFP; cancelar a escuta retoma o Amazon Music.
- [ ] **Idle Timer**: tela permanece acesa no Driving Mode por > 5 minutos sem toque e volta ao comportamento normal ao minimizar o app.
