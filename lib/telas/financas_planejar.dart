import 'package:flutter/material.dart';

import '../armazem.dart';
import '../divisao.dart';
import '../financas.dart';
import '../widgets/comuns.dart';
import '../widgets/grafico.dart';
import 'divisao.dart';
import 'financas.dart';
import 'financas_formularios.dart';
import 'negativo.dart';
import 'simulador.dart';
import 'plano_negativo.dart';
import 'tarefas.dart' show SeletorMes;

String _valor(DadosFinanceiros f, int v) =>
    f.ocultar ? r'R$ ••••' : reais(v);

void _ir(BuildContext c, Widget w) =>
    Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => w));

String _campo(int centavos) => reais(centavos).replaceFirst(r'R$ ', '');

Widget _barra(BuildContext c, double v, {bool alerta = false}) => ClipRRect(
      borderRadius: BorderRadius.circular(5),
      child: LinearProgressIndicator(
          minHeight: 10,
          value: v.clamp(0.0, 1.0),
          color: alerta ? Theme.of(c).colorScheme.error : null),
    );

Widget _caixa(BuildContext c, {required Widget child, VoidCallback? aoTocar}) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Theme.of(c).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: aoTocar,
          child: Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      ),
    );

Widget _atalho(BuildContext c, IconData icone, String titulo, String nota,
        Widget tela) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        tileColor: Theme.of(c).colorScheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        leading: Icon(icone),
        title: Text(titulo),
        subtitle: Text(nota),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _ir(c, tela),
      ),
    );

Widget _vermelho(BuildContext c, String s) => Text(s,
    style: TextStyle(
        color: Theme.of(c).colorScheme.error, fontWeight: FontWeight.w700));

/// Pede um valor em dinheiro. Null se cancelar.
Future<int?> _pedirValor(BuildContext context, String titulo,
        {int inicial = 0, String? ajuda}) =>
    showDialog<int>(
        context: context,
        builder: (_) =>
            _DialogoValor(titulo: titulo, inicial: inicial, ajuda: ajuda));

class _DialogoValor extends StatefulWidget {
  final String titulo;
  final int inicial;
  final String? ajuda;
  const _DialogoValor(
      {required this.titulo, required this.inicial, required this.ajuda});

  @override
  State<_DialogoValor> createState() => _DialogoValorState();
}

class _DialogoValorState extends State<_DialogoValor> {
  late final _c = TextEditingController(
      text: widget.inicial > 0 ? _campo(widget.inicial) : '');
  String? _erro;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _ok() {
    final v = lerReais(_c.text);
    if (v == null || v <= 0) {
      setState(() => _erro = 'Exemplo: 300,00');
      return;
    }
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: Text(widget.titulo),
        content:
            CampoValor(_c, foco: true, erro: _erro, ajuda: widget.ajuda),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar')),
          FilledButton(onPressed: _ok, child: const Text('Salvar')),
        ],
      );
}

Future<void> _definirLimite(
    BuildContext context, Armazem armazem, String categoria) async {
  final f = armazem.dados.financas;
  final v = await _pedirValor(context, 'Limite de $categoria',
      inicial: f.limites[categoria] ?? 0,
      ajuda: 'Quanto quer gastar por mês, no máximo.');
  if (v == null) return;
  f.limites[categoria] = v;
  await armazem.salvar();
}

Future<void> _novoLimite(BuildContext context, Armazem armazem) async {
  final f = armazem.dados.financas;
  final livres = {
    for (final c in [...iconesCategoria.keys, ...f.categorias])
      if (!const {
            'Cartão',
            'Objetivos',
            'Cobertura',
            'Reembolso',
            'Salário',
            'Renda extra',
          }.contains(c) &&
          !f.limites.containsKey(c))
        c,
  };
  final c = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * 0.7),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          children: [
            Text('Limite para qual categoria?',
                style: Theme.of(c).textTheme.headlineSmall),
            const SizedBox(height: 8),
            if (livres.isEmpty) const Text('Todas já têm limite.'),
            for (final x in livres)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(iconeCategoria(x)),
                title: Text(x),
                onTap: () => Navigator.of(c).pop(x),
              ),
          ],
        ),
      ),
    ),
  );
  if (c != null && context.mounted) await _definirLimite(context, armazem, c);
}

