import 'package:flutter/material.dart';

/// The Tonal segmented control: a grey pill track, the chosen option a
/// solid ink pill. Equal-width options, no icons or check marks.
class PillSegmented<T> extends StatelessWidget {
  const PillSegmented({super.key, required this.options, required this.value, required this.onChanged});

  /// Value → label, in display order.
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: ShapeDecoration(color: scheme.surfaceContainerHigh, shape: const StadiumBorder()),
      child: Row(
        children: [
          for (final e in options.entries)
            Expanded(
              child: Semantics(
                button: true,
                selected: e.key == value,
                child: Material(
                  color: e.key == value ? scheme.primary : Colors.transparent,
                  shape: const StadiumBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: e.key == value ? null : () => onChanged(e.key),
                    child: Container(
                      height: 36,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        e.value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: e.key == value ? FontWeight.w600 : FontWeight.w500,
                          color: e.key == value ? scheme.onPrimary : scheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
