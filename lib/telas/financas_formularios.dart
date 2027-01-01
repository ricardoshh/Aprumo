import 'package:flutter/material.dart';

import '../armazem.dart';
import '../divisao.dart';
import '../financas.dart';
import '../modelos.dart';
import '../widgets/comuns.dart';
import 'financas.dart';
import 'tarefas.dart' show SeletorMes;

const nomesTipoConta = {
  'corrente': 'Conta corrente',
  'poupanca': 'Poupança',
  'dinheiro': 'Dinheiro',
  'investimento': 'Investimento',
};

IconData iconeConta(String t) => switch (t) {
      'poupanca' => Icons.savings_outlined,
      'dinheiro' => Icons.payments_outlined,
      'investimento' => Icons.show_chart,
      _ => Icons.account_balance_outlined,
    };

/// 1250 -> "12,50", para preencher campos.
String _campo(int centavos) => reais(centavos).replaceFirst(r'R$ ', '');

class CampoValor extends StatelessWidget {
  final TextEditingController controle;
  final String rotulo;
  final String? erro;
  final String? ajuda;
  final bool foco;
  final ValueChanged<String>? aoMudar;
  const CampoValor(this.controle,
      {super.key,
      this.rotulo = 'Valor',
      this.erro,
      this.ajuda,
      this.foco = false,
      this.aoMudar});

  @override
  Widget build(BuildContext context) => TextField(
        controller: controle,
        autofocus: foco,
        onChanged: aoMudar,
        keyboardType:
            const TextInputType.numberWithOptions(decimal: true, signed: true),
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
        decoration: InputDecoration(
            labelText: rotulo,
            prefixText: r'R$ ',
            hintText: '0,00',
            helperText: ajuda,
            helperMaxLines: 3,
            errorText: erro),
      );
}

Widget _pagina(String titulo, List<Widget> filhos, {List<Widget>? acoes}) =>
    Scaffold(
      appBar: AppBar(title: Text(titulo), actions: acoes),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: filhos),
      ),
    );

Widget _rotulo(BuildContext c, String s) => Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 4),
      child: Text(s, style: Theme.of(c).textTheme.titleMedium),
    );

// ------------------------------------------------------------------- conta

class FormConta extends StatefulWidget {
  final Armazem armazem;
  final Conta? conta;
  const FormConta({super.key, required this.armazem, this.conta});

  @override
  State<FormConta> createState() => _FormContaState();
}

class _FormContaState extends State<FormConta> {
  late final _nome = TextEditingController(text: widget.conta?.nome);
  late final _saldo = TextEditingController(
      text: widget.conta == null ? '' : _campo(_atual()));
  late String _tipo = widget.conta?.tipo ?? 'corrente';
  late bool _soma = widget.conta?.soma ?? true;
  String? _erroNome, _erroSaldo;

  DadosFinanceiros get f => widget.armazem.dados.financas;
  int _atual() => Caixa(f, DateTime.now()).saldoConta(widget.conta!);

  @override
  void dispose() {
    _nome.dispose();
    _saldo.dispose();
    super.dispose();
  }

  void _salvar() {
    final n = _nome.text.trim();
    final s = _saldo.text.trim().isEmpty ? 0 : lerReais(_saldo.text);
    setState(() {
      _erroNome = n.isEmpty ? 'Dê um nome à conta.' : null;
      _erroSaldo = s == null ? 'Exemplo: 1.250,00' : null;
    });
    if (n.isEmpty || s == null) return;
    final c = widget.conta;
    if (c == null) {
      f.contas.add(Conta(
          id: novoId(), nome: n, tipo: _tipo, saldoInicial: s, soma: _soma));
    } else {
      // Ajusta o ponto de partida para o saldo de hoje ficar como no banco.
      c.saldoInicial += s - _atual();
      c
        ..nome = n
        ..tipo = _tipo
        ..soma = _soma;
    }
    widget.armazem.salvar();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.conta;
    final presa = c != null && Caixa(f, DateTime.now()).contaEmUso(c.id);
    return _pagina(c == null ? 'Nova conta' : 'Conta', [
      TextField(
          controller: _nome,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
              labelText: 'Nome', hintText: 'Banco, carteira', errorText: _erroNome)),
      _rotulo(context, 'Tipo'),
      EscolhaUnica<String>(
          opcoes: nomesTipoConta,
          valor: _tipo,
          aoMudar: (v) => setState(() => _tipo = v)),
      const SizedBox(height: 16),
      CampoValor(_saldo,
          rotulo: 'Saldo hoje',
          erro: _erroSaldo,
          ajuda: 'O que o banco mostra agora. Pode ser negativo.'),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Somar no saldo geral'),
        subtitle: const Text('Desligue para dinheiro que você não quer contar '
            'no mês, como uma reserva.'),
        value: _soma,
        onChanged: (v) => setState(() => _soma = v),
      ),
      const SizedBox(height: 16),
      FilledButton(onPressed: _salvar, child: const Text('Salvar')),
      if (c != null)
        TextButton(
          onPressed: presa
              ? null
              : () {
                  f.contas.remove(c);
                  widget.armazem.salvar();
                  Navigator.of(context).pop();
                },
          child: Text(presa
              ? 'Tem movimentos, não dá para apagar'
              : 'Apagar conta'),
        ),
    ]);
  }
}

// ------------------------------------------------------------------ cartão

class FormCartao extends StatefulWidget {
  final Armazem armazem;
  final Cartao? cartao;
  const FormCartao({super.key, required this.armazem, this.cartao});

  @override
  State<FormCartao> createState() => _FormCartaoState();
}

