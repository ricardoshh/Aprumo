import 'dart:convert';
import 'dart:math' as math;

import 'financas.dart';
import 'modelos.dart';

class MesSimulado {
  final int mes;
  final int antes;
  final int depois;
  const MesSimulado(this.mes, this.antes, this.depois);

  /// Ficaria no azul sem a compra e fica no vermelho com ela.
  bool get virouNegativo => antes >= 0 && depois < 0;
}

/// Como os próximos meses ficam com uma compra, sem gravar nada.
class Simulacao {
  final int vezes;
  final List<MesSimulado> meses;

  /// Livre no cartão antes e depois. Null se não é no cartão.
  final int? livreAntes;
  final int? livreDepois;

  /// Outras quantidades de vezes que não deixam nenhum mês negativo por causa
  /// da compra, da menor para a maior.
  final List<int> alternativas;

  /// A mesma compra em uma vez só. Null se ela já é à vista.
  final List<MesSimulado>? aVista;
  const Simulacao._(this.vezes, this.meses, this.livreAntes, this.livreDepois,
      this.alternativas, this.aVista);

  static const _opcoes = [2, 3, 4, 5, 6, 8, 10, 12, 18, 24];

  Iterable<MesSimulado> get negativos => meses.where((m) => m.virouNegativo);

  /// Já fecharia negativo mesmo sem a compra.
  bool get jaNegativo => meses.any((m) => m.antes < 0);

  MesSimulado get pior =>
      meses.reduce((a, b) => b.depois < a.depois ? b : a);

  /// [valor] é o da compra toda. Na conta, é sempre à vista.
  factory Simulacao(DadosFinanceiros f, DateTime hoje, int valor, int vezes,
      {String? contaId, String? cartaoId}) {
    final copia = DadosFinanceiros.fromJson(
        jsonDecode(jsonEncode(f.toJson())) as Map<String, dynamic>);
    final x = Caixa(copia, hoje);
    final c = x.cartao(cartaoId);
    final n = c == null ? 1 : vezes;
    // Mês da última parcela; no mínimo meio ano, porque o saldo acumula.
    int fim(int n) => math.max(x.mesAtual + 5,
        c == null ? x.mesAtual : c.faturaDe(hoje) + n - 1);

    final antes = x.visao(
        x.mesAtual, fim(c == null ? 1 : math.max(n, _opcoes.last)));
    final livreAntes = c == null ? null : c.limite - x.limiteUsado(c);
    final compra = Lancamento(
        id: 'simulacao',
        tipo: TipoLancamento.saida,
        descricao: 'Simulação',
        valor: valor,
        dia: chaveDia(hoje),
        contaId: c == null ? contaId : null,
        cartaoId: c?.id,
        parcelas: n);
    copia.lancamentos.add(compra);
    List<MesSimulado> com(int n) {
      compra.parcelas = n;
      final l = x.visao(x.mesAtual, fim(n));
      return [
        for (final (i, r) in l.indexed)
          MesSimulado(r.mes, antes[i].fim, r.fim),
      ];
    }

    final outras = [
      if (c != null)
        for (final o in _opcoes)
          if (o != n && !com(o).any((m) => m.virouNegativo)) o,
    ];
    final aVista = n > 1 ? com(1) : null;
    final meses = com(n);
    return Simulacao._(n, meses, livreAntes,
        c == null ? null : c.limite - x.limiteUsado(c), outras, aVista);
  }
}

/// Compra que já estava sendo paga quando a pessoa começou a usar o app.
class CompraEmAndamento {
  final String nome;
  final int parcela;
  final int atual;
  final int total;
  final String categoria;
  const CompraEmAndamento(
      this.nome, this.parcela, this.atual, this.total, this.categoria);

  /// Da parcela atual até a última.
  int get falta => parcela * (total - atual + 1);

  /// A parcela atual cai na fatura aberta; as anteriores não entram.
  Lancamento lancamento(String id, String cartaoId, DateTime hoje) =>
      Lancamento(
          id: id,
          tipo: TipoLancamento.saida,
          descricao: nome,
          valor: parcela * total,
          dia: chaveDia(hoje),
          categoria: categoria,
          cartaoId: cartaoId,
          parcelas: total,
          primeira: atual);
}
