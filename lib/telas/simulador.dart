import 'package:flutter/material.dart';

import '../armazem.dart';
import '../financas.dart';
import '../modelos.dart';
import '../simulacao.dart';
import '../widgets/comuns.dart';
import 'financas_formularios.dart';

/// "E se eu comprar?" Mostra os próximos meses sem gravar nada.
class TelaSimulador extends StatefulWidget {
  final Armazem armazem;
  const TelaSimulador({super.key, required this.armazem});

  @override
  State<TelaSimulador> createState() => _TelaSimuladorState();
}

class _TelaSimuladorState extends State<TelaSimulador> {
  DadosFinanceiros get f => widget.armazem.dados.financas;
  final _valor = TextEditingController();
  late final _origem = Caixa(f, DateTime.now()).origemFrequente();
  late String? _cartao = _origem?.cartaoId ??
      (_origem == null && f.cartoes.isNotEmpty ? f.cartoes.first.id : null);
  late String? _conta = _cartao != null || f.contas.isEmpty
      ? null
      : _origem?.contaId ?? f.contas.first.id;
  int _vezes = 1;
  bool _porParcela = false;
  Simulacao? _r;
  String? _erro;

  String _m(int v) => f.ocultar ? r'R$ ••••' : reais(v);
  String _nome(int mes) => nomeDoMes(mes).toLowerCase();

  @override
  void dispose() {
    _valor.dispose();
    super.dispose();
  }

  bool get _parcelado => _cartao != null && _vezes > 1;

  int? get _total {
    final v = lerReais(_valor.text);
    if (v == null || v <= 0) return null;
    return _parcelado && _porParcela ? v * _vezes : v;
  }

  void _simular() {
    final v = _total;
    setState(() {
      _erro = v == null ? 'Exemplo: 1.200,00' : null;
      _r = v == null
          ? null
          : Simulacao(f, DateTime.now(), v, _vezes,
              contaId: _conta, cartaoId: _cartao);
    });
  }

  /// Muda uma escolha e, se já havia resultado, refaz a conta.
  void _mudar(VoidCallback f) {
    setState(f);
    if (_r != null) _simular();
  }

