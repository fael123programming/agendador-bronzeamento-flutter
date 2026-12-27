import 'package:agendador_bronzeamento/marketing/ad_models.dart';

class AdCopyTemplate {
  const AdCopyTemplate({
    required this.kicker,
    required this.headline,
    required this.subheadline,
    required this.highlight,
    this.defaultWeather = WeatherMood.sunny,
  });

  final String kicker;
  final String headline;
  final String subheadline;
  final String highlight;
  final WeatherMood defaultWeather;
}

class AdCopyBank {
  static const List<String> weekdayNames = [
    'Segunda-feira',
    'Terça-feira',
    'Quarta-feira',
    'Quinta-feira',
    'Sexta-feira',
    'Sábado',
    'Domingo',
  ];

  static const List<String> weekdayShort = [
    'Seg',
    'Ter',
    'Qua',
    'Qui',
    'Sex',
    'Sáb',
    'Dom',
  ];

  static String weekdayName(int weekday) =>
      weekdayNames[(weekday - 1).clamp(0, 6)];

  static String weekdayAbbr(int weekday) =>
      weekdayShort[(weekday - 1).clamp(0, 6)];

  /// Retorna a segunda-feira (00:00 local) da semana que contém [date].
  static DateTime mondayOf(DateTime date) =>
      DateTime(date.year, date.month, date.day - (date.weekday - 1));

