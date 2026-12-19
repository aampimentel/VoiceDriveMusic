$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

Write-Host "==> [1/6] Verificando arquivos obrigatórios do projeto..."
$requiredFiles = @(
    'SPEC.md',
    'project.yml',
    '.github/workflows/ios-ci.yml',
    'scripts/verify.sh',
    'App/VoiceDriveMusicApp.swift',
    'App/AppEnvironment.swift',
    'App/Info.plist',
    'Intents/VoiceDriveShortcuts.swift',
    'Intents/PlayAmazonMusicIntent.swift',
    'Intents/ShortcutAppEntity.swift',
    'Services/CommandParser.swift',
    'Services/ShortcutMatcher.swift',
    'Services/AmazonMusicBridge.swift',
    'Services/ShareURLValidator.swift',
    'Services/AudioSessionCoordinator.swift',
    'Services/SpeechRecognitionService.swift',
    'Services/ShortcutRepository.swift',
    'Services/URLOpener.swift',
    'Views/RootView.swift',
    'Views/DrivingMode/DrivingModeView.swift',
    'Views/DrivingMode/DrivingModeViewModel.swift',
    'Views/DrivingMode/VoiceButtonView.swift',
    'Views/DrivingMode/ShortcutGridView.swift',
    'Views/Shortcuts/ShortcutListView.swift',
    'Views/Shortcuts/AddShortcutSheet.swift',
    'Views/Settings/SettingsView.swift',
    'Views/Settings/DiagnosticsView.swift',
    'Models/AppGroup.swift',
    'Models/VoiceShortcut.swift',
    'Models/RecentCommand.swift',
    'Models/AmazonMusicRegion.swift',
    'Models/ParsedCommand.swift',
    'ShareExtension/ShareViewController.swift',
    'ShareExtension/ShareExtensionView.swift',
    'ShareExtension/ShareExtensionModel.swift',
    'ShareExtension/Info.plist',
    'Resources/VoiceDriveMusic.entitlements',
    'Resources/ShareExtension.entitlements',
    'Tests/Mocks/MockURLOpener.swift',
    'Tests/Mocks/MockSpeechRecognizer.swift',
    'Tests/Mocks/MockAudioSessionManager.swift',
    'Tests/Mocks/TestSupport.swift',
    'Tests/CommandParserTests.swift',
    'Tests/ShortcutMatcherTests.swift',
    'Tests/AmazonMusicBridgeTests.swift',
    'Tests/ShareURLValidatorTests.swift',
    'Tests/AudioSessionCoordinatorTests.swift',
    'Tests/PlayAmazonMusicIntentTests.swift',
    'Tests/DrivingModeViewModelTests.swift',
    'Tests/ShortcutRepositoryAndShareTests.swift'
)

foreach ($rel in $requiredFiles) {
    $full = Join-Path $root $rel
    if (-not (Test-Path $full)) {
        throw "Arquivo ausente: $rel"
    }
}
Write-Host "OK: todos os $($requiredFiles.Count) arquivos presentes."

Write-Host "==> [2/6] Validando XML de Info.plist e Entitlements..."
$xmlFiles = @(
    'App/Info.plist',
    'ShareExtension/Info.plist',
    'Resources/VoiceDriveMusic.entitlements',
    'Resources/ShareExtension.entitlements'
)
foreach ($rel in $xmlFiles) {
    $content = Get-Content -Raw (Join-Path $root $rel)
    $xml = New-Object System.Xml.XmlDocument
    $xml.XmlResolver = $null
    $xml.LoadXml($content)
}
Write-Host "OK: todos os arquivos XML/plist são válidos."

Write-Host "==> [3/6] Verificando ausência de APIs/entitlements proibidos..."
$forbidden = @('MPRemoteCommandCenter', 'MPMusicPlayerController', 'com.apple.developer.carplay-audio')
$codeFiles = Get-ChildItem -Path $root -Recurse -File -Include *.swift,*.plist,*.entitlements,*.yml
foreach ($file in $codeFiles) {
    $text = Get-Content -Raw $file.FullName
    foreach ($term in $forbidden) {
        if ($text.Contains($term)) {
            throw "Termo proibido '$term' encontrado em $($file.FullName)"
        }
    }
}
Write-Host "OK: zero referências proibidas."

Write-Host "==> [4/6] Verificando isolamento APPLICATION_EXTENSION_API_ONLY da Share Extension..."
$extSources = @(
    'ShareExtension/ShareViewController.swift',
    'ShareExtension/ShareExtensionView.swift',
    'ShareExtension/ShareExtensionModel.swift',
    'Models/AppGroup.swift',
    'Models/ParsedCommand.swift',
    'Models/VoiceShortcut.swift',
    'Models/RecentCommand.swift',
    'Services/CommandParser.swift',
    'Services/ShareURLValidator.swift',
    'Services/ShortcutRepository.swift'
)
foreach ($rel in $extSources) {
    $text = Get-Content -Raw (Join-Path $root $rel)
    if ($text.Contains('UIApplication.shared')) {
        throw "UIApplication.shared proibido em App Extension encontrado em $rel"
    }
}
Write-Host "OK: Share Extension 100% livre de UIApplication.shared."

Write-Host "==> [5/6] Verificando compatibilidade CarPlay Siri (nenhum intent com openAppWhenRun = true)..."
$intentFiles = Get-ChildItem -Path (Join-Path $root 'Intents') -Recurse -File -Filter *.swift
foreach ($file in $intentFiles) {
    $text = Get-Content -Raw $file.FullName
    if ($text -match 'openAppWhenRun[^\r\n]*=\s*true') {
        throw "openAppWhenRun = true proibido em Intents/ (incompatível com CarPlay Siri): $($file.FullName)"
    }
}
Write-Host "OK: nenhum AppIntent em Intents/ abre o app em foreground."

Write-Host "==> [6/6] Verificando ausência de gatilhos de sequestro da Siri em Intents/VoiceDriveShortcuts.swift..."
$shortcutsPath = Join-Path $root 'Intents/VoiceDriveShortcuts.swift'
$shortcutsText = Get-Content -Raw $shortcutsPath
$phrasesMatch = [regex]::Match($shortcutsText, 'phrases\s*:\s*\[(?<body>.*?)\]', [System.Text.RegularExpressions.RegexOptions]::Singleline)
$shortTitleMatch = [regex]::Match($shortcutsText, 'shortTitle\s*:\s*"(?<title>[^"]*)"')
if (-not $phrasesMatch.Success -or -not $shortTitleMatch.Success) {
    throw "Não foi possível localizar phrases ou shortTitle em Intents/VoiceDriveShortcuts.swift"
}
$checkedLiterals = $phrasesMatch.Groups['body'].Value + "`n" + $shortTitleMatch.Groups['title'].Value
$hijackPatterns = @(
    @{ Name = 'Amazon Music'; Regex = 'amazon\s+music' },
    @{ Name = 'Tocar'; Regex = '\btocar\b' },
    @{ Name = 'Play'; Regex = '\bplay\b' },
    @{ Name = 'música'; Regex = 'm[uú]sica' },
    @{ Name = 'music'; Regex = '\bmusic\b' }
)
foreach ($rule in $hijackPatterns) {
    if ([regex]::IsMatch($checkedLiterals, $rule.Regex, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)) {
        throw "Gatilho de sequestro da Siri ('$($rule.Name)') encontrado em phrases/shortTitle de Intents/VoiceDriveShortcuts.swift"
    }
}
Write-Host "OK: VoiceDriveShortcuts.swift livre de gatilhos de sequestro da Siri."
