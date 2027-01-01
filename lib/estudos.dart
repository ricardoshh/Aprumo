import 'dart:math' as math;

import 'modelos.dart';

// Estudos: matérias, tempo, provas e revisões. Tempo sempre em minutos.

class Materia {
  final String id;
  String nome;

  /// Posição na paleta da tela.
  int cor;

  /// Meta por semana; 0 = sem meta.
  int metaMin;
  Materia(
      {required this.id, required this.nome, this.cor = 0, this.metaMin = 0});

  Map<String, dynamic> toJson() =>
      {'id': id, 'n': nome, 'cor': cor, 'meta': metaMin};
  factory Materia.fromJson(Map<String, dynamic> j) => Materia(
        id: j['id'] as String,
        nome: j['n'] as String,
        cor: (j['cor'] as num).toInt(),
        metaMin: (j['meta'] as num).toInt(),
      );
}

class Prova {
  final String id;
  String nome;
  String dia;

  /// Null = vale para tudo.
  String? materiaId;
  Prova(
      {required this.id,
      required this.nome,
      required this.dia,
      this.materiaId});

  Map<String, dynamic> toJson() =>
      {'id': id, 'n': nome, 'dia': dia, 'mat': materiaId};
  factory Prova.fromJson(Map<String, dynamic> j) => Prova(
        id: j['id'] as String,
        nome: j['n'] as String,
        dia: j['dia'] as String,
        materiaId: j['mat'] as String?,
      );
}

/// Tempo estudado de uma vez.
class RegistroEstudo {
  final String id;
  String materiaId;
  String dia;
  int minutos;
  RegistroEstudo(
      {required this.id,
      required this.materiaId,
      required this.dia,
      required this.minutos});

  Map<String, dynamic> toJson() =>
      {'id': id, 'mat': materiaId, 'dia': dia, 'min': minutos};
  factory RegistroEstudo.fromJson(Map<String, dynamic> j) => RegistroEstudo(
        id: j['id'] as String,
        materiaId: j['mat'] as String,
        dia: j['dia'] as String,
        minutos: (j['min'] as num).toInt(),
      );
}

/// Algo estudado que volta para revisão.
class Assunto {
  /// Dias até a próxima revisão, a cada vez que a pessoa lembra.
  static const intervalos = [1, 7, 15, 30];

  final String id;
  String materiaId;
  String nome;

  /// Revisões lembradas em seguida.
  int etapa;

  /// Dia da próxima revisão. Null = fixado.
  String? proxima;
  Assunto(
      {required this.id,
      required this.materiaId,
      required this.nome,
      this.etapa = 0,
      required this.proxima});

  factory Assunto.novo(String id, String materiaId, String nome, DateTime dia) =>
      Assunto(
          id: id,
          materiaId: materiaId,
          nome: nome,
          proxima: chaveDia(maisDias(dia, intervalos.first)));

  void lembrei(DateTime hoje) {
    etapa++;
    proxima = etapa >= intervalos.length
        ? null
        : chaveDia(maisDias(hoje, intervalos[etapa]));
  }

  void esqueci(DateTime hoje) {
    etapa = 0;
    proxima = chaveDia(maisDias(hoje, intervalos.first));
  }

  Map<String, dynamic> toJson() =>
      {'id': id, 'mat': materiaId, 'n': nome, 'et': etapa, 'prox': proxima};
  factory Assunto.fromJson(Map<String, dynamic> j) => Assunto(
        id: j['id'] as String,
        materiaId: j['mat'] as String,
        nome: j['n'] as String,
        etapa: (j['et'] as num).toInt(),
        proxima: j['prox'] as String?,
      );
}

/// Guarda a hora de início: continua certo mesmo com o app fechado.
class Cronometro {
  static const foco = Duration(minutes: 25);
  static const ciclo = Duration(minutes: 30);

  final String materiaId;
  final String dia;
  final bool pausas;

  /// Tempo antes da última pausa manual, em milissegundos.
  int acumulado;

  /// Quando voltou a contar. Null = pausado.
  int? desde;
  Cronometro(
      {required this.materiaId,
      required this.dia,
      this.pausas = false,
      this.acumulado = 0,
      required this.desde});

  factory Cronometro.iniciar(String materiaId, DateTime agora,
          {bool pausas = false}) =>
      Cronometro(
          materiaId: materiaId,
          dia: chaveDia(agora),
          pausas: pausas,
          desde: agora.millisecondsSinceEpoch);

  bool get rodando => desde != null;

  Duration corrido(DateTime agora) => Duration(
      milliseconds: acumulado +
          (desde == null
              ? 0
              : math.max(0, agora.millisecondsSinceEpoch - desde!)));

