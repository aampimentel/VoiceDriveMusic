# Checklist de teste no carro com CarPlay e Siri (VoiceDrive Music)

Antes de sair de casa, com o iPhone (iOS 18+) instalado via Sideloadly / Xcode:

1. **Abra o app uma vez:** abra o **VoiceDrive Music** para sincronizar os App Shortcuts da Siri automaticamente. Na aba **Direção**, confira o cartão **Voz pela Siri no CarPlay** (`SiriTipView` e link para o app Atalhos).
2. **Cadastre 1 atalho:** aba **Atalhos** › `+` › cole o link de uma playlist sua do Amazon Music › defina o apelido de voz (ex.: `"treino"`).
3. **Teste o diagnóstico (sem abrir o Amazon Music):** aba **Ajustes** › **Diagnóstico** › em *Testar resolução*, digite `"Tocar treino no Amazon Music"` e `"Play Coldplay on Amazon Music"`. Confirme que o termo sai limpo (sem `"Amazon Music"`), o diálogo da Siri aparece (`"Abrindo treino no Amazon Music."` / `"Buscando Coldplay no Amazon Music."`) e a URL está correta.
4. **Teste a Siri em casa (iPhone desbloqueado):**
   - Atalho salvo (PT-BR): `"E aí Siri, tocar treino no Amazon Music com VoiceDrive Music"` (ou `"E aí Siri, tocar treino no VoiceDrive Music"`).
   - Busca livre (PT-BR): `"E aí Siri, tocar no Amazon Music com VoiceDrive Music"` → quando a Siri perguntar *"O que você quer ouvir no Amazon Music?"*, diga `"Legião Urbana"`.
   - Inglês (EN): `"Hey Siri, play treino on Amazon Music with VoiceDrive Music"` ou `"Hey Siri, play on Amazon Music with VoiceDrive Music"` → responda `"Coldplay"`.
   - Confirme que a Siri fala a confirmação em voz alta e abre o **Amazon Music** no destino certo.

No carro (CarPlay conectado, iPhone desbloqueado):

5. **Acionamento pelo volante / Siri:** pressione o botão de voz do volante (ou diga `"E aí Siri"` / `"Hey Siri"`) e use uma das frases acima para abrir uma playlist salva ou buscar um artista.
6. **Confirmação sem olhar a tela:** confirme que a Siri lê o diálogo (`"Abrindo <atalho> no Amazon Music."` ou `"Buscando <termo> no Amazon Music."`) e entrega o link ao Amazon Music.
7. **Reprodução nativa no CarPlay:** assim que o Amazon Music iniciar a música, confirme que o app do Amazon Music no CarPlay e os botões físicos do volante (Play/Pause, Próxima, Anterior) controlam a reprodução normalmente.
8. **Tela no Modo Direção (opcional):** se deixar o app aberto no suporte, confirme que a tela permanece acesa e que tocar em um atalho da grade abre o Amazon Music sem interromper os controles do volante.

## Observações da plataforma iOS / CarPlay

- **Sem entitlement de áudio do CarPlay:** a Apple não concede interface CarPlay dedicada para apps ponte sem reprodução própria; por isso o VoiceDrive Music opera via **Siri (`AppIntents`)** no CarPlay usando `OpenURLIntent` do sistema (iOS 18+, sem nunca abrir o VoiceDrive Music em foreground) e entrega a reprodução diretamente ao app oficial do Amazon Music.
- **Desbloqueio do iPhone:** ao abrir um Universal Link do Amazon Music via Siri, o iOS exige o iPhone desbloqueado.
- **Apple ID gratuito (Sideloadly):** assinatura válida por 7 dias e Share Extension indisponível (use o botão colar link na aba Atalhos).

Se algo falhar, anote o passo e a mensagem exibida. Em **Ajustes › Diagnóstico** há o teste de resolução de comandos com prévia do diálogo da Siri e da URL.
