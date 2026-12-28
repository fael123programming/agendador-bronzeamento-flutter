import 'dart:io';
import 'dart:ui' as ui;
import 'package:agendador_bronzeamento/marketing/ad_models.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

enum SocialTarget {
  instagramStory('instagram_story', 'Instagram Stories'),
  whatsapp('whatsapp', 'WhatsApp'),
  facebookStory('facebook_story', 'Facebook'),
  tiktok('tiktok', 'TikTok'),
  saveGallery('save_gallery', 'Galeria'),
  system('system', 'Outros apps');

  const SocialTarget(this.channelValue, this.label);
  final String channelValue;
  final String label;
}

enum ExportOutcome {
  launchedDirect,
  savedToGallery,
  sharedViaSystem,
  dismissed,
}

class AdExporter {
  static const _channel = MethodChannel('fabi_bronze/social_share');

  /// Captura o widget de anúncio envolvido em [boundaryKey] em PNG 1080px.
  static Future<Uint8List> capturePng(
    GlobalKey boundaryKey, {
    required AdFormat format,
  }) async {
    var renderObject = boundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) {
      throw StateError('Prévia da arte ainda não está pronta.');
    }
    await WidgetsBinding.instance.endOfFrame.timeout(
      const Duration(milliseconds: 300),
      onTimeout: () {},
    );
    renderObject = boundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) {
      throw StateError('Prévia da arte ainda não está pronta.');
    }
    final width = renderObject.size.width;
    final ratio = width > 0
        ? (format.exportWidth / width).clamp(1.0, 5.0)
        : 3.0;
    final image = await renderObject.toImage(pixelRatio: ratio);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('Falha ao gerar imagem PNG.');
      return data.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  /// Salva os bytes PNG em `<cacheDir>/ads/` e remove arquivos temporários antigos.
  static Future<File> writeTempPng(
    Uint8List pngBytes, {
    required DayAdDraft draft,
  }) async {
    final root = await getTemporaryDirectory();
    final adsDir = Directory(p.join(root.path, 'ads'));
    if (!await adsDir.exists()) {
      await adsDir.create(recursive: true);
    }
    try {
      final existing = adsDir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.png'))
          .toList()
        ..sort(
          (a, b) => b.statSync().modified.compareTo(a.statSync().modified),
        );
      for (final stale in existing.skip(4)) {
        await stale.delete();
      }
    } catch (_) {}

    final stamp = DateTime.now().millisecondsSinceEpoch;
    final tag = draft.isCustom
        ? 'extra_${draft.customId}'
        : '${draft.weekKey}_d${draft.weekday}';
    final name = 'fabi_bronze_${tag}_${draft.format.dbValue}_$stamp.png';
    final file = File(p.join(adsDir.path, name));
    await file.writeAsBytes(pngBytes, flush: true);
    return file;
  }

  static Future<ExportOutcome> share({
    required File file,
    required SocialTarget target,
    required AdFormat format,
    required String caption,
    Rect? shareOrigin,
  }) async {
    if (target == SocialTarget.saveGallery) {
      if (defaultTargetPlatform == TargetPlatform.android) {
        try {
          final status = await _channel.invokeMethod<String>('shareImage', {
            'path': file.path,
            'target': target.channelValue,
            'caption': caption,
            'format': format.dbValue,
          });
          if (status == 'saved') {
            return ExportOutcome.savedToGallery;
          }
        } on MissingPluginException {
          // Segue para fallback multiplataforma abaixo.
        } on PlatformException {
          // Segue para fallback multiplataforma abaixo.
        }
      } else if (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.linux) {
        final outputPath = await FilePicker.platform.saveFile(
          dialogTitle: 'Salvar arte em alta resolução',
          fileName: p.basename(file.path),
          type: FileType.image,
          allowedExtensions: const ['png'],
        );
        if (outputPath == null) return ExportOutcome.dismissed;
        await file.copy(outputPath);
        return ExportOutcome.savedToGallery;
      }
    } else if (target != SocialTarget.system &&
        defaultTargetPlatform == TargetPlatform.android) {
      try {
        final result = await _channel.invokeMethod<String>('shareImage', {
          'path': file.path,
          'target': target.channelValue,
          'caption': caption,
          'format': format.dbValue,
        });
        if (result == 'launched') {
          return ExportOutcome.launchedDirect;
        }
      } on MissingPluginException {
        // Fallback para share_plus em testes ou plataformas não suportadas.
      } on PlatformException {
        // Fallback para compartilhamento universal do sistema.
      }
    }

    final result = await Share.shareXFiles(
      [XFile(file.path, mimeType: 'image/png')],
      text: target == SocialTarget.saveGallery ? null : caption,
      sharePositionOrigin: shareOrigin,
    );
    if (result.status == ShareResultStatus.dismissed) {
      return ExportOutcome.dismissed;
    }
    return ExportOutcome.sharedViaSystem;
  }
}
