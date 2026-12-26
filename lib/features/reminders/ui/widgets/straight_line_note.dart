import 'package:flutter/material.dart';

import '../../../../core/l10n/strings.dart';

/// Says that the distances on the cards are not road distances.
class StraightLineNote extends StatelessWidget {
  const StraightLineNote({super.key});

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Row(
        children: [
          Icon(Icons.info_outline, size: 14, color: muted),
          const SizedBox(width: 6),
          Expanded(child: Text(S.of(context).straightLineNote, style: TextStyle(fontSize: 12, color: muted))),
        ],
      ),
    );
  }
}