  Future<void> _lancar() => Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => FormLancamento(
          armazem: widget.armazem,
          rascunho: Lancamento(
              id: novoId(),
              tipo: TipoLancamento.saida,
              descricao: '',
              valor: _total!,
              dia: chaveDia(DateTime.now()),
              contaId: _cartao == null ? _conta : null,
              cartaoId: _cartao,
              parcelas: _parcelado ? _vezes : 1))));

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final r = _r;
    return Scaffold(
      appBar: AppBar(title: const Text('Simular compra')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            Text('Veja como ficam os próximos meses. Nada é lançado.',
                style: t.bodyLarge),
            const SizedBox(height: 16),
            CampoValor(_valor,
                rotulo: !_parcelado
                    ? 'Valor'
                    : _porParcela
                        ? 'Valor de cada parcela'
                        : 'Valor da compra toda',
                erro: _erro,
                aoMudar: (_) => setState(() {
                      _r = null;
                      _erro = null;
                    })),
            const SizedBox(height: 16),
            Text('Pagando com', style: t.titleMedium),
            const SizedBox(height: 4),
            OrigemDinheiro(
                f: f,
                contaId: _conta,
                cartaoId: _cartao,
                cartoes: true,
                aoMudar: (a, b) => _mudar(() {
                      _conta = a;
                      _cartao = b;
                    })),
            if (_cartao != null) ...[
              const SizedBox(height: 16),
              DropdownMenu<int>(
                label: const Text('Parcelas'),
                initialSelection: _vezes,
                expandedInsets: EdgeInsets.zero,
                menuHeight: 320,
                leadingIcon: const Icon(Icons.splitscreen),
                dropdownMenuEntries: [
                  for (var n = 1; n <= 48; n++)
                    DropdownMenuEntry(
                        value: n, label: n == 1 ? 'À vista' : 'Em $n vezes'),
                ],
                onSelected: (n) => _mudar(() => _vezes = n ?? _vezes),
              ),
            ],
            if (_parcelado) ...[
              const SizedBox(height: 12),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('Da compra toda')),
                  ButtonSegment(value: true, label: Text('De cada parcela')),
                ],
                selected: {_porParcela},
                onSelectionChanged: (s) =>
                    _mudar(() => _porParcela = s.first),
              ),
            ],
            const SizedBox(height: 20),
            if (r == null)
              FilledButton(onPressed: _simular, child: const Text('Simular'))
            else
              ..._resultado(t, r),
          ],
        ),
      ),
    );
  }

  List<Widget> _resultado(TextTheme t, Simulacao r) {
    final cores = Theme.of(context).colorScheme;
    final total = _total!;
    final ruins = r.negativos.toList();
    final ruim = ruins.isNotEmpty;
    final pior = r.pior;
    final conta = Caixa(f, DateTime.now()).conta(_conta);
    final semLimite = (r.livreDepois ?? 0) < 0;
    final outras = r.alternativas.take(3).toList();
    final vistaRuim = r.aVista?.any((m) => m.virouNegativo) ?? false;
    final tom = ruim ? cores.onErrorContainer : cores.onPrimaryContainer;
    return [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
            color: ruim ? cores.errorContainer : cores.primaryContainer,
            borderRadius: BorderRadius.circular(28)),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: tom, fontSize: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  ruim
                      ? 'Fica negativo em ${_nome(ruins.first.mes)}'
                      : r.jaNegativo
                          ? 'Já ficaria negativo sem a compra'
                          : 'Cabe no seu bolso',
                  style: t.titleLarge?.copyWith(color: tom)),
              const SizedBox(height: 6),
              Text('${r.vezes} x ${reais(total ~/ r.vezes)}'
                  '${r.vezes > 1 ? ' = ${reais(total)}' : ''}'),
              Text('Pior mês: ${_nome(pior.mes)}, com ${_m(pior.depois)}. '
                  'Sem a compra, seriam ${_m(pior.antes)}.'),
            ],
          ),
        ),
      ),
      if (conta != null && !conta.soma)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text('${conta.nome} está fora da soma, por isso a previsão '
              'dos meses não muda.'),
        ),
      if (r.livreAntes != null) ...[
        const SizedBox(height: 16),
        Text('Limite livre no cartão', style: t.titleMedium),
        Text(
            'De ${_m(r.livreAntes!)} para ${_m(r.livreDepois!)}.'
            '${semLimite ? ' Não cabe no limite.' : ''}',
            style: TextStyle(
                fontSize: 16, color: semLimite ? cores.error : null)),
      ],
      const TituloSecao('Mês a mês'),
      Text('Quanto sobra no fim de cada mês.', style: t.bodyMedium),
      const SizedBox(height: 8),
      _linha('Mês', 'Sem', 'Com', forte: true),
      const Divider(height: 1),
      for (final m in r.meses.take(12))
        _linha('${mesCurto(m.mes)}/${m.mes ~/ 12 % 100}', _m(m.antes),
            _m(m.depois),
            negativo: m.depois < 0),
      if (r.meses.length > 12)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text('As parcelas vão até ${_nome(r.meses.last.mes)}.'),
        ),
      if (r.aVista != null || outras.isNotEmpty)
        const TituloSecao('Outras formas de pagar'),
      if (r.aVista != null)
        Text(
            'À vista no cartão: '
            '${vistaRuim ? 'deixa algum mês negativo.' : 'não deixa nenhum mês negativo.'} '
            'Se houver desconto, simule com o preço menor.',
            style: t.bodyLarge),
      if (outras.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(
            'Com o mesmo valor total, ${ruim ? 'não ficaria negativo' : 'também cabe'}:',
            style: t.bodyLarge),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          children: [
            for (final n in outras)
              ActionChip(
                label: Text('$n vezes de ${reais(total ~/ n)}'),
                onPressed: () => _mudar(() {
                  _valor.text = reais(total).replaceFirst(r'R$ ', '');
                  _porParcela = false;
                  _vezes = n;
                }),
              ),
          ],
        ),
      ] else if (ruim && _cartao != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('Nenhuma opção até 24 vezes evita o negativo.',
              style: t.bodyLarge),
        ),
      const SizedBox(height: 12),
      const Text('Conta só o que já está cadastrado. Mercado e outros gastos do '
          'dia a dia ainda diminuem essa sobra.'),
      const SizedBox(height: 20),
      FilledButton.tonal(
          onPressed: _lancar, child: const Text('Lançar de verdade')),
    ];
  }

  Widget _linha(String a, String b, String c,
      {bool forte = false, bool negativo = false}) {
    final e = TextStyle(
        fontSize: 15, fontWeight: forte ? FontWeight.w800 : FontWeight.w500);
    Widget n(String s, [Color? cor]) => Expanded(
          flex: 3,
          child: Padding(
            padding: const EdgeInsets.only(left: 8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(s, style: e.copyWith(color: cor)),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(flex: 2, child: Text(a, style: e)),
          n(b),
          n(c, negativo ? Theme.of(context).colorScheme.error : null),
        ],
      ),
    );
  }
}
