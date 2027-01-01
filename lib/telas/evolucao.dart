import 'package:flutter/material.dart';

import '../armazem.dart';
import '../modelos.dart';
import '../motor.dart';
import '../widgets/comuns.dart';
import '../widgets/grafico.dart';
import '../widgets/trajeto.dart';
import 'dialogos.dart';
import 'fim_treino.dart';
import 'hoje.dart';
import 'trilha.dart';

class TelaEvolucao extends StatelessWidget {
  final Armazem armazem;
  const TelaEvolucao({super.key, required this.armazem});

  void _corrida(BuildContext context, Sessao s) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (c) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${s.titulo}, ${diaFalado(s.dia).toLowerCase()}',
                    style: Theme.of(c).textTheme.headlineSmall),
                Text('${s.km.toStringAsFixed(2).replaceAll('.', ',')} km em '
                    '${s.minutos} min'),
                const SizedBox(height: 12),
                Trajeto(s.pontosGps),
                const SizedBox(height: 12),
                for (var i = 0; i < s.parciais.length; i++)
                  Text('${i + 1}º km: ${ritmo(s.parciais[i])} min',
                      style: Theme.of(c).textTheme.bodyLarge),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final d = armazem.dados;
    final m = armazem.motor;
    final t = Theme.of(context).textTheme;
    final cores = Theme.of(context).colorScheme;
    final hoje = DateTime.now();

    final pesos = d.pesos.length > 30
        ? d.pesos.sublist(d.pesos.length - 30)
        : d.pesos;
    final dif = d.pesos.last.kg - d.pesos.first.kg;

    // Minutos nas últimas 8 semanas, começando na segunda-feira.
    final segunda = maisDias(hoje, 1 - hoje.weekday);
    final semanas = <Ponto>[];
    for (var i = 7; i >= 0; i--) {
      final ini = maisDias(segunda, -7 * i);
      var soma = 0;
      for (final s in d.sessoes) {
        final n = diasEntre(ini, DateTime.parse(s.dia));
        if (n >= 0 && n < 7) soma += s.minutos;
      }
      semanas.add(Ponto(diaCurto(chaveDia(ini)), soma.toDouble()));
    }
    final av = d.avaliacoes;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      children: [
        Text(
            '${d.sessoes.length} treinos, ${numero(m.kmTotal)} km, '
            '${m.pontos} pontos',
            style: t.bodyLarge),
        const SizedBox(height: 16),
        CartaoNivel(
          motor: m,
          aoTocar: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => TelaTrilha(armazem: armazem))),
        ),
        const TituloSecao('Peso'),
        Text(
            d.pesos.length < 2
                ? '${numero(d.pesos.last.kg)} kg. O gráfico aparece a partir '
                    'da segunda pesagem.'
                : '${numero(d.pesos.last.kg)} kg, '
                    '${dif == 0 ? 'sem mudança' : '${numero(dif.abs())} kg ${dif < 0 ? 'a menos' : 'a mais'}'} '
                    'desde ${diaCurto(d.pesos.first.dia)}',
            style: t.bodyLarge),
        if (pesos.length >= 2) ...[
          const SizedBox(height: 12),
          Grafico(
            pontos: [for (final p in pesos) Ponto(diaCurto(p.dia), p.kg)],
            unidade: 'kg',
            barras: false,
          ),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => pedirPeso(context, armazem),
            icon: const Icon(Icons.add),
            label: const Text('Registrar peso'),
          ),
        ),
        const TituloSecao('Minutos de treino por semana'),
        if (d.sessoes.isEmpty)
          Text('Aparece depois do primeiro treino.', style: t.bodyLarge)
        else
          Grafico(pontos: semanas, unidade: 'min', barras: true, rotulo: 'Semana de '),
        const TituloSecao('Testes'),
        for (final a in av.reversed.take(6))
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(diaCurto(a.dia)),
            subtitle: Text('Corrida ${a.corridaMin} min, '
                'flexões ${a.flexoes}, barras ${a.barras}, '
                'agachamentos ${a.agachamentos}, prancha ${a.pranchaSeg} s'),
          ),
        const TituloSecao('Conquistas'),
        Medalhas(m.conquistas(hoje)),
        const TituloSecao('Histórico'),
        if (d.sessoes.isEmpty)
          Text('Nenhum treino ainda. Comece pela aba Hoje.',
              style: t.bodyLarge),
        for (final s in d.sessoes.reversed.take(60))
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(iconeTreino(s.tipo)),
            title: Text('${diaCurto(s.dia)}  ${s.titulo}'),
            subtitle: Text('${s.minutos} min'
                '${s.km > 0 ? ', ${numero(s.km)} km' : ''}, '
                '${nomeEsforco(s.esforco).toLowerCase()}, '
                '${(s.razao * 100).round()}% feito'),
            trailing: Text('+${s.pontos}'),
            onTap: s.pontosGps.contains(';') ? () => _corrida(context, s) : null,
          ),
      ],
    );
  }
}