class _FormCartaoState extends State<FormCartao> {
  late final _nome = TextEditingController(text: widget.cartao?.nome);
  late final _limite = TextEditingController(
      text: widget.cartao == null ? '' : _campo(widget.cartao!.limite));
  late int _fecha = widget.cartao?.fecha ?? 3;
  late int _vence = widget.cartao?.vence ?? 10;
  late String _conta =
      widget.cartao?.contaId ?? widget.armazem.dados.financas.contas.first.id;
  String? _erroNome, _erroLimite;

  DadosFinanceiros get f => widget.armazem.dados.financas;

  @override
  void dispose() {
    _nome.dispose();
    _limite.dispose();
    super.dispose();
  }

  void _salvar() {
    final n = _nome.text.trim();
    final l = lerReais(_limite.text);
    setState(() {
      _erroNome = n.isEmpty ? 'Dê um nome ao cartão.' : null;
      _erroLimite = l == null || l < 0 ? 'Exemplo: 3.000,00' : null;
    });
    if (n.isEmpty || l == null || l < 0) return;
    final c = widget.cartao;
    if (c == null) {
      // Controla a partir da primeira fatura que ainda não venceu.
      final hoje = DateTime.now();
      final m = mesDe(hoje);
      final desde = diaNoMes(m, _vence).day >= hoje.day ? m : m + 1;
      f.cartoes.add(Cartao(
          id: novoId(),
          nome: n,
          limite: l,
          fecha: _fecha,
          vence: _vence,
          contaId: _conta,
          desde: desde));
    } else {
      c
        ..nome = n
        ..limite = l
        ..fecha = _fecha
        ..vence = _vence
        ..contaId = _conta;
    }
    widget.armazem.salvar();
    Navigator.of(context).pop();
  }

  Widget _dia(String rotulo, int valor, ValueChanged<int> mudar) =>
      DropdownMenu<int>(
        label: Text(rotulo),
        initialSelection: valor,
        expandedInsets: EdgeInsets.zero,
        menuHeight: 320,
        dropdownMenuEntries: [
          for (var d = 1; d <= 31; d++)
            DropdownMenuEntry(value: d, label: 'Dia $d'),
        ],
        onSelected: (v) => setState(() => mudar(v ?? valor)),
      );

  @override
  Widget build(BuildContext context) {
    final c = widget.cartao;
    final preso = c != null && Caixa(f, DateTime.now()).cartaoEmUso(c.id);
    return _pagina(c == null ? 'Novo cartão' : 'Cartão', [
      TextField(
          controller: _nome,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: 'Nome', errorText: _erroNome)),
      const SizedBox(height: 16),
      CampoValor(_limite, rotulo: 'Limite total', erro: _erroLimite),
      const SizedBox(height: 20),
      Row(
        children: [
          Expanded(child: _dia('Fecha', _fecha, (v) => _fecha = v)),
          const SizedBox(width: 12),
          Expanded(child: _dia('Vence', _vence, (v) => _vence = v)),
        ],
      ),
      const SizedBox(height: 8),
      const Text('Compras a partir do dia do fechamento caem na fatura '
          'seguinte.'),
      _rotulo(context, 'Conta que paga a fatura'),
      EscolhaUnica<String>(
          opcoes: {for (final x in f.contas) x.id: x.nome},
          valor: _conta,
          aoMudar: (v) => setState(() => _conta = v)),
      const SizedBox(height: 16),
      if (c == null)
        const Text('Tem compra parcelada em andamento? Depois de salvar, '
            'lance a compra, escolha as vezes e diga em qual parcela '
            'está.'),
      const SizedBox(height: 20),
      FilledButton(onPressed: _salvar, child: const Text('Salvar')),
      if (c != null)
        TextButton(
          onPressed: preso
              ? null
              : () {
                  f.cartoes.remove(c);
                  widget.armazem.salvar();
                  Navigator.of(context)
                    ..pop()
                    ..pop();
                },
          child: Text(
              preso ? 'Tem compras, não dá para apagar' : 'Apagar cartão'),
        ),
    ]);
  }
}

// ------------------------------------------------- origem: conta ou cartão

class OrigemDinheiro extends StatelessWidget {
  final DadosFinanceiros f;
  final String? contaId;
  final String? cartaoId;
  final bool cartoes;
  final void Function(String? conta, String? cartao) aoMudar;
  const OrigemDinheiro(
      {super.key,
      required this.f,
      required this.contaId,
      required this.cartaoId,
      required this.cartoes,
      required this.aoMudar});

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final c in f.contas)
            ChoiceChip(
                avatar: Icon(iconeConta(c.tipo), size: 18),
                showCheckmark: false,
                label: Text(c.nome),
                selected: contaId == c.id,
                onSelected: (_) => aoMudar(c.id, null)),
          if (cartoes)
            for (final c in f.cartoes)
              ChoiceChip(
                  avatar: const Icon(Icons.credit_card, size: 18),
                  showCheckmark: false,
                  label: Text(c.nome),
                  selected: cartaoId == c.id,
                  onSelected: (_) => aoMudar(null, c.id)),
        ],
      );
}

/// Categorias prontas e as criadas pela pessoa, com opção de criar outra.
class EscolhaCategoria extends StatelessWidget {
  final Armazem armazem;
  final bool entrada;
  final String valor;
  final ValueChanged<String> aoMudar;
  const EscolhaCategoria(
      {super.key,
      required this.armazem,
      required this.entrada,
      required this.valor,
      required this.aoMudar});

  Future<void> _nova(BuildContext context) async {
    final n = await showDialog<String>(
        context: context,
        builder: (_) => DialogoCategoria(f: armazem.dados.financas));
    if (n == null) return;
    armazem.dados.financas.categorias.add(n);
    armazem.salvar();
    aoMudar(n);
  }

