import 'package:flutter/material.dart';

import '../../../core/l10n/strings.dart';
import '../../location/domain/place_category.dart';
import '../../location/ui/category_icon.dart';

/// Which kind of place: "any grocery", "any pharmacy"…
class CategoryPicker extends StatelessWidget {
  const CategoryPicker({super.key, required this.value, required this.onChanged});

  final PlaceCategory value;
  final ValueChanged<PlaceCategory> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final c in PlaceCategory.values)
              ChoiceChip(
                avatar: Icon(categoryIcon(c), size: 18, color: c == value ? scheme.onPrimary : scheme.onSurface),
                label: Text(s.categoryName(c)),
                selected: c == value,
                showCheckmark: false,
                onSelected: (_) => onChanged(c),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(s.anyPlaceHint, style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
      ],
    );
  }
}
