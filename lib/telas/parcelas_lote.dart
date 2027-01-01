import 'package:flutter/material.dart';

import '../armazem.dart';
import '../financas.dart';
import '../simulacao.dart';
import '../widgets/comuns.dart';
import 'financas.dart';
import 'financas_formularios.dart';

/// O que a pessoa digita de uma compra.
class _Linha {
  final nome = TextEditingController();
  final valor = TextEditingController();
  final atual = TextEditingController();
  final total = TextEditingController();
  final focos = List.generate(4, (_) => FocusNode());
  String categoria = 'Outros';
  String? erro;

  List<TextEditingController> get campos => [nome, valor, atual, total];
  bool get vazia => campos.every((c) => c.text.trim().isEmpty);

  /// Lê os campos. Null se falta algo; [_problema] diz o quê.
  CompraEmAndamento? ler() {
    if (_problema() != null) return null;
    final n = nome.text.trim();
    return CompraEmAndamento(n.isEmpty ? categoria : n, lerReais(valor.text)!,
        _atual!, int.parse(total.text.trim()), categoria);
  }

  int? get _atual =>
      atual.text.trim().isEmpty ? 1 : int.tryParse(atual.text.trim());

  String? _problema() {
    final v = lerReais(valor.text);
    final t = int.tryParse(total.text.trim());
    final a = _atual;
    if (v == null || v <= 0) return 'Confira o valor da parcela.';
    if (t == null || t < 1 || t > 48) return 'O total vai de 1 a 48 parcelas.';
    if (a == null || a < 1 || a > t) {
      return 'A parcela atual precisa ficar entre 1 e $t.';
    }
    return null;
  }

  void dispose() {
    for (final c in campos) {
      c.dispose();
    }
    for (final f in focos) {
      f.dispose();
    }
  }
}

/// Várias compras parceladas que já estavam em andamento, de uma vez.
class TelaParcelasLote extends StatefulWidget {
  final Armazem armazem;
  final String? cartaoId;
  const TelaParcelasLote({super.key, required this.armazem, this.cartaoId});

  @override
  State<TelaParcelasLote> createState() => _TelaParcelasLoteState();
}

class _TelaParcelasLoteState extends State<TelaParcelasLote> {
  final _linhas = [_Linha()];
  DadosFinanceiros get f => widget.armazem.dados.financas;
  late String? _cartao = widget.cartaoId ??
      Caixa(f, DateTime.now()).origemFrequente()?.cartaoId ??
      (f.cartoes.isEmpty ? null : f.cartoes.first.id);

  @override
  void dispose() {
    for (final l in _linhas) {
      l.dispose();
    }
    super.dispose();
  }

  bool get _temAlgo => _linhas.any((l) => !l.vazia);

