import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data' show BytesBuilder;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:vector_tile/vector_tile.dart';
import '../domain/overlay_model.dart';

/// Only the selected Map Pin template fetches a tile. Media writers use
/// the local snapshot reference and never wait on HTTP or request location.
final studioMapProvider =
    FutureProvider.autoDispose.family<String?, StudioTile>((ref, tile) async {
  final path = await tile.fetch();
  if (path == null && ref.mounted) {
    final retry = Timer(const Duration(minutes: 2), ref.invalidateSelf);
    ref.onDispose(retry.cancel);
  }
  return path;
});

@immutable
class StudioTile {
  const StudioTile(this.x, this.y, {this.isSatellite = false});
  final bool isSatellite;
  StudioTile get satellite => StudioTile(x, y, isSatellite: true);
  // ESA WorldCover true-colour WMTS, EPSG:3857, zoom 14 limits.
  bool get hasSatelliteCoverage => y >= 905 && y <= 11626;
  Uri get satelliteUri => Uri.https('wmts.terrascope.be', '/', {
        'SERVICE': 'WMTS',
        'REQUEST': 'GetTile',
        'VERSION': '1.0.0',
        'LAYER': 'esa-worldcover-s2rgbnir-10m-2021-v2_tcc',
        'STYLE': 'default',
        'TIME': '2021-01-01',
        'TILEMATRIXSET': 'EPSG:3857',
        'TILEMATRIX': '$zoom',
        'TILECOL': '$x',
        'TILEROW': '$y',
        'FORMAT': 'image/png',
      });
  final int x, y;
  static const zoom = 14;
  static const count = 1 << zoom;
  static String? _endpoint;
  static DateTime? _loaded;
  String get filename =>
      isSatellite ? 'esa21_${zoom}_${x}_$y.png' : 'z${zoom}_${x}_$y.png';

  static ui.Offset project(OverlayData fix) {
    final lat = fix.latitude * pi / 180;
    return ui.Offset(
      (fix.longitude + 180) / 360 * count,
      (1 - log(tan(lat) + 1 / cos(lat)) / pi) * count / 2,
    );
  }

  static StudioTile? forFix(OverlayData fix) {
    if (fix.locationWarning != null ||
        !fix.latitude.isFinite ||
        !fix.longitude.isFinite ||
        fix.latitude.abs() > 85.051128 ||
        fix.longitude.abs() > 180) {
      return null;
    }
    final p = project(fix);
    return StudioTile(min(count - 1, p.dx.floor()), p.dy.floor());
  }

  @override
  bool operator ==(Object other) =>
      other is StudioTile &&
      other.x == x &&
      other.y == y &&
      other.isSatellite == isSatellite;
  @override
  int get hashCode => Object.hash(x, y, isSatellite);

  static Future<Uint8List> _download(HttpClient client, Uri uri,
      {bool imagery = false}) async {
    final host = imagery ? 'wmts.terrascope.be' : 'tiles.openfreemap.org';
    if (uri.scheme != 'https' || uri.host != host) {
      throw const FormatException();
    }
    final request = await client.getUrl(uri);
    request.followRedirects = false;
    final response = await request.close();
    if (response.statusCode != 200 ||
        (imagery && response.headers.contentType?.mimeType != 'image/png')) {
      throw const FormatException();
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response) {
      bytes.add(chunk);
      if (bytes.length > 2000000) throw const FormatException();
    }
    final data = bytes.takeBytes();
    // Some tile servers send the gzip file without Content-Encoding.
    if (data.length > 2 && data[0] == 0x1f && data[1] == 0x8b) {
      return Uint8List.fromList(gzip.decode(data));
    }
    return data;
  }

  Future<Uint8List> _readTile(HttpClient client) async {
    // The published planet URL changes when the dataset is updated.
    if (_endpoint == null ||
        DateTime.now().difference(_loaded!).inHours >= 12) {
      final bytes = await _download(
          client, Uri.https('tiles.openfreemap.org', '/planet'));
      final source = jsonDecode(utf8.decode(bytes))['tiles'][0] as String;
      _endpoint = source;
      _loaded = DateTime.now();
    }
    final url = _endpoint!
        .replaceAll('{z}', '$zoom')
        .replaceAll('{x}', '$x')
        .replaceAll('{y}', '$y');
    return _download(client, Uri.parse(url));
  }

