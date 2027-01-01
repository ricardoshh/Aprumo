import 'dart:math' as math;

import 'modelos.dart';

// Finanças. Todo valor é em centavos (int), para não perder 1 centavo.
// Mês é um índice: ano * 12 + (mês - 1).

int mesDe(DateTime d) => d.year * 12 + d.month - 1;
int mesDaChave(String dia) => mesDe(DateTime.parse(dia));
DateTime inicioDoMes(int m) => DateTime(m ~/ 12, m % 12 + 1);

/// Dia 31 num mês de 30 vira dia 30.
DateTime diaNoMes(int m, int dia) {
  final fim = DateTime(m ~/ 12, m % 12 + 2, 0).day;
  return DateTime(m ~/ 12, m % 12 + 1, math.min(dia, fim));
}

const nomesMes = [
  'Janeiro',
  'Fevereiro',
  'Março',
  'Abril',
  'Maio',
  'Junho',
  'Julho',
  'Agosto',
  'Setembro',
  'Outubro',
  'Novembro',
  'Dezembro',
];
String nomeDoMes(int m) => '${nomesMes[m % 12]} de ${m ~/ 12}';
String mesCurto(int m) => nomesMes[m % 12].substring(0, 3);

/// 123456 -> "R$ 1.234,56"
String reais(int centavos) {
  final v = centavos.abs();
  final inteiro = (v ~/ 100).toString().replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}.');
  return '${centavos < 0 ? '-' : ''}R\$ $inteiro,'
      '${(v % 100).toString().padLeft(2, '0')}';
}

/// Lê "1.234,56", "1234.56", "1.234" e "50". Null se não for número.
int? lerReais(String texto) {
  var t = texto.replaceAll(RegExp(r'[R$\s]'), '');
  if (t.isEmpty) return null;
  if (t.contains(',')) {
    t = t.replaceAll('.', '').replaceAll(',', '.');
  } else if (RegExp(r'^-?\d{1,3}(\.\d{3})+$').hasMatch(t)) {
    t = t.replaceAll('.', '');
  }
  final v = double.tryParse(t);
  return v == null || !v.isFinite ? null : (v * 100).round();
}

class Conta {
  final String id;
  String nome;

  /// 'corrente', 'poupanca', 'dinheiro' ou 'investimento'.
  String tipo;
  int saldoInicial;

  /// Entra no saldo geral e na previsão.
  bool soma;
  Conta(
      {required this.id,
      required this.nome,
      this.tipo = 'corrente',
      this.saldoInicial = 0,
      this.soma = true});

  Map<String, dynamic> toJson() => {
        'id': id,
        'n': nome,
        't': tipo,
        'ini': saldoInicial,
        'soma': soma,
      };
  factory Conta.fromJson(Map<String, dynamic> j) => Conta(
        id: j['id'] as String,
        nome: j['n'] as String,
        tipo: j['t'] as String,
        saldoInicial: (j['ini'] as num).toInt(),
        soma: j['soma'] as bool,
      );
}

class Cartao {
  final String id;
  String nome;
  int limite;

  /// Compras a partir deste dia caem na fatura seguinte.
  int fecha;
  int vence;
  String contaId;

  /// Primeira fatura controlada pelo app (mês do vencimento). As anteriores
  /// são consideradas quitadas.
  int desde;
  Cartao(
      {required this.id,
      required this.nome,
      required this.limite,
      required this.fecha,
      required this.vence,
      required this.contaId,
      required this.desde});

  /// Mês de vencimento da fatura em que cai uma compra.
  int faturaDe(DateTime compra) {
    final m = mesDe(compra);
    final fechamento = compra.day >= diaNoMes(m, fecha).day ? m + 1 : m;
    return vence > fecha ? fechamento : fechamento + 1;
  }

  DateTime venceEm(int fatura) => diaNoMes(fatura, vence);
  DateTime fechaEm(int fatura) =>
      diaNoMes(vence > fecha ? fatura : fatura - 1, fecha);