class AbaPlanejar extends StatelessWidget {
  final Armazem armazem;
  final int mes;
  const AbaPlanejar({super.key, required this.armazem, required this.mes});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final f = armazem.dados.financas;
    final x = Caixa(f, DateTime.now());
    final gastos = {for (final (c, v) in x.gastosPorCategoria(mes)) c: v};
    final limites = f.limites.entries.toList()
      ..sort((a, b) => ((gastos[b.key] ?? 0) / b.value)
          .compareTo((gastos[a.key] ?? 0) / a.value));
    final total = limites.fold<int>(0, (a, e) => a + e.value);
    final usado = limites.fold<int>(0, (a, e) => a + (gastos[e.key] ?? 0));
    final aReceber = x.pessoas().fold<int>(0, (a, p) => a + p.falta);
    final divida = x.dividas().fold<int>(0, (a, d) => a + d.total);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
      children: [
        _titulo('Limites de ${nomesMes[mes % 12].toLowerCase()}',
            'Novo limite', () => _novoLimite(context, armazem)),
        if (limites.isEmpty)
          Text(
              'Escolha uma categoria e quanto quer gastar nela por mês. O app '
              'mostra quando estiver perto de passar.',
              style: t.bodyLarge)
        else ...[
          Text(
              'Usou ${_valor(f, usado)} de ${_valor(f, total)}, contando o que '
              'ainda vai vencer no mês.',
              style: t.bodyLarge),
          const SizedBox(height: 12),
        ],
        for (final e in limites)
          _limite(context, t, f, e.key, gastos[e.key] ?? 0, e.value),
        _titulo('Objetivos', 'Novo objetivo',
            () => _ir(context, FormObjetivo(armazem: armazem))),
        if (f.objetivos.isEmpty)
          Text('Uma moto, a reserva, uma viagem: diga quanto precisa e '
              'acompanhe quanto já guardou.',
              style: t.bodyLarge),
        for (final o in f.objetivos) _objetivo(context, t, f, x, o),
        const TituloSecao('Visão geral'),
        _atalho(
            context,
            Icons.account_balance_outlined,
            'Dívidas',
            divida == 0
                ? 'Nenhum empréstimo ou parcela em aberto'
                : 'Faltam ${_valor(f, divida)}',
            TelaDividas(armazem: armazem)),
        _atalho(
            context,
            Icons.group_outlined,
            'Divisão de gastos',
            aReceber == 0
                ? 'Quem te deve e quanto'
                : 'Faltam te pagar ${_valor(f, aReceber)}',
            TelaDivisao(armazem: armazem)),
        _atalho(context, Icons.calendar_month_outlined, 'Visão do ano',
            'Entradas, saídas e saldo mês a mês', TelaAno(armazem: armazem)),
        _atalho(context, Icons.trending_up, 'Sair do negativo',
            'Quanto cortar, onde e quando volta ao azul',
            TelaPlanoNegativo(armazem: armazem)),
        _atalho(context, Icons.calculate_outlined, 'Simular compra',
            'Veja os próximos meses antes de gastar',
            TelaSimulador(armazem: armazem)),
        _atalho(
            context,
            Icons.label_outline,
            'Suas categorias',
            'Criar, renomear e apagar',
            TelaCategorias(armazem: armazem)),
      ],
    );
  }

  Widget _titulo(String s, String dica, VoidCallback aoCriar) => Row(
        children: [
          Expanded(child: TituloSecao(s)),
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: IconButton(
                tooltip: dica,
                onPressed: aoCriar,
                icon: const Icon(Icons.add_circle_outline)),
          ),
        ],
      );

  Widget _limite(BuildContext context, TextTheme t, DadosFinanceiros f,
      String categoria, int gasto, int limite) {
    final passou = gasto > limite;
    return _caixa(
      context,
      aoTocar: () => _ir(context,
          TelaCategoria(armazem: armazem, categoria: categoria, mes: mes)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(iconeCategoria(categoria)),
              const SizedBox(width: 12),
              Expanded(child: Text(categoria, style: t.titleMedium)),
              Text(_valor(f, gasto), style: t.titleMedium),
            ],
          ),
          const SizedBox(height: 10),
          _barra(context, gasto / limite, alerta: passou),
          const SizedBox(height: 6),
          if (passou)
            _vermelho(context,
                'Passou ${_valor(f, gasto - limite)} do limite de ${_valor(f, limite)}')
          else
            Text('Restam ${_valor(f, limite - gasto)} de ${_valor(f, limite)}'),
        ],
      ),
    );
  }

  Widget _objetivo(BuildContext context, TextTheme t, DadosFinanceiros f,
      Caixa x, Objetivo o) {
    final tem = x.guardado(o);
    final porMes = x.porMes(o);
    final pronto = tem >= o.alvo;
    final conta = x.conta(o.contaId);
    return _caixa(
      context,
      aoTocar: () =>
          _ir(context, FormObjetivo(armazem: armazem, objetivo: o)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(pronto ? Icons.emoji_events : Icons.flag_outlined),
              const SizedBox(width: 12),
              Expanded(child: Text(o.nome, style: t.titleMedium)),
              Text('${(tem / o.alvo * 100).floor().clamp(0, 100)}%',
                  style: t.titleMedium),
            ],
          ),
          const SizedBox(height: 10),
          _barra(context, tem / o.alvo),
          const SizedBox(height: 6),
          Text('${_valor(f, tem)} de ${_valor(f, o.alvo)}'),
          if (pronto)
            const Text('Objetivo alcançado.')
          else if (porMes != null)
            Text('Guarde ${_valor(f, porMes)} por mês para chegar em '
                '${nomeDoMes(o.prazo!).toLowerCase()}.')
          else if (o.prazo != null)
            _vermelho(context, 'O prazo passou. Toque para escolher outro.'),
          if (conta != null)
            Text('Acompanha o saldo de ${conta.nome}.'),
          if (conta == null || f.contas.length > 1)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  showDragHandle: true,
                  builder: (_) => _Guardar(armazem: armazem, o: o),
                ),
                icon: const Icon(Icons.savings_outlined),
                label: const Text('Guardar ou retirar'),
              ),
            ),
        ],
      ),
    );
  }
}

