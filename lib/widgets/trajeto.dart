import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../corrida.dart';
import '../mapa.dart';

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

/// O mesmo desenho com as ruas por trás. Precisa de internet na primeira vez;
/// sem ela, fica só a linha.
class TrajetoNoMapa extends StatefulWidget {
  final String pontos;
  final List<int> parciais;
  final double altura;

  /// De onde vêm os quadros. Nulo usa o OpenStreetMap.
  final Future<Uint8List?> Function(Quadro)? buscar;
  const TrajetoNoMapa(this.pontos,
      {super.key, this.parciais = const [], this.altura = 340, this.buscar});

  @override
  State<TrajetoNoMapa> createState() => _TrajetoNoMapaState();
}

class _TrajetoNoMapaState extends State<TrajetoNoMapa> {
  final _imagens = <Quadro, ui.Image>{};
  Size? _area;
  int _vez = 0;
  bool _carregando = true;
  int _faltam = 0;

  @override
  void dispose() {
    _vez++;
    for (final i in _imagens.values) {
      i.dispose();
    }
    super.dispose();
  }

  Future<void> _carregar(Size area) async {
    final vez = ++_vez;
    final quadros = Enquadramento(lerPontos(widget.pontos), area).quadros;
    _imagens.removeWhere((q, i) {
      if (quadros.contains(q)) return false;
      i.dispose();
      return true;
    });
    final buscar = widget.buscar ?? Quadros.padrao.pegar;
    var falhas = 0;
    await Future.wait([
      for (final q in quadros)
        if (!_imagens.containsKey(q))
          () async {
            try {
              final b = await buscar(q);
              if (b == null) throw const FormatException('sem quadro');
              if (vez != _vez) return;
              final c = await ui.instantiateImageCodec(b);
              final ui.Image imagem;
              try {
                imagem = (await c.getNextFrame()).image;
              } finally {
                c.dispose();
              }
              if (vez != _vez || !mounted) {
                imagem.dispose();
                return;
              }
              setState(() => _imagens[q] = imagem);
            } catch (_) {
              falhas++;
            }
          }(),
    ]);
    if (vez != _vez || !mounted) return;
    setState(() {
      _carregando = false;
      _faltam = falhas;
    });
  }

  void _deNovo() {
    setState(() => _carregando = true);
    _carregar(_area!);
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(builder: (context, limites) {
          final area = Size(limites.maxWidth, widget.altura);
          if (area != _area) {
            _area = area;
            _carregando = true;
            // A carga chama setState: espera este quadro terminar.
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _area == area) _carregar(area);
            });
          }
          return ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: Stack(
              children: [
                Semantics(
                  label: 'Percurso no mapa',
                  child: ColoredBox(
                    color: cores.surfaceContainerLow,
                    child: CustomPaint(
                        size: area,
                        painter: _PintorTrajeto(
                            widget.pontos, widget.parciais, cores,
                            imagens: Map.of(_imagens))),
                  ),
                ),
                if (_carregando)
                  const Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: LinearProgressIndicator()),
                Positioned(
                  right: 10,
                  bottom: 8,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                        color: cores.surface.withAlpha(220),
                        borderRadius: BorderRadius.circular(8)),
                    child: Text('© OpenStreetMap', style: t.bodySmall),
                  ),
                ),
              ],
            ),
          );
        }),
        if (!_carregando && _faltam > 0)
          Row(
            children: [
              Expanded(
                child: Text(
                    _imagens.isEmpty
                        ? 'Não consegui carregar as ruas. Confira a internet.'
                        : 'Parte das ruas não carregou.',
                    style: t.bodyMedium),
              ),
              TextButton(
                  onPressed: _deNovo, child: const Text('Tentar de novo')),
            ],
          ),
      ],
    );
  }
}

/// Explica as marcas do desenho.
class LegendaTrajeto extends StatelessWidget {
  final bool porRitmo;

  /// Cores usadas quando há ruas por trás.
  final bool noMapa;
  const LegendaTrajeto(
      {super.key, required this.porRitmo, this.noMapa = false});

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
          item(corLenta(cores, noMapa: noMapa), 'Mais lento'),
        ],
      ],
    );
  }
}

/// Sobre as ruas o tom claro some: usa amarelo.
Color corLenta(ColorScheme c, {bool noMapa = false}) => noMapa
    ? const Color(0xFFE5A50A)
    : Color.lerp(c.primary, c.surfaceContainerLow, 0.65)!;

class _PintorTrajeto extends CustomPainter {
  final String pontos;
  final List<int> parciais;
  final ColorScheme cores;

  /// Ruas já carregadas. Nulo desenha só a linha.
  final Map<Quadro, ui.Image>? imagens;
  _PintorTrajeto(this.pontos, this.parciais, this.cores, {this.imagens});

  @override
  void paint(Canvas canvas, Size s) {
    final bruto = lerPontos(pontos);
    if (bruto.length < 2) return;
    final e = Enquadramento(bruto, s);
    final p = [for (final (lat, lon) in bruto) e.naTela(lat, lon)];
    final ruas = imagens != null && imagens!.isNotEmpty;
    if (ruas) {
      final pincel = Paint()..filterQuality = FilterQuality.medium;
      imagens!.forEach((q, imagem) => canvas.drawImageRect(
          imagem,
          Offset.zero &
              Size(imagem.width.toDouble(), imagem.height.toDouble()),
          // Meio pixel a mais evita risco entre os quadros.
          e.lugar(q).inflate(0.25),
          pincel));
      if (cores.brightness == Brightness.dark) {
        canvas.drawRect(
            Offset.zero & s, Paint()..color = Colors.black.withAlpha(140));
      }
    }
    final lenta = corLenta(cores, noMapa: ruas);

    final marcas = marcasKm(bruto);
    final rapido = parciais.isEmpty ? 0 : parciais.reduce(math.min);
    final lento = parciais.isEmpty ? 0 : parciais.reduce(math.max);
    final ritmoVale = parciais.length == marcas.length && lento > rapido;
    Color corDo(int km) {
      if (!ritmoVale) return cores.primary;
      // O resto, depois do último km completo, não tem ritmo medido.
      if (km >= parciais.length) return cores.outline;
      return Color.lerp(cores.primary, lenta,
          (parciais[km] - rapido) / (lento - rapido))!;
    }

    if (ruas) {
      // Borda da cor do fundo: separa a linha das ruas.
      canvas.drawPath(
          Path()..addPolygon(p, false),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 11
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = cores.surface);
    }

    var de = 0;
    for (var km = 0; km <= marcas.length; km++) {
      final ate = km < marcas.length ? marcas[km] : p.length - 1;
      if (ate > de) {
        final path = Path()..moveTo(p[de].dx, p[de].dy);
        for (var i = de + 1; i <= ate; i++) {
          path.lineTo(p[i].dx, p[i].dy);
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
      final o = p[marcas[i]];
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
    ponto(p.last, cores.onSurface, 8);
    ponto(p.first, cores.tertiary, 6);
  }

  @override
  bool shouldRepaint(_PintorTrajeto o) =>
      o.pontos != pontos ||
      o.parciais != parciais ||
      o.cores != cores ||
      imagens != null ||
      o.imagens != null;
}
