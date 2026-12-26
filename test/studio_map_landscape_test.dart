import 'dart:io';
import 'package:surveycam/features/camera/presentation/studio_sheet.dart';
import 'package:surveycam/core/monetization/premium_policy.dart';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:surveycam/features/overlay/domain/overlay_render_snapshot.dart';
import 'package:surveycam/features/overlay/domain/overlay_settings.dart';
import 'package:surveycam/features/overlay/presentation/overlay_painter.dart';
import 'package:surveycam/features/overlay/presentation/overlay_preview_state.dart';
import 'package:surveycam/features/overlay/presentation/overlay_settings_provider.dart';
import 'package:surveycam/features/overlay/presentation/studio_renderer.dart';
import 'package:surveycam/features/overlay/presentation/studio_map.dart';
import 'package:surveycam/features/overlay/presentation/video_watermark_processor.dart';
import 'studio_templates_test.dart' show data;

const address =
    'Sector V, Salt Lake, near Electronics Complex, Bidhannagar, North 24 Parganas, Kolkata, West Bengal 700091, India';

Future<Uint8List> solid(int w, int h, Color color) async {
  final r = ui.PictureRecorder();
  Canvas(r).drawColor(color, BlendMode.src);
  final pic = r.endRecording();
  final image = await pic.toImage(w, h);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  pic.dispose();
  image.dispose();
  return bytes!.buffer.asUint8List();
}

