import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Desenho do caminho feito. Sem mapa de fundo, para funcionar sem internet.
class Trajeto extends StatelessWidget {
  final String pontos;
  const Trajeto(this.pontos, {super.key});

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Container(
      height: 200,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: cores.surfaceContainerLow,
          borderRadius: BorderRadius.circular(28)),
      child: CustomPaint(
          size: Size.infinite,
          painter: _PintorTrajeto(pontos, cores.primary, cores.tertiary)),
    );
  }
}

class _PintorTrajeto extends CustomPainter {
  final String pontos;
  final Color cor;
  final Color corFim;
  _PintorTrajeto(this.pontos, this.cor, this.corFim);

  @override
  void paint(Canvas canvas, Size s) {
    final p = <Offset>[];
    for (final x in pontos.split(';')) {
      final v = x.split(',').map(double.tryParse).toList();
      if (v.length == 2 && v[0] != null && v[1] != null) {
        // Um grau de longitude encolhe longe do equador.
        p.add(Offset(v[1]! * math.cos(v[0]! * math.pi / 180), -v[0]!));
      }
    }
    if (p.length < 2) return;
    var r = Rect.fromPoints(p.first, p.first);
    for (final x in p) {
      r = r.expandToInclude(Rect.fromPoints(x, x));
    }
    final escala = math.min(s.width / math.max(r.width, 1e-6),
        s.height / math.max(r.height, 1e-6));
    Offset t(Offset o) => s.center(Offset.zero) + (o - r.center) * escala;
    final path = Path()..moveTo(t(p.first).dx, t(p.first).dy);
    for (final x in p.skip(1)) {
      path.lineTo(t(x).dx, t(x).dy);
    }
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = cor);
    canvas.drawCircle(t(p.first), 7, Paint()..color = cor);
    canvas.drawCircle(t(p.last), 7, Paint()..color = corFim);
  }

  @override
  bool shouldRepaint(_PintorTrajeto o) => o.pontos != pontos || o.cor != cor;
}
