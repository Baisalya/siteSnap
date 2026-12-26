import 'dart:math';
import 'package:flutter/material.dart';
import 'package:surveycam/core/utils/overlay_utils.dart';
import '../domain/WatermarkPosition.dart';
import '../domain/overlay_render_snapshot.dart';
import '../domain/overlay_settings.dart';
import 'studio_art.dart';
import 'studio_map.dart';

typedef _Reading = (IconData, String, String);

/// All lengths are relative to a 360-unit card, including the exported icons.
class StudioRenderer {
  // Fraction of the source tile visible on the longer map axis.
  static const mapSpan = .64;
  final Canvas canvas;
  final OverlayRenderSnapshot snapshot;
  final StudioArt art;
  StudioRenderer(this.canvas, this.snapshot, this.art);

  void _box(Rect r, Color color, [double radius = 0]) {
    canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(radius)),
        Paint()..color = color);
  }

  static List<Shadow>? _shadow(Color color, bool enabled) {
    if (!enabled) return null;
    final halo = color.computeLuminance() > .35
        ? const Color(0xee000000)
        : const Color(0xeeffffff);
    return [
      Shadow(color: halo, blurRadius: 2),
      Shadow(color: halo, offset: const Offset(0, .6), blurRadius: 1)
    ];
  }

  void _text(
      String text, double x, double y, double width, double size, Color color,
      {bool bold = false, IconData? glyph, bool fit = false}) {
    final p = TextPainter(
        text: TextSpan(
            text: text,
            style: TextStyle(
                color: color,
                fontSize: size,
                shadows:
                    _shadow(color, snapshot.settings.backgroundOpacity < .65),
                fontFamily: glyph?.fontFamily ?? 'Roboto',
                fontWeight: bold ? FontWeight.bold : FontWeight.w500,
                height: 1.15)),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: fit ? null : '…')
      ..layout(maxWidth: fit ? double.infinity : width);
    canvas.save();
    canvas.translate(x, y);
    if (fit && p.width > width) canvas.scale(width / p.width);
    p.paint(canvas, Offset.zero);
    canvas.restore();
    p.dispose();
  }

  // Measure the same paragraph we paint, including fallback fonts used by
  // local scripts. Never reserve a single fixed line for a street address.
  static TextPainter? paragraph(String value, double width, Color color,
      {bool heading = false, bool shadow = false}) {
    if (value.isEmpty) return null;
    TextPainter layout(double size) => TextPainter(
        text: TextSpan(
            text: value,
            style: TextStyle(
                fontFamily: 'Roboto',
                color: color,
                fontSize: size,
                shadows: _shadow(color, shadow),
                height: 1.18,
                fontWeight: heading ? FontWeight.w700 : FontWeight.w500)),
        textDirection: TextDirection.ltr)
      ..layout(maxWidth: width);
    final normal = layout(heading ? 15 : 12);
    if (normal.height <= (heading ? 36 : 30)) return normal;
    normal.dispose();
    return layout(heading ? 12.5 : 11.5);
  }

  void _icon(IconData icon, double x, double y, Color color,
      [double size = 15]) {
    _text(String.fromCharCode(icon.codePoint), x, y, size + 3, size, color,
        glyph: icon);
  }

  void paint(Size size, {bool chooser = false}) {
    final s = snapshot.settings, d = snapshot.data, t = s.template;
    final map = t == StudioTemplate.map,
        metrics = t == StudioTemplate.metrics,
        site = t == StudioTemplate.site,
        minimal = t == StudioTemplate.minimal,
        sheet = t == StudioTemplate.sheet;
    final light = sheet || map;
    const navy = Color(0xff11243d);
    final customColors = s.studioCustomColors;
    final opacity = s.backgroundOpacity.isFinite
        ? s.backgroundOpacity.clamp(0.0, 1.0)
        : .85;
    final ink = customColors
        ? s.studioInk
        : light
            ? navy
            : Colors.white;
    final secondary = customColors
        ? ink
        : light
            ? const Color(0xff465974)
            : const Color(0xffd1deed);
    final accent = switch (t) {
      StudioTemplate.map => const Color(0xffc63330),
      StudioTemplate.metrics => const Color(0xff63e5c8),
      StudioTemplate.site => const Color(0xffffbd43),
      StudioTemplate.sheet => const Color(0xff214da8),
      _ => const Color(0xff99ddff)
    };
    String label(String key) => OverlayUtils.getLabel(key, s.language);
    final iconInk = customColors ? ink : accent;
    final readings = <_Reading>[
      if (s.showAltitude && d.locationWarning == null)
        (
          Icons.terrain_rounded,
          label('altitude'),
          '${d.altitude.toStringAsFixed(1)} m'
        ),
      if (s.showDirection)
        (
          Icons.explore_rounded,
          label('direction'),
          '${d.direction} ${d.heading.round()}°'
        ),
      if (s.showWeather && d.weather != null)
        (Icons.thermostat_rounded, label('weather'), d.weather!),
      if (s.showHumidity && d.humidity != null)
        (Icons.water_drop_rounded, label('humidity'), d.humidity!),
      if (s.showPressure && d.pressure != null)
        (Icons.speed_rounded, label('pressure'), d.pressure!),
      if (s.showAir && d.air != null) (Icons.air_rounded, label('air'), d.air!),
    ];
    final notes = s.showNote ? d.note.split('\n') : [''];
    final place = notes.first.trim();
    final extra = [s.teamLine, ...notes.skip(1)]
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .join(' · ');
    final date = s.showDateTime ? d.dateTime : '';
    final hasMap = map && s.showCoordinates;
    final tile = hasMap ? StudioTile.forFix(d) : null;
    final path = s.studioMapPath;
    final satellite = tile != null &&
        art.map != null &&
        s.satelliteMap &&
        path != null &&
        path.endsWith(tile.satellite.filename);
    final cols = metrics || sheet ? 3 : 2;
    final rowH = metrics
        ? 42.0
        : sheet
            ? 36.0
            : 23.0;
    final headerH = minimal && date.isNotEmpty ? 47.0 : 36.0;
    final x = hasMap ? 112.0 : 12.0;
    final width = 348 - x;
    final address =
        paragraph(place, width - 21, ink, heading: true, shadow: opacity < .65);
    final addressH = address == null ? 0.0 : max(23.0, address.height + 5);
    final details = paragraph(extra, width, secondary, shadow: opacity < .65);
    final fieldsH = addressH +
        (s.showCoordinates ? (map ? 39.0 : 22.0) : 0.0) +
        (details == null ? 0.0 : details.height + 4);
    final middleH = hasMap ? max(86.0, fieldsH + 5) : fieldsH;
    final h = headerH +
        middleH +
        rowH * (readings.length / cols).ceil() +
        15 +
        (satellite ? 9 : 0);
    final base = min(size.width, size.height);
    // Logical axes already account for rotated sensor frames and native
    // landscape buffers. Keep the template chooser independent of the camera.
    // Classic uses 75% of the short side for text plus 3% padding per side.
    // Apply one uniform scale to the entire card, including the map and logo.
    final factor = OverlaySettings.validStudioScale(s.studioScale);
    final maxWidth = chooser ? size.width * .81 : base * .81;
    // Limit tall cards against the same short side in either orientation.
    final maxHeight = chooser ? size.height * .81 : base * .40;
    final scale = min(maxWidth / 360, maxHeight / h) * factor;
    final pad = base * .024;
    final left = d.position == WatermarkPosition.bottomLeft
        ? pad
        : size.width - 360 * scale - pad;
    canvas.save();
    canvas.translate(
        chooser ? (size.width - 360 * scale) / 2 : left,
        chooser
            ? (size.height - h * scale) / 2
            : size.height - h * scale - pad);
    canvas.scale(scale);
    final rect = Rect.fromLTWH(0, 0, 360, h);
    final radius = site
        ? 3.0
        : minimal
            ? 0.0
            : 14.0;
    canvas.clipRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    final background = customColors
        ? s.backgroundColor
        : switch (t) {
            StudioTemplate.map ||
            StudioTemplate.sheet =>
              const Color(0xfff8fbff),
            StudioTemplate.metrics => const Color(0xff082430),
            StudioTemplate.minimal => const Color(0xff06131f),
            _ => const Color(0xff141b26),
          };
    final panel = background.withValues(alpha: opacity);
    if (minimal && !customColors) {
      canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(colors: [
              panel,
              background.withValues(alpha: opacity * .68)
            ], begin: Alignment.centerLeft, end: Alignment.centerRight)
                .createShader(rect));
    } else if ((site || sheet) && !customColors) {
      // Adjacent fills prevent a translucent header from compounding opacity.
      _box(
          Rect.fromLTWH(0, 0, 360, headerH), accent.withValues(alpha: opacity));
      _box(Rect.fromLTWH(0, headerH, 360, h - headerH), panel);
    } else {
      _box(rect, panel);
    }
    if (minimal) {
      _box(Rect.fromLTWH(0, 0, 3, h), accent.withValues(alpha: opacity));
    }
    if ((sheet || site) && customColors) {
      _box(Rect.fromLTWH(0, 0, 360, 3), accent.withValues(alpha: opacity));
    }
    if (metrics) {
      _box(const Rect.fromLTWH(12, 35, 336, 1),
          ink.withValues(alpha: .26 * opacity));
    }
    final head = customColors
        ? ink
        : site
            ? navy
            : sheet
                ? Colors.white
                : ink;
    final logo = art.logo;
    final company = s.studioCompany &&
        s.studioLogoPath != null &&
        logo != null &&
        !art.fallback;
    final title = company ? s.studioTitle.trim() : 'SurveyCam';
    final bx = minimal ? 220.0 : 11.0;
    final by = (headerH - 24) / 2;
    final dst = Rect.fromLTWH(bx, by, 24, 24);
    _box(dst, Colors.white, 6);
    if (logo != null) {
      final src = Size(logo.width.toDouble(), logo.height.toDouble());
      final fitted = applyBoxFit(BoxFit.contain, src, dst.size);
      canvas.save();
      canvas.clipRRect(RRect.fromRectAndRadius(dst, const Radius.circular(6)));
      canvas.drawImageRect(
          logo,
          Offset.zero & src,
          Alignment.center.inscribe(fitted.destination, dst),
          Paint()..filterQuality = FilterQuality.medium);
      canvas.restore();
    } else {
      _icon(Icons.add_a_photo_rounded, bx + 3, by + 2, Colors.blue, 18);
    }
    _text(
        title,
        bx + 30,
        by + 4,
        minimal
            ? 100
            : date.isEmpty
                ? 299
                : 133,
        14,
        head,
        bold: true,
        fit: true);
    if (date.isNotEmpty) {
      if (minimal) {
        _text(date, 13, 12, 197, 20, ink, bold: true, fit: true);
      } else {
        _icon(Icons.schedule_rounded, 181, 10, head);
        _text(date, 201, 11, 150, 12, head, fit: true);
      }
    }
    var y = headerH + 5;
    if (hasMap) {
      // Don't stretch a square tile into a narrow strip for a long address.
      final mapHeight = min(middleH - 5, satellite ? 94.0 : 113.0);
      final area =
          Rect.fromLTWH(9, y + (middleH - 5 - mapHeight) / 2, 94, mapHeight);
      _paintMap(area, accent, tile, satellite);
      if (satellite) {
        // A compact citation travels with exported media. Full attribution,
        // modification details and license are in the Map credits dialog.
        _text('Map crop © 2021 · CC BY 4.0 · doi.org/10.5281/zenodo.7254221',
            12, h - 15, 336, 9, secondary,
            fit: true);
      }
    }
    if (address != null) {
      _icon(Icons.location_on_rounded, x, y, iconInk, 17);
      address.paint(canvas, Offset(x + 21, y));
      address.dispose();
      y += addressH;
    }
    if (s.showCoordinates) {
      if (d.locationWarning != null) {
        _text(d.locationWarning!, x, y, width, 13,
            light ? const Color(0xff9c2720) : Colors.orangeAccent,
            bold: true, fit: true);
      } else {
        for (final lat in [true, false]) {
          final value = OverlayUtils.formatCoordinate(
              lat ? d.latitude : d.longitude, lat, s.coordinateFormat);
          final key = label(lat ? 'latitude' : 'longitude');
          final dx = lat || map ? x : x + width / 2;
          final dy = lat || !map ? y : y + 18;
          _text(
              '$key  $value', dx, dy, (map ? width : width / 2) - 4, 12.5, ink,
              fit: true);
        }
      }
      y += map ? 39 : 22;
    }
    details?.paint(canvas, Offset(x, y));
    details?.dispose();
    y = headerH + middleH + 6;
    final cell = 336 / cols;
    for (var i = 0; i < readings.length; i++) {
      final (icon, key, value) = readings[i];
      final dx = 12 + i % cols * cell, dy = y + (i ~/ cols) * rowH;
      if (metrics || sheet) {
        if (metrics) {
          _box(Rect.fromLTWH(dx, dy, cell - 4, rowH - 4),
              ink.withValues(alpha: .10 * opacity), 8);
        }
        if (sheet) {
          _box(Rect.fromLTWH(dx, dy, cell, 1),
              ink.withValues(alpha: .17 * opacity));
        }
        _icon(icon, dx + 5, dy + 9, iconInk, 17);
        _text(key, dx + 26, dy + 3, cell - 33, 11, secondary, fit: true);
        _text(value, dx + 26, dy + 16, cell - 33, 14, ink,
            bold: true, fit: true);
      } else {
        _icon(icon, dx, dy + 2, iconInk);
        _text('$key  $value', dx + 19, dy + 2, cell - 23, 12.5, ink, fit: true);
      }
    }
    canvas.restore();
  }

  void _paintMap(Rect area, Color accent, StudioTile? tile, bool satellite) {
    final image = art.map;
    final path = snapshot.settings.studioMapPath;
    _box(area, const Color(0xffdae6ed), 8);
    if (tile == null ||
        image == null ||
        path == null ||
        (!satellite && !path.endsWith(tile.filename))) {
      _icon(Icons.location_on_rounded, area.center.dx - 14, area.center.dy - 25,
          accent, 28);
      _text(tile == null ? 'No GPS' : 'GPS only', area.left + 20,
          area.center.dy + 8, 69, 12, const Color(0xff244560),
          bold: true);
      return;
    }
    final pt = StudioTile.project(snapshot.data);
    final u = pt.dx - tile.x, v = pt.dy - tile.y;
    final mapRect = Rect.fromLTWH(area.left, area.top, area.width,
        satellite ? area.height : area.height - 19);
    const span = mapSpan;
    final w = span * min(1.0, mapRect.width / mapRect.height),
        h = span * min(1.0, mapRect.height / mapRect.width);
    final x = (u - w / 2).clamp(0.0, 1 - w), y = (v - h / 2).clamp(0.0, 1 - h);
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(area, const Radius.circular(8)));
    canvas.drawImageRect(
        image,
        Rect.fromLTWH(x * image.width, y * image.height, w * image.width,
            h * image.height),
        mapRect,
        Paint()..filterQuality = FilterQuality.medium);
    final point = Offset(area.left + (u - x) / w * mapRect.width,
        area.top + (v - y) / h * mapRect.height);
    canvas.drawCircle(point, 6, Paint()..color = Colors.white);
    canvas.drawCircle(point, 4, Paint()..color = accent);
    if (point.dy > area.top + 24) {
      _icon(
          Icons.location_on_rounded, point.dx - 12, point.dy - 25, accent, 24);
    }
    canvas.restore();
    if (satellite) return;
    _text('© OpenMapTiles', area.left + 4, area.bottom - 19, 86, 8,
        const Color(0xff142436),
        fit: true);
    _text('Data from OpenStreetMap', area.left + 4, area.bottom - 10, 86, 8,
        const Color(0xff142436),
        fit: true);
  }
}
