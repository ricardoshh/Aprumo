import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../armazem.dart';
import '../foco.dart';
import '../modelos.dart';
import '../motor.dart';
import '../recompensas.dart';
import '../widgets/boneco.dart';
import '../widgets/comuns.dart';
import '../widgets/grafico.dart';
import 'configuracoes.dart';
import 'dialogos.dart';
import 'semana.dart';
import 'trilha.dart';

/// Relatório: como a pessoa está.
class TelaPerfil extends StatelessWidget {
  final Armazem armazem;
  const TelaPerfil({super.key, required this.armazem});

  @override
  Widget build(BuildContext context) {
    final p = armazem.perfil!;
    final d = armazem.dados;
    final m = armazem.motor;
    final t = Theme.of(context).textTheme;
    final cores = Theme.of(context).colorScheme;
    final hoje = DateTime.now();
    final foco = m.foco(hoje);
    final semanas = m.minutosPorSemana(hoje, 8);
    final mes = d.sessoes
        .where((s) => diasEntre(DateTime.parse(s.dia), hoje) < 28)
        .toList();
    final seq = m.sequencia(hoje);
    final dicas = m.sugestoes(hoje).take(3).toList();
    final medalhas = m.conquistas(hoje).where((c) => !c.obtida).toList()
      ..sort((a, b) => (b.tem / b.precisa).compareTo(a.tem / a.precisa));
    final pesos = d.pesos.length > 30
        ? d.pesos.sublist(d.pesos.length - 30)
        : d.pesos;
    final tipos = {
      for (final x in TipoTreino.values)
        x: mes.where((s) => s.tipo == x).length,
    };
    final maior = tipos.values.fold(0, math.max);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        _topo(context, t, cores, p, hoje),
        const SizedBox(height: 12),
        _cartaoFoco(t, cores, foco, m.motivacao(hoje)),
        const SizedBox(height: 12),
        ListTile(
          tileColor: cores.surfaceContainerLow,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          leading: Icon(Icons.insights, color: cores.primary),
          title: const Text('Resumo da semana'),
          subtitle: const Text('Comparado com a anterior'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => TelaSemana(armazem: armazem))),
        ),
        const TituloSecao('Últimos 28 dias'),
        Row(
          children: [
            _numero(t, '${mes.length}', mes.length == 1 ? 'treino' : 'treinos'),
            _numero(t, '${mes.fold(0, (a, s) => a + s.minutos)}', 'minutos'),
            _numero(t, numero(mes.fold(0.0, (a, s) => a + s.km)), 'km'),
            _numero(t, '$seq', 'seguidos'),
          ],
        ),
        const TituloSecao('Dias de treino'),
        _Calor(motor: m, hoje: hoje),
        const TituloSecao('Minutos por semana'),
        if (d.sessoes.isEmpty)
          Text('Aparece depois do primeiro treino.', style: t.bodyLarge)
        else
          Grafico(
            pontos: [
              for (final (ini, v) in semanas)
                Ponto(diaCurto(chaveDia(ini)), v.toDouble()),
            ],
            unidade: 'min',
            barras: true,
            rotulo: 'Semana de ',
          ),
        if (maior > 0) ...[
          const TituloSecao('O que você mais treina'),
          for (final e in tipos.entries)
            if (e.value > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Icon(iconeTreino(e.key)),
                    const SizedBox(width: 12),
                    SizedBox(width: 96, child: Text(nomesTreino[e.key]!)),
                    Expanded(child: _barra(e.value / maior)),
                    SizedBox(
                        width: 36,
                        child: Text('${e.value}',
                            textAlign: TextAlign.end, style: t.titleMedium)),
                  ],
                ),
              ),
        ],
        const TituloSecao('Peso'),
        if (pesos.length >= 2)
          Grafico(
            pontos: [for (final x in pesos) Ponto(diaCurto(x.dia), x.kg)],
            unidade: 'kg',
            barras: false,
          )
        else
          Text(
              '${numero(d.pesos.last.kg)} kg. O gráfico aparece na segunda '
              'pesagem.',
              style: t.bodyLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton(
                onPressed: () => pedirPeso(context, armazem),
                child: const Text('Registrar peso')),
            OutlinedButton(
                onPressed: () => abrirTeste(context, armazem),
                child: const Text('Refazer o teste')),
          ],
        ),
        if (dicas.isNotEmpty) ...[
          const TituloSecao('O que melhorar agora'),
          for (final s in dicas)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.explore_outlined, color: cores.primary),
              title: Text(s),
            ),
        ],
        const TituloSecao('Medalhas mais perto'),
        Medalhas(medalhas.take(3).toList()),
        TextButton(
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                    builder: (_) => TelaTrilha(armazem: armazem))),
            child: const Text('Ver níveis e recompensas')),
      ],
    );
  }

  Widget _topo(BuildContext context, TextTheme t, ColorScheme cores, Perfil p,
      DateTime hoje) {
    final nivel = armazem.motor.nivel;
    final idade = p.nascimento == null
        ? null
        : Idade.entre(DateTime.parse(p.nascimento!), hoje);
    return Row(
      children: [
        SizedBox(width: 128, child: Boneco('andar', fundo: cores.surface)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(p.nome, style: t.headlineMedium),
              Text('Nível $nivel, ${tituloDoNivel(nivel)}',
                  style: t.titleMedium),
              if (idade != null) Text(idade.texto),
            ],
          ),
        ),
        IconButton.filledTonal(
          tooltip: 'Configurações',
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => TelaConfiguracoes(armazem: armazem))),
          icon: const Icon(Icons.settings_outlined),
        ),
      ],
    );
  }

  Widget _cartaoFoco(
      TextTheme t, ColorScheme cores, Foco foco, String frase) {
    final c = cores.onPrimaryContainer;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: cores.primaryContainer,
          borderRadius: BorderRadius.circular(28)),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: c, fontSize: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 104,
                  height: 104,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.expand(
                        child: CircularProgressIndicator(
                          value: (foco.nota ?? 0) / 100,
                          strokeWidth: 10,
                          strokeCap: StrokeCap.round,
                          color: c,
                          backgroundColor: c.withAlpha(45),
                        ),
                      ),
                      Text(foco.nota == null ? '?' : '${foco.nota}',
                          style: TextStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.w900,
                              color: c)),
                    ],
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Seu foco, de 0 a 100'),
                      Text(foco.titulo,
                          style: t.headlineSmall?.copyWith(color: c)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(frase,
                style: const TextStyle(fontWeight: FontWeight.w600)),
            if (foco.nota == null) ...[
              const SizedBox(height: 8),
              const Text('A nota aparece depois de 3 dias de treino previstos.'),
            ],
            for (final x in foco.partes) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                      child: Text(x.nome,
                          style:
                              const TextStyle(fontWeight: FontWeight.w700))),
                  Text('${(x.valor * 100).round()}'),
                ],
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                    minHeight: 8,
                    value: x.valor,
                    color: c,
                    backgroundColor: c.withAlpha(45)),
              ),
              const SizedBox(height: 2),
              Text(x.texto, style: const TextStyle(fontSize: 14)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _numero(TextTheme t, String valor, String nome) => Expanded(
        child: Column(
          children: [
            FittedBox(
              child: Text(valor,
                  style: t.headlineMedium
                      ?.copyWith(fontWeight: FontWeight.w900)),
            ),
            Text(nome, style: t.bodyMedium),
          ],
        ),
      );

  Widget _barra(double v) => ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: LinearProgressIndicator(minHeight: 10, value: v),
      );
}

