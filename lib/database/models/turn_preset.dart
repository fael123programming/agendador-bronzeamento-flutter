import 'package:agendador_bronzeamento/database/database_helper.dart';
import 'package:get/get.dart';

enum TurnPresetKind {
  maca('maca', 'Maca'),
  cadeira('cadeira', 'Cadeira');

  const TurnPresetKind(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static TurnPresetKind fromDb(String? value) =>
      value == 'cadeira' ? TurnPresetKind.cadeira : TurnPresetKind.maca;
}

String formatTurnDuration(int seconds) {
  final hours = seconds ~/ 3600;
  final mins = (seconds % 3600) ~/ 60;
  final secs = seconds % 60;
  final parts = <String>[
    if (hours > 0) '${hours}h',
    if (mins > 0) '$mins min',
    if (secs > 0) '$secs s',
  ];
  return parts.isEmpty ? '0 s' : parts.join(' ');
}

String formatCompactTurnDuration(int seconds) {
  final hours = seconds ~/ 3600;
  final mins = (seconds % 3600) ~/ 60;
  final secs = seconds % 60;
  if (hours > 0 && mins == 0 && secs == 0) return '${hours}h';
  if (hours > 0 && secs == 0) return '${hours}h${mins.toString().padLeft(2, '0')}';
  if (hours == 0 && mins > 0 && secs == 0) return '${mins}m';
  if (hours == 0 && mins > 0) return '${mins}m${secs.toString().padLeft(2, '0')}s';
  if (hours == 0 && mins == 0) return '${secs}s';
  return '${hours}h${mins}m${secs}s';
}

/// Calcula o próximo passo ao reduzir (`direction < 0`) ou aumentar
/// (`direction > 0`) a duração de uma virada, seguindo primeiro as opções
/// cadastradas para o estágio (Maca/Cadeira) e depois incrementos naturais.
int stepTurnDuration({
  required int currentSeconds,
  required Iterable<int> stagePresets,
  required TurnPresetKind kind,
  required int direction,
}) {
  final sorted =
      stagePresets.where((s) => s >= 1 && s <= 86399).toSet().toList()..sort();
  final fallback = kind == TurnPresetKind.cadeira ? 120 : 300;
  if (direction > 0) {
    for (final value in sorted) {
      if (value > currentSeconds) return value;
    }
    return (currentSeconds + fallback).clamp(1, 86399);
  }
  for (final value in sorted.reversed) {
    if (value < currentSeconds) return value;
  }
  if (currentSeconds > 60) {
    return (currentSeconds - fallback).clamp(60, 86399);
  }
  return (currentSeconds - 10).clamp(1, 86399);
}

class TurnPreset {
  const TurnPreset({
    required this.id,
    required this.seconds,
    this.kind = TurnPresetKind.maca,
    this.label,
  });

  const TurnPreset.toSave({
    required this.seconds,
    this.kind = TurnPresetKind.maca,
    this.label,
  }) : id = -1;

  final int id;
  final int seconds;
  final TurnPresetKind kind;
  final String? label;

  static const List<int> defaultMacaSeconds = [1500, 1200, 900];
  static const List<int> defaultCadeiraSeconds = [720, 600];
  static const int defaultMacaDuration = 1200; // 20 min
  static const int defaultCadeiraDuration = 600; // 10 min

  int get hours => seconds ~/ 3600;
  int get mins => (seconds % 3600) ~/ 60;
  int get secs => seconds % 60;

  bool get valid => seconds >= 1 && seconds <= 86399;

  String get formattedDuration => formatTurnDuration(seconds);

  String get displayName {
    final text = label?.trim();
    if (text == null || text.isEmpty) return formattedDuration;
    return '$formattedDuration • $text';
  }

  TurnPreset copyWith({
    int? id,
    int? seconds,
    TurnPresetKind? kind,
    String? label,
  }) => TurnPreset(
    id: id ?? this.id,
    seconds: seconds ?? this.seconds,
    kind: kind ?? this.kind,
    label: label ?? this.label,
  );

  factory TurnPreset.fromMap(Map<String, Object?> map) {
    final id = map['id'];
    final seconds = map['seconds'];
    final rawKind = map['kind'];
    final label = map['label'];
    if (id is! int ||
        seconds is! int ||
        rawKind is! String? ||
        label is! String?) {
      throw const FormatException('Opção de virada inválida');
    }
    if (rawKind != null && rawKind != 'maca' && rawKind != 'cadeira') {
      throw const FormatException('Tipo de virada inválido');
    }
    return TurnPreset(
      id: id,
      seconds: seconds,
      kind: TurnPresetKind.fromDb(rawKind),
      label: label?.trim(),
    );
  }

  Map<String, Object?> toMap() {
    final cleanLabel = label?.trim();
    return {
      'kind': kind.dbValue,
      'seconds': seconds,
      'label': (cleanLabel == null || cleanLabel.isEmpty) ? null : cleanLabel,
    };
  }

  @override
  bool operator ==(Object other) =>
      other is TurnPreset &&
      other.id == id &&
      other.seconds == seconds &&
      other.kind == kind &&
      other.label == label;

  @override
  int get hashCode => Object.hash(id, seconds, kind, label);
}

class TurnPresetController extends GetxController {
  final presets = <TurnPreset>[].obs;

  Future<void> fetch() async {
    presets.assignAll(await DatabaseHelper().selectTurnPresets());
  }

  List<TurnPreset> forKind(TurnPresetKind kind) =>
      presets.where((p) => p.kind == kind).toList()
        ..sort((a, b) => b.seconds.compareTo(a.seconds));

  TurnPreset? findByKindAndSeconds(TurnPresetKind kind, int seconds) {
    for (final preset in presets) {
      if (preset.kind == kind && preset.seconds == seconds) return preset;
    }
    return null;
  }

  TurnPreset? findBySeconds(int seconds, {TurnPresetKind? kind}) {
    for (final preset in presets) {
      if (preset.seconds == seconds && (kind == null || preset.kind == kind)) {
        return preset;
      }
    }
    return null;
  }

  Future<TurnPreset> save(TurnPreset preset) async {
    final id = await DatabaseHelper().saveTurnPreset(preset);
    final cleanLabel = preset.label?.trim();
    final saved = TurnPreset(
      id: id,
      seconds: preset.seconds,
      kind: preset.kind,
      label: (cleanLabel == null || cleanLabel.isEmpty) ? null : cleanLabel,
    );
    final index = presets.indexWhere((item) => item.id == saved.id);
    if (index < 0) {
      presets.add(saved);
    } else {
      presets[index] = saved;
    }
    presets.sort((a, b) {
      final kindCmp = a.kind.index.compareTo(b.kind.index);
      return kindCmp != 0 ? kindCmp : b.seconds.compareTo(a.seconds);
    });
    return saved;
  }

  Future<void> delete(TurnPreset preset) async {
    await DatabaseHelper().deleteTurnPreset(preset.id);
    presets.removeWhere((item) => item.id == preset.id);
  }
}
