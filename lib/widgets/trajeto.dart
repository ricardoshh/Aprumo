import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../corrida.dart';

/// Desenho do caminho feito. Sem mapa de fundo, para funcionar sem internet.
class Trajeto extends StatelessWidget {
  final String pontos;

  /// Segundos de cada km, para colorir pelo ritmo. Vazio usa uma cor só.
  final List<int> parciais;
  final double altura;
  const Trajeto(this.pontos,
      {super.key, this.parciais = const [], this.altura = 200});

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Desenho do percurso',
      child: Container(
        height: altura,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
            color: cores.surfaceContainerLow,
            borderRadius: BorderRadius.circular(28)),
        child: CustomPaint(
            size: Size.infinite,
            painter: _PintorTrajeto(pontos, parciais, cores)),
      ),
    );
  }
}

/// Explica as marcas do desenho.
class LegendaTrajeto extends StatelessWidget {
  final bool porRitmo;
  const LegendaTrajeto({super.key, required this.porRitmo});

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    Widget item(Color c, String s) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Text(s),
          ],
        );
    return Wrap(
      spacing: 16,
      runSpacing: 6,
      children: [
        item(cores.tertiary, 'Início'),
        item(cores.onSurface, 'Fim'),
        if (porRitmo) ...[
          item(cores.primary, 'Km mais rápido'),
          item(corLenta(cores), 'Mais lento'),
        ],
      ],
    );
  }
}

Color corLenta(ColorScheme c) =>
    Color.lerp(c.primary, c.surfaceContainerLow, 0.65)!;

class _PintorTrajeto extends CustomPainter {
  final String pontos;
  final List<int> parciais;
  final ColorScheme cores;
  _PintorTrajeto(this.pontos, this.parciais, this.cores);

  @override
  void paint(Canvas canvas, Size s) {
    final bruto = lerPontos(pontos);
    if (bruto.length < 2) return;
    // Um grau de longitude encolhe longe do equador.
    final k = math.cos(bruto.first.$1 * math.pi / 180);
    final p = [for (final (lat, lon) in bruto) Offset(lon * k, -lat)];
    var r = Rect.fromPoints(p.first, p.first);
    for (final x in p) {
      r = r.expandToInclude(Rect.fromPoints(x, x));
    }
    final escala = math.min(s.width / math.max(r.width, 1e-6),
        s.height / math.max(r.height, 1e-6));
    Offset t(Offset o) => s.center(Offset.zero) + (o - r.center) * escala;

    final marcas = marcasKm(bruto);
    final rapido = parciais.isEmpty ? 0 : parciais.reduce(math.min);
    final lento = parciais.isEmpty ? 0 : parciais.reduce(math.max);
    final ritmoVale = parciais.length == marcas.length && lento > rapido;
    Color corDo(int km) {
      if (!ritmoVale) return cores.primary;
      // O resto, depois do último km completo, não tem ritmo medido.
      if (km >= parciais.length) return cores.outline;
      return Color.lerp(cores.primary, corLenta(cores),
          (parciais[km] - rapido) / (lento - rapido))!;
    }

    var de = 0;
    for (var km = 0; km <= marcas.length; km++) {
      final ate = km < marcas.length ? marcas[km] : p.length - 1;
      if (ate > de) {
        final path = Path()..moveTo(t(p[de]).dx, t(p[de]).dy);
        for (var i = de + 1; i <= ate; i++) {
          path.lineTo(t(p[i]).dx, t(p[i]).dy);
        }
        canvas.drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 6
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round
              ..color = corDo(km));
      }
      de = ate;
    }

    void ponto(Offset o, Color c, double raio) {
      canvas.drawCircle(o, raio + 2, Paint()..color = cores.surfaceContainerLow);
      canvas.drawCircle(o, raio, Paint()..color = c);
    }

    // Percurso longo: marca de 5 em 5 para não embolar.
    final cada = marcas.length > 12 ? 5 : 1;
    for (var i = cada - 1; i < marcas.length; i += cada) {
      final o = t(p[marcas[i]]);
      ponto(o, cores.surface, 9);
      final texto = TextPainter(
          text: TextSpan(
              text: '${i + 1}',
              style: TextStyle(
                  color: cores.onSurface,
                  fontSize: 11,
                  fontWeight: FontWeight.w700)),
          textDirection: TextDirection.ltr)
        ..layout();
      texto.paint(canvas, o - Offset(texto.width / 2, texto.height / 2));
    }
    ponto(t(p.last), cores.onSurface, 8);
    ponto(t(p.first), cores.tertiary, 6);
  }

  @override
  bool shouldRepaint(_PintorTrajeto o) =>
      o.pontos != pontos || o.parciais != parciais || o.cores != cores;
}
