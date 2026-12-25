# Fabi Bronze

Aplicativo Flutter de gestão de macas, clientes, histórico e receita. A interface usa Material 3 em português do Brasil e acompanha o tema do celular.

## Temporizadores

- A duração informada é de **cada virada**. O preço é o do bronze completo.
- O início de uma virada grava o prazo no SQLite e agenda um alerta local. A tela mostra o tempo restante a partir desse prazo. Suspender o Flutter não paralisa o relógio.
- O Android agenda a virada em milissegundos. No iOS, o agendamento usa segundos inteiros. O horário é arredondado para cima na precisão de cada sistema para evitar avisos antecipados. O prazo salvo permanece o mesmo.
- O alerta mostra o número da maca, sem nome, foto ou observações da cliente. Toque em **Próxima virada** para começar a seguinte ou em **Salvar bronze** para registrar a última. Tocar no corpo do aviso abre o app sem avançar a sessão.
- O botão de avanço no cartão permite encerrar uma virada antecipadamente. **Cancelar maca** descarta a sessão. As duas opções pedem confirmação.
- O tempo nos relatórios é o previsto. Ele soma a duração configurada de todas as viradas e desconsidera os intervalos de espera.

No Android, habilite as notificações com som e o acesso a **Alarmes e lembretes**. Confira o volume de **alarmes**. Ao vencer a virada, um [alarme exato do Android](https://developer.android.com/develop/background-work/services/alarms) inicia o toque em repetição mesmo com a tela apagada. Abrir o painel de notificações ou o app mantém o som. Use **Próxima virada**, **Salvar bronze** ou cancele a sessão pelo cartão. Se duas macas vencerem, cada uma terá seu próprio aviso e o toque continuará até resolver a última pendência.

Durante o toque, o Android mantém um serviço em primeiro plano do tipo [systemExempted](https://developer.android.com/develop/background-work/services/fgs/service-types) associado ao alarme exato. Esse tipo de serviço precisa ser declarado no Google Play Console antes de distribuir a atualização pela loja.

No iOS, o alerta continua sendo uma notificação sonora única. Autorize alertas e sons. Confira o volume e as regras de Foco ou Não Perturbe do aparelho. Depois de alterar permissões, abra **Ajustes → Alertas das macas** para conferir e reagendar.

Bloquear a tela é compatível com as sessões em andamento. Forçar a parada do app, retirar permissões, desligar o aparelho ou mudar a hora do sistema pode impedir ou deslocar um aviso. Os prazos usam o relógio do dispositivo. O app restaura as sessões do banco ao abrir e aguarda confirmação nas viradas vencidas.

## Dados locais

A migração da versão 1 para a 2 cria a tabela de sessões ativas e recalcula a quantidade de bronzes por cliente. Importação e exportação incluem cadastros, fotos, observações, histórico e valores padrão. Os temporizadores em curso ficam no aparelho de origem. A importação substitui os dados locais em uma transação e exige que todas as macas estejam livres. Guarde os arquivos de backup em local privado.

A importação aceita backups das versões 1 e 2 do banco. Se a estrutura for incompatível ou houver registros inválidos, como nomes duplicados após desconsiderar maiúsculas e espaços nas extremidades, a operação é desfeita e os dados locais são preservados.

## Desenvolvimento

Ambiente de validação com Flutter 3.44.2 e Dart 3.12.2. Para Android, configure o SDK e o JDK do Android Studio.

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

Para executar o lint nativo nesta versão do projeto, abra a pasta `android` e use o comando abaixo no PowerShell. O Jetifier não consegue converter o JAR `bcprov-jdk18on` presente nas dependências de teste do plugin de imagens. A opção se aplica apenas à conversão desse JAR durante a execução e mantém as verificações de lint habilitadas.

```powershell
.\gradlew.bat '-Pandroid.jetifier.ignorelist=bcprov-jdk18on' :app:lintAnalyzeRelease --rerun :app:lintReportRelease --rerun :app:lintRelease
```

No Windows, se o Flutter regenerar `local.properties` e o lint apontar `PropertyEscape`, escape também os dois-pontos da unidade nos caminhos de `sdk.dir` e `flutter.sdk`, como em `C\:\\Users\\nome\\flutter`. Esse arquivo é local e fica fora do Git.

Os testes em `test/` usam SQLite temporário e um relógio controlado. Para testar o bloqueio de tela no Windows, inicie um emulador Android 15 x86_64 dedicado chamado `FabiBronzeTest`. Na raiz do projeto, execute o comando abaixo, ajustando o identificador do emulador conforme `adb devices`.

```powershell
.\tool\test_locked.ps1 -Device emulator-5574 -Adb "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
```

O script instala o APK de teste e concede as permissões no emulador. O primeiro teste abre o app com uma base temporária, registra um bronze pela interface e verifica se o histórico e a contagem da cliente são restaurados a partir do backup. No segundo, o script desliga a tela e força o modo Doze. Para simular uma sessão longa em poucos segundos, reduz temporariamente as janelas de entrada e saída do repouso antes de um alarme próximo. Confere a ordem dos dois avisos, o cancelamento do terceiro e a suspensão da tela antes de acordar o emulador. Ao terminar, o script restaura os parâmetros de repouso e bateria.

O teste verifica as notificações, a reprodução de áudio na categoria de alarme com a tela apagada e o encerramento do toque após resolver a última maca. Para conferir o volume ouvido, as políticas do fabricante e a exibição no bloqueio, repita em um telefone físico com o perfil de som usado no atendimento.
