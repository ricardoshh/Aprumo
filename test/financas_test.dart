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
    expect(x.itensFatura(k, jan + 2).single.detalhe, 'parcela 2 de 3');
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

  test('lançar depressa sugere o que a pessoa mais usa', () {
    final f = base();
    expect(Caixa(f, hoje).origemFrequente(), isNull);
    for (var i = 1; i <= 3; i++) {
      f.lancamentos.add(compra('2027-01-0$i', 1000 + i)..descricao = 'Padaria');
    }
    f.lancamentos.add(Lancamento(
        id: 'x',
        tipo: TipoLancamento.saida,
        descricao: 'Uber',
        valor: 900,
        dia: '2027-01-09',
        contaId: 'c',
        categoria: 'Transporte'));
    final x = Caixa(f, hoje);
    expect(x.origemFrequente()!.cartaoId, 'k');
    expect(x.categoriasFrequentes(), ['Mercado', 'Transporte']);
    expect(x.paraRepetir(4).map((l) => l.descricao), ['Uber', 'Padaria']);
  });

  Lancamento noCartao(TipoLancamento tipo, String dia, int valor) =>
      compra(dia, valor)..tipo = tipo;

  test('antecipar traz as parcelas para a fatura aberta, com desconto', () {
    // 4 parcelas de 3000: janeiro (antes do controle), fevereiro, março, abril.
    final l = compra('2026-12-10', 12000, parcelas: 4);
    final f = base()..lancamentos.add(l);
    final x = Caixa(f, hoje);
    final k = f.cartoes.first;
    expect(x.antecipaveis(l), (2, 6000));
    expect(x.limiteUsado(k), 9000);
    var d = x.dividas().single;
    expect([d.faltam, d.total, d.parcela, d.fim], [3, 9000, 3000, jan + 3]);

    l
      ..antecipa = x.faturaAberta(k)
      ..desconto = 500;
    expect([for (var m = jan; m <= jan + 3; m++) x.totalFatura(k, m)],
        [3000, 8500, 0, 0]);
    expect(x.itensFatura(k, jan + 1).map((i) => i.detalhe),
        containsAll(['parcela 2 de 4', '2 parcelas antecipadas']));
    expect(x.limiteUsado(k), 8500);
    expect(x.antecipaveis(l), (0, 0));
    d = x.dividas().single;
    expect([d.total, d.fim], [8500, jan + 1]);
    expect(x.resumo(jan + 1).saidas, 8500);
    expect(x.resumo(jan + 2).saidas, 0);
  });

  test('estorno maior que a fatura vira crédito na seguinte', () {
    final f = base()
      ..lancamentos.addAll([
        compra('2027-01-10', 10000),
        noCartao(TipoLancamento.entrada, '2027-01-11', 15000),
        compra('2027-02-05', 8000),
      ]);
    final x = Caixa(f, hoje);
    final k = f.cartoes.first;
    expect(x.totalFatura(k, jan + 1), -5000);
    expect(x.abertoFatura(k, jan + 1), 0);
    expect(x.credito(k, jan + 2), 5000);
    expect(x.abertoFatura(k, jan + 2), 3000);
    expect(x.credito(k, jan + 3), 0);
    expect(x.limiteUsado(k), 3000);
    expect(x.resumo(jan + 1).saidas, 0);
    expect(x.resumo(jan + 2).saidas, 3000);
  });

  Fixa aluguel() => Fixa(
      id: 'a',
      entrada: false,
      descricao: 'Aluguel',
      valor: 120000,
      diaDoMes: 20,
      contaId: 'c',
      categoria: 'Moradia',
      inicio: jan);

  test('fixa do mês que vem paga hoje sai do saldo de hoje', () {
    final f = base()..fixas.add(aluguel());
    final x = Caixa(f, hoje);
    x.pagar(x.resumo(jan + 1).movimentos.single, valor: 120000, contaId: 'c');
    expect(f.fixas.single.pagos.keys, [jan + 1]);
    expect(x.saldoAtual, 30000);
    final j = x.resumo(jan);
    expect([j.saidas, j.fim], [240000, -90000]); // janeiro e fevereiro
    final fev = x.resumo(jan + 1);
    expect([fev.anterior, fev.saidas, fev.fim], [-90000, 0, -90000]);
    x.desfazer(j.movimentos.firstWhere((m) => m.feito));
    expect(x.saldoAtual, 150000);
  });

  test('vários meses de uma vez dão o mesmo que um por um', () {
    final f = base()
      ..fixas.add(aluguel()
        ..pagos[jan + 2] = const Pagamento('2027-01-12', 120000, 'c'))
      ..lancamentos.addAll([
        compra('2027-01-10', 30000, parcelas: 5),
        noCartao(TipoLancamento.entrada, '2027-02-10', 9000),
        Lancamento(
            id: 'v',
            tipo: TipoLancamento.saida,
            descricao: 'Atrasada',
            valor: 700,
            dia: '2026-12-20',
            contaId: 'c',
            pago: false),
      ]);
    final x = Caixa(f, hoje);
    List<Object> numeros(ResumoMes r) => [
          r.mes, r.anterior, r.entradas, r.saidas, r.atrasado, r.fim, //
          r.movimentos.length, r.atrasados.length,
        ];
    final l = x.resumos(jan - 2, jan + 10);
    expect(l.length, 13);
    for (final r in l) {
      expect(numeros(r), numeros(x.resumo(r.mes)), reason: nomeDoMes(r.mes));
    }
  });

  test('dívidas juntam empréstimos e compras parceladas', () {
    final f = base()
      ..fixas.addAll([
        aluguel(), // não é dívida
        Fixa(
            id: 'e',
            entrada: false,
            descricao: 'Empréstimo',
            valor: 50000,
            diaDoMes: 10,
            contaId: 'c',
            inicio: jan,
            totalParcelas: 10,
            jaPagas: 6,
            fim: jan + 3,
            pagos: {jan: const Pagamento('2027-01-10', 50000, 'c')}),
      ])
      ..lancamentos.addAll([
        compra('2027-01-10', 30000, parcelas: 3),
        compra('2027-01-11', 5000), // à vista
      ]);
    final l = Caixa(f, hoje).dividas();
    expect([for (final d in l) (d.nome, d.faltam, d.total, d.fim)], [
      ('Empréstimo', 3, 150000, jan + 3),
      ('Compra', 3, 30000, jan + 3),
    ]);
  });

  test('quanto dá para gastar por dia', () {
    final f = base();
    final x = Caixa(f, hoje);
    // Sobram 17 dias, contando hoje: 150000 / 17.
    expect(x.porDia(x.resumo(jan)), 8823);
    f.contas.first.saldoInicial = -90000;
    expect(x.porDia(x.resumo(jan)), 0);
  });

  test('objetivo: quanto guardar por mês', () {
    final f = base();
    final x = Caixa(f, hoje);
    final moto =
        Objetivo(id: 'm', nome: 'Moto', alvo: 120000, guardado: 20000);
    expect(x.porMes(moto), isNull);
    moto.prazo = jan + 4;
    expect(x.porMes(moto), 20000); // 1000,00 em 5 meses
    moto.prazo = jan - 1;
    expect(x.porMes(moto), isNull);
    expect(
        x.porMes(Objetivo(id: 'x', nome: 'X', alvo: 100, prazo: jan + 2)), 34);
    final reserva = Objetivo(
        id: 'r', nome: 'Reserva', alvo: 80000, prazo: jan, contaId: 'p');
    expect(x.guardado(reserva), 50000);
    expect(x.porMes(reserva), 30000);
    f.objetivos.add(reserva);
    expect(x.contaEmUso('p'), isTrue);
  });

  test('limites, objetivos, categorias e nota sobrevivem ao salvar', () {
    final f = base()
      ..limites['Mercado'] = 60000
      ..categorias.add('Moto')
      ..objetivos.add(Objetivo(
          id: 'o', nome: 'Viagem', alvo: 300000, prazo: jan + 6, guardado: 10))
      ..lancamentos.add(compra('2027-01-10', 30000, parcelas: 3)
        ..nota = 'presente'
        ..antecipa = jan + 1
        ..desconto = 100);
    final t = jsonEncode(f.toJson());
    final v = DadosFinanceiros.fromJson(
        Map<String, dynamic>.from(jsonDecode(t) as Map));
    expect(jsonEncode(v.toJson()), t);
    expect(v.limites, {'Mercado': 60000});
    expect(v.categorias, ['Moto']);
    expect(v.objetivos.single.prazo, jan + 6);
    final l = v.lancamentos.single;
    expect([l.nota, l.antecipa, l.desconto], ['presente', jan + 1, 100]);
  });

  test('renomear e apagar categoria mexe em tudo o que a usa', () {
    final f = base()
      ..categorias.addAll(['Moto', 'Cursos'])
      ..limites.addAll({'Moto': 30000, 'Mercado': 50000})
      ..fixas.add(aluguel()..categoria = 'Moto')
      ..lancamentos.addAll([
        compra('2027-01-10', 1000)..categoria = 'Moto',
        compra('2027-01-11', 2000), // Mercado
      ]);
    expect(f.usosDaCategoria('Moto'), 2);
    f.renomearCategoria('Moto', 'Transporte próprio');
    expect(f.categorias, ['Transporte próprio', 'Cursos']);
    expect(f.limites, {'Mercado': 50000, 'Transporte próprio': 30000});
    expect(f.lancamentos.map((l) => l.categoria),
        ['Transporte próprio', 'Mercado']);
    expect(f.fixas.single.categoria, 'Transporte próprio');
    expect(f.usosDaCategoria('Moto'), 0);

    f.apagarCategoria('Transporte próprio');
    expect(f.categorias, ['Cursos']);
    expect(f.limites, {'Mercado': 50000});
    expect(f.lancamentos.map((l) => l.categoria), ['Outros', 'Mercado']);
    expect(f.fixas.single.categoria, 'Outros');
  });

  test('objetivo sem conta: só anotar não mexe no saldo', () {
    final o = Objetivo(id: 'o', nome: 'Moto', alvo: 100000, guardado: 20000);
    final x = Caixa(base()..objetivos.add(o), hoje);
    x.moverObjetivo(o, 5000, null, id: '1');
    expect([x.guardado(o), x.saldoAtual], [25000, 150000]);
    x.moverObjetivo(o, 10000, null, id: '2', retirar: true);
    expect([x.guardado(o), x.saldoAtual], [15000, 150000]);
    expect(x.f.lancamentos, isEmpty);
  });

  test('objetivo tirando de uma conta: o saldo cai e não é gasto', () {
    final o = Objetivo(id: 'o', nome: 'Moto', alvo: 100000, guardado: 20000);
    final f = base()..objetivos.add(o);
    final x = Caixa(f, hoje);
    final c = f.contas.first;
    x.moverObjetivo(o, 30000, 'c', id: '1');
    expect([x.saldoConta(c), x.guardado(o)], [70000, 50000]);
    expect(x.gastosPorCategoria(jan), isEmpty);
    expect(x.gastos(jan), isEmpty);
    expect(x.resumo(jan).fim, 120000);
    x.moverObjetivo(o, 10000, 'c', id: '2', retirar: true);
    expect([x.saldoConta(c), x.guardado(o)], [80000, 40000]);
    expect(f.lancamentos.map((l) => l.tipo),
        [TipoLancamento.saida, TipoLancamento.entrada]);
    expect(o.guardado, 20000); // o valor inicial não muda

    final t = jsonEncode(f.toJson());
    final v = DadosFinanceiros.fromJson(
        Map<String, dynamic>.from(jsonDecode(t) as Map));
    expect(v.lancamentos.map((l) => l.objetivoId), ['o', 'o']);
    expect(Caixa(v, hoje).guardado(v.objetivos.single), 40000);
  });

  test('objetivo com conta vinculada vira transferência', () {
    final o = Objetivo(id: 'o', nome: 'Reserva', alvo: 100000, contaId: 'p');
    final f = base()..objetivos.add(o);
    final x = Caixa(f, hoje);
    final [c, p] = f.contas;
    x.moverObjetivo(o, 10000, 'c', id: '1');
    expect([x.saldoConta(c), x.saldoConta(p), x.guardado(o)],
        [90000, 60000, 60000]);
    x.moverObjetivo(o, 5000, 'c', id: '2', retirar: true);
    expect([x.saldoConta(c), x.saldoConta(p), x.guardado(o)],
        [95000, 55000, 55000]);
    expect(x.saldoAtual, 150000);
    expect(f.lancamentos.every((l) => l.tipo == TipoLancamento.transferencia),
        isTrue);
    final r = x.resumo(jan);
    expect([r.entradas, r.saidas], [0, 0]);
    expect(x.gastos(jan), isEmpty);
  });

  test('item conferido vale só para a fatura dele', () {
    final f = base()..lancamentos.add(compra('2027-01-10', 9000, parcelas: 3));
    final x = Caixa(f, hoje);
    final k = f.cartoes.first;
    final chaves = [
      for (var m = jan + 1; m <= jan + 3; m++)
        x.itensFatura(k, m).single.chave(m),
    ];
    expect(chaves.toSet().length, 3);
    f.conferidos.add(chaves.first);
    final t = jsonEncode(f.toJson());
    final v = DadosFinanceiros.fromJson(
        Map<String, dynamic>.from(jsonDecode(t) as Map));
    expect(v.conferidos, {chaves.first});
    final w = Caixa(v, hoje);
    expect(v.conferidos.contains(w.itensFatura(k, jan + 1).single.chave(jan + 1)),
        isTrue);
    expect(v.conferidos.contains(w.itensFatura(k, jan + 2).single.chave(jan + 2)),
        isFalse);
  });

  test('compra em andamento: nada antes da parcela atual', () {
    // Hoje 15/01 (fecha 3): a fatura aberta é a de fevereiro. 3ª de 12.
    final l = compra('2027-01-15', 32400, parcelas: 12)..primeira = 3;
    final f = base()..lancamentos.add(l);
    final k = f.cartoes.first;
    final x = Caixa(f, hoje);
    for (var m = jan - 6; m <= jan; m++) {
      expect(x.itensFatura(k, m), isEmpty, reason: nomeDoMes(m));
    }
    final i = x.itensFatura(k, jan + 1).single;
    expect([i.valor, i.detalhe], [2700, 'parcela 3 de 12']);
    expect(x.itensFatura(k, jan + 10).single.detalhe, 'parcela 12 de 12');
    expect(x.itensFatura(k, jan + 11), isEmpty);
    expect([l.restante, x.limiteUsado(k)], [27000, 27000]);
    final d = x.dividas().single;
    expect([d.faltam, d.total, d.fim], [10, 27000, jan + 10]);
    expect(x.antecipaveis(l), (9, 24300));
    final v = Lancamento.fromJson(
        jsonDecode(jsonEncode(l.toJson())) as Map<String, dynamic>);
    expect(v.primeira, 3);
  });

  test('compra lançada com data antiga pode perder as parcelas passadas', () {
    final l = compra('2026-11-15', 32400, parcelas: 12);
    final f = base()..lancamentos.add(l);
    final k = f.cartoes.first..desde = jan - 1;
    final x = Caixa(f, hoje);
    expect(x.itensFatura(k, jan).single.detalhe, 'parcela 2 de 12');
    expect(x.parcelasPassadas(l), 2);
    x.esquecerPassadas(l);
    expect(x.itensFatura(k, jan), isEmpty);
    expect(x.itensFatura(k, jan - 1), isEmpty);
    expect(x.itensFatura(k, jan + 1).single.detalhe, 'parcela 3 de 12');
    expect(x.parcelasPassadas(l), 0);

    // Fatura já paga no meio: não mexe no que foi pago.
    final p = compra('2026-11-15', 1200, parcelas: 12);
    f.lancamentos.add(p);
    f.faturas['k|$jan'] = [const Pagamento('2027-01-10', 100, 'c')];
    expect(x.parcelasPassadas(p), 0);
  });

  test('lançar numa fatura aberta na tela cai sempre nela', () {
    final k = base().cartoes.first; // fecha 3, vence 10
    // Em 15/02, abrindo a fatura que venceu em novembro: de 03/10 a 02/11.
    expect(k.diaNaFatura(jan - 2, DateTime(2027, 2, 15)),
        DateTime(2026, 10, 15));
    expect(k.diaNaFatura(jan + 2, DateTime(2027, 2, 15)),
        DateTime(2027, 2, 15));
    for (final (fecha, vence) in [(3, 10), (25, 5), (31, 8), (1, 31)]) {
      final c = Cartao(
          id: 'q', nome: 'Q', limite: 0, fecha: fecha, vence: vence,
          contaId: 'c', desde: jan);
      for (var f = jan - 14; f <= jan + 14; f++) {
        for (var d = 1; d <= 31; d++) {
          expect(c.faturaDe(c.diaNaFatura(f, DateTime(2027, 1, d))), f,
              reason: 'fecha $fecha, vence $vence, hoje $d');
        }
      }
    }
  });

  group('mês que fecha negativo', () {
    // Banco com 100, entra 1000 e sai 1300 todo mês, a partir de janeiro.
    DadosFinanceiros apertado() => DadosFinanceiros(contas: [
          Conta(id: 'c', nome: 'Banco', saldoInicial: 10000),
        ], fixas: [
          Fixa(
              id: 's', entrada: true, descricao: 'Salário', valor: 100000,
              diaDoMes: 20, contaId: 'c', inicio: jan),
          Fixa(
              id: 'a', entrada: false, descricao: 'Contas', valor: 130000,
              diaDoMes: 25, contaId: 'c', inicio: jan),
        ]);

    test('se não pagar acumula; se pagar, o mês seguinte começa do zero', () {
      final x = Caixa(apertado(), hoje);
      expect([for (final r in x.resumos(jan, jan + 2)) r.fim],
          [-20000, -50000, -80000]);
      final q = x.resumosSePagar(jan, jan + 2);
      expect([for (final r in q) r.fim], [-20000, -30000, -30000]);
      expect([for (final r in q) r.coberto], [0, 20000, 30000]);
      expect(q[1].anterior, -20000);
      expect(x.temNegativo(jan), isFalse);
      expect(x.temNegativo(jan + 1), isTrue);
      // Pedir só um mês dá o mesmo que pedir a fila toda.
      expect(x.resumosSePagar(jan + 2, jan + 2).single.fim, -30000);
    });

    test('sem negativo as duas visões são iguais', () {
      final x = Caixa(base(), hoje);
      expect([for (final r in x.resumosSePagar(jan - 2, jan + 5)) r.fim],
          [for (final r in x.resumos(jan - 2, jan + 5)) r.fim]);
      expect(x.temNegativo(jan + 5), isFalse);
    });

    test('registrar o pagamento zera o começo do mês e guarda a parte', () {
      final f = apertado();
      // Agora é fevereiro, com janeiro todo pago: fechou em -200.
      for (final x in f.fixas) {
        x.pagos[jan] = Pagamento('2027-01-2${x.entrada ? 0 : 5}', x.valor, 'c');
      }
      final fev = Caixa(f, DateTime(2027, 2, 10));
      expect(fev.resumo(jan + 1).anterior, -20000);
      fev.cobrirNegativo(jan + 1, 15000, 'c', 'p1');
      expect(fev.resumo(jan + 1).anterior, -5000);
      fev.cobrirNegativo(jan + 1, 5000, 'c', 'p2');
      expect([fev.resumo(jan).fim, fev.resumo(jan + 1).anterior], [0, 0]);
      expect(fev.saldoAtual, 0);
      expect(f.lancamentos.first.dia, '2027-01-31');
      // Meses passados não mudam com a visão.
      expect(fev.resumosSePagar(jan, jan).single.fim, 0);
    });

    test('a visão escolhida sobrevive ao arquivo', () {
      final f = DadosFinanceiros(sePagar: true);
      final v = DadosFinanceiros.fromJson(
          jsonDecode(jsonEncode(f.toJson())) as Map<String, dynamic>);
      expect(v.sePagar, isTrue);
    });
  });
}