class TelaCategoria extends StatelessWidget {
  final Armazem armazem;
  final String categoria;
  final int mes;
  const TelaCategoria(
      {super.key,
      required this.armazem,
      required this.categoria,
      required this.mes});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(categoria)),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: armazem,
            builder: (context, _) {
              final t = Theme.of(context).textTheme;
              final f = armazem.dados.financas;
              final x = Caixa(f, DateTime.now());
              final meses = [for (var m = mes - 5; m <= mes; m++) m];
              final valores = [
                for (final m in meses)
                  x
                      .gastosPorCategoria(m)
                      .where((e) => e.$1 == categoria)
                      .fold<int>(0, (a, e) => a + e.$2),
              ];
              final com = valores.where((v) => v > 0);
              final atual = valores.last;
              final antes = valores[valores.length - 2];
              final limite = f.limites[categoria];
              final itens = x
                  .gastos(mes)
                  .where((i) => i.categoria == categoria)
                  .toList()
                ..sort((a, b) => b.dia.compareTo(a.dia));
              final dif = atual - antes;
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  Text(nomeDoMes(mes), style: t.bodyLarge),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(_valor(f, atual),
                        style: t.displaySmall
                            ?.copyWith(fontWeight: FontWeight.w900)),
                  ),
                  if (antes > 0)
                    Text(
                        dif == 0
                            ? 'Igual ao mês anterior.'
                            : '${_valor(f, dif.abs())} a ${dif > 0 ? 'mais' : 'menos'} '
                                'que em ${nomesMes[(mes - 1) % 12].toLowerCase()}.',
                        style: t.bodyLarge),
                  const TituloSecao('Últimos 6 meses'),
                  if (com.isEmpty)
                    Text('Nenhum gasto nesta categoria.', style: t.bodyLarge)
                  else ...[
                    Grafico(
                      barras: true,
                      pontos: [
                        for (final (i, m) in meses.indexed)
                          Ponto(mesCurto(m), valores[i] / 100),
                      ],
                      escrever: (v) => _valor(f, (v * 100).round()),
                    ),
                    const SizedBox(height: 8),
                    Text(
                        'Média de ${_valor(f, com.reduce((a, b) => a + b) ~/ com.length)} '
                        'nos meses com gasto.',
                        style: t.bodyLarge),
                  ],
                  const TituloSecao('Limite por mês'),
                  if (limite == null)
                    Text('Sem limite definido.', style: t.bodyLarge)
                  else ...[
                    _barra(context, atual / limite, alerta: atual > limite),
                    const SizedBox(height: 6),
                    if (atual > limite)
                      _vermelho(context,
                          'Passou ${_valor(f, atual - limite)} do limite de ${_valor(f, limite)}')
                    else
                      Text('Restam ${_valor(f, limite - atual)} de '
                          '${_valor(f, limite)}'),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                          onPressed: () =>
                              _definirLimite(context, armazem, categoria),
                          child: Text(limite == null
                              ? 'Definir limite'
                              : 'Mudar limite')),
                      if (limite != null)
                        OutlinedButton(
                            onPressed: () {
                              f.limites.remove(categoria);
                              armazem.salvar();
                            },
                            child: const Text('Tirar limite')),
                    ],
                  ),
                  const TituloSecao('Gastos do mês'),
                  if (itens.isEmpty)
                    Text('Nada neste mês.', style: t.bodyLarge),
                  for (final i in itens)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(i.descricao),
                      subtitle: Text([
                        diaCurto(i.dia),
                        if (i.detalhe.isNotEmpty) i.detalhe,
                        if (i.fixa != null) 'todo mês',
                      ].join(', ')),
                      trailing: Text(_valor(f, i.valor),
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700)),
                      onTap: () => i.lancamento != null
                          ? novoLancamento(context, armazem,
                              lancamento: i.lancamento)
                          : _ir(context,
                              FormFixa(armazem: armazem, fixa: i.fixa)),
                    ),
                ],
              );
            },
          ),
        ),
      );
}

