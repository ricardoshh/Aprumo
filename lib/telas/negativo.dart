import 'package:flutter/material.dart';

import '../armazem.dart';
import '../financas.dart';
import '../widgets/comuns.dart';
import 'financas_formularios.dart';

/// Troca entre as duas visões de um mês que fecha negativo.
class EscolhaNegativo extends StatelessWidget {
  final Armazem armazem;
  const EscolhaNegativo({super.key, required this.armazem});

  @override
  Widget build(BuildContext context) {
    final f = armazem.dados.financas;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Quando um mês fecha no negativo',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: false, label: Text('Se não pagar')),
              ButtonSegment(value: true, label: Text('Se pagar')),
            ],
            selected: {f.sePagar},
            onSelectionChanged: (s) {
              f.sePagar = s.first;
              armazem.salvar();
            },
          ),
          const SizedBox(height: 6),
          Text(f.sePagar
              ? 'Você cobre o que faltou e o mês seguinte começa do zero.'
              : 'O que faltou acumula para o mês seguinte.'),
        ],
      ),
    );
  }
}

/// Registra que o negativo do mês passado foi coberto de verdade.
Future<void> cobrirNegativo(BuildContext context, Armazem armazem) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _Cobrir(armazem: armazem),
    );

class _Cobrir extends StatefulWidget {
  final Armazem armazem;
  const _Cobrir({required this.armazem});

  @override
  State<_Cobrir> createState() => _CobrirState();
}

class _CobrirState extends State<_Cobrir> {
  DadosFinanceiros get f => widget.armazem.dados.financas;
  late final Caixa _x = Caixa(f, DateTime.now());
  late final int _falta = -_x.resumo(_x.mesAtual).anterior;
  late final _valor = TextEditingController(
      text: reais(_falta).replaceFirst(r'R$ ', ''));
  late final List<Conta> _contas = f.contas.where((c) => c.soma).toList()
    ..sort((a, b) => _x.saldoConta(a).compareTo(_x.saldoConta(b)));
  late String _conta = _contas.first.id;
  String? _erro;

  @override
  void dispose() {
    _valor.dispose();
    super.dispose();
  }

  void _ok() {
    final v = lerReais(_valor.text);
    if (v == null || v <= 0) {
      setState(() => _erro = 'Exemplo: 300,00');
      return;
    }
    _x.cobrirNegativo(_x.mesAtual, v, _conta, novoId());
    widget.armazem.salvar();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final antes = nomesMes[(_x.mesAtual - 1) % 12].toLowerCase();
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            24, 0, 24, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Paguei o negativo de $antes', style: t.headlineSmall),
            const SizedBox(height: 12),
            CampoValor(_valor,
                rotulo: 'Quanto pagou',
                erro: _erro,
                ajuda: 'Faltaram ${reais(_falta)}. Se pagou só uma parte, o '
                    'resto continua acumulando.'),
            const SizedBox(height: 16),
            Text('Entrou em', style: t.titleMedium),
            Wrap(
              spacing: 8,
              children: [
                for (final c in _contas)
                  ChoiceChip(
                      showCheckmark: false,
                      avatar: Icon(iconeConta(c.tipo), size: 18),
                      label: Text(c.nome),
                      selected: _conta == c.id,
                      onSelected: (_) => setState(() => _conta = c.id)),
              ],
            ),
            const SizedBox(height: 8),
            Text('O saldo da conta sobe nesse valor. Fica anotado no último '
                'dia de $antes.'),
            const SizedBox(height: 20),
            FilledButton(onPressed: _ok, child: const Text('Salvar')),
          ],
        ),
      ),
    );
  }
}
