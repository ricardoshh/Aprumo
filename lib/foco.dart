import 'dart:math' as math;

import 'modelos.dart';
import 'motor.dart';

/// Uma parte da nota de foco. [valor] vai de 0 a 1.
class ParteFoco {
  final String nome;
  final String texto;
  final double valor;
  final int peso;
  const ParteFoco(this.nome, this.texto, this.valor, this.peso);
}

class Foco {
  /// 0 a 100, ou null enquanto não há dias suficientes.
  final int? nota;
  final List<ParteFoco> partes;
  const Foco(this.nota, this.partes);

  String get titulo => switch (nota) {
        null => 'Conhecendo você',
        >= 85 => 'Focado de verdade',
        >= 65 => 'No caminho certo',
        >= 40 => 'Pegando o ritmo',
        _ => 'Hora de retomar',
      };
}

/// Como a pessoa está nos últimos 28 dias.
extension Relatorio on Motor {
  Foco foco(DateTime hoje) {
    final criado = DateTime.parse(p.criadoEm);
    var previstos = 0, feitos = 0;
    final sono = <int>[];
    final agua = <double>[];
    for (var i = 0; i < 28; i++) {
      final dia = maisDias(hoje, -i);
      if (diasEntre(criado, dia) < 0) break;
      final d_ = d.diario[chaveDia(dia)];
      if ((d_?.sono ?? 0) > 0) sono.add(d_!.sono);
      if (i > 0 && (d_?.agua ?? 0) > 0) {
        agua.add(math.min(1, d_!.agua / metaAgua(dia)));
      }
      if (tiposDoDia(dia).isEmpty) continue;
      final fez = treinouEm(dia);
      // Hoje só conta depois de feito: o dia ainda não acabou.
      if (i == 0 && !fez) continue;
      previstos++;
      if (fez) feitos++;
    }
    final recentes = d.sessoes
        .where((s) => diasEntre(DateTime.parse(s.dia), hoje) < 28)
        .toList();
    double media(Iterable<double> l) => l.reduce((a, b) => a + b) / l.length;
    final partes = [
      if (previstos > 0)
        ParteFoco('Constância', 'Treinou em $feitos de $previstos dias do plano',
            feitos / previstos, 50),
      if (recentes.isNotEmpty)
        ParteFoco(
            'Treino completo',
            'Faz em média ${(media(recentes.map((s) => s.razao)) * 100).round()}% '
                'do que foi pedido',
            math.min(1, media(recentes.map((s) => s.razao))),
            20),
      if (sono.length >= 3)
        ParteFoco(
            'Sono',
            '${sono.where((s) => s == 3).length} noites boas em ${sono.length}',
            media(sono.map((s) => (s - 1) / 2)),
            15),
      if (agua.length >= 3)
        ParteFoco('Água', '${(media(agua) * 100).round()}% da meta, em média',
            media(agua), 15),
    ];
    if (previstos < 3) return Foco(null, partes);
    final soma = partes.fold<double>(0, (a, x) => a + x.valor * x.peso);
    final pesos = partes.fold<int>(0, (a, x) => a + x.peso);
    return Foco((soma / pesos * 100).round(), partes);
  }

  /// Minutos treinados em cada uma das últimas [n] semanas, de segunda a domingo.
  List<(DateTime, int)> minutosPorSemana(DateTime hoje, int n) {
    final segunda = segundaDe(hoje);
    final out = List.filled(n, 0);
    for (final s in d.sessoes) {
      final i =
          (diasEntre(maisDias(segunda, -7 * (n - 1)), DateTime.parse(s.dia)) / 7)
              .floor();
      if (i >= 0 && i < n) out[i] += s.minutos;
    }
    return [
      for (var i = 0; i < n; i++) (maisDias(segunda, -7 * (n - 1 - i)), out[i]),
    ];
  }

  int minutosEm(DateTime dia) => d.sessoes
      .where((s) => s.dia == chaveDia(dia))
      .fold(0, (a, s) => a + s.minutos);

  /// A frase do relatório sai do que aconteceu, não é sorteada.
  String motivacao(DateTime hoje) {
    if (d.sessoes.isEmpty) {
      return 'Seu relatório começa no primeiro treino. Comece pequeno: hoje '
          'vale mais que perfeito.';
    }
    final parado = diasEntre(DateTime.parse(d.sessoes.last.dia), hoje);
    if (parado >= 5) {
      return 'Faz $parado dias desde o último treino. Um treino curto de 20 '
          'minutos já quebra essa parada.';
    }
    final seq = sequencia(hoje);
    if (seq >= 5) {
      return '$seq dias de treino sem falhar. É assim que vira hábito.';
    }
    var antes = 0, agora = 0;
    for (final s in d.sessoes) {
      final n = diasEntre(DateTime.parse(s.dia), hoje);
      if (n < 14) {
        agora += s.minutos;
      } else if (n < 28) {
        antes += s.minutos;
      }
    }
    if (antes > 0 && agora > antes) {
      return 'Você treinou ${agora - antes} minutos a mais nas últimas 2 '
          'semanas do que nas 2 anteriores.';
    }
    if (antes > 0 && agora < antes * 0.7) {
      return 'Você treinou menos nestas 2 semanas. Escolha o próximo dia e '
          'hora agora, antes de sair desta tela.';
    }
    final perto = conquistas(hoje).where((c) => !c.obtida).toList()
      ..sort((a, b) => (b.tem / b.precisa).compareTo(a.tem / a.precisa));
    if (perto.isNotEmpty && perto.first.tem > 0) {
      return 'A próxima medalha é "${perto.first.nome}". '
          '${perto.first.como}.';
    }
    return 'Cada treino conta. Continue no seu ritmo.';
  }
}
