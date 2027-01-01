import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aprumo/armazem.dart';
import 'package:aprumo/financas.dart';
import 'package:aprumo/modelos.dart';
import 'package:aprumo/telas/configuracoes.dart';
import 'package:aprumo/widget_resumo.dart';
import 'package:shared_preferences/shared_preferences.dart';

final hoje = DateTime(2027, 1, 15);
final jan = mesDe(hoje);

Perfil perfil() => Perfil(
      nome: 'Ana',
      nascimento: '1995-03-10',
      alturaCm: 170,
      equipamentos: {'rua'},
      restricoes: {},
      alertaMedico: false,
      plano: {
        1: {TipoTreino.corrida},
      },
      minutos: 30,
      criadoEm: '2027-01-01',
    );

// 1.000 na conta, 200 já gastos, 3.000 a receber e 1.500 a pagar no mês.
DadosFinanceiros dinheiro() => DadosFinanceiros(contas: [
      Conta(id: 'c', nome: 'Banco', saldoInicial: 100000),
      Conta(id: 'r', nome: 'Reserva', saldoInicial: 50000, soma: false),
    ], lancamentos: [
      Lancamento(
          id: 'l',
          tipo: TipoLancamento.saida,
          descricao: 'Mercado',
          valor: 20000,
          dia: '2027-01-10',
          contaId: 'c'),
    ], fixas: [
      Fixa(
          id: 's',
          entrada: true,
          descricao: 'Salário',
          valor: 300000,
          diaDoMes: 20,
          contaId: 'c',
          inicio: jan),
      Fixa(
          id: 'a',
          entrada: false,
          descricao: 'Aluguel',
          valor: 150000,
          diaDoMes: 25,
          contaId: 'c',
          inicio: jan),
    ]);

void main() {
  test('com a permissão, mostra o saldo e a previsão', () {
    expect(dinheiroWidget(perfil()..widgetValores = true, dinheiro(), hoje), {
      'dia': '2027-01-15',
      'estado': 'valores',
      'saldo': r'R$ 800,00',
      'nomeFim': 'Fim de janeiro',
      'fim': r'R$ 2.300,00',
    });
  });

  test('sem permissão, com trava ou ocultos, nenhum número sai do app', () {
    const escondido = {
      'dia': '2027-01-15',
      'estado': 'oculto',
      'nomeFim': 'Fim de janeiro',
    };
    expect(dinheiroWidget(perfil(), dinheiro(), hoje), escondido);
    expect(
        dinheiroWidget(
            perfil()
              ..widgetValores = true
              ..trava = true,
            dinheiro(),
            hoje),
        escondido);
    expect(
        dinheiroWidget(perfil()..widgetValores = true,
            dinheiro()..ocultar = true, hoje),
        escondido);
  });

  test('sem conta cadastrada não inventa zero', () {
    expect(
        dinheiroWidget(
            perfil()..widgetValores = true, DadosFinanceiros(), hoje),
        {'dia': '2027-01-15', 'estado': 'vazio'});
  });

  test('saldo e previsão negativos levam o sinal', () {
    final f = dinheiro()
      ..contas.first.saldoInicial = -200000
      ..fixas.removeAt(0);
    final m = dinheiroWidget(perfil()..widgetValores = true, f, hoje);
    expect([m['saldo'], m['fim']], [r'-R$ 2.200,00', r'-R$ 3.700,00']);
  });

  test('a escolha vem desligada em dados antigos e sobrevive ao arquivo', () {
    final j = perfil().toJson()..remove('widVal');
    Perfil ler(Map<String, dynamic> x) => Perfil.fromJson(
        jsonDecode(jsonEncode(x)) as Map<String, dynamic>);
    expect(ler(j).widgetValores, isFalse);
    expect(
        ler((perfil()..widgetValores = true).toJson()).widgetValores, isTrue);
  });

  testWidgets('Configurações: liga os valores e explica sem Android',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    final a = await Armazem.abrir();
    await a.criarPerfil(perfil(), 70, const Avaliacao(dia: '2027-01-01'));
    a.perfil!.trava = true;
    await t.pumpWidget(MaterialApp(home: TelaWidget(armazem: a)));
    await t.tap(find.text('Colocar na tela inicial'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('não deixa colocar'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byType(Switch));
    await t.pumpAndSettle();
    await t.tap(find.byType(Switch));
    await t.pumpAndSettle();
    expect(a.perfil!.widgetValores, isTrue);
    await t.scrollUntilVisible(
        find.textContaining('pede senha ao abrir', skipOffstage: false), 100,
        scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('continuam escondidos'), findsOneWidget);
  });
}