class TelaAno extends StatefulWidget {
  final Armazem armazem;
  const TelaAno({super.key, required this.armazem});

  @override
  State<TelaAno> createState() => _TelaAnoState();
}

class _TelaAnoState extends State<TelaAno> {
  int _ano = DateTime.now().year;

  Widget _linha(String a, String b, String c, String d,
      {bool forte = false, bool fimNegativo = false}) {
    final e = TextStyle(
        fontSize: 14, fontWeight: forte ? FontWeight.w800 : FontWeight.w500);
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
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Expanded(flex: 2, child: Text(a, style: e)),
          n(b),
          n(c),
          n(d, fimNegativo ? Theme.of(context).colorScheme.error : null),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Visão do ano')),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: widget.armazem,
            builder: (context, _) {
              final t = Theme.of(context).textTheme;
              final f = widget.armazem.dados.financas;
              final x = Caixa(f, DateTime.now());
              final todos = x
                  .visao(_ano * 12, _ano * 12 + 11)
                  .where((r) =>
                      r.mes >= x.mesAtual || r.entradas > 0 || r.saidas > 0)
                  .toList();
              final feitos = todos.where((r) => r.mes < x.mesAtual).toList();
              final previstos =
                  todos.where((r) => r.mes >= x.mesAtual).toList();
              final entradas = todos.fold<int>(0, (a, r) => a + r.entradas);
              final saidas = todos.fold<int>(0, (a, r) => a + r.saidas);
              Widget mes(ResumoMes r) => _linha(
                  mesCurto(r.mes),
                  _valor(f, r.entradas),
                  _valor(f, r.saidas),
                  _valor(f, r.fim),
                  fimNegativo: r.fim < 0);
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  Row(
                    children: [
                      IconButton(
                          tooltip: 'Ano anterior',
                          onPressed: _ano > 2015
                              ? () => setState(() => _ano--)
                              : null,
                          icon: const Icon(Icons.chevron_left)),
                      Expanded(
                        child: Text('$_ano',
                            textAlign: TextAlign.center,
                            style: t.headlineMedium),
                      ),
                      IconButton(
                          tooltip: 'Próximo ano',
                          onPressed: _ano < DateTime.now().year + 10
                              ? () => setState(() => _ano++)
                              : null,
                          icon: const Icon(Icons.chevron_right)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (x.temNegativo(_ano * 12 + 11))
                    EscolhaNegativo(armazem: widget.armazem),
                  if (todos.isEmpty)
                    Text('Nada registrado em $_ano.',
                        textAlign: TextAlign.center, style: t.bodyLarge)
                  else ...[
                    _linha('Mês', 'Entradas', 'Saídas', 'No fim', forte: true),
                    const Divider(height: 1),
                    if (feitos.isNotEmpty) ...[
                      const TituloSecao('Meses fechados'),
                      for (final r in feitos) mes(r),
                    ],
                    if (previstos.isNotEmpty) ...[
                      const TituloSecao('Previsto'),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerLow,
                            borderRadius: BorderRadius.circular(20)),
                        child: Column(
                            children: [for (final r in previstos) mes(r)]),
                      ),
                    ],
                    const Divider(height: 28),
                    _linha('Total', _valor(f, entradas), _valor(f, saidas),
                        _valor(f, todos.last.fim),
                        forte: true, fimNegativo: todos.last.fim < 0),
                    const SizedBox(height: 8),
                    Text(
                        entradas >= saidas
                            ? 'No ano, entra ${_valor(f, entradas - saidas)} a '
                                'mais do que sai.'
                            : 'No ano, sai ${_valor(f, saidas - entradas)} a '
                                'mais do que entra.',
                        style: t.bodyLarge),
                    if (previstos.isNotEmpty)
                      Text(
                          'O previsto conta o que já está cadastrado: fixas, '
                          'faturas e lançamentos futuros.',
                          style: t.bodyMedium),
                  ],
                ],
              );
            },
          ),
        ),
      );
}

