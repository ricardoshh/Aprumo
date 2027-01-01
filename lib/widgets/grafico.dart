import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'comuns.dart';

class Ponto {
  final String rotulo;
  final double valor;
  const Ponto(this.rotulo, this.valor);
}

/// Gráfico de uma série. Toque para ver cada valor.
class Grafico extends StatefulWidget {
  final List<Ponto> pontos;
  final String unidade;
  final bool barras;
  final String rotulo;

  /// Como escrever o valor; por padrão, o número com a unidade.
  final String Function(double)? escrever;

  /// Ponto destacado antes de tocar; por padrão, o último.
  final int? inicial;
  const Grafico(
      {super.key,
      required this.pontos,
      this.unidade = '',
      required this.barras,
      this.rotulo = '',
      this.escrever,
      this.inicial});

  @override
  State<Grafico> createState() => _GraficoState();
}

class _GraficoState extends State<Grafico> {
  int? _sel;

  void _tocar(Offset o, double largura) {
    final n = widget.pontos.length;
    final i = widget.barras
        ? (o.dx / largura * n).floor()
        : (o.dx / largura * (n - 1)).round();
    setState(() => _sel = i.clamp(0, n - 1));
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final n = widget.pontos.length;
    final i = math.min(_sel ?? widget.inicial ?? n - 1, n - 1);
    final p = widget.pontos[i];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
            '${widget.rotulo}${p.rotulo}: '
            '${widget.escrever?.call(p.valor) ?? '${numero(p.valor)} ${widget.unidade}'}',
            style: t.titleMedium),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, c) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (e) => _tocar(e.localPosition, c.maxWidth),
            onHorizontalDragUpdate: (e) => _tocar(e.localPosition, c.maxWidth),
            child: CustomPaint(
              size: Size(c.maxWidth, 140),
              painter: _PintorGrafico(
                  widget.pontos, widget.barras, i, cores.primary, cores.surface,
                  cores.outlineVariant),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(widget.pontos.first.rotulo, style: t.bodySmall),
            Text(widget.pontos.last.rotulo, style: t.bodySmall),
          ],
        ),
      ],
    );
  }
}

class _PintorGrafico extends CustomPainter {
  final List<Ponto> pontos;
  final bool barras;
  final int sel;
  final Color cor;
  final Color fundo;
  final Color eixo;
  _PintorGrafico(
      this.pontos, this.barras, this.sel, this.cor, this.fundo, this.eixo);

  @override
  void paint(Canvas canvas, Size s) {
    final valores = pontos.map((e) => e.valor);
    final max = valores.reduce(math.max);
    final min = valores.reduce(math.min);
    canvas.drawLine(Offset(0, s.height), Offset(s.width, s.height),
        Paint()..color = eixo);

    if (barras) {
      final cima = math.max(0.0, max);
      final baixo = math.min(0.0, min);
      final faixa = cima - baixo <= 0 ? 1.0 : cima - baixo;
      final zero = 4 + (s.height - 4) * cima / faixa;
      if (baixo < 0) {
        canvas.drawLine(
            Offset(0, zero), Offset(s.width, zero), Paint()..color = eixo);
      }
      final passo = s.width / pontos.length;
      final larg = math.min(24.0, passo - 6);
      for (var i = 0; i < pontos.length; i++) {
        final v = pontos[i].valor;
        if (v == 0) continue;
        final h = v.abs() / faixa * (s.height - 4);
        final x = passo * i + (passo - larg) / 2;
        const r = Radius.circular(4);
        canvas.drawRRect(
          v > 0
              ? RRect.fromRectAndCorners(
                  Rect.fromLTWH(x, zero - h, larg, h),
                  topLeft: r,
                  topRight: r)
              : RRect.fromRectAndCorners(Rect.fromLTWH(x, zero, larg, h),
                  bottomLeft: r, bottomRight: r),
          Paint()..color = i == sel ? cor : cor.withAlpha(130),
        );
      }
      return;
    }

    // Linha: a escala não começa em zero, para a mudança de peso aparecer.
    final folga = math.max(1.0, (max - min) * 0.15);
    final baixo = min - folga;
    final faixa = max + folga - baixo;
    Offset pos(int i) => Offset(
          10 + (s.width - 20) * i / (pontos.length - 1),
          s.height - (pontos[i].valor - baixo) / faixa * s.height,
        );
    final linha = Path()..moveTo(pos(0).dx, pos(0).dy);
    for (var i = 1; i < pontos.length; i++) {
      linha.lineTo(pos(i).dx, pos(i).dy);
    }
    final x = pos(sel).dx;
    canvas.drawLine(Offset(x, 0), Offset(x, s.height), Paint()..color = eixo);
    canvas.drawPath(
        linha,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..color = cor);
    canvas.drawCircle(pos(sel), 7, Paint()..color = fundo);
    canvas.drawCircle(pos(sel), 5, Paint()..color = cor);
  }

  @override
  bool shouldRepaint(_PintorGrafico o) => true;
}
