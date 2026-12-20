import 'package:flutter/material.dart';

/// A group of controls, used by the editor and Settings. As in the Tonal
/// design, the title sits above the card as a small muted label and the
/// card itself is a big soft white (or near-black) shape.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, this.title, this.subtitle, required this.children, this.padding});

  final String? title;
  final String? subtitle;
  final List<Widget> children;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: Text(title!, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: muted)),
          ),
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          child: Padding(
            padding: padding ?? const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (subtitle != null) ...[
                  Text(subtitle!, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                  const SizedBox(height: 8),
                ],
                ...children,
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A tappable row showing a label and its current value.
class ValueTile extends StatelessWidget {
  const ValueTile({super.key, required this.icon, required this.label, required this.value, this.onTap});

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: scheme.onSurfaceVariant),
      title: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: TextStyle(fontSize: 14, color: scheme.secondary, fontWeight: FontWeight.w600)),
          if (onTap != null) Icon(Icons.chevron_right, color: scheme.outline),
        ],
      ),
      onTap: onTap,
    );
  }
}

/// A white card of [SettingsRow]s with hairlines between them, as in the
/// Tonal Settings design.
class RowGroup extends StatelessWidget {
  const RowGroup({super.key, this.title, required this.rows});

  final String? title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final divider = Theme.of(context).colorScheme.outlineVariant;
    return SectionCard(
      title: title,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) Divider(height: 1, thickness: 1, color: divider),
          rows[i],
        ],
      ],
    );
  }
}

/// One Settings row: a label (and optional hint) on the left, the current
/// value and a chevron on the right, or any [trailing] widget.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.label,
    this.hint,
    this.value,
    this.leading,
    this.trailing,
    this.onTap,
  });

  final String label;
  final String? hint;
  final String? value;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 12)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: scheme.onSurface)),
                    if (hint != null) ...[
                      const SizedBox(height: 2),
                      Text(hint!, style: TextStyle(fontSize: 12, height: 1.3, color: muted)),
                    ],
                  ],
                ),
              ),
              if (value != null) ...[
                const SizedBox(width: 8),
                Text(value!, style: TextStyle(fontSize: 14, color: muted)),
              ],
              if (trailing != null) ...[const SizedBox(width: 8), trailing!]
              else if (onTap != null) Icon(Icons.chevron_right, size: 20, color: muted),
            ],
          ),
        ),
      ),
    );
  }
}
