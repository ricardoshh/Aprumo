import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../poses.dart';

/// Um quadro: posição do quadril, mãos e pés, e inclinação do tronco.
class _Quadro {
  final List<double> v;
  const _Quadro(this.v);

  _Quadro ate(_Quadro o, double t) =>
      _Quadro([for (var i = 0; i < v.length; i++) v[i] + (o.v[i] - v[i]) * t]);
}

class _Cena {
  final double segundos;
  final String foco;
  final double cotovelo;
  final double joelho;
  final bool frente;
  final List<double> pesos;
  final String objetos;
  final List<_Quadro> quadros;
  const _Cena(this.segundos, this.foco, this.cotovelo, this.joelho,
      this.frente, this.pesos, this.objetos, this.quadros);

  factory _Cena.ler(String bruto) {
    final partes = bruto.split('#');
    final c = partes[0].split(';');
    return _Cena(
      double.parse(c[0]),
      c[1],
      double.parse(c[2]),
      double.parse(c[3]),
      c[4] == '1',
      c[5].split(',').map(double.parse).toList(),
      c.sublist(6).join(';'),
      [
        for (final q in partes[1].split('|'))
          _Quadro(q.trim().split(' ').map(double.parse).toList()),
      ],
    );
  }

  _Quadro em(double t) {
    final total = pesos.fold<double>(0, (a, b) => a + b);
    var x = t * total;
    for (var i = 0; i < quadros.length; i++) {
      if (x <= pesos[i] || i == quadros.length - 1) {
        final f = (x / pesos[i]).clamp(0.0, 1.0);
        // Movimentos rápidos ficam contínuos; os lentos desaceleram nas pontas.
        final s = segundos <= 1.3 ? f : Curves.easeInOut.transform(f);
        return quadros[i].ate(quadros[(i + 1) % quadros.length], s);
      }
      x -= pesos[i];
    }
    return quadros.first;
  }
}

final _cenas = <String, _Cena>{};
_Cena _cena(String nome) => _cenas.putIfAbsent(
    nome, () => _Cena.ler(posesBrutas[nome] ?? posesBrutas['marcha']!));

/// Item que o boneco veste em todas as telas.
class Vestuario extends InheritedWidget {
  final String item;
  const Vestuario({super.key, required this.item, required super.child});

  static String de(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<Vestuario>()?.item ?? '';

  @override
  bool updateShouldNotify(Vestuario o) => o.item != item;
}

/// Boneco que demonstra o exercício. A parte colorida é a que trabalha.
class Boneco extends StatefulWidget {
  final String anim;
  final bool parado;
  final Color? cor;
  final Color? corpo;

  /// Cor do que está atrás, usada no contorno do braço da frente.
  final Color? fundo;
  final String? item;
  const Boneco(this.anim,
      {super.key,
      this.parado = false,
      this.cor,
      this.corpo,
      this.fundo,
      this.item});

  @override
  State<Boneco> createState() => _BonecoState();
}

class _BonecoState extends State<Boneco> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);

  void _ajustar() {
    final cena = _cena(widget.anim);
    final quieto =
        widget.parado || (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    _c.duration = Duration(milliseconds: (cena.segundos * 1000).round());
    if (quieto) {
      _c.stop();
      // Mostra o segundo quadro, que costuma ser a posição de esforço.
      final total = cena.pesos.fold<double>(0, (a, b) => a + b);
      _c.value = cena.pesos.first / total * 0.999;
    } else {
      _c.repeat();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ajustar();
  }

  @override
  void didUpdateWidget(Boneco o) {
    super.didUpdateWidget(o);
    if (o.anim != widget.anim || o.parado != widget.parado) _ajustar();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: AspectRatio(
          aspectRatio: 130 / 118,
          child: CustomPaint(
            painter: _PintorBoneco(
              _cena(widget.anim),
              _c,
              widget.cor ?? cores.primary,
              widget.corpo ?? cores.onSurface,
              widget.fundo ?? cores.surface,
              widget.item ?? Vestuario.de(context),
              widget.parado,
            ),
          ),
        ),
      ),
    );
  }
}

class _PintorBoneco extends CustomPainter {
  final _Cena cena;
  final Animation<double> t;
  final Color cor;
  final Color corpo;
  final Color fundo;
  final String item;

  /// Centraliza na altura: nas miniaturas, quem está deitado não some embaixo.
  final bool centro;
  _PintorBoneco(this.cena, this.t, this.cor, this.corpo, this.fundo,
      this.item, this.centro)
      : super(repaint: t);

  static Offset _dir(double graus, [double n = 1]) {
    final r = graus * math.pi / 180;
    return Offset(math.cos(r) * n, math.sin(r) * n);
  }

