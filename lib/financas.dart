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

  /// Fatura da 1ª parcela, mesmo que ela não conte no app.
  int faturaInicial(Lancamento l) =>
      faturaDe(DateTime.parse(l.dia)) - (l.primeira - 1);

  /// Um dia que cai na [fatura]: hoje, se for a dela; senão o mesmo dia do
  /// mês dentro do período, ou o último antes de fechar.
  DateTime diaNaFatura(int fatura, DateTime hoje) {
    if (faturaDe(hoje) == fatura) return DateTime(hoje.year, hoje.month, hoje.day);
    final fim = maisDias(fechaEm(fatura), -1);
    for (var d = fim; faturaDe(d) == fatura; d = maisDias(d, -1)) {
      if (d.day == hoje.day) return d;
    }
    return fim;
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

/// Divide [v] proporcional aos [pesos], sem perder centavo. [v] nunca passa da
/// soma dos pesos, e ninguém recebe mais que o próprio peso.
List<int> ratear(int v, List<int> pesos) {
  final total = pesos.fold(0, (a, b) => a + b);
  if (total <= 0) return List.filled(pesos.length, 0);
  final out = <int>[];
  var soma = 0, antes = 0;
  for (final p in pesos) {
    soma += p;
    final ate = soma * v ~/ total;
    out.add(ate - antes);
    antes = ate;
  }
  return out;
}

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

  /// Compra que já estava em andamento: a parcela que cai na fatura de [dia].
  /// As anteriores não entram no app.
  int primeira;

  /// Já saiu ou entrou na conta. No cartão quem paga é a fatura.
  bool pago;
  String nota;

  /// Fatura para onde foram trazidas as parcelas seguintes, e o desconto.
  int? antecipa;
  int desconto;

  /// Dinheiro guardado para um objetivo (saída) ou retirado dele (entrada).
  String? objetivoId;

  /// Gasto com outras pessoas: '' (só meu), 'igual', 'valor' ou 'toda' (é
  /// tudo de outras pessoas).
  String divisao;

  /// Com quem. O valor só importa em 'valor': quanto da compra toda.
  Map<String, int> partes;

  /// Numa entrada, quem me pagou a parte dela.
  String? pessoa;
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
      this.primeira = 1,
      this.pago = true,
      this.nota = '',
      this.antecipa,
      this.desconto = 0,
      this.objetivoId,
      this.divisao = '',
      Map<String, int>? partes,
      this.pessoa})
      : partes = partes ?? {};

  bool get dividido =>
      divisao.isNotEmpty &&
      partes.isNotEmpty &&
      tipo == TipoLancamento.saida;

  /// Quanto da compra toda é de cada pessoa. Os centavos que sobram ficam
  /// comigo; se é tudo dos outros, vão para os primeiros.
  Map<String, int> get deOutros {
    if (!dividido) return const {};
    final n = partes.length;
    var resto = valor;
    final out = <String, int>{};
    for (final (i, e) in partes.entries.indexed) {
      final v = switch (divisao) {
        'igual' => valor ~/ (n + 1),
        'toda' => valor ~/ n + (i < valor % n ? 1 : 0),
        // O valor da compra pode ter diminuído depois.
        _ => math.min(e.value, resto),
      };
      out[e.key] = v;
      resto -= v;
    }
    return out;
  }

  int get minhaParte => deOutros.values.fold(valor, (a, v) => a - v);

  /// A parte das outras pessoas em cada parcela. Cada uma soma exatamente o
  /// que a pessoa deve da compra toda.
  List<Map<String, int>> get deOutrosPorParcela {
    final d = deOutros;
    final falta = [...d.values, minhaParte];
    return [
      for (var k = 0; k < parcelas; k++)
        () {
          final r = ratear(parcela(k), falta);
          for (var i = 0; i < r.length; i++) {
            falta[i] -= r[i];
          }
          return {for (final (i, n) in d.keys.indexed) n: r[i]};
        }(),
    ];
  }

  /// Parcela k (a partir de 0). Os centavos que sobram vão na primeira.
  int parcela(int k) =>
      valor ~/ parcelas + (k == 0 ? valor % parcelas : 0);

  /// O que conta no app: da [primeira] parcela até a última.
  int get restante {
    var v = 0;
    for (var k = primeira - 1; k < parcelas; k++) {
      v += parcela(k);
    }
    return v;
  }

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
        if (primeira > 1) 'prim': primeira,
        'pago': pago,
        if (nota.isNotEmpty) 'nota': nota,
        if (antecipa != null) 'ant': antecipa,
        if (desconto > 0) 'desc': desconto,
        if (objetivoId != null) 'obj': objetivoId,
        if (divisao.isNotEmpty) 'div': divisao,
        if (divisao.isNotEmpty) 'partes': partes,
        if (pessoa != null) 'pes': pessoa,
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
        primeira: (j['prim'] as num?)?.toInt() ?? 1,
        pago: j['pago'] as bool,
        nota: j['nota'] as String? ?? '',
        antecipa: (j['ant'] as num?)?.toInt(),
        desconto: (j['desc'] as num?)?.toInt() ?? 0,
        objetivoId: j['obj'] as String?,
        divisao: j['div'] as String? ?? '',
        partes: {
          for (final e in (j['partes'] as Map? ?? const {}).entries)
            e.key as String: (e.value as num).toInt(),
        },
        pessoa: j['pes'] as String?,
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

