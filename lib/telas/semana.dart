import 'package:flutter/material.dart';

import '../armazem.dart';
import '../estudos.dart';
import '../financas.dart';
import '../modelos.dart';
import '../semana.dart';
import '../widgets/comuns.dart';
import '../widgets/grafico.dart';
import 'habitos.dart';

/// Como foi a semana, comparada com a anterior.
class TelaSemana extends StatefulWidget {
  final Armazem armazem;
  const TelaSemana({super.key, required this.armazem});

  @override
  State<TelaSemana> createState() => _TelaSemanaState();
}

class _TelaSemanaState extends State<TelaSemana> {
  // Na segunda-feira, o que interessa é a semana que acabou.
  late int _volta = DateTime.now().weekday == 1 ? 1 : 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Resumo da semana')),
        body: SafeArea(
          child: ListenableBuilder(
              listenable: widget.armazem, builder: (c, _) => _corpo(c)),
        ),
      );

  Widget _corpo(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cores = Theme.of(context).colorScheme;
    final hoje = DateTime.now();
    final f = widget.armazem.dados.financas;
    final s = Semana(widget.armazem.motor, hoje,
        dia: maisDias(hoje, -7 * _volta));
    final a = s.anterior;
    String r(int v) => f.ocultar ? r'R$ ••••' : reais(v);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        Row(
          children: [
            IconButton(
                tooltip: 'Semana anterior',
                onPressed: () => setState(() => _volta++),
                icon: const Icon(Icons.chevron_left)),
            Expanded(
              child: Text(
                  '${diaCurto(chaveDia(s.ini))} a ${diaCurto(chaveDia(s.fim))}',
                  textAlign: TextAlign.center,
                  style: t.titleLarge),
            ),
            IconButton(
                tooltip: 'Próxima semana',
                onPressed: _volta > 0 ? () => setState(() => _volta--) : null,
                icon: const Icon(Icons.chevron_right)),
          ],
        ),
        const SizedBox(height: 12),
        if (s.vazia)
          Text('Nada registrado nesta semana.',
              textAlign: TextAlign.center, style: t.bodyLarge)
        else ...[
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                color: cores.primaryContainer,
                borderRadius: BorderRadius.circular(28)),
            child: DefaultTextStyle.merge(
              style: TextStyle(color: cores.onPrimaryContainer, fontSize: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.emCurso ? 'Seu foco agora' : 'Foco da semana seguinte',
                      style: t.titleLarge
                          ?.copyWith(color: cores.onPrimaryContainer)),
                  const SizedBox(height: 6),
                  Text(s.proximoFoco),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _linha(
              Icons.fitness_center,
              'Treino',
              s.diasPrevistos > 0
                  ? '${s.diasFeitos} de ${s.diasPrevistos} dias'
                  : '${s.sessoes.length} treinos',
              '${s.minutos} min${s.km > 0 ? ' e ${numero(s.km)} km' : ''}',
              _dif(s.minutos, a.minutos, (v) => '$v min')),
          _linha(
              Icons.bedtime_outlined,
              'Sono',
              s.sono == 0 ? 'Sem registro' : horas(s.sono),
              'por noite, em média',
              _dif(s.sono, a.sono, (v) => horas(v))),
          _linha(
              Icons.water_drop_outlined,
              'Água',
              s.agua == 0 ? 'Sem registro' : litros(s.agua),
              'por dia; meta batida em ${s.diasMetaAgua} '
                  '${s.diasMetaAgua == 1 ? 'dia' : 'dias'}',
              _dif(s.agua, a.agua, (v) => '${milhar(v)} ml')),
          _linha(
              Icons.account_balance_wallet_outlined,
              'Gastos',
              r(s.gasto),
              'compras e contas pagas',
              _dif(s.gasto, a.gasto, r)),
          if (s.estudo > 0 || a.estudo > 0)
            _linha(Icons.school_outlined, 'Estudos', duracao(s.estudo),
                'estudados', _dif(s.estudo, a.estudo, duracao)),
          _linha(Icons.checklist, 'Tarefas', '${s.tarefas}', 'concluídas',
              _dif(s.tarefas, a.tarefas, (v) => '$v')),
          if (s.minutos > 0) ...[
            const TituloSecao('Minutos de treino por dia'),
            Grafico(
              key: ValueKey(_volta),
              barras: true,
              inicial: s.emCurso ? hoje.weekday - 1 : 6,
              unidade: 'min',
              pontos: [
                for (final (i, v) in s.minutosPorDia.indexed)
                  Ponto(nomesDia[i], v.toDouble()),
              ],
            ),
          ],
        ],
      ],
    );
  }

  /// "30 min a mais que na anterior". Vazio sem o que comparar.
  String _dif(int agora, int antes, String Function(int) escrever) {
    if (agora == 0 || antes == 0) return '';
    if (agora == antes) return 'Igual à semana anterior.';
    return '${escrever((agora - antes).abs())} a '
        '${agora > antes ? 'mais' : 'menos'} que na semana anterior.';
  }

  Widget _linha(IconData icone, String nome, String valor, String nota,
      String comparacao) {
    final t = Theme.of(context).textTheme;
    final cores = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: cores.surfaceContainerLow,
            borderRadius: BorderRadius.circular(24)),
        child: Row(
          children: [
            Icon(icone, color: cores.primary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(nome, style: t.titleMedium),
                  Text(nota),
                  if (comparacao.isNotEmpty) Text(comparacao),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: Text(valor,
                  textAlign: TextAlign.end,
                  style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }
}
