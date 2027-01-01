import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../armazem.dart';
import '../divisao.dart';
import '../financas.dart';
import '../modelos.dart';
import '../widgets/comuns.dart';
import 'financas_formularios.dart';

/// Quem me deve, quanto e quando pagou.
class TelaDivisao extends StatelessWidget {
  final Armazem armazem;
  const TelaDivisao({super.key, required this.armazem});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Divisão de gastos')),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: armazem,
            builder: (context, _) {
              final t = Theme.of(context).textTheme;
              final f = armazem.dados.financas;
              final l = Caixa(f, DateTime.now()).pessoas();
              final agora = l.fold<int>(0, (a, p) => a + p.agora);
              final falta = l.fold<int>(0, (a, p) => a + p.falta);
              String r(int v) => f.ocultar ? r'R$ ••••' : reais(v);
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  if (l.isEmpty)
                    Text(
                        'Ao lançar um gasto em "Entrada, parcelas e mais", '
                        'ligue "Tem parte de outra pessoa". Serve para a '
                        'conta do bar e para a compra de alguém no seu '
                        'cartão.',
                        style: t.bodyLarge)
                  else ...[
                    Text('Te devem agora', style: t.bodyLarge),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(r(agora),
                          style: t.displaySmall
                              ?.copyWith(fontWeight: FontWeight.w900)),
                    ),
                    if (falta > agora)
                      Text('${r(falta)} contando as próximas parcelas.',
                          style: t.bodyLarge),
                    const SizedBox(height: 4),
                    const Text('Essa parte não conta como gasto seu. A fatura '
                        'e a previsão usam o valor cheio, porque quem paga o '
                        'banco é você.'),
                    const SizedBox(height: 16),
                    for (final p in l)
                      _Pessoa(
                          key: ValueKey(p.nome), armazem: armazem, p: p, r: r),
                  ],
                ],
              );
            },
          ),
        ),
      );
}

class _Pessoa extends StatelessWidget {
  final Armazem armazem;
  final ContaPessoa p;
  final String Function(int) r;
  const _Pessoa(
      {super.key, required this.armazem, required this.p, required this.r});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cores = Theme.of(context).colorScheme;
    final atrasado = p.agora - p.desteMes;
    final abertos = p.abertos;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: cores.surfaceContainerLow,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Text(p.nome, style: t.titleLarge),
                  Text(r(p.agora), style: t.titleLarge),
                ],
              ),
              const SizedBox(height: 4),
              if (p.falta == 0 && p.aMais == 0) const Text('Tudo pago.'),
              if (p.agora > 0)
                Text('${r(p.desteMes)} deste mês'
                    '${atrasado > 0 ? ' e ${r(atrasado)} de antes' : ''}.'),
              if (p.falta > p.agora)
                Text('Falta ${r(p.falta)} no total, com as próximas '
                    'parcelas.'),
              if (p.aMais > 0)
                Text('Te pagou ${r(p.aMais)} a mais. Vale para a próxima '
                    'divisão, ou devolva.'),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (p.falta > 0)
                    FilledButton.tonalIcon(
                      onPressed: () => showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        showDragHandle: true,
                        builder: (_) => _Receber(armazem: armazem, p: p),
                      ),
                      icon: const Icon(Icons.payments_outlined),
                      label: const Text('Me pagou'),
                    ),
                  if (p.falta > 0)
                    OutlinedButton.icon(
                      onPressed: () async {
                        final msg = ScaffoldMessenger.of(context);
                        await Clipboard.setData(
                            ClipboardData(text: p.mensagem));
                        msg.showSnackBar(const SnackBar(
                            content: Text('Copiado. Cole na conversa.')));
                      },
                      icon: const Icon(Icons.copy),
                      label: const Text('Copiar resumo'),
                    ),
                ],
              ),
              if (abertos.isNotEmpty)
                _dobra('O que falta (${abertos.length})', [
                  for (final (i, v) in abertos)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(i.item.descricao),
                      subtitle: Text([
                        nomeDoMes(i.mes),
                        if (i.item.detalhe.isNotEmpty) i.item.detalhe,
                        if (v < i.valor) 'já pagou ${r(i.valor - v)}',
                      ].join(', ')),
                      trailing: Text(r(v), style: t.titleSmall),
                      onTap: () => novoLancamento(context, armazem,
                          lancamento: i.item.lancamento),
                    ),
                ]),
              if (p.recebimentos.isNotEmpty)
                _dobra('Já te pagou ${r(p.recebido)}', [
                  for (final l in p.recebimentos)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.check),
                      title: Text(r(l.valor)),
                      subtitle: Text(diaFalado(l.dia)),
                      onTap: () =>
                          novoLancamento(context, armazem, lancamento: l),
                    ),
                ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dobra(String titulo, List<Widget> filhos) => ExpansionTile(
        tilePadding: EdgeInsets.zero,
        shape: const Border(),
        title: Text(titulo),
        children: filhos,
      );
}

class _Receber extends StatefulWidget {
  final Armazem armazem;
  final ContaPessoa p;
  const _Receber({required this.armazem, required this.p});

  @override
  State<_Receber> createState() => _ReceberState();
}

class _ReceberState extends State<_Receber> {
  DadosFinanceiros get f => widget.armazem.dados.financas;
  ContaPessoa get p => widget.p;
  late final _valor = TextEditingController(
      // Com os valores ocultos, não mostra quanto falta.
      text: f.ocultar
          ? ''
          : reais(p.agora > 0 ? p.agora : p.falta).replaceFirst(r'R$ ', ''));
  late String _conta = f.contas.first.id;
  String _dia = chaveDia(DateTime.now());
  String? _erro;

  @override
  void dispose() {
    _valor.dispose();
    super.dispose();
  }

  void _ok() {
    final v = lerReais(_valor.text);
    if (v == null || v <= 0) {
      setState(() => _erro = 'Exemplo: 45,90');
      return;
    }
    if (v > p.falta) {
      setState(() => _erro = f.ocultar
          ? 'É mais do que falta pagar.'
          : 'Só faltam ${reais(p.falta)}.');
      return;
    }
    Caixa(f, DateTime.now()).receber(p.nome, v, _conta, _dia, novoId());
    widget.armazem.salvar();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            24, 0, 24, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${p.nome} te pagou', style: t.headlineSmall),
            const SizedBox(height: 12),
            CampoValor(_valor,
                erro: _erro,
                ajuda: 'Pagou só uma parte? Ponha quanto foi.'),
            const SizedBox(height: 16),
            Text('Entrou em', style: t.titleMedium),
            OrigemDinheiro(
                f: f,
                contaId: _conta,
                cartaoId: null,
                cartoes: false,
                aoMudar: (a, _) => setState(() => _conta = a!)),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: Text(diaFalado(_dia)),
              trailing: const Text('Mudar'),
              onTap: () async {
                final d = await escolherDia(context, DateTime.parse(_dia));
                if (d == null || !mounted) return;
                final k = chaveDia(d);
                final hoje = chaveDia(DateTime.now());
                // Ainda não aconteceu: não dá para registrar como recebido.
                setState(() => _dia = k.compareTo(hoje) > 0 ? hoje : k);
              },
            ),
            const SizedBox(height: 12),
            FilledButton(onPressed: _ok, child: const Text('Salvar')),
          ],
        ),
      ),
    );
  }
}
