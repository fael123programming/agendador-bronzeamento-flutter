# Fabi Bronze

Aplicativo Flutter de gestão de macas, clientes, histórico e receita. A interface usa Material 3 em português do Brasil e acompanha o tema do celular.

## Temporizadores

- A duração informada é de **cada virada**. O preço é o do bronze completo.
- O início de uma virada grava o prazo no SQLite e agenda um alerta local. A tela mostra o tempo restante a partir desse prazo. Suspender o Flutter não paralisa o relógio.
- O alerta mostra o número da maca, sem nome, foto ou observações da cliente. Toque em **Próxima virada** para começar a seguinte ou em **Salvar bronze** para registrar a última. Tocar no corpo do aviso abre o app sem avançar a sessão.
- O botão de avanço no cartão permite encerrar uma virada antecipadamente. **Cancelar maca** descarta a sessão. As duas opções pedem confirmação.
- O tempo nos relatórios é o previsto. Ele soma a duração configurada de todas as viradas e desconsidera os intervalos de espera.

No Android, habilite as notificações com som e o acesso a **Alarmes e lembretes**. O app usa [alarmes exatos do Android](https://developer.android.com/develop/background-work/services/alarms) e pode aparecer no indicador de próximo alarme do sistema. No iOS, autorize alertas e sons. Confira o volume e as regras de Foco ou Não Perturbe do aparelho. Depois de alterar permissões, abra **Ajustes → Alertas das macas** para conferir e reagendar.

Bloquear a tela é compatível com as sessões em andamento. Forçar a parada do app, retirar permissões, desligar o aparelho ou mudar a hora do sistema pode impedir ou deslocar um aviso. Os prazos usam o relógio do dispositivo. O app restaura as sessões do banco ao abrir e aguarda confirmação nas viradas vencidas.

## Dados locais

A migração da versão 1 para a 2 cria a tabela de sessões ativas e recalcula a quantidade de bronzes por cliente. Importação e exportação incluem cadastros, fotos, observações, histórico e valores padrão. Os temporizadores em curso ficam no aparelho de origem. A importação substitui os dados locais em uma transação e exige que todas as macas estejam livres. Guarde os arquivos de backup em local privado.

## Desenvolvimento

Ambiente de validação com Flutter 3.44.2 e Dart 3.12.2. Para Android, configure o SDK e o JDK do Android Studio.

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

Os testes em `test/` usam SQLite temporário e um relógio controlado. Para testar o bloqueio de tela no Windows, inicie um emulador Android 15 x86_64 dedicado chamado `FabiBronzeTest`. Na raiz do projeto, execute o comando abaixo, ajustando o identificador do emulador conforme `adb devices`.

```powershell
.\tool\test_locked.ps1 -Device emulator-5574 -Adb "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
```

O script instala o APK de teste, concede as permissões no emulador, desliga a tela e força o modo Doze. Para simular uma sessão longa em poucos segundos, reduz temporariamente as janelas de entrada e saída do repouso antes de um alarme próximo. Confere a ordem dos dois avisos, o cancelamento do terceiro e a suspensão da tela antes de acordar o emulador. O segundo teste abre o app com uma base temporária e verifica a gravação de um bronze pelo fluxo da interface. Ao terminar, o script restaura os parâmetros de repouso e bateria.

O teste verifica as notificações publicadas pelo sistema. Para conferir volume, vibração, políticas do fabricante e a exibição no bloqueio, repita em um telefone físico com o perfil de som usado no atendimento.