  void _nova() {
    final l = _Linha()..categoria = _linhas.last.categoria;
    setState(() => _linhas.add(l));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) l.focos.first.requestFocus();
    });
  }

  /// Enter: próximo campo, ou a próxima linha no fim desta.
  void _seguir(_Linha l, int campo) {
    if (campo < 3) {
      l.focos[campo + 1].requestFocus();
      return;
    }
    final i = _linhas.indexOf(l);
    if (i < _linhas.length - 1) {
      _linhas[i + 1].focos.first.requestFocus();
    } else if (!l.vazia) {
      _nova();
    }
  }

  void _tirar(_Linha l) {
    setState(() => _linhas.length == 1
        ? _linhas[0] = _Linha()
        : _linhas.remove(l));
    WidgetsBinding.instance.addPostFrameCallback((_) => l.dispose());
  }

  void _salvar() {
    final cheias = _linhas.where((l) => !l.vazia).toList();
    setState(() {
      for (final l in _linhas) {
        l.erro = l.vazia ? null : l._problema();
      }
    });
    if (cheias.isEmpty || cheias.any((l) => l.erro != null)) return;
    final hoje = DateTime.now();
    final base = novoId();
    final novos = [
      for (final (i, l) in cheias.indexed)
        l.ler()!.lancamento('$base-$i', _cartao!, hoje),
    ];
    final msg = ScaffoldMessenger.of(context);
    f.lancamentos.addAll(novos);
    widget.armazem.salvar();
    Navigator.of(context).pop();
    msg.clearSnackBars();
    msg.showSnackBar(SnackBar(
      persist: false,
      content: Text(novos.length == 1
          ? '1 compra cadastrada.'
          : '${novos.length} compras cadastradas.'),
      action: SnackBarAction(
          label: 'Desfazer',
          onPressed: () {
            f.lancamentos.removeWhere(novos.contains);
            widget.armazem.salvar();
          }),
    ));
  }

  Future<void> _categoria(_Linha l) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: EscolhaCategoria(
              armazem: widget.armazem,
              entrada: false,
              valor: l.categoria,
              aoMudar: (v) {
                setState(() => l.categoria = v);
                Navigator.of(c).pop();
              },
            ),
          ),
        ),
      );

  Widget _campo(_Linha l, int i, String rotulo,
          {String? antes, TextInputType? teclado}) =>
      TextField(
        controller: l.campos[i],
        focusNode: l.focos[i],
        keyboardType: teclado,
        textCapitalization:
            i == 0 ? TextCapitalization.sentences : TextCapitalization.none,
        textInputAction: TextInputAction.next,
        onChanged: (_) => setState(() => l.erro = null),
        // Sem isto o teclado fecharia entre um campo e outro.
        onEditingComplete: () {},
        onSubmitted: (_) => _seguir(l, i),
        decoration: InputDecoration(
            labelText: rotulo,
            prefixText: antes,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 12)),
      );

  Widget _cartaoLinha(_Linha l, int n) {
    final cores = Theme.of(context).colorScheme;
    return Padding(
      key: ObjectKey(l),
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: cores.surfaceContainerLow,
            borderRadius: BorderRadius.circular(24)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: _campo(l, 0, 'Nome da compra')),
                IconButton(
                    tooltip: 'Tirar a compra $n',
                    onPressed: () => _tirar(l),
                    icon: const Icon(Icons.close)),
              ],
            ),
            const SizedBox(height: 8),
            _campo(l, 1, 'Valor de cada parcela',
                antes: r'R$ ',
                teclado: const TextInputType.numberWithOptions(decimal: true)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                    child: _campo(l, 2, 'Está na',
                        teclado: TextInputType.number)),
                const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text('de')),
                Expanded(
                    child:
                        _campo(l, 3, 'Total', teclado: TextInputType.number)),
              ],
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                  onPressed: () => _categoria(l),
                  icon: Icon(iconeCategoria(l.categoria)),
                  label: Text(l.categoria)),
            ),
            if (l.erro != null)
              Text(l.erro!, style: TextStyle(color: cores.error)),
          ],
        ),
      ),
    );
  }

  Widget _rodape(TextTheme t, Cartao c) {
    final lidas = [
      for (final l in _linhas)
        if (!l.vazia) l.ler(),
    ].nonNulls;
    final mes = lidas.fold(0, (a, x) => a + x.parcela);
    final falta = lidas.fold(0, (a, x) => a + x.falta);
    final fatura = nomeDoMes(c.faturaDe(DateTime.now())).toLowerCase();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Na fatura de $fatura: ${reais(mes)}', style: t.titleMedium),
          Text('Falta pagar ao todo: ${reais(falta)}'),
          const SizedBox(height: 8),
          FilledButton(
              onPressed: _temAlgo ? _salvar : null,
              child: const Text('Salvar todas')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = Caixa(f, DateTime.now()).cartao(_cartao);
    return PopScope(
      canPop: !_temAlgo,
      onPopInvokedWithResult: (saiu, _) async {
        if (saiu) return;
        final nav = Navigator.of(context);
        if (await confirmar(context, 'Sair sem salvar?',
            'O que você digitou será perdido.', 'Sair')) {
          nav.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Parcelas em andamento')),
        body: SafeArea(
          child: c == null
              ? ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text('Cadastre primeiro o cartão em que estão as compras.',
                        style: t.bodyLarge),
                    const SizedBox(height: 16),
                    FilledButton(
                        onPressed: f.contas.isEmpty
                            ? null
                            : () => Navigator.of(context).pushReplacement(
                                MaterialPageRoute<void>(
                                    builder: (_) =>
                                        FormCartao(armazem: widget.armazem))),
                        child: const Text('Cadastrar cartão')),
                  ],
                )
              : Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                        children: [
                          Text(
                              'Para compras que você já vinha pagando. Conta '
                              'só da parcela atual em diante.',
                              style: t.bodyLarge),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final x in f.cartoes)
                                ChoiceChip(
                                    avatar:
                                        const Icon(Icons.credit_card, size: 18),
                                    showCheckmark: false,
                                    label: Text(x.nome),
                                    selected: x.id == _cartao,
                                    onSelected: (_) =>
                                        setState(() => _cartao = x.id)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          for (final (i, l) in _linhas.indexed)
                            _cartaoLinha(l, i + 1),
                          OutlinedButton.icon(
                              onPressed: _nova,
                              icon: const Icon(Icons.add),
                              label: const Text('Mais uma compra')),
                        ],
                      ),
                    ),
                    _rodape(t, c),
                  ],
                ),
        ),
      ),
    );
  }
}
