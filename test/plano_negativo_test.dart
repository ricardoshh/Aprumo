import 'package:aprumo/armazem.dart';
import 'package:aprumo/financas.dart';
import 'package:aprumo/modelos.dart';
import 'package:aprumo/plano_negativo.dart';
import 'package:aprumo/telas/plano_negativo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final hoje = DateTime(2027, 1, 15);
final jan = mesDe(hoje);

Lancamento gasto(DateTime dia, String categoria, int valor) => Lancamento(
    id: '${chaveDia(dia)}$categoria',
    tipo: TipoLancamento.saida,
    descricao: categoria,
    valor: valor,
    dia: chaveDia(dia),
    categoria: categoria,
    contaId: 'c',
    pago: dia.compareTo(hoje) <= 0);

/// Entra 1.000 e sai 1.100 de contas fixas por mês. Nos dois meses fechados
/// gastou 400 de mercado e 200 comendo fora. Começa [quando] com 100.
DadosFinanceiros apertado([DateTime? quando]) {
  final h = quando ?? hoje;
  final m = mesDe(h);
  return DadosFinanceiros(contas: [
    Conta(id: 'c', nome: 'Banco', saldoInicial: 130000),
  ], fixas: [
    Fixa(
        id: 's', entrada: true, descricao: 'Salário', valor: 100000,
        diaDoMes: 5, contaId: 'c', inicio: m),
    Fixa(
        id: 'a', entrada: false, descricao: 'Aluguel', valor: 110000,
        diaDoMes: 10, categoria: 'Moradia', contaId: 'c', inicio: m),
  ], lancamentos: [
    for (final x in [m - 2, m - 1]) ...[
      gasto(diaNoMes(x, 12), 'Mercado', 40000),
      gasto(diaNoMes(x, 13), 'Comida fora', 20000),
    ],
  ]);
}