  @override
  Widget build(BuildContext context) {
    final nomes = <String>{
      for (final c in iconesCategoria.keys)
        if (!categoriasDoApp.contains(c) &&
            (c == 'Outros' ||
                entrada == (c == 'Salário' || c == 'Renda extra')))
          c,
      ...armazem.dados.financas.categorias,
      valor,
    };
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final c in nomes)
          ChoiceChip(
              label: Text(c),
              selected: c == valor,
              onSelected: (_) => aoMudar(c)),
        ActionChip(
            avatar: const Icon(Icons.add, size: 18),
            label: const Text('Nova'),
            onPressed: () => _nova(context)),
      ],
    );
  }
}

class DialogoCategoria extends StatefulWidget {
  final DadosFinanceiros f;

  /// Nome atual, ao renomear.
  final String? atual;
  const DialogoCategoria({super.key, required this.f, this.atual});

  @override
  State<DialogoCategoria> createState() => _DialogoCategoriaState();
}

class _DialogoCategoriaState extends State<DialogoCategoria> {
  late final _nome = TextEditingController(text: widget.atual);
  String? _erro;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  void _ok() {
    final n = _nome.text.trim();
    // 'Cartão' está entre as prontas: é reservada para a fatura.
    final existe = [...iconesCategoria.keys, ...widget.f.categorias]
        .any((c) => c != widget.atual && c.toLowerCase() == n.toLowerCase());
    if (n.isEmpty || existe) {
      setState(() =>
          _erro = n.isEmpty ? 'Dê um nome.' : 'Essa categoria já existe.');
      return;
    }
    Navigator.of(context).pop(n);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(
            widget.atual == null ? 'Nova categoria' : 'Renomear categoria'),
        content: TextField(
          controller: _nome,
          autofocus: true,
          maxLength: 24,
          textCapitalization: TextCapitalization.sentences,
          onSubmitted: (_) => _ok(),
          decoration: InputDecoration(labelText: 'Nome', errorText: _erro),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: _ok,
              child: Text(widget.atual == null ? 'Criar' : 'Salvar')),
        ],
      );
}

// -------------------------------------------------------------- lançamento

Future<void> novoLancamento(BuildContext context, Armazem armazem,
    {Lancamento? lancamento, String? cartaoId, String? dia}) {
  // O aviso do lançamento anterior cobriria o botão Salvar.
  ScaffoldMessenger.of(context).clearSnackBars();
  return Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => FormLancamento(
          armazem: armazem,
          lancamento: lancamento,
          cartaoId: cartaoId,
          dia: dia)));
}

class FormLancamento extends StatefulWidget {
  final Armazem armazem;
  final Lancamento? lancamento;
  final String? cartaoId;

  /// Data inicial de um lançamento novo. Nulo = hoje.
  final String? dia;

  /// Começa preenchido, mas ainda não existe.
  final Lancamento? rascunho;
  const FormLancamento(
      {super.key,
      required this.armazem,
      this.lancamento,
      this.cartaoId,
      this.dia,
      this.rascunho});

  @override
  State<FormLancamento> createState() => _FormLancamentoState();
}

class _FormLancamentoState extends State<FormLancamento> {
  DadosFinanceiros get f => widget.armazem.dados.financas;
  Lancamento? get l => widget.lancamento;

  Lancamento? get _base => l ?? widget.rascunho;

  late TipoLancamento _tipo = _base?.tipo ?? TipoLancamento.saida;
  late final _valor =
      TextEditingController(text: (_base?.valor ?? 0) == 0 ? '' : _campo(_base!.valor));
  late final _desc = TextEditingController(text: _base?.descricao);
  late final _nota = TextEditingController(text: _base?.nota);
  late String _cat = _base?.categoria ?? 'Outros';
  late String? _cartao = _base?.cartaoId ?? widget.cartaoId;
  late String? _conta =
      _base?.contaId ?? (_cartao == null ? f.contas.first.id : null);
  late String? _destino = _base?.destinoId;
  late String _dia = _base?.dia ?? widget.dia ?? chaveDia(DateTime.now());
  late int _parcelas = _base?.parcelas ?? 1;

  /// O valor digitado é de cada parcela, não da compra toda.
  bool _porParcela = false;

  /// Parcela que cai na fatura desta data, para compra já em andamento.
  late int _atual = _base?.primeira ?? 1;
  late bool _pago = _base?.pago ?? true;
  String? _erroValor, _erroDestino, _erroDivisao;

  /// '' = só meu. Ver [Lancamento.divisao].
  late String _divisao = _base?.divisao ?? '';

  /// Com quem divide, e o campo do valor de cada um.
  late final Map<String, TextEditingController> _pessoas = {
    for (final e in (_base?.partes ?? const <String, int>{}).entries)
      e.key: TextEditingController(text: e.value > 0 ? _campo(e.value) : ''),
  };
  late final List<String> _conhecidas =
      Caixa(f, DateTime.now()).nomesUsados();

  @override
  void dispose() {
    for (final c in _pessoas.values) {
      c.dispose();
    }
    _valor.dispose();
    _desc.dispose();
    _nota.dispose();
    super.dispose();
  }

  bool get _parcelado =>
      _cartao != null && _tipo == TipoLancamento.saida && _parcelas > 1;

  /// Valor da compra toda, em centavos.
  int? get _total {
    final v = lerReais(_valor.text);
    return v != null && _parcelado && _porParcela ? v * _parcelas : v;
  }

  /// Soma da parcela atual até a última.
  int get _falta {
    final t = _total ?? 0;
    var v = (t ~/ _parcelas) * (_parcelas - _atual + 1);
    if (_atual == 1) v += t % _parcelas;
    return v;
  }

