import 'package:agendador_bronzeamento/marketing/ad_models.dart';

class AdCopyTemplate {
  const AdCopyTemplate({
    required this.kicker,
    required this.headline,
    required this.subheadline,
    required this.highlight,
    this.defaultWeather = WeatherMood.sunny,
    this.defaultInfoItems = '',
    this.defaultPriceTag = '',
  });

  final String kicker;
  final String headline;
  final String subheadline;
  final String highlight;
  final WeatherMood defaultWeather;
  final String defaultInfoItems;
  final String defaultPriceTag;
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

  static const String defaultScheduleItems =
      '07:30\n08:30\n09:30\n13:30\n15:00';

  static const String defaultCareItems =
      'Esfolie a pele 24h antes da sessão\nVenha sem cremes, óleos ou perfume\nBeba bastante água e hidrate pós-sol';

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

  /// Frases comerciais prontas por categoria do Catálogo Livre.
  static const Map<CatalogTheme, List<AdCopyTemplate>> _byCatalogTheme = {
    CatalogTheme.schedule: [
      AdCopyTemplate(
        kicker: 'AGENDA DO DIA • VAGAS ABERTAS',
        headline: 'Confira nossos horários disponíveis',
        subheadline:
            'Escolha seu melhor horário e chame no WhatsApp para garantir sua maca.',
        highlight: 'Últimas vagas com sol perfeito',
        defaultWeather: WeatherMood.strongSun,
        defaultInfoItems: '07:30\n08:30\n09:30\n13:30\n15:00',
      ),
      AdCopyTemplate(
        kicker: 'ÚLTIMOS HORÁRIOS DA SEMANA',
        headline: 'Ainda dá tempo de renovar sua marquinha',
        subheadline:
            'Poucas vagas restantes para você chegar no fim de semana iluminada.',
        highlight: 'Reserve agora pelo WhatsApp',
        defaultWeather: WeatherMood.sunny,
        defaultInfoItems: '08:00\n09:00\n10:00\n14:00',
      ),
      AdCopyTemplate(
        kicker: 'AGENDA DE AMANHÃ LIBERADA',
        headline: 'Garanta sua maca para o sol de amanhã',
        subheadline:
            'Atendimento personalizado e acompanhamento completo em cada virada.',
        highlight: 'Vagas limitadas por turno',
        defaultWeather: WeatherMood.hotDay,
        defaultInfoItems: '07:30\n09:00\n10:30\n14:30',
      ),
    ],
    CatalogTheme.packages: [
      AdCopyTemplate(
        kicker: 'PACOTE VIP • MARQUINHA O MÊS TODO',
        headline: 'Combo 4 Sessões de Bronze Natural',
        subheadline:
            'Mantenha a cor dourada e definida com economia e cuidado completo.',
        highlight: 'Condição especial por tempo limitado',
        defaultWeather: WeatherMood.strongSun,
        defaultPriceTag: '4 sessões • Valor especial',
        defaultInfoItems:
            'Montagem personalizada de fita\nHidratação e ativador solar\nAcompanhamento em cada virada',
      ),
      AdCopyTemplate(
        kicker: 'OFERTA ESPECIAL DA SEMANA',
        headline: 'Seu bronze impecável do início ao fim',
        subheadline:
            'Técnica segura, produtos selecionados e resultado visível já na sessão.',
        highlight: 'Consulte valores no WhatsApp',
        defaultWeather: WeatherMood.sunny,
        defaultPriceTag: 'Combo Promocional',
        defaultInfoItems:
            'Biquíni de fita sob medida\nBanho de lua opcional\nHidratação pós-sol inclusa',
      ),
      AdCopyTemplate(
        kicker: 'PACOTE AMIGAS NO SOL',
        headline: 'Venha bronzear com sua melhor amiga',
        subheadline:
            'Um momento relaxante a duas com desconto especial para agendamentos juntos.',
        highlight: 'Chame sua amiga e agende já',
        defaultWeather: WeatherMood.weekendSun,
        defaultPriceTag: 'Desconto em dupla',
        defaultInfoItems:
            '2 macas lado a lado\nProtocolo completo de bronze\nMimo refrescante no atendimento',
      ),
    ],
    CatalogTheme.result: [
      AdCopyTemplate(
        kicker: 'RESULTADO REAL • MARQUINHA DE RESPEITO',
        headline: 'Olha a definição dessa marquinha!',
        subheadline:
            'Acabamento preciso, pele hidratada e tom dourado natural que valoriza você.',
        highlight: 'Agende a sua pelo WhatsApp',
        defaultWeather: WeatherMood.strongSun,
      ),
      AdCopyTemplate(
        kicker: 'ANTES & DEPOIS • TRANSFORMAÇÃO',
        headline: 'O poder de um bronze bem feito',
        subheadline:
            'Respeito ao tempo da sua pele para alcançar uma cor uniforme e radiante.',
        highlight: 'Quero esse resultado também',
        defaultWeather: WeatherMood.sunny,
      ),
      AdCopyTemplate(
        kicker: 'PELE DOURADA & ILUMINADA',
        headline: 'Autoestima renovada em uma sessão',
        subheadline:
            'Fita montada no detalhe para desenhar suas curvas com perfeição.',
        highlight: 'Reserve seu horário',
        defaultWeather: WeatherMood.hotDay,
      ),
    ],
    CatalogTheme.preCare: [
      AdCopyTemplate(
        kicker: 'GUIA DA CLIENTE • PRÉ-BRONZE',
        headline: 'Como preparar sua pele para o bronze',
        subheadline:
            'Seguir esses passos garante uma cor muito mais uniforme, bonita e duradoura.',
        highlight: 'Salve este post para o seu dia',
        defaultWeather: WeatherMood.sunny,
        defaultInfoItems:
            'Esfolie o corpo suavemente 24h antes\nVenha sem hidratante, óleo ou perfume\nAlimente-se bem e beba bastante água',
      ),
      AdCopyTemplate(
        kicker: 'CHECKLIST ANTES DA SESSÃO',
        headline: 'Vai bronzear amanhã? Confira as dicas!',
        subheadline:
            'Pequenos cuidados antes do sol fazem toda a diferença na fixação da marquinha.',
        highlight: 'Dúvidas? Chame no WhatsApp',
        defaultWeather: WeatherMood.strongSun,
        defaultInfoItems:
            'Evite depilação com cera no mesmo dia\nUse roupas leves e confortáveis\nTraga sua alegria que do resto cuidamos nós',
      ),
    ],
    CatalogTheme.postCare: [
      AdCopyTemplate(
        kicker: 'DICA DE ESPECIALISTA • PÓS-BRONZE',
        headline: 'Segredos para sua marquinha durar mais',
        subheadline:
            'O cuidado em casa mantém o brilho dourado e a maciez da pele por semanas.',
        highlight: 'Cuide do seu dourado todo dia',
        defaultWeather: WeatherMood.sunny,
        defaultInfoItems:
            'Capriche no hidratante corporal todos os dias\nEvite banhos muito quentes e buchas fortes\nBeba muita água e consuma betacaroteno',
      ),
      AdCopyTemplate(
        kicker: 'CUIDADO PÓS-SOL',
        headline: 'Pele hidratada é marquinha prolongada',
        subheadline:
            'Trate sua pele com carinho nas primeiras 48h após o atendimento.',
        highlight: 'Agende também sua manutenção',
        defaultWeather: WeatherMood.partlyCloudy,
        defaultInfoItems:
            'Use sabonete neutro e água morna ou fria\nHidrate duas vezes ao dia após o banho\nRenove a sessão a cada 15 ou 20 dias',
      ),
    ],
    CatalogTheme.testimonial: [
      AdCopyTemplate(
        kicker: 'ELAS AMAM • AVALIAÇÃO 5 ESTRELAS',
        headline: 'A marquinha ficou perfeita e o cuidado é impecável!',
        subheadline:
            'Me senti super acolhida do início ao fim, com atenção em cada virada.',
        highlight: 'Seja nossa próxima cliente radiante',
        defaultWeather: WeatherMood.sunny,
        defaultInfoItems: 'Cliente VIP • Bronzeamento Natural',
      ),
      AdCopyTemplate(
        kicker: 'CARINHO DE CLIENTE',
        headline: 'Nunca tive uma cor tão linda e uniforme assim!',
        subheadline:
            'Espaço maravilhoso, atendimento pontual e resultado visível já no primeiro dia.',
        highlight: 'Venha viver essa experiência',
        defaultWeather: WeatherMood.strongSun,
        defaultInfoItems: 'Avaliação verificada • 5 estrelas',
      ),
    ],
    CatalogTheme.editorial: [
      AdCopyTemplate(
        kicker: 'EDIÇÃO EXCLUSIVA • ALTO PADRÃO',
        headline: 'A arte do bronzeamento natural sob medida',
        subheadline:
            'Técnica, conforto e olhar atento a cada detalhe para realçar sua beleza única.',
        highlight: 'Experiência exclusiva • Agende já',
        defaultWeather: WeatherMood.sunny,
      ),
      AdCopyTemplate(
        kicker: 'TEMPORADA DE SOL & GLAMOUR',
        headline: 'O dourado que veste você de confiança',
        subheadline:
            'Mais do que uma marquinha: um ritual de autocuidado sob a luz do sol.',
        highlight: 'Horários exclusivos pelo WhatsApp',
        defaultWeather: WeatherMood.strongSun,
      ),
      AdCopyTemplate(
        kicker: 'ESPECIAL DE VERÃO',
        headline: 'Pronta para brilhar nos melhores momentos',
        subheadline:
            'Garanta sua pele iluminada para festas, viagens e dias inesquecíveis.',
        highlight: 'Reserve sua sessão esta semana',
        defaultWeather: WeatherMood.weekendSun,
      ),
    ],
  };