  /// Identificador estável da semana no formato `YYYY-MM-DD` da segunda-feira.
  static String weekKeyFor(DateTime date) {
    final monday = mondayOf(date);
    final y = monday.year.toString().padLeft(4, '0');
    final m = monday.month.toString().padLeft(2, '0');
    final d = monday.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Semente determinística semanal que gira as artes a cada nova semana.
  static int weekSeed(DateTime monday) {
    final utcMonday = DateTime.utc(monday.year, monday.month, monday.day);
    final epochMonday = DateTime.utc(2024, 1, 1);
    return (utcMonday.difference(epochMonday).inDays ~/ 7).abs();
  }

  static const Map<int, List<AdCopyTemplate>> _byWeekday = {
    1: [
      AdCopyTemplate(
        kicker: 'SEGUNDA DE RENOVAÇÃO',
        headline: 'Comece a semana com a marquinha em dia',
        subheadline:
            'A luz certa da manhã para renovar a autoestima e sair iluminada.',
        highlight: 'Agenda aberta esta semana',
        defaultWeather: WeatherMood.sunny,
      ),
      AdCopyTemplate(
        kicker: 'BOM DIA, SEGUNDA',
        headline: 'Venha reativar sua melanina',
        subheadline:
            'Bronzeamento natural com cuidado, técnica e acabamento impecável.',
        highlight: 'Atendimento por agendamento',
        defaultWeather: WeatherMood.strongSun,
      ),
      AdCopyTemplate(
        kicker: 'NOVA SEMANA • NOVO BRILHO',
        headline: 'Sua cor dourada começa hoje',
        subheadline:
            'Garanta seu horário logo no início da semana e aproveite os melhores dias de sol.',
        highlight: 'Reserve sua maca pelo WhatsApp',
        defaultWeather: WeatherMood.hotDay,
      ),
      AdCopyTemplate(
        kicker: 'SEGUNDA ENSOLARADA',
        headline: 'Autoestima lá em cima desde segunda',
        subheadline:
            'Um momento só seu ao sol para cuidar da pele e valorizar sua beleza.',
        highlight: 'Horários disponíveis esta semana',
        defaultWeather: WeatherMood.sunny,
      ),
    ],
    2: [
      AdCopyTemplate(
        kicker: 'TERÇA DE SOL & CUIDADO',
        headline: 'O sol chamou para o seu bronze natural',
        subheadline:
            'Tempo ideal para uma marquinha linda, uniforme e cheia de brilho.',
        highlight: 'Atendimento por agendamento',
        defaultWeather: WeatherMood.strongSun,
      ),
      AdCopyTemplate(
        kicker: 'TERÇA DOURADA',
        headline: 'Pele iluminada e marquinha perfeita',
        subheadline:
            'Protocolo natural personalizado para o seu tom de pele e o clima do dia.',
        highlight: 'Consulte os horários de amanhã',
        defaultWeather: WeatherMood.sunny,
      ),
      AdCopyTemplate(
        kicker: 'ATENDIMENTO AMANHÃ',
        headline: 'Que tal separar um tempo só para você?',
        subheadline:
            'Sol na medida certa e acompanhamento em cada virada para um resultado lindo.',
        highlight: 'Vagas abertas para quarta',
        defaultWeather: WeatherMood.hotDay,
      ),
      AdCopyTemplate(
        kicker: 'MELANINA ATIVADA',
        headline: 'Bronze que destaca sua beleza natural',
        subheadline:
            'Conforto, hidratação e atenção em cada detalhe do seu atendimento.',
        highlight: 'Agende agora pelo WhatsApp',
        defaultWeather: WeatherMood.partlyCloudy,
      ),
    ],
    3: [
      AdCopyTemplate(
        kicker: 'QUARTA NO MEIO DA SEMANA',
        headline: 'Pausa merecida sob o sol de hoje',
        subheadline:
            'Recarregue as energias no meio da semana e saia com a cor do verão.',
        highlight: 'Atendimento por agendamento',
        defaultWeather: WeatherMood.sunny,
      ),
      AdCopyTemplate(
        kicker: 'ATENDIMENTO AMANHÃ',
        headline: 'Prepare o bronze para o fim de semana',
        subheadline:
            'Quem garante o horário na quarta já chega sexta pronta para brilhar.',
        highlight: 'Vagas para quinta e sexta',
        defaultWeather: WeatherMood.strongSun,
      ),
      AdCopyTemplate(
        kicker: 'QUARTA DE MARQUINHA',
        headline: 'Venha reativar sua melanina',
        subheadline:
            'Cada virada acompanhada de perto para uma marquinha nítida e natural.',
        highlight: 'Garanta sua vaga hoje',
        defaultWeather: WeatherMood.hotDay,
      ),
      AdCopyTemplate(
        kicker: 'CLIMA DE BRONZE',
        headline: 'Dia perfeito para realçar sua cor',
        subheadline:
            'Cuidado profissional do início ao fim para uma pele macia e dourada.',
        highlight: 'Pacotes especiais disponíveis',
        defaultWeather: WeatherMood.partlyCloudy,
      ),
    ],
    4: [
      AdCopyTemplate(
        kicker: 'QUINTA • QUASE SEXTA',
        headline: 'Marquinha pronta antes do fim de semana',
        subheadline:
            'Ainda dá tempo de garantir sua cor dourada para curtir sexta e sábado.',
        highlight: 'Últimas vagas da semana',
        defaultWeather: WeatherMood.strongSun,
      ),
      AdCopyTemplate(
        kicker: 'ATENDIMENTO AMANHÃ',
        headline: 'Sexta pede pele dourada e radiante',
        subheadline:
            'Chame no WhatsApp para reservar sua maca e aproveitar o sol de amanhã.',
        highlight: 'Atendimento amanhã',
        defaultWeather: WeatherMood.sunny,
      ),
      AdCopyTemplate(
        kicker: 'QUINTA DE SOL',
        headline: 'O brilho que transforma qualquer look',
        subheadline:
            'Bronzeamento natural com respeito ao seu tempo e emissão solar do dia.',
        highlight: 'Agende seu horário',
        defaultWeather: WeatherMood.hotDay,
      ),
      AdCopyTemplate(
        kicker: 'TBT DA MARQUINHA PERFEITA',
        headline: 'Saudade daquela cor de verão?',
        subheadline:
            'Venha renovar o bronze e se sentir ainda mais poderosa nesta semana.',
        highlight: 'Consulte nossos pacotes',
        defaultWeather: WeatherMood.sunny,
      ),
    ],
    5: [
      AdCopyTemplate(
        kicker: 'SEXTOU COM MARQUINHA',
        headline: 'Hoje é dia de brilhar com bronze natural',
        subheadline:
            'Sol aberto, clima bom e a marquinha perfeita para curtir o fim de semana.',
        highlight: 'Vagas para amanhã (sábado)',
        defaultWeather: WeatherMood.strongSun,
      ),
      AdCopyTemplate(
        kicker: 'ATENDIMENTO AMANHÃ',
        headline: 'Sábado de sol merece cor de verão',
        subheadline:
            'Garanta já sua maca para amanhã — os horários de sábado esgotam rápido!',
        highlight: 'Últimos horários de sábado',
        defaultWeather: WeatherMood.weekendSun,
      ),
      AdCopyTemplate(
        kicker: 'SEXTA DOURADA',
        headline: 'Venha reativar sua melanina hoje',
        subheadline:
            'Feche a semana cuidando de você em um espaço acolhedor e profissional.',
        highlight: 'Atendimento por agendamento',
        defaultWeather: WeatherMood.hotDay,
      ),
      AdCopyTemplate(
        kicker: 'RITMO DE FIM DE SEMANA',
        headline: 'Sua melhor versão começa ao sol',
        subheadline:
            'Bronze natural, pele hidratada e resultado marcante desde a primeira sessão.',
        highlight: 'Chame no WhatsApp agora',
        defaultWeather: WeatherMood.sunny,
      ),
    ],
    6: [
      AdCopyTemplate(
        kicker: 'SÁBADO DE SOL PLENO',
        headline: 'Bom dia! Pronta para a cor do verão?',
        subheadline:
            'O dia mais esperado da semana para relaxar e sair com a marquinha impecável.',
        highlight: 'Atendimento por agendamento',
        defaultWeather: WeatherMood.weekendSun,
      ),
      AdCopyTemplate(
        kicker: 'SÁBADO DE BRONZE NATURAL',
        headline: 'Sol, cuidado e marquinha definida',
        subheadline:
            'Aproveite o fim de semana para renovar o bronze e a confiança.',
        highlight: 'Consulte disponibilidade',
        defaultWeather: WeatherMood.strongSun,
      ),
      AdCopyTemplate(
        kicker: 'FIM DE SEMANA DOURADO',
        headline: 'O sol de sábado está esperando por você',
        subheadline:
            'Bronzeamento natural com técnica, segurança e muito carinho.',
        highlight: 'Agende pelo WhatsApp',
        defaultWeather: WeatherMood.hotDay,
      ),
      AdCopyTemplate(
        kicker: 'SÁBADO DE AUTOESTIMA',
        headline: 'Porque você merece brilhar todo dia',
        subheadline:
            'Reserve também seu pacote e mantenha a marquinha viva o mês inteiro.',
        highlight: 'Pacotes com valor especial',
        defaultWeather: WeatherMood.weekendSun,
      ),
    ],
    7: [
      AdCopyTemplate(
        kicker: 'DOMINGO DE SOL',
        headline: 'Domingo também é dia de marquinha',
        subheadline:
            'Aproveite o dia livre para relaxar ao sol e sair com o bronze renovado.',
        highlight: 'Atendimento neste domingo',
        defaultWeather: WeatherMood.weekendSun,
      ),
      AdCopyTemplate(
        kicker: 'DOMINGO ABERTO PARA VOCÊ',
        headline: 'Seu momento de bronze é hoje',
        subheadline:
            'Sol, cuidado e tranquilidade para fechar a semana com a pele dourada.',
        highlight: 'Consulte os horários de hoje',
        defaultWeather: WeatherMood.strongSun,
      ),
      AdCopyTemplate(
        kicker: 'DOMINGO DOURADO',
        headline: 'Venha pegar sua cor neste domingo',
        subheadline:
            'Bronzeamento natural com cada virada acompanhada de perto, do início ao fim.',
        highlight: 'Garanta sua maca para hoje',
        defaultWeather: WeatherMood.hotDay,
      ),
      AdCopyTemplate(
        kicker: 'DOMINGO DE DESCANSO',
        headline: 'Descanse e planeje seu próximo bronze',
        subheadline:
            'Escolha com calma o melhor dia da semana para renovar sua marquinha.',
        highlight: 'Agenda da semana aberta',
        defaultWeather: WeatherMood.partlyCloudy,
      ),
      AdCopyTemplate(
        kicker: 'DOMINGO É DIA DE BRONZE',
        headline: 'Troque o sofá pelo sol e saia radiante',
        subheadline:
            'Domingo é um dos dias mais procurados. Chame cedo para conseguir seu horário.',
        highlight: 'Vagas limitadas neste domingo',
        defaultWeather: WeatherMood.strongSun,
      ),
      AdCopyTemplate(
        kicker: 'FIM DE SEMANA COM MARQUINHA',
        headline: 'O domingo perfeito começa ao sol',
        subheadline:
            'Relaxe, cuide de você e comece a semana com a autoestima lá em cima.',
        highlight: 'Atendimento por agendamento',
        defaultWeather: WeatherMood.sunny,
      ),
      AdCopyTemplate(
        kicker: 'SOL DE DOMINGO',
        headline: 'Feche a semana com a marquinha em dia',
        subheadline:
            'Pele iluminada, hidratação e técnica para um resultado bonito e natural.',
        highlight: 'Chame no WhatsApp e venha hoje',
        defaultWeather: WeatherMood.weekendSun,
      ),
      AdCopyTemplate(
        kicker: 'SEMANA NOVA CHEGANDO',
        headline: 'Que tal começar a segunda bronzeada?',
        subheadline:
            'Reserve hoje mesmo seu horário e comece a semana com tudo.',
        highlight: 'Horários abertos para segunda',
        defaultWeather: WeatherMood.sunny,
      ),
    ],
  };

  /// Frases de domingo até a versão 2.9, que tratavam o dia como fechado.
  /// Só servem para reconhecer e trocar as que ficaram salvas.
  static const List<AdCopyTemplate> _retiredSunday = [
    AdCopyTemplate(
      kicker: 'DOMINGO • AGENDA DA SEMANA',
      headline: 'Já garantiu seu bronze para esta semana?',
      subheadline:
          'Agenda aberta de segunda a sábado. Escolha seu melhor dia e horário!',
      highlight: 'Atendimento amanhã',
    ),
    AdCopyTemplate(
      kicker: 'PLANEJE SUA SEMANA',
      headline: 'Comece amanhã cuidando da sua beleza',
      subheadline:
          'Reserve sua maca ainda hoje e comece a segunda-feira com tudo.',
      highlight: 'Agenda aberta pelo WhatsApp',
    ),
    AdCopyTemplate(
      kicker: 'DOMINGO DE DESCANSO',
      headline: 'Semana nova, marquinha renovada',
      subheadline:
          'Aproveite nossos pacotes personalizados para manter o bronze sempre em dia.',
      highlight: 'Horários abertos para segunda',
    ),
    AdCopyTemplate(
      kicker: 'ATENDIMENTO AMANHÃ',
      headline: 'Venha reativar sua melanina nesta semana',
      subheadline:
          'Nosso espaço esperando por você com qualidade e profissionalismo.',
      highlight: 'Agende seu horário',
    ),
  ];

  static List<AdCopyTemplate> copiesForWeekday(int weekday) =>
      _byWeekday[weekday.clamp(1, 7)]!;

  /// Avisos de que não haverá atendimento. A frase principal sempre diz isso
  /// por inteiro: em alguns formatos o texto complementar não aparece.
  static List<AdCopyTemplate> closedCopies(int weekday) {
    final name = weekdayName(weekday).toLowerCase();
    final thisDay = '${weekday >= 6 ? 'neste' : 'nesta'} $name';
    final start = 'N${thisDay.substring(1)}';
    return [
      AdCopyTemplate(
        kicker: 'AVISO IMPORTANTE',
        headline: '$start não haverá atendimento',
        subheadline:
            'Agradecemos a compreensão. Escolha outro dia e garanta seu horário com a gente.',
        highlight: 'Agende para outro dia',
      ),
      AdCopyTemplate(
        kicker: 'ESPAÇO FECHADO',
        headline: '$start não vamos abrir',
        subheadline:
            'Chame no WhatsApp para ver os próximos dias disponíveis e deixar seu bronze marcado.',
        highlight: 'Consulte os próximos horários',
      ),
      AdCopyTemplate(
        kicker: 'PAUSA PARA DESCANSO',
        headline: '$start não teremos bronze',
        subheadline:
            'Uma pausa para recarregar as energias e voltar com todo o cuidado que você merece.',
        highlight: 'Voltamos em breve',
      ),
      AdCopyTemplate(
        kicker: 'AVISO DE AGENDA',
        headline: 'O espaço estará fechado $thisDay',
        subheadline:
            'Aproveite para planejar com calma a sua próxima marquinha.',
        highlight: 'Reserve seu próximo horário',
      ),
      AdCopyTemplate(
        kicker: 'FERIADO',
        headline: 'Feriado: não haverá atendimento $thisDay',
        subheadline:
            'Desejamos um ótimo descanso. Chame no WhatsApp para marcar outro dia.',
        highlight: 'Agende para depois do feriado',
      ),
    ];
  }

  /// Aviso sugerido ao fechar o dia. Varia ao longo da semana e deixa o de
  /// feriado, que nem sempre se aplica, só para quem toca em "Nova frase".
  static AdCopyTemplate closedCopyFor(int weekday) {
    final options = closedCopies(weekday);
    return options[(weekday - 1) % (options.length - 1)];
  }

  static bool _uses(DayAdDraft draft, AdCopyTemplate copy) =>
      copy.kicker == draft.kicker &&
      copy.headline == draft.headline &&
      copy.subheadline == draft.subheadline &&
      copy.highlight == draft.highlight;

  /// Se o rascunho ainda traz, sem nenhuma edição, uma frase aposentada.
  static bool hasRetiredText(DayAdDraft draft) =>
      draft.weekday == 7 && _retiredSunday.any((copy) => _uses(draft, copy));

  /// Se os textos do rascunho citam [day], pelo nome ou como "amanhã".
  static bool mentionsDay(DayAdDraft draft, DateTime day) {
    final text = [
      draft.kicker,
      draft.headline,
      draft.subheadline,
      draft.highlight,
    ].join(' ').toLowerCase();
    final date = draft.date;
    return text.contains(
          weekdayName(day.weekday).split('-').first.toLowerCase(),
        ) ||
        (text.contains('amanhã') &&
            DateTime(date.year, date.month, date.day + 1) == day);
  }

  /// Se os textos do rascunho não são uma das frases prontas daquele dia.
  static bool hasCustomText(DayAdDraft draft) =>
      !hasRetiredText(draft) &&
      !(draft.closed
              ? closedCopies(draft.weekday)
              : copiesForWeekday(draft.weekday))
          .any((copy) => _uses(draft, copy));

  /// Aviso seguinte ao que está no rascunho, ou o primeiro se foi digitado.
  static AdCopyTemplate nextClosedCopy(DayAdDraft draft) {
    final options = closedCopies(draft.weekday);
    final current = options.indexWhere((copy) => _uses(draft, copy));
    return options[(current + 1) % options.length];
  }

  /// Ordem dos estilos ao longo dos dias, alternando ilustrados e clássicos.
  /// "Foto do Dia" fica de fora porque depende de uma foto escolhida.
  static const List<AdStyle> _styleRotation = [
    AdStyle.beach,
    AdStyle.boutique,
    AdStyle.bikiniLine,
    AdStyle.solar,
    AdStyle.pool,
    AdStyle.blackGold,
    AdStyle.summer,
    AdStyle.tropical,
    AdStyle.mannequin,
    AdStyle.palms,
  ];

  /// Gera os 7 rascunhos automáticos para a semana que começa em [monday].
  static List<DayAdDraft> generateWeek(
    DateTime monday, {
    BrandProfile brand = BrandProfile.defaults,
  }) {
    final start = mondayOf(monday);
    final key = weekKeyFor(start);
    final seed = weekSeed(start);

    return List.generate(7, (i) {
      final weekday = i + 1;
      final date = DateTime(start.year, start.month, start.day + i);
      final copies = copiesForWeekday(weekday);
      final copyIndex = (seed + i) % copies.length;
      final copy = copies[copyIndex];
      // A sequência continua de uma semana para a outra: não repete estilo
      // dentro da semana e passa por todos a cada duas.
      final style = _styleRotation[(seed * 7 + i) % _styleRotation.length];
      return DayAdDraft(
        weekKey: key,
        weekday: weekday,
        date: date,
        style: style,
        format: AdFormat.story,
        weather: copy.defaultWeather,
        kicker: copy.kicker,
        headline: copy.headline,
        subheadline: copy.subheadline,
        highlight: copy.highlight,
        copyIndex: copyIndex,
        showExtraServices:
            style == AdStyle.blackGold && brand.showExtraServices,
      );
    });
  }

  /// Gera uma legenda pronta para acompanhar o post no WhatsApp / Instagram / Facebook.
  static String buildCaption(DayAdDraft draft, BrandProfile brand) {
    final tempText = draft.temperatureC != null
        ? ' (${draft.temperatureC}°C)'
        : '';
    final brandTag = brand.brandName.replaceAll(
      RegExp(r'[^\p{L}\p{N}_]+', unicode: true),
      '',
    );
    final hashtags = [
      if (brandTag.isNotEmpty) '#$brandTag',
      '#BronzeamentoNatural',
      '#MarquinhaPerfeita',
    ].join(' ');
    final lines = <String>[
      '${draft.closed ? '📢' : '☀️'} ${draft.headline}',
      if (draft.subheadline.trim().isNotEmpty) draft.subheadline.trim(),
      '',
      if (draft.highlight.trim().isNotEmpty) '✨ ${draft.highlight.trim()}',
      if (draft.closed)
        '📅 Fechado — ${weekdayName(draft.weekday)}'
      else
        '🌤️ ${draft.weather.badgeText}$tempText — ${weekdayName(draft.weekday)}',
      if (brand.whatsapp.trim().isNotEmpty)
        '📲 ${brand.cta}: ${brand.whatsapp.trim()}',
      if (brand.cleanInstagram.isNotEmpty) '📸 ${brand.cleanInstagram}',
      '',
      hashtags,
    ];
    return lines.join('\n');
  }
}
