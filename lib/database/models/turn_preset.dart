import 'package:agendador_bronzeamento/database/database_helper.dart';
import 'package:get/get.dart';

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

class TurnPreset {
  const TurnPreset({required this.id, required this.seconds, this.label});

  const TurnPreset.toSave({required this.seconds, this.label}) : id = -1;

  final int id;
  final int seconds;
  final String? label;

  static const List<int> defaultSeconds = [1800, 1500, 1200, 900];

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

  TurnPreset copyWith({int? id, int? seconds, String? label}) => TurnPreset(
    id: id ?? this.id,
    seconds: seconds ?? this.seconds,
    label: label ?? this.label,
  );

  factory TurnPreset.fromMap(Map<String, Object?> map) {
    final id = map['id'];
    final seconds = map['seconds'];
    final label = map['label'];
    if (id is! int || seconds is! int || label is! String?) {
      throw const FormatException('Opção de virada inválida');
    }
    return TurnPreset(
      id: id,
      seconds: seconds,
      label: label?.trim(),
    );
  }

  Map<String, Object?> toMap() {
    final cleanLabel = label?.trim();
    return {
      'seconds': seconds,
      'label': (cleanLabel == null || cleanLabel.isEmpty) ? null : cleanLabel,
    };
  }

  @override
  bool operator ==(Object other) =>
      other is TurnPreset &&
      other.id == id &&
      other.seconds == seconds &&
      other.label == label;

  @override
  int get hashCode => Object.hash(id, seconds, label);
}

class TurnPresetController extends GetxController {
  final presets = <TurnPreset>[].obs;

  Future<void> fetch() async {
    presets.assignAll(await DatabaseHelper().selectTurnPresets());
  }

  TurnPreset? findBySeconds(int seconds) {
    for (final preset in presets) {
      if (preset.seconds == seconds) return preset;
    }
    return null;
  }

  Future<TurnPreset> save(TurnPreset preset) async {
    final id = await DatabaseHelper().saveTurnPreset(preset);
    final cleanLabel = preset.label?.trim();
    final saved = TurnPreset(
      id: id,
      seconds: preset.seconds,
      label: (cleanLabel == null || cleanLabel.isEmpty) ? null : cleanLabel,
    );
    final index = presets.indexWhere((item) => item.id == saved.id);
    if (index < 0) {
      presets.add(saved);
    } else {
      presets[index] = saved;
    }
    presets.sort((a, b) => b.seconds.compareTo(a.seconds));
    return saved;
  }

  Future<void> delete(TurnPreset preset) async {
    await DatabaseHelper().deleteTurnPreset(preset.id);
    presets.removeWhere((item) => item.id == preset.id);
  }
}
