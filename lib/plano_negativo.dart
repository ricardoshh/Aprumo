import 'dart:math' as math;

import 'financas.dart';

/// Não diminuem gastando menos no dia a dia, ou não devem ser cortadas.
const categoriasSemCorte = {
  'Saúde',
  'Moradia',
  'Contas da casa',
  'Empréstimos',
  'Educação',
  'Assinaturas',
  'Salário',
  'Renda extra',
  'Cartão',
  'Objetivos',
  'Cobertura',
  'Reembolso',
};

/// Parte do gasto que dá para cortar sem ser irreal. O resto fica em 30%.
const _tetos = {
  'Mercado': 15,
  'Pets': 15,
  'Transporte': 20,
  'Comida fora': 50,
  'Lazer': 50,
  'Roupas': 50,
};

/// Um caminho para o saldo previsto voltar a ficar acima de zero. Os cortes
/// começam no mês que vem.
class PlanoNegativo {
  static const horizonte = 24;
  final Caixa x;

  /// Soma a média do gasto do dia a dia, que a previsão não conhece.
  final bool diaADia;
  PlanoNegativo(this.x, {this.diaADia = true});

  int get inicio => x.mesAtual;

  late final Set<String> _somam = {
    for (final c in x.f.contas)
      if (c.soma) c.id,
  };

  late final List<int> _previsto = [
    for (final r in x.resumos(inicio, inicio + horizonte)) r.fim,
  ];

  /// Gasto variável por mês e categoria: sem fixas nem parcelas.
  late final Map<int, Map<String, int>> _variavel = () {
    final out = <int, Map<String, int>>{};
    for (final l in x.f.lancamentos) {
      if (l.objetivoId != null || l.parcelas > 1) continue;
      final c = x.cartao(l.cartaoId);
      final int mes;
      final int valor;
      if (c != null) {
        mes = c.faturaInicial(l);
        if (mes < c.desde || !_somam.contains(c.contaId)) continue;
        valor = l.tipo == TipoLancamento.entrada ? -l.valor : l.minhaParte;
      } else {
        if (l.tipo != TipoLancamento.saida || !_somam.contains(l.contaId)) {
          continue;
        }
        mes = mesDaChave(l.dia);
        valor = l.minhaParte;
      }
      final m = out.putIfAbsent(mes, () => {});
      m[l.categoria] = (m[l.categoria] ?? 0) + valor;
    }
    return out;
  }();

  int _gastou(int mes, String categoria) =>
      math.max(0, _variavel[mes]?[categoria] ?? 0);

  /// Meses usados na média: até 3 fechados, ou só o atual.
  late final List<int> mesesDaMedia = () {
    final l = [
      for (var m = inicio - 3; m < inicio; m++)
        if ((_variavel[m] ?? const {}).values.any((v) => v > 0)) m,
    ];
    return l.isEmpty ? [inicio] : l;
  }();