  /// Frases de domingo até a versão 2.9, que tratavam o dia como fechado.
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

  static List<AdCopyTemplate> copiesForCatalog(CatalogTheme theme) =>
      _byCatalogTheme[theme]!;

  static bool isDefaultCatalogInfo(CatalogTheme theme, String value) {
    final clean = value.trim();
    return clean.isEmpty ||
        copiesForCatalog(theme).any((c) => c.defaultInfoItems.trim() == clean);
  }

  static bool isDefaultCatalogPrice(CatalogTheme theme, String value) {
    final clean = value.trim();
    return clean.isEmpty ||
        copiesForCatalog(theme).any((c) => c.defaultPriceTag.trim() == clean);
  }

  static WeatherMood defaultWeatherFor(DayAdDraft draft) {
    if (draft.isCustom) {
      final options = copiesForCatalog(draft.customTheme);
      return options[draft.copyIndex % options.length].defaultWeather;
    }
    final options = copiesForWeekday(draft.weekday);
    return options[draft.copyIndex % options.length].defaultWeather;
  }

  /// Avisos de que não haverá atendimento.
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

  static AdCopyTemplate closedCopyFor(int weekday) {
    final options = closedCopies(weekday);
    return options[(weekday - 1) % (options.length - 1)];
  }

  static bool _uses(DayAdDraft draft, AdCopyTemplate copy) =>
      copy.kicker == draft.kicker &&
      copy.headline == draft.headline &&
      copy.subheadline == draft.subheadline &&
      copy.highlight == draft.highlight;