/// Dinheiro guardado para algo: moto, reserva, viagem.
class Objetivo {
  final String id;
  String nome;
  int alvo;

  /// Mês em que quer chegar lá, ou null.
  int? prazo;

  /// Conta cujo saldo é o guardado. Null = a pessoa informa [guardado].
  String? contaId;
  int guardado;
  Objetivo(
      {required this.id,
      required this.nome,
      required this.alvo,
      this.prazo,
      this.contaId,
      this.guardado = 0});

  Map<String, dynamic> toJson() => {
        'id': id,
        'n': nome,
        'alvo': alvo,
        'prazo': prazo,
        'conta': contaId,
        'g': guardado,
      };
  factory Objetivo.fromJson(Map<String, dynamic> j) => Objetivo(
        id: j['id'] as String,
        nome: j['n'] as String,
        alvo: (j['alvo'] as num).toInt(),
        prazo: (j['prazo'] as num?)?.toInt(),
        contaId: j['conta'] as String?,
        guardado: (j['g'] as num).toInt(),
      );
}

class DadosFinanceiros {
  List<Conta> contas;
  List<Cartao> cartoes;
  List<Lancamento> lancamentos;
  List<Fixa> fixas;

  /// Pagamentos de fatura, por "idCartao|mês".
  Map<String, List<Pagamento>> faturas;

  /// Quanto quer gastar por mês em cada categoria.
  Map<String, int> limites;
  List<Objetivo> objetivos;

  /// Categorias criadas pela pessoa.
  List<String> categorias;

  /// Itens de fatura já conferidos com a do banco.
  Set<String> conferidos;

  /// Visão dos meses: cobrir o negativo na virada, ou deixar acumular.
  bool sePagar;
  bool ocultar;
  DadosFinanceiros(
      {List<Conta>? contas,
      List<Cartao>? cartoes,
      List<Lancamento>? lancamentos,
      List<Fixa>? fixas,
      Map<String, List<Pagamento>>? faturas,
      Map<String, int>? limites,
      List<Objetivo>? objetivos,
      List<String>? categorias,
      Set<String>? conferidos,
      this.sePagar = false,
      this.ocultar = false})
      : contas = contas ?? [],
        cartoes = cartoes ?? [],
        lancamentos = lancamentos ?? [],
        fixas = fixas ?? [],
        faturas = faturas ?? {},
        limites = limites ?? {},
        objetivos = objetivos ?? [],
        categorias = categorias ?? [],
        conferidos = conferidos ?? {};

  int usosDaCategoria(String c) =>
      lancamentos.where((l) => l.categoria == c).length +
      fixas.where((x) => x.categoria == c).length;