  /// Entrada no cartão é estorno: nunca se parcela por aqui.
  List<Widget> _parcelamento(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final total = _total ?? 0;
    final resto = total % _parcelas;
    return [
      const SizedBox(height: 12),
      DropdownMenu<int>(
        label: const Text('Parcelas'),
        initialSelection: _parcelas,
        expandedInsets: EdgeInsets.zero,
        menuHeight: 320,
        leadingIcon: const Icon(Icons.splitscreen),
        dropdownMenuEntries: [
          for (var n = 1; n <= 48; n++)
            DropdownMenuEntry(
                value: n, label: n == 1 ? 'À vista' : 'Em $n vezes'),
        ],
        onSelected: (n) => setState(() {
          _parcelas = n ?? _parcelas;
          _atual = _atual.clamp(1, _parcelas);
        }),
      ),
      if (_parcelas > 1) ...[
        _rotulo(context, 'O valor que você digitou é'),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, label: Text('Da compra toda')),
            ButtonSegment(value: true, label: Text('De cada parcela')),
          ],
          selected: {_porParcela},
          onSelectionChanged: (s) => setState(() => _porParcela = s.first),
        ),
        if (total > 0) ...[
          const SizedBox(height: 10),
          Text('$_parcelas x ${reais(total ~/ _parcelas)} = ${reais(total)}',
              style: t.titleMedium),
          if (resto > 0)
            Text('A primeira fica em ${reais(total ~/ _parcelas + resto)}, '
                'para fechar a conta.'),
        ],
        const SizedBox(height: 4),
        ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Está na parcela $_atual de $_parcelas'),
            subtitle: Text(_atual == 1
                ? 'Compra antiga? Diga em qual parcela está agora.'
                : 'Conta só daqui para frente: falta ${reais(_falta)}.'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton.outlined(
                    tooltip: 'Parcela anterior',
                    onPressed:
                        _atual > 1 ? () => setState(() => _atual--) : null,
                    icon: const Icon(Icons.remove)),
                IconButton.outlined(
                    tooltip: 'Próxima parcela',
                    onPressed: _atual < _parcelas
                        ? () => setState(() => _atual++)
                        : null,
                    icon: const Icon(Icons.add)),
              ],
            ),
          ),
      ],
    ];
  }

  Map<String, int> get _partes => {
        for (final e in _pessoas.entries)
          e.key: _divisao == 'valor' ? (lerReais(e.value.text) ?? 0) : 0,
      };

  void _marcarPessoa(String nome, bool sim) => setState(() {
        if (sim) {
          _pessoas.putIfAbsent(nome, TextEditingController.new);
        } else {
          _pessoas.remove(nome)?.dispose();
        }
        _erroDivisao = null;
      });

  Future<void> _novaPessoa() async {
    final n = await showDialog<String>(
        context: context, builder: (_) => const _DialogoPessoa());
    if (n == null || !mounted) return;
    // "ana" e "Ana" são a mesma pessoa.
    final igual = [..._conhecidas, ..._pessoas.keys]
        .where((c) => c.toLowerCase() == n.toLowerCase());
    _marcarPessoa(igual.isEmpty ? n : igual.first, true);
  }

  String? _conferirDivisao(int total) {
    if (_divisao.isEmpty) return null;
    if (_pessoas.isEmpty) return 'Escolha ou crie a pessoa.';
    if (_divisao != 'valor') return null;
    final valores = [
      for (final c in _pessoas.values) lerReais(c.text) ?? 0,
    ];
    if (valores.any((v) => v <= 0)) return 'Diga o valor de cada pessoa.';
    return valores.fold<int>(0, (a, v) => a + v) > total
        ? 'As partes somam mais que a compra.'
        : null;
  }

  List<Widget> _divisaoDoGasto(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final total = _total ?? 0;
    final nomes = {..._pessoas.keys, ..._conhecidas};
    final previa = Lancamento(
        id: '',
        tipo: TipoLancamento.saida,
        descricao: '',
        valor: total,
        dia: _dia,
        divisao: _divisao,
        partes: _partes);
    return [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Tem parte de outra pessoa'),
        subtitle: const Text('O app anota quem te deve.'),
        value: _divisao.isNotEmpty,
        onChanged: (v) => setState(() {
          _divisao = v ? 'igual' : '';
          _erroDivisao = null;
        }),
      ),
      if (_divisao.isNotEmpty) ...[
        EscolhaUnica<String>(
          opcoes: const {
            'igual': 'Dividir igual',
            'valor': 'Por valor',
            'toda': 'É toda de outra pessoa',
          },
          valor: _divisao,
          aoMudar: (v) => setState(() {
            _divisao = v;
            _erroDivisao = null;
          }),
        ),
        _rotulo(context, 'De quem?'),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final n in nomes)
              FilterChip(
                  label: Text(n),
                  selected: _pessoas.containsKey(n),
                  onSelected: (v) => _marcarPessoa(n, v)),
            ActionChip(
                avatar: const Icon(Icons.person_add_alt, size: 18),
                label: const Text('Nova pessoa'),
                onPressed: _novaPessoa),
          ],
        ),
        if (_divisao == 'valor')
          for (final e in _pessoas.entries)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: CampoValor(e.value,
                  rotulo: _parcelado
                      ? 'Parte de ${e.key} na compra toda'
                      : 'Parte de ${e.key}',
                  aoMudar: (_) => setState(() => _erroDivisao = null)),
            ),
        if (_erroDivisao != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_erroDivisao!,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          )
        else if (total > 0 && _pessoas.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
                [
                  for (final e in previa.deOutros.entries)
                    '${e.key}: ${reais(e.value)}',
                  'Você: ${reais(previa.minhaParte)}',
                ].join('. '),
                style: t.titleMedium),
          ),
        if (_parcelado)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text('Cada parte é cobrada junto com a parcela, mês a mês.'),
          ),
      ],
    ];
  }

  /// O formulário difere do que está salvo em algo que muda as parcelas.
  bool get _mudou =>
      l != null &&
      (_total != l!.valor ||
          _dia != l!.dia ||
          _cartao != l!.cartaoId ||
          _tipo != l!.tipo ||
          (_parcelado && _atual != l!.primeira) ||
          _parcelas != l!.parcelas);

  Future<void> _antecipar(Cartao c) async {
    final x = Caixa(f, DateTime.now());
    final (n, soma) = x.antecipaveis(l!);
    final fatura = x.faturaAberta(c);
    final d = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) =>
          _FolhaAntecipar(parcelas: n, total: soma, fatura: fatura),
    );
    if (d == null) return;
    l!
      ..antecipa = fatura
      ..desconto = d;
    widget.armazem.salvar();
    if (mounted) setState(() {});
  }

  List<Widget> _antecipacao(Cartao c) {
    if (_mudou) {
      return [
        if (l!.antecipa != null)
          const Text('Ao salvar esta mudança, a antecipação é desfeita.'),
      ];
    }
    if (l!.antecipa != null) {
      return [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.fast_forward_outlined),
          title: const Text('Parcelas antecipadas'),
          subtitle: Text('Entraram na fatura de '
              '${nomeDoMes(l!.antecipa!).toLowerCase()}'
              '${l!.desconto > 0 ? ', com ${reais(l!.desconto)} de desconto' : ''}'),
        ),
        OutlinedButton(
            onPressed: () {
              setState(() => l!
                ..antecipa = null
                ..desconto = 0);
              widget.armazem.salvar();
            },
            child: const Text('Desfazer antecipação')),
      ];
    }
    final n = Caixa(f, DateTime.now()).antecipaveis(l!).$1;
    return [
      if (n > 0)
        OutlinedButton.icon(
            onPressed: () => _antecipar(c),
            icon: const Icon(Icons.fast_forward_outlined),
            label: Text(
                n == 1 ? 'Antecipar 1 parcela' : 'Antecipar $n parcelas')),
    ];
  }

  void _salvar() {
    final v = _total;
    final transf = _tipo == TipoLancamento.transferencia;
    setState(() {
      _erroValor = v == null || v <= 0 ? 'Exemplo: 45,90' : null;
      _erroDestino = transf && (_destino == null || _destino == _conta)
          ? 'Escolha outra conta para receber.'
          : null;
      _erroDivisao = _tipo == TipoLancamento.saida && v != null
          ? _conferirDivisao(v)
          : null;
    });
    if (_erroValor != null || _erroDestino != null || _erroDivisao != null) {
      return;
    }
    final mudou = _mudou;
    final n = l ??
        Lancamento(
            id: novoId(), tipo: _tipo, descricao: '', valor: v!, dia: _dia);
    n
      ..tipo = _tipo
      ..valor = v!
      ..descricao = _desc.text.trim().isNotEmpty
          ? _desc.text.trim()
          : (transf ? 'Transferência' : _cat)
      ..dia = _dia
      ..categoria = transf ? 'Outros' : _cat
      ..contaId = _conta
      ..cartaoId = transf ? null : _cartao
      ..destinoId = transf ? _destino : null
      ..parcelas = _parcelado ? _parcelas : 1
      ..primeira = _parcelado ? _atual : 1
      ..nota = _nota.text.trim()
      ..divisao = _tipo == TipoLancamento.saida ? _divisao : ''
      ..partes = _tipo == TipoLancamento.saida && _divisao.isNotEmpty
          ? _partes
          : {}
      // Data futura nunca conta como feita.
      ..pago = _pago && _dia.compareTo(chaveDia(DateTime.now())) <= 0;
    // Mudou de natureza: deixa de ser o pagamento de alguém.
    if (_tipo != TipoLancamento.entrada ||
        _cartao != null ||
        _cat != 'Reembolso') {
      n.pessoa = null;
    }
    if (mudou) {
      n
        ..antecipa = null
        ..desconto = 0;
    }
    if (l == null) f.lancamentos.add(n);
    widget.armazem.salvar();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final transf = _tipo == TipoLancamento.transferencia;
    final entrada = _tipo == TipoLancamento.entrada;
    final futuro = _dia.compareTo(chaveDia(DateTime.now())) > 0;
    final c = Caixa(f, DateTime.now()).cartao(_cartao);
    return _pagina(l == null ? 'Lançar' : 'Lançamento', [
      SegmentedButton<TipoLancamento>(
        showSelectedIcon: false,
        segments: [
          const ButtonSegment(value: TipoLancamento.saida, label: Text('Saída')),
          const ButtonSegment(
              value: TipoLancamento.entrada, label: Text('Entrada')),
          if (f.contas.length > 1)
            const ButtonSegment(
                value: TipoLancamento.transferencia, label: Text('Transferir')),
        ],
        selected: {_tipo},
        onSelectionChanged: (s) => setState(() {
          _tipo = s.first;
          _cat = 'Outros';
          if (_tipo == TipoLancamento.transferencia) {
            _cartao = null;
            _conta ??= f.contas.first.id;
          }
        }),
      ),
      const SizedBox(height: 16),
      CampoValor(_valor,
          foco: l == null,
          aoMudar: (_) => setState(() {}),
          rotulo: !_parcelado
              ? 'Valor'
              : _porParcela
                  ? 'Valor de cada parcela'
                  : 'Valor da compra toda',
          erro: _erroValor),
      const SizedBox(height: 12),
      TextField(
          controller: _desc,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Descrição')),
      _rotulo(context, transf ? 'De' : (entrada ? 'Entra em' : 'Pago com')),
      OrigemDinheiro(
          f: f,
          contaId: _conta,
          cartaoId: _cartao,
          cartoes: !transf,
          aoMudar: (a, b) => setState(() {
                _conta = a;
                _cartao = b;
              })),
      if (_cartao != null && !transf && !entrada) ..._parcelamento(context),
      if (transf) ...[
        _rotulo(context, 'Para'),
        OrigemDinheiro(
            f: f,
            contaId: _destino,
            cartaoId: null,
            cartoes: false,
            aoMudar: (a, _) => setState(() => _destino = a)),
        if (_erroDestino != null)
          Text(_erroDestino!,
              style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ] else ...[
        _rotulo(context, 'Categoria'),
        EscolhaCategoria(
            armazem: widget.armazem,
            entrada: entrada,
            valor: _cat,
            aoMudar: (x) => setState(() => _cat = x)),
        if (!entrada && l?.objetivoId == null) ..._divisaoDoGasto(context),
      ],
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.event),
        title: Text(diaFalado(_dia)),
        subtitle: Text(c == null
            ? 'Data'
            : 'Cai na fatura de '
                '${nomeDoMes(c.faturaDe(DateTime.parse(_dia))).toLowerCase()}'),
        trailing: const Text('Mudar'),
        onTap: () async {
          final d = await escolherDia(context, DateTime.parse(_dia));
          if (d != null) setState(() => _dia = chaveDia(d));
        },
      ),
      if (l != null &&
          !_mudou &&
          Caixa(f, DateTime.now()).parcelasPassadas(l!) > 0)
        OutlinedButton(
          onPressed: () async {
            final x = Caixa(f, DateTime.now());
            final n = x.parcelasPassadas(l!);
            if (!await confirmar(
                context,
                'Tirar as parcelas passadas?',
                '${n == 1 ? 'A parcela anterior sai' : 'As $n parcelas anteriores saem'} '
                    'do app. Ficam só as da fatura atual em diante.',
                'Tirar')) {
              return;
            }
            x.esquecerPassadas(l!);
            await widget.armazem.salvar();
            if (!mounted) return;
            setState(() {
              _dia = l!.dia;
              _atual = l!.primeira;
            });
          },
          child: const Text('Contar só daqui para frente'),
        ),
      if (c != null && l?.cartaoId != null && l!.parcelas > 1)
        ..._antecipacao(c),
      if (_cartao == null)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(entrada ? 'Já recebi' : 'Já foi feito'),
          subtitle: futuro ? const Text('Data futura: fica como previsto') : null,
          value: _pago && !futuro,
          onChanged: futuro ? null : (x) => setState(() => _pago = x),
        ),
      const SizedBox(height: 12),
      TextField(
          controller: _nota,
          minLines: 1,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Observação')),
      const SizedBox(height: 16),
      FilledButton(onPressed: _salvar, child: const Text('Salvar')),
      if (l == null)
        TextButton(
          onPressed: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                  builder: (_) => FormFixa(armazem: widget.armazem))),
          child: const Text('Repete todo mês? Cadastre como fixa'),
        )
      else
        TextButton(
          onPressed: () async {
            final nav = Navigator.of(context);
            if (!await confirmar(
                context,
                'Apagar lançamento?',
                '${l!.parcelas > 1 ? 'Todas as ${l!.parcelas} parcelas serão apagadas.' : 'O saldo será recalculado.'}'
                '${l!.dividido ? ' As pessoas deixam de dever a parte delas. O que já te pagaram continua lançado.' : ''}',
                'Apagar')) {
              return;
            }
            f.lancamentos.remove(l);
            await widget.armazem.salvar();
            nav.pop();
          },
          child: const Text('Apagar lançamento'),
        ),
    ]);
  }
}

