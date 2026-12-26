import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:surveycam/core/monetization/premium_access_gate.dart';
import 'package:surveycam/core/monetization/premium_feature.dart';
import 'package:surveycam/core/monetization/premium_policy.dart';
import '../../overlay/domain/overlay_settings.dart';
import '../../overlay/presentation/overlay_settings_provider.dart';

/// One set of appearance controls for the template sheet and Overlay Settings.
class OverlayAppearanceControls extends ConsumerStatefulWidget {
  const OverlayAppearanceControls({super.key, this.inTemplateSheet = false});
  final bool inTemplateSheet;
  @override
  ConsumerState<OverlayAppearanceControls> createState() => _AppearanceState();
}

class _AppearanceState extends ConsumerState<OverlayAppearanceControls> {
  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(overlaySettingsProvider);
    final notifier = ref.read(overlaySettingsProvider.notifier);
    final canUseOverlayColors = ref.watch(premiumPolicyProvider
        .select((p) => p.canUse(PremiumFeature.overlayColors)));
    final studio = widget.inTemplateSheet || settings.usesStudio;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (studio) ...[
        SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Use template colors',
                style: TextStyle(color: Colors.white, fontSize: 14)),
            subtitle: const Text(
                'Choose a swatch to use your overlay colors. Opacity applies to both styles.',
                style: TextStyle(fontSize: 12, color: Colors.white70)),
            value: !settings.studioCustomColors,
            onChanged: (enabled) => notifier.useStudioColors(!enabled)),
        const SizedBox(height: 8),
      ],
      _buildSliderRow(
        "Background Opacity",
        settings.backgroundOpacity,
        notifier.setBackgroundOpacity,
      ),
      const SizedBox(height: 20),
      _buildColorRow(
        "Background Color",
        notifier.setBackgroundColor,
        studio && !settings.studioCustomColors
            ? null
            : settings.backgroundColor,
        [
          Colors.white,
          Colors.black,
          const Color(0xFF1976D2),
          const Color(0xFF2E7D32),
        ],
        canUseOverlayColors: canUseOverlayColors,
      ),
      const SizedBox(height: 20),
      _buildColorRow(
        "Text Color",
        notifier.setTextColor,
        studio && !settings.studioCustomColors ? null : settings.textColor,
        [
          Colors.white,
          Colors.black,
          Colors.yellow.shade100,
          Colors.blue.shade100,
        ],
        canUseOverlayColors: canUseOverlayColors,
      ),
      if (studio &&
          settings.studioCustomColors &&
          settings.studioInk != settings.textColor)
        const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('Text contrast adjusted for readability.',
                style: TextStyle(fontSize: 12, color: Colors.white70))),
    ]);
  }

  Widget _buildSliderRow(
    String label,
    double value,
    ValueChanged<double> onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            Text(
              "${(value * 100).round()}%",
              style: const TextStyle(
                color: Colors.blueAccent,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3,
            thumbShape: const RoundSliderThumbShape(
              enabledThumbRadius: 7,
              elevation: 3,
            ),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
            activeTrackColor: Colors.blueAccent,
            inactiveTrackColor: Colors.white10,
          ),
          child: Slider(
            value: value,
            onChanged: onChanged,
            divisions: 20,
          ),
        ),
      ],
    );
  }

  Widget _buildColorRow(
    String label,
    ValueChanged<Color> onSelect,
    Color? current,
    List<Color> options, {
    required bool canUseOverlayColors,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ),
            if (!canUseOverlayColors)
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    color: Colors.amberAccent,
                    size: 13,
                  ),
                  SizedBox(width: 4),
                  Text(
                    'White & black free',
                    style: TextStyle(
                      color: Colors.amberAccent,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: options.map((color) {
            final requiresPro = !isFreeOverlayColor(color);
            return _colorOption(
              label,
              onSelect,
              color,
              current == color,
              isLocked: requiresPro && !canUseOverlayColors,
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _colorOption(
    String label,
    ValueChanged<Color> onTap,
    Color color,
    bool isSelected, {
    required bool isLocked,
  }) {
    return Semantics(
      button: true,
      selected: isSelected,
      label: isLocked ? 'SurveyCam Pro overlay color' : 'Overlay color',
      child: GestureDetector(
        key: ValueKey('$label-${color.toARGB32()}'),
        onTap: () async {
          if (isLocked) {
            final unlocked = await requestPremiumFeatureAccess(
              context: context,
              ref: ref,
              feature: PremiumFeature.overlayColors,
            );
            if (unlocked && mounted) onTap(color);
            return;
          }
          onTap(color);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: isSelected ? Colors.blueAccent : Colors.white10,
              width: isSelected ? 3 : 1,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.blueAccent.withValues(alpha: 0.4),
                      blurRadius: 10,
                    )
                  ]
                : null,
          ),
          child: isLocked
              ? Container(
                  margin: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.62),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.lock_rounded,
                    color: Colors.white,
                    size: 16,
                  ),
                )
              : isSelected
                  ? const Icon(
                      Icons.check_rounded,
                      color: Colors.blueAccent,
                      size: 24,
                    )
                  : null,
        ),
      ),
    );
  }
}