  /// Troca o nome em tudo o que usa a categoria.
  void renomearCategoria(String de, String para) {
    for (final l in lancamentos) {
      if (l.categoria == de) l.categoria = para;
    }
    for (final x in fixas) {
      if (x.categoria == de) x.categoria = para;
    }
    final limite = limites.remove(de);
    if (limite != null && para != 'Outros') limites[para] = limite;
    final i = categorias.indexOf(de);
    if (i < 0) return;
    if (para == 'Outros') {
      categorias.removeAt(i);
    } else {
      categorias[i] = para;
    }
  }

  /// O que usava a categoria vai para Outros.
  void apagarCategoria(String c) => renomearCategoria(c, 'Outros');

  Map<String, dynamic> toJson() => {
        'contas': contas.map((e) => e.toJson()).toList(),
        'cartoes': cartoes.map((e) => e.toJson()).toList(),
        'lanc': lancamentos.map((e) => e.toJson()).toList(),
        'fixas': fixas.map((e) => e.toJson()).toList(),
        'faturas': faturas
            .map((k, v) => MapEntry(k, v.map((e) => e.toJson()).toList())),
        'limites': limites,
        'objetivos': objetivos.map((e) => e.toJson()).toList(),
        'categorias': categorias,
        'confere': conferidos.toList(),
        'sePagar': sePagar,
        'ocultar': ocultar,
      };

  factory DadosFinanceiros.fromJson(Map<String, dynamic> j) {
    List<T> l<T>(String k, T Function(Map<String, dynamic>) f) => [
          for (final e in j[k] as List? ?? const []) f(Map<String, dynamic>.from(e as Map)),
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
      limites: {
        for (final e in (j['limites'] as Map? ?? const {}).entries)
          e.key as String: (e.value as num).toInt(),
      },
      objetivos: l('objetivos', Objetivo.fromJson),
      categorias: List<String>.from(j['categorias'] as List? ?? const []),
      conferidos: Set<String>.from(j['confere'] as List? ?? const []),
      sePagar: j['sePagar'] as bool? ?? false,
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

  /// Quanto deste item é de outras pessoas.
  final Map<String, int> deOutros;
  int get minhaParte => deOutros.values.fold(valor, (a, v) => a - v);
  String chave(int fatura) =>
      '${lancamento?.id ?? fixa?.id}|$fatura|$detalhe';
  const ItemFatura(this.dia, this.descricao, this.valor, this.categoria,
      this.detalhe, this.lancamento, this.fixa,
      {this.deOutros = const {}});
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

  /// Na visão "se pagar": o que faltava de meses passados, coberto com
  /// dinheiro de fora. O mês começa do zero.
  final int coberto;
  const ResumoMes(this.mes, this.anterior, this.entradas, this.saidas,
      this.atrasado, this.fim, this.movimentos, this.atrasados,
      {this.coberto = 0});
}

class Divida {
  final String nome;
  final int faltam;
  final int total;
  final int parcela;

  /// Mês da última parcela.
  final int fim;
  final Fixa? fixa;
  final Lancamento? lancamento;
  final Cartao? cartao;
  const Divida(this.nome, this.faltam, this.total, this.parcela, this.fim,
      {this.fixa, this.lancamento, this.cartao});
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
      final k = fatura - c.faturaInicial(l);
      for (final (v, detalhe, outros) in _partes(l, k, fatura)) {
        out.add(ItemFatura(
            l.dia,
            l.descricao,
            l.tipo == TipoLancamento.entrada ? -v : v,
            l.categoria,
            detalhe,
            l,
            null,
            deOutros: outros));
      }
    }
    for (final x in f.fixas) {
      if (x.cartaoId != c.id) continue;
      for (var m = fatura - 2; m <= fatura; m++) {
        final dia = diaNoMes(m, x.diaDoMes);
        if (!x.valeEm(m) || c.faturaDe(dia) != fatura) continue;
        out.add(ItemFatura(chaveDia(dia), x.descricao,
            x.entrada ? -x.valor : x.valor, x.categoria,
            x.totalParcelas > 0 ? 'parcela ${x.detalhe(m)}' : '', null, x));
      }
    }
    return out..sort((a, b) => b.dia.compareTo(a.dia));
  }