  static bool hasRetiredText(DayAdDraft draft) =>
      !draft.isCustom &&
      draft.weekday == 7 &&
      _retiredSunday.any((copy) => _uses(draft, copy));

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

  static bool hasCustomText(DayAdDraft draft) {
    if (draft.isCustom) {
      return !copiesForCatalog(draft.customTheme).any(
            (copy) => _uses(draft, copy),
          ) &&
          !copiesForWeekday(draft.weekday).any((copy) => _uses(draft, copy)) &&
          !closedCopies(draft.weekday).any((copy) => _uses(draft, copy));
    }
    return !hasRetiredText(draft) &&
        !(draft.closed
                ? closedCopies(draft.weekday)
                : copiesForWeekday(draft.weekday))
            .any((copy) => _uses(draft, copy));
  }

  static AdCopyTemplate nextClosedCopy(DayAdDraft draft) {
    final options = closedCopies(draft.weekday);
    final current = options.indexWhere((copy) => _uses(draft, copy));
    return options[(current + 1) % options.length];
  }

  /// Ordem dos estilos diários (luxo/editorial + traço fino minimalista).
  static const List<AdStyle> dailyStyleRotation = [
    AdStyle.editorial,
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

  /// Cria um novo rascunho pronto para o Catálogo Livre a partir do tema escolhido.
  static DayAdDraft createCatalogDraft(
    CatalogTheme theme, {
    required DateTime now,
    BrandProfile brand = BrandProfile.defaults,
    int variant = 0,
  }) {
    final copies = copiesForCatalog(theme);
    final index = variant % copies.length;
    final copy = copies[index];
    final style = theme.defaultStyle;
    final defaultPhoto = switch (theme) {
      CatalogTheme.result => CuratedPhoto.gallery.first.ref,
      _ => style.usesPhoto ? CuratedPhoto.gallery[1].ref : null,
    };
    return DayAdDraft(
      weekKey: 'catalogo',
      weekday: now.weekday,
      date: now,
      customTheme: theme,
      customTitle: theme.label,
      style: style,
      format: AdFormat.story,
      weather: copy.defaultWeather,
      kicker: copy.kicker,
      headline: copy.headline,
      subheadline: copy.subheadline,
      highlight: copy.highlight,
      copyIndex: index,
      photoPath: defaultPhoto,
      priceTag: copy.defaultPriceTag,
      infoItems: copy.defaultInfoItems,
      showWeather: theme == CatalogTheme.schedule ||
          theme == CatalogTheme.editorial ||
          theme == CatalogTheme.packages,
      showExtraServices:
          theme == CatalogTheme.packages && brand.showExtraServices,
    );
  }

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
      final style =
          dailyStyleRotation[(seed * 7 + i) % dailyStyleRotation.length];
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

  /// Gera a legenda pronta (ou retorna a legenda editada pela usuária).
  static String buildCaption(
    DayAdDraft draft,
    BrandProfile brand, {
    bool ignoreCustom = false,
  }) {
    if (!ignoreCustom &&
        !draft.closed &&
        draft.customCaption.trim().isNotEmpty) {
      return draft.customCaption.trim();
    }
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
    final infoList = draft.closed ? const <String>[] : draft.parsedInfoList;
    final lines = <String>[
      '${draft.closed ? '📢' : '☀️'} ${draft.headline}',
      if (draft.subheadline.trim().isNotEmpty) draft.subheadline.trim(),
      if (!draft.closed && draft.priceTag.trim().isNotEmpty)
        '🏷️ ${draft.priceTag.trim()}',
      if (infoList.isNotEmpty &&
          (draft.style == AdStyle.schedule ||
              draft.style == AdStyle.careGuide ||
              draft.style == AdStyle.packages)) ...[
        '',
        if (draft.style == AdStyle.schedule)
          '🕐 Horários: ${infoList.join(' • ')}'
        else
          for (final item in infoList.take(5)) '• $item',
      ],
      '',
      if (draft.highlight.trim().isNotEmpty) '✨ ${draft.highlight.trim()}',
      if (draft.closed)
        '📅 Fechado — ${weekdayName(draft.weekday)}'
      else if (draft.isCustom) ...[
        if (draft.showWeather) '🌤️ ${draft.weather.badgeText}$tempText',
      ] else if (draft.showWeather)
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
