import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/timers/session.dart';
import 'package:agendador_bronzeamento/timers/timer_controller.dart';
import 'package:agendador_bronzeamento/views/beds/widgets/session_fields.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class BedCard extends StatelessWidget {
  const BedCard({super.key, required this.session, required this.client});
  final Session session;
  final Client client;

  @override
  Widget build(BuildContext context) {
    final timers = Get.find<TimerController>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final s = session;
    final localEnd = s.deadline?.toLocal();
    final step = s.currentStep;
    final nextStep = s.nextStep;

    Future<void> act({bool discard = false, bool skip = false}) async {
      try {
        if (discard || skip) {
          final accepted = await confirm(
            context,
            discard
                ? 'Cancelar maca ${s.bed}?'
                : 'Encerrar a virada ${s.turn}?',
            discard
                ? 'A sessão de ${client.name} será descartada sem salvar o bronze.'
                : 'O alarme desta virada será cancelado e o tempo restante será descartado.',
            discard ? 'Descartar sessão' : 'Encerrar virada',
            destructive: discard,
          );
          if (accepted) await timers.stop(s, discard: discard);
        } else {
          await timers.advance(s);
          if (s.last && context.mounted) {
            message(context, 'Bronze salvo no histórico.');
          }
        }
      } catch (error) {
        if (context.mounted) message(context, TimerController.describe(error));
      }
    }

    return Obx(() {
      final remaining = s.remaining(timers.now.value);
      final ready = remaining == 0;
      final color = ready ? scheme.primary : scheme.tertiary;
      return Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 12, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ClientAvatar(client),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'MACA ${s.bed.toString().padLeft(2, "0")}',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.primary,
                            letterSpacing: 1.1,
                          ),
                        ),
                        Text(
                          client.name,
                          style: theme.textTheme.titleMedium,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Opções da maca ${s.bed}',
                    onSelected: (value) =>
                        act(discard: value == 'discard', skip: value == 'skip'),
                    itemBuilder: (_) => [
                      if (!ready)
                        const PopupMenuItem(
                          value: 'skip',
                          child: Text('Encerrar virada agora'),
                        ),
                      const PopupMenuItem(
                        value: 'discard',
                        child: Text('Cancelar maca'),
                      ),
                    ],
                  ),
                ],
              ),
              if (step != null) ...[
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: ready
                          ? scheme.primaryContainer
                          : scheme.secondaryContainer.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          ready
                              ? (nextStep != null
                                    ? turnStageIcon(nextStep.stage)
                                    : Icons.check_circle_outline_rounded)
                              : turnStageIcon(step.stage),
                          size: 18,
                          color: ready
                              ? scheme.onPrimaryContainer
                              : scheme.onSecondaryContainer,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            ready
                                ? (nextStep != null
                                      ? 'Próxima: ${nextStep.label}'
                                      : 'Todas as viradas concluídas')
                                : step.label,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: ready
                                  ? scheme.onPrimaryContainer
                                  : scheme.onSecondaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    Semantics(
                      liveRegion: ready,
                      child: Text(
                        ready
                            ? (s.last ? 'Bronze concluído' : 'Hora de virar')
                            : durationText(remaining),
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontSize: ready ? 23 : 30,
                          color: color,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    Text(
                      'Virada ${s.turn} de ${s.turns}',
                      style: theme.textTheme.labelLarge,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Row(
                  children: [
                    for (var i = 1; i <= s.turns; i++)
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: i == s.turns
                                ? 0
                                : (s.turns > 2 && i % 2 == 0 ? 10 : 4),
                          ),
                          child: LinearProgressIndicator(
                            minHeight: 7,
                            borderRadius: BorderRadius.circular(8),
                            color: color,
                            backgroundColor: scheme.surfaceContainerHighest,
                            stopIndicatorRadius: 0,
                            value: i < s.turn
                                ? 1
                                : i > s.turn
                                ? 0
                                : 1 - remaining / s.seconds,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (s.turns == Session.defaultTurns) ...[
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Row(
                    children: [
                      for (final (stageIndex, title) in const [
                        'Maca',
                        'Cadeira',
                        'De bruços',
                      ].indexed)
                        Expanded(
                          child: Text(
                            title,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: (s.turn - 1) ~/ 2 == stageIndex
                                  ? color
                                  : scheme.onSurfaceVariant,
                              fontWeight: (s.turn - 1) ~/ 2 == stageIndex
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              if (ready)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilledButton.icon(
                    onPressed: () => act(),
                    icon: Icon(s.last ? Icons.check : Icons.play_arrow_rounded),
                    label: Text(s.actionLabel),
                  ),
                )
              else
                Row(
                  children: [
                    Icon(
                      Icons.notifications_active_outlined,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Alerta às ${TimeOfDay.fromDateTime(localEnd!).format(context)}:${localEnd.second.toString().padLeft(2, "0")}',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: 'Encerrar virada',
                      onPressed: () => act(skip: true),
                      icon: const Icon(Icons.skip_next_rounded),
                    ),
                  ],
                ),
            ],
          ),
        ),
      );
    });
  }
}
