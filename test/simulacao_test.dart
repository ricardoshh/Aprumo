import 'dart:convert';

import 'package:aprumo/armazem.dart';
import 'package:aprumo/financas.dart';
import 'package:aprumo/simulacao.dart';
import 'package:aprumo/telas/parcelas_lote.dart';
import 'package:aprumo/telas/simulador.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final hoje = DateTime(2027, 1, 15);
final jan = mesDe(hoje);

/// R$ 1.000 no banco e R$ 300 saindo todo dia 25: sobram 700, 400, 100, -200.
DadosFinanceiros dados() => DadosFinanceiros(contas: [
      Conta(id: 'c', nome: 'Banco', saldoInicial: 100000),
    ], cartoes: [
      Cartao(
          id: 'k', nome: 'Roxo', limite: 500000, fecha: 3, vence: 10,
          contaId: 'c', desde: jan),
    ], fixas: [
      Fixa(
          id: 'f', entrada: false, descricao: 'Conta', valor: 30000,
          diaDoMes: 25, contaId: 'c', inicio: jan),
    ]);

void main() {
  test('três vezes no cartão: antes, depois e limite', () {
    final f = dados();
    final texto = jsonEncode(f.toJson());
    // R$ 600 em 3 vezes, de fevereiro a abril.
    final s = Simulacao(f, hoje, 60000, 3, cartaoId: 'k');
    expect([for (final m in s.meses.take(4)) m.antes],
        [70000, 40000, 10000, -20000]);
    expect([for (final m in s.meses.take(4)) m.depois],
        [70000, 20000, -30000, -80000]);
    // Abril já seria negativo: a culpa da compra é só março.
    expect([for (final m in s.negativos) m.mes], [jan + 2]);
    expect(s.jaNegativo, isTrue);
    expect([s.livreAntes, s.livreDepois], [500000, 440000]);
    // 12 x 50: fevereiro 350, março zero. Com 10 x 60, março fica em -20.
    expect(s.alternativas, [12, 18, 24]);
    expect([for (final m in s.aVista!.take(3)) m.depois],
        [70000, -20000, -50000]);
    expect(jsonEncode(f.toJson()), texto, reason: 'não pode gravar nada');
  });

  test('na conta é à vista e sai hoje', () {
    final s = Simulacao(dados(), hoje, 60000, 5, contaId: 'c');
    expect(s.vezes, 1);
    expect([for (final m in s.meses.take(3)) m.depois],
        [10000, -20000, -50000]);
    expect([s.livreAntes, s.aVista, s.alternativas], [null, null, <int>[]]);
    expect(s.pior.mes, jan + 5);
  });

  test('segue a visão de quem cobre o negativo na virada', () {
    final s = Simulacao(dados()..sePagar = true, hoje, 60000, 3, cartaoId: 'k');
    // Abril sem a compra: 100 - 300. Com ela, começa do zero: -300 - 200.
    expect([for (final m in s.meses.take(4)) m.antes],
        [70000, 40000, 10000, -20000]);
    expect([for (final m in s.meses.take(4)) m.depois],
        [70000, 20000, -30000, -50000]);
  });

  test('parcelas longas: a lista vai até a última', () {
    final s = Simulacao(dados(), hoje, 48000, 48, cartaoId: 'k');
    expect(s.meses.last.mes, jan + 48);
    expect(s.meses.length, 49);
  });

  test('compra em andamento entra da parcela atual em diante', () {
    const c = CompraEmAndamento('Tênis', 2700, 3, 12, 'Roupas');
    expect(c.falta, 27000);
    final f = dados()..lancamentos.add(c.lancamento('x', 'k', hoje));
    final x = Caixa(f, hoje);
    final i = x.itensFatura(f.cartoes.first, jan + 1).single;
    expect([i.valor, i.detalhe, i.categoria],
        [2700, 'parcela 3 de 12', 'Roupas']);
    expect(x.itensFatura(f.cartoes.first, jan), isEmpty);
    expect(x.limiteUsado(f.cartoes.first), 27000);
  });

  Future<Armazem> abrir(
      WidgetTester t, Widget Function(Armazem) tela) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    final a = await Armazem.abrir();
    final agora = mesDe(DateTime.now());
    a.dados.financas
      ..contas.add(Conta(id: 'c', nome: 'Banco', saldoInicial: 100000))
      ..cartoes.add(Cartao(
          id: 'k', nome: 'Roxo', limite: 500000, fecha: 3, vence: 10,
          contaId: 'c', desde: agora));
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (c) => TextButton(
              onPressed: () => Navigator.of(c)
                  .push(MaterialPageRoute<void>(builder: (_) => tela(a))),
              child: const Text('abrir')),
        ),
      ),
    ));
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    return a;
  }

  Future<void> tocar(WidgetTester t, Finder x) async {
    if (x.evaluate().isEmpty) {
      await t.scrollUntilVisible(x, 200,
          scrollable: find
              .descendant(
                  of: find.byType(ListView).last,
                  matching: find.byType(Scrollable))
              .first);
    }
    await t.ensureVisible(x);
    await t.pumpAndSettle();
    await t.tap(x);
    await t.pumpAndSettle();
  }

  testWidgets('lote: valida sem perder, salva as cheias e desfaz', (t) async {
    final a = await abrir(t, (a) => TelaParcelasLote(armazem: a));
    final f = a.dados.financas;
    Finder campo(String r, int i) => find.widgetWithText(TextField, r).at(i);
    await t.enterText(campo('Nome da compra', 0), 'Tênis');
    await t.enterText(campo('Valor de cada parcela', 0), '27');
    await t.enterText(campo('Está na', 0), '13');
    await t.enterText(campo('Total', 0), '12');
    await t.pumpAndSettle();
    await tocar(t, find.text('Salvar todas'));
    expect(find.text('A parcela atual precisa ficar entre 1 e 12.'),
        findsOneWidget);
    expect(find.text('Tênis'), findsOneWidget);
    expect(f.lancamentos, isEmpty);

    await t.enterText(campo('Está na', 0), '3');
    await t.pumpAndSettle();
    expect(find.text('Falta pagar ao todo: ${reais(27000)}'), findsOneWidget);
    // A segunda linha fica vazia e não atrapalha.
    await tocar(t, find.text('Mais uma compra'));
    await tocar(t, find.text('Salvar todas'));
    final l = f.lancamentos.single;
    expect([l.descricao, l.valor, l.primeira, l.parcelas, l.cartaoId],
        ['Tênis', 32400, 3, 12, 'k']);
    await t.tap(find.text('Desfazer'));
    await t.pumpAndSettle();
    expect(f.lancamentos, isEmpty);
  });

  testWidgets('lote: pede confirmação antes de perder o que digitou',
      (t) async {
    await abrir(t, (a) => TelaParcelasLote(armazem: a));
    await t.enterText(find.byType(TextField).first, 'Sofá');
    await t.pumpAndSettle();
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(find.text('Sair sem salvar?'), findsOneWidget);
    await t.tap(find.text('Cancelar'));
    await t.pumpAndSettle();
    expect(find.text('Sofá'), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    await t.tap(find.text('Sair'));
    await t.pumpAndSettle();
    expect(find.text('abrir'), findsOneWidget);
  });

  testWidgets('simulador: mostra o negativo e só lança se pedir', (t) async {
    final a = await abrir(t, (a) => TelaSimulador(armazem: a));
    final f = a.dados.financas;
    await t.enterText(find.byType(TextField).first, '1500');
    await t.pumpAndSettle();
    await tocar(t, find.text('Simular'));
    expect(find.textContaining('Fica negativo em'), findsOneWidget);
    expect(f.lancamentos, isEmpty);
    await tocar(t, find.text('Lançar de verdade'));
    await tocar(t, find.text('Salvar'));
    final l = f.lancamentos.single;
    expect([l.valor, l.cartaoId, l.contaId, l.parcelas], [150000, 'k', null, 1]);
  });
}
