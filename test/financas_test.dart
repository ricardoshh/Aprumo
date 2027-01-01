import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:aprumo/financas.dart';

final hoje = DateTime(2027, 1, 15);
final jan = mesDe(hoje);

DadosFinanceiros base() => DadosFinanceiros(contas: [
      Conta(id: 'c', nome: 'Banco', saldoInicial: 100000),
      Conta(id: 'p', nome: 'Poupança', tipo: 'poupanca', saldoInicial: 50000),
    ], cartoes: [
      Cartao(
          id: 'k',
          nome: 'Roxo',
          limite: 500000,
          fecha: 3,
          vence: 10,
          contaId: 'c',
          desde: jan + 1),
    ]);

Lancamento compra(String dia, int valor, {int parcelas = 1}) => Lancamento(
    id: dia + valor.toString(),
    tipo: TipoLancamento.saida,
    descricao: 'Compra',
    valor: valor,
    dia: dia,
    cartaoId: 'k',
    categoria: 'Mercado',
    parcelas: parcelas);

void main() {
  test('dinheiro: ler e escrever', () {
    expect(reais(123456), r'R$ 1.234,56');
    expect(reais(-5), r'-R$ 0,05');
    expect(reais(100000000), r'R$ 1.000.000,00');
    expect(lerReais('1.234,56'), 123456);
    expect(lerReais('1234.56'), 123456);
    expect(lerReais('1.234'), 123400);
    expect(lerReais('R\$ 50'), 5000);
    expect(lerReais('0,1'), 10);
    expect(lerReais('abc'), isNull);
    expect(lerReais(''), isNull);
  });

  test('compra cai na fatura certa', () {
    final k = base().cartoes.first; // fecha 3, vence 10
    expect(k.faturaDe(DateTime(2027, 1, 2)), jan);
    expect(k.faturaDe(DateTime(2027, 1, 3)), jan + 1);
    expect(k.faturaDe(DateTime(2027, 12, 20)), jan + 12);
    // Fecha 25, vence 5: vence no mês seguinte ao fechamento.
    final q = Cartao(
        id: 'q',
        nome: 'Q',
        limite: 0,
        fecha: 25,
        vence: 5,
        contaId: 'c',
        desde: jan);
    expect(q.faturaDe(DateTime(2027, 1, 24)), jan + 1);
    expect(q.faturaDe(DateTime(2027, 1, 25)), jan + 2);
    expect(q.fechaEm(jan + 1), DateTime(2027, 1, 25));
    expect(q.venceEm(jan + 1), DateTime(2027, 2, 5));
  });

  test('parcelas se espalham e somam o total exato', () {
    final f = base()..lancamentos.add(compra('2027-01-10', 10000, parcelas: 3));
    final x = Caixa(f, hoje);
    final k = f.cartoes.first;
    expect([for (var i = 1; i <= 4; i++) x.totalFatura(k, jan + i)],
        [3334, 3333, 3333, 0]);
    expect(x.itensFatura(k, jan + 2).single.detalhe, '2 de 3');
    expect(x.limiteUsado(k), 10000);
  });

  test('saldo de um mês passa para o outro', () {
    final f = base()
      ..lancamentos.addAll([
        compra('2027-01-10', 30000, parcelas: 3),
        Lancamento(
            id: 'm',
            tipo: TipoLancamento.saida,
            descricao: 'Mercado',
            valor: 20000,
            dia: '2027-01-05',
            contaId: 'c'),
      ])
      ..fixas.addAll([
        Fixa(
            id: 's',
            entrada: true,
            descricao: 'Salário',
            valor: 300000,
            diaDoMes: 31,
            contaId: 'c',
            inicio: jan),
        Fixa(
            id: 'a',
            entrada: false,
            descricao: 'Aluguel',
            valor: 120000,
            diaDoMes: 20,
            contaId: 'c',
            inicio: jan),
      ]);
    final x = Caixa(f, hoje);
    expect(x.saldoAtual, 130000); // 1000 + 500 - 200
    final j = x.resumo(jan);
    expect([j.anterior, j.entradas, j.saidas, j.fim],
        [150000, 300000, 140000, 310000]);
    final fev = x.resumo(jan + 1);
    expect(fev.anterior, j.fim);
    expect(fev.saidas, 130000); // aluguel + 1ª parcela
    expect(fev.movimentos.last.dia, '2027-02-28'); // dia 31 em fevereiro
    for (var m = jan + 1; m < jan + 24; m++) {
      expect(x.resumo(m + 1).anterior, x.resumo(m).fim);
    }
  });

  test('pagar e desfazer fatura, fixa e parcial', () {
    final f = base()..lancamentos.add(compra('2027-01-10', 30000));
    final x = Caixa(f, hoje);
    final k = f.cartoes.first;
    final antes = x.resumo(jan + 1).fim;
    final fatura = x.resumo(jan + 1).movimentos.single;
    x.pagar(fatura, valor: 10000, contaId: 'c');
    expect(x.abertoFatura(k, jan + 1), 20000);
    expect(x.saldoAtual, 140000);
    expect(x.limiteUsado(k), 20000);
    expect(x.resumo(jan + 1).fim, antes); // o previsto não muda
    final pago = x
        .resumo(jan)
        .movimentos
        .firstWhere((m) => m.origem == Origem.pagamentoFatura);
    x.desfazer(pago);
    expect(x.saldoAtual, 150000);
    expect(x.abertoFatura(k, jan + 1), 30000);
  });

  test('atrasado entra na previsão do mês atual', () {
    final f = base()
      ..fixas.add(Fixa(
          id: 'i',
          entrada: false,
          descricao: 'Internet',
          valor: 10000,
          diaDoMes: 10,
          contaId: 'c',
          inicio: jan - 1));
    final x = Caixa(f, hoje);
    final r = x.resumo(jan);
    expect(r.atrasado, -10000);
    expect(r.fim, 130000);
    expect(x.aVencer(3).length, 2); // dezembro e janeiro
    expect(x.resumo(jan - 1).saidas, 0); // mês passado: só o que aconteceu
  });

  test('empréstimo tem fim e numera as parcelas', () {
    final e = Fixa(
        id: 'e',
        entrada: false,
        descricao: 'Empréstimo',
        valor: 50000,
        diaDoMes: 20,
        contaId: 'c',
        inicio: jan,
        totalParcelas: 48,
        jaPagas: 45,
        fim: jan + 2);
    final x = Caixa(base()..fixas.add(e), hoje);
    expect(x.resumo(jan).movimentos.single.detalhe, '46 de 48');
    expect(x.resumo(jan + 2).movimentos.single.detalhe, '48 de 48');
    expect(x.resumo(jan + 3).movimentos, isEmpty);
  });

  test('transferência não é gasto nem ganho', () {
    final f = base()
      ..lancamentos.add(Lancamento(
          id: 't',
          tipo: TipoLancamento.transferencia,
          descricao: 'Guardar',
          valor: 30000,
          dia: '2027-01-10',
          contaId: 'c',
          destinoId: 'p'));
    final x = Caixa(f, hoje);
    final r = x.resumo(jan);
    expect([r.entradas, r.saidas, r.fim], [0, 0, 150000]);
    expect(x.saldoConta(f.contas[0]), 70000);
    expect(x.saldoConta(f.contas[1]), 80000);
    f.contas[1].soma = false; // guardar fora da soma vira saída
    final q = Caixa(f, hoje).resumo(jan);
    expect([q.entradas, q.saidas, q.fim], [0, 30000, 70000]);
  });

  test('assinatura no cartão entra uma vez em cada fatura', () {
    final f = base()
      ..fixas.add(Fixa(
          id: 'n',
          entrada: false,
          descricao: 'Streaming',
          valor: 4000,
          diaDoMes: 31,
          cartaoId: 'k',
          categoria: 'Assinaturas',
          inicio: jan));
    final x = Caixa(f, hoje);
    final k = f.cartoes.first;
    for (var m = jan + 1; m < jan + 14; m++) {
      expect(x.totalFatura(k, m), 4000, reason: nomeDoMes(m));
    }
    expect(x.gastosPorCategoria(jan + 1), [('Assinaturas', 4000)]);
  });

  test('salvar e abrir preserva tudo', () {
    final f = base()
      ..lancamentos.add(compra('2027-01-10', 30000, parcelas: 2))
      ..faturas['k|${jan + 1}'] = [const Pagamento('2027-01-12', 500, 'c')]
      ..fixas.add(Fixa(
          id: 's',
          entrada: true,
          descricao: 'Salário',
          valor: 300000,
          diaDoMes: 5,
          contaId: 'c',
          inicio: jan,
          pagos: {jan: const Pagamento('2027-01-05', 300000, 'c')},
          pulados: {jan + 3}));
    final t = jsonEncode(f.toJson());
    final v = DadosFinanceiros.fromJson(
        Map<String, dynamic>.from(jsonDecode(t) as Map));
    expect(jsonEncode(v.toJson()), t);
  });
}