class TelaDividas extends StatelessWidget {
  final Armazem armazem;
  const TelaDividas({super.key, required this.armazem});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Dívidas')),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: armazem,
            builder: (context, _) {
              final t = Theme.of(context).textTheme;
              final f = armazem.dados.financas;
              final x = Caixa(f, DateTime.now());
              final l = x.dividas();
              if (l.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                        'Nenhum empréstimo ou compra parcelada em aberto.',
                        textAlign: TextAlign.center,
                        style: t.titleMedium),
                  ),
                );
              }
              final total = l.fold<int>(0, (a, d) => a + d.total);
              // Atrasada ou antecipada não se repete nos próximos meses.
              final porMes = l
                  .where((d) =>
                      d.fim >= x.mesAtual && d.lancamento?.antecipa == null)
                  .fold<int>(0, (a, d) => a + d.parcela);
              final fim = l.map((d) => d.fim).reduce((a, b) => a > b ? a : b);
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  Text('Falta pagar', style: t.bodyLarge),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(_valor(f, total),
                        style: t.displaySmall
                            ?.copyWith(fontWeight: FontWeight.w900)),
                  ),
                  const SizedBox(height: 4),
                  if (porMes > 0)
                    Text('Parcelas de ${_valor(f, porMes)} por mês.',
                        style: t.bodyLarge),
                  Text(
                      fim < x.mesAtual
                          ? 'Todas as parcelas já venceram.'
                          : 'Tudo quitado em ${nomeDoMes(fim).toLowerCase()}, '
                              'pagando em dia.',
                      style: t.bodyLarge),
                  const TituloSecao('Da maior para a menor'),
                  for (final d in l)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(d.cartao != null
                          ? Icons.credit_card
                          : Icons.account_balance_outlined),
                      title: Text(d.nome),
                      subtitle: Text([
                        if (d.cartao != null) d.cartao!.nome,
                        d.lancamento?.antecipa != null
                            ? 'parcelas antecipadas'
                            : '${d.faltam} x ${_valor(f, d.parcela)}',
                        'acaba em ${nomeDoMes(d.fim).toLowerCase()}',
                      ].join(', ')),
                      trailing: Text(_valor(f, d.total),
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700)),
                      onTap: () => d.lancamento != null
                          ? novoLancamento(context, armazem,
                              lancamento: d.lancamento)
                          : _ir(context,
                              FormFixa(armazem: armazem, fixa: d.fixa)),
                    ),
                  const SizedBox(height: 12),
                  Text(
                      'Soma as parcelas que faltam, com os juros já embutidos '
                      'nelas. Quitar antes costuma dar desconto: pergunte ao '
                      'banco.',
                      style: t.bodyMedium),
                ],
              );
            },
          ),
        ),
      );
}

class FormObjetivo extends StatefulWidget {
  final Armazem armazem;
  final Objetivo? objetivo;
  const FormObjetivo({super.key, required this.armazem, this.objetivo});

  @override
  State<FormObjetivo> createState() => _FormObjetivoState();
}