  void pausar(DateTime agora) {
    acumulado = corrido(agora).inMilliseconds;
    desde = null;
  }

  void continuar(DateTime agora) => desde ??= agora.millisecondsSinceEpoch;

  /// No modo 25/5, se agora é hora de descansar e quanto falta na fase.
  (bool descanso, Duration falta) fase(DateTime agora) {
    final r = corrido(agora).inMilliseconds % ciclo.inMilliseconds;
    final descanso = r >= foco.inMilliseconds;
    return (
      descanso,
      Duration(
          milliseconds: (descanso ? ciclo : foco).inMilliseconds - r)
    );
  }

  /// Instante, em milissegundos, em que o primeiro bloco teria começado sem
  /// pausas. É o que o Android usa para avisar. 0 = não há bloco contando.
  int inicioBlocos(DateTime agora) => pausas && rodando
      ? agora.millisecondsSinceEpoch - corrido(agora).inMilliseconds
      : 0;

  /// Só o tempo de estudo, sem os descansos de 5 minutos.
  Duration estudado(DateTime agora) {
    final t = corrido(agora).inMilliseconds;
    if (!pausas) return Duration(milliseconds: t);
    final c = ciclo.inMilliseconds, f = foco.inMilliseconds;
    return Duration(milliseconds: t ~/ c * f + math.min(t % c, f));
  }

  Map<String, dynamic> toJson() => {
        'mat': materiaId,
        'dia': dia,
        'foco': pausas,
        'ac': acumulado,
        'desde': desde,
      };
  factory Cronometro.fromJson(Map<String, dynamic> j) => Cronometro(
        materiaId: j['mat'] as String,
        dia: j['dia'] as String,
        pausas: j['foco'] as bool,
        acumulado: (j['ac'] as num).toInt(),
        desde: (j['desde'] as num?)?.toInt(),
      );
}

class DadosEstudos {
  List<Materia> materias;
  List<Prova> provas;
  List<RegistroEstudo> registros;
  List<Assunto> assuntos;
  Cronometro? cronometro;
  DadosEstudos(
      {List<Materia>? materias,
      List<Prova>? provas,
      List<RegistroEstudo>? registros,
      List<Assunto>? assuntos,
      this.cronometro})
      : materias = materias ?? [],
        provas = provas ?? [],
        registros = registros ?? [],
        assuntos = assuntos ?? [];

  Map<String, dynamic> toJson() => {
        'materias': materias.map((e) => e.toJson()).toList(),
        'provas': provas.map((e) => e.toJson()).toList(),
        'registros': registros.map((e) => e.toJson()).toList(),
        'assuntos': assuntos.map((e) => e.toJson()).toList(),
        if (cronometro != null) 'crono': cronometro!.toJson(),
      };

  factory DadosEstudos.fromJson(Map<String, dynamic> j) {
    List<T> l<T>(String k, T Function(Map<String, dynamic>) f) => [
          for (final e in j[k] as List? ?? const [])
            f(Map<String, dynamic>.from(e as Map)),
        ];
    return DadosEstudos(
      materias: l('materias', Materia.fromJson),
      provas: l('provas', Prova.fromJson),
      registros: l('registros', RegistroEstudo.fromJson),
      assuntos: l('assuntos', Assunto.fromJson),
      cronometro: j['crono'] == null
          ? null
          : Cronometro.fromJson(Map<String, dynamic>.from(j['crono'] as Map)),
    );
  }

  /// Apaga a matéria com o tempo e os assuntos dela. As provas ficam.
  void apagarMateria(String id) {
    materias.removeWhere((m) => m.id == id);
    registros.removeWhere((r) => r.materiaId == id);
    assuntos.removeWhere((a) => a.materiaId == id);
    for (final p in provas) {
      if (p.materiaId == id) p.materiaId = null;
    }
    if (cronometro?.materiaId == id) cronometro = null;
  }
}

class SugestaoEstudo {
  final Materia? materia;
  final Assunto? revisao;
  final String motivo;
  const SugestaoEstudo(this.motivo, {this.materia, this.revisao});
}

/// Contas sobre os estudos num dia.
class Estudos {
  final DadosEstudos d;
  final DateTime hoje;
  Estudos(this.d, this.hoje);

  DateTime get segunda => maisDias(hoje, 1 - hoje.weekday);

  Materia? materia(String? id) {
    for (final m in d.materias) {
      if (m.id == id) return m;
    }
    return null;
  }