  // Transparent no-data tiles, corrupt responses and non-images must never
  // displace a usable roads map. Check the fixed tile dimensions before decode.
  static Future<Uint8List?> validateSatellite(Uint8List bytes) async {
    if (bytes.length < 24) return null;
    final header = ByteData.sublistView(bytes);
    if (header.getUint32(0) != 0x89504e47 ||
        header.getUint32(4) != 0x0d0a1a0a ||
        header.getUint32(16) != 256 ||
        header.getUint32(20) != 256) {
      return null;
    }
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final image = (await codec.getNextFrame()).image;
      try {
        final pixels = await image.toByteData();
        if (pixels == null) return null;
        for (var i = 0; i < pixels.lengthInBytes; i += 4) {
          if (pixels.getUint8(i + 3) > 0 &&
              (pixels.getUint8(i) |
                      pixels.getUint8(i + 1) |
                      pixels.getUint8(i + 2)) !=
                  0) {
            return bytes;
          }
        }
        return null;
      } finally {
        image.dispose();
      }
    } finally {
      codec.dispose();
    }
  }

  Future<String?> fetch() async {
    if (isSatellite && !hasSatelliteCoverage) return null;
    final client = HttpClient()
      ..userAgent = 'SurveyCam/2 (com.baishalya.surveycam)';
    try {
      final dir =
          Directory('${(await getTemporaryDirectory()).path}/studio_tiles');
      await dir.create(recursive: true);
      final file = File('${dir.path}/$filename');
      if (await file.exists() &&
          DateTime.now().difference(await file.lastModified()).inDays < 7) {
        return file.path;
      }
      final bytes = await (isSatellite
              ? _download(client, satelliteUri, imagery: true)
              : _readTile(client))
          .timeout(const Duration(seconds: 8));
      final png = isSatellite
          ? await validateSatellite(bytes)
          : (await rasterize(bytes))?.buffer.asUint8List();
      if (png == null) return null;
      final temp =
          File('${file.path}.${DateTime.now().microsecondsSinceEpoch}.tmp');
      await temp.writeAsBytes(png);
      await temp.rename(file.path);
      final files =
          await dir.list().where((f) => f.path.endsWith('.png')).toList();
      if (files.length > 24) {
        final times = {for (final f in files) f: (await f.stat()).modified};
        files.sort((a, b) => times[a]!.compareTo(times[b]!));
        for (final f in files.take(files.length - 24)) {
          if (f.path != file.path) await f.delete();
        }
      }
      return file.path;
    } catch (_) {
      if (!isSatellite) _endpoint = null;
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static Future<ByteData?> rasterize(Uint8List bytes) async {
    final paths = await compute(_decode, bytes);
    if (paths.every((p) => p.isEmpty)) return null;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawColor(const ui.Color(0xffe9e8e2), ui.BlendMode.src);
    const colors = [0xffb6daa6, 0xff97d6f2, 0xffffffff, 0xffffbf55];
    for (var i = 0; i < paths.length; i++) {
      final paint = ui.Paint()..color = ui.Color(colors[i]);
      if (i >= 2) {
        paint
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = i == 2 ? 3 : 6
          ..strokeJoin = ui.StrokeJoin.round;
      }
      for (final line in paths[i]) {
        if (line.length < 4) continue;
        final path = ui.Path()..moveTo(line[0], line[1]);
        for (var j = 2; j < line.length; j += 2) {
          path.lineTo(line[j], line[j + 1]);
        }
        canvas.drawPath(path, paint);
      }
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(640, 640);
    picture.dispose();
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return png;
  }

  static List<List<Float32List>> _decode(Uint8List bytes) {
    final tile = VectorTile.fromBytes(bytes: bytes);
    final paths = List.generate(4, (_) => <Float32List>[]);
    for (final layer in tile.layers) {
      if (!const {'landcover', 'water', 'transportation'}
              .contains(layer.name) ||
          layer.extent <= 0) {
        continue;
      }
      final scale = 640 / layer.extent;
      for (final f in layer.features) {
        final road = layer.name == 'transportation';
        if (f.type !=
            (road
                ? VectorTileGeomType.LINESTRING
                : VectorTileGeomType.POLYGON)) {
          continue;
        }
        final major = road &&
            const {'trunk', 'motorway', 'primary', 'secondary', 'tertiary'}
                .contains(f.decodeProperties()['class']?.value);
        final bucket = road ? (major ? 3 : 2) : (layer.name == 'water' ? 1 : 0);
        final lines =
            road ? f.decodeLineString() : f.decodePolygon().expand((p) => p);
        for (final line in lines) {
          paths[bucket].add(Float32List.fromList([
            for (final pt in line) ...[pt[0] * scale, pt[1] * scale]
          ]));
        }
      }
    }
    return paths;
  }
}
