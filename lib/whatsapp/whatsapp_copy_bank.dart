import 'package:agendador_bronzeamento/marketing/ad_copy_bank.dart';
import 'package:agendador_bronzeamento/marketing/ad_models.dart';
import 'package:agendador_bronzeamento/whatsapp/whatsapp_models.dart';

class WhatsAppPlaceholder {
  const WhatsAppPlaceholder(this.token, this.label, this.example);

  final String token;
  final String label;
  final String example;

  static const List<WhatsAppPlaceholder> all = [
    WhatsAppPlaceholder('{nome}', 'Nome da cliente', 'Camila'),
    WhatsAppPlaceholder('{saudacao}', 'Bom dia / Boa tarde', 'Bom dia'),
    WhatsAppPlaceholder('{restantes}', 'Bronzes restantes', '2 bronzes'),
    WhatsAppPlaceholder('{total_pacote}', 'Total do pacote', '4 bronzes'),
    WhatsAppPlaceholder('{espaco}', 'Nome do espaço', 'Fabi Bronze'),
    WhatsAppPlaceholder('{cidade}', 'Cidade', 'Piracanjuba'),
    WhatsAppPlaceholder('{clima}', 'Clima do dia', 'sol aberto (31°C)'),
    WhatsAppPlaceholder('{dia}', 'Dia da semana', 'quinta-feira'),
  ];
}

typedef _CopyBuilder = String Function(
  ClientMessageContext ctx,
  WhatsAppVoice voice,
);

class _CuratedTemplate {
  const _CuratedTemplate(this.title, this.build);

  final String title;
  final _CopyBuilder build;
}

class WhatsAppCopyBank {
  static String _countBronzes(int n) => n == 1 ? '1 bronze' : '$n bronzes';

  static String _countSessions(int n) => n == 1 ? '1 sessão' : '$n sessões';

  static String _weekdayLower(int weekday) =>
      AdCopyBank.weekdayName(weekday).toLowerCase();

  /// Retorna "hoje", "amanhã" ou "nos próximos dias" caso o dia-alvo esteja
  /// marcado como fechado na aba Anúncios.
  static String _weatherWhen(
    ClientMessageContext ctx, {
    bool morningDetail = false,
  }) {
    if (ctx.targetDayClosed) return 'nos próximos dias';
    if (ctx.targetWeatherIsTomorrow) {
      return morningDetail ? 'amanhã cedo' : 'amanhã';
    }
    return morningDetail ? 'hoje de manhã' : 'hoje';
  }

  static String _weatherPhrase(ClientMessageContext ctx) {
    final w = ctx.targetWeather;
    final temp = w?.maxTempC != null ? ' de *${w!.maxTempC}°C*' : '';
    return switch (w?.mood) {
      WeatherMood.strongSun => 'sol forte$temp',
      WeatherMood.hotDay => 'calor gostoso$temp',
      WeatherMood.weekendSun => 'sol lindo de fim de semana$temp',
      WeatherMood.partlyCloudy => 'sol agradável entre nuvens$temp',
      WeatherMood.sunny || null => 'sol aberto$temp',
    };
  }

  /// Monta todas as opções de um assunto: modelos próprios da usuária primeiro,
  /// seguidos pelos 10 modelos curados do assunto.
  static List<WhatsAppMessageOption> optionsForTopic(
    WhatsAppTopic topic,
    ClientMessageContext ctx,
    WhatsAppVoice voice, {
    List<CustomWhatsAppTemplate> customTemplates = const [],
  }) {
    final customOptions = [
      for (final item in customTemplates)
        if (topic == WhatsAppTopic.custom || item.topic == topic)
          WhatsAppMessageOption(
            title: item.title,
            body: interpolateCustom(item.body, ctx, voice),
            customTemplate: item,
          ),
    ];
    if (topic == WhatsAppTopic.custom) {
      return customOptions;
    }
    final curated = _buildersFor(topic);
    return [
      ...customOptions,
      for (final item in curated)
        WhatsAppMessageOption(
          title: item.title,
          body: item.build(ctx, voice),
        ),
    ];
  }

  /// Substitui marcadores `{nome}`, `{saudacao}`, `{restantes}` etc. nos
  /// modelos cadastrados pela bronzeadora sem duplicar a palavra "bronzes".
  static String interpolateCustom(
    String raw,
    ClientMessageContext ctx,
    WhatsAppVoice voice,
  ) {
    final pkg = ctx.activePackage;
    final rem = ctx.totalRemainingBronzes;
    final total = pkg?.totalBronzes ?? 0;
    final weather = _weatherPhrase(ctx).replaceAll('*', '');
    final weekday = _weekdayLower(ctx.now.weekday);

    var out = raw
        .replaceAll('{nome}', ctx.firstName)
        .replaceAll('{saudacao}', ctx.greeting)
        .replaceAll('{espaco}', ctx.cleanBrandName)
        .replaceAll('{cidade}', ctx.cityName)
        .replaceAll('{clima}', weather)
        .replaceAll('{dia}', weekday);

    out = out.replaceAllMapped(
      RegExp(
        r'\{restantes\}(\s+(?:bronzes?|sess(?:ão|ões))\b)?',
        caseSensitive: false,
      ),
      (m) {
        final suffix = m.group(1) ?? '';
        if (rem <= 0) {
          return suffix.isEmpty ? 'novos bronzes' : 'novos$suffix';
        }
        if (suffix.isNotEmpty) return '$rem$suffix';
        return _countBronzes(rem);
      },
    );

    out = out.replaceAllMapped(
      RegExp(
        r'\{total_pacote\}(\s+(?:bronzes?|sess(?:ão|ões))\b)?',
        caseSensitive: false,
      ),
      (m) {
        final suffix = m.group(1) ?? '';
        if (total <= 0) {
          return suffix.isEmpty ? 'seu pacote' : 'nosso pacote de$suffix';
        }
        if (suffix.isNotEmpty) return '$total$suffix';
        return _countBronzes(total);
      },
    );

    return out.trim();
  }

  static List<_CuratedTemplate> _buildersFor(WhatsAppTopic topic) =>
      switch (topic) {
        WhatsAppTopic.packages => _packagesTemplates,
        WhatsAppTopic.weather => _weatherTemplates,
        WhatsAppTopic.weekday => _weekdayTemplates,
        WhatsAppTopic.missing => _missingTemplates,
        WhatsAppTopic.postCare => _postCareTemplates,
        WhatsAppTopic.preCare => _preCareTemplates,
        WhatsAppTopic.promo => _promoTemplates,
        WhatsAppTopic.quick => _quickTemplates,
        WhatsAppTopic.custom => const [],
      };

