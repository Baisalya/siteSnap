import 'dart:io';
import 'package:flutter_riverpod/legacy.dart';
import 'overlay_appearance_controls.dart';
import 'package:surveycam/core/monetization/pro_upgrade_screen.dart';
import 'package:surveycam/core/monetization/business.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:surveycam/core/monetization/studio_plans.dart';
import 'package:surveycam/core/monetization/premium_policy.dart';
import '../../overlay/domain/overlay_settings.dart';
import '../../overlay/presentation/live_overlay_painter.dart';
import '../../overlay/presentation/overlay_preview_state.dart';
import '../../overlay/presentation/overlay_settings_provider.dart';
import '../../overlay/presentation/studio_art.dart';

// A reference belongs to the viewfinder, never to the capture render tree.
final _angleReference = StateProvider.autoDispose<String?>((ref) => null);

class AngleReference extends ConsumerWidget {
  const AngleReference({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = ref.watch(_angleReference);
    if (path == null || !ref.watch(premiumPolicyProvider).canUseVisitTools) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
        child: Opacity(
            opacity: .32,
            child: Image.file(File(path),
                cacheWidth: 900,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const SizedBox.shrink())));
  }
}

const _gold = Color(0xffffc755);
const _panel = Color(0xff121922);

class StudioButton extends ConsumerWidget {
  const StudioButton({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active =
        ref.watch(overlaySettingsProvider.select((s) => s.usesStudio));
    return TextButton.icon(
        onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              useSafeArea: true,
              backgroundColor: _panel,
              showDragHandle: true,
              builder: (_) => const StudioSheet(),
            ),
        style: TextButton.styleFrom(
            foregroundColor: active ? _gold : Colors.white,
            backgroundColor:
                active ? const Color(0xff473923) : const Color(0xff252c36),
            padding: const EdgeInsets.symmetric(horizontal: 11),
            minimumSize: const Size(0, 34)),
        icon: const Icon(Icons.dashboard_customize_rounded, size: 16),
        label: const Text('Templates', style: TextStyle(fontSize: 12)));
  }
}

class StudioSheet extends ConsumerStatefulWidget {
  const StudioSheet({super.key});
  @override
  ConsumerState<StudioSheet> createState() => _StudioSheetState();
}