void main() {
  test('sem o dia a dia, usa só a previsão cadastrada', () {
    final p = PlanoNegativo(Caixa(apertado(), hoje), diaADia: false);
    expect(p.projecao().take(4), [0, -10000, -20000, -30000]);
    expect(p.primeiroNegativo, jan + 1);
    expect(p.pior, (jan + 12, -120000));
    expect([p.porMes(3), p.porMes(6), p.porMes(12)], [10000, 10000, 10000]);
    expect(p.voltaAoAzul(p.projecao()), isNull);
    final c = p.sugerir(10000);
    expect(c, {'Mercado': 6000, 'Comida fora': 4000});
    expect(p.projecao(cortes: c), everyElement(0));
    expect(p.voltaAoAzul(p.projecao(cortes: c)), jan);
  });

  test('com o dia a dia, soma a média que a previsão não conhece', () {
    final p = PlanoNegativo(Caixa(apertado(), hoje));
    expect(p.medias, {'Mercado': 40000, 'Comida fora': 20000});
    expect(p.projecao().take(4), [-60000, -130000, -200000, -270000]);
    expect(p.primeiroNegativo, jan);
    expect(p.porMes(3), 90000);
    // O corte começa no mês que vem.
    expect(p.projecao(cortes: {'Comida fora': 10000}).take(4),
        [-60000, -120000, -180000, -240000]);
  });

  test('sugestão respeita o teto de cada categoria', () {
    final p = PlanoNegativo(Caixa(apertado(), hoje));
    expect([p.teto('Mercado'), p.teto('Comida fora')], [6000, 10000]);
    expect(p.sugerir(90000), {'Mercado': 6000, 'Comida fora': 10000});
    expect(p.sugerir(3000), {'Mercado': 2000, 'Comida fora': 1000});
    expect(p.sugerir(0), {'Mercado': 0, 'Comida fora': 0});
  });

  test('o que já está lançado no mês não conta duas vezes nem se corta', () {
    final f = apertado()
      ..lancamentos.add(gasto(DateTime(2027, 2, 20), 'Comida fora', 15000));
    final p = PlanoNegativo(Caixa(f, hoje));
    // Fevereiro: -250 previstos, -600 de janeiro e -450 por vir.
    expect(p.projecao()[1], -130000);
    expect(p.projecao(cortes: {'Comida fora': 10000})[1], -125000);
  });

  test('parcelas, fixas e categorias essenciais não são sugeridas', () {
    final f = apertado();
    f.cartoes.add(Cartao(
        id: 'k', nome: 'Roxo', limite: 0, fecha: 3, vence: 10,
        contaId: 'c', desde: jan - 2));
    f.lancamentos.addAll([
      gasto(DateTime(2026, 12, 2), 'Saúde', 30000),
      Lancamento(
          id: 'tv', tipo: TipoLancamento.saida, descricao: 'TV',
          valor: 120000, dia: '2026-12-01', categoria: 'Lazer',
          cartaoId: 'k', parcelas: 12),
    ]);
    final p = PlanoNegativo(Caixa(f, hoje));
    expect(p.medias['Saúde'], 15000);
    expect(p.cortaveis.keys, ['Mercado', 'Comida fora']);
  });

  test('assinatura no cartão só alivia quando a fatura chega', () {
    final f = apertado();
    f.cartoes.add(Cartao(
        id: 'k', nome: 'Roxo', limite: 0, fecha: 3, vence: 10,
        contaId: 'c', desde: jan));
    f.fixas.add(Fixa(
        id: 'tv', entrada: false, descricao: 'Streaming', valor: 4000,
        diaDoMes: 20, categoria: 'Assinaturas', cartaoId: 'k', inicio: jan));
    final p = PlanoNegativo(Caixa(f, hoje), diaADia: false);
    expect(p.assinaturas.single.id, 'tv');
    final a = p.projecao(), b = p.projecao(canceladas: {'tv'});
    // A de 20/02 só cairia na fatura de março.
    expect([for (var i = 0; i < 4; i++) b[i] - a[i]], [0, 0, 4000, 8000]);
  });

  test('limite soma o que é fixo na mesma categoria', () {
    final f = apertado();
    f.fixas.add(Fixa(
        id: 'x', entrada: false, descricao: 'Cesta', valor: 5000,
        diaDoMes: 3, categoria: 'Mercado', contaId: 'c', inicio: jan));
    final p = PlanoNegativo(Caixa(f, hoje));
    expect(p.limites({'Mercado': 6000, 'Comida fora': 0}), {'Mercado': 39000});
  });

  test('sem negativo mostra a menor folga', () {
    final f = DadosFinanceiros(
        contas: [Conta(id: 'c', nome: 'Banco', saldoInicial: 50000)]);
    final p = PlanoNegativo(Caixa(f, hoje));
    expect(p.primeiroNegativo, isNull);
    expect(p.pior, (jan, 50000));
    expect(p.porMes(6), 0);
  });

  testWidgets('a tela sugere cortes e grava como limites', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    final a = await Armazem.abrir();
    a.dados.financas = apertado(DateTime.now());
    await t.pumpWidget(MaterialApp(home: TelaPlanoNegativo(armazem: a)));
    await t.pumpAndSettle();
    expect(find.textContaining('Fica negativo em'), findsOneWidget);
    Future<void> tocar(Finder x) async {
      await t.scrollUntilVisible(x, 200,
          scrollable: find
              .descendant(
                  of: find.byType(ListView), matching: find.byType(Scrollable))
              .first);
      await t.ensureVisible(x);
      await t.pumpAndSettle();
      await t.tap(x);
      await t.pumpAndSettle();
    }

    await tocar(find.text('Usar como limites'));
    await t.tap(find.text('Usar'));
    await t.pumpAndSettle();
    expect(a.dados.financas.limites, {'Mercado': 34000, 'Comida fora': 10000});
    expect(t.takeException(), isNull);
  });

  testWidgets('sem negativo a tela diz isso', (t) async {
    SharedPreferences.setMockInitialValues({});
    final a = await Armazem.abrir();
    a.dados.financas.contas
        .add(Conta(id: 'c', nome: 'Banco', saldoInicial: 50000));
    await t.pumpWidget(MaterialApp(home: TelaPlanoNegativo(armazem: a)));
    await t.pumpAndSettle();
    expect(find.text('Nenhum mês negativo à vista'), findsOneWidget);
    expect(find.text('Usar como limites'), findsNothing);
  });
}
