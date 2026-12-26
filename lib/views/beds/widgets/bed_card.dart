import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/database/models/turn_preset.dart';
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

  List<TurnPreset> _presetsFor(TurnPresetKind kind) =>
      Get.isRegistered<TurnPresetController>()
          ? Get.find<TurnPresetController>().forKind(kind)
          : const [];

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
          final pkg =
              s.last &&
                  s.packageId != null &&
                  Get.isRegistered<PackageController>()
              ? Get.find<PackageController>().findById(s.packageId!)
              : null;
          await timers.advance(s);
          if (s.last && context.mounted) {
            if (pkg != null) {
              final nextSeq = (pkg.usedBronzes + 1).clamp(1, pkg.totalBronzes);
              message(
                context,
                nextSeq >= pkg.totalBronzes
                    ? 'Bronze salvo — pacote concluído ($nextSeq/${pkg.totalBronzes})!'
                    : 'Bronze salvo (Pacote $nextSeq/${pkg.totalBronzes}).',
              );
            } else {
              message(context, 'Bronze salvo no histórico.');
            }
          }
        }
      } catch (error) {
        if (context.mounted) message(context, TimerController.describe(error));
      }
    }

    Future<void> setNextDuration(int newSeconds) async {
      try {
        await timers.updateTurnDuration(s, s.turn + 1, newSeconds);
      } catch (error) {
        if (context.mounted) message(context, TimerController.describe(error));
      }
    }

    Future<void> editCustomNext() async {
      if (nextStep == null) return;
      final kind = nextStep.presetKind;
      final chosen = await showTurnDurationDialog(
        context,
        title: 'Próxima virada • ${nextStep.label}',
        initialSeconds: s.nextTurnSeconds ?? s.seconds,
        kind: kind,
        stagePresets: _presetsFor(kind),
      );
      if (chosen != null) await setNextDuration(chosen);
    }

    Future<void> openScheduleSheet() async {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _ActiveTimingSheet(sessionId: s.id, client: client),
      );
    }

    return Obx(() {
      final remaining = s.remaining(timers.now.value);
      final ready = remaining == 0;
      final color = ready ? scheme.primary : scheme.tertiary;
      final nextSeconds = s.nextTurnSeconds;
      final nextKind = nextStep?.presetKind ?? TurnPresetKind.maca;
      final nextPresets = _presetsFor(nextKind);
      final stagePresetSeconds = nextPresets.isNotEmpty
          ? nextPresets.map((p) => p.seconds).toList()
          : (nextKind == TurnPresetKind.cadeira
                ? TurnPreset.defaultCadeiraSeconds
                : TurnPreset.defaultMacaSeconds);
      final quickChips = stagePresetSeconds.toList()..sort();
      final activePkg =
          s.packageId != null && Get.isRegistered<PackageController>()
          ? Get.find<PackageController>().findById(s.packageId!)
          : null;
      final packageTag = s.packageId == null
          ? null
          : activePkg == null
          ? 'Pacote'
          : 'Pacote ${(activePkg.usedBronzes + 1).clamp(1, activePkg.totalBronzes)}/${activePkg.totalBronzes}';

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
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 2,
                          children: [
                            Text(
                              'MACA ${s.bed.toString().padLeft(2, "0")}',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: scheme.primary,
                                letterSpacing: 1.1,
                              ),
                            ),
                            if (packageTag != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  packageTag,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.onPrimaryContainer,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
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
                    onSelected: (value) {
                      if (value == 'timing') {
                        openScheduleSheet();
                      } else {
                        act(
                          discard: value == 'discard',
                          skip: value == 'skip',
                        );
                      }
                    },
                    itemBuilder: (_) => [
                      if (!ready || !s.last)
                        const PopupMenuItem(
                          value: 'timing',
                          child: Text('Ajustar tempos das viradas'),
                        ),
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
                                : '${step.label} • ${formatTurnDuration(s.seconds)}',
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
              if (ready && !s.last && nextSeconds != null) ...[
                const SizedBox(height: 14),
                Builder(
                  builder: (_) {
                    final shorter = stepTurnDuration(
                      currentSeconds: nextSeconds,
                      stagePresets: stagePresetSeconds,
                      kind: nextKind,
                      direction: -1,
                    );
                    final longer = stepTurnDuration(
                      currentSeconds: nextSeconds,
                      stagePresets: stagePresetSeconds,
                      kind: nextKind,
                      direction: 1,
                    );
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Tempo da próxima: ${formatTurnDuration(nextSeconds)}',
                                  style: theme.textTheme.labelLarge,
                                ),
                              ),
                              IconButton.filledTonal(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Reduzir tempo da próxima virada',
                                onPressed: shorter < nextSeconds
                                    ? () => setNextDuration(shorter)
                                    : null,
                                icon: const Icon(
                                  Icons.remove_rounded,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 4),
                              IconButton.filledTonal(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Aumentar tempo da próxima virada',
                                onPressed: longer > nextSeconds
                                    ? () => setNextDuration(longer)
                                    : null,
                                icon: const Icon(Icons.add_rounded, size: 18),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final secs in quickChips)
                                ChoiceChip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text(formatCompactTurnDuration(secs)),
                                  selected: nextSeconds == secs,
                                  onSelected: (_) => setNextDuration(secs),
                                ),
                              ActionChip(
                                visualDensity: VisualDensity.compact,
                                avatar: const Icon(
                                  Icons.edit_outlined,
                                  size: 16,
                                ),
                                label: const Text('Outro'),
                                onPressed: editCustomNext,
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
              const SizedBox(height: 14),
              if (ready)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilledButton.icon(
                    onPressed: () => act(),
                    icon: Icon(s.last ? Icons.check : Icons.play_arrow_rounded),
                    label: Text(
                      s.last || nextSeconds == null
                          ? s.actionLabel
                          : 'Próxima virada • ${formatCompactTurnDuration(nextSeconds)}',
                    ),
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
                      tooltip: 'Ajustar tempos',
                      onPressed: openScheduleSheet,
                      icon: const Icon(Icons.tune_rounded),
                    ),
                    const SizedBox(width: 4),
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

class _ActiveTimingSheet extends StatelessWidget {
  const _ActiveTimingSheet({required this.sessionId, required this.client});
  final int sessionId;
  final Client client;

  List<TurnPreset> _presetsFor(TurnPresetKind kind) =>
      Get.isRegistered<TurnPresetController>()
          ? Get.find<TurnPresetController>().forKind(kind)
          : const [];

  @override
  Widget build(BuildContext context) {
    final timers = Get.find<TimerController>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Obx(() {
      final s = timers.sessions.where((x) => x.id == sessionId).firstOrNull;
      if (s == null) return const SizedBox.shrink();
      final remaining = s.remaining(timers.now.value);
      final running = s.deadline != null && remaining > 0;
      final currentStep = s.currentStep;
      final currentKind = currentStep?.presetKind ?? TurnPresetKind.maca;
      final deltaStep = currentKind == TurnPresetKind.cadeira ? 120 : 300;
      final deltaLabel = currentKind == TurnPresetKind.cadeira ? '2m' : '5m';

      Future<void> adjustCurrent(int targetRemaining) async {
        try {
          await timers.adjustCurrentTurn(s, targetRemaining);
        } catch (error) {
          if (context.mounted) {
            message(context, TimerController.describe(error));
          }
        }
      }

      Future<void> editUpcoming(int turnNumber) async {
        final step = TurnStep.forTurn(turnNumber);
        final kind = TurnStep.kindForTurn(turnNumber);
        final chosen = await showTurnDurationDialog(
          context,
          title: step == null
              ? 'Virada $turnNumber'
              : 'Virada $turnNumber • ${step.label}',
          initialSeconds: s.durationForTurn(turnNumber),
          kind: kind,
          stagePresets: _presetsFor(kind),
        );
        if (chosen == null) return;
        try {
          await timers.updateTurnDuration(s, turnNumber, chosen);
        } catch (error) {
          if (context.mounted) {
            message(context, TimerController.describe(error));
          }
        }
      }

      return Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Tempos • Maca ${s.bed.toString().padLeft(2, "0")}',
                style: theme.textTheme.titleLarge,
              ),
              Text(
                client.name,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              if (running) ...[
                const SizedBox(height: 18),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Virada atual (${s.turn}/${s.turns}) • Restam ${durationText(remaining)}',
                          style: theme.textTheme.titleSmall,
                        ),
                        if (currentStep != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            currentStep.label,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.tonalIcon(
                              onPressed: remaining > 60
                                  ? () => adjustCurrent(
                                      (remaining - deltaStep).clamp(60, 86399),
                                    )
                                  : null,
                              icon: const Icon(Icons.remove_rounded, size: 18),
                              label: Text('− $deltaLabel'),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: remaining < 86399
                                  ? () => adjustCurrent(
                                      (remaining + deltaStep).clamp(1, 86399),
                                    )
                                  : null,
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: Text('+ $deltaLabel'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () async {
                                final chosen = await showTurnDurationDialog(
                                  context,
                                  title: 'Tempo restante da virada ${s.turn}',
                                  initialSeconds: remaining,
                                  kind: currentKind,
                                  stagePresets: _presetsFor(currentKind),
                                );
                                if (chosen != null) {
                                  await adjustCurrent(chosen);
                                }
                              },
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              label: const Text('Definir'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (!s.last) ...[
                const SizedBox(height: 18),
                Text(
                  'Próximas viradas',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                for (var t = s.turn + 1; t <= s.turns; t++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        leading: Icon(
                          turnStageIcon(
                            TurnStep.forTurn(t)?.stage ?? TurnStage.maca,
                          ),
                          color: scheme.primary,
                        ),
                        title: Text(
                          '$t • ${TurnStep.forTurn(t)?.label ?? "Virada $t"}',
                        ),
                        trailing: Chip(
                          label: Text(formatTurnDuration(s.durationForTurn(t))),
                        ),
                        onTap: () => editUpcoming(t),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      );
    });
  }
}