// Black JPEG input and transparent overlay frames both decode to zero RGB
// outside of the watermark. Ignore near-black JPEG ringing.
Future<Rect> bounds(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final image = (await codec.getNextFrame()).image;
  final rgba = (await image.toByteData())!.buffer.asUint8List();
  int x0 = image.width, y0 = image.height, x1 = -1, y1 = -1;
  for (int y = 0; y < image.height; y++) {
    for (int x = 0; x < image.width; x++) {
      final i = (y * image.width + x) * 4;
      if ((rgba[i] | rgba[i + 1] | rgba[i + 2]) <= 16) continue;
      if (x < x0) x0 = x;
      if (x > x1) x1 = x;
      if (y < y0) y0 = y;
      if (y > y1) y1 = y;
    }
  }
  image.dispose();
  codec.dispose();
  return Rect.fromLTRB(x0.toDouble(), y0.toDouble(), x1 + 1.0, y1 + 1.0);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
      'Only enabled custom colors replace template palettes, opacity always applies',
      () async {
    for (final style in StudioTemplate.values.skip(1)) {
      Future<Uint8List?> render(OverlaySettings settings) =>
          VideoWatermarkProcessor.generateRealtimeOverlayPng(
              snapshot: OverlayRenderSnapshot(
                  data: data,
                  settings: settings,
                  orientation: DeviceOrientation.portraitUp),
              width: 360,
              height: 640);
      final original = OverlaySettings(template: style);
      final colors = original.copyWith(
          backgroundColor: Colors.green, textColor: Colors.yellow);
      final first = await render(original);
      expect(await render(colors), orderedEquals(first!));
      final custom = colors.copyWith(studioCustomColors: true);
      expect(await render(custom), isNot(orderedEquals(first)));
      expect(
          custom
              .copyWith(backgroundColor: Colors.white, textColor: Colors.white)
              .studioInk,
          Colors.black);
      expect(await render(OverlaySettings.fromJson(custom.toJson())),
          orderedEquals((await render(custom))!));
      expect(await render(colors.copyWith(backgroundOpacity: .20)),
          isNot(orderedEquals(first)));
    }
  });
  test(
      'one scale controls both orientations with Classic width and safe margins',
      () async {
    for (final factor in [.6, 1.0, 1.15]) {
      final s =
          OverlaySettings(template: StudioTemplate.site, studioScale: factor);
      expect(OverlaySettings.fromJson(s.toJson()).studioScale, factor);
      Future<Rect> box(int w, int h, DeviceOrientation angle) async {
        final bytes = await VideoWatermarkProcessor.generateRealtimeOverlayPng(
            snapshot: OverlayRenderSnapshot(
                data: data.copyWith(note: 'Site 4'),
                settings: s,
                orientation: angle),
            width: w,
            height: h);
        return bounds(bytes!);
      }

      final upright = await box(540, 960, DeviceOrientation.portraitUp);
      expect(upright.width, closeTo(540 * .81 * factor, 2));
      expect(upright.left, greaterThan(0));
      expect(upright.right, lessThan(540));
      expect(upright.bottom, lessThan(960));
      for (final angle in [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight
      ]) {
        final sideways = await box(540, 960, angle);
        expect(sideways.height, closeTo(upright.width, 2));
        expect(sideways.width, closeTo(upright.height, 2));
      }
      final native = await box(960, 540, DeviceOrientation.portraitUp);
      expect(native.width, closeTo(upright.width, 2));
      expect(native.height, closeTo(upright.height, 2));
    }
    expect(OverlaySettings.validStudioScale(double.nan), 1.0);
    expect(OverlaySettings.validStudioScale(100), 1.15);
    expect(OverlaySettings.validStudioScale(-2), .6);
  });
  testWidgets('restore template colors without erasing the saved palette',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final scope = ProviderContainer(overrides: [
      premiumPolicyProvider.overrideWithValue(const PremiumPolicy(
          freeLaunchMode: false, userHasStudioPurchase: true))
    ]);
    addTearDown(scope.dispose);
    final n = scope.read(overlaySettingsProvider.notifier);
    await n.ready;
    await n.setStudio(template: StudioTemplate.metrics, company: false);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: scope,
        child: const MaterialApp(home: Scaffold(body: StudioButton()))));
    Future<void> tap(Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await tap(find.text('Templates'));
    await tap(find.text('Colors & opacity'));
    await tap(find.byType(Slider).last);
    await tap(
        find.byKey(ValueKey('Background Color-${Colors.black.toARGB32()}')));
    await tap(find.byKey(ValueKey('Text Color-${Colors.white.toARGB32()}')));
    OverlaySettings current() => scope.read(effectiveOverlaySettingsProvider);
    expect(current().studioCustomColors, isTrue);
    expect(current().studioInk, Colors.white);
    expect(current().backgroundOpacity, closeTo(.5, .05));
    await tap(find.text('Use template colors'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(current().studioCustomColors, isFalse);
    expect(current().backgroundColor, Colors.black);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  for (final studio in [true, false]) {
    testWidgets('Studio size control and persisted gate studio=$studio',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final scope = ProviderContainer(overrides: [
        premiumPolicyProvider.overrideWithValue(PremiumPolicy(
            freeLaunchMode: false,
            userHasProPurchase: true,
            userHasStudioPurchase: studio))
      ]);
      addTearDown(scope.dispose);
      final n = scope.read(overlaySettingsProvider.notifier);
      await n.ready;
      await n.setStudio(
          template: StudioTemplate.map, company: false, studioScale: .75);
      expect(scope.read(effectiveOverlaySettingsProvider).studioScale,
          studio ? .75 : 1.0);
      await tester.pumpWidget(UncontrolledProviderScope(
          container: scope,
          child: const MaterialApp(home: Scaffold(body: StudioButton()))));
      await tester.tap(find.text('Templates'));
      await tester.pumpAndSettle();
      expect(find.text('Colors & opacity'), findsOneWidget);
      final slider = find.byKey(const Key('studio-size'));
      if (studio) {
        expect(tester.widget<Slider>(slider).value, .75);
        await tester.tap(find.byTooltip('Reset to Classic size'));
        await tester.pumpAndSettle();
        expect(tester.widget<Slider>(slider).value, 1);
        await tester.drag(slider, const Offset(-95, 0));
        await tester.pumpAndSettle();
        expect(tester.widget<Slider>(slider).value, lessThan(1));
      } else {
        expect(slider, findsNothing);
        expect(find.text('Classic size · Unlock resizing with Studio'),
            findsOneWidget);
      }
      await tester.ensureVisible(find.text('Satellite'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Satellite'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Map credits'), findsOneWidget);
      expect(find.textContaining('ESA WorldCover'), findsNothing);
      await tester.ensureVisible(find.byTooltip('Map credits'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Map credits'));
      await tester.pumpAndSettle();
      expect(find.text('Map credits'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Close'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Apply Map Pin'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply Map Pin'));
      await tester.pumpAndSettle();
      final reloaded = OverlaySettingsNotifier();
      addTearDown(reloaded.dispose);
      await reloaded.ready;
      expect(reloaded.state.satelliteMap, true);
      expect(reloaded.state.studioScale, studio ? lessThan(1) : equals(.75));
      expect(scope.read(effectiveOverlaySettingsProvider).studioScale,
          studio ? reloaded.state.studioScale : 1.0);
      expect(tester.takeException(), isNull);
    });
  }
  test('size is limited to Studio entitlements including team seats', () {
    expect(const PremiumPolicy(freeLaunchMode: false).canResizeStudio, isFalse);
    expect(
        const PremiumPolicy(freeLaunchMode: false, userHasProPurchase: true)
            .canResizeStudio,
        isFalse);
    expect(
        const PremiumPolicy(freeLaunchMode: false, hasBusiness: true)
            .canResizeStudio,
        isTrue);
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
      'full address and notes wrap without an ellipsis, including local scripts',
      () {
    for (final line in [
      address,
      'बिधाननगर, सेक्टर पाँच, कोलकाता, पश्चिम बंगाल, भारत, पिन 700091',
      'A' * 120
    ]) {
      final p =
          StudioRenderer.paragraph(line, 215, Colors.black, heading: true)!;
      expect(p.didExceedMaxLines, isFalse);
      expect(p.ellipsis, isNull);
      expect(p.computeLineMetrics().length, greaterThan(1));
      expect(p.getLineBoundary(TextPosition(offset: line.length - 1)).end,
          line.length);
      p.dispose();
    }
  });
  test(
      'satellite is opt-in, isolated from roads, and survives save and restart',
      () async {
    final tile = StudioTile.forFix(data)!;
    expect(tile.satellite, isNot(tile));
    expect(tile.filename, isNot(tile.satellite.filename));
    expect(tile.satellite.satelliteUri.host, 'wmts.terrascope.be');
    expect(tile.satellite.satelliteUri.queryParameters['TILECOL'], '12216');
    expect(tile.satellite.satelliteUri.queryParameters['TILEROW'], '7136');
    expect(StudioRenderer.mapSpan, closeTo(.64, .001));
    expect(
        await StudioTile.validateSatellite(
            await solid(256, 256, Colors.transparent)),
        isNull);
    expect(
        await StudioTile.validateSatellite(await solid(256, 256, Colors.green)),
        isNotNull);
    expect(await StudioTile.validateSatellite(Uint8List(40)), isNull);
    final n = OverlaySettingsNotifier();
    addTearDown(n.dispose);
    await n.ready;
    expect(n.state.satelliteMap, isFalse);
    await n.setStudio(
        template: StudioTemplate.map, company: false, satelliteMap: true);
    final other = OverlaySettingsNotifier();
    addTearDown(other.dispose);
    await other.ready;
    expect(other.state.satelliteMap, true);
    expect(OverlaySettings.fromJson(other.state.toJson()).satelliteMap, true);
  });
  test(
      'disabled coordinates make no request and missing satellite falls back to roads',
      () async {
    final fetched = <StudioTile>[];
    final scope = ProviderContainer(overrides: [
      premiumPolicyProvider
          .overrideWithValue(const PremiumPolicy(freeLaunchMode: false)),
      studioMapProvider.overrideWith((ref, tile) async {
        fetched.add(tile);
        return tile.isSatellite ? null : tile.filename;
      })
    ]);
    addTearDown(scope.dispose);
    final n = scope.read(overlaySettingsProvider.notifier);
    await n.ready;
    scope.read(overlayPreviewProvider.notifier).state = data;
    await n.updateSettings(const OverlaySettings(
        template: StudioTemplate.map,
        satelliteMap: true,
        showCoordinates: false));
    scope.listen(effectiveOverlaySettingsProvider, (before, after) {},
        fireImmediately: true);
    expect(fetched, isEmpty);
    await n.updateSettings(n.state.copyWith(showCoordinates: true));
    for (int i = 0; i < 4; i++) {
      await scope.pump();
    }
    final tile = StudioTile.forFix(data)!;
    expect(scope.read(effectiveOverlaySettingsProvider).studioMapPath,
        tile.filename);
    expect(fetched, [tile.satellite, tile]);
  });
  test(
      'both landscape rotations keep all five cards compact in photos and video',
      () async {
    final tmp = await Directory.systemTemp.createTemp('sc-orientation-');
    addTearDown(() => tmp.delete(recursive: true));
    final photo = await File('${tmp.path}/input.png')
        .writeAsBytes(await solid(540, 960, Colors.black));
    final tile = StudioTile.forFix(data)!.satellite;
    final map = await File('${tmp.path}/${tile.filename}')
        .writeAsBytes(await solid(256, 256, Colors.green));
    final d =
        data.copyWith(note: '$address\nInspection complete. Level three.');
    for (final template in StudioTemplate.values.skip(1)) {
      final s = OverlaySettings(
          template: template,
          showWeather: true,
          showPressure: true,
          showAir: true,
          showHumidity: true,
          satelliteMap: true,
          studioMapPath: map.path);
      for (final o in [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight
      ]) {
        final photoBox = await bounds(
            await WatermarkProcessor.drawOverlay(photo, d, o, settings: s));
        final png = await VideoWatermarkProcessor.generateRealtimeOverlayPng(
            snapshot:
                OverlayRenderSnapshot(data: d, settings: s, orientation: o),
            width: 540,
            height: 960);
        final videoBox = await bounds(png!);
        expect(photoBox.width, inInclusiveRange(160, 446),
            reason: template.label);
        expect(photoBox.height, inInclusiveRange(85, 220),
            reason: template.label);
        expect(videoBox.height, closeTo(photoBox.width, 5));
        expect(videoBox.width, closeTo(photoBox.height, 5));
      }
    }
  });
}
