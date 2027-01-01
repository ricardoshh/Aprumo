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

  /// Km que aguenta correr sem parar, pelo fôlego aprendido nos treinos.
  double kmHoje(DateTime hoje) =>
      (d.capacidades['corrida']?.valor ?? 1.0) *
      60 /
      (ritmoMedido(hoje) ?? ritmoPadrao);

  bool _poupar(DateTime hoje) => restricoes(hoje).contains('impacto');

  /// Semana a semana até a meta. Sobe 10% ou 250 m, o que for maior; com
  /// joelho, tornozelo ou peso a poupar, metade. Toda quarta semana alivia.
  /// Vazia se já chega lá, ou se só caminhada está liberada.
  List<SemanaMeta> previsao(DateTime hoje, double meta) {
    if (modoLeve) return const [];
    final poupar = _poupar(hoje);
    final out = <SemanaMeta>[];
    var km = kmHoje(hoje);
    for (var n = 1; km < meta - 0.005 && n <= 104; n++) {
      if (n % 4 == 0) {
        out.add(SemanaMeta(n, km * 0.75, true));
        continue;
      }
      km = math.min(
          meta, km + math.max(km * (poupar ? 0.05 : 0.1), poupar ? 0.125 : 0.25));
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