  /// O que uma compra põe na fatura em que cairia a parcela [k].
  List<(int, String, Map<String, int>)> _partes(
      Lancamento l, int k, int fatura) {
    final ant = l.antecipa;
    if (k < l.primeira - 1 || (ant != null && fatura > ant)) return const [];
    final outros =
        l.dividido ? l.deOutrosPorParcela : const <Map<String, int>>[];
    final out = [
      if (k < l.parcelas)
        (
          l.parcela(k),
          l.parcelas > 1 ? 'parcela ${k + 1} de ${l.parcelas}' : '',
          outros.isEmpty ? const <String, int>{} : outros[k]
        ),
    ];
    if (fatura == ant && k + 1 < l.parcelas) {
      var soma = 0;
      for (var i = k + 1; i < l.parcelas; i++) {
        soma += l.parcela(i);
      }
      final n = l.parcelas - k - 1;
      final valor = math.max(0, soma - l.desconto);
      var partes = const <String, int>{};
      if (outros.isNotEmpty) {
        // O desconto é de todos, na proporção de cada um.
        final pesos = [
          for (final p in l.partes.keys)
            outros.skip(k + 1).fold<int>(0, (a, m) => a + m[p]!),
        ];
        final r = ratear(
            valor, [...pesos, pesos.fold<int>(soma, (a, v) => a - v)]);
        partes = {for (final (i, p) in l.partes.keys.indexed) p: r[i]};
      }
      out.add((
        valor,
        n == 1 ? '1 parcela antecipada' : '$n parcelas antecipadas',
        partes
      ));
    }
    return out;
  }

  /// Cada mês em que um gasto dividido pesa e a parte das outras pessoas. No
  /// cartão é o mês da fatura, sem as anteriores ao controle.
  List<(int, ItemFatura)> cobrancas(Lancamento l) {
    if (!l.dividido) return const [];
    final c = cartao(l.cartaoId);
    if (c == null) {
      return [
        if (l.contaId != null)
          (
            mesDaChave(l.dia),
            ItemFatura(l.dia, l.descricao, l.valor, l.categoria, '', l, null,
                deOutros: l.deOutros)
          ),
      ];
    }
    final ini = c.faturaInicial(l);
    return [
      for (var k = l.primeira - 1; k < l.parcelas; k++)
        if (ini + k >= c.desde)
          for (final (v, detalhe, outros) in _partes(l, k, ini + k))
            (
              ini + k,
              ItemFatura(l.dia, l.descricao, v, l.categoria, detalhe, l, null,
                  deOutros: outros)
            ),
    ];
  }

