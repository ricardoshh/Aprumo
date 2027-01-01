import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset, Rect, Size;

/// Um pedaço do mapa: zoom, coluna e linha.
typedef Quadro = ({int z, int x, int y});

/// Posição em pixels no mapa do mundo, que tem 256 pixels de lado no zoom 0.
Offset noMundo(double lat, double lon, double zoom) {
  final lado = 256 * math.pow(2, zoom).toDouble();
  final s = math.sin(lat.clamp(-85.05112878, 85.05112878) * math.pi / 180);
  final y = 0.5 - math.log((1 + s) / (1 - s)) / (4 * math.pi);
  return Offset((lon + 180) / 360 * lado, y * lado);
}

/// Encaixa o percurso numa área da tela. A linha e os quadros usam a mesma
/// conta, por isso ficam alinhados.
class Enquadramento {
  /// Limite firme de quadros por mapa, para não pesar no servidor.
  static const maxQuadros = 20;
  static const maxZoom = 18.0;

  final Size area;
  final double zoom;
  final Offset centro;
  const Enquadramento._(this.area, this.zoom, this.centro);

  /// [pontos] não pode ser vazio.
  factory Enquadramento(List<(double, double)> pontos, Size area,
      {double margem = 24}) {
    final p = [for (final (lat, lon) in pontos) noMundo(lat, lon, 0)];
    var r = Rect.fromPoints(p.first, p.first);
    for (final x in p) {
      r = r.expandToInclude(Rect.fromPoints(x, x));
    }
    double cabe(double tela, double mapa) =>
        math.max(1.0, tela - 2 * margem) / math.max(mapa, 1e-9);
    final escala =
        math.min(cabe(area.width, r.width), cabe(area.height, r.height));
    final zoom = (math.log(escala) / math.ln2).clamp(0.0, maxZoom);
    return Enquadramento._(area, zoom, r.center * math.pow(2, zoom).toDouble());
  }

  Offset naTela(double lat, double lon) =>
      noMundo(lat, lon, zoom) - centro + area.center(Offset.zero);

  /// Quadros que cobrem a área, nunca mais que [maxQuadros].
  List<Quadro> get quadros {
    // O zoom de cima deixa as ruas mais nítidas. Se passar do limite, desce.
    for (var z = (zoom - 1e-6).ceil().clamp(0, maxZoom.toInt()); z > 0; z--) {
      final l = _quadros(z);
      if (l.length <= maxQuadros) return l;
    }
    return _quadros(0);
  }

  List<Quadro> _quadros(int z) {
    final lado = _lado(z);
    final n = 1 << z;
    final a = centro - area.center(Offset.zero);
    int dentro(double v) => (v / lado).floor().clamp(0, n - 1);
    final x0 = dentro(a.dx), x1 = dentro(a.dx + area.width - 0.01);
    final y0 = dentro(a.dy), y1 = dentro(a.dy + area.height - 0.01);
    return [
      for (var y = y0; y <= y1; y++)
        for (var x = x0; x <= x1; x++) (z: z, x: x, y: y),
    ];
  }

  /// Tamanho de um quadro do zoom [z] desenhado nesta tela.
  double _lado(int z) => 256 * math.pow(2, zoom - z).toDouble();

  Rect lugar(Quadro q) {
    final lado = _lado(q.z);
    final o = Offset(q.x * lado, q.y * lado) - centro + area.center(Offset.zero);
    return o & Size(lado, lado);
  }
}

/// Busca os quadros no OpenStreetMap e guarda uma cópia no aparelho. Só pede
/// os quadros: o percurso nunca sai do celular.
class Quadros {
  static const validade = Duration(days: 14);
  static final padrao = Quadros();

  final Future<Uint8List> Function(Uri) _baixar;
  final Directory pasta;
  final DateTime Function() _agora;

  // No máximo 2 downloads ao mesmo tempo, como pede o OpenStreetMap.
  static const _juntos = 2;
  int _ativos = 0;
  final _fila = <Completer<void>>[];

  Quadros(
      {Future<Uint8List> Function(Uri)? baixar,
      Directory? pasta,
      DateTime Function()? agora})
      : _baixar = baixar ?? _daInternet,
        pasta = pasta ?? Directory('${Directory.systemTemp.path}/mapa'),
        _agora = agora ?? DateTime.now;

  static Uri endereco(Quadro q) =>
      Uri.https('tile.openstreetmap.org', '/${q.z}/${q.x}/${q.y}.png');

  static Future<Uint8List> _daInternet(Uri u) async {
    final c = HttpClient()
      ..userAgent = 'Aprumo/0.6 (+https://github.com/ricardoshh/Aprumo)'
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final r = await (await c.getUrl(u)).close();
      if (r.statusCode != 200) throw HttpException('${r.statusCode}', uri: u);
      final b = BytesBuilder(copy: false);
      await for (final x in r) {
        b.add(x);
        if (b.length > 1 << 20) throw HttpException('grande demais', uri: u);
      }
      return b.takeBytes();
    } finally {
      c.close(force: true);
    }
  }

  /// Null se não há cópia e a internet falhou.
  Future<Uint8List?> pegar(Quadro q) async {
    final f = File('${pasta.path}/${q.z}_${q.x}_${q.y}.png');
    Uint8List? copia;
    try {
      if (await f.exists()) {
        copia = await f.readAsBytes();
        final idade = _agora().difference(await f.lastModified());
        if (idade < validade) return copia;
      }
    } catch (_) {}
    await _entrar();
    try {
      final b = await _baixar(endereco(q)).timeout(const Duration(seconds: 20));
      try {
        await pasta.create(recursive: true);
        final t = File('${f.path}.parte');
        await t.writeAsBytes(b, flush: true);
        await t.rename(f.path);
      } catch (_) {} // sem espaço: mostra mesmo assim
      return b;
    } catch (_) {
      return copia; // vencida ainda é melhor que nada
    } finally {
      _sair();
    }
  }

  Future<void> _entrar() async {
    if (_ativos < _juntos) {
      _ativos++;
      return;
    }
    final c = Completer<void>();
    _fila.add(c);
    await c.future; // recebe a vaga de quem saiu
  }

  void _sair() {
    if (_fila.isEmpty) {
      _ativos--;
    } else {
      _fila.removeAt(0).complete();
    }
  }
}
