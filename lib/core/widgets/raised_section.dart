import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// A big rounded coloured section of Home, lifted off the background the
/// same way as the white cards (see [kSectionElevation]).
class RaisedSection extends StatelessWidget {
  const RaisedSection({super.key, required this.tone, required this.child});

  final KindTone tone;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: tone.container,
      elevation: dark ? 0 : kSectionElevation,
      shadowColor: kSectionShadow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: dark ? BorderSide(color: tone.accent.withValues(alpha: 0.2)) : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}
