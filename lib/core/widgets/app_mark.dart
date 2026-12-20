import 'package:flutter/material.dart';

/// The app's mark from the Tonal design: a sage tile with a target ring and
/// a small peach "ping". Drawn in code so it stays sharp at any size.
class AppMark extends StatelessWidget {
  const AppMark({super.key, this.size = 34});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.32),
      child: CustomPaint(size: Size.square(size), painter: _MarkPainter()),
    );
  }
}

class _MarkPainter extends CustomPainter {
  static const _sage = Color(0xFFCDEBD9);
  static const _forest = Color(0xFF11402A);
  static const _peach = Color(0xFFFF8A5C);

  @override
  void paint(Canvas canvas, Size size) {
    // Design is on a 108-unit grid.
    final u = size.width / 108;
    canvas.drawRect(Offset.zero & size, Paint()..color = _sage);
    canvas.drawCircle(
      Offset(54 * u, 54 * u),
      28 * u,
      Paint()
        ..color = _forest
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6 * u,
    );
    canvas.drawCircle(Offset(54 * u, 54 * u), 9 * u, Paint()..color = _forest);
    canvas.drawCircle(Offset(74 * u, 34 * u), 12 * u, Paint()..color = _sage);
    canvas.drawCircle(Offset(74 * u, 34 * u), 8 * u, Paint()..color = _peach);
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => false;
}
