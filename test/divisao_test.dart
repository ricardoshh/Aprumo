import 'dart:convert';

import 'package:aprumo/divisao.dart';
import 'package:aprumo/financas.dart';
import 'package:flutter_test/flutter_test.dart';

final hoje = DateTime(2027, 1, 15);
final jan = mesDe(hoje);

DadosFinanceiros base() => DadosFinanceiros(contas: [
      Conta(id: 'c', nome: 'Banco', saldoInicial: 100000),
    ], cartoes: [
      Cartao(
          id: 'k', nome: 'Roxo', limite: 500000, fecha: 3, vence: 10,
          contaId: 'c', desde: jan),
    ]);

/// Compra de 01/01: cai na fatura de janeiro.
Lancamento gasto(int valor, String divisao, Map<String, int> partes,
        {int parcelas = 1, int primeira = 1, bool cartao = true}) =>
    Lancamento(
        id: '$valor$divisao',
        tipo: TipoLancamento.saida,
        descricao: 'Compra',
        valor: valor,
        dia: '2027-01-01',
        categoria: 'Lazer',
        cartaoId: cartao ? 'k' : null,
        contaId: cartao ? null : 'c',
        parcelas: parcelas,
        primeira: primeira,
        divisao: divisao,
        partes: partes);

ContaPessoa de(Caixa x, String n) => x.pessoas().firstWhere((p) => p.nome == n);