class _DialogoPessoa extends StatefulWidget {
  const _DialogoPessoa();

  @override
  State<_DialogoPessoa> createState() => _DialogoPessoaState();
}

class _DialogoPessoaState extends State<_DialogoPessoa> {
  final _nome = TextEditingController();
  String? _erro;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  void _ok() {
    final n = _nome.text.trim();
    if (n.isEmpty) {
      setState(() => _erro = 'Escreva o nome.');
      return;
    }
    Navigator.of(context).pop(n);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Nova pessoa'),
        content: TextField(
          controller: _nome,
          autofocus: true,
          maxLength: 24,
          textCapitalization: TextCapitalization.words,
          onSubmitted: (_) => _ok(),
          decoration: InputDecoration(labelText: 'Nome', errorText: _erro),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar')),
          FilledButton(onPressed: _ok, child: const Text('Adicionar')),
        ],
      );
}

/// Confirma a antecipação. Devolve o desconto em centavos, ou null.
class _FolhaAntecipar extends StatefulWidget {
  final int parcelas;
  final int total;
  final int fatura;
  const _FolhaAntecipar(
      {required this.parcelas, required this.total, required this.fatura});

  @override
  State<_FolhaAntecipar> createState() => _FolhaAnteciparState();
}

class _FolhaAnteciparState extends State<_FolhaAntecipar> {
  final _desconto = TextEditingController();
  String? _erro;