  Map<String, dynamic> toJson() => {
        'id': id,
        'n': nome,
        'lim': limite,
        'fecha': fecha,
        'vence': vence,
        'conta': contaId,
        'desde': desde,
      };
  factory Cartao.fromJson(Map<String, dynamic> j) => Cartao(
        id: j['id'] as String,
        nome: j['n'] as String,
        limite: (j['lim'] as num).toInt(),
        fecha: (j['fecha'] as num).toInt(),
        vence: (j['vence'] as num).toInt(),
        contaId: j['conta'] as String,
        desde: (j['desde'] as num).toInt(),
      );
}

enum TipoLancamento { saida, entrada, transferencia }

class Lancamento {
  final String id;
  TipoLancamento tipo;
  String descricao;

  /// Valor total, sempre positivo. Parcelado, é a soma das parcelas.
  int valor;
  String dia;
  String categoria;

  /// Um dos dois: conta ou cartão.
  String? contaId;
  String? cartaoId;
  String? destinoId;
  int parcelas;

  /// Já saiu ou entrou na conta. No cartão quem paga é a fatura.
  bool pago;
  Lancamento(
      {required this.id,
      required this.tipo,
      required this.descricao,
      required this.valor,
      required this.dia,
      this.categoria = 'Outros',
      this.contaId,
      this.cartaoId,
      this.destinoId,
      this.parcelas = 1,
      this.pago = true});

  /// Parcela k (a partir de 0). Os centavos que sobram vão na primeira.
  int parcela(int k) =>
      valor ~/ parcelas + (k == 0 ? valor % parcelas : 0);

  Map<String, dynamic> toJson() => {
        'id': id,
        'tipo': tipo.name,
        'd': descricao,
        'v': valor,
        'dia': dia,
        'cat': categoria,
        'conta': contaId,
        'cartao': cartaoId,
        'dest': destinoId,
        'parc': parcelas,
        'pago': pago,
      };
  factory Lancamento.fromJson(Map<String, dynamic> j) => Lancamento(
        id: j['id'] as String,
        tipo: TipoLancamento.values.byName(j['tipo'] as String),
        descricao: j['d'] as String,
        valor: (j['v'] as num).toInt(),
        dia: j['dia'] as String,
        categoria: j['cat'] as String,
        contaId: j['conta'] as String?,
        cartaoId: j['cartao'] as String?,
        destinoId: j['dest'] as String?,
        parcelas: (j['parc'] as num).toInt(),
        pago: j['pago'] as bool,
      );
}

/// Pagamento de uma fixa num mês, ou de uma fatura.
class Pagamento {
  final String dia;
  final int valor;
  final String contaId;
  const Pagamento(this.dia, this.valor, this.contaId);

  Map<String, dynamic> toJson() => {'dia': dia, 'v': valor, 'conta': contaId};
  factory Pagamento.fromJson(Map<String, dynamic> j) => Pagamento(
      j['dia'] as String, (j['v'] as num).toInt(), j['conta'] as String);
}

/// Algo que se repete todo mês: salário, aluguel, assinatura, empréstimo.
class Fixa {
  final String id;
  bool entrada;
  String descricao;
  int valor;
  int diaDoMes;
  String categoria;
  String? contaId;
  String? cartaoId;
  int inicio;

  /// Último mês, ou null se não tem fim.
  int? fim;

  /// Empréstimo ou financiamento: total de parcelas e quantas já tinham sido
  /// pagas antes do primeiro mês controlado. Zero = não é parcelado.
  int totalParcelas;
  int jaPagas;

  Map<int, Pagamento> pagos;
  Set<int> pulados;
  Fixa(
      {required this.id,
      required this.entrada,
      required this.descricao,
      required this.valor,
      required this.diaDoMes,
      this.categoria = 'Outros',
      this.contaId,
      this.cartaoId,
      required this.inicio,
      this.fim,
      this.totalParcelas = 0,
      this.jaPagas = 0,
      Map<int, Pagamento>? pagos,
      Set<int>? pulados})
      : pagos = pagos ?? {},
        pulados = pulados ?? {};

  bool valeEm(int m) =>
      m >= inicio && (fim == null || m <= fim!) && !pulados.contains(m);

  /// "5 de 48"
  String detalhe(int m) =>
      totalParcelas > 0 ? '${jaPagas + m - inicio + 1} de $totalParcelas' : '';