  /// Dobra a junta do meio para a ponta chegar no alvo.
  static (Offset, Offset) _juntas(
      Offset raiz, Offset alvo, double l, double lado) {
    final d = alvo - raiz;
    final ang = math.atan2(d.dy, d.dx);
    final dist = d.distance;
    if (dist >= 2 * l) {
      final u = Offset(math.cos(ang), math.sin(ang));
      return (raiz + u * l, raiz + u * (2 * l));
    }
    final c = (dist / (2 * l)).clamp(0.0, 1.0);
    final g = ang + lado * math.acos(c);
    return (raiz + Offset(math.cos(g), math.sin(g)) * l, alvo);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 130;
    canvas.save();
    // Coordenadas do boneco: y para cima, chão em zero.
    canvas.translate(size.width / 2, size.height - 6 * k);
    canvas.scale(k, -k);

    final q = cena.em(t.value).v;
    final f = cena.frente;
    final quadril = Offset(q[0], q[1]);
    final ombro = quadril + _dir(q[2], 30);
    final n = q[2] * math.pi / 180;
    final lado = Offset(math.sin(n), -math.cos(n));
    if (centro && !cena.objetos.contains('barra:')) {
      final topo = [ombro.dy + 19, q[4], q[6], q[8], q[10]].reduce(math.max);
      canvas.translate(0, math.max(0, (110 - topo) / 2));
    }
    final claro = Color.lerp(corpo, fundo, 0.55)!;
    final corClara = Color.lerp(cor, fundo, 0.5)!;
    Color perto(String p) => cena.foco.contains(p) ? cor : corpo;
    Color longe(String p) =>
        f ? perto(p) : (cena.foco.contains(p) ? corClara : claro);

    Paint traco(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    void linha(List<Offset> p, double w, Color c) {
      final path = Path()..moveTo(p.first.dx, p.first.dy);
      for (final x in p.skip(1)) {
        path.lineTo(x.dx, x.dy);
      }
      canvas.drawPath(path, traco(c, w));
    }

    final objeto = Color.lerp(corpo, fundo, 0.72)!;
    canvas.drawLine(
        const Offset(-62, -1), const Offset(62, -1), traco(objeto, 1.6));
    _objetos(canvas, objeto, traco);

    void perna(Offset raiz, Offset alvo, double s, Color c, bool direita) {
      final (j, pe) = _juntas(raiz, alvo, 22, s);
      linha([raiz, j, pe], 8, c);
      if (cena.objetos.contains('ponta')) {
        linha([pe, Offset(pe.dx + 6, 2)], 5.5, c);
        return;
      }
      if (cena.objetos.contains('placa')) {
        canvas.drawLine(pe + const Offset(-2, 11), pe + const Offset(8, -9),
            traco(claro, 4));
      }
      Offset ponta;
      if (f) {
        ponta = pe + _dir(direita ? -35 : 215, 5);
      } else {
        // Em pé o pé fica no chão; deitado, aponta para fora da canela.
        final canela =
            math.atan2(pe.dy - j.dy, pe.dx - j.dx) * 180 / math.pi;
        var dv = (canela + 90) % 360;
        if (dv > 180) dv -= 360;
        final u = ((dv.abs() - 45) / 30).clamp(0.0, 1.0);
        ponta = pe + _dir(u * dv, 7);
      }
      linha([pe, ponta], 5.5, c);
    }

    void braco(Offset raiz, Offset alvo, double s, Color c, bool contorno) {
      final (j, mao) = _juntas(raiz, alvo, 15, s);
      if (contorno) linha([raiz, j, mao], 9, fundo);
      linha([raiz, j, mao], 6.5, c);
      for (final o in cena.objetos.split(';')) {
        final v = o.contains(':')
            ? o.split(':')[1].split(',').map(double.parse).toList()
            : const <double>[];
        final direita = raiz.dx >= 0;
        if (o.startsWith('cabo:')) {
          canvas.drawLine(Offset(v[0], v[1]), mao, traco(claro, 1.2));
        } else if (o.startsWith('cabos:')) {
          canvas.drawLine(
              Offset(direita ? v[0] : -v[0], v[1]), mao, traco(claro, 1.2));
        } else if (o == 'halter') {
          linha([mao - const Offset(5, 0), mao + const Offset(5, 0)], 5, claro);
        } else if (o == 'anilha' && contorno) {
          canvas.drawCircle(mao, 8, traco(claro, 3.4));
        } else if (o == 'barramao' && direita) {
          linha([Offset(-mao.dx - 6, mao.dy), Offset(mao.dx + 6, mao.dy)], 3,
              claro);
          canvas.drawLine(
              Offset(0, mao.dy), const Offset(0, 113), traco(claro, 1.2));
        }
      }
      if (cena.objetos.contains('mochila') && contorno) {
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromCenter(
                    center: mao + const Offset(0, -8), width: 14, height: 16),
                const Radius.circular(4)),
            Paint()..color = claro);
      }
    }

