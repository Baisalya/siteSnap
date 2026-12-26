import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/overlay_settings.dart';

typedef StudioSources = (String?, String?);

final _previewArt = FutureProvider.autoDispose
    .family<StudioArt, StudioSources>((ref, key) async {
  final art = await StudioArt.load(key);
  if (!ref.mounted) {
    art.dispose();
    return const StudioArt();
  }
  ref.onDispose(art.dispose);
  return art;
});

/// A frame owns its image handles. Retain just the latest two decoded
/// originals per isolate, so a video tick doesn't decode PNGs repeatedly.
class StudioArt {
  const StudioArt({this.logo, this.map, this.fallback = false});
  final bool fallback;
  final ui.Image? logo, map;
  static final _cache = <String, ui.Image>{};
  static StudioSources sources(OverlaySettings settings) => (
        settings.studioCompany ? settings.studioLogoPath : null,
        settings.template == StudioTemplate.map && settings.showCoordinates
            ? settings.studioMapPath
            : null,
      );
  static StudioArt preview(WidgetRef ref, OverlaySettings settings) =>
      settings.usesStudio
          ? ref.watch(_previewArt(sources(settings))).asData?.value ??
              const StudioArt()
          : const StudioArt();

  static Future<ui.Image?> _image(String? path) async {
    if (path == null) return null;
    final existing = _cache[path];
    if (existing != null) return existing.clone();
    try {
      final bytes = path == 'Assets/playstore.png'
          ? (await rootBundle.load(path)).buffer.asUint8List()
          : await File(path).readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      try {
        final image = (await codec.getNextFrame()).image;
        _cache.remove(path)?.dispose();
        _cache[path] = image;
        if (_cache.length > 2) _cache.remove(_cache.keys.first)?.dispose();
        return image.clone();
      } finally {
        codec.dispose();
      }
    } catch (_) {
      return null;
    }
  }

  static Future<StudioArt> load(StudioSources key) async {
    final logo = await _image(key.$1);
    return StudioArt(
        logo: logo ?? await _image('Assets/playstore.png'),
        fallback: logo == null,
        map: await _image(key.$2));
  }

  void dispose() {
    logo?.dispose();
    map?.dispose();
  }
}
