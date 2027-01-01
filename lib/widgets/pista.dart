import 'package:flutter/material.dart';

/// Raia que contorna o boneco e se completa conforme o tempo passa.
class Pista extends StatelessWidget {
  final double progresso; // 0 a 1
  final Color cor;
  final Widget child;
  const Pista(
      {super.key,
      required this.progresso,
      required this.cor,
      required this.child});

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: 1.2,
      child: CustomPaint(
        painter: _PintorPista(progresso.clamp(0.0, 1.0), cor,
            cores.surfaceContainerHighest, cores.surfaceContainerLow),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 26),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _PintorPista extends CustomPainter {
  final double progresso;
  final Color cor;
  final Color raia;
  final Color fundo;
  _PintorPista(this.progresso, this.cor, this.raia, this.fundo);

  @override
  void paint(Canvas canvas, Size size) {
    const m = 7.0;
    final r = Rect.fromLTRB(m, m, size.width - m, size.height - m);
    const raio = Radius.circular(44);
    // Começa no alto, no meio, e corre no sentido horário.
    final volta = Path()
      ..moveTo(r.center.dx, r.top)
      ..lineTo(r.right - 44, r.top)
      ..arcToPoint(Offset(r.right, r.top + 44), radius: raio)
      ..lineTo(r.right, r.bottom - 44)
      ..arcToPoint(Offset(r.right - 44, r.bottom), radius: raio)
      ..lineTo(r.left + 44, r.bottom)
      ..arcToPoint(Offset(r.left, r.bottom - 44), radius: raio)
      ..lineTo(r.left, r.top + 44)
      ..arcToPoint(Offset(r.left + 44, r.top), radius: raio)
      ..close();
    canvas.drawPath(volta, Paint()..color = fundo);
    Paint traco(Color c) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round
      ..color = c;
    canvas.drawPath(volta, traco(raia));
    if (progresso <= 0) return;
    final metrica = volta.computeMetrics().first;
    canvas.drawPath(
        metrica.extractPath(0, metrica.length * progresso), traco(cor));
  }

  @override
  bool shouldRepaint(_PintorPista o) =>
      o.progresso != progresso ||
      o.cor != cor ||
      o.raia != raia ||
      o.fundo != fundo;
}