/// Um quadrado por dia nas últimas 12 semanas.
class _Calor extends StatelessWidget {
  final Motor motor;
  final DateTime hoje;
  const _Calor({required this.motor, required this.hoje});

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final ini = maisDias(motor.segundaDe(hoje), -77);
    var dias = 0;
    Color cor(int min) => min == 0
        ? cores.surfaceContainerHighest
        : cores.primary.withAlpha(min < 20 ? 110 : (min < 40 ? 180 : 255));
    Widget quadro(DateTime dia) {
      if (diasEntre(dia, hoje) < 0) return const SizedBox();
      final min = motor.minutosEm(dia);
      if (min > 0) dias++;
      final ehHoje = diasEntre(dia, hoje) == 0;
      return DecoratedBox(
        decoration: BoxDecoration(
            color: cor(min),
            borderRadius: BorderRadius.circular(6),
            border: ehHoje
                ? Border.all(color: cores.onSurface, width: 2)
                : null),
      );
    }

    final linhas = [
      for (var s = 0; s < 7; s++)
        Row(
          children: [
            SizedBox(width: 22, child: Text(letrasDia[s])),
            for (var w = 0; w < 12; w++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: AspectRatio(
                      aspectRatio: 1, child: quadro(maisDias(ini, w * 7 + s))),
                ),
              ),
          ],
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: Column(children: linhas)),
        const SizedBox(height: 8),
        Text('$dias ${dias == 1 ? 'dia' : 'dias'} com treino em 12 semanas. '
            'Quanto mais forte a cor, mais tempo.'),
      ],
    );
  }
}
