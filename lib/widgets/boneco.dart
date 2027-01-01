import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../modelos.dart';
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

/// Aparência do personagem em todas as telas.
class Visual {
  final bool feminino;
  final int pele;
  final int cabelo;
  final String item;
  const Visual(
      {this.feminino = false, this.pele = 2, this.cabelo = 0, this.item = ''});

  static const peles = [
    Color(0xFFF3CFB3),
    Color(0xFFE2AE88),
    Color(0xFFC98E68),
    Color(0xFF9A6442),
    Color(0xFF6B4029),
  ];
  static const cabelos = [
    Color(0xFF2B1B14),
    Color(0xFF5A3825),
    Color(0xFFB07A3C),
    Color(0xFF9C3F22),
    Color(0xFF9A9A9A),
  ];
  Color get corPele => peles[pele.clamp(0, peles.length - 1)];
  Color get corCabelo => cabelos[cabelo.clamp(0, cabelos.length - 1)];

  Visual com({String? item}) => Visual(
      feminino: feminino,
      pele: pele,
      cabelo: cabelo,
      item: item ?? this.item);

  @override
  bool operator ==(Object o) =>
      o is Visual &&
      o.feminino == feminino &&
      o.pele == pele &&
      o.cabelo == cabelo &&
      o.item == item;
  @override
  int get hashCode => Object.hash(feminino, pele, cabelo, item);
}

Visual visualDe(Perfil? p) => p == null
    ? const Visual()
    : Visual(
        feminino: p.feminino, pele: p.pele, cabelo: p.cabelo, item: p.item);

class Vestuario extends InheritedWidget {
  final Visual visual;
  const Vestuario({super.key, required this.visual, required super.child});

  static Visual de(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<Vestuario>()?.visual ??
      const Visual();

  @override
  bool updateShouldNotify(Vestuario o) => o.visual != visual;
}

/// Boneco que demonstra o exercício. A parte colorida é a que trabalha.
class Boneco extends StatefulWidget {
  final String anim;
  final bool parado;
  final Color? cor;
  final Color? corpo;

  /// Cor do que está atrás.
  final Color? fundo;
  final String? item;

  /// Aparência fixa, para mostrar opções. Nulo usa a da pessoa.
  final Visual? visual;
  const Boneco(this.anim,
      {super.key,
      this.parado = false,
      this.cor,
      this.corpo,
      this.fundo,
      this.item,
      this.visual});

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
              widget.visual ??
                  Vestuario.de(context).com(item: widget.item),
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
  final Visual visual;

  /// Centraliza na altura: nas miniaturas, quem está deitado não some embaixo.
  final bool centro;
  _PintorBoneco(this.cena, this.t, this.cor, this.corpo, this.fundo,
      this.visual, this.centro)
      : super(repaint: t);

  static const _camisa = Color(0xFF2F7F8F);
  static const _short = Color(0xFF3F5361);
  static const _tenis = Color(0xFFF4F4F4);
  bool get _escuro => fundo.computeLuminance() < 0.1;
  Color get _ferro =>
      _escuro ? const Color(0xFF9A918E) : const Color(0xFF4A4543);
  Color get _cabelo => _escuro
      ? _mix(visual.corCabelo, Colors.white, 0.16)
      : visual.corCabelo;
  static const _dourado = Color(0xFFE5A50A);
  static const _vivo = Color(0xFF1FA2B8);

  static Offset _dir(double graus, [double n = 1]) {
    final r = graus * math.pi / 180;
    return Offset(math.cos(r) * n, math.sin(r) * n);
  }

  static Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;
  static Color _sombra(Color c) => _mix(c, Colors.black, 0.22);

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