  // ===========================================================================
  // 1. PACOTE (10 modelos adaptados ao estágio real do pacote da cliente)
  // ===========================================================================
  static final List<_CuratedTemplate> _packagesTemplates = [
    _CuratedTemplate('Lembrete direto e leve', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final pkg = ctx.activePackage;
      final rem = ctx.totalRemainingBronzes;
      final me = voice == WhatsAppVoice.personal;
      if (pkg == null || rem <= 0) {
        final place = me ? 'comigo' : 'aqui no *${ctx.cleanBrandName}*';
        return 'Oi, $n! $g ☀️\n\n'
            '${ctx.completedPackagesCount > 0 ? "Seu último pacote rendeu uma cor linda!" : "Passando pra te contar que"} '
            '${me ? "estou" : "estamos"} com opções ótimas de pacotes de bronze $place pra você manter a marquinha o mês todo economizando.\n\n'
            'Quer que ${me ? "eu te passe" : "a gente te passe"} os valores?';
      }
      if (pkg.usedBronzes == 0) {
        return 'Oi, $n! $g ☀️\n\n'
            'Seu pacote de *${_countBronzes(pkg.totalBronzes)}* já está anotadinho ${me ? "aqui comigo" : "aqui no *${ctx.cleanBrandName}*"}! '
            'Qual dia fica melhor pra gente estrear sua *1ª sessão*?';
      }
      if (rem == 1) {
        return 'Oi, $n! $g ☀️\n\n'
            'Passando pra te lembrar que você ainda tem *1 último bronze* do seu pacote ${me ? "aqui comigo" : "no *${ctx.cleanBrandName}*"}. '
            'Bora aproveitar essa semana pra renovar sua marquinha?';
      }
      return 'Oi, $n! $g ☀️\n\n'
          'Passando pra te lembrar que ainda faltam *${_countBronzes(rem)}* do seu pacote ${me ? "aqui comigo" : "aqui no *${ctx.cleanBrandName}*"}. '
          'Quer deixar um horário separado pra essa semana?';
    }),
    _CuratedTemplate('Manter o fundo da marquinha', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final rem = ctx.totalRemainingBronzes;
      final me = voice == WhatsAppVoice.personal;
      if (rem <= 0) {
        return 'Oiê, $n! $g, tudo bem?\n\n'
            'Quem mantém frequência no bronze não perde o fundo dourado da pele 🤎 '
            '${me ? "Montei" : "Aqui no *${ctx.cleanBrandName}* montamos"} combos de sessões que compensam muito mais do que fazer avulso.\n\n'
            'Quer dar uma olhadinha nas opções?';
      }
      return 'Oiê, $n! $g, tudo bem?\n\n'
          '${me ? "Vi aqui na sua fichinha" : "Conferimos aqui na sua ficha do *${ctx.cleanBrandName}*"} que você tem *${_countBronzes(rem)}* em aberto no pacote. '
          'Não deixa passar muito tempo não, que é bem mais fácil ativar a cor quando o fundo da marquinha ainda está vivo 🤎\n\n'
          'Qual dia fica tranquilo pra você vir?';
    }),
    _CuratedTemplate('Prioridade na agenda', (ctx, voice) {
      final n = ctx.firstName;
      final rem = ctx.totalRemainingBronzes;
      final me = voice == WhatsAppVoice.personal;
      if (rem <= 0) {
        return 'Oi, $n! Tudo joia?\n\n'
            '${me ? "Estou organizando minha agenda" : "Estamos organizando a agenda do *${ctx.cleanBrandName}*"} da semana e '
            '${me ? "lembrei" : "lembramos"} de você! Se quiser fechar um pacote novo pra garantir seus horários preferidos, me avisa que já reservo sua maca ☀️';
      }
      return 'Oi, $n! Tudo joia?\n\n'
          '${me ? "Estou fechando os horários" : "Estamos fechando a agenda do *${ctx.cleanBrandName}*"} dessa semana e '
          '${me ? "dei prioridade pra quem já tem" : "demos prioridade para nossas clientes de"} pacote. '
          'Você ainda tem *${_countSessions(rem)}* disponíveis — quer garantir sua maca antes de ${me ? "eu abrir" : "abrirmos"} nos Stories?';
    }),
    _CuratedTemplate('Curta e objetiva', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final rem = ctx.totalRemainingBronzes;
      final me = voice == WhatsAppVoice.personal;
      if (rem <= 0) {
        return 'Oi, $n! $g ✨\n\n'
            'Bora fechar um pacotinho de bronze ${me ? "comigo" : "no *${ctx.cleanBrandName}*"} pra manter essa marquinha linda o mês inteiro? Me chama que te explico como funciona!';
      }
      return 'Oi, $n! $g ✨\n\n'
          'Seus *${_countBronzes(rem)}* do pacote estão te esperando ${me ? "aqui" : "no *${ctx.cleanBrandName}*"}! '
          'Me fala o melhor dia pra você que ${me ? "eu encaixo" : "já encaixamos"} seu horário.';
    }),
    _CuratedTemplate('Convite para o sol da semana', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final pkg = ctx.activePackage;
      final rem = ctx.totalRemainingBronzes;
      final me = voice == WhatsAppVoice.personal;
      if (pkg == null || rem <= 0) {
        return 'Oi, $n! $g ☀️\n\n'
            'Essa semana está pedindo aquela marquinha renovada! '
            'Se quiser aproveitar, ${me ? "tenho pacotes" : "temos pacotes aqui no *${ctx.cleanBrandName}*"} com valor bem especial por sessão. Quer saber mais?';
      }
      return 'Oi, $n! $g ☀️\n\n'
          'O tempo essa semana está ótimo pra bronzear e você já tem pacote pago ${me ? "comigo" : "aqui no *${ctx.cleanBrandName}*"} '
          '(*${pkg.usedBronzes} de ${pkg.totalBronzes}* feitos, faltam *$rem*).\n\n'
          'Bora separar uma manhã pra cuidar de você?';
    }),
    _CuratedTemplate('Carinhosa de autocuidado', (ctx, voice) {
      final n = ctx.firstName;
      final rem = ctx.totalRemainingBronzes;
      final me = voice == WhatsAppVoice.personal;
      if (rem <= 0) {
        return 'Oiê, $n! Como você está? 🤎\n\n'
            'Passando pra te convidar a tirar um momentinho seu ao sol essa semana. '
            '${me ? "Tenho pacotes" : "Aqui no *${ctx.cleanBrandName}* temos pacotes"} pensados pra você ficar com a autoestima lá em cima o mês todo. Topa ver um horário?';
      }
      return 'Oiê, $n! Como você está? 🤎\n\n'
          'Passando só pra lembrar do seu momento de autocuidado: você ainda tem *${_countBronzes(rem)}* no seu pacote ${me ? "comigo" : "no *${ctx.cleanBrandName}*"}. '
          'Quando quiser vir relaxar no sol e sair iluminada, é só me falar o dia!';
    }),
    _CuratedTemplate('Preparação para o fim de semana', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final rem = ctx.totalRemainingBronzes;
      final me = voice == WhatsAppVoice.personal;
      if (rem <= 0) {
        return 'Oi, $n! $g!\n\n'
            'Quer chegar no fim de semana com a marquinha desenhada e já garantir as próximas manutenções? '
            'Me pergunta dos pacotes ${me ? "que eu te mando" : "do *${ctx.cleanBrandName}* que te enviamos"} os detalhes certinhos ☀️';
      }
      return 'Oi, $n! $g!\n\n'
          'Já pensou em usar uma das suas *${_countSessions(rem)}* do pacote pra chegar no fim de semana com a marquinha impecável? ✨\n\n'
          'Me diz se prefere vir no meio da semana ou mais perto de sexta/sábado que ${me ? "já olho" : "já olhamos"} pra você!';
    }),
    _CuratedTemplate('Foco no progresso do pacote', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final pkg = ctx.activePackage;
      final rem = ctx.totalRemainingBronzes;
      final me = voice == WhatsAppVoice.personal;
      if (pkg == null || rem <= 0) {
        return 'Oi, $n! $g 🤎\n\n'
            '${ctx.completedPackagesCount > 0 ? "Você já conhece como o resultado de pacote fica muito mais definido na pele!" : "Sabia que a partir da 2ª e 3ª sessão a marquinha fixa muito mais?"} '
            'Por isso o pacote compensa tanto. Quer ${me ? "que eu veja" : "conhecer"} uma condição boa pra você?';
      }
      if (pkg.usedBronzes == 0) {
        return 'Oi, $n! $g 🤎\n\n'
            'Tudo pronto pra gente começar seu pacote de *${_countBronzes(pkg.totalBronzes)}*! '
            'Na primeira sessão ${me ? "já monto" : "já montamos"} sua fita no detalhe pro seu corpo. Qual manhã você consegue vir?';
      }
      return 'Oi, $n! $g 🤎\n\n'
          'Sua pele já pegou uma base linda e agora a próxima sessão do pacote deixa a marquinha ainda mais nítida! '
          'Você ainda tem *${_countBronzes(rem)}* ${me ? "comigo" : "no *${ctx.cleanBrandName}*"} — vamos agendar a próxima?';
    }),
    _CuratedTemplate('Renovação e continuidade', (ctx, voice) {
      final n = ctx.firstName;
      final rem = ctx.totalRemainingBronzes;
      final me = voice == WhatsAppVoice.personal;
      if (rem == 1) {
        return 'Oi, $n! Tudo bem por aí? ☀️\n\n'
            'Falta só *1 bronze* pra você concluir seu pacote atual ${me ? "comigo" : "no *${ctx.cleanBrandName}*"}! '
            'Vamos marcar essa sessão? E se depois quiser já emendar a renovação pra não perder esse tom dourado, ${me ? "faço" : "fazemos"} um carinho especial pra você.';
      }
      if (rem <= 0) {
        return 'Oi, $n! Tudo bem por aí? ☀️\n\n'
            '${ctx.completedPackagesCount > 0 ? "Sentindo falta de te ver por aqui depois que fechamos seu pacote!" : "Passando com um convite especial:"} '
            'que tal garantir um pacote novo ${me ? "comigo" : "aqui no *${ctx.cleanBrandName}*"}? Assim você mantém a marquinha acesa sem preocupação.';
      }
      return 'Oi, $n! Tudo bem por aí? ☀️\n\n'
          'A constância é o segredo daquela marquinha de respeito! '
          'Como você ainda tem *${_countBronzes(rem)}* no seu pacote ${me ? "comigo" : "no *${ctx.cleanBrandName}*"}, me avisa qual dia dessa semana funciona melhor pra você.';
    }),
    _CuratedTemplate('Completa e atenciosa', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final pkg = ctx.activePackage;
      final rem = ctx.totalRemainingBronzes;
      final me = voice == WhatsAppVoice.personal;
      if (pkg == null || rem <= 0) {
        return 'Oi, $n! $g, espero que esteja tudo ótimo com você ✨\n\n'
            'Passando pra te contar que ${me ? "estou com" : "aqui no *${ctx.cleanBrandName}* estamos com"} pacotes bem bacanas de bronze natural — com montagem de fita sob medida, hidratação e acompanhamento em cada virada.\n\n'
            'Se tiver vontade de manter o bronze em dia pagando menos por sessão, me dá um oi que te mando tudo certinho!';
      }
      return 'Oi, $n! $g, espero que esteja tudo ótimo com você ✨\n\n'
          '${me ? "Dei uma olhadinha nos controles aqui" : "Demos uma olhada na sua ficha aqui do *${ctx.cleanBrandName}*"} e vi que seu pacote de *${_countBronzes(pkg.totalBronzes)}* ainda está com *${_countBronzes(rem)}* em aberto.\n\n'
          '${me ? "Quis te avisar com carinho" : "Quisemos te lembrar"} pra você conseguir escolher os melhores dias de sol com calma. Qual dia você prefere que ${me ? "eu veja" : "a gente veja"} vaga?';
    }),
  ];

  // ===========================================================================
  // 2. CLIMA E SOL (10 modelos integrados com temperatura e humor solar)
  // ===========================================================================
  static final List<_CuratedTemplate> _weatherTemplates = [
    _CuratedTemplate('Previsão real na cidade', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final when = _weatherWhen(ctx);
      final weather = _weatherPhrase(ctx);
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g ☀️\n\n'
          '${me ? "Acabei de olhar" : "Olhamos"} a previsão aqui em ${ctx.cityName} e $when está marcando $weather! '
          'Clima perfeito pra deixar a marquinha bem desenhada.\n\n'
          'Quer que ${me ? "eu separe" : "a gente separe"} uma maca pra você?';
    }),
    _CuratedTemplate('Convite curto de dia lindo', (ctx, voice) {
      final n = ctx.firstName;
      final when = ctx.targetDayClosed
          ? 'Essa semana promete'
          : ctx.targetWeatherIsTomorrow
          ? 'Amanhã promete'
          : 'Hoje abriu';
      final weather = _weatherPhrase(ctx);
      final me = voice == WhatsAppVoice.personal;
      return 'Oiê, $n! $when $weather por aqui ☀️\n\n'
          '${me ? "Lembrei" : "Aqui no *${ctx.cleanBrandName}* lembramos"} na hora de você! Topa vir ativar essa melanina?';
    }),
    _CuratedTemplate('Sol na medida certa', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final w = ctx.targetWeather;
      final when = _weatherWhen(ctx);
      final me = voice == WhatsAppVoice.personal;
      final nuance = w?.mood == WeatherMood.partlyCloudy
          ? 'aquele sol gostoso entre nuvens — ótimo pra bronzear confortável, sem passar calor demais'
          : '${_weatherPhrase(ctx)}, com aquela luz da manhã que pega cor super rápido';
      return 'Oi, $n! $g 🤎\n\n'
          'O tempo pra $when está com $nuance! '
          'Ainda ${me ? "tenho" : "temos no *${ctx.cleanBrandName}*"} horários bons de manhã. Vamos aproveitar?';
    }),
    _CuratedTemplate('Alerta VIP antes dos Stories', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final when = _weatherWhen(ctx);
      final weather = _weatherPhrase(ctx);
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g ✨\n\n'
          'Com $weather previsto pra $when, as macas costumam preencher rapidinho! '
          '${me ? "Passei pra te avisar primeiro" : "Passamos aqui antes de divulgar no *${ctx.cleanBrandName}*"} caso você queira garantir seu horário. Qual turno fica melhor pra você?';
    }),
    _CuratedTemplate('Combinação Clima + Pacote/Cor', (ctx, voice) {
      final n = ctx.firstName;
      final when = _weatherWhen(ctx);
      final weather = _weatherPhrase(ctx);
      final rem = ctx.totalRemainingBronzes;
      final me = voice == WhatsAppVoice.personal;
      final extra = rem > 0
          ? 'Como você já tem *${_countBronzes(rem)}* no pacote, $when é ideal pra aproveitar!'
          : 'Clima assim dá uma diferença enorme na definição da marquinha já numa sessão!';
      return 'Oi, $n! Tudo bem por aí? ☀️\n\n'
          'Previsão de $weather $when aqui em ${ctx.cityName}! $extra\n\n'
          'Quer que ${me ? "eu confirme" : "confirmemos"} um horário pra você?';
    }),
    _CuratedTemplate('Manhã dourada', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final when = _weatherWhen(ctx, morningDetail: true);
      final temp = ctx.targetWeather?.maxTempC;
      final tempBit = temp != null ? ' (máxima de *$temp°C*)' : '';
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g ☀️\n\n'
          'Sabe aquele céu que chama pro bronze? A previsão pra $when está linda$tempBit! '
          '${me ? "Deixei tudo preparado por aqui" : "Está tudo preparado aqui no *${ctx.cleanBrandName}*"} se você quiser vir pegar sua cor. Bora?';
    }),
    _CuratedTemplate('Descontraída e calorosa', (ctx, voice) {
      final n = ctx.firstName;
      final when = _weatherWhen(ctx);
      final weather = _weatherPhrase(ctx);
      final me = voice == WhatsAppVoice.personal;
      return 'Amiga, olha esse tempo! $n, $when vai dar $weather ☀️👙\n\n'
          'Desperdício deixar um sol desse passar em branco, né? '
          'Me fala se você consegue fugir um pouquinho pra cá que ${me ? "eu cuido" : "a gente cuida"} da sua marquinha!';
    }),
    _CuratedTemplate('Foco em cuidado com emissão solar', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final when = _weatherWhen(ctx);
      final weather = _weatherPhrase(ctx);
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g 🤎\n\n'
          'Teremos $weather $when e o protocolo ${me ? "que eu faço" : "aqui do *${ctx.cleanBrandName}*"} respeita certinho o tempo da sua pele pra cor ficar dourada e saudável, sem ardência.\n\n'
          'Quer consultar os horários disponíveis?';
    }),
    _CuratedTemplate('Aproveitar a janela de sol', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final when = _weatherWhen(ctx);
      final weather = _weatherPhrase(ctx);
      final me = voice == WhatsAppVoice.personal;
      return 'Oiê, $n! $g ✨\n\n'
          'Quando abre $weather assim aqui em ${ctx.cityName}, é a melhor janela da semana pra ativar o bronze! '
          'Ainda ${me ? "consigo encaixar" : "temos vaga no *${ctx.cleanBrandName}*"} $when — tem interesse?';
    }),
    _CuratedTemplate('Completa com convite suave', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final when = _weatherWhen(ctx);
      final weather = _weatherPhrase(ctx);
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g! Como está sua semana?\n\n'
          'Passando porque a previsão confirmou $weather pra $when e ${me ? "sei o quanto você gosta de estar" : "sabemos como faz bem ficar"} com a pele iluminada e a autoestima lá em cima ☀️\n\n'
          'Se quiser reservar sua maca ${me ? "comigo" : "no *${ctx.cleanBrandName}*"}, é só me responder aqui que combinamos o melhor horário!';
    }),
  ];

  // ===========================================================================
  // 3. DIA DA SEMANA (10 modelos sensíveis ao dia real de Segunda a Domingo)
  // ===========================================================================
  static final List<_CuratedTemplate> _weekdayTemplates = [
    _CuratedTemplate('Sintonia com o dia de hoje', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final wd = ctx.now.weekday;
      final me = voice == WhatsAppVoice.personal;
      final place = me ? 'aqui comigo' : 'aqui no *${ctx.cleanBrandName}*';
      final hook = switch (wd) {
        1 => 'Começar a *segunda-feira* cuidando de você muda a energia da semana inteira!',
        2 => '*Terça-feira* é um dos dias mais gostosos e tranquilos pra bronzear sem correria.',
        3 => 'Meio da semana chegou! *Quarta-feira* é perfeita pra dar uma pausa e renovar a cor.',
        4 => '*Quinta-feira* já tem cheirinho de fim de semana — dia ideal pra deixar a marquinha pronta!',
        5 => 'Sextou, $n! Ainda dá tempo de sair com a pele dourada pro fim de semana.',
        6 => ctx.now.hour >= 16
            ? 'Fim de semana combina demais com autocuidado e marquinha sempre em dia!'
            : '*Sábado* de sol e autocuidado combina demais com uma marquinha renovada!',
        _ => ctx.now.hour >= 16
            ? '*Domingo* à noite é o momento perfeito pra planejar sua semana e já garantir seu bronze!'
            : '*Domingo* também é dia de relaxar ao sol e começar a semana nova iluminada!',
      };
      return 'Oi, $n! $g ☀️\n\n$hook '
          'Quer ver um horário bom $place?';
    }),
    _CuratedTemplate('Olhando para amanhã', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final tomorrowWd = ctx.now.weekday == 7 ? 1 : ctx.now.weekday + 1;
      final tomorrowName = _weekdayLower(tomorrowWd);
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g ✨\n\n'
          '${me ? "Estou montando as macas" : "Estamos organizando as macas do *${ctx.cleanBrandName}*"} de amanhã (*$tomorrowName*) e ainda '
          '${me ? "tenho horários ótimos pela manhã" : "temos horários ótimos pela manhã"}.\n\n'
          'Bora deixar uma vaga reservada no seu nome?';
    }),
    _CuratedTemplate('Estratégia fim de semana', (ctx, voice) {
      final n = ctx.firstName;
      final wd = ctx.now.weekday;
      final me = voice == WhatsAppVoice.personal;
      if (wd <= 3) {
        return 'Oiê, $n! Tudo bem? 🤎\n\n'
            'Dica de ouro: bronzear agora no comecinho/meio da semana é uma maravilha porque é mais calmo e você já chega na sexta com a cor super assentada!\n\n'
            'Qual manhã dessa semana fica boa pra você vir ${me ? "aqui" : "no *${ctx.cleanBrandName}*"}?';
      }
      if (wd <= 5) {
        return 'Oiê, $n! Tudo bem? ☀️\n\n'
            'Fim de semana batendo na porta! Bora garantir sua marquinha pra curtir sexta, sábado e domingo se sentindo maravilhosa?\n\n'
            'Me fala que ${me ? "vejo o melhor encaixe" : "vemos o melhor horário no *${ctx.cleanBrandName}*"} pra você!';
      }
      return 'Oiê, $n! Bom fim de semana ☀️\n\n'
          'Já quer deixar seu horário da semana que vem garantido ${me ? "comigo" : "aqui no *${ctx.cleanBrandName}*"}? '
          'Assim você escolhe o melhor turno antes da agenda encher!';
    }),
    _CuratedTemplate('Curta de agenda aberta', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final dayName = _weekdayLower(ctx.now.weekday);
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g!\n\n'
          'Passando nessa *$dayName* pra avisar que ${me ? "minha agenda da semana está aberta" : "a agenda da semana no *${ctx.cleanBrandName}* está aberta"} ☀️ '
          'Qual dia você quer que ${me ? "eu separe" : "separemos"} pra sua marquinha?';
    }),
    _CuratedTemplate('Vaga liberada na manhã', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final tomorrowWd = ctx.now.weekday == 7 ? 1 : ctx.now.weekday + 1;
      final target = ctx.now.hour < 10
          ? 'hoje ainda'
          : 'amanhã (${_weekdayLower(tomorrowWd)})';
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g ✨\n\n'
          'Abriu uma vaguinha ótima pra *$target* e ${me ? "pensei em você na hora" : "lembramos de você aqui no *${ctx.cleanBrandName}*"}! '
          'Consegue aproveitar?';
    }),
    _CuratedTemplate('Pausa na rotina', (ctx, voice) {
      final n = ctx.firstName;
      final dayName = _weekdayLower(ctx.now.weekday);
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! Como está sendo sua *$dayName*? 🤎\n\n'
          'No meio da correria é tão bom tirar uma horinha só pra relaxar no sol e cuidar da nossa autoestima, né? '
          'Quando quiser vir ${me ? "fazer seu bronze comigo" : "ao *${ctx.cleanBrandName}*"}, me dá um alô!';
    }),
    _CuratedTemplate('Organização sem pressa', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      return 'Oiê, $n! $g ☀️\n\n'
          '${me ? "Gosto sempre de chamar minhas clientes" : "Aqui no *${ctx.cleanBrandName}* gostamos de chamar nossas clientes"} com antecedência pra ninguém ficar sem o horário que prefere. '
          'Tem algum dia dessa semana que você esteja pensando em bronzear?';
    }),
    _CuratedTemplate('Ritual de beleza da semana', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final wd = ctx.now.weekday;
      final me = voice == WhatsAppVoice.personal;
      final closing = wd == 7
          ? 'Vamos já colocar seu bronze na programação da semana nova?'
          : wd >= 5
          ? 'Ainda dá tempo de fechar a semana dourada!'
          : 'Vamos colocar seu bronze na programação dessa semana?';
      return 'Oi, $n! $g ✨\n\n'
          'Unha, cabelo e aquela *marquinha em dia* fazem a gente se olhar no espelho de outro jeito! '
          '$closing Me chama que ${me ? "te passo" : "passamos"} os horários livres.';
    }),
    _CuratedTemplate('Últimas macas do turno', (ctx, voice) {
      final n = ctx.firstName;
      final tomorrowWd = ctx.now.weekday == 7 ? 1 : ctx.now.weekday + 1;
      final tomorrowName = _weekdayLower(tomorrowWd);
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! Tudo certinho por aí? ☀️\n\n'
          'Restam poucas macas pro turno da manhã de *$tomorrowName* ${me ? "aqui comigo" : "no *${ctx.cleanBrandName}*"}. '
          'Se quiser que ${me ? "eu segure" : "a gente segure"} uma pra você, me avisa rapidinho!';
    }),
    _CuratedTemplate('Completa e acolhedora', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final dayName = _weekdayLower(ctx.now.weekday);
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g! Feliz *$dayName* pra você 🤎\n\n'
          'Passando pra deixar o convite pro seu próximo bronze natural ${me ? "comigo" : "aqui no *${ctx.cleanBrandName}*"} — com fita montada bem caprichada e todo acompanhamento em cada virada.\n\n'
          'Me conta qual dia e horário encaixam melhor na sua rotina essa semana!';
    }),
  ];

  // ===========================================================================
  // 4. SAUDADE / CLIENTE SUMIDA (10 modelos afetuosos e sem pressão)
  // ===========================================================================
  static final List<_CuratedTemplate> _missingTemplates = [
    _CuratedTemplate('Saudade carinhosa', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      if (ctx.totalBronzesDone == 0) {
        return 'Oi, $n! $g ☀️\n\n'
            'Vi seu cadastro ${me ? "aqui comigo" : "aqui no *${ctx.cleanBrandName}*"} e passei pra saber: quando vamos estrear seu primeiro bronze natural? '
            'Vai ser um prazer cuidar da sua marquinha!';
      }
      return 'Oi, $n! $g 🤎\n\n'
          'Andei sentindo sua falta por aqui! Já faz um tempinho desde o seu último bronze e ${me ? "passei" : "passamos aqui do *${ctx.cleanBrandName}*"} pra saber como você está.\n\n'
          'Bora matar a saudade desse sol e renovar sua marquinha?';
    }),
    _CuratedTemplate('Sol abriu e lembrei de você', (ctx, voice) {
      final n = ctx.firstName;
      final me = voice == WhatsAppVoice.personal;
      return 'Oiê, $n! Tudo bem com você? ☀️\n\n'
          'O sol abriu lindo por aqui e ${me ? "lembrei" : "a gente aqui no *${ctx.cleanBrandName}* lembrou"} de você! '
          'Quando quiser tirar uma manhã pra relaxar e reativar sua cor dourada, ${me ? "estou te esperando" : "as portas estão abertas pra você"}!';
    }),
    _CuratedTemplate('Curta e simpática ("Sumida!")', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      if (ctx.totalBronzesDone == 0) {
        return 'Oi, $n! $g ✨\n\n'
            'Passando pra deixar um oi e dizer que quando quiser agendar sua sessão ${me ? "comigo" : "no *${ctx.cleanBrandName}*"}, é só me chamar por aqui!';
      }
      return 'Oi, sumida linda! $g, $n ☀️\n\n'
          'Como andam as coisas por aí? A maca aqui ${me ? "" : "do *${ctx.cleanBrandName}* "}já está com saudade de você! Bora marcar seu retorno?';
    }),
    _CuratedTemplate('Reativar a melanina', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final days = ctx.daysSinceLastBronze;
      final me = voice == WhatsAppVoice.personal;
      final timeNote = (days != null && days >= 30)
          ? 'Já passou de um mês desde a sua última sessão'
          : 'Já faz uns dias que a gente não cuida do seu bronze';
      return 'Oi, $n! $g 🤎\n\n'
          '${ctx.totalBronzesDone == 0 ? "Que tal escolher um dia gostoso de sol pra fazer sua marquinha?" : "$timeNote — hora perfeita pra reativar a melanina e levantar o brilho da pele!"}\n\n'
          'Quer ver os horários livres dessa semana ${me ? "comigo" : "no *${ctx.cleanBrandName}*"}?';
    }),
    _CuratedTemplate('Autoestima lá em cima', (ctx, voice) {
      final n = ctx.firstName;
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! Espero que esteja tudo bem por aí ✨\n\n'
          'Sabe aquela sensação gostosa de sair do sol com a pele macia, dourada e a marquinha certinha? '
          'Quando bater a vontade de renovar essa energia, me chama que ${me ? "preparo tudo com maior carinho" : "cuidamos de tudo aqui no *${ctx.cleanBrandName}*"} pra você!';
    }),
    _CuratedTemplate('Acolhimento para primeiro bronze ou retorno', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      if (ctx.totalBronzesDone == 0) {
        return 'Oi, $n! $g 🤎\n\n'
            'Se você ainda tem alguma dúvida sobre como funciona o bronze natural, fica super tranquila! '
            '${me ? "Eu monto" : "Aqui no *${ctx.cleanBrandName}* montamos"} a fita sob medida pro seu gosto e ${me ? "acompanho" : "acompanhamos"} seu tempo de sol de pertinho.\n\n'
            'Quer agendar sua primeira experiência?';
      }
      return 'Oi, $n! $g 🤎\n\n'
          'Mesmo quando a rotina aperta, não esquece de separar um tempinho pra você, viu? '
          'Se quiser retomar seu bronze essa semana ou na próxima, me fala o dia que ${me ? "eu ajeito" : "ajeitamos"} um horário ótimo pra você!';
    }),
    _CuratedTemplate('Novidades e cuidado no espaço', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      return 'Oiê, $n! $g ☀️\n\n'
          'Passando pra dar um alô e te convidar pra vir tomar um solzinho ${me ? "comigo" : "aqui no *${ctx.cleanBrandName}*"}! '
          'Os protocolos de hidratação e ativação estão deixando uma cor maravilhosa na pele. Vamos marcar um dia?';
    }),
    _CuratedTemplate('Convite leve para o fim de semana', (ctx, voice) {
      final n = ctx.firstName;
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! Tudo joia? ✨\n\n'
          'Faz tempo que você não aparece pra renovar o bronze! '
          'Se tiver algum passeio, piscina ou evento chegando e quiser deixar a marquinha pronta, é só me chamar que ${me ? "reservo" : "reservamos no *${ctx.cleanBrandName}*"} sua maca.';
    }),
    _CuratedTemplate('Condição especial de retorno', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g ☀️\n\n'
          '${me ? "Estava revendo minhas clientes queridas" : "Estávamos revendo nossas clientes queridas aqui do *${ctx.cleanBrandName}*"} que não vêm há um tempinho e quis te mandar essa mensagem.\n\n'
          'Se animar voltar essa semana, me chama aqui que ${me ? "vejo uma condição bem bacana" : "preparamos uma condição especial"} pra você renovar seu dourado!';
    }),
    _CuratedTemplate('Completa de relacionamento genuíno', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g! Tudo em paz com você?\n\n'
          'Passando sem pressa nenhuma, só pra manter contato e dizer que sinto falta da sua presença ${me ? "por aqui" : "aqui no *${ctx.cleanBrandName}*"} 🤎\n\n'
          'Quando sua agenda folgar e você quiser aquele momento gostoso de sol e cuidado, conta ${me ? "comigo" : "com a gente"}. Um beijo grande!';
    }),
  ];

  // ===========================================================================
  // 5. PÓS-BRONZE E CUIDADOS (10 modelos de acompanhamento e fidelização)
  // ===========================================================================
  static final List<_CuratedTemplate> _postCareTemplates = [
    _CuratedTemplate('Feedback + Hidratação', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g 🤎\n\n'
          'Passando pra saber: o que achou da sua marquinha? Ficou linda demais, né?\n\n'
          'Lembra de caprichar no *hidratante corporal* depois do banho e beber bastante água nesses próximos dias — isso faz a cor fixar e durar muito mais! ${me ? "Adorei" : "Adoramos"} te atender ✨';
    }),
    _CuratedTemplate('Cuidados das primeiras 48h', (ctx, voice) {
      final n = ctx.firstName;
      final me = voice == WhatsAppVoice.personal;
      return 'Oiê, $n! Tudo bem pós-sol? ☀️\n\n'
          '${me ? "Deixando" : "A equipe do *${ctx.cleanBrandName}* passando pra deixar"} aquelas diquinhas de ouro das primeiras 48h:\n'
          '• Prefira banho *morno ou fresquinho* com sabonete neutro\n'
          '• Evite bucha ou esfoliação agora\n'
          '• Hidrate a pele 2x ao dia\n\n'
          'Qualquer dúvida ${me ? "estou" : "estamos"} por aqui!';
    }),
    _CuratedTemplate('Curta e carinhosa pós-sessão', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g ✨\n\n'
          'Muito obrigada pela confiança ${me ? "no meu trabalho" : "no *${ctx.cleanBrandName}*"}! '
          'Sua cor pegou super bem — agora é bastante água e hidratante pra esse dourado brilhar por semanas 🤎';
    }),
    _CuratedTemplate('Dica da alimentação e água', (ctx, voice) {
      final n = ctx.firstName;
      return 'Oi, $n! Como está a pele hoje? ☀️\n\n'
          'Sabia que a cor do bronze natural continua assentando e ficando ainda mais bonita nas 24h seguintes? '
          'Bebe bastante água hoje e passa seu hidratante favorito que o brilho fica impecável!';
    }),
    _CuratedTemplate('Pós-bronze com saldo de pacote', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final rem = ctx.totalRemainingBronzes;
      final me = voice == WhatsAppVoice.personal;
      final when = switch (ctx.daysSinceLastBronze) {
        0 => 'hoje',
        1 => 'ontem',
        _ => 'na nossa sessão',
      };
      final nextStep = rem > 0
          ? 'Você ainda tem *${_countBronzes(rem)}* no seu pacote — daqui uns *15 a 20 dias* é a janela perfeita pra próxima sessão!'
          : 'Para manter esse tom sempre vivo sem apagar, o ideal é fazer a manutenção daqui uns *15 a 20 dias*.';
      return 'Oi, $n! $g 🤎\n\n'
          'Foi ótimo cuidar de você ${me ? when : "$when aqui no *${ctx.cleanBrandName}*"}! Cuida bem da hidratação em casa.\n\n'
          '$nextStep Quando quiser, já deixamos pré-agendado!';
    }),
    _CuratedTemplate('Pedido leve de avaliação / foto', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      return 'Oiê, $n! $g ✨\n\n'
          'Amou o resultado do seu bronze? Se tirar alguma foto curtindo essa marquinha linda e quiser me marcar, ${me ? "eu fico" : "aqui no *${ctx.cleanBrandName}* ficamos"} feliz demais!\n\n'
          'Não esquece do hidratante pós-banho, viu? 🤎';
    }),
    _CuratedTemplate('Atenção com pele sensível', (ctx, voice) {
      final n = ctx.firstName;
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! Passando pra acompanhar como sua pele amanheceu hoje ☀️\n\n'
          'Tudo tranquilo e confortável por aí? Mantém roupas leves, banho fresquinho e bastante hidratação. '
          '${me ? "Gosto sempre de acompanhar minhas clientes" : "Aqui no *${ctx.cleanBrandName}* fazemos questão de acompanhar você"} mesmo depois da maca!';
    }),
    _CuratedTemplate('Segredo da durabilidade', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      return 'Oi, $n! $g 🤎\n\n'
          'Segredinho de bronzeadora pra sua marquinha durar o dobro: pele hidratada *não descasca* e segura a melanina uniforme por muito mais tempo!\n\n'
          'Passa hidratante logo após o banho, com a pele ainda levemente úmida. Faz toda diferença ✨';
    }),
    _CuratedTemplate('Agradecimento pela manhã juntas', (ctx, voice) {
      final n = ctx.firstName;
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! Que delícia que foi nosso atendimento ☀️\n\n'
          'Obrigada pelo papo gostoso e pela preferência de sempre! '
          'Cuida desse dourado lindo em casa e, precisando de qualquer coisa, ${me ? "é só me chamar" : "conte com o *${ctx.cleanBrandName}*"}!';
    }),
    _CuratedTemplate('Guia completo pós-sol', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g! Passando pra agradecer sua presença ${me ? "aqui comigo" : "no *${ctx.cleanBrandName}*"} 🤎\n\n'
          'Pra manter sua marquinha impecável:\n'
          '• Capriche na *água* e em sucos naturais (cenoura, laranja e mamão ajudam muito na cor!)\n'
          '• *Hidrate bastante* o corpo todos os dias\n'
          '• Evite banhos muito quentes\n\n'
          'Qualquer coisa me chama. Arrasa com esse bronze! ✨';
    }),
  ];

  // ===========================================================================
  // 6. PRÉ-BRONZE E CONFIRMAÇÃO (10 modelos práticos antes do atendimento)
  // ===========================================================================
  static final List<_CuratedTemplate> _preCareTemplates = [
    _CuratedTemplate('Checklist clássico pré-bronze', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g ☀️\n\n'
          'Passando pra confirmar nosso bronze e te lembrar dos cuidados antes de vir:\n'
          '• Venha com a pele limpa, *sem hidratante, óleo, desodorante ou perfume*\n'
          '• Use uma roupa leve e confortável\n'
          '• Tome um café da manhã reforçado e beba água\n\n'
          '${me ? "Te espero" : "Esperamos você aqui no *${ctx.cleanBrandName}*"}!';
    }),
    _CuratedTemplate('Lembrete da esfoliação na véspera', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      return 'Oiê, $n! $g ✨\n\n'
          'Animada pro seu bronze de amanhã? Se conseguir fazer uma *esfoliação suave* no corpo hoje no banho, a pele recebe o sol de um jeito muito mais uniforme!\n\n'
          'E amanhã cedo é só vir sem nenhum creme na pele. Tudo confirmado por aí? ${me ? "Já deixei sua maca reservada" : "Sua maca no *${ctx.cleanBrandName}* já está reservada"}!';
    }),
    _CuratedTemplate('Confirmação curta e prática', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g ☀️\n\n'
          'Tudo certinho pro seu horário de bronze ${me ? "comigo" : "aqui no *${ctx.cleanBrandName}*"}? '
          'Me confirma por favor com um ok pra ${me ? "eu deixar" : "deixarmos"} tudo preparado pra você!';
    }),
    _CuratedTemplate('Cuidado com depilação e ácidos', (ctx, voice) {
      final n = ctx.firstName;
      return 'Oi, $n! Tudo joia? 🤎\n\n'
          'Dica importante antes da nossa sessão: evite depilação com cera no mesmo dia e não use produtos com ácido na véspera, combinado?\n\n'
          'Venha com a pele limpinha (*sem creme nem perfume*) que do resto cuidamos aqui pra sua marquinha ficar perfeita!';
    }),
    _CuratedTemplate('Confirmação para amanhã cedo', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g ☀️\n\n'
          'Passando pra confirmar sua maca de *amanhã cedo*! '
          'Como o sol da manhã é o mais nobre pro bronze natural, chegar no horário certinho garante que você aproveite cada minuto.\n\n'
          'Posso confirmar sua presença ${me ? "aqui na lista" : "na agenda do *${ctx.cleanBrandName}*"}?';
    }),
    _CuratedTemplate('Primeira vez tranquila', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g ✨\n\n'
          'Tudo pronto pra te receber! Não precisa se preocupar com nada: só vir alimentada, com uma roupa soltinha (de preferência escura pra não manchar na volta) e *sem creme ou óleo no corpo*.\n\n'
          'Aqui ${me ? "eu monto" : "no *${ctx.cleanBrandName}* montamos"} seu biquíni de fita exatamente do jeitinho que você gosta 🤎';
    }),
    _CuratedTemplate('Lembrete carinhoso do mesmo dia', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      if (ctx.now.hour < 12) {
        return 'Bom dia, $n! ☀️\n\n'
            'O dia amanheceu ótimo e ${me ? "já estou preparando tudo" : "já estamos preparando tudo aqui no *${ctx.cleanBrandName}*"} pra te receber daqui a pouco! '
            'Lembra de não passar creme nem perfume antes de sair de casa. Até já!';
      }
      return 'Oi, $n! $g ☀️\n\n'
          '${me ? "Já estou deixando tudo organizado" : "Já estamos deixando tudo organizado aqui no *${ctx.cleanBrandName}*"} pra te receber no nosso horário! '
          'Lembra de vir com a pele limpa, sem creme nem perfume. Até logo!';
    }),
    _CuratedTemplate('Alimentação e hidratação pré-sol', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      return 'Oi, $n! $g 🤎\n\n'
          'Lembrete de carinho pro seu bronze: não venha em jejum, viu? Coma algo leve antes de vir e já comece a beber bastante água desde hoje.\n\n'
          'Assim você aproveita o sol super disposta e com toda segurança! Confirmado nosso horário?';
    }),
    _CuratedTemplate('Reagendamento preventivo gentil', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g ☀️\n\n'
          'Confirmando seu horário reservado ${me ? "comigo" : "no *${ctx.cleanBrandName}*"}! '
          'Está tudo certo pra você vir? (Se tiver acontecido qualquer imprevisto, me avisa com antecedência só pra ${me ? "eu conseguir" : "conseguirmos"} organizar as macas, tá bom?)';
    }),
    _CuratedTemplate('Guia completo da véspera', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g ✨\n\n'
          'Seu momento de sol está chegando! Segue o passo a passo rápido pra um bronze impecável:\n'
          '• *24h antes:* esfoliação leve no banho\n'
          '• *No dia:* pele 100% limpa (sem creme, óleo ou perfume) e alimentação em dia\n'
          '• *Roupa:* peças leves e confortáveis\n\n'
          '${me ? "Te espero com muito carinho" : "Esperamos você no *${ctx.cleanBrandName}*"}! Pode me dar um ok pra confirmar?';
    }),
  ];

  // ===========================================================================
  // 7. OFERTA, PACOTES E AMIGAS (10 modelos comerciais elegantes e humanos)
  // ===========================================================================
  static final List<_CuratedTemplate> _promoTemplates = [
    _CuratedTemplate('Bronze em dupla com amiga', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g ☀️\n\n'
          'Que tal chamar aquela amiga parceira pra tomar sol do seu lado? '
          'Essa semana ${me ? "liberei uma condição especial" : "aqui no *${ctx.cleanBrandName}* liberamos uma condição especial"} pra *agendamento em dupla* nas duas macas juntas!\n\n'
          'Se lembrar de alguém que vai amar, me chama que explico certinho ✨';
    }),
    _CuratedTemplate('Condição especial em pacotes', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      return 'Oiê, $n! $g 🤎\n\n'
          'Passando pra te avisar em primeira mão: ${me ? "abri alguns pacotes promocionais" : "abrimos pacotes promocionais aqui no *${ctx.cleanBrandName}*"} essa semana pra quem quer manter a marquinha acesa o mês inteiro pagando bem menos por sessão.\n\n'
          'Quer que ${me ? "eu te envie" : "a gente te envie"} as opções sem compromisso?';
    }),
    _CuratedTemplate('Mimo para dias de meio de semana', (ctx, voice) {
      final n = ctx.firstName;
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! Tudo bem por aí? ☀️\n\n'
          'Pra quem consegue vir bronzear entre *terça e quinta*, ${me ? "preparei" : "preparamos no *${ctx.cleanBrandName}*"} uma condição bem bacana essa semana — além da tranquilidade de pegar os horários mais calmos!\n\n'
          'Faz sentido pra sua rotina? Me dá um toque!';
    }),
    _CuratedTemplate('Lista VIP antes de divulgar', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g ✨\n\n'
          'Antes de soltar nos Stories, ${me ? "gosto sempre de mandar pras minhas clientes de casa" : "mandamos sempre primeiro para as clientes do *${ctx.cleanBrandName}*"}: '
          '${me ? "separei" : "separamos"} poucas vagas com valor especial pra essa semana.\n\n'
          'Quer dar uma olhada nos dias participantes?';
    }),
    _CuratedTemplate('Preparação para festa, viagem ou piscina', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g 👙☀️\n\n'
          'Tem viagem, piscina ou festa vindo por aí? Nada valoriza mais qualquer look do que aquela marquinha bem desenhada e a pele iluminada!\n\n'
          'Se quiser se programar ${me ? "comigo" : "aqui no *${ctx.cleanBrandName}*"}, ${me ? "tenho" : "temos"} combos ótimos de preparação. Só me chamar!';
    }),
    _CuratedTemplate('Curta de oportunidade do dia', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      final priceHint = ctx.singlePriceFormatted != null
          ? ' (e pacotes saindo ainda mais em conta que a sessão avulsa de ${ctx.singlePriceFormatted})'
          : '';
      return 'Oi, $n! $g ☀️\n\n'
          'Passando rapidinho pra avisar que ${me ? "estou com" : "o *${ctx.cleanBrandName}* está com"} condição especial de agendamento essa semana$priceHint. Quer saber os detalhes?';
    }),
    _CuratedTemplate('Combo completo de cuidado', (ctx, voice) {
      final n = ctx.firstName;
      final me = voice == WhatsAppVoice.personal;
      final extras = ctx.showExtraServices && ctx.extraServices.length > 1
          ? ' (além dos outros cuidados que fazemos por aqui, como ${ctx.extraServices.take(3).join(", ")})'
          : '';
      return 'Oiê, $n! Como você está? 🤎\n\n'
          'Semana especial de autocuidado ${me ? "por aqui" : "aqui no *${ctx.cleanBrandName}*"}! '
          'Montagem personalizada de fita, ativação solar segura e hidratação caprichada$extras.\n\n'
          'Quer aproveitar pra reservar um horário seu?';
    }),
    _CuratedTemplate('Indique uma amiga', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g ✨\n\n'
          'Sabia que se você vier bronzear trazendo uma amiga que ainda não conhece ${me ? "meu espaço" : "o *${ctx.cleanBrandName}*"}, vocês duas ganham um mimo especial no atendimento?\n\n'
          'Já manda o convite pra ela e me chama pra gente alinhar as duas macas juntas ☀️';
    }),
    _CuratedTemplate('Pacote 4 sessões (Marquinha o mês todo)', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g 🤎\n\n'
          'O queridinho das clientes ${me ? "aqui" : "do *${ctx.cleanBrandName}*"} está com condição aberta essa semana: o *Pacote de 4 sessões*! '
          'Com ele você constrói e mantém aquela cor dourada de verão sem pagar o valor cheio de cada sessão.\n\n'
          'Quer que ${me ? "eu te passe" : "te passemos"} o valor certinho no Pix ou cartão?';
    }),
    _CuratedTemplate('Convite caloroso de temporada solar', (ctx, voice) {
      final n = ctx.firstName, g = ctx.greeting;
      final me = voice == WhatsAppVoice.personal;
      return 'Oi, $n! $g! Espero que sua semana esteja sendo abençoada ☀️\n\n'
          '${me ? "Preparei uma campanha muito especial essa semana" : "Preparamos uma semana especial aqui no *${ctx.cleanBrandName}*"} pra você cuidar de si e renovar o bronze com um valor super amigo.\n\n'
          'Se tiver interesse em aproveitar uma das vagas, me responde aqui que te explico tudo!';
    }),
  ];

  // ===========================================================================
  // 8. SAUDAÇÃO RÁPIDA (10 modelos curtíssimos para abrir conversa livre)
  // ===========================================================================
  static final List<_CuratedTemplate> _quickTemplates = [
    _CuratedTemplate('Clássica educada', (ctx, _) {
      return 'Olá, ${ctx.firstName}! ${ctx.greeting}, tudo bem?';
    }),
    _CuratedTemplate('Carinhosa com sol', (ctx, _) {
      return 'Oi, ${ctx.firstName}! ${ctx.greeting} ☀️ Tudo bem por aí?';
    }),
    _CuratedTemplate('Descontraída ("Tudo joia?")', (ctx, _) {
      return 'Oiê, ${ctx.firstName}! Tudo joia com você?';
    }),
    _CuratedTemplate('Direta e acolhedora', (ctx, voice) {
      final who = voice == WhatsAppVoice.personal
          ? ''
          : ', aqui é do *${ctx.cleanBrandName}*';
      return 'Oi, ${ctx.firstName}! ${ctx.greeting}$who ✨ Como você está?';
    }),
    _CuratedTemplate('Retorno rápido', (ctx, _) {
      return 'Oi, ${ctx.firstName}! ${ctx.greeting}! Pode falar 🤎';
    }),
    _CuratedTemplate('Perguntando disponibilidade', (ctx, voice) {
      final me = voice == WhatsAppVoice.personal ? 'eu ver' : 'vermos';
      return 'Oi, ${ctx.firstName}! ${ctx.greeting} ☀️ Qual horário fica melhor pra $me aqui pra você?';
    }),
    _CuratedTemplate('Confirmação relâmpago', (ctx, _) {
      return 'Oi, ${ctx.firstName}! ${ctx.greeting}! Tudo confirmado pro nosso horário?';
    }),
    _CuratedTemplate('Agradecimento curto', (ctx, _) {
      return 'Oi, ${ctx.firstName}! Passando pra te agradecer pelo carinho de sempre 🤎';
    }),
    _CuratedTemplate('Chamado leve', (ctx, _) {
      return 'Oi, ${ctx.firstName}! ${ctx.greeting}! Quando puder me dá um oi aqui ✨';
    }),
    _CuratedTemplate('Saudação com nome do espaço', (ctx, voice) {
      if (voice == WhatsAppVoice.personal) {
        return 'Olá, ${ctx.firstName}! ${ctx.greeting}! Espero que esteja tudo ótimo com você ☀️';
      }
      return 'Olá, ${ctx.firstName}! ${ctx.greeting}! Mensagem aqui do *${ctx.cleanBrandName}* ☀️ Tudo ótimo com você?';
    }),
  ];
}
