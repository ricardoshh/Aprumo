import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aprumo/mapa.dart';
import 'package:aprumo/widgets/trajeto.dart';

void main() {
  test('latitude e longitude viram posição no mapa', () {
    final a = noMundo(0, 0, 1);
    expect([a.dx, a.dy], [closeTo(256, 1e-6), closeTo(256, 1e-6)]);
    // 66,51326 graus fica a um quarto do topo; -90 a um quarto da esquerda.
    final b = noMundo(66.51326, -90, 2);
    expect(b.dx, closeTo(256, 1e-6));
    expect(b.dy, closeTo(256, 0.01));
  });

  test('enquadra o percurso e escolhe os quadros', () {
    // 90 graus são 64 px no zoom 0; para ocupar 256 úteis, zoom 2.
    final e = Enquadramento([(0, 0), (0, 90)], const Size(304, 304));
    expect(e.zoom, closeTo(2, 1e-9));
    expect(e.naTela(0, 0).dx, closeTo(24, 1e-6));
    expect(e.naTela(0, 90).dx, closeTo(280, 1e-6));
    expect(e.naTela(0, 45).dy, closeTo(152, 1e-6));
    // Vai de 488 a 792 na horizontal e de 360 a 664 na vertical.
    expect(e.quadros, [
      for (final y in [1, 2])
        for (final x in [1, 2, 3]) (z: 2, x: x, y: y),
    ]);
    // O quadro (2, 2) começa em (512, 512) no mundo.
    final r = e.lugar((z: 2, x: 2, y: 2));
    expect(r.left, closeTo(24, 1e-6));
    expect(r.top, closeTo(152, 1e-6));
    expect(r.width, closeTo(256, 1e-6));
  });

  test('percurso de rua: linha dentro da margem e poucos quadros', () {
    final p = [(-3.10, -60.02), (-3.104, -60.017), (-3.10, -60.018)];
    for (final area in const [Size(372, 340), Size(3000, 2500)]) {
      final e = Enquadramento(p, area);
      final l = e.quadros;
      expect(l, isNotEmpty);
      expect(l.length, lessThanOrEqualTo(Enquadramento.maxQuadros));
      for (final (lat, lon) in p) {
        final o = e.naTela(lat, lon);
        expect(o.dx, inInclusiveRange(23.9, area.width - 23.9));
        expect(o.dy, inInclusiveRange(23.9, area.height - 23.9));
        expect(l.any((q) => e.lugar(q).contains(o)), isTrue);
      }
    }
    // Todos os pontos iguais não quebram.
    expect(Enquadramento([p.first, p.first], const Size(372, 340)).zoom,
        Enquadramento.maxZoom);
  });

  group('quadros guardados', () {
    late Directory pasta;
    setUp(() => pasta = Directory.systemTemp.createTempSync('mapa_teste'));
    tearDown(() => pasta.deleteSync(recursive: true));
    const q = (z: 3, x: 2, y: 1);

    test('baixa uma vez, renova depois de vencer e aguenta sem internet',
        () async {
      var agora = DateTime.now();
      var rede = true;
      final pedidos = <Uri>[];
      final m = Quadros(
          pasta: pasta,
          agora: () => agora,
          baixar: (u) async {
            pedidos.add(u);
            if (!rede) throw const SocketException('sem rede');
            return Uint8List.fromList([pedidos.length]);
          });
      expect(await m.pegar(q), [1]);
      expect('${pedidos.single}', 'https://tile.openstreetmap.org/3/2/1.png');
      agora = agora.add(const Duration(days: 8));
      expect(await m.pegar(q), [1]);
      expect(pedidos.length, 1);
      agora = agora.add(const Duration(days: 7));
      rede = false;
      expect(await m.pegar(q), [1]); // vencida, mas é o que tem
      expect(await m.pegar((z: 3, x: 0, y: 0)), isNull);
      rede = true;
      expect(await m.pegar(q), [4]);
    });

    test('no máximo 2 downloads ao mesmo tempo', () async {
      var agora = 0, pico = 0;
      final m = Quadros(
          pasta: pasta,
          baixar: (_) async {
            agora++;
            if (agora > pico) pico = agora;
            await Future<void>.delayed(const Duration(milliseconds: 5));
            agora--;
            return Uint8List(1);
          });
      final l = await Future.wait(
          [for (var x = 0; x < 7; x++) m.pegar((z: 3, x: x, y: 0))]);
      expect(l.every((b) => b != null), isTrue);
      expect(pico, 2);
    });
  });

  testWidgets('sem internet mostra a linha, o crédito e o aviso', (t) async {
    var pedidos = 0;
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TrajetoNoMapa('-3.10,-60.02;-3.101,-60.021;-3.103,-60.02',
            buscar: (_) async {
          pedidos++;
          return null;
        }),
      ),
    ));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(pedidos, inInclusiveRange(1, Enquadramento.maxQuadros));
    expect(find.text('© OpenStreetMap'), findsOneWidget);
    expect(find.textContaining('Confira a internet'), findsOneWidget);
    final antes = pedidos;
    await t.tap(find.text('Tentar de novo'));
    await t.pumpAndSettle();
    expect(pedidos, antes * 2);
  });
}
