import 'estudos.dart';
import 'financas.dart';
import 'foco.dart';
import 'modelos.dart';
import 'motor.dart';

String _horas(int min) =>
    '${min ~/ 60} h${min % 60 == 0 ? '' : ' ${(min % 60).toString().padLeft(2, '0')}'}';

/// Uma semana, de segunda a domingo. Dias que ainda não chegaram não contam.
class Semana {
  final Motor m;
  final DateTime hoje;
  final DateTime ini;
  Semana(this.m, this.hoje, {DateTime? dia}) : ini = m.segundaDe(dia ?? hoje);

  DateTime get fim => maisDias(ini, 6);
  Semana get anterior => Semana(m, hoje, dia: maisDias(ini, -7));
  bool get emCurso => diasEntre(hoje, fim) >= 0;

  List<DateTime> get _dias => [
        for (var i = 0; i < 7; i++)
          if (diasEntre(maisDias(ini, i), hoje) >= 0) maisDias(ini, i),
      ];
  bool _dentro(String dia) {
    final n = diasEntre(ini, DateTime.parse(dia));
    return n >= 0 && n < 7 && diasEntre(DateTime.parse(dia), hoje) >= 0;
  }

  late final List<Sessao> sessoes =
      m.d.sessoes.where((s) => _dentro(s.dia)).toList();
  int get minutos => sessoes.fold(0, (a, s) => a + s.minutos);
  double get km => sessoes.fold(0.0, (a, s) => a + s.km);

  /// Dias treinados e dias com treino no plano, até hoje.
  late final int diasFeitos = _dias.where(m.treinouEm).length;
  late final int diasPrevistos = _dias
      .where((d) =>
          diasEntre(DateTime.parse(m.p.criadoEm), d) >= 0 &&
          m.tiposDoDia(d).isNotEmpty &&
          (diasEntre(d, hoje) > 0 || m.treinouEm(d)))
      .length;

  /// Média de minutos dormidos; 0 sem registro.
  late final int sono = () {
    final l = [
      for (final d in _dias)
        if ((m.d.diario[chaveDia(d)]?.sonoMin ?? 0) > 0)
          m.d.diario[chaveDia(d)]!.sonoMin,
    ];
    return l.isEmpty ? 0 : l.reduce((a, b) => a + b) ~/ l.length;
  }();

  late final List<DateTime> _comAgua = [
    for (final d in _dias)
      if ((m.d.diario[chaveDia(d)]?.agua ?? 0) > 0) d,
  ];
  int get agua => _comAgua.isEmpty
      ? 0
      : _comAgua.fold<int>(0, (a, d) => a + m.d.diario[chaveDia(d)]!.agua) ~/
          _comAgua.length;
  int get diasMetaAgua => _comAgua
      .where((d) => m.d.diario[chaveDia(d)]!.agua >= m.metaAgua(d))
      .length;

  /// Gastos pela data da compra, e contas fixas pela data em que foram pagas.
  late final int gasto = () {
    final f = m.d.financas;
    var v = 0;
    for (final l in f.lancamentos) {
      if (l.tipo == TipoLancamento.saida &&
          l.objetivoId == null &&
          // Compra que já vinha de antes não é gasto desta semana.
          l.primeira == 1 &&
          _dentro(l.dia)) {
        v += l.minhaParte;
      }
    }
    for (final x in f.fixas) {
      if (x.entrada) continue;
      for (final p in x.pagos.values) {
        if (_dentro(p.dia)) v += p.valor;
      }
    }
    return v;
  }();

  late final int tarefas = m.d.tarefas
      .fold(0, (a, t) => a + t.feitas.where(_dentro).length);

  /// Minutos estudados.
  late final int estudo = m.d.estudos.registros
      .where((r) => _dentro(r.dia))
      .fold(0, (a, r) => a + r.minutos);

  bool get vazia =>
      sessoes.isEmpty &&
      sono == 0 &&
      agua == 0 &&
      gasto == 0 &&
      tarefas == 0 &&
      estudo == 0;

  /// Uma linha para o aviso de domingo. Aparece fora do app: com a trava ou os
  /// valores ocultos, não mostra dinheiro.
  String get frase {
    if (vazia) return '';
    return [
      if (diasPrevistos > 0)
        'Treinou em $diasFeitos de $diasPrevistos dias'
      else if (sessoes.isNotEmpty)
        '${sessoes.length} ${sessoes.length == 1 ? 'treino' : 'treinos'}',
      if (estudo > 0) 'estudou ${duracao(estudo)}',
      if (sono > 0) 'dormiu ${_horas(sono)} em média',
      if (gasto > 0 && !m.d.financas.ocultar && !m.p.trava)
        'gastou ${reais(gasto)}',
    ].join(', ').replaceFirstMapped(
        RegExp('^.'), (x) => x[0]!.toUpperCase());
  }

  /// Uma coisa só para a próxima semana: a que está pior.
  String get proximoFoco {
    if (diasPrevistos > 0 && diasFeitos < diasPrevistos * 0.7) {
      return 'Treino: faltaram ${diasPrevistos - diasFeitos} dias. Escolha '
          'agora os dias e a hora, e faça o treino curto quando apertar.';
    }
    if (sono > 0 && sono < 420) {
      return 'Sono: sua média foi ${_horas(sono)}. Deite 30 minutos mais cedo '
          'nesta semana.';
    }
    if (agua > 0 && diasMetaAgua < _comAgua.length / 2) {
      return 'Água: bateu a meta em $diasMetaAgua de ${_comAgua.length} dias. '
          'Ligue os avisos de água em Configurações.';
    }
    final antes = anterior.gasto;
    if (antes > 0 && gasto > antes * 1.3) {
      return 'Dinheiro: gastou ${m.d.financas.ocultar ? 'mais' : '${reais(gasto - antes)} a mais'} '
          'que na semana anterior. Veja em Finanças onde foi.';
    }
    if (vazia) return 'Registre pelo menos o treino e o sono.';
    return 'Mantenha o que está fazendo. Foi uma boa semana.';
  }

  List<int> get minutosPorDia =>
      [for (var i = 0; i < 7; i++) m.minutosEm(maisDias(ini, i))];
}