  Map<String, dynamic> toJson() => {
        'id': id,
        'ent': entrada,
        'd': descricao,
        'v': valor,
        'dia': diaDoMes,
        'cat': categoria,
        'conta': contaId,
        'cartao': cartaoId,
        'ini': inicio,
        'fim': fim,
        'tot': totalParcelas,
        'ja': jaPagas,
        'pagos': pagos.map((k, v) => MapEntry('$k', v.toJson())),
        'pula': pulados.toList(),
      };
  factory Fixa.fromJson(Map<String, dynamic> j) => Fixa(
        id: j['id'] as String,
        entrada: j['ent'] as bool,
        descricao: j['d'] as String,
        valor: (j['v'] as num).toInt(),
        diaDoMes: (j['dia'] as num).toInt(),
        categoria: j['cat'] as String,
        contaId: j['conta'] as String?,
        cartaoId: j['cartao'] as String?,
        inicio: (j['ini'] as num).toInt(),
        fim: (j['fim'] as num?)?.toInt(),
        totalParcelas: (j['tot'] as num).toInt(),
        jaPagas: (j['ja'] as num).toInt(),
        pagos: {
          for (final e in (j['pagos'] as Map).entries)
            int.parse(e.key as String): Pagamento.fromJson(
                Map<String, dynamic>.from(e.value as Map)),
        },
        pulados: {for (final x in j['pula'] as List) (x as num).toInt()},
      );
}

class DadosFinanceiros {
  List<Conta> contas;
  List<Cartao> cartoes;
  List<Lancamento> lancamentos;
  List<Fixa> fixas;

  /// Pagamentos de fatura, por "idCartao|mês".
  Map<String, List<Pagamento>> faturas;
  bool ocultar;
  DadosFinanceiros(
      {List<Conta>? contas,
      List<Cartao>? cartoes,
      List<Lancamento>? lancamentos,
      List<Fixa>? fixas,
      Map<String, List<Pagamento>>? faturas,
      this.ocultar = false})
      : contas = contas ?? [],
        cartoes = cartoes ?? [],
        lancamentos = lancamentos ?? [],
        fixas = fixas ?? [],
        faturas = faturas ?? {};

  Map<String, dynamic> toJson() => {
        'contas': contas.map((e) => e.toJson()).toList(),
        'cartoes': cartoes.map((e) => e.toJson()).toList(),
        'lanc': lancamentos.map((e) => e.toJson()).toList(),
        'fixas': fixas.map((e) => e.toJson()).toList(),
        'faturas': faturas
            .map((k, v) => MapEntry(k, v.map((e) => e.toJson()).toList())),
        'ocultar': ocultar,
      };

  factory DadosFinanceiros.fromJson(Map<String, dynamic> j) {
    List<T> l<T>(String k, T Function(Map<String, dynamic>) f) => [
          for (final e in j[k] as List) f(Map<String, dynamic>.from(e as Map)),
        ];
    return DadosFinanceiros(
      contas: l('contas', Conta.fromJson),
      cartoes: l('cartoes', Cartao.fromJson),
      lancamentos: l('lanc', Lancamento.fromJson),
      fixas: l('fixas', Fixa.fromJson),
      faturas: {
        for (final e in (j['faturas'] as Map).entries)
          e.key as String: [
            for (final p in e.value as List)
              Pagamento.fromJson(Map<String, dynamic>.from(p as Map)),
          ],
      },
      ocultar: j['ocultar'] as bool? ?? false,
    );
  }
}

class ItemFatura {
  final String dia;
  final String descricao;

  /// Positivo = compra; negativo = estorno.
  final int valor;
  final String categoria;
  final String detalhe;
  final Lancamento? lancamento;
  final Fixa? fixa;
  const ItemFatura(this.dia, this.descricao, this.valor, this.categoria,
      this.detalhe, this.lancamento, this.fixa);
}

enum Origem { lancamento, transferencia, fixa, fatura, pagamentoFatura }

/// Dinheiro entrando ou saindo de uma conta, feito ou previsto.
class Movimento {
  final String dia;
  final String descricao;
  final String detalhe;
  final int valor; // com sinal
  final bool feito;
  final String contaId;
  final String categoria;
  final Origem origem;
  final int mesRef;
  final Lancamento? lancamento;
  final Fixa? fixa;
  final Cartao? cartao;
  const Movimento(
      {required this.dia,
      required this.descricao,
      this.detalhe = '',
      required this.valor,
      required this.feito,
      required this.contaId,
      required this.categoria,
      required this.origem,
      required this.mesRef,
      this.lancamento,
      this.fixa,
      this.cartao});

