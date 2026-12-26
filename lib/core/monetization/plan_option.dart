import 'package:flutter/material.dart';

/// Selecting a row never starts a purchase. Keep the local Play price visible
/// even with large fonts, long currency symbols or a narrow viewport.
class PlanOption extends StatelessWidget {
  const PlanOption(
      {super.key,
      required this.title,
      required this.price,
      required this.selected,
      required this.onSelect,
      this.detail});
  final String title;
  final Widget price;
  final bool selected;
  final VoidCallback? onSelect;
  final String? detail;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).colorScheme;
    final border = selected ? theme.primary : theme.outlineVariant;
    return Semantics(
        selected: selected,
        button: true,
        child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
                color: selected
                    ? theme.primary.withValues(alpha: 0.09)
                    : theme.surfaceContainer,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: border, width: selected ? 1.6 : 1)),
                child: InkWell(
                    onTap: onSelect,
                    child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 13),
                        child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                  selected
                                      ? Icons.radio_button_checked
                                      : Icons.radio_button_off,
                                  size: 20,
                                  color: selected
                                      ? theme.primary
                                      : theme.onSurfaceVariant),
                              const SizedBox(width: 10),
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                    Wrap(
                                        spacing: 10,
                                        runSpacing: 4,
                                        alignment: WrapAlignment.spaceBetween,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(title,
                                              style: TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 15,
                                                  color: theme.onSurface)),
                                          DefaultTextStyle.merge(
                                              style: TextStyle(
                                                  color: selected
                                                      ? theme.primary
                                                      : theme.onSurface,
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w800),
                                              child: price),
                                        ]),
                                    if (detail != null) ...[
                                      const SizedBox(height: 4),
                                      Text(detail!,
                                          style: TextStyle(
                                              color: theme.onSurfaceVariant,
                                              fontSize: 12,
                                              height: 1.35))
                                    ]
                                  ]))
                            ]))))));
  }
}
