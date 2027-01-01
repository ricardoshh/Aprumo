import 'package:flutter_test/flutter_test.dart';
import 'package:aprumo/avisos_fatura.dart';
import 'package:aprumo/financas.dart';

// Roxo fecha dia 3 e vence dia 10. Hoje é 15/01.
final hoje = DateTime(2027, 1, 15);
final jan = mesDe(hoje);

Cartao cartao(String id, String nome, {int fecha = 3, int vence = 10}) =>
    Cartao(
        id: id, nome: nome, limite: 500000, fecha: fecha, vence: vence,
        contaId: 'c', desde: jan);

Lancamento compra(String cartao, String dia, int valor,
        {TipoLancamento tipo = TipoLancamento.saida}) =>
    Lancamento(
        id: '$cartao$dia$valor', tipo: tipo, descricao: 'Compra',
        valor: valor, dia: dia, cartaoId: cartao);

DadosFinanceiros dados(List<Cartao> c, List<Lancamento> l) => DadosFinanceiros(
    contas: [Conta(id: 'c', nome: 'Banco')], cartoes: c, lancamentos: l);

void main() {
  test('fecha, 3 dias antes, no dia e no dia seguinte', () {
    final f = dados([cartao('k', 'Roxo')], [compra('k', '2027-01-15', 12345)]);
    final a = avisosFatura(f, hoje);
    expect(a.keys.toList()..sort(),
        ['2027-02-02', '2027-02-07', '2027-02-10', '2027-02-11']);
    expect(a['2027-02-02']!.titulo, 'Roxo fecha amanhã');
    expect(a['2027-02-02']!.texto, 'Com R\$ 123,45 até agora.');
    expect(a['2027-02-07']!.titulo, 'Roxo vence em 3 dias');
    expect(a['2027-02-10']!.titulo, 'Roxo vence hoje');
    expect(a['2027-02-10']!.texto, 'Faltam R\$ 123,45.');
    expect(a['2027-02-11']!.titulo, 'Roxo venceu ontem');
  });

  test('vence no mês seguinte ao fechamento, na virada do mês', () {
    // Fecha 30, vence 2: a compra de 15/01 fecha em 30/01 e vence em 02/02.
    final f = dados([cartao('k', 'Roxo', fecha: 30, vence: 2)],
        [compra('k', '2027-01-15', 1000)]);
    final a = avisosFatura(f, hoje);
    expect(a.keys.toList()..sort(),
        ['2027-01-29', '2027-01-30', '2027-02-02', '2027-02-03']);
  });

  test('vencimento colado no fechamento não avisa 3 dias antes', () {
    final f = dados([cartao('k', 'Roxo', fecha: 8, vence: 10)],
        [compra('k', '2027-01-15', 1000)]);
    expect(avisosFatura(f, hoje).keys.toList()..sort(),
        ['2027-02-07', '2027-02-10', '2027-02-11']);
  });

  test('zerada, paga ou coberta por crédito não avisa', () {
    expect(avisosFatura(dados([cartao('k', 'Roxo')], []), hoje), isEmpty);

    final paga = dados([cartao('k', 'Roxo')], [compra('k', '2027-01-15', 1000)])
      ..faturas['k|${jan + 1}'] = [const Pagamento('2027-01-15', 1000, 'c')];
    expect(avisosFatura(paga, hoje), isEmpty);

    // Estorno de 50 na fatura de janeiro cobre os 30 de fevereiro.
    final credito = dados([
      cartao('k', 'Roxo')
    ], [
      compra('k', '2027-01-02', 5000, tipo: TipoLancamento.entrada),
      compra('k', '2027-01-15', 3000),
    ]);
    expect(avisosFatura(credito, hoje), isEmpty);
  });

  test('paga em parte avisa só do que falta, inclusive no dia seguinte', () {
    final f = dados([cartao('k', 'Roxo')], [compra('k', '2027-01-02', 10000)])
      ..faturas['k|$jan'] = [const Pagamento('2027-01-10', 4000, 'c')];
    final a = avisosFatura(f, DateTime(2027, 1, 11));
    expect(a['2027-01-11']!.titulo, 'Roxo venceu ontem');
    expect(a['2027-01-11']!.texto, contains('R\$ 60,00'));
  });

  test('junta cartões do mesmo dia e esconde valores', () {
    final f = dados([
      cartao('k', 'Roxo'),
      cartao('z', 'Azul'),
    ], [
      compra('k', '2027-01-15', 1000),
      compra('z', '2027-01-15', 2000),
    ]);
    final v = avisosFatura(f, hoje)['2027-02-10']!;
    expect(v.titulo, '2 avisos de cartão');
    expect(v.texto,
        'Roxo vence hoje. Faltam R\$ 10,00.\nAzul vence hoje. Faltam R\$ 20,00.');
    for (final o in avisosFatura(f, hoje, valores: false).values) {
      expect('${o.titulo} ${o.texto}', isNot(contains(r'R$')));
    }
  });

  test('nada além do prazo', () {
    final f = dados([cartao('k', 'Roxo')], [compra('k', '2027-01-15', 1000)]);
    expect(avisosFatura(f, hoje, dias: 20).keys, ['2027-02-02']);
  });
}
