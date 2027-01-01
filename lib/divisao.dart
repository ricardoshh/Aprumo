import 'dart:math' as math;

import 'financas.dart';
import 'modelos.dart';

/// A parte de uma pessoa num gasto, num mês.
class ItemDevido {
  final int mes;
  final int valor;
  final ItemFatura item;
  const ItemDevido(this.mes, this.valor, this.item);
}

/// A conta de uma pessoa comigo. O que ela paga cobre primeiro o mais antigo.
class ContaPessoa {
  final String nome;
  final int mesAtual;

  /// Do mais antigo para o mais novo, inclusive meses futuros.
  final List<ItemDevido> itens;
  final List<Lancamento> recebimentos;
  const ContaPessoa(this.nome, this.mesAtual, this.itens, this.recebimentos);

  int get total => itens.fold(0, (a, i) => a + i.valor);
  int get recebido => recebimentos.fold(0, (a, l) => a + l.valor);

  /// Falta pagar, somando tudo até o fim de [mes].
  int ate(int mes) => math.max(
      0,
      itens.where((i) => i.mes <= mes).fold<int>(0, (a, i) => a + i.valor) -
          recebido);

  /// Já venceu ou vence neste mês.
  int get agora => ate(mesAtual);

  /// Só o que é deste mês, sem o atrasado.
  int get desteMes => agora - ate(mesAtual - 1);

  /// Tudo, com as parcelas que ainda vêm.
  int get falta => math.max(0, total - recebido);

  /// Pagou mais do que devia: uma compra foi apagada ou diminuiu depois.
  int get aMais => math.max(0, recebido - total);

  /// O que falta de cada item.
  List<(ItemDevido, int)> get abertos {
    var pago = recebido;
    final out = <(ItemDevido, int)>[];
    for (final i in itens) {
      final cobre = math.min(pago, i.valor);
      pago -= cobre;
      if (i.valor > cobre) out.add((i, i.valor - cobre));
    }
    return out;
  }

  /// Texto pronto para mandar por mensagem.
  String get mensagem {
    String linha((ItemDevido, int) a) {
      final d = a.$1.item.dia.split('-');
      final det = a.$1.item.detalhe;
      return '- ${a.$1.item.descricao} (${d[2]}/${d[1]}'
          '${det.isEmpty ? '' : ', $det'}): ${reais(a.$2)}';
    }

    final l = abertos;
    final ja = l.where((a) => a.$1.mes <= mesAtual).toList();
    final depois = falta - agora;
    return [
      if (ja.isEmpty)
        '$nome, você não deve nada até este mês.'
      else ...[
        '$nome, sua parte até ${nomeDoMes(mesAtual).toLowerCase()}: '
            '${reais(agora)}',
        ...ja.map(linha),
      ],
      if (depois > 0) 'Ainda faltam ${reais(depois)} nos próximos meses.',
    ].join('\n');
  }
}

extension Divisao on Caixa {
  /// Quem tem alguma conta comigo. Quem deve mais agora vem primeiro.
  List<ContaPessoa> pessoas() {
    final itens = <String, List<ItemDevido>>{};
    final pagos = <String, List<Lancamento>>{};
    final k = chaveDia(hoje);
    for (final l in f.lancamentos) {
      for (final (mes, i) in cobrancas(l)) {
        i.deOutros.forEach((nome, v) {
          if (v > 0) itens.putIfAbsent(nome, () => []).add(ItemDevido(mes, v, i));
        });
      }
      if (l.pessoa != null &&
          l.tipo == TipoLancamento.entrada &&
          l.contaId != null &&
          l.pago &&
          l.dia.compareTo(k) <= 0) {
        pagos.putIfAbsent(l.pessoa!, () => []).add(l);
      }
    }
    return [
      for (final n in {...itens.keys, ...pagos.keys})
        ContaPessoa(
            n,
            mesAtual,
            (itens[n] ?? [])
              ..sort((a, b) => a.mes != b.mes
                  ? a.mes.compareTo(b.mes)
                  : a.item.dia.compareTo(b.item.dia)),
            (pagos[n] ?? [])..sort((a, b) => b.dia.compareTo(a.dia))),
    ]..sort((a, b) => a.agora != b.agora
        ? b.agora.compareTo(a.agora)
        : a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));
  }

  /// Quanto têm a me pagar até o fim de [mes].
  int aReceberAte(int mes) => pessoas().fold(0, (a, p) => a + p.ate(mes));

  /// Nomes já usados, do mais frequente para o menos.
  List<String> nomesUsados() {
    final n = <String, int>{};
    for (final l in f.lancamentos) {
      for (final p in [...l.partes.keys, if (l.pessoa != null) l.pessoa!]) {
        n[p] = (n[p] ?? 0) + 1;
      }
    }
    return n.keys.toList()..sort((a, b) => n[b]!.compareTo(n[a]!));
  }

  /// A pessoa me pagou: entra na conta.
  void receber(String pessoa, int valor, String contaId, String dia, String id) =>
      f.lancamentos.add(Lancamento(
          id: id,
          tipo: TipoLancamento.entrada,
          descricao: '$pessoa pagou',
          valor: valor,
          dia: dia,
          categoria: 'Reembolso',
          contaId: contaId,
          pessoa: pessoa));
}
