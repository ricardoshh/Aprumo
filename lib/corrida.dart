import 'dart:math' as math;

import 'modelos.dart';
import 'motor.dart';

/// Sem corrida com GPS, supõe um trote leve: 7 min 30 s por km.
const ritmoPadrao = 450;

/// 370 -> "6 minutos e 10 segundos"
String tempoFalado(int s) {
  final m = s ~/ 60;
  final r = s % 60;
  return [
    if (m > 0) m == 1 ? '1 minuto' : '$m minutos',
    if (r > 0 || m == 0) r == 1 ? '1 segundo' : '$r segundos',
  ].join(' e ');
}

/// O que a voz diz ao fechar um quilômetro. [parciais] tem todos, o último é o
/// que acabou. [total] em km só quando a corrida foi retomada.
String falaKm(List<int> parciais, {double? total}) {
  final agora = parciais.last;
  final n = parciais.length;
  final inicio = total != null
      ? '${total.toStringAsFixed(1).replaceAll('.', ',')} quilômetros no total. '
          'O último em ${tempoFalado(agora)}.'
      : '$n ${n == 1 ? 'quilômetro' : 'quilômetros'}. '
          '${n == 1 ? 'Feito' : 'O último'} em ${tempoFalado(agora)}.';
  if (n < 2) return inicio;
  final dif = agora - parciais[n - 2];
  if (dif.abs() < 3) return '$inicio Mesmo ritmo do anterior.';
  return '$inicio ${tempoFalado(dif.abs())} mais '
      '${dif < 0 ? 'rápido' : 'lento'} que o anterior.';
}

/// Pontos "lat,lon" do percurso.
List<(double, double)> lerPontos(String texto) {
  final out = <(double, double)>[];
  for (final x in texto.split(';')) {
    final v = x.split(',').map(double.tryParse).toList();
    if (v.length == 2 && v[0] != null && v[1] != null) {
      out.add((v[0]!, v[1]!));
    }
  }
  return out;
}

double metrosEntre((double, double) a, (double, double) b) {
  const r = math.pi / 180;
  final x = (b.$2 - a.$2) * r * math.cos((a.$1 + b.$1) / 2 * r);
  final y = (b.$1 - a.$1) * r;
  return math.sqrt(x * x + y * y) * 6371000;
}

/// Índice do ponto em que cada quilômetro se completa.
List<int> marcasKm(List<(double, double)> p) {
  final out = <int>[];
  var soma = 0.0;
  for (var i = 1; i < p.length; i++) {
    soma += metrosEntre(p[i - 1], p[i]);
    // Os pontos ficam a 25 m: aceita metade disso de erro.
    while (soma >= (out.length + 1) * 1000 - 12.5) {
      out.add(i);
    }
  }
  return out;
}

/// 2.25 -> "2,25 km", 2.2 -> "2,2 km"
String kmCurto(double v) {
  final t = v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  return '${t.replaceAll('.', ',')} km';
}

/// Começo do título do treino longo. É por ele que se acha o que já foi feito.
const tituloLongo = 'Longo da semana';

/// Próxima distância depois da atual. Null se já é a maior.
double? proximaMeta(double atual) {
  for (final v in const [3.0, 5.0, 10.0, 15.0, 21.1, 42.2]) {
    if (v > atual + 0.005) return v;
  }
  return null;
}

class SemanaMeta {
  final int numero;

  /// Corrida mais longa da semana, em km.
  final double km;
  final bool leve;
  const SemanaMeta(this.numero, this.km, this.leve);
}

/// Estimativa do que a pessoa corre hoje e do caminho até a meta.
extension MetaCorrida on Motor {
  List<Sessao> get corridas =>
      d.sessoes.where((s) => s.tipo == TipoTreino.corrida && s.km > 0).toList();

  bool get temMetaCorrida => p.metaKm > 0;

  /// Segundos por km: o do meio entre os quilômetros das últimas 6 semanas.
  /// Null sem corrida com GPS.
  int? ritmoMedido(DateTime hoje) {
    final l = [
      for (final s in corridas)
        if (diasEntre(DateTime.parse(s.dia), hoje) <= 42) ...s.parciais,
    ]..sort();
    return l.isEmpty ? null : l[l.length ~/ 2].clamp(200, 1200);
  }