  int get mes => mesDaChave(dia);
}

class ResumoMes {
  final int mes;
  final int anterior;
  final int entradas;
  final int saidas; // positivo

  /// Pendências de meses passados que ainda vão sair (ou entrar).
  final int atrasado;
  final int fim;
  final List<Movimento> movimentos;
  final List<Movimento> atrasados;
  const ResumoMes(this.mes, this.anterior, this.entradas, this.saidas,
      this.atrasado, this.fim, this.movimentos, this.atrasados);
}

/// Calcula saldos, faturas e previsão.
class Caixa {
  final DadosFinanceiros f;
  final DateTime hoje;
  Caixa(this.f, this.hoje);

  int get mesAtual => mesDe(hoje);
  String get _hoje => chaveDia(hoje);

  Conta? conta(String? id) {
    for (final c in f.contas) {
      if (c.id == id) return c;
    }
    return null;
  }

  Cartao? cartao(String? id) {
    for (final c in f.cartoes) {
      if (c.id == id) return c;
    }
    return null;
  }

  // ------------------------------------------------------------- faturas

  List<ItemFatura> itensFatura(Cartao c, int fatura) {
    final out = <ItemFatura>[];
    for (final l in f.lancamentos) {
      if (l.cartaoId != c.id) continue;
      final k = fatura - c.faturaDe(DateTime.parse(l.dia));
      if (k < 0 || k >= l.parcelas) continue;
      final v = l.parcela(k);
      out.add(ItemFatura(
          l.dia,
          l.descricao,
          l.tipo == TipoLancamento.entrada ? -v : v,
          l.categoria,
          l.parcelas > 1 ? '${k + 1} de ${l.parcelas}' : '',
          l,
          null));
    }
    for (final x in f.fixas) {
      if (x.cartaoId != c.id) continue;
      for (var m = fatura - 2; m <= fatura; m++) {
        final dia = diaNoMes(m, x.diaDoMes);
        if (!x.valeEm(m) || c.faturaDe(dia) != fatura) continue;
        out.add(ItemFatura(chaveDia(dia), x.descricao,
            x.entrada ? -x.valor : x.valor, x.categoria, x.detalhe(m), null, x));
      }
    }
    return out..sort((a, b) => b.dia.compareTo(a.dia));
  }

  int totalFatura(Cartao c, int fatura) =>
      itensFatura(c, fatura).fold(0, (a, i) => a + i.valor);

  List<Pagamento> pagamentosFatura(Cartao c, int fatura) =>
      f.faturas['${c.id}|$fatura'] ?? const [];

  int pagoFatura(Cartao c, int fatura) =>
      pagamentosFatura(c, fatura).fold(0, (a, p) => a + p.valor);

  /// Quanto falta pagar. Zero nas faturas anteriores ao controle.
  int abertoFatura(Cartao c, int fatura) => fatura < c.desde
      ? 0
      : math.max(0, totalFatura(c, fatura) - pagoFatura(c, fatura));

  /// Fatura que recebe uma compra feita hoje.
  int faturaAberta(Cartao c) => c.faturaDe(hoje);

  /// Limite tomado: faturas não pagas e todas as parcelas que ainda virão.
  /// Assinaturas contam só até a fatura aberta.
  int limiteUsado(Cartao c) {
    final aberta = faturaAberta(c);
    var ultima = math.max(aberta, c.desde);
    for (final l in f.lancamentos) {
      if (l.cartaoId != c.id) continue;
      ultima = math.max(
          ultima, c.faturaDe(DateTime.parse(l.dia)) + l.parcelas - 1);
    }
    var total = 0;
    for (var m = c.desde; m <= ultima; m++) {
      final soma = itensFatura(c, m)
          .where((i) => m <= aberta || i.fixa == null)
          .fold<int>(0, (a, i) => a + i.valor);
      total += math.max(0, soma - pagoFatura(c, m));
    }
    return total;
  }

  // ---------------------------------------------------------- movimentos