  /// Gasto médio por mês em cada categoria, do maior para o menor.
  late final Map<String, int> medias = () {
    final nomes = {for (final m in mesesDaMedia) ...?_variavel[m]?.keys};
    final l = [
      for (final c in nomes)
        (
          c,
          mesesDaMedia.fold<int>(0, (a, m) => a + _gastou(m, c)) ~/
              mesesDaMedia.length
        ),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    return {
      for (final (c, v) in l)
        if (v > 0) c: v,
    };
  }();

  int get gastoMedio => medias.values.fold(0, (a, v) => a + v);

  /// Categorias em que gastar menos ajuda, com a média de cada uma.
  Map<String, int> get cortaveis => {
        for (final e in medias.entries)
          if (!categoriasSemCorte.contains(e.key)) e.key: e.value,
      };

  int teto(String categoria) =>
      (medias[categoria] ?? 0) * (_tetos[categoria] ?? 30) ~/ 100;

  /// O que ainda deve ser gasto no mês além do que já está lançado nele.
  int _porVir(int mes, String categoria) =>
      math.max(0, (medias[categoria] ?? 0) - _gastou(mes, categoria));

  /// Assinaturas que continuam no mês que vem.
  late final List<Fixa> assinaturas = [
    for (final a in x.f.fixas)
      if (!a.entrada &&
          a.categoria == 'Assinaturas' &&
          a.totalParcelas == 0 &&
          a.valeEm(inicio + 1) &&
          _somam.contains(x.cartao(a.cartaoId)?.contaId ?? a.contaId))
        a,
  ];

  /// Quanto cancelar [a] no mês que vem alivia em [mes]. No cartão, o efeito
  /// só chega na fatura.
  int _alivio(Fixa a, int mes) {
    final c = x.cartao(a.cartaoId);
    for (var m = math.max(inicio + 1, mes - 2); m <= mes; m++) {
      final sai = c == null ? m : c.faturaDe(diaNoMes(m, a.diaDoMes));
      if (sai == mes && a.valeEm(m)) return a.valor;
    }
    return 0;
  }

  /// Saldo no fim de cada mês, do atual em diante.
  List<int> projecao(
      {Map<String, int> cortes = const {}, Set<String> canceladas = const {}}) {
    var soma = 0;
    return [
      for (var i = 0; i <= horizonte; i++)
        _previsto[i] +
            (soma += _variacao(inicio + i, cortes, canceladas)),
    ];
  }

  int _variacao(int mes, Map<String, int> cortes, Set<String> canceladas) {
    var v = 0;
    if (diaADia) {
      for (final c in medias.keys) {
        v -= _porVir(mes, c);
      }
    }
    if (mes == inicio) return v;
    for (final e in cortes.entries) {
      // O que já está lançado no mês não dá mais para cortar.
      v += diaADia ? math.min(e.value, _porVir(mes, e.key)) : e.value;
    }
    for (final a in assinaturas) {
      if (canceladas.contains(a.id)) v += _alivio(a, mes);
    }
    return v;
  }

  /// Primeiro mês negativo nos próximos 12. Null se não há.
  int? get primeiroNegativo {
    final i = projecao().take(13).toList().indexWhere((v) => v < 0);
    return i < 0 ? null : inicio + i;
  }

  /// Mês com o menor saldo nos próximos 12, e o saldo.
  (int, int) get pior {
    final l = projecao().take(13).toList();
    final v = l.reduce(math.min);
    return (inicio + l.indexOf(v), v);
  }

  /// Quanto precisa sobrar a mais por mês para o saldo de daqui a [meses]
  /// não ser negativo.
  int porMes(int meses) => (math.max(0, -projecao()[meses]) / meses).ceil();

  /// A partir de que mês o saldo não fica mais negativo. Null se ainda está
  /// negativo no fim do [horizonte].
  int? voltaAoAzul(List<int> saldos) {
    final i = saldos.lastIndexWhere((v) => v < 0);
    return i == saldos.length - 1 ? null : inicio + i + 1;
  }

  /// Divide [valor] entre as categorias, proporcional ao gasto. Quem chega no
  /// teto passa o resto para as outras. Em reais inteiros.
  Map<String, int> sugerir(int valor) {
    final media = cortaveis;
    final out = {for (final c in media.keys) c: 0.0};
    var resto = valor.toDouble();
    final livres = {
      for (final c in media.keys)
        if (teto(c) > 0) c,
    };
    while (resto > 0.5 && livres.isNotEmpty) {
      final base = livres.fold<int>(0, (a, c) => a + media[c]!);
      var usado = 0.0;
      for (final c in livres.toList()) {
        final quer = out[c]! + resto * media[c]! / base;
        final novo = math.min(quer, teto(c).toDouble());
        usado += novo - out[c]!;
        out[c] = novo;
        if (quer >= teto(c)) livres.remove(c);
      }
      resto -= usado;
    }
    return {
      for (final e in out.entries)
        e.key: math.min((e.value / 100 - 1e-6).ceil() * 100, teto(e.key)),
    };
  }

  /// Limite por mês que corresponde ao corte. Soma fixas e parcelas da mesma
  /// categoria, porque o limite conta tudo.
  Map<String, int> limites(Map<String, int> cortes) {
    final presos = <String, int>{};
    for (final i in x.gastos(inicio + 1)) {
      if (i.fixa == null && (i.lancamento?.parcelas ?? 1) < 2) continue;
      presos[i.categoria] = (presos[i.categoria] ?? 0) + i.valor;
    }
    return {
      for (final e in cortes.entries)
        if (e.value > 0)
          e.key: math.max(
              100, (medias[e.key] ?? 0) - e.value + (presos[e.key] ?? 0)),
    };
  }
}
