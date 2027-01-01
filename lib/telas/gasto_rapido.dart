import 'package:flutter/material.dart';

import '../armazem.dart';
import '../financas.dart';
import '../modelos.dart';
import '../widgets/comuns.dart';
import 'financas.dart';
import 'financas_formularios.dart';

/// Valor, toque na categoria, salvar.
Future<void> gastoRapido(BuildContext context, Armazem armazem) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => GastoRapido(armazem: armazem),
    );

class GastoRapido extends StatefulWidget {
  final Armazem armazem;
  const GastoRapido({super.key, required this.armazem});

  @override
  State<GastoRapido> createState() => _GastoRapidoState();
}

class _GastoRapidoState extends State<GastoRapido> {
  final _valor = TextEditingController();
  final _desc = TextEditingController();
  DadosFinanceiros get f => widget.armazem.dados.financas;
  late final Caixa _x = Caixa(f, DateTime.now());
  late final _origem = _x.origemFrequente();
  late String? _cartao = _origem?.cartaoId;
  late String? _conta =
      _cartao == null ? (_origem?.contaId ?? f.contas.first.id) : null;
  late final List<String> _categorias = {
    ..._x.categoriasFrequentes().where((c) => c != 'Cartão'),
    'Mercado',
    'Comida fora',
    'Transporte',
    'Saúde',
    'Lazer',
    'Outros',
  }.take(7).toList();
  late String _cat = _categorias.first;
  bool _todas = false;
  String? _erro;

  @override
  void dispose() {
    _valor.dispose();
    _desc.dispose();
    super.dispose();
  }

  /// As mais usadas, ou todas as de gasto depois de tocar em "Mais".
  Set<String> get _visiveis => {
        ..._categorias,
        if (_todas) ...[
          for (final c in iconesCategoria.keys)
            if (!categoriasDoApp.contains(c) && c != 'Salário' && c != 'Renda extra')
              c,
          ...f.categorias,
        ],
      };

  Lancamento _montar(int valor) => Lancamento(
        id: novoId(),
        tipo: TipoLancamento.saida,
        descricao: _desc.text.trim().isEmpty ? _cat : _desc.text.trim(),
        valor: valor,
        dia: chaveDia(DateTime.now()),
        categoria: _cat,
        contaId: _conta,
        cartaoId: _cartao,
      );

  void _salvar() {
    final v = lerReais(_valor.text);
    if (v == null || v <= 0) {
      setState(() => _erro = 'Exemplo: 45,90');
      return;
    }
    final msg = ScaffoldMessenger.of(context);
    final l = _montar(v);
    f.lancamentos.add(l);
    widget.armazem.salvar();
    Navigator.of(context).pop();
    msg.showSnackBar(SnackBar(
      content: Text('${l.descricao}: ${reais(v)} lançado.'),
      action: SnackBarAction(
          label: 'Desfazer',
          onPressed: () {
            f.lancamentos.remove(l);
            widget.armazem.salvar();
          }),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final repetir = _x.paraRepetir(4);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            24, 0, 24, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CampoValor(_valor, foco: true, rotulo: 'Quanto gastou?', erro: _erro),
            const SizedBox(height: 12),
            OrigemDinheiro(
                f: f,
                contaId: _conta,
                cartaoId: _cartao,
                cartoes: true,
                aoMudar: (a, b) => setState(() {
                      _conta = a;
                      _cartao = b;
                    })),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final c in _visiveis)
                  ChoiceChip(
                    avatar: Icon(iconeCategoria(c), size: 18),
                    showCheckmark: false,
                    label: Text(c),
                    selected: c == _cat,
                    onSelected: (_) => setState(() => _cat = c),
                  ),
                if (!_todas)
                  ActionChip(
                    avatar: const Icon(Icons.expand_more, size: 18),
                    label: const Text('Mais'),
                    onPressed: () => setState(() => _todas = true),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _desc,
              textCapitalization: TextCapitalization.sentences,
              decoration:
                  const InputDecoration(labelText: 'Descrição, se quiser'),
              onSubmitted: (_) => _salvar(),
            ),
            if (repetir.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Repetir', style: t.titleSmall),
              Wrap(
                spacing: 8,
                children: [
                  for (final l in repetir)
                    ActionChip(
                      label: Text(l.descricao),
                      onPressed: () => setState(() {
                        _desc.text = l.descricao;
                        _cat = l.categoria;
                        if (!_categorias.contains(_cat)) {
                          _categorias.insert(0, _cat);
                        }
                        _conta = l.contaId;
                        _cartao = l.cartaoId;
                      }),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(onPressed: _salvar, child: const Text('Salvar')),
            TextButton(
              onPressed: () {
                final v = lerReais(_valor.text);
                final nav = Navigator.of(context)..pop();
                nav.push(MaterialPageRoute<void>(
                    builder: (_) => FormLancamento(
                        armazem: widget.armazem,
                        rascunho: _montar(v == null || v < 0 ? 0 : v))));
              },
              child: const Text('Entrada, parcelas, outra data'),
            ),
          ],
        ),
      ),
    );
  }
}
