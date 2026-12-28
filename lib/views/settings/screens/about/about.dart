import 'package:agendador_bronzeamento/utils/sender.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:flutter/material.dart';

class About extends StatelessWidget {
  const About({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Sobre')),
    body: Content(
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Center(child: BrandLogo(size: 112, radius: 24)),
          const SizedBox(height: 18),
          const SunPanel(
            label: 'VERSÃO 2.12.0',
            title: 'Fabi Bronze',
            subtitle: 'Gestão de macas, clientes e bronzes.',
          ),
          const SizedBox(height: 20),
          for (final (title, body) in const [
            ('Política de Privacidade', _privacy),
            ('Política de Uso', _usage),
          ])
            Card(
              child: ExpansionTile(
                title: Text(title),
                childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final line in body)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: line == '$supportEmail.'
                          ? _contact(context)
                          : Text(
                              line,
                              style: RegExp(r'^\d+\.').hasMatch(line)
                                  ? Theme.of(context).textTheme.titleMedium
                                  : null,
                            ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          _contact(context),
        ],
      ),
    ),
  );

  Widget _contact(BuildContext context) => TextButton(
    onPressed: () async {
      if (!await sendMail() && context.mounted) {
        message(context, 'Envie sua mensagem para $supportEmail.');
      }
    },
    child: const Text(supportEmail),
  );

  static const _privacy = [
    'O aplicativo móvel para centros de estética ("Fabi Bronze") é desenvolvido e mantido por Rafael Guimarães. Esta política de privacidade descreve como o Aplicativo coleta, utiliza e protege as informações pessoais dos usuários.',
    '1. Informações Coletadas',
    'O Aplicativo coleta as seguintes informações pessoais dos usuários:',
    '\u2022 Nome: Para identificar e personalizar a experiência do usuário;',
    '\u2022 Telefone: Para entrar em contato com o usuário para confirmação de agendamentos, lembretes de compromissos ou para fornecer informações relevantes sobre os serviços do centro de estética;',
    '\u2022 Observações de Saúde: Opcionalmente, o usuário pode fornecer observações sobre sua saúde para auxiliar no atendimento e na prestação de serviços adequados.',
    '2. Uso das Informações',
    'As informações coletadas são utilizadas para os seguintes propósitos:',
    '\u2022 Facilitar o agendamento de serviços de estética;',
    '\u2022 Personalizar a experiência do usuário dentro do Aplicativo;',
    '\u2022 Entrar em contato com o usuário para confirmar agendamentos ou fornecer informações relevantes sobre os serviços;',
    '\u2022 Melhorar os serviços oferecidos pelo centro de estética.',
    '3. Compartilhamento de Informações',
    'As informações pessoais dos usuários não serão compartilhadas, vendidas ou alugadas a terceiros, exceto nos seguintes casos:',
    '\u2022 Quando necessário para cumprir com obrigações legais;',
    '\u2022 Com consentimento explícito do usuário.',
    '4. Proteção de Dados',
    'O Aplicativo emprega medidas de segurança adequadas para proteger as informações pessoais dos usuários contra acesso não autorizado, alteração, divulgação ou destruição. Isso inclui o uso de protocolos de criptografia para proteger dados sensíveis durante a transmissão.',
    '5. Direitos do Usuário',
    'Os usuários têm o direito de acessar, corrigir, atualizar ou excluir suas informações pessoais armazenadas no Aplicativo. Para exercer esses direitos ou para obter mais informações sobre como suas informações são tratadas, os usuários podem entrar em contato conosco utilizando os detalhes fornecidos abaixo.',
    '6. Alterações na Política de Privacidade',
    'Esta política de privacidade pode ser atualizada periodicamente para refletir mudanças nas práticas de coleta e uso de informações. Recomenda-se que os usuários revisem esta política regularmente para estar cientes de quaisquer alterações.',
    '7. Contato',
    'Se os usuários tiverem dúvidas ou preocupações sobre esta política de privacidade ou sobre o uso de suas informações pessoais, eles podem entrar em contato conosco através do seguinte endereço de e-mail:',
    'rafaelfonseca1020@gmail.com.',
    'Ao usar o Aplicativo, os usuários concordam com os termos desta política de privacidade e com o processamento de suas informações pessoais conforme descrito aqui.',
    'Data de entrada em vigor: 04 de Março de 2024.',
  ];
  static const _usage = [
    'Bem-vindo ao aplicativo móvel para centros de estética ("Fabi Bronze"). Esta política de uso descreve as condições e diretrizes para o uso do Aplicativo por empresárias de centros de estética.',
    '1. Elegibilidade',
    'O Aplicativo destina-se exclusivamente a empresárias de centros de estética que desejam utilizar suas funcionalidades para ajudar no gerenciamento das macas e das informações das clientes.',
    '2. Uso Adequado',
    'As usuárias do Aplicativo concordam em utilizá-lo de forma ética e responsável. Isso inclui:',
    '\u2022 Utilizar as funcionalidades do Aplicativo apenas para fins relacionados à gestão de macas e informações das clientes nos seus centros de estética;',
    '\u2022 Não compartilhar suas credenciais de acesso ao Aplicativo com terceiros;',
    '\u2022 Não utilizar o Aplicativo para atividades ilegais ou antiéticas.',
    '3. Responsabilidade pelas Informações',
    'As usuárias são responsáveis por todas as informações fornecidas e gerenciadas através do Aplicativo, incluindo as informações das clientes. Elas concordam em manter essas informações precisas, atualizadas e protegidas contra acesso não autorizado.',
    '4. Uso de Recursos do Dispositivo',
    'As usuárias concordam em utilizar os recursos do dispositivo móvel de forma apropriada ao utilizar o Aplicativo. Isso inclui garantir que o dispositivo tenha memória e bateria suficientes para operar o Aplicativo de forma eficaz.',
    '5. Atualizações do Aplicativo',
    'As usuárias concordam em manter o Aplicativo atualizado, instalando as atualizações disponibilizadas pela empresa desenvolvedora. Isso garante o bom funcionamento do Aplicativo e a segurança das informações armazenadas.',
    '6. Feedback e Suporte',
    'As usuárias são encorajadas a fornecer feedback sobre o Aplicativo e a relatar quaisquer problemas ou dificuldades encontradas durante o uso. O desenvolvedor fornecerá suporte técnico e assistência sempre que necessário.',
    '7. Alterações na Política de Uso',
    'Esta política de uso pode ser atualizada periodicamente para refletir mudanças nas condições de uso do Aplicativo. As usuárias serão notificadas sobre quaisquer alterações significativas na política de uso.',
    '8. Contato',
    'Se as usuárias tiverem dúvidas ou preocupações sobre esta política de uso, elas podem entrar em contato conosco através do seguinte endereço de e-mail:',
    'rafaelfonseca1020@gmail.com.',
    'Ao utilizar o Aplicativo, as usuárias concordam com os termos desta política de uso e comprometem-se a utilizá-lo de acordo com as diretrizes estabelecidas.',
    'Data de entrada em vigor: 04 de Março de 2024.',
  ];
}