  /// Membro que afina de r0 para r1.
  void _membro(Canvas canvas, Offset a, Offset b, double r0, double r1, Color c) {
    final d = b - a;
    final l = d.distance < 1e-3 ? 1e-3 : d.distance;
    final n = Offset(-d.dy / l, d.dx / l);
    final p = Paint()..color = c;
    canvas.drawPath(
        Path()
          ..addPolygon([a + n * r0, b + n * r1, b - n * r1, a - n * r0], true),
        p);
    canvas.drawCircle(a, r0, p);
    canvas.drawCircle(b, r1, p);
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Cabe sempre no espaço dado, na largura e na altura.
    final k = math.min(size.width / 130, size.height / 118);
    canvas.save();
    canvas.translate(size.width / 2, size.height - 6 * k);
    canvas.scale(k, -k); // y para cima, chão em zero

    final q = cena.em(t.value).v;
    final f = cena.frente;
    final fem = visual.feminino;
    final quadril = Offset(q[0], q[1]);
    final ombro = quadril + _dir(q[2], 30);
    final n = q[2] * math.pi / 180;
    final lado = Offset(math.sin(n), -math.cos(n));
    final cima = Offset(math.cos(n), math.sin(n));

    bool usa(String p) => cena.foco.contains(p);
    final pele = visual.corPele;
    final peleBraco = usa('b') ? _mix(pele, cor, 0.6) : pele;
    final pelePerna = usa('p') ? _mix(pele, cor, 0.6) : pele;
    final camisa = usa('t') ? _mix(_camisa, cor, 0.88) : _camisa;
    final manga =
        usa('b') || usa('t') ? _mix(_camisa, cor, 0.88) : _camisa;
    final short = usa('p') ? _mix(_short, cor, 0.75) : _short;

    Paint traco(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;

    if (centro &&
        !cena.objetos.contains('barra') &&
        !cena.objetos.contains('cabo')) {
      final topo = [ombro.dy + 19, q[4], q[6], q[8], q[10]].reduce(math.max);
      canvas.translate(0, math.max(0, (110 - topo) / 2));
    }
    final objeto = _mix(corpo, fundo, 0.72);
    canvas.drawLine(
        const Offset(-62, -1), const Offset(62, -1), traco(objeto, 1.6));
    _objetos(canvas, objeto, traco);

    void perna(Offset raiz, Offset alvo, double s, bool longe, bool direita) {
      Color c(Color x) => longe ? _sombra(x) : x;
      final (j, pe) = _juntas(raiz, alvo, 22, s);
      final canela = math.atan2(pe.dy - j.dy, pe.dx - j.dx);
      var m = Offset.lerp(j, pe, 0.34)!;
      if (!f) m += Offset(math.sin(canela), -math.cos(canela)) * 0.8;
      _membro(canvas, j, m, 3.7, 3.5, c(pelePerna));
      _membro(canvas, m, pe, 3.5, 2.2, c(pelePerna));
      _membro(canvas, raiz, j, fem ? 5.6 : 5.4, 3.9, c(pelePerna));
      _membro(canvas, raiz, Offset.lerp(raiz, j, fem ? 0.5 : 0.62)!,
          fem ? 6.4 : 6.2, fem ? 5.3 : 5.5, c(short));
      Offset ponta;
      if (cena.objetos.contains('ponta')) {
        ponta = Offset(pe.dx + 7, 2.2);
      } else if (f) {
        ponta = pe + _dir(direita ? -35 : 215, 5.5);
      } else {
        // Em pé o pé fica no chão; deitado, aponta para fora da canela.
        var dv = (canela * 180 / math.pi + 90) % 360;
        if (dv > 180) dv -= 360;
        final u = ((dv.abs() - 45) / 30).clamp(0.0, 1.0);
        ponta = pe + _dir(u * dv, 7.2);
      }
      _membro(canvas, pe, ponta, 2.9, 2.1, c(_tenis));
      _membro(canvas, Offset.lerp(j, pe, 0.9)!, pe, 2.5, 2.6, c(_tenis));
      if (cena.objetos.contains('placa')) {
        canvas.drawLine(pe + const Offset(-2, 11), pe + const Offset(8, -9),
            traco(_ferro, 4));
      }
    }

    void braco(Offset raiz, Offset alvo, double s, bool longe) {
      Color c(Color x) => longe ? _sombra(x) : x;
      final (j, mao) = _juntas(raiz, alvo, 15, s);
      _cabos(canvas, mao, raiz.dx >= 0, longe, traco);
      _membro(canvas, j, mao, 2.6, 1.9, c(peleBraco));
      canvas.drawCircle(mao, 2.5, Paint()..color = c(pele));
      _membro(canvas, raiz, j, fem ? 3.2 : 3.9, fem ? 2.6 : 2.9, c(peleBraco));
      _membro(canvas, raiz, Offset.lerp(raiz, j, 0.45)!, fem ? 3.8 : 4.5,
          fem ? 3.3 : 3.9, c(manga));
      _pesos(canvas, mao, longe, traco);
    }

    final so = f ? (fem ? 8.2 : 9.4) : 0.0;
    final qo = f ? (fem ? 4.4 : 4.2) : 0.0;
    final c = cena.cotovelo;
    final j = cena.joelho;
    final ombro0 = ombro - cima * 2.5;
    final angCabeca = q[2] + q[11];
    final cabeca = ombro + _dir(angCabeca, 11.5);

    if (visual.item == 'capa') _capa(canvas, ombro, quadril, lado, f);
    if (fem) _rabo(canvas, cabeca, angCabeca, f);
    perna(quadril - lado * qo, Offset(q[9], q[10]), f ? -j : j, !f, false);
    braco(ombro0 - lado * so, Offset(q[5], q[6]), f ? -c : c, !f);
    _membro(canvas, ombro, Offset.lerp(ombro, cabeca, 0.6)!, 2.7, 2.5,
        _sombra(pele));
    _tronco(canvas, quadril, ombro, lado, q[12], f, camisa, short);
    perna(quadril + lado * qo, Offset(q[7], q[8]), j, false, true);
    _cabeca(canvas, cabeca, angCabeca, f, traco);
    braco(ombro0 + lado * so, Offset(q[3], q[4]), c, false);
    canvas.restore();
  }

  // Posição no tronco (0 = quadril, 1 = ombro), largura atrás e na frente.
  static const _ladoM = [
    (-.06, 5.6, 5.4), (.22, 5.2, 5.4), (.5, 5.3, 6.0), (.8, 6.2, 6.9), //
    (.97, 4.6, 4.6),
  ];
  static const _ladoF = [
    (-.06, 7.0, 5.0), (.2, 5.6, 4.9), (.42, 4.4, 4.5), (.74, 5.2, 7.6), //
    (.97, 3.8, 3.8),
  ];
  static const _frenteM = [
    (-.06, 7.6, 7.6), (.25, 7.2, 7.2), (.5, 7.9, 7.9), (.82, 10.6, 10.6), //
    (.98, 8.6, 8.6),
  ];
  static const _frenteF = [
    (-.06, 8.6, 8.6), (.2, 7.6, 7.6), (.42, 5.9, 5.9), (.8, 8.8, 8.8), //
    (.98, 7.0, 7.0),
  ];

  void _tronco(Canvas canvas, Offset quadril, Offset ombro, Offset lado,
      double curva, bool f, Color camisa, Color short) {
    final perfil = f
        ? (visual.feminino ? _frenteF : _frenteM)
        : (visual.feminino ? _ladoF : _ladoM);
    final meio = (quadril + ombro) / 2 - lado * curva;
    Offset eixo(double u) =>
        quadril * ((1 - u) * (1 - u)) +
        meio * (2 * u * (1 - u)) +
        ombro * (u * u);
    (double, double) larguras(double u) {
      for (var i = 0; i < perfil.length - 1; i++) {
        final a = perfil[i], b = perfil[i + 1];
        if (u <= b.$1) {
          var w = ((u - a.$1) / (b.$1 - a.$1)).clamp(0.0, 1.0);
          w = w * w * (3 - 2 * w);
          return (a.$2 + (b.$2 - a.$2) * w, a.$3 + (b.$3 - a.$3) * w);
        }
      }
      return (perfil.last.$2, perfil.last.$3);
    }

    Path faixa(double de, double ate) {
      final frente = <Offset>[], costas = <Offset>[];
      for (var i = 0; i <= 24; i++) {
        final u = de + (ate - de) * i / 24;
        final (a, b) = larguras(u);
        frente.add(eixo(u) + lado * b);
        costas.add(eixo(u) - lado * a);
      }
      return Path()..addPolygon([...frente, ...costas.reversed], true);
    }

    canvas.drawPath(
        faixa(perfil.first.$1, perfil.last.$1), Paint()..color = camisa);
    canvas.drawPath(faixa(perfil.first.$1, 0.14), Paint()..color = short);
  }

  /// Passa a desenhar com x = frente do rosto e y = topo da cabeça.
  void _noRosto(Canvas canvas, Offset cabeca, double ang, VoidCallback f) {
    canvas.save();
    canvas.translate(cabeca.dx, cabeca.dy);
    canvas.rotate((ang - 90) * math.pi / 180);
    f();
    canvas.restore();
  }

  void _rabo(Canvas canvas, Offset cabeca, double ang, bool f) {
    final cabelo = _cabelo;
    final b = math.sin(t.value * 2 * math.pi) * 1.2;
    _noRosto(canvas, cabeca, ang, () {
      if (f) {
        _membro(canvas, const Offset(0, 4), Offset(6.5 + b, -3), 2.6, 1.4,
            _sombra(cabelo));
      } else {
        _membro(canvas, const Offset(-5, 3), Offset(-10, -3 + b), 2.6, 2,
            cabelo);
        _membro(canvas, Offset(-10, -3 + b), Offset(-9.5 - b, -9), 2, 0.8,
            cabelo);
      }
    });
  }

  void _cabeca(Canvas canvas, Offset cabeca, double ang, bool f,
      Paint Function(Color, double) traco) {
    final pele = visual.corPele;
    final cabelo = _cabelo;
    final fem = visual.feminino;
    const olho = Color(0xFF2A2020);
    final boca = _mix(pele, const Color(0xFF7A2A22), 0.65);
    void oval(double x, double y, double rx, double ry, Color c) =>
        canvas.drawOval(
            Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2),
            Paint()..color = c);
    void forma(List<Offset> p, Color c) =>
        canvas.drawPath(Path()..addPolygon(p, true), Paint()..color = c);

    _noRosto(canvas, cabeca, ang, () {
      if (f) {
        oval(-5.3, -0.3, 1.1, 1.6, pele);
        oval(5.3, -0.3, 1.1, 1.6, pele);
        oval(0, 0, 5.3, 6.6, pele);
        forma([
          for (var i = 0; i <= 30; i++)
            Offset(5.6 * math.cos((8 + 164 * i / 30) * math.pi / 180),
                1.4 + 5.6 * math.sin((8 + 164 * i / 30) * math.pi / 180)),
        ], cabelo);
        if (fem) {
          forma(const [Offset(-5.6, 2), Offset(-5.9, -2.5), Offset(-4.6, 1.5)],
              cabelo);
          forma(const [Offset(5.6, 2), Offset(5.9, -2.5), Offset(4.6, 1.5)],
              cabelo);
        }
        oval(-2, -0.4, 0.75, 0.9, olho);
        oval(2, -0.4, 0.75, 0.9, olho);
        canvas.drawArc(
            Rect.fromCenter(
                center: const Offset(0, -3), width: 3.4, height: 1.8),
            math.pi,
            math.pi,
            false,
            traco(boca, 0.8));
      } else {
        oval(0, 0, 5.5, 6.5, pele);
        oval(1.2, -2.6, 4.2, 3.8, pele);
        forma(const [Offset(5, 0.9), Offset(6.9, -0.9), Offset(4.9, -1.7)],
            pele);
        forma([
          for (var z = 28; z < 215; z += 6)
            Offset(6.05 * math.cos(z * math.pi / 180) - 0.3,
                6.9 * math.sin(z * math.pi / 180) + 0.3),
          ...fem
              ? const [
                  Offset(-3.4, -2.6),
                  Offset(-1, 1),
                  Offset(1.4, 3),
                  Offset(4, 2.6),
                ]
              : const [
                  Offset(-3.6, -3.4),
                  Offset(-1.6, -0.4),
                  Offset(-0.6, 2.3),
                  Offset(3.2, 3),
                ],
        ], cabelo);
        oval(-1.1, -0.6, 1.1, 1.6, _mix(pele, const Color(0xFF7A3A22), 0.25));
        oval(3.1, -0.1, 0.7, 0.95, olho);
        canvas.drawLine(const Offset(3.2, -3.4), const Offset(5, -3.1),
            traco(boca, 0.7));
      }
      _acessorio(canvas, f, traco);
    });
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
          canvas.drawLine(
              Offset(-34, v[0]), Offset(34, v[0]), traco(_ferro, 3));
        case 'trave':
          final y = v[1];
          canvas.drawLine(Offset(v[0], y), Offset(v[0] + v[2], y), traco(c, 4));
          for (final x in [v[0] + 4, v[0] + v[2] - 4]) {
            canvas.drawLine(Offset(x, 0), Offset(x, y), traco(c, 3));
          }
      }
    }
  }

  void _cabos(Canvas canvas, Offset mao, bool direita, bool longe,
      Paint Function(Color, double) traco) {
    final c = _mix(corpo, fundo, 0.45);
    for (final o in cena.objetos.split(';')) {
      final v = o.contains(':')
          ? o.split(':')[1].split(',').map(double.parse).toList()
          : const <double>[];
      if (o.startsWith('cabo:') && !longe) {
        canvas.drawLine(Offset(v[0], v[1]), mao, traco(c, 1.2));
      } else if (o.startsWith('cabos:')) {
        canvas.drawLine(
            Offset(direita ? v[0] : -v[0], v[1]), mao, traco(c, 1.2));
      } else if (o == 'barramao' && direita) {
        canvas.drawLine(
            Offset(0, mao.dy), const Offset(0, 111), traco(c, 1.2));
        canvas.drawLine(Offset(-mao.dx - 6, mao.dy),
            Offset(mao.dx + 6, mao.dy), traco(_ferro, 3));
      }
    }
  }

  void _pesos(Canvas canvas, Offset mao, bool longe,
      Paint Function(Color, double) traco) {
    for (final o in cena.objetos.split(';')) {
      if (o == 'halter') {
        canvas.drawLine(mao - const Offset(5, 0), mao + const Offset(5, 0),
            traco(_ferro, 2.4));
        canvas.drawCircle(mao - const Offset(5, 0), 2.8, Paint()..color = _ferro);
        canvas.drawCircle(mao + const Offset(5, 0), 2.8, Paint()..color = _ferro);
      } else if (o == 'anilha' && !longe) {
        canvas.drawCircle(mao, 7.5, traco(_ferro, 3.4));
      } else if (o == 'mochila' && !longe) {
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromCenter(
                    center: mao - const Offset(0, 8), width: 14, height: 15),
                const Radius.circular(4)),
            Paint()..color = const Color(0xFF6D5A8C));
      }
    }
  }

  void _capa(
      Canvas canvas, Offset ombro, Offset quadril, Offset lado, bool f) {
    final balanco = math.sin(t.value * 2 * math.pi) * 3;
    final baixo = quadril + (quadril - ombro) * 0.25;
    final path = Path();
    if (f) {
      path.addPolygon([
        ombro - lado * 9,
        ombro + lado * 9,
        baixo + lado * (17 + balanco),
        baixo - lado * (17 - balanco),
      ], true);
    } else {
      final fim = baixo - lado * (22 + balanco);
      path.addPolygon([ombro - lado * 2, baixo - lado * 2, fim], true);
    }
    canvas.drawPath(path, Paint()..color = const Color(0xFFB3261E));
  }

  void _acessorio(
      Canvas canvas, bool f, Paint Function(Color, double) traco) {
    switch (visual.item) {
      case 'faixa':
        canvas.drawLine(
            const Offset(-5.4, 2.6), const Offset(5.2, 2.6), traco(_vivo, 2.2));
        if (!f) {
          canvas.drawLine(
              const Offset(-5.4, 2.6),
              Offset(-10, 0.5 + math.sin(t.value * 2 * math.pi) * 2),
              traco(_vivo, 1.6));
        }
      case 'bone':
        canvas.drawArc(
            Rect.fromCircle(center: const Offset(-0.2, 1.6), radius: 6.6),
            0,
            math.pi,
            true,
            Paint()..color = _vivo);
        canvas.drawLine(Offset(f ? -6 : 1, 2), Offset(f ? 6 : 11.5, 2),
            traco(_vivo, 2));
      case 'coroa':
        canvas.drawPath(
            Path()
              ..addPolygon(const [
                Offset(-5.4, 4.5),
                Offset(-6.8, 11),
                Offset(-2.8, 8),
                Offset(0, 12.5),
                Offset(2.8, 8),
                Offset(6.8, 11),
                Offset(5.4, 4.5),
              ], true),
            Paint()..color = _dourado);
    }
  }

  @override
  bool shouldRepaint(_PintorBoneco o) =>
      o.cena != cena ||
      o.cor != cor ||
      o.corpo != corpo ||
      o.fundo != fundo ||
      o.visual != visual ||
      o.centro != centro;
}