void main() {
  test('partes: igual, por valor e toda, com centavos que sobram', () {
    final i = gasto(10000, 'igual', {'Ana': 0, 'Bia': 0});
    expect(i.deOutros, {'Ana': 3333, 'Bia': 3333});
    expect(i.minhaParte, 3334);
    final t = gasto(10001, 'toda', {'Ana': 0, 'Bia': 0});
    expect(t.deOutros, {'Ana': 5001, 'Bia': 5000});
    expect(t.minhaParte, 0);
    final v = gasto(10000, 'valor', {'Ana': 2500, 'Bia': 1000});
    expect(v.minhaParte, 6500);
    // A compra encolheu depois: ninguém deve mais do que ela vale.
    v.valor = 3000;
    expect(v.deOutros, {'Ana': 2500, 'Bia': 500});
    expect(v.minhaParte, 0);
  });

  test('por parcela: fecha no centavo e nunca fica negativo', () {
    for (final valor in [4, 7, 100, 10001, 99999]) {
      for (final n in [2, 3, 7, 10, 48]) {
        for (final (d, p) in [
          ('igual', {'A': 0, 'B': 0}),
          ('toda', {'A': 0, 'B': 0, 'C': 0}),
          ('valor', {'A': 1, 'B': valor - 1}),
        ]) {
          final l = gasto(valor, d, p, parcelas: n);
          final m = l.deOutrosPorParcela;
          for (final nome in p.keys) {
            expect(m.fold<int>(0, (a, x) => a + x[nome]!), l.deOutros[nome],
                reason: '$valor em $n, $d, $nome');
          }
          for (var k = 0; k < n; k++) {
            expect(m[k].values.every((v) => v >= 0), isTrue);
            expect(m[k].values.fold<int>(0, (a, v) => a + v),
                lessThanOrEqualTo(l.parcela(k)));
          }
        }
      }
    }
  });

  test('minha parte nos gastos; fatura, previsão e limite com o valor cheio',
      () {
    final f = base()..lancamentos.add(gasto(30000, 'igual', {'Ana': 0}, parcelas: 3));
    final x = Caixa(f, hoje);
    final k = f.cartoes.first;
    expect(x.totalFatura(k, jan), 10000);
    expect(x.limiteUsado(k), 30000);
    expect(x.resumo(jan).fim, 90000);
    expect(x.gastosPorCategoria(jan), [('Lazer', 5000)]);
    expect(x.gastos(jan).single.detalhe, 'parcela 1 de 3, sua parte');
    final a = de(x, 'Ana');
    expect([a.agora, a.desteMes, a.falta], [5000, 5000, 15000]);
    expect(x.aReceberAte(jan + 1), 10000);
    // Toda de outra pessoa: não é gasto meu.
    f.lancamentos.single.divisao = 'toda';
    expect(x.gastosPorCategoria(jan), isEmpty);
    expect(de(x, 'Ana').falta, 30000);
  });

  test('compra em andamento cobra só da parcela atual em diante', () {
    final f = base()
      ..lancamentos.add(
          gasto(120000, 'igual', {'Ana': 0}, parcelas: 12, primeira: 11));
    final a = de(Caixa(f, hoje), 'Ana');
    expect([a.agora, a.falta], [5000, 10000]);
  });

  test('receber parte, depois o resto: cobre o mais antigo primeiro', () {
    final f = base()
      ..lancamentos.addAll([
        gasto(30000, 'igual', {'Ana': 0}, parcelas: 3),
        gasto(2000, 'toda', {'Ana': 0}, cartao: false),
      ]);
    final x = Caixa(f, hoje);
    expect(x.saldoAtual, 98000);
    expect(de(x, 'Ana').agora, 7000);
    x.receber('Ana', 3000, 'c', '2027-01-10', 'r1');
    var a = de(x, 'Ana');
    expect([a.agora, a.falta, a.recebido], [4000, 14000, 3000]);
    expect(
        a.abertos
            .where((i) => i.$1.mes == jan)
            .fold<int>(0, (s, i) => s + i.$2),
        4000);
    expect(x.saldoAtual, 101000);
    // Não vira gasto nem muda a minha parte.
    expect(x.gastosPorCategoria(jan), [('Lazer', 5000)]);
    // Pagou adiantado: abate do que ainda vem.
    x.receber('Ana', 9000, 'c', '2027-01-12', 'r2');
    a = de(x, 'Ana');
    expect([a.agora, a.ate(jan + 1), a.falta], [0, 0, 5000]);
  });

  test('atrasado do mês passado aparece separado do deste mês', () {
    final f = base()..lancamentos.add(gasto(30000, 'igual', {'Ana': 0}, parcelas: 3));
    final a = de(Caixa(f, DateTime(2027, 2, 15)), 'Ana');
    expect([a.agora, a.desteMes, a.falta], [10000, 5000, 15000]);
  });

  test('apagar, diminuir e mudar depois de receber não deixa fantasma', () {
    final l = gasto(10000, 'igual', {'Ana': 0});
    final f = base()..lancamentos.add(l);
    final x = Caixa(f, hoje)..receber('Ana', 5000, 'c', '2027-01-10', 'r');
    expect(de(x, 'Ana').falta, 0);
    l.valor = 6000; // a parte dela caiu para 30
    var a = de(x, 'Ana');
    expect([a.agora, a.falta, a.aMais], [0, 0, 2000]);
    f.lancamentos.remove(l);
    a = de(x, 'Ana');
    expect([a.agora, a.falta, a.aMais, a.abertos.length], [0, 0, 5000, 0]);
    // O que pagou a mais abate da próxima.
    f.lancamentos.add(gasto(20000, 'igual', {'Ana': 0}));
    expect(de(x, 'Ana').falta, 5000);
  });

  test('antecipar com desconto divide o desconto', () {
    final l = gasto(40000, 'igual', {'Ana': 0}, parcelas: 4)
      ..antecipa = jan
      ..desconto = 3001;
    final f = base()..lancamentos.add(l);
    final x = Caixa(f, hoje);
    // 100 da parcela 1 e 269,99 das outras 3.
    expect(x.totalFatura(f.cartoes.first, jan), 36999);
    final a = de(x, 'Ana');
    expect([a.agora, a.falta], [18499, 18499]);
    expect(x.gastosPorCategoria(jan), [('Lazer', 18500)]);
    l
      ..antecipa = null
      ..desconto = 0;
    expect(de(x, 'Ana').falta, 20000);
  });

  test('fatura anterior ao controle do cartão não é cobrada', () {
    final f = base()
      ..lancamentos.add(
          gasto(30000, 'igual', {'Ana': 0}, parcelas: 3)..dia = '2026-12-01');
    // Parcelas em dezembro, janeiro e fevereiro; o cartão vale desde janeiro.
    expect(de(Caixa(f, hoje), 'Ana').falta, 10000);
  });

  test('recebimento previsto ainda não conta', () {
    final f = base()..lancamentos.add(gasto(10000, 'igual', {'Ana': 0}));
    final x = Caixa(f, hoje)..receber('Ana', 5000, 'c', '2027-01-20', 'r');
    expect(de(x, 'Ana').agora, 5000);
  });

  test('mensagem, nomes usados e JSON', () {
    final f = base()..lancamentos.add(gasto(30000, 'igual', {'Ana': 0}, parcelas: 3));
    final x = Caixa(f, hoje);
    expect(
        de(x, 'Ana').mensagem,
        'Ana, sua parte até janeiro de 2027: ${reais(5000)}\n'
        '- Compra (01/01, parcela 1 de 3): ${reais(5000)}\n'
        'Ainda faltam ${reais(10000)} nos próximos meses.');
    x.receber('Ana', 1000, 'c', '2027-01-10', 'r');
    expect(x.nomesUsados(), ['Ana']);
    final v = DadosFinanceiros.fromJson(
        jsonDecode(jsonEncode(f.toJson())) as Map<String, dynamic>);
    expect(de(Caixa(v, hoje), 'Ana').falta, 14000);
    // Dados antigos, sem os campos novos.
    final j = gasto(100, '', {}).toJson();
    expect(j.containsKey('div') || j.containsKey('partes'), isFalse);
    final antigo = Lancamento.fromJson(j);
    expect([antigo.dividido, antigo.minhaParte, antigo.pessoa],
        [false, 100, null]);
  });
}