  @override
  void dispose() {
    _desconto.dispose();
    super.dispose();
  }

  void _ok() {
    final v = _desconto.text.trim().isEmpty ? 0 : lerReais(_desconto.text);
    if (v == null || v < 0 || v >= widget.total) {
      setState(() => _erro = 'Precisa ser menor que ${reais(widget.total)}.');
      return;
    }
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final uma = widget.parcelas == 1;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Antecipar parcelas', style: t.headlineSmall),
            const SizedBox(height: 8),
            Text(
                '${uma ? 'A parcela que falta, de' : 'As ${widget.parcelas} parcelas que faltam, no total de'} '
                '${reais(widget.total)}, ${uma ? 'vem' : 'vêm'} para a fatura de '
                '${nomeDoMes(widget.fatura).toLowerCase()}. Faça o pedido '
                'também no app do cartão.',
                style: t.bodyLarge),
            const SizedBox(height: 16),
            CampoValor(_desconto,
                rotulo: 'Desconto, se tiver',
                erro: _erro,
                ajuda: 'Quanto o banco abateu por antecipar.'),
            const SizedBox(height: 16),
            FilledButton(onPressed: _ok, child: const Text('Antecipar')),
          ],
        ),
      ),
    );
  }
}

// -------------------------------------------------------------------- fixa