class _StudioSheetState extends ConsumerState<StudioSheet> {
  late StudioTemplate template;
  late bool company;
  late bool satellite;
  late double scale;
  late String? logo;
  late final TextEditingController title;
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(overlaySettingsProvider);
    template = settings.template;
    company = settings.studioCompany;
    satellite = settings.satelliteMap;
    scale = settings.studioScale;
    logo = settings.studioLogoPath;
    title = TextEditingController(text: settings.studioTitle);
  }

  @override
  void dispose() {
    title.dispose();
    super.dispose();
  }

  Future<void> pick() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final image = await ImagePicker().pickImage(
          source: ImageSource.gallery, maxHeight: 384, maxWidth: 384);
      if (image != null && mounted) {
        final bytes = await image.readAsBytes();
        if (bytes.length > 2500000) throw const FormatException();
        final decoded = await decodeImageFromList(bytes);
        decoded.dispose();
        if (mounted) {
          setState(() {
            logo = image.path;
            company = true;
          });
        }
      }
    } catch (_) {
      if (mounted) setState(() => error = 'Choose a smaller PNG or JPG logo.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _pruneLogos(String? keep) async {
    try {
      final dir = await getApplicationSupportDirectory();
      final earliest = DateTime.now().subtract(const Duration(days: 1));
      await for (final file in dir.list(followLinks: false)) {
        if (file is! File ||
            file.path == keep ||
            !RegExp(r'^studio_[0-9]+[.]img$')
                .hasMatch(file.uri.pathSegments.last)) {
          continue;
        }
        if ((await file.lastModified()).isBefore(earliest)) await file.delete();
      }
    } on FileSystemException {
      // Try again on the next replacement.
    }
  }

  Future<void> apply() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final original = ref.read(overlaySettingsProvider).studioLogoPath;
      var path = logo;
      if (company &&
          template != StudioTemplate.classic &&
          (path == null || !await File(path).exists())) {
        if (mounted) setState(() => error = 'Choose your company logo first.');
        return;
      }
      if (path != null && path != original) {
        final dir = await getApplicationSupportDirectory();
        final file = await File(path).copy(
            '${dir.path}/studio_${DateTime.now().microsecondsSinceEpoch}.img');
        path = file.path;
      }
      if (!mounted) return;
      await ref.read(overlaySettingsProvider.notifier).setStudio(
          template: template,
          company: company,
          satelliteMap: satellite,
          studioScale:
              ref.read(premiumPolicyProvider).canResizeStudio ? scale : null,
          logo: path,
          clearLogo: path == null,
          title: title.text.trim());
      if (mounted) Navigator.pop(context);
      // Keep recently replaced logos for background saves that still
      // reference them. Never remove a file belonging to a classic preset.
      if (original != path) {
        await _pruneLogos(path);
      }
    } catch (_) {
      if (mounted) {
        setState(
            () => error = 'Could not save the template. Please try again.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(overlayPreviewProvider);
    final s = ref.watch(effectiveOverlaySettingsProvider);
    final hasStudio =
        ref.watch(premiumPolicyProvider.select((p) => p.canBrandStudio));
    final canResize =
        ref.watch(premiumPolicyProvider.select((p) => p.canResizeStudio));
    final team = ref.watch(premiumPolicyProvider).hasBusiness &&
        ref.watch(businessProvider).assigned;
    final custom = company && logo != null;
    // Trial artwork lives in this chooser only. Capture paths read the
    // verified, filtered effective settings, never this preview.
    final preview = team
        ? s.copyWith(studioScale: scale)
        : s.copyWith(
            studioScale: canResize ? scale : 1.0,
            template: template,
            studioCompany: custom,
            satelliteMap: satellite,
            studioLogoPath: logo,
            clearStudioLogo: !custom,
            studioTitle: title.text.trim());
    final art = StudioArt.preview(ref, preview);
    final studio = preview.usesStudio;
    const icons = [
      Icons.photo_camera_outlined,
      Icons.map_outlined,
      Icons.speed_rounded,
      Icons.construction_rounded,
      Icons.schedule_rounded,
      Icons.table_chart_outlined
    ];
    return Theme(
        data: ThemeData.dark(useMaterial3: true).copyWith(
            colorScheme: const ColorScheme.dark(
                primary: _gold, onPrimary: Colors.black)),
        child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                  16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      const Expanded(
                          child: Text('Watermark templates',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 19))),
                      IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close),
                          tooltip: 'Close')
                    ]),
                    ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                            height: 185,
                            decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                    colors: [
                                  Color(0xff476586),
                                  Color(0xffb9a790),
                                  Color(0xff465863)
                                ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight)),
                            child: CustomPaint(
                                painter: LiveOverlayPainter(
                                    data, DeviceOrientation.portraitUp,
                                    settings: preview,
                                    art: art,
                                    chooser: true)))),
                    if (studio) ...[
                      const SizedBox(height: 6),
                      Row(children: [
                        const Expanded(
                            child: Text('Watermark size',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600))),
                        if (canResize) ...[
                          Text('${(scale * 100).round()}%',
                              style: const TextStyle(
                                  color: _gold, fontWeight: FontWeight.bold)),
                          IconButton(
                              tooltip: 'Reset to Classic size',
                              onPressed: busy || scale == 1
                                  ? null
                                  : () => setState(() => scale = 1),
                              icon: const Icon(Icons.restart_alt_rounded)),
                        ] else
                          TextButton.icon(
                              onPressed: () => showStudioPlans(context),
                              icon: const Icon(Icons.lock_outline_rounded,
                                  size: 16),
                              label: const Text('Studio')),
                      ]),
                      if (canResize)
                        Row(children: [
                          const Icon(Icons.photo_size_select_small_rounded,
                              size: 17),
                          Expanded(
                              child: Slider(
                            key: const Key('studio-size'),
                            min: OverlaySettings.minStudioScale,
                            max: OverlaySettings.maxStudioScale,
                            divisions: 11,
                            value: scale,
                            label: '${(scale * 100).round()}%',
                            semanticFormatterCallback: (v) =>
                                '${(v * 100).round()}%',
                            onChanged: busy
                                ? null
                                : (v) => setState(
                                    () => scale = (v * 100).round() / 100),
                          )),
                          const Icon(Icons.photo_size_select_large_rounded,
                              size: 22)
                        ])
                      else
                        const Text('Classic size · Unlock resizing with Studio',
                            style:
                                TextStyle(fontSize: 12, color: Colors.white70)),
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        leading: const Icon(Icons.palette_outlined, size: 20),
                        title: const Text('Colors & opacity',
                            style: TextStyle(fontSize: 14)),
                        subtitle: Text(
                            'Overlay Settings · ${(s.backgroundOpacity * 100).round()}%',
                            style: const TextStyle(
                                fontSize: 12, color: Colors.white70)),
                        children: const [
                          OverlayAppearanceControls(inTemplateSheet: true),
                          Padding(
                              padding: EdgeInsets.symmetric(vertical: 8),
                              child: Text(
                                  'Colors and opacity save automatically in Overlay Settings.',
                                  style: TextStyle(
                                      color: Colors.white70, fontSize: 12))),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    if (hasStudio)
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading:
                              const Icon(Icons.compare_rounded, color: _gold),
                          title: const Text('Match a previous photo'),
                          subtitle: Text(ref.watch(_angleReference) == null
                              ? 'Use a faint reference in the viewfinder only'
                              : 'Guide on · Tap to remove'),
                          trailing: Icon(ref.watch(_angleReference) == null
                              ? Icons.add_photo_alternate_outlined
                              : Icons.close),
                          onTap: busy
                              ? null
                              : () async {
                                  if (ref.read(_angleReference) != null) {
                                    ref.read(_angleReference.notifier).state =
                                        null;
                                    return;
                                  }
                                  try {
                                    final image = await ImagePicker()
                                        .pickImage(source: ImageSource.gallery);
                                    if (!mounted ||
                                        image == null ||
                                        !ref
                                            .read(premiumPolicyProvider)
                                            .canUseVisitTools) {
                                      return;
                                    }
                                    ref.read(_angleReference.notifier).state =
                                        image.path;
                                    if (context.mounted) Navigator.pop(context);
                                  } catch (_) {
                                    if (mounted) {
                                      setState(() => error =
                                          'Could not open the reference photo.');
                                    }
                                  }
                                }),
                    if (team) ...[
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.business_rounded),
                          title: Text(s.studioTitle),
                          subtitle: Text(
                              'Team template · ${s.template.label}\n${s.teamLine}'),
                          trailing: const Icon(Icons.arrow_forward_ios),
                          onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                  builder: (_) =>
                                      const ProUpgradeScreen(business: true)))),
                      FilledButton(
                          onPressed: () async {
                            if (!ref
                                .read(premiumPolicyProvider)
                                .canResizeStudio) {
                              return;
                            }
                            await ref
                                .read(overlaySettingsProvider.notifier)
                                .setStudioScale(scale);
                            if (context.mounted) Navigator.pop(context);
                          },
                          child: const Text('Apply size')),
                    ] else ...[
                      LayoutBuilder(builder: (context, box) {
                        final cols = box.maxWidth < 300 ? 2 : 3;
                        return Wrap(spacing: 6, runSpacing: 6, children: [
                          for (final style in StudioTemplate.values)
                            SizedBox(
                                width: (box.maxWidth - (cols - 1) * 6) / cols,
                                child: OutlinedButton(
                                    onPressed: busy
                                        ? null
                                        : () => setState(() {
                                              template = style;
                                              error = null;
                                            }),
                                    style: OutlinedButton.styleFrom(
                                        foregroundColor: template == style
                                            ? _gold
                                            : Colors.white,
                                        backgroundColor: template == style
                                            ? const Color(0xff423622)
                                            : const Color(0xff202a38),
                                        side: BorderSide(
                                            color: template == style
                                                ? _gold
                                                : Colors.transparent),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(13)),
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 10, horizontal: 3)),
                                    child: Column(children: [
                                      Icon(icons[style.index], size: 21),
                                      const SizedBox(height: 5),
                                      Text(style.label,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(fontSize: 12)),
                                    ])))
                        ]);
                      }),
                      const SizedBox(height: 12),
                      if (studio && !hasStudio)
                        const Padding(
                            padding: EdgeInsets.only(bottom: 10),
                            child: Text(
                                'Preview only · Capture with Studio or Business. Classic is free.',
                                style: TextStyle(color: _gold, fontSize: 13))),
                      if (template == StudioTemplate.map) ...[
                        SegmentedButton<bool>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                                value: false,
                                icon: Icon(Icons.map_outlined),
                                label: Text('Roads')),
                            ButtonSegment(
                                value: true,
                                icon: Icon(Icons.satellite_alt),
                                label: Text('Satellite')),
                          ],
                          selected: {satellite},
                          onSelectionChanged: busy
                              ? null
                              : (s) => setState(() => satellite = s.single),
                        ),
                        Row(children: [
                          Expanded(
                              child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Text(
                                !s.showCoordinates
                                    ? 'Enable coordinates to show a map.'
                                    : satellite
                                        ? '2021 satellite image. Apply to load your area. Roads or GPS appear if imagery is unavailable.'
                                        : 'Apply to load your area from OpenFreeMap. Offline captures use GPS when available.',
                                style: const TextStyle(
                                    fontSize: 12, color: Colors.white70)),
                          )),
                          if (satellite)
                            IconButton(
                              icon: const Icon(Icons.info_outline_rounded,
                                  size: 20),
                              tooltip: 'Map credits',
                              onPressed: () => showDialog<void>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Map credits'),
                                  content: const SingleChildScrollView(
                                      child: SelectableText(
                                          '© ESA WorldCover project 2021 / Contains modified Copernicus Sentinel data (2021) processed by ESA WorldCover consortium\n\n'
                                          'Sentinel-2 imagery via Terrascope. Cropped with a location marker added on your device.\n\n'
                                          'https://doi.org/10.5281/zenodo.7254221\n\n'
                                          'CC BY 4.0\nhttps://creativecommons.org/licenses/by/4.0/')),
                                  actions: [
                                    TextButton(
                                        onPressed: () => Navigator.pop(ctx),
                                        child: const Text('Close'))
                                  ],
                                ),
                              ),
                            ),
                        ]),
                      ],
                      if (studio) ...[
                        SegmentedButton<bool>(
                            segments: const [
                              ButtonSegment(
                                  value: false,
                                  label: Text('SurveyCam logo',
                                      textAlign: TextAlign.center)),
                              ButtonSegment(
                                  value: true,
                                  label: Text('Company logo',
                                      textAlign: TextAlign.center)),
                            ],
                            selected: {
                              company
                            },
                            onSelectionChanged: busy
                                ? null
                                : (values) => setState(() {
                                      company = values.single;
                                      error = null;
                                    })),
                        if (company) ...[
                          const SizedBox(height: 8),
                          Row(children: [
                            Expanded(
                                child: OutlinedButton.icon(
                                    onPressed: busy ? null : pick,
                                    icon: const Icon(
                                        Icons.add_photo_alternate_outlined),
                                    label: Text(logo == null
                                        ? 'Choose logo'
                                        : 'Replace logo'))),
                            if (logo != null)
                              IconButton(
                                  onPressed: busy
                                      ? null
                                      : () => setState(() {
                                            logo = null;
                                            company = false;
                                          }),
                                  icon: const Icon(Icons.delete_outline),
                                  tooltip: 'Remove Studio logo'),
                          ]),
                          TextField(
                              controller: title,
                              maxLength: 48,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                  labelText: 'Company name (optional)',
                                  counterText: '')),
                          const SizedBox(height: 10),
                          Text(
                              hasStudio
                                  ? 'Studio active'
                                  : 'Your saved logo stays available when you upgrade.',
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 13)),
                          if (!hasStudio)
                            TextButton(
                                onPressed: () => showStudioPlans(context),
                                child: const Text('Studio plans & restore')),
                        ],
                      ] else
                        const Text(
                            'Original overlay and saved branding presets.',
                            style: TextStyle(color: Colors.white70)),
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading:
                              const Icon(Icons.groups_rounded, color: _gold),
                          title: const Text('SurveyCam Business'),
                          subtitle: const Text(
                              'Manage a field team or join with an invite'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                  builder: (_) =>
                                      const ProUpgradeScreen(business: true)))),
                      if (error != null)
                        Text(error!,
                            style: const TextStyle(color: Colors.orangeAccent)),
                      const SizedBox(height: 12),
                      FilledButton(
                          onPressed: busy ? null : apply,
                          child: Text('Apply ${template.label}')),
                    ],
                  ]),
            )));
  }
}

