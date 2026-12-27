import 'dart:async';
import 'package:agendador_bronzeamento/database/models/bronze_package.dart';
import 'package:agendador_bronzeamento/database/models/client.dart';
import 'package:agendador_bronzeamento/database/models/turn_preset.dart';
import 'package:agendador_bronzeamento/timers/session.dart';
import 'package:agendador_bronzeamento/timers/timer_controller.dart';
import 'package:agendador_bronzeamento/views/beds/widgets/session_fields.dart';
import 'package:agendador_bronzeamento/views/components.dart';
import 'package:agendador_bronzeamento/views/home.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

List<TurnPreset> _presetsFor(TurnPresetKind kind) =>
    Get.isRegistered<TurnPresetController>()
    ? Get.find<TurnPresetController>().forKind(kind)
    : const [];

BronzePackage? _packageOf(Session s) =>
    s.packageId != null && Get.isRegistered<PackageController>()
    ? Get.find<PackageController>().findById(s.packageId!)
    : null;

String _packageTag(Session s) {
  final pkg = _packageOf(s);
  return pkg == null
      ? 'Pacote'
      : 'Pacote ${(pkg.usedBronzes + 1).clamp(1, pkg.totalBronzes)}/${pkg.totalBronzes}';
}

Future<void> _run(BuildContext context, Future<void> Function() task) async {
  // O cartão sai da tela quando a maca muda de estado; o aviso, não.
  final messenger = ScaffoldMessenger.of(context);
  try {
    await task();
  } catch (error) {
    final text = TimerController.describe(error);
    if (context.mounted && ModalRoute.of(context) is PopupRoute) {
      // Aberto na folha da maca, que cobriria o aviso do rodapé.
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Entendi'),
            ),
          ],
        ),
      );
    } else if (messenger.mounted) {
      showMessage(messenger, text);
    }
  }
}

Future<void> _advance(BuildContext context, Session s) {
  final messenger = ScaffoldMessenger.of(context);
  return _run(context, () async {
    final pkg = s.last ? _packageOf(s) : null;
    await Get.find<TimerController>().advance(s);
    if (!s.last || !messenger.mounted) return;
    if (pkg == null) {
      showMessage(messenger, 'Bronze salvo no histórico.');
      return;
    }
    final seq = (pkg.usedBronzes + 1).clamp(1, pkg.totalBronzes);
    showMessage(
      messenger,
      seq >= pkg.totalBronzes
          ? 'Bronze salvo — pacote concluído ($seq/${pkg.totalBronzes})!'
          : 'Bronze salvo (Pacote $seq/${pkg.totalBronzes}).',
    );
  });
}

Future<void> _stop(
  BuildContext context,
  Session s,
  Client client, {
  required bool discard,
}) => _run(context, () async {
  final accepted = await confirm(
    context,
    discard ? 'Cancelar maca ${s.bed}?' : 'Encerrar a virada ${s.turn}?',
    discard
        ? 'A sessão de ${client.name} será descartada sem salvar o bronze.'
        : 'O alarme desta virada será cancelado e o tempo restante será descartado.',
    discard ? 'Descartar sessão' : 'Encerrar virada',
    destructive: discard,
  );
  if (accepted) await Get.find<TimerController>().stop(s, discard: discard);
});

Future<void> _openSheet(BuildContext context, Session s, Client client) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      routeSettings: const RouteSettings(name: HomeController.bedSheetRoute),
      builder: (_) => _BedSheet(sessionId: s.id, client: client),
    );

class _Header extends StatelessWidget {
  const _Header({required this.session, required this.client});
  final Session session;
  final Client client;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        ClientAvatar(client),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                client.name,
                style: theme.textTheme.titleMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 2,
                children: [
                  Text(
                    'Maca ${session.bed} • Virada ${session.turn} de ${session.turns}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (session.packageId != null)
                    Get.isRegistered<PackageController>()
                        ? Obx(() => Tag(_packageTag(session)))
                        : const Tag('Pacote'),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Maca que espera uma decisão: iniciar a próxima virada ou salvar o bronze.
class BedCard extends StatelessWidget {
  const BedCard({super.key, required this.session, required this.client});
  final Session session;
  final Client client;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: scheme.primary, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: _Header(session: session, client: client),
                ),
                IconButton(
                  tooltip: 'Opções da maca ${session.bed}',
                  onPressed: () => _openSheet(context, session, client),
                  icon: const Icon(Icons.more_vert_rounded),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _NextAction(session: session),
          ],
        ),
      ),
    );
  }
}

/// O que fazer agora. Aparece no cartão e na folha da maca.
class _NextAction extends StatelessWidget {
  const _NextAction({required this.session});
  final Session session;

