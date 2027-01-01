import 'package:flutter/material.dart';

import '../armazem.dart';
import '../blocos_hoje.dart';

/// Escolhe o que aparece na tela Hoje e em que ordem.
class TelaAjustarHoje extends StatelessWidget {
  final Armazem armazem;
  const TelaAjustarHoje({super.key, required this.armazem});

  void _mover(int de, int para) {
    moverBloco(armazem.perfil!, de, para);
    armazem.salvar();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Tela Hoje')),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: armazem,
            builder: (context, _) {
              final p = armazem.perfil!;
              final l = blocosNaOrdem(p);
              return ReorderableListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                buildDefaultDragHandles: false,
                itemCount: l.length,
                onReorder: (de, para) => _mover(de, para > de ? para - 1 : para),
                header: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
                  child: Text(
                      'Ligue o que quer ver e arraste para mudar a ordem. '
                      'Treino interrompido e estudo em andamento aparecem '
                      'sempre.',
                      style: Theme.of(context).textTheme.bodyLarge),
                ),
                footer: Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: OutlinedButton(
                    onPressed: p.blocosOrdem.isEmpty && p.blocosLigados.isEmpty
                        ? null
                        : () {
                            blocosPadrao(p);
                            armazem.salvar();
                          },
                    child: const Text('Voltar ao padrão'),
                  ),
                ),
                itemBuilder: (context, i) =>
                    _linha(context, l[i], i, l.length),
              );
            },
          ),
        ),
      );

  Widget _linha(BuildContext context, BlocoHoje b, int i, int total) {
    final cores = Theme.of(context).colorScheme;
    final p = armazem.perfil!;
    final ligado = blocoLigado(p, b);
    return Padding(
      key: ValueKey(b.id),
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: cores.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: Row(
            children: [
              ReorderableDragStartListener(
                index: i,
                child: const ExcludeSemantics(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                    child: Icon(Icons.drag_indicator),
                  ),
                ),
              ),
              Expanded(
                child: Opacity(
                  opacity: ligado ? 1 : 0.6,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b.nome,
                          style: Theme.of(context).textTheme.titleMedium),
                      Text(b.texto,
                          style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Subir ${b.nome}',
                visualDensity: VisualDensity.compact,
                onPressed: i > 0 ? () => _mover(i, i - 1) : null,
                icon: const Icon(Icons.keyboard_arrow_up),
              ),
              IconButton(
                tooltip: 'Descer ${b.nome}',
                visualDensity: VisualDensity.compact,
                onPressed: i < total - 1 ? () => _mover(i, i + 1) : null,
                icon: const Icon(Icons.keyboard_arrow_down),
              ),
              Semantics(
                label: 'Mostrar ${b.nome}',
                child: Switch(
                  value: ligado,
                  onChanged: (v) {
                    p.blocosLigados[b.id] = v;
                    armazem.salvar();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
