import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Chuva de confete, uma vez só, ao subir de nível.
class Confete extends StatefulWidget {
  const Confete({super.key});

  @override
  State<Confete> createState() => _ConfeteState();
}

class _ConfeteState extends State<Confete>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 3200));
  bool _comecou = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_comecou || (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      return;
    }
    _comecou = true;
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: CustomPaint(
          size: Size.infinite,
          painter: _PintorConfete(_c, Theme.of(context).colorScheme),
        ),
      );
}

class _PintorConfete extends CustomPainter {
  final Animation<double> t;
  final ColorScheme cores;
  _PintorConfete(this.t, this.cores) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size s) {
    if (t.value <= 0 || t.value >= 1) return;
    final sorte = math.Random(7);
    final tons = [
      cores.primary,
      cores.tertiary,
      const Color(0xFFE5A50A),
      const Color(0xFF1FA2B8),
    ];
    for (var i = 0; i < 90; i++) {
      final x0 = sorte.nextDouble() * s.width;
      final atraso = sorte.nextDouble() * 0.35;
      final vel = 0.9 + sorte.nextDouble() * 0.6;
      final giro = sorte.nextDouble() * 6;
      final f = ((t.value - atraso) / (1 - atraso)).clamp(0.0, 1.0);
      if (f <= 0) continue;
      canvas.save();
      canvas.translate(x0 + math.sin(f * 8 + giro) * 16,
          -20 + f * vel * (s.height + 40));
      canvas.rotate(giro + f * 9);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              const Rect.fromLTWH(-4, -6, 8, 12), const Radius.circular(2)),
          Paint()
            ..color = tons[i % tons.length]
                .withAlpha((255 * (1 - f * f)).round().clamp(0, 255)));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_PintorConfete o) => false;
}