/// Called only at the start of a capture, never when stopping a recording.
Future<bool> confirmStudioCapture(BuildContext context, WidgetRef ref) async {
  await ref.read(overlaySettingsProvider.notifier).ready;
  if (!context.mounted) return false;
  if (ref.read(templateCaptureAllowedProvider)) return true;
  final template = ref.read(effectiveOverlaySettingsProvider).template;
  final pro = ref.read(premiumPolicyProvider).userHasProPurchase;
  final classic = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      scrollable: true,
      icon: const Icon(Icons.workspace_premium_outlined),
      title: Text(pro ? 'Upgrade to Studio' : 'Subscribe to Studio'),
      content: Text(
          '${template.label} is a preview. Capture photos and videos with all five designs on Studio or Business. '
          '${pro ? 'Your Pro features stay available in Classic.' : 'Use Classic to keep capturing for free.'}'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Use Classic')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(pro ? 'See Studio upgrade' : 'View Studio plans')),
      ],
    ),
  );
  if (!context.mounted || classic == null) return false;
  if (!classic) {
    await showStudioPlans(context);
    return false;
  }
  await ref
      .read(overlaySettingsProvider.notifier)
      .setStudio(template: StudioTemplate.classic, company: false);
  return context.mounted && ref.read(templateCaptureAllowedProvider);
}