  /// Quanto do fôlego sobra depois de um tempo sem correr: perde 8% por semana
  /// a partir da segunda, até 40%.
  double fatorPausa(DateTime hoje) {
    Sessao? ultima;
    for (final s in d.sessoes) {
      if (s.tipo == TipoTreino.corrida) ultima = s;
    }
    if (ultima == null) return 1;
    final semanas = diasEntre(DateTime.parse(ultima.dia), hoje) ~/ 7 - 1;
    return semanas <= 0 ? 1 : math.max(0.6, 1 - 0.08 * semanas);
  }

  /// Km que aguenta correr sem parar, pelo fôlego aprendido nos treinos.
  double kmHoje(DateTime hoje) =>
      (d.capacidades['corrida']?.valor ?? 1.0) *
      fatorPausa(hoje) *
      60 /
      (ritmoMedido(hoje) ?? ritmoPadrao);

  /// A meta muda os treinos de corrida.
  bool get metaNoTreino => temMetaCorrida && p.ajustaCorrida && !modoLeve;

  /// Semana do plano, a partir de 1, de segunda a domingo.
  int semanaDaMeta(DateTime hoje) {
    if (p.metaDesde.isEmpty) return 1;
    final n =
        diasEntre(segundaDe(DateTime.parse(p.metaDesde)), segundaDe(hoje)) ~/ 7;
    return math.max(0, n) + 1;
  }

  bool metaAlcancada(DateTime hoje) =>
      temMetaCorrida && kmHoje(hoje) >= p.metaKm - 0.005;

  /// O longo já feito nesta semana, pelo menos pela metade.
  Sessao? longoFeito(DateTime hoje) {
    final ini = segundaDe(hoje);
    for (final s in d.sessoes) {
      final n = diasEntre(ini, DateTime.parse(s.dia));
      if (n >= 0 &&
          n < 7 &&
          s.razao >= 0.5 &&
          s.titulo.startsWith(tituloLongo)) {
        return s;
      }
    }
    return null;
  }

  /// O longo fica na última corrida da semana.
  bool longoHoje(DateTime hoje) {
    if (!metaNoTreino || longoFeito(hoje) != null) return false;
    for (var i = hoje.weekday + 1; i <= 7; i++) {
      if (p.plano[i]?.contains(TipoTreino.corrida) ?? false) return false;
    }
    return true;
  }

  /// Km do longo desta semana. Depois da meta, mantém a distância dela.
  double alvoDoLongo(DateTime hoje) {
    final n = semanaDaMeta(hoje);
    final l = previsao(hoje, p.metaKm, de: n);
    if (l.isNotEmpty) return l.first.km;
    return p.metaKm * (n % 4 == 0 ? 0.75 : 1);
  }

  /// Minutos por treino para o longo de [km] caber, com aquecimento.
  int minutosPara(double km, DateTime hoje) =>
      (km * (ritmoMedido(hoje) ?? ritmoPadrao) / 60).ceil() + 10;

  bool _poupar(DateTime hoje) => restricoes(hoje).contains('impacto');

  /// Semana a semana até a meta, da semana [de] em diante. Parte sempre do que
  /// a pessoa aguenta hoje: se faltou, recua; se evoluiu, adianta. Sobe 10% ou
  /// 250 m, o que for maior (nunca mais de 30%); com joelho, tornozelo ou peso
  /// a poupar, metade. Toda quarta semana alivia.
  /// Vazia se já chega lá, ou se só caminhada está liberada.
  List<SemanaMeta> previsao(DateTime hoje, double meta, {int de = 1}) {
    if (modoLeve) return const [];
    final poupar = _poupar(hoje);
    final out = <SemanaMeta>[];
    var km = kmHoje(hoje);
    for (var n = de; km < meta - 0.005 && out.length < 104; n++) {
      if (n % 4 == 0) {
        out.add(SemanaMeta(n, km * 0.75, true));
        continue;
      }
      final sobe = math.max(km * 0.1, math.min(0.25, km * 0.3));
      km = math.min(meta, km + (poupar ? sobe / 2 : sobe));
      out.add(SemanaMeta(n, km, false));
    }
    return out;
  }

  /// Corrida com a maior distância já registrada.
  Sessao? get maiorCorrida {
    Sessao? m;
    for (final s in corridas) {
      if (m == null || s.km > m.km) m = s;
    }
    return m;
  }
}
