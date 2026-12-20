import 'package:flutter/material.dart';

import '../../app/app_scope.dart';
import '../../core/ads/ads_service.dart';
import '../../core/l10n/strings.dart';

/// "Support the app": explains the ad, plays one rewarded video only if the
/// user taps "Watch ad", then says thank you.
Future<void> showSupportSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => const _SupportSheet(),
  );
}

class _SupportSheet extends StatefulWidget {
  const _SupportSheet();

  @override
  State<_SupportSheet> createState() => _SupportSheetState();
}

class _SupportSheetState extends State<_SupportSheet> {
  bool _busy = false;
  SupportAdResult? _result;

  Future<void> _watch() async {
    setState(() => _busy = true);
    final result = await AppScope.read(context).ads.watchSupportAd();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _result = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final ads = AppScope.of(context).ads;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final thanked = _result == SupportAdResult.rewarded;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(thanked ? Icons.favorite : Icons.favorite_border, color: scheme.primary, size: 32),
            const SizedBox(height: 12),
            Text(thanked ? s.supportThanksTitle : s.supportTitle, style: text.titleLarge),
            const SizedBox(height: 8),
            Text(thanked ? s.supportThanksBody : s.supportBody, style: text.bodyMedium),
            if (ads.thanks > 0) ...[
              const SizedBox(height: 8),
              Text(s.supportThanksCount(ads.thanks), style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
            ],
            if (_result == SupportAdResult.unavailable) ...[
              const SizedBox(height: 12),
              Text(s.supportUnavailable, style: text.bodyMedium?.copyWith(color: scheme.error)),
            ],
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: _busy ? null : () => Navigator.of(context).pop(),
                  child: Text(thanked ? s.done : s.notNow),
                ),
                if (!thanked) ...[
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _busy ? null : _watch,
                    icon: _busy
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.play_arrow),
                    label: Text(s.watchAd),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
