# Checklist de teste no carro com CarPlay e Siri (VoiceDrive Music)

Antes de sair de casa, com o iPhone (iOS 18+) instalado via Sideloadly / Xcode:

1. **Abra o app uma vez:** abra o **VoiceDrive Music** para sincronizar os App Shortcuts da Siri automaticamente. Na aba **Direção**, confira o cartão **Voz pela Siri no CarPlay** (`SiriTipView` e botão **Atalhos** / `ShortcutsLink`).
2. **Confira o atalho no app Atalhos (`ShortcutsLink`):** toque no link **Atalhos** dentro do cartão da Siri no Modo Direção e verifique que o atalho **“Pedir no VoiceDrive”** aparece registrado para o **VoiceDrive Music**.
3. **Cadastre 1 atalho:** aba **Atalhos** › `+` › cole o link de uma playlist sua do Amazon Music › defina o apelido de voz (ex.: `"treino"`).
4. **Teste o diagnóstico (sem abrir o Amazon Music):** aba **Ajustes** › **Diagnóstico** › em *Testar resolução*, digite `"Tocar treino no Amazon Music"` e `"Play Coldplay on Amazon Music"`. Confirme que o termo sai limpo (sem `"Amazon Music"`), o diálogo da Siri aparece (`"Abrindo treino no Amazon Music."` / `"Buscando Coldplay no Amazon Music."`) e a URL está correta.
5. **Teste a Siri em casa (iPhone desbloqueado):**
   - Busca livre (PT-BR): `"E aí Siri, pedir no VoiceDrive"` (ou `"E aí Siri, chamar VoiceDrive"` / `"E aí Siri, abrir som no VoiceDrive"`) → quando a Siri perguntar *"O que você quer ouvir no Amazon Music?"*, diga `"Legião Urbana"`.
   - Atalho salvo (PT-BR): `"E aí Siri, abrir treino no VoiceDrive"` (ou `"E aí Siri, chamar treino no VoiceDrive"`).
   - Inglês (EN): `"Hey Siri, ask VoiceDrive"` (ou `"Hey Siri, launch VoiceDrive"`) → responda `"Coldplay"`, ou `"Hey Siri, open treino in VoiceDrive"`.
   - **Importante:** não diga `"tocar"`, `"play"` nem `"Amazon Music"` na frase inicial para a Siri — essas palavras fazem o domínio nativo de Mídia do iOS sequestrar o comando e rotear direto para o app Amazon Music (que responde que não pode fazer isso nesta região). O `App/Info.plist` define `INAlternativeAppNames` (`VoiceDrive`, `Voice Drive`) para permitir chamar o app sem dizer `"Music"`.
   - Confirme que a Siri fala a confirmação em voz alta e abre o **Amazon Music** no destino certo.

No carro (CarPlay conectado, iPhone desbloqueado):

6. **Acionamento pelo volante / Siri:** pressione o botão de voz do volante (ou diga `"E aí Siri"` / `"Hey Siri"`) e use uma das frases acima (`"pedir no VoiceDrive"`, `"abrir treino no VoiceDrive"`, `"ask VoiceDrive"`).
7. **Confirmação sem olhar a tela:** confirme que a Siri lê o diálogo (`"Abrindo <atalho> no Amazon Music."` ou `"Buscando <termo> no Amazon Music."`) e entrega o link ao Amazon Music.
8. **Reprodução nativa no CarPlay:** assim que o Amazon Music iniciar a música, confirme que o app do Amazon Music no CarPlay e os botões físicos do volante (Play/Pause, Próxima, Anterior) controlam a reprodução normalmente.
9. **Tela no Modo Direção (opcional):** se deixar o app aberto no suporte, confirme que a tela permanece acesa e que tocar em um atalho da grade abre o Amazon Music sem interromper os controles do volante.

## Observações da plataforma iOS / CarPlay

- **Sem entitlement de áudio do CarPlay:** a Apple não concede interface CarPlay dedicada para apps ponte sem reprodução própria; por isso o VoiceDrive Music opera via **Siri (`AppIntents`)** no CarPlay usando `OpenURLIntent` do sistema (iOS 18+, sem nunca abrir o VoiceDrive Music em foreground) e entrega a reprodução diretamente ao app oficial do Amazon Music.
- **Desbloqueio do iPhone:** ao abrir um Universal Link do Amazon Music via Siri, o iOS exige o iPhone desbloqueado.
- **Apple ID gratuito (Sideloadly):** assinatura válida por 7 dias e Share Extension indisponível (use o botão colar link na aba Atalhos).

Se algo falhar, anote o passo e a mensagem exibida. Em **Ajustes › Diagnóstico** há o teste de resolução de comandos com prévia do diálogo da Siri e da URL.