class _FormObjetivoState extends State<FormObjetivo> {
  DadosFinanceiros get f => widget.armazem.dados.financas;
  Objetivo? get o => widget.objetivo;

  late final _nome = TextEditingController(text: o?.nome);
  late final _alvo =
      TextEditingController(text: o == null ? '' : _campo(o!.alvo));
  late final _guardado = TextEditingController(
      text: (o?.guardado ?? 0) == 0 ? '' : _campo(o!.guardado));
  late int? _prazo = o?.prazo;
  late String? _conta = o?.contaId;
  String? _erroNome, _erroAlvo, _erroGuardado;

  @override
  void dispose() {
    _nome.dispose();
    _alvo.dispose();
    _guardado.dispose();
    super.dispose();
  }

  void _salvar() {
    final nome = _nome.text.trim();
    final alvo = lerReais(_alvo.text);
    final g =
        _guardado.text.trim().isEmpty ? 0 : lerReais(_guardado.text);
    setState(() {
      _erroNome = nome.isEmpty ? 'Dê um nome.' : null;
      _erroAlvo = alvo == null || alvo <= 0 ? 'Exemplo: 5.000,00' : null;
      _erroGuardado = _conta == null && (g == null || (g < 0 && g != o?.guardado))
          ? 'Exemplo: 500,00'
          : null;
    });
    if (_erroNome != null || _erroAlvo != null || _erroGuardado != null) {
      return;
    }
    final n = o ?? Objetivo(id: novoId(), nome: nome, alvo: alvo!);
    n
      ..nome = nome
      ..alvo = alvo!
      ..prazo = _prazo
      ..contaId = _conta;
    if (_conta == null) n.guardado = g!;
    if (o == null) f.objetivos.add(n);
    widget.armazem.salvar();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final atual = mesDe(DateTime.now());
    return Scaffold(
      appBar: AppBar(title: Text(o == null ? 'Novo objetivo' : 'Objetivo')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextField(
                controller: _nome,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                    labelText: 'Nome',
                    hintText: 'Moto, reserva, viagem',
                    errorText: _erroNome)),
            const SizedBox(height: 12),
            CampoValor(_alvo, rotulo: 'Quanto precisa', erro: _erroAlvo),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Tem prazo'),
              subtitle: const Text('Calculo quanto guardar por mês.'),
              value: _prazo != null,
              onChanged: (v) =>
                  setState(() => _prazo = v ? atual + 11 : null),
            ),
            if (_prazo != null)
              SeletorMes(
                  mes: _prazo!, aoMudar: (m) => setState(() => _prazo = m)),
            Padding(
              padding: const EdgeInsets.only(top: 20, bottom: 4),
              child: Text('Onde está o dinheiro', style: t.titleMedium),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ChoiceChip(
                    showCheckmark: false,
                    avatar: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Eu informo'),
                    selected: _conta == null,
                    onSelected: (_) => setState(() => _conta = null)),
                for (final c in f.contas)
                  ChoiceChip(
                      showCheckmark: false,
                      avatar: Icon(iconeConta(c.tipo), size: 18),
                      label: Text(c.nome),
                      selected: _conta == c.id,
                      onSelected: (_) => setState(() => _conta = c.id)),
              ],
            ),
            const SizedBox(height: 12),
            if (_conta == null)
              CampoValor(_guardado,
                  rotulo: 'Já tinha guardado antes',
                  ajuda: 'O que guardar pelo botão Guardar soma a este valor.',
                  erro: _erroGuardado)
            else
              const Text('O saldo desta conta conta como guardado e muda '
                  'sozinho.'),
            const SizedBox(height: 24),
            FilledButton(onPressed: _salvar, child: const Text('Salvar')),
            if (o != null)
              TextButton(
                onPressed: () async {
                  final nav = Navigator.of(context);
                  if (!await confirmar(context, 'Apagar objetivo?',
                      'O que já saiu das contas para ele continua no extrato.',
                      'Apagar')) {
                    return;
                  }
                  f.objetivos.remove(o);
                  await widget.armazem.salvar();
                  nav.pop();
                },
                child: const Text('Apagar objetivo'),
              ),
          ],
        ),
      ),
    );
  }
}

class _Guardar extends StatefulWidget {
  final Armazem armazem;
  final Objetivo o;
  const _Guardar({required this.armazem, required this.o});

