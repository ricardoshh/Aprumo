import 'package:flutter/material.dart';

import '../armazem.dart';
import '../catalogo.dart';
import '../motor.dart';
import '../widgets/boneco.dart';
import '../widgets/comuns.dart';
import '../widgets/grafico.dart';

class TelaRecordes extends StatelessWidget {
  final Armazem armazem;
  const TelaRecordes({super.key, required this.armazem});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cores = Theme.of(context).colorScheme;
    final l = armazem.motor.recordes();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
            l.isEmpty
                ? 'Suas melhores marcas aparecem aqui depois do próximo '
                    'treino.'
                : 'Sua melhor marca em cada exercício. Toque para ver a '
                    'evolução.',
            style: t.bodyLarge),
        const SizedBox(height: 16),
        for (final r in l)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: cores.surfaceContainerLow,
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: exercicio(r.id) == null
                    ? null
                    : () => _historico(context, r),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      SizedBox(
                          width: 64,
                          child: Boneco(exercicio(r.id)?.anim ?? 'correr',
                              parado: true,
                              item: '',
                              fundo: cores.surfaceContainerLow)),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(r.nome, style: t.titleMedium),
                            Text(diaFalado(r.dia), style: t.bodyMedium),
                          ],
                        ),
                      ),
                      Text(r.texto,
                          style: t.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  void _historico(BuildContext context, Recorde r) {
    final e = exercicio(r.id)!;
    final h = armazem.motor.historico(r.id);
    final ult = h.length > 30 ? h.sublist(h.length - 30) : h;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(r.nome, style: Theme.of(c).textTheme.headlineSmall),
              Text('Recorde: ${r.texto}',
                  style: Theme.of(c).textTheme.bodyLarge),
              const SizedBox(height: 16),
              if (ult.length < 2)
                const Text('O gráfico aparece a partir do segundo treino.')
              else
                Grafico(
                  pontos: [for (final x in ult) Ponto(diaCurto(x.$1), x.$2)],
                  barras: false,
                  escrever: (v) => Motor.textoMarca(e, v),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