  @override
  Widget build(BuildContext context) {
    final timers = Get.find<TimerController>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final s = session;
    final next = s.nextStep;
    final nextSeconds = s.nextTurnSeconds;

    Future<void> choose(int seconds) =>
        _run(context, () => timers.updateTurnDuration(s, s.turn + 1, seconds));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            s.last ? 'Bronze concluído' : 'Hora de virar',
            style: theme.textTheme.headlineMedium?.copyWith(
              fontSize: 23,
              color: scheme.primary,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Icon(
              next == null
                  ? Icons.check_circle_outline_rounded
                  : turnStageIcon(next.stage),
              size: 20,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                next == null
                    ? 'Todas as viradas concluídas'
                    : 'Próxima: ${next.label}',
                style: theme.textTheme.bodyLarge,
              ),
            ),
          ],
        ),
        if (next != null && nextSeconds != null) ...[
          const SizedBox(height: 10),
          Obx(() {
            final saved = _presetsFor(next.presetKind);
            final options = saved.isNotEmpty
                ? saved.map((p) => p.seconds).toSet().toList()
                : next.presetKind == TurnPresetKind.cadeira
                ? TurnPreset.defaultCadeiraSeconds.toList()
                : TurnPreset.defaultMacaSeconds.toList();
            options.sort();
            final custom = !options.contains(nextSeconds);
            return Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final seconds in options)
                  ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(formatCompactTurnDuration(seconds)),
                    selected: nextSeconds == seconds,
                    onSelected: (_) => choose(seconds),
                  ),
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    custom
                        ? 'Outro: ${formatCompactTurnDuration(nextSeconds)}'
                        : 'Outro',
                  ),
                  selected: custom,
                  onSelected: (_) async {
                    final chosen = await openTurnDurationForm(
                      context,
                      title: 'Próxima virada',
                      step: next.label,
                      initialSeconds: nextSeconds,
                      kind: next.presetKind,
                      stagePresets: saved,
                    );
                    if (chosen != null && context.mounted) await choose(chosen);
                  },
                ),
              ],
            );
          }),
        ],
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => _advance(context, s),
          icon: Icon(s.last ? Icons.check : Icons.play_arrow_rounded),
          label: Text(
            nextSeconds == null
                ? s.actionLabel
                : '${s.actionLabel} • ${formatCompactTurnDuration(nextSeconds)}',
          ),
        ),
      ],
    );
  }
}