class FormFixa extends StatefulWidget {
  final Armazem armazem;
  final Fixa? fixa;
  const FormFixa({super.key, required this.armazem, this.fixa});

  @override
  State<FormFixa> createState() => _FormFixaState();
}

class _FormFixaState extends State<FormFixa> {
  DadosFinanceiros get f => widget.armazem.dados.financas;
  Fixa? get x => widget.fixa;

  /// 'saida', 'entrada' ou 'emprestimo'.
  late String _tipo = x == null
      ? 'saida'
      : x!.entrada
          ? 'entrada'
          : (x!.totalParcelas > 0 ? 'emprestimo' : 'saida');
  late final _valor =
      TextEditingController(text: x == null ? '' : _campo(x!.valor));
  late final _desc = TextEditingController(text: x?.descricao);
  late final _total = TextEditingController(
      text: x == null || x!.totalParcelas == 0 ? '' : '${x!.totalParcelas}');
  late final _pagas = TextEditingController(
      text: x == null || x!.totalParcelas == 0 ? '' : '${x!.jaPagas}');
  late String _cat = x?.categoria ?? 'Outros';
  late String? _conta =
      x?.contaId ?? (x?.cartaoId == null ? f.contas.first.id : null);
  late String? _cartao = x?.cartaoId;
  late int _dia = x?.diaDoMes ?? 5;
  late int _inicio = x?.inicio ?? _proximo(5);
  String? _erroValor, _erroDesc, _erroParcelas;

  /// Se o dia já passou neste mês, começa no próximo.
  int _proximo(int dia) {
    final h = DateTime.now();
    return dia >= h.day ? mesDe(h) : mesDe(h) + 1;
  }

  @override
  void dispose() {
    for (final c in [_valor, _desc, _total, _pagas]) {
      c.dispose();
    }
    super.dispose();
  }

  void _salvar() {
    final v = lerReais(_valor.text);
    final emp = _tipo == 'emprestimo';
    final total = emp ? int.tryParse(_total.text.trim()) : 0;
    final pagas =
        emp ? int.tryParse(_pagas.text.trim().isEmpty ? '0' : _pagas.text.trim()) : 0;
    setState(() {
      _erroValor = v == null || v <= 0 ? 'Exemplo: 120,00' : null;
      _erroDesc = _desc.text.trim().isEmpty ? 'Escreva o que é.' : null;
      _erroParcelas = emp &&
              (total == null ||
                  pagas == null ||
                  total < 1 ||
                  total > 600 ||
                  pagas < 0 ||
                  pagas >= total)
          ? 'Confira o total e quantas já pagou.'
          : null;
    });
    if (_erroValor != null || _erroDesc != null || _erroParcelas != null) {
      return;
    }
    final n = x ??
        Fixa(
            id: novoId(),
            entrada: false,
            descricao: '',
            valor: v!,
            diaDoMes: _dia,
            inicio: _inicio);
    n
      ..entrada = _tipo == 'entrada'
      ..descricao = _desc.text.trim()
      ..valor = v!
      ..diaDoMes = _dia
      ..categoria = emp && _cat == 'Outros' ? 'Empréstimos' : _cat
      ..contaId = _conta
      ..cartaoId = _cartao
      ..inicio = _inicio
      ..totalParcelas = total!
      ..jaPagas = pagas!;
    if (emp) {
      n.fim = _inicio + total - pagas - 1;
    } else if (x != null && widget.fixa!.totalParcelas > 0) {
      n.fim = null;
    }
    if (x == null) f.fixas.add(n);
    widget.armazem.salvar();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final entrada = _tipo == 'entrada';
    final emp = _tipo == 'emprestimo';
    final atual = mesDe(DateTime.now());
    final encerrada = x?.fim != null && x!.totalParcelas == 0;
    return _pagina(x == null ? 'Nova fixa' : 'Fixa', [
      EscolhaUnica<String>(
        opcoes: const {
          'saida': 'Conta ou assinatura',
          'entrada': 'Salário ou renda',
          'emprestimo': 'Empréstimo',
        },
        valor: _tipo,
        aoMudar: (v) => setState(() {
          _tipo = v;
          _cat = v == 'entrada' ? 'Salário' : 'Outros';
          if (v == 'entrada') {
            _cartao = null;
            _conta ??= f.contas.first.id;
          }
        }),
      ),
      const SizedBox(height: 16),
      TextField(
          controller: _desc,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: 'Nome', errorText: _erroDesc)),
      const SizedBox(height: 12),
      CampoValor(_valor,
          rotulo: emp ? 'Valor da parcela' : 'Valor por mês',
          erro: _erroValor,
          ajuda: 'Se varia, ponha uma média. Ao pagar, você confirma o valor '
              'certo daquele mês.'),
      if (emp) ...[
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                  controller: _total,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                      labelText: 'Total de parcelas',
                      errorText: _erroParcelas,
                      errorMaxLines: 3)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                  controller: _pagas,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Já pagas')),
            ),
          ],
        ),
      ],
      const SizedBox(height: 16),
      DropdownMenu<int>(
        label: Text(entrada ? 'Dia que recebe' : 'Dia do vencimento'),
        initialSelection: _dia,
        expandedInsets: EdgeInsets.zero,
        menuHeight: 320,
        dropdownMenuEntries: [
          for (var d = 1; d <= 31; d++)
            DropdownMenuEntry(value: d, label: 'Dia $d'),
        ],
        onSelected: (v) => setState(() {
          _dia = v ?? _dia;
          if (x == null) _inicio = _proximo(_dia);
        }),
      ),
      _rotulo(context,
          emp ? 'Mês da próxima parcela a pagar' : 'Começa a contar em'),
      if (x == null)
        SeletorMes(mes: _inicio, aoMudar: (m) => setState(() => _inicio = m))
      else
        Text(nomeDoMes(_inicio)),
      _rotulo(context, entrada ? 'Entra em' : 'Pago com'),
      OrigemDinheiro(
          f: f,
          contaId: _conta,
          cartaoId: _cartao,
          cartoes: !entrada,
          aoMudar: (a, b) => setState(() {
                _conta = a;
                _cartao = b;
              })),
      _rotulo(context, 'Categoria'),
      EscolhaCategoria(
          armazem: widget.armazem,
          entrada: entrada,
          valor: _cat,
          aoMudar: (v) => setState(() => _cat = v)),
      const SizedBox(height: 24),
      FilledButton(onPressed: _salvar, child: const Text('Salvar')),
      if (x != null && x!.totalParcelas == 0)
        TextButton(
          onPressed: () {
            // Vale até o último mês pago, ou até o mês passado.
            final pagos = x!.pagos.keys;
            final ultimo = pagos.isEmpty
                ? atual - 1
                : pagos.reduce((a, b) => a > b ? a : b);
            x!.fim = encerrada ? null : (ultimo >= atual ? ultimo : atual - 1);
            widget.armazem.salvar();
            Navigator.of(context).pop();
          },
          child: Text(encerrada ? 'Reativar' : 'Encerrar (mantém o histórico)'),
        ),
      if (x != null)
        TextButton(
          onPressed: () async {
            final nav = Navigator.of(context);
            if (!await confirmar(
                context,
                'Apagar de vez?',
                'Os pagamentos já feitos também somem e o saldo muda. Para só '
                    'parar de contar, use Encerrar.',
                'Apagar')) {
              return;
            }
            f.fixas.remove(x);
            await widget.armazem.salvar();
            nav.pop();
          },
          child: const Text('Apagar'),
        ),
    ]);
  }
}

