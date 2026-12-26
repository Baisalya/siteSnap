import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:surveycam/core/monetization/entitlement_storage.dart';
import 'package:surveycam/core/monetization/premium_feature.dart';
import 'package:surveycam/core/monetization/premium_policy.dart';
import 'package:surveycam/features/camera/presentation/studio_sheet.dart';
import 'package:surveycam/features/overlay/domain/overlay_model.dart';
import 'package:surveycam/features/overlay/domain/overlay_render_snapshot.dart';
import 'package:surveycam/features/overlay/domain/overlay_settings.dart';
import 'package:surveycam/features/overlay/presentation/overlay_painter.dart';
import 'package:surveycam/features/overlay/presentation/overlay_settings_provider.dart';
import 'package:surveycam/features/overlay/presentation/studio_map.dart';
import 'package:surveycam/features/overlay/presentation/video_watermark_processor.dart';

const data = OverlayData(
    dateTime: '20 Dec 2026 10:32 AM',
    latitude: 22.581195,
    longitude: 88.428955,
    altitude: 83.6,
    heading: 42,
    direction: 'NE',
    note: 'Salt Lake, Kolkata\nSite inspection',
    weather: '24°C',
    humidity: '62%',
    pressure: '998 hPa',
    air: '42');
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
      'classic stays the default including legacy settings and unknown templates',
      () {
    expect(OverlaySettings.fromJson({}).template, StudioTemplate.classic);
    expect(OverlaySettings.fromJson({'template': 'other'}).usesStudio, isFalse);
  });
  test('Pro and Studio do not overwrite one another on disk', () async {
    final pro = SharedPreferencesEntitlementStorage();
    final studio = SharedPreferencesEntitlementStorage.studio();
    await pro
        .save(CachedEntitlement(isActive: true, verifiedAt: DateTime.now()));
    expect(await studio.load(), isNull);
    await studio
        .save(CachedEntitlement(isActive: true, verifiedAt: DateTime.now()));
    await studio.clear();
    expect((await pro.load())?.isActive, isTrue);
  });
  test('Map Pin uses only valid fixes and the correct OpenFreeMap tile', () {
    expect(StudioTile.forFix(data), const StudioTile(12216, 7136));
    expect(StudioTile.forFix(data.copyWith(locationWarning: 'No GPS')), isNull);
    expect(StudioTile.forFix(data.copyWith(latitude: 90)), isNull);
  });
  for (final studio in [false, true]) {
    test(
        'Studio $studio preserves both original slots, ignoring Pro or reward for template branding',
        () async {
      final scope = ProviderContainer(overrides: [
        premiumPolicyProvider.overrideWithValue(PremiumPolicy(
            freeLaunchMode: false,
            userHasProPurchase: true,
            userHasStudioPurchase: studio,
            rewardedFeatures: const {PremiumFeature.customBranding}))
      ]);
      addTearDown(scope.dispose);
      final notifier = scope.read(overlaySettingsProvider.notifier);
      await notifier.ready;
      await notifier.updateSettings(const OverlaySettings(
          watermarkPresetIndex: 2,
          watermarkText: 'One',
          watermarkText2: 'Two',
          watermarkLogoPath2: '/old'));
      await notifier.setStudio(
          template: StudioTemplate.sheet,
          company: true,
          title: 'Private',
          logo: '/studio');
      final s = scope.read(effectiveOverlaySettingsProvider);
      expect(s.activeWatermarkText, 'Two');
      expect(s.activeWatermarkLogoPath, '/old');
      expect(s.studioCompany, studio);
      expect(s.studioLogoPath, studio ? '/studio' : null);
      expect(s.studioTitle, studio ? 'Private' : '');
      expect(OverlaySettings.fromJson(s.toJson()).toJson(), s.toJson());
      final restarted = OverlaySettingsNotifier();
      addTearDown(restarted.dispose);
      await restarted.ready;
      expect(restarted.state.studioLogoPath, '/studio');
      expect(restarted.state.template, StudioTemplate.sheet);
      expect(restarted.state.watermarkText, 'One');
    });
  }
  for (final policy in const [
    PremiumPolicy(freeLaunchMode: false),
    PremiumPolicy(freeLaunchMode: false, userHasProPurchase: true),
    PremiumPolicy(
        freeLaunchMode: false,
        rewardedFeatures: {PremiumFeature.customBranding}),
    PremiumPolicy(freeLaunchMode: false, userHasStudioPurchase: true),
    PremiumPolicy(freeLaunchMode: false, hasBusiness: true),
  ]) {
    test(
        'preview and capture for Pro ${policy.userHasProPurchase}, Studio ${policy.userHasStudioPurchase}, team ${policy.hasBusiness}, reward ${policy.rewardedFeatures.isNotEmpty}',
        () {
      for (final style in StudioTemplate.values) {
        for (final company in [false, true]) {
          final scope = ProviderContainer(overrides: [
            premiumPolicyProvider.overrideWithValue(policy),
            effectiveOverlaySettingsProvider.overrideWithValue(
                OverlaySettings(template: style, studioCompany: company)),
          ]);
          final allowed = style == StudioTemplate.classic ||
              policy.userHasStudioPurchase ||
              policy.hasBusiness;
          expect(scope.read(templateCaptureAllowedProvider), allowed);
          expect(scope.read(captureOverlaySettingsProvider).template,
              allowed ? style : StudioTemplate.classic);
          expect(scope.read(effectiveOverlaySettingsProvider).template, style);
          scope.dispose();
        }
      }
    });
  }
  test('Studio expiry blocks the next save without deleting either logo',
      () async {
    const studio =
        PremiumPolicy(freeLaunchMode: false, userHasStudioPurchase: true);
    const pro = PremiumPolicy(freeLaunchMode: false, userHasProPurchase: true);
    final scope = ProviderContainer(overrides: [
      premiumPolicyProvider.overrideWithValue(studio),
    ]);
    addTearDown(scope.dispose);
    final notifier = scope.read(overlaySettingsProvider.notifier);
    await notifier.ready;
    await notifier.updateSettings(const OverlaySettings(
        watermarkPresetIndex: 2,
        watermarkLogoPath2: '/classic',
        template: StudioTemplate.sheet,
        studioCompany: true,
        studioLogoPath: '/studio'));
    expect(
        scope.read(captureOverlaySettingsProvider).studioLogoPath, '/studio');
    scope.updateOverrides([premiumPolicyProvider.overrideWithValue(pro)]);
    expect(scope.read(templateCaptureAllowedProvider), isFalse);
    expect(scope.read(effectiveOverlaySettingsProvider).template,
        StudioTemplate.sheet);
    final safe = scope.read(captureOverlaySettingsProvider);
    expect(safe.template, StudioTemplate.classic);
    expect(safe.activeWatermarkLogoPath, '/classic');
    expect(safe.studioLogoPath, isNull);
    scope.updateOverrides([premiumPolicyProvider.overrideWithValue(studio)]);
    expect(scope.read(templateCaptureAllowedProvider), isTrue);
    expect(
        scope.read(captureOverlaySettingsProvider).studioLogoPath, '/studio');
  });
  for (final pro in [false, true]) {
    testWidgets(
        'Pro $pro can preview both logos, cancel, or capture with Classic',
        (tester) async {
      tester.view.physicalSize = const Size(320, 620);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final scope = ProviderContainer(overrides: [
        premiumPolicyProvider.overrideWithValue(
            PremiumPolicy(freeLaunchMode: false, userHasProPurchase: pro))
      ]);
      addTearDown(scope.dispose);
      final notifier = scope.read(overlaySettingsProvider.notifier);
      await notifier.ready;
      bool? allowed;
      await tester.pumpWidget(UncontrolledProviderScope(
          container: scope,
          child: MaterialApp(
              home: Scaffold(
                  body: Consumer(
                      builder: (context, ref, _) => Column(children: [
                            const StudioButton(),
                            TextButton(
                                onPressed: () async {
                                  allowed =
                                      await confirmStudioCapture(context, ref);
                                },
                                child: const Text('Capture'))
                          ]))))));
      await tester.tap(find.text('Templates'));
      await tester.pumpAndSettle();
      for (final style in StudioTemplate.values.skip(1)) {
        await tester.ensureVisible(find.text(style.label));
        await tester.tap(find.text(style.label));
        await tester.pumpAndSettle();
        expect(find.textContaining('Preview only'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      await tester.ensureVisible(find.text('Apply Project Sheet'));
      await tester.tap(find.text('Apply Project Sheet'));
      await tester.pumpAndSettle();
      expect(
          scope.read(overlaySettingsProvider).template, StudioTemplate.sheet);
      await tester.tap(find.text('Capture'));
      await tester.pumpAndSettle();
      final prompt = pro ? 'Upgrade to Studio' : 'Subscribe to Studio';
      expect(find.text(prompt), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(allowed, isFalse);
      expect(
          scope.read(overlaySettingsProvider).template, StudioTemplate.sheet);
      await notifier.setStudio(
          template: StudioTemplate.sheet, company: true, logo: '/saved');
      await tester.tap(find.text('Capture'));
      await tester.pumpAndSettle();
      expect(find.text(pro ? 'See Studio upgrade' : 'View Studio plans'),
          findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(allowed, isFalse);
      expect(scope.read(overlaySettingsProvider).studioCompany, isTrue);
      await tester.tap(find.text('Capture'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use Classic'));
      await tester.pumpAndSettle();
      expect(allowed, isTrue);
      expect(scope.read(overlaySettingsProvider).studioCompany, isFalse);
      expect(scope.read(overlaySettingsProvider).studioLogoPath, '/saved');
      await tester.tap(find.text('Capture'));
      await tester.pumpAndSettle();
      expect(find.text(prompt), findsNothing);
      expect(
          scope.read(overlaySettingsProvider).template, StudioTemplate.classic);
      expect(allowed, isTrue);
    });
  }
  test('Studio includes Pro benefits and requires its own logo', () async {
    const studio =
        PremiumPolicy(freeLaunchMode: false, userHasStudioPurchase: true);
    expect(studio.isPro, isTrue);
    expect(studio.canBrandStudio, isTrue);
    expect(studio.canUse(PremiumFeature.customBranding), isTrue);
    expect(studio.canUse(PremiumFeature.pdfReports), isTrue);
    const settings = OverlaySettings(template: StudioTemplate.sheet);
    Future<Uint8List?> render(OverlaySettings value) =>
        VideoWatermarkProcessor.generateRealtimeOverlayPng(
            snapshot: OverlayRenderSnapshot(
                data: data,
                settings: value,
                orientation: DeviceOrientation.portraitUp),
            width: 360,
            height: 640);
    final defaultFrame = await render(settings);
    final missing = await render(settings.copyWith(
        studioCompany: true,
        studioTitle: 'Hidden',
        studioLogoPath: 'no-such-company.png'));
    expect(missing, orderedEquals(defaultFrame!));
    final branded = await render(settings.copyWith(
        studioCompany: true,
        studioTitle: 'Acme',
        studioLogoPath: 'Assets/playstore.png'));
    expect(branded, isNot(orderedEquals(defaultFrame)));
  });
  test('five different overlays survive photo and realtime video processing',
      () async {
    final dir = await Directory.systemTemp.createTemp('sc-studio');
    addTearDown(() => dir.delete(recursive: true));
    final input = await File('${dir.path}/photo.png').writeAsBytes(
        (await rootBundle.load('Assets/playstore.png')).buffer.asUint8List());
    final frames = <List<int>>[];
    for (final template in StudioTemplate.values.skip(1)) {
      final settings = OverlaySettings(
          template: template,
          showAir: true,
          showHumidity: true,
          showPressure: true,
          showWeather: true);
      final snapshot = OverlayRenderSnapshot(
          data: data,
          settings: settings,
          orientation: DeviceOrientation.portraitUp);
      final png = await VideoWatermarkProcessor.generateRealtimeOverlayPng(
          snapshot: OverlayRenderSnapshot.fromJson(snapshot.toJson()),
          width: 540,
          height: 960);
      expect(png, isNotNull);
      for (final previous in frames) {
        expect(png, isNot(orderedEquals(previous)));
      }
      frames.add(png!);
      final jpeg = await WatermarkProcessor.drawOverlay(
          input, data, DeviceOrientation.landscapeLeft,
          settings: settings);
      expect(jpeg.take(2), [255, 216]);
    }
    expect(frames, hasLength(5));
  });
}