/// Maca com a virada em andamento: só o que se lê de longe.
class BedRow extends StatelessWidget {
  const BedRow({
    super.key,
    required this.session,
    required this.client,
    required this.now,
  });
  final Session session;
  final Client client;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final s = session;
    final remaining = s.remaining(now);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openSheet(context, s, client),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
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
                          client.name,
                          style: theme.textTheme.titleMedium,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'Maca ${s.bed} • Virada ${s.turn} de ${s.turns}',
                          style: muted,
                        ),
                        if (s.currentStep != null)
                          Text(s.currentStep!.shortLabel, style: muted),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        countdownText(remaining),
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: scheme.tertiary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        'às ${TimeOfDay.fromDateTime(s.deadline!.toLocal()).format(context)}',
                        style: muted,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                minHeight: 5,
                borderRadius: BorderRadius.circular(8),
                color: scheme.tertiary,
                backgroundColor: scheme.surfaceContainerHighest,
                stopIndicatorRadius: 0,
                value: 1 - remaining / s.seconds,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TurnProgress extends StatelessWidget {
  const _TurnProgress({required this.session, required this.remaining});
  final Session session;
  final int remaining;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final s = session;
    return Column(
      children: [
        Row(
          children: [
            for (var i = 1; i <= s.turns; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: i == s.turns
                        ? 0
                        : (s.turns > 2 && i.isEven ? 10 : 4),
                  ),
                  child: LinearProgressIndicator(
                    minHeight: 7,
                    borderRadius: BorderRadius.circular(8),
                    color: scheme.tertiary,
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
        if (s.turns == Session.defaultTurns) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              for (final (i, title) in const [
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
                      color: (s.turn - 1) ~/ 2 == i
                          ? scheme.tertiary
                          : scheme.onSurfaceVariant,
                      fontWeight: (s.turn - 1) ~/ 2 == i
                          ? FontWeight.w700
                          : FontWeight.w400,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Tudo sobre uma maca: tempo atual, próximas viradas, encerrar e cancelar.
class _BedSheet extends StatefulWidget {
  const _BedSheet({required this.sessionId, required this.client});
  final int sessionId;
  final Client client;
  @override
  State<_BedSheet> createState() => _BedSheetState();
}

class _BedSheetState extends State<_BedSheet> {
  final timers = Get.find<TimerController>();
  late final Worker _worker;

  @override
  void initState() {
    super.initState();
    // Bronze salvo ou maca cancelada, inclusive pela tela bloqueada.
    // Ao recarregar, a lista passa vazia por um instante: confira só no fim.
    _worker = ever(timers.sessions, (_) => scheduleMicrotask(_closeIfGone));
  }

  void _closeIfGone() {
    if (mounted && timers.sessions.every((s) => s.id != widget.sessionId)) {
      closePage<void>(context);
    }
  }

  @override
  void dispose() {
    _worker.dispose();
    super.dispose();
  }

  Future<void> _adjust(Session s, int remaining) => _run(
    context,
    () => timers.adjustCurrentTurn(s, remaining.clamp(1, 86399)),
  );

  Future<void> _editUpcoming(Session s, int turn) async {
    final step = TurnStep.forTurn(turn);
    final kind = TurnStep.kindForTurn(turn);
    final chosen = await openTurnDurationForm(
      context,
      title: 'Virada $turn',
      step: step?.label,
      initialSeconds: s.durationForTurn(turn),
      kind: kind,
      stagePresets: _presetsFor(kind),
    );
    if (chosen == null || !mounted) return;
    await _run(context, () => timers.updateTurnDuration(s, turn, chosen));
  }

  Widget _current(BuildContext context, Session s, int remaining) {
    final theme = Theme.of(context);
    final step = s.currentStep;
    final kind = step?.presetKind ?? TurnPresetKind.maca;
    final chair = kind == TurnPresetKind.cadeira;
    final delta = chair ? 120 : 300;
    final label = chair ? '2m' : '5m';
    final end = s.deadline!.toLocal();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          countdownText(remaining),
          style: theme.textTheme.headlineMedium?.copyWith(
            fontSize: 32,
            color: theme.colorScheme.tertiary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        if (step != null)
          Text(
            '${step.label} • ${formatTurnDuration(s.seconds)}',
            style: theme.textTheme.bodyLarge,
          ),
        Text(
          'Alerta às ${TimeOfDay.fromDateTime(end).format(context)}:${end.second.toString().padLeft(2, "0")}',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 14),
        _TurnProgress(session: s, remaining: remaining),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonal(
              onPressed: remaining > 60
                  ? () => _adjust(s, (remaining - delta).clamp(60, 86399))
                  : null,
              child: Text('− $label'),
            ),
            FilledButton.tonal(
              onPressed: remaining < 86399
                  ? () => _adjust(s, remaining + delta)
                  : null,
              child: Text('+ $label'),
            ),
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 52)),
              onPressed: () async {
                final chosen = await openTurnDurationForm(
                  context,
                  title: 'Tempo restante',
                  step: step?.label ?? 'Virada ${s.turn}',
                  initialSeconds: remaining,
                  kind: kind,
                  stagePresets: _presetsFor(kind),
                );
                if (chosen != null && mounted) await _adjust(s, chosen);
              },
              child: const Text('Outro tempo'),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Obx(() {
      final s = timers.sessions.firstWhereOrNull(
        (x) => x.id == widget.sessionId,
      );
      if (s == null) return const SizedBox.shrink();
      final remaining = s.remaining(timers.now.value);
      final running = remaining > 0;
      // Com a virada vencida, o tempo da próxima já se escolhe logo acima.
      final upcoming = [
        for (var t = s.turn + (running ? 1 : 2); t <= s.turns; t++) t,
      ];
      final list = SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(session: s, client: widget.client),
            const SizedBox(height: 16),
            if (running)
              _current(context, s, remaining)
            else
              _NextAction(session: s),
            if (upcoming.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(
                running ? 'Próximas viradas' : 'Viradas seguintes',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (final t in upcoming)
                      ListTile(
                        dense: true,
                        leading: Icon(
                          turnStageIcon(
                            TurnStep.forTurn(t)?.stage ?? TurnStage.maca,
                          ),
                          color: scheme.primary,
                        ),
                        title: Text(
                          '$t • ${TurnStep.forTurn(t)?.label ?? "Virada $t"}',
                        ),
                        trailing: Text(
                          formatTurnDuration(s.durationForTurn(t)),
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: scheme.primary,
                          ),
                        ),
                        onTap: () => _editUpcoming(s, t),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
      // Encerrar e cancelar ficam à vista mesmo com muitas viradas na lista.
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(child: list),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: OverflowBar(
                alignment: MainAxisAlignment.spaceBetween,
                spacing: 8,
                overflowAlignment: OverflowBarAlignment.center,
                overflowDirection: VerticalDirection.up,
                children: [
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: scheme.error,
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: () =>
                        _stop(context, s, widget.client, discard: true),
                    child: const Text('Cancelar maca'),
                  ),
                  if (running)
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: () =>
                          _stop(context, s, widget.client, discard: false),
                      child: const Text('Encerrar virada agora'),
                    ),
                ],
              ),
            ),
          ),
        ],
      );
    });
  }
}