  /// Minutos numa semana; sem matéria, soma todas.
  int minutosSemana(DateTime ini, [String? materiaId]) {
    var v = 0;
    for (final r in d.registros) {
      if (materiaId != null && r.materiaId != materiaId) continue;
      final n = diasEntre(ini, DateTime.parse(r.dia));
      if (n >= 0 && n < 7) v += r.minutos;
    }
    return v;
  }

  List<(DateTime, int)> semanas(int n) => [
        for (var i = n - 1; i >= 0; i--)
          (
            maisDias(segunda, -7 * i),
            minutosSemana(maisDias(segunda, -7 * i))
          ),
      ];

  /// Dias seguidos com estudo. Hoje sem estudo ainda não quebra.
  int get sequencia {
    final dias = {for (final r in d.registros) r.dia};
    var n = 0;
    for (var i = dias.contains(chaveDia(hoje)) ? 0 : 1;
        dias.contains(chaveDia(maisDias(hoje, -i)));
        i++) {
      n++;
    }
    return n;
  }

  /// Revisões de hoje e atrasadas, da mais antiga para a mais nova.
  List<Assunto> get paraRevisar {
    final k = chaveDia(hoje);
    return d.assuntos
        .where((a) => a.proxima != null && a.proxima!.compareTo(k) <= 0)
        .toList()
      ..sort((a, b) => a.proxima!.compareTo(b.proxima!));
  }

  /// Revisões marcadas para um dia. As atrasadas aparecem em hoje.
  List<Assunto> revisoesEm(DateTime dia) {
    final n = diasEntre(hoje, dia);
    if (n < 0) return const [];
    if (n == 0) return paraRevisar;
    final k = chaveDia(dia);
    return d.assuntos.where((a) => a.proxima == k).toList();
  }

  List<Prova> provasEm(DateTime dia) {
    final k = chaveDia(dia);
    return d.provas.where((p) => p.dia == k).toList();
  }

  /// O que o aviso diário conta num dia: revisões que já estarão vencidas.
  int vencidasEm(DateTime dia) {
    final k = chaveDia(dia);
    return d.assuntos
        .where((a) => a.proxima != null && a.proxima!.compareTo(k) <= 0)
        .length;
  }

  /// "prova hoje", "prova amanhã" ou vazio.
  String avisoProva(DateTime dia) => provasEm(dia).isNotEmpty
      ? 'prova hoje'
      : provasEm(maisDias(dia, 1)).isNotEmpty
          ? 'prova amanhã'
          : '';

  int diasPara(Prova p) => diasEntre(hoje, DateTime.parse(p.dia));

  List<Prova> get proximasProvas => d.provas
      .where((p) => diasPara(p) >= 0)
      .toList()
    ..sort((a, b) => a.dia.compareTo(b.dia));

  /// Dias até a prova mais próxima que cobra a matéria.
  int? provaDe(String materiaId) {
    for (final p in proximasProvas) {
      if (p.materiaId == null || p.materiaId == materiaId) return diasPara(p);
    }
    return null;
  }

  /// Minutos que faltam na semana, com peso 3 na semana da prova e 2 no mês.
  /// Com a prova na porta, a matéria entra mesmo com a meta batida.
  int prioridade(Materia m) {
    final falta = math.max(0, m.metaMin - minutosSemana(segunda, m.id));
    final dias = provaDe(m.id);
    if (dias == null || dias > 30) return falta;
    if (dias > 7) return falta * 2;
    return math.max(30, falta) * 3;
  }

  SugestaoEstudo? get sugestao {
    final r = paraRevisar;
    if (r.isNotEmpty) {
      return SugestaoEstudo(
          r.length == 1
              ? 'Uma revisão está no dia.'
              : '${r.length} revisões estão no dia. Comece por esta.',
          materia: materia(r.first.materiaId),
          revisao: r.first);
    }
    Materia? melhor;
    var maior = 0;
    for (final m in d.materias) {
      final v = prioridade(m);
      if (v > maior) {
        maior = v;
        melhor = m;
      }
    }
    if (melhor == null) return null;
    final dias = provaDe(melhor.id);
    final falta = melhor.metaMin - minutosSemana(segunda, melhor.id);
    return SugestaoEstudo(
        [
          if (falta > 0) 'Faltam ${duracao(falta)} para a meta da semana.',
          if (dias != null && dias <= 30)
            dias == 0
                ? 'A prova é hoje.'
                : 'Prova em $dias ${dias == 1 ? 'dia' : 'dias'}.',
        ].join(' '),
        materia: melhor);
  }
}

/// 45 -> "45 min", 90 -> "1 h 30"
String duracao(int min) => min < 60
    ? '$min min'
    : '${min ~/ 60} h${min % 60 == 0 ? '' : ' ${(min % 60).toString().padLeft(2, '0')}'}';
