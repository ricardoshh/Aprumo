import 'package:flutter/material.dart';

import '../armazem.dart';
import '../catalogo.dart';
import '../modelos.dart';
import '../motor.dart';
import '../recompensas.dart';
import '../widgets/boneco.dart';
import '../widgets/comuns.dart';

/// Todos os exercícios, com a evolução e as variações de cada grupo.
class TelaExercicios extends StatefulWidget {
  final Armazem armazem;
  const TelaExercicios({super.key, required this.armazem});

  @override
  State<TelaExercicios> createState() => _TelaExerciciosState();
}

class _TelaExerciciosState extends State<TelaExercicios> {
  /// null = academia.
  Familia? _f = Familia.empurrar;

  static const _curtos = <Familia?, String>{
    null: 'Academia',
    Familia.empurrar: 'Empurrar',
    Familia.pernas: 'Pernas',
    Familia.puxar: 'Puxar',
    Familia.core: 'Abdômen',
    Familia.quadril: 'Glúteos',
    Familia.metabolico: 'Fôlego',
  };

  @override
  Widget build(BuildContext context) {
    final m = widget.armazem.motor;
    final hoje = DateTime.now();
    final t = Theme.of(context).textTheme;
    final f = _f;
    final todos = catalogo.where((e) => f == null
        ? e.carga
        : e.familia == f && !e.carga);
    final atual = f == null ? null : m.atualDe(f, hoje)?.id;
    final r = m.restricoes(hoje);

    Widget linha(Exercicio e) {
      final cores = Theme.of(context).colorScheme;
      final ehAtual = e.id == atual;
      final livre = m.liberado(e, hoje, r);
      final c = (m.d.capacidades[e.id]?.valor ?? e.inicio).floor();
      final nota = ehAtual
          ? 'Nível ${e.nivel}. Você está aqui: máximo estimado de $c '
              '${e.porTempo ? 'segundos' : 'repetições'}'
          : m.p.bloqueados.contains(e.id)
              ? 'Você tirou dos treinos'
              : livre
                  ? (e.carga
                      ? ((m.d.cargas[e.id] ?? 0) > 0
                          ? 'Carga atual: ${quilos(m.d.cargas[e.id]!)}'
                          : 'Ainda sem carga definida')
                      : 'Nível ${e.nivel}')
                  : 'Fora do plano por equipamento ou restrição';
      final fundo =
          ehAtual ? cores.primaryContainer : cores.surfaceContainerLow;
      final texto = ehAtual ? cores.onPrimaryContainer : null;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: fundo,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) =>
                    TelaExercicio(armazem: widget.armazem, exercicio: e))),
            child: Opacity(
              opacity: livre ? 1 : 0.6,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    SizedBox(
                        width: 76,
                        child: Boneco(e.anim,
                            parado: true,
                            item: '',
                            fundo: fundo,
                            corpo: ehAtual ? cores.onPrimaryContainer : null,
                            cor: ehAtual ? corDestaque : null)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.nome,
                              style: t.titleMedium?.copyWith(color: texto)),
                          Text(nota,
                              style: t.bodyMedium?.copyWith(color: texto)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      children: [
        EscolhaUnica<Familia?>(
          opcoes: _curtos,
          valor: _f,
          aoMudar: (f) => setState(() => _f = f),
        ),
        TituloSecao(f == null ? 'Aparelhos e pesos livres' : 'Evolução'),
        Text(f == null ? 'As repetições sobem de 8 a 12. Depois, a carga aumenta e '
            'as repetições voltam para 8.' : 'Do mais fácil ao mais difícil. O próximo é liberado quando você '
            'domina o atual.', style: t.bodyMedium),
        const SizedBox(height: 12),
        for (final e in todos.where((e) => !e.variante)) linha(e),
        if (f != null) ...[
          const TituloSecao('Variações'),
          Text('Entram em rodízio para o treino não se repetir.',
              style: t.bodyMedium),
          const SizedBox(height: 12),
        ],
        for (final e in todos.where((e) => e.variante)) linha(e),
      ],
    );
  }
}

/// Um exercício de perto, com a demonstração e a opção de tirar do plano.
class TelaExercicio extends StatelessWidget {
  final Armazem armazem;
  final Exercicio exercicio;
  const TelaExercicio(
      {super.key, required this.armazem, required this.exercicio});

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final e = exercicio;
    return Scaffold(
      appBar: AppBar(title: Text(e.nome)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                  color: cores.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(28)),
              child: Boneco(e.anim, fundo: cores.surfaceContainerLow),
            ),
            const SizedBox(height: 20),
            ComoFazer(exercicio: e),
            const SizedBox(height: 16),
            ListenableBuilder(
              listenable: armazem,
              builder: (context, _) {
                final p = armazem.perfil!;
                return SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Usar nos meus treinos'),
                  value: !p.bloqueados.contains(e.id),
                  onChanged: (v) {
                    v ? p.bloqueados.remove(e.id) : p.bloqueados.add(e.id);
                    armazem.salvar();
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class ComoFazer extends StatelessWidget {
  final Exercicio exercicio;
  const ComoFazer({super.key, required this.exercicio});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cores = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(nomesFamilia[exercicio.familia]!,
            style: t.titleMedium?.copyWith(color: cores.primary)),
        const SizedBox(height: 12),
        for (var i = 0; i < exercicio.passos.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                    width: 26,
                    child: Text('${i + 1}.',
                        style: t.bodyLarge
                            ?.copyWith(fontWeight: FontWeight.w800))),
                Expanded(child: Text(exercicio.passos[i], style: t.bodyLarge)),
              ],
            ),
          ),
        const SizedBox(height: 4),
        Text('Evite: ${exercicio.erroComum}', style: t.bodyLarge),
      ],
    );
  }
}
