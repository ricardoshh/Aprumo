import 'package:flutter/material.dart';

import '../armazem.dart';
import '../motor.dart';
import '../recompensas.dart';
import '../widgets/boneco.dart';
import '../widgets/comuns.dart';
import 'hoje.dart';

/// Caminho dos níveis e as recompensas de cada um.
class TelaTrilha extends StatelessWidget {
  final Armazem armazem;
  const TelaTrilha({super.key, required this.armazem});

  void _usar(Premio p) {
    final perfil = armazem.perfil!;
    if (p.ehCor) {
      perfil.tema = perfil.tema == p.id ? 'pista' : p.id;
    } else {
      perfil.item = perfil.item == p.id ? '' : p.id;
    }
    armazem.salvar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Níveis e recompensas')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: armazem,
          builder: (context, _) {
            final m = armazem.motor;
            final t = Theme.of(context).textTheme;
            final cores = Theme.of(context).colorScheme;
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                Container(
                  height: 210,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                      color: cores.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(28)),
                  child: Center(
                      child: Boneco('marcha', fundo: cores.surfaceContainerLow)),
                ),
                const SizedBox(height: 16),
                CartaoNivel(motor: m),
                const SizedBox(height: 16),
                Text(
                    'Ganhe pontos treinando, completando a semana '
                    '(+${Motor.bonusSemana}), registrando o peso (+10) e '
                    'refazendo o teste do mês (+50). Toque num prêmio liberado '
                    'para usar.',
                    style: t.bodyLarge),
                const SizedBox(height: 20),
                for (var n = 1; n <= titulosNivel.length; n++)
                  _degrau(context, n, m),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _degrau(BuildContext context, int n, Motor m) {
    final t = Theme.of(context).textTheme;
    final cores = Theme.of(context).colorScheme;
    final aberto = m.nivel >= n;
    final perfil = armazem.perfil!;
    final premios = premios_.where((p) => p.nivel == n).toList();
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 56,
            child: Column(
              children: [
                SeloNivel(n, tamanho: 52, aceso: aberto),
                if (n < titulosNivel.length)
                  Expanded(
                    child: Container(
                      width: 6,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                          color: m.nivel > n
                              ? cores.tertiary
                              : cores.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titulosNivel[n - 1],
                      style: t.titleLarge?.copyWith(
                          color: aberto ? null : cores.onSurfaceVariant)),
                  Text(
                      m.nivel == n
                          ? 'Você está aqui, com ${m.pontos} pontos'
                          : '${Motor.pontosDoNivel(n)} pontos',
                      style: t.bodyMedium),
                  for (final p in premios)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: _CartaoPremio(
                        premio: p,
                        aberto: aberto,
                        emUso: perfil.tema == p.id || perfil.item == p.id,
                        aoTocar: aberto ? () => _usar(p) : null,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CartaoPremio extends StatelessWidget {
  final Premio premio;
  final bool aberto;
  final bool emUso;
  final VoidCallback? aoTocar;
  const _CartaoPremio(
      {required this.premio,
      required this.aberto,
      required this.emUso,
      required this.aoTocar});

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final fundo = emUso ? cores.primaryContainer : cores.surfaceContainerLow;
    final texto = emUso ? cores.onPrimaryContainer : null;
    return Material(
      color: fundo,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: aoTocar,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              AmostraPremio(premio, fundo: fundo),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(premio.nome,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(color: texto)),
                    Text(
                        style: TextStyle(color: texto),
                        emUso
                        ? 'Em uso. Toque para tirar.'
                        : aberto
                            ? 'Liberado. Toque para usar.'
                            : 'Chega no nível ${premio.nivel}'),
                  ],
                ),
              ),
              if (!aberto)
                Icon(Icons.lock_outline, color: cores.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

/// Miniatura do prêmio: a cor, ou o boneco vestindo o item.
class AmostraPremio extends StatelessWidget {
  final Premio premio;
  final Color fundo;
  const AmostraPremio(this.premio, {super.key, required this.fundo});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 72,
        height: 65,
        child: premio.ehCor
            ? Center(
                child: CircleAvatar(
                    radius: 24, backgroundColor: coresTema[premio.id]))
            : ColoredBox(
                color: Theme.of(context).colorScheme.surface,
                child: Boneco('andar', item: premio.id, parado: true)),
      );
}

/// Grade de medalhas.
class Medalhas extends StatelessWidget {
  final List<Conquista> conquistas;
  const Medalhas(this.conquistas, {super.key});

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Column(
      children: [
        for (final c in conquistas)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              children: [
                SizedBox(
                  width: 56,
                  height: 56,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.expand(
                        child: CircularProgressIndicator(
                          value: (c.tem / c.precisa).clamp(0.0, 1.0),
                          strokeWidth: 5,
                          strokeCap: StrokeCap.round,
                          backgroundColor: cores.surfaceContainerHighest,
                        ),
                      ),
                      Icon(
                          c.obtida
                              ? Icons.emoji_events
                              : Icons.emoji_events_outlined,
                          color: c.obtida
                              ? cores.primary
                              : cores.onSurfaceVariant),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.nome, style: t.titleMedium),
                      Text(c.como, style: t.bodyMedium),
                    ],
                  ),
                ),
                Text(c.obtida
                    ? 'Obtida'
                    : '${numero(c.tem.toDouble())} de ${c.precisa}'),
              ],
            ),
          ),
      ],
    );
  }
}