    final so = f ? 9.0 : 0.0;
    final qo = f ? 4.5 : 0.0;
    final c = cena.cotovelo;
    final j = cena.joelho;
    final cabeca = ombro + _dir(q[2] + q[11], 12);

    if (item == 'capa') _capa(canvas, ombro, quadril, lado, f);
    perna(quadril - lado * qo, Offset(q[9], q[10]), f ? -j : j, longe('p'),
        false);
    braco(ombro - lado * so, Offset(q[5], q[6]), f ? -c : c, longe('b'), f);

    final meio = (quadril + ombro) / 2 - lado * q[12];
    canvas.drawPath(
        Path()
          ..moveTo(quadril.dx, quadril.dy)
          ..quadraticBezierTo(meio.dx, meio.dy, ombro.dx, ombro.dy),
        traco(perto('t'), f ? 16 : 12));
    canvas.drawCircle(cabeca, 6.8, Paint()..color = corpo);
    _acessorio(canvas, cabeca, q[2] + q[11], f, traco);

    perna(quadril + lado * qo, Offset(q[7], q[8]), j, perto('p'), true);
    braco(ombro + lado * so, Offset(q[3], q[4]), c, perto('b'), true);
    canvas.restore();
  }

  void _objetos(
      Canvas canvas, Color c, Paint Function(Color, double) traco) {
    for (final o in cena.objetos.split(';')) {
      final p = o.split(':');
      final v = p.length > 1
          ? p[1].split(',').map(double.parse).toList()
          : const <double>[];
      switch (p[0]) {
        case 'caixa':
          canvas.drawRRect(
              RRect.fromRectAndRadius(Rect.fromLTWH(v[0], v[1], v[2], v[3]),
                  const Radius.circular(3)),
              Paint()..color = c);
        case 'parede':
          canvas.drawLine(Offset(v[0], 0), Offset(v[0], 106), traco(c, 4));
        case 'barra':
          canvas.drawLine(Offset(-34, v[0]), Offset(34, v[0]), traco(c, 4));
        case 'trave':
          final y = v[1];
          canvas.drawLine(Offset(v[0], y), Offset(v[0] + v[2], y), traco(c, 4));
          for (final x in [v[0] + 4, v[0] + v[2] - 4]) {
            canvas.drawLine(Offset(x, 0), Offset(x, y), traco(c, 3));
          }
      }
    }
  }

  static const _dourado = Color(0xFFE5A50A);
  static const _vivo = Color(0xFF1FA2B8);

  void _capa(
      Canvas canvas, Offset ombro, Offset quadril, Offset lado, bool f) {
    final balanco = math.sin(t.value * 2 * math.pi) * 3;
    final baixo = quadril + (quadril - ombro) * 0.25;
    final path = Path();
    if (f) {
      final a = ombro - lado * 9, b = ombro + lado * 9;
      final x = baixo + lado * (17 + balanco), y = baixo - lado * (17 - balanco);
      path.addPolygon([a, b, x, y], true);
    } else {
      final fim = baixo - lado * (19 + balanco);
      path
        ..moveTo(ombro.dx, ombro.dy)
        ..lineTo(baixo.dx, baixo.dy)
        ..lineTo(fim.dx, fim.dy)
        ..close();
    }
    canvas.drawPath(path, Paint()..color = _vivo);
  }

  void _acessorio(Canvas canvas, Offset cabeca, double ang, bool f,
      Paint Function(Color, double) traco) {
    if (item.isEmpty || item == 'capa') return;
    canvas.save();
    canvas.translate(cabeca.dx, cabeca.dy);
    // Daqui em diante, x = frente do rosto e y = topo da cabeça.
    canvas.rotate((ang - 90) * math.pi / 180);
    switch (item) {
      case 'faixa':
        canvas.drawLine(
            const Offset(-6.2, 2), const Offset(6.2, 2), traco(_vivo, 2.8));
        if (!f) {
          canvas.drawLine(const Offset(-6.2, 2),
              Offset(-11, math.sin(t.value * 2 * math.pi) * 2), traco(_vivo, 2));
        }
      case 'bone':
        canvas.drawArc(Rect.fromCircle(center: Offset.zero, radius: 7.6), 0,
            math.pi, true, Paint()..color = _vivo);
        canvas.drawLine(Offset(f ? -7 : 0, 0.5), Offset(f ? 7 : 13, 0.5),
            traco(_vivo, 2.6));
      case 'coroa':
        canvas.drawPath(
            Path()
              ..addPolygon(const [
                Offset(-6, 4.5),
                Offset(-7.5, 12),
                Offset(-3, 8.5),
                Offset(0, 13.5),
                Offset(3, 8.5),
                Offset(7.5, 12),
                Offset(6, 4.5),
              ], true),
            Paint()..color = _dourado);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PintorBoneco o) =>
      o.cena != cena ||
      o.cor != cor ||
      o.corpo != corpo ||
      o.fundo != fundo ||
      o.item != item ||
      o.centro != centro;
}