// ------------------------------------------------------- pagar e desfazer

Future<void> acoesMovimento(
    BuildContext context, Armazem armazem, Movimento m) async {
  // Lançamento comum abre direto para editar.
  if (m.lancamento != null && m.feito) {
    return novoLancamento(context, armazem, lancamento: m.lancamento);
  }
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _AcoesMovimento(armazem: armazem, m: m),
  );
}

class _AcoesMovimento extends StatefulWidget {
  final Armazem armazem;
  final Movimento m;
  const _AcoesMovimento({required this.armazem, required this.m});

  @override
  State<_AcoesMovimento> createState() => _AcoesMovimentoState();
}

class _AcoesMovimentoState extends State<_AcoesMovimento> {
  Movimento get m => widget.m;
  DadosFinanceiros get f => widget.armazem.dados.financas;
  late final _valor = TextEditingController(text: _campo(m.valor.abs()));
  late String _conta = m.contaId;
  String? _erro;

  @override
  void dispose() {
    _valor.dispose();
    super.dispose();
  }

  void _fim() {
    widget.armazem.salvar();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final x = Caixa(f, DateTime.now());
    final entrada = m.valor > 0;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(m.descricao, style: t.headlineSmall),
            Text([
              if (m.detalhe.isNotEmpty) 'Parcela ${m.detalhe}',
              '${m.feito ? 'Feito em' : 'Previsto para'} ${diaFalado(m.dia)}',
            ].join('. ')),
            const SizedBox(height: 16),
            if (m.feito) ...[
              Text(reais(m.valor), style: t.headlineMedium),
              const SizedBox(height: 16),
              OutlinedButton(
                  onPressed: () {
                    x.desfazer(m);
                    _fim();
                  },
                  child: const Text('Desfazer, ainda não foi pago')),
            ] else ...[
              CampoValor(_valor,
                  rotulo: entrada ? 'Valor recebido' : 'Valor pago',
                  erro: _erro,
                  ajuda: m.origem == Origem.fatura
                      ? 'Pagando menos, o restante continua em aberto. Juros, '
                          'lance como uma compra.'
                      : null),
              _rotulo(context, entrada ? 'Entrou em' : 'Saiu de'),
              OrigemDinheiro(
                  f: f,
                  contaId: _conta,
                  cartaoId: null,
                  cartoes: false,
                  aoMudar: (a, _) => setState(() => _conta = a!)),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () {
                  final v = lerReais(_valor.text);
                  if (v == null || v <= 0) {
                    setState(() => _erro = 'Exemplo: 120,00');
                    return;
                  }
                  x.pagar(m, valor: v, contaId: _conta);
                  _fim();
                },
                child: Text(entrada ? 'Recebi hoje' : 'Paguei hoje'),
              ),
              if (m.fixa != null)
                TextButton(
                    onPressed: () {
                      m.fixa!.pulados.add(m.mesRef);
                      _fim();
                    },
                    child: const Text('Pular só este mês')),
            ],
            if (m.fixa != null)
              TextButton(
                  onPressed: () {
                    final nav = Navigator.of(context)..pop();
                    nav.push(MaterialPageRoute<void>(
                        builder: (_) => FormFixa(
                            armazem: widget.armazem, fixa: m.fixa)));
                  },
                  child: const Text('Editar fixa')),
            if (m.lancamento != null)
              TextButton(
                  onPressed: () {
                    final nav = Navigator.of(context)..pop();
                    nav.push(MaterialPageRoute<void>(
                        builder: (_) => FormLancamento(
                            armazem: widget.armazem,
                            lancamento: m.lancamento)));
                  },
                  child: const Text('Editar lançamento')),
          ],
        ),
      ),
    );
  }
}