  @override
  State<_Guardar> createState() => _GuardarState();
}

class _GuardarState extends State<_Guardar> {
  DadosFinanceiros get f => widget.armazem.dados.financas;
  Objetivo get o => widget.o;
  final _valor = TextEditingController();
  bool _retirar = false;
  late final List<Conta> _contas =
      f.contas.where((c) => c.id != o.contaId).toList();
  late String? _conta = _contas.isEmpty ? null : _contas.first.id;
  String? _erro;

  @override
  void dispose() {
    _valor.dispose();
    super.dispose();
  }

  void _ok() {
    final x = Caixa(f, DateTime.now());
    final v = lerReais(_valor.text);
    final tem = x.guardado(o);
    if (v == null || v <= 0) {
      setState(() => _erro = 'Exemplo: 300,00');
      return;
    }
    if (_retirar && v > tem) {
      setState(() => _erro = 'Só tem ${reais(tem)} guardado.');
      return;
    }
    x.moverObjetivo(o, v, _conta, id: novoId(), retirar: _retirar);
    widget.armazem.salvar();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final ligada = f.contas.any((c) => c.id == o.contaId);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            24, 0, 24, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(o.nome, style: t.headlineSmall),
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('Guardar')),
                ButtonSegment(value: true, label: Text('Retirar')),
              ],
              selected: {_retirar},
              onSelectionChanged: (s) => setState(() => _retirar = s.first),
            ),
            const SizedBox(height: 16),
            CampoValor(_valor, foco: true, erro: _erro),
            const SizedBox(height: 16),
            Text(_retirar ? 'Volta para' : 'Sai de', style: t.titleMedium),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final c in _contas)
                  ChoiceChip(
                      showCheckmark: false,
                      avatar: Icon(iconeConta(c.tipo), size: 18),
                      label: Text(c.nome),
                      selected: _conta == c.id,
                      onSelected: (_) => setState(() => _conta = c.id)),
                if (!ligada)
                  ChoiceChip(
                      showCheckmark: false,
                      avatar: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Só anotar'),
                      selected: _conta == null,
                      onSelected: (_) => setState(() => _conta = null)),
              ],
            ),
            const SizedBox(height: 8),
            Text(_conta == null
                ? 'Não mexe no saldo das contas.'
                : 'O saldo da conta muda e aparece no extrato. Não conta como '
                    'gasto.'),
            const SizedBox(height: 20),
            FilledButton(onPressed: _ok, child: const Text('Salvar')),
          ],
        ),
      ),
    );
  }
}

class TelaCategorias extends StatelessWidget {
  final Armazem armazem;
  const TelaCategorias({super.key, required this.armazem});

  Future<String?> _nome(BuildContext context, [String? atual]) =>
      showDialog<String>(
          context: context,
          builder: (_) => DialogoCategoria(
              f: armazem.dados.financas, atual: atual));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Suas categorias')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () async {
            final n = await _nome(context);
            if (n == null) return;
            armazem.dados.financas.categorias.add(n);
            armazem.salvar();
          },
          icon: const Icon(Icons.add),
          label: const Text('Nova'),
        ),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: armazem,
            builder: (context, _) {
              final f = armazem.dados.financas;
              final t = Theme.of(context).textTheme;
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                children: [
                  if (f.categorias.isEmpty)
                    Text(
                        'Você ainda não criou nenhuma. As que já vêm no app '
                        'não podem ser mudadas.',
                        style: t.bodyLarge),
                  for (final c in f.categorias)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.label_outline),
                      title: Text(c),
                      subtitle: Text(switch (f.usosDaCategoria(c)) {
                        0 => 'Ainda não usada',
                        1 => 'Em 1 lançamento',
                        final n => 'Em $n lançamentos',
                      }),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Renomear $c',
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () async {
                              final n = await _nome(context, c);
                              if (n == null || n == c) return;
                              f.renomearCategoria(c, n);
                              armazem.salvar();
                            },
                          ),
                          IconButton(
                            tooltip: 'Apagar $c',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              if (!await confirmar(
                                  context,
                                  'Apagar $c?',
                                  'O que estava nela passa para Outros.',
                                  'Apagar')) {
                                return;
                              }
                              f.apagarCategoria(c);
                              armazem.salvar();
                            },
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      );
}