  /// Parcelas que dá para trazer para a fatura aberta: quantas e quanto.
  (int, int) antecipaveis(Lancamento l) {
    final c = cartao(l.cartaoId);
    if (c == null || l.antecipa != null) return (0, 0);
    final k = faturaAberta(c) - c.faturaInicial(l);
    var soma = 0, n = 0;
    for (var i = math.max(l.primeira - 1, k + 1); i < l.parcelas; i++) {
      soma += l.parcela(i);
      n++;
    }
    return (n, soma);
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
      : math.max(0,
          totalFatura(c, fatura) - pagoFatura(c, fatura) - credito(c, fatura));

  /// Crédito que sobrou das faturas anteriores: estorno ou pagamento a mais.
  int credito(Cartao c, int fatura) {
    var sobra = 0;
    for (var m = c.desde; m < fatura; m++) {
      sobra = math.max(0, sobra + pagoFatura(c, m) - totalFatura(c, m));
    }
    return sobra;
  }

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
          ultima, c.faturaInicial(l) + l.parcelas - 1);
    }
    var total = 0;
    var sobra = 0;
    for (var m = c.desde; m <= ultima; m++) {
      final soma = itensFatura(c, m)
          .where((i) => m <= aberta || i.fixa == null)
          .fold<int>(0, (a, i) => a + i.valor);
      final falta = soma - pagoFatura(c, m) - sobra;
      total += math.max(0, falta);
      sobra = math.max(0, -falta);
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
      // Mês futuro já pago também mexe no saldo de agora.
      final ultimo = x.pagos.keys.fold(ate, math.max);
      for (var m = x.inicio; m <= math.min(ultimo, x.fim ?? ultimo); m++) {
        if (!x.valeEm(m)) continue;
        final p = x.pagos[m];
        if (m > ate && (p == null || mesDaChave(p.dia) > ate)) continue;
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
      var sobra = 0;
      for (var m = c.desde; m <= ate; m++) {
        final v = totalFatura(c, m) - pagoFatura(c, m) - sobra;
        sobra = math.max(0, -v);
        if (v <= 0) continue;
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
  ResumoMes resumo(int mes) => _resumo(mes, null);

  /// Vários meses seguidos, calculando os movimentos uma vez só.
  List<ResumoMes> resumos(int de, int ate) {
    final l = movimentosAte(math.max(ate, mesAtual));
    return [for (var m = de; m <= ate; m++) _resumo(m, l)];
  }

  /// Como fica cada mês se a pessoa cobrir o negativo na virada, em vez de
  /// deixar acumular. Meses passados são fatos: não mudam.
  List<ResumoMes> resumosSePagar(int de, int ate) {
    final out = <ResumoMes>[];
    int? fimAntes;
    for (final r in resumos(math.min(de, mesAtual), ate)) {
      if (r.mes < mesAtual) {
        out.add(r);
        continue;
      }
      final anterior = fimAntes ?? r.anterior;
      final coberto = math.max(0, -(anterior + r.atrasado));
      final fim = anterior + r.atrasado + coberto + r.entradas - r.saidas;
      out.add(ResumoMes(r.mes, anterior, r.entradas, r.saidas, r.atrasado, fim,
          r.movimentos, r.atrasados,
          coberto: coberto));
      fimAntes = fim;
    }
    return out.where((r) => r.mes >= de).toList();
  }

  /// Os meses na visão escolhida em [DadosFinanceiros.sePagar].
  List<ResumoMes> visao(int de, int ate) =>
      f.sePagar ? resumosSePagar(de, ate) : resumos(de, ate);

  /// Há negativo passando de um mês para outro até [ate]: as duas visões
  /// dão resultados diferentes.
  bool temNegativo(int ate) =>
      ate >= mesAtual &&
      resumosSePagar(mesAtual, ate).any((r) => r.coberto > 0);

  /// Registra que o negativo de antes de [mes] foi coberto. Entra no último
  /// dia do mês anterior, para [mes] começar do zero.
  Lancamento cobrirNegativo(int mes, int valor, String contaId, String id) {
    final l = Lancamento(
        id: id,
        tipo: TipoLancamento.entrada,
        descricao: 'Cobertura do negativo',
        valor: valor,
        dia: chaveDia(diaNoMes(mes - 1, 31)),
        categoria: 'Cobertura',
        contaId: contaId);
    f.lancamentos.add(l);
    return l;
  }

  ResumoMes _resumo(int mes, List<Movimento>? prontos) {
    final somam = {
      for (final c in f.contas)
        if (c.soma) c.id,
    };
    final todos = (prontos ?? movimentosAte(math.max(mes, mesAtual)))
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

  /// Tudo o que foi gasto no mês, item por item. No cartão, conta o que está
  /// na fatura que vence no mês, parcela por parcela. De gasto dividido, só a
  /// minha parte: o resto é dinheiro dos outros.
  List<ItemFatura> gastos(int mes) {
    final out = <ItemFatura>[];
    void add(ItemFatura i) {
      if (i.deOutros.isEmpty) {
        out.add(i);
      } else if (i.minhaParte > 0) {
        out.add(ItemFatura(
            i.dia,
            i.descricao,
            i.minhaParte,
            i.categoria,
            i.detalhe.isEmpty ? 'sua parte' : '${i.detalhe}, sua parte',
            i.lancamento,
            i.fixa));
      }
    }

    for (final m in movimentosAte(mes)) {
      if (m.mes == mes &&
          m.valor < 0 &&
          m.lancamento?.objetivoId == null &&
          (m.origem == Origem.lancamento || m.origem == Origem.fixa)) {
        add(ItemFatura(m.dia, m.descricao, -m.valor, m.categoria, m.detalhe,
            m.lancamento, m.fixa,
            deOutros: m.lancamento?.deOutros ?? const {}));
      }
    }
    for (final c in f.cartoes) {
      if (mes >= c.desde) itensFatura(c, mes).forEach(add);
    }
    return out;
  }

  List<(String, int)> gastosPorCategoria(int mes) {
    final out = <String, int>{};
    for (final i in gastos(mes)) {
      out[i.categoria] = (out[i.categoria] ?? 0) + i.valor;
    }
    return [
      for (final e in out.entries)
        if (e.value > 0) (e.key, e.value),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
  }

  /// Quanto dá para gastar por dia, de hoje até o fim do mês, sem ficar no
  /// vermelho. Zero se a previsão já é negativa.
  int porDia(ResumoMes r) {
    final dias = DateTime(hoje.year, hoje.month + 1, 0).day - hoje.day + 1;
    return math.max(0, r.fim) ~/ dias;
  }

  /// Empréstimos e compras parceladas que ainda faltam pagar.
  List<Divida> dividas() {
    final out = <Divida>[];
    for (final x in f.fixas) {
      if (x.entrada || x.totalParcelas == 0 || x.fim == null) continue;
      final c = cartao(x.cartaoId);
      var n = 0;
      for (var m = x.inicio; m <= x.fim!; m++) {
        if (!x.valeEm(m)) continue;
        if (c == null ? !x.pagos.containsKey(m) : m >= mesAtual) n++;
      }
      if (n > 0) {
        out.add(Divida(x.descricao, n, n * x.valor, x.valor, x.fim!, fixa: x));
      }
    }
    for (final c in f.cartoes) {
      final abertas = <int, bool>{};
      for (final l in f.lancamentos) {
        if (l.cartaoId != c.id ||
            l.parcelas < 2 ||
            l.tipo != TipoLancamento.saida) {
          continue;
        }
        final ini = c.faturaInicial(l);
        var n = 0, total = 0, fim = 0;
        for (var k = 0; k < l.parcelas; k++) {
          final m = ini + k;
          if (!abertas.putIfAbsent(m, () => abertoFatura(c, m) > 0)) continue;
          final partes = _partes(l, k, m);
          if (partes.isEmpty) continue;
          for (final (v, _, _) in partes) {
            total += v;
          }
          n += m == l.antecipa ? l.parcelas - k : 1;
          fim = m;
        }
        if (n > 0) {
          out.add(Divida(l.descricao, n, total, l.parcela(1), fim,
              lancamento: l, cartao: c));
        }
      }
    }
    return out..sort((a, b) => b.total.compareTo(a.total));
  }

  /// Compra parcelada lançada com data antiga: quantas parcelas já ficaram em
  /// faturas passadas e podem sair do app. Zero se alguma dessas faturas já
  /// tem pagamento, porque tirar mudaria o que foi pago.
  int parcelasPassadas(Lancamento l) {
    final c = cartao(l.cartaoId);
    if (c == null || l.parcelas < 2 || l.antecipa != null) return 0;
    final ini = c.faturaDe(DateTime.parse(l.dia));
    final aberta = faturaAberta(c);
    final n = aberta - ini;
    if (n <= 0 || l.primeira + n > l.parcelas) return 0;
    for (var m = ini; m < aberta; m++) {
      if (pagamentosFatura(c, m).isNotEmpty) return 0;
    }
    return n;
  }

  /// Passa a contar só da parcela de agora em diante.
  void esquecerPassadas(Lancamento l) {
    l.primeira += parcelasPassadas(l);
    l.dia = _hoje;
  }

  int guardado(Objetivo o) {
    final c = conta(o.contaId);
    if (c != null) return math.max(0, saldoConta(c));
    var v = o.guardado;
    for (final l in f.lancamentos) {
      if (l.objetivoId != o.id || l.contaId == null || !l.pago) continue;
      if (l.tipo == TipoLancamento.saida) v += l.valor;
      if (l.tipo == TipoLancamento.entrada) v -= l.valor;
    }
    return math.max(0, v);
  }

  /// Guarda ou retira. Com conta vinculada vira transferência; sem ela, sai
  /// ou entra em [contaId]; sem nenhuma das duas, só anota.
  void moverObjetivo(Objetivo o, int valor, String? contaId,
      {required String id, bool retirar = false}) {
    if (contaId == null) {
      o.guardado += retirar ? -valor : valor;
      return;
    }
    final ligada = conta(o.contaId) != null;
    f.lancamentos.add(Lancamento(
      id: id,
      tipo: ligada
          ? TipoLancamento.transferencia
          : (retirar ? TipoLancamento.entrada : TipoLancamento.saida),
      descricao: '${retirar ? 'Retirado de' : 'Guardado para'} ${o.nome}',
      valor: valor,
      dia: _hoje,
      categoria: ligada ? 'Outros' : 'Objetivos',
      contaId: ligada && retirar ? o.contaId : contaId,
      destinoId: ligada ? (retirar ? contaId : o.contaId) : null,
      objetivoId: ligada ? null : o.id,
    ));
  }

  /// Quanto guardar por mês, contando este, para chegar no prazo.
  /// Null sem prazo ou com o prazo vencido.
  int? porMes(Objetivo o) {
    if (o.prazo == null || o.prazo! < mesAtual) return null;
    final falta = math.max(0, o.alvo - guardado(o));
    return (falta / (o.prazo! - mesAtual + 1)).ceil();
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

  // ------------------------------------------------------ lançar depressa

  List<Lancamento> get _gastosRecentes {
    final l = f.lancamentos.where(
        (l) => l.tipo == TipoLancamento.saida && l.objetivoId == null);
    final v = l.toList()..sort((a, b) => b.dia.compareTo(a.dia));
    return v.take(60).toList();
  }

  /// Categorias da mais usada para a menos.
  List<String> categoriasFrequentes() => _maisUsados([
        for (final l in _gastosRecentes) l.categoria,
      ]);

  /// Conta ou cartão usado com mais frequência. Null se nada foi lançado.
  ({String? contaId, String? cartaoId})? origemFrequente() {
    final l = _maisUsados([
      for (final l in _gastosRecentes)
        if (conta(l.contaId) != null || cartao(l.cartaoId) != null)
          l.cartaoId == null ? 'a${l.contaId}' : 'c${l.cartaoId}',
    ]);
    if (l.isEmpty) return null;
    final id = l.first.substring(1);
    return l.first.startsWith('c')
        ? (contaId: null, cartaoId: id)
        : (contaId: id, cartaoId: null);
  }

  /// Últimos gastos com descrições diferentes, para repetir com um toque.
  List<Lancamento> paraRepetir(int n) {
    final vistos = <String>{};
    return [
      for (final l in _gastosRecentes)
        if (l.descricao != l.categoria &&
            (conta(l.contaId) != null || cartao(l.cartaoId) != null) &&
            vistos.add(l.descricao.toLowerCase()))
          l,
    ].take(n).toList();
  }

  static List<String> _maisUsados(List<String> l) {
    final n = <String, int>{};
    for (final x in l) {
      n[x] = (n[x] ?? 0) + 1;
    }
    return n.keys.toList()..sort((a, b) => n[b]!.compareTo(n[a]!));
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
      f.objetivos.any((o) => o.contaId == id) ||
      f.faturas.values.any((l) => l.any((p) => p.contaId == id));

  bool cartaoEmUso(String id) =>
      f.lancamentos.any((l) => l.cartaoId == id) ||
      f.fixas.any((x) => x.cartaoId == id) ||
      f.faturas.entries
          .any((e) => e.key.startsWith('$id|') && e.value.isNotEmpty);
}