  /// Tudo o que mexe nas contas até o fim do mês dado.
  List<Movimento> movimentosAte(int ate) {
    final out = <Movimento>[];
    for (final l in f.lancamentos) {
      if (l.contaId == null || mesDaChave(l.dia) > ate) continue;
      final feito = l.pago && l.dia.compareTo(_hoje) <= 0;
      void add(String conta, int valor, Origem o) => out.add(Movimento(
          dia: l.dia,
          descricao: l.descricao,
          valor: valor,
          feito: feito,
          contaId: conta,
          categoria: l.categoria,
          origem: o,
          mesRef: mesDaChave(l.dia),
          lancamento: l));
      if (l.tipo == TipoLancamento.transferencia) {
        add(l.contaId!, -l.valor, Origem.transferencia);
        add(l.destinoId!, l.valor, Origem.transferencia);
      } else {
        add(l.contaId!, l.tipo == TipoLancamento.entrada ? l.valor : -l.valor,
            Origem.lancamento);
      }
    }
    for (final x in f.fixas) {
      if (x.contaId == null) continue;
      for (var m = x.inicio; m <= math.min(ate, x.fim ?? ate); m++) {
        if (!x.valeEm(m)) continue;
        final p = x.pagos[m];
        final v = p?.valor ?? x.valor;
        out.add(Movimento(
            dia: p?.dia ?? chaveDia(diaNoMes(m, x.diaDoMes)),
            descricao: x.descricao,
            detalhe: x.detalhe(m),
            valor: x.entrada ? v : -v,
            feito: p != null,
            contaId: p?.contaId ?? x.contaId!,
            categoria: x.categoria,
            origem: Origem.fixa,
            mesRef: m,
            fixa: x));
      }
    }
    for (final c in f.cartoes) {
      for (var m = c.desde; m <= ate; m++) {
        final v = abertoFatura(c, m);
        if (v == 0) continue;
        out.add(Movimento(
            dia: chaveDia(c.venceEm(m)),
            descricao: 'Fatura ${c.nome}',
            valor: -v,
            feito: false,
            contaId: c.contaId,
            categoria: 'Cartão',
            origem: Origem.fatura,
            mesRef: m,
            cartao: c));
      }
    }
    f.faturas.forEach((k, pagamentos) {
      final p = k.split('|');
      final c = cartao(p[0]);
      if (c == null) return;
      for (final x in pagamentos) {
        out.add(Movimento(
            dia: x.dia,
            descricao: 'Fatura ${c.nome} paga',
            valor: -x.valor,
            feito: true,
            contaId: x.contaId,
            categoria: 'Cartão',
            origem: Origem.pagamentoFatura,
            mesRef: int.parse(p[1]),
            cartao: c));
      }
    });
    return out..sort((a, b) => a.dia.compareTo(b.dia));
  }

  int saldoConta(Conta c) => movimentosAte(mesAtual)
      .where((m) => m.feito && m.contaId == c.id)
      .fold(c.saldoInicial, (a, m) => a + m.valor);

  /// Dinheiro que existe agora nas contas que entram na soma.
  int get saldoAtual => f.contas
      .where((c) => c.soma)
      .fold(0, (a, c) => a + saldoConta(c));

  /// Previsto = saldo de hoje + tudo o que falta até o fim do mês.
  /// O fim de um mês é o saldo anterior do seguinte.
  ResumoMes resumo(int mes) {
    final somam = {
      for (final c in f.contas)
        if (c.soma) c.id,
    };
    final todos = movimentosAte(math.max(mes, mesAtual))
        .where((m) => somam.contains(m.contaId))
        .toList();
    final inicial = f.contas
        .where((c) => c.soma)
        .fold<int>(0, (a, c) => a + c.saldoInicial);

    final doMes = <Movimento>[];
    final atrasados = <Movimento>[];
    var anterior = inicial;
    for (final m in todos) {
      if (m.mes > mes) continue;
      if (m.mes == mes) {
        // Mês passado mostra só o que aconteceu de fato.
        if (m.feito || mes >= mesAtual) doMes.add(m);
      } else if (m.feito) {
        anterior += m.valor;
      } else if (mes > mesAtual) {
        anterior += m.valor; // já previsto no fim do mês anterior
      } else if (mes == mesAtual) {
        atrasados.add(m);
      }
    }
    // Transferência entre contas que somam se anula: não é entrada nem saída.
    bool conta(Movimento m) =>
        m.origem != Origem.transferencia ||
        !(somam.contains(m.lancamento!.contaId) &&
            somam.contains(m.lancamento!.destinoId));
    final validos = doMes.where(conta);
    final entradas =
        validos.where((m) => m.valor > 0).fold<int>(0, (a, m) => a + m.valor);
    final saidas =
        validos.where((m) => m.valor < 0).fold<int>(0, (a, m) => a - m.valor);
    final atraso =
        atrasados.where(conta).fold<int>(0, (a, m) => a + m.valor);
    return ResumoMes(mes, anterior, entradas, saidas, atraso,
        anterior + entradas - saidas + atraso, doMes, atrasados);
  }

  /// Gasto de cada categoria no mês. No cartão, conta o que está na fatura
  /// que vence no mês, parcela por parcela.
  List<(String, int)> gastosPorCategoria(int mes) {
    final out = <String, int>{};
    void soma(String c, int v) => out[c] = (out[c] ?? 0) + v;
    for (final m in movimentosAte(mes)) {
      if (m.mes != mes || m.valor >= 0) continue;
      if (m.origem == Origem.lancamento || m.origem == Origem.fixa) {
        soma(m.categoria, -m.valor);
      }
    }
    for (final c in f.cartoes) {
      if (mes < c.desde) continue;
      for (final i in itensFatura(c, mes)) {
        soma(i.categoria, i.valor);
      }
    }
    return [
      for (final e in out.entries)
        if (e.value > 0) (e.key, e.value),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
  }

  /// Contas a pagar atrasadas ou que vencem em até [dias] dias.
  List<Movimento> aVencer(int dias) {
    final limite = chaveDia(maisDias(hoje, dias));
    return movimentosAte(mesDe(maisDias(hoje, dias)))
        .where((m) =>
            !m.feito &&
            m.valor < 0 &&
            m.origem != Origem.transferencia &&
            m.dia.compareTo(limite) <= 0)
        .toList();
  }

  // --------------------------------------------------------------- ações

  void pagar(Movimento m, {required int valor, required String contaId}) {
    final p = Pagamento(_hoje, valor, contaId);
    switch (m.origem) {
      case Origem.fixa:
        m.fixa!.pagos[m.mesRef] = p;
      case Origem.fatura:
        f.faturas
            .putIfAbsent('${m.cartao!.id}|${m.mesRef}', () => [])
            .add(p);
      case Origem.lancamento:
      case Origem.transferencia:
        final l = m.lancamento!;
        l.pago = true;
        if (l.dia.compareTo(_hoje) > 0) l.dia = _hoje;
        if (m.origem == Origem.lancamento) {
          l.valor = valor;
          l.contaId = contaId;
        }
      case Origem.pagamentoFatura:
        break;
    }
  }

  void desfazer(Movimento m) {
    switch (m.origem) {
      case Origem.fixa:
        m.fixa!.pagos.remove(m.mesRef);
      case Origem.pagamentoFatura:
        final l = f.faturas['${m.cartao!.id}|${m.mesRef}'];
        final i = l?.indexWhere((p) =>
                p.dia == m.dia &&
                p.valor == -m.valor &&
                p.contaId == m.contaId) ??
            -1;
        if (i >= 0) l!.removeAt(i);
      case Origem.lancamento:
      case Origem.transferencia:
        m.lancamento!.pago = false;
      case Origem.fatura:
        break;
    }
  }

  /// Conta usada por algo não pode ser apagada sem perder histórico.
  bool contaEmUso(String id) =>
      f.lancamentos.any((l) => l.contaId == id || l.destinoId == id) ||
      f.fixas.any((x) =>
          x.contaId == id || x.pagos.values.any((p) => p.contaId == id)) ||
      f.cartoes.any((c) => c.contaId == id) ||
      f.faturas.values.any((l) => l.any((p) => p.contaId == id));

  bool cartaoEmUso(String id) =>
      f.lancamentos.any((l) => l.cartaoId == id) ||
      f.fixas.any((x) => x.cartaoId == id) ||
      f.faturas.entries
          .any((e) => e.key.startsWith('$id|') && e.value.isNotEmpty);
}
