import 'package:flutter/material.dart';

import '../armazem.dart';
import '../financas.dart';
import '../widgets/comuns.dart';
import '../widgets/grafico.dart';
import 'financas_formularios.dart';
import 'tarefas.dart' show SeletorMes;

const iconesCategoria = <String, IconData>{
  'Mercado': Icons.shopping_cart_outlined,
  'Comida fora': Icons.restaurant_outlined,
  'Moradia': Icons.home_outlined,
  'Contas da casa': Icons.bolt_outlined,
  'Transporte': Icons.directions_bus_outlined,
  'Saúde': Icons.favorite_outline,
  'Educação': Icons.school_outlined,
  'Lazer': Icons.sports_esports_outlined,
  'Assinaturas': Icons.subscriptions_outlined,
  'Roupas': Icons.checkroom_outlined,
  'Pets': Icons.pets_outlined,
  'Empréstimos': Icons.account_balance_outlined,
  'Salário': Icons.payments_outlined,
  'Renda extra': Icons.trending_up,
  'Cartão': Icons.credit_card,
  'Outros': Icons.label_outline,
};
IconData iconeCategoria(String c) =>
    iconesCategoria[c] ?? Icons.label_outline;

Color corEntrada(BuildContext c) =>
    Theme.of(c).brightness == Brightness.dark
        ? const Color(0xFF8AD69A)
        : const Color(0xFF1B6E34);

class TelaFinancas extends StatefulWidget {
  final Armazem armazem;
  const TelaFinancas({super.key, required this.armazem});

  @override
  State<TelaFinancas> createState() => _TelaFinancasState();
}

class _TelaFinancasState extends State<TelaFinancas> {
  late int _mes = mesDe(DateTime.now());

  DadosFinanceiros get f => widget.armazem.dados.financas;
  String _r(int v) => f.ocultar ? r'R$ ••••' : reais(v);

  void _ir(Widget w) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    if (f.contas.isEmpty) return _vazio(t);
    final x = Caixa(f, DateTime.now());
    final r = x.resumo(_mes);
    final cores = Theme.of(context).colorScheme;
    final passado = _mes < x.mesAtual;
    final gastos = x.gastosPorCategoria(_mes);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => novoLancamento(context, widget.armazem),
        icon: const Icon(Icons.add),
        label: const Text('Lançar'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
        children: [
          Row(
            children: [
              Expanded(
                child: SeletorMes(
                    mes: _mes, aoMudar: (m) => setState(() => _mes = m)),
              ),
              IconButton(
                tooltip: f.ocultar ? 'Mostrar valores' : 'Ocultar valores',
                icon: Icon(f.ocultar
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined),
                onPressed: () {
                  f.ocultar = !f.ocultar;
                  widget.armazem.salvar();
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                color: r.fim < 0 ? cores.errorContainer : cores.primaryContainer,
                borderRadius: BorderRadius.circular(28)),
            child: DefaultTextStyle.merge(
              style: TextStyle(
                  color: r.fim < 0
                      ? cores.onErrorContainer
                      : cores.onPrimaryContainer),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(passado ? 'Fechou o mês com' : 'Previsto no fim do mês',
                      style: const TextStyle(fontSize: 16)),
                  FittedBox(
                    child: Text(_r(r.fim),
                        style: const TextStyle(
                            fontSize: 38,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1)),
                  ),
                  const SizedBox(height: 12),
                  _linha('Saldo anterior', _r(r.anterior)),
                  _linha('Entradas', '+ ${_r(r.entradas)}'),
                  _linha('Saídas', '- ${_r(r.saidas)}'),
                  if (r.atrasado != 0)
                    _linha('Atrasado de outros meses', _r(r.atrasado)),
                  if (_mes == x.mesAtual) ...[
                    const Divider(height: 24),
                    _linha('Você tem agora', _r(x.saldoAtual), forte: true),
                  ],
                ],
              ),
            ),
          ),
          const TituloSecao('Próximos 6 meses'),
          Text('Quanto deve sobrar no fim de cada mês.', style: t.bodyMedium),
          const SizedBox(height: 8),
          Grafico(
            key: ValueKey(_mes),
            barras: true,
            rotulo: 'Fim de ',
            inicial: (_mes - x.mesAtual).clamp(0, 5),
            pontos: [
              for (var m = x.mesAtual; m < x.mesAtual + 6; m++)
                Ponto(mesCurto(m), x.resumo(m).fim / 100),
            ],
            escrever: (v) => _r((v * 100).round()),
          ),
          _titulo('Contas', () => _ir(FormConta(armazem: widget.armazem))),
          for (final c in f.contas)
            _cartao(
              icone: iconeConta(c.tipo),
              titulo: c.nome,
              nota: c.soma ? nomesTipoConta[c.tipo]! : 'Fora da soma',
              valor: _r(x.saldoConta(c)),
              aoTocar: () =>
                  _ir(FormConta(armazem: widget.armazem, conta: c)),
            ),
          _titulo('Cartões', () => _ir(FormCartao(armazem: widget.armazem))),
          if (f.cartoes.isEmpty)
            Text('Nenhum cartão cadastrado.', style: t.bodyLarge),
          for (final c in f.cartoes) _cartaoCredito(c, x),
          _titulo('Fixas e empréstimos',
              () => _ir(FormFixa(armazem: widget.armazem))),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_repeat),
            title: Text('${f.fixas.length} '
                '${f.fixas.length == 1 ? 'cadastrada' : 'cadastradas'}'),
            subtitle: const Text('Salário, aluguel, assinaturas, parcelas'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _ir(TelaFixas(armazem: widget.armazem)),
          ),
          if (r.atrasados.isNotEmpty) ...[
            const TituloSecao('Atrasadas'),
            for (final m in r.atrasados) _movimento(m, x),
          ],
          const TituloSecao('Movimentos do mês'),
          if (r.movimentos.isEmpty)
            Text('Nada neste mês.', style: t.bodyLarge),
          for (final m in r.movimentos) _movimento(m, x),
          if (gastos.isNotEmpty) ...[
            const TituloSecao('Para onde vai o dinheiro'),
            Text('No cartão, conta a parcela da fatura que vence neste mês.',
                style: t.bodyMedium),
            const SizedBox(height: 12),
            for (final g in gastos) _categoria(g, gastos.first.$2),
          ],
        ],
      ),
    );
  }

  Widget _vazio(TextTheme t) => ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 40),
          Icon(Icons.account_balance_wallet_outlined,
              size: 72, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 20),
          Text('Comece pelas suas contas',
              textAlign: TextAlign.center, style: t.headlineMedium),
          const SizedBox(height: 8),
          Text(
              'Cadastre onde seu dinheiro está hoje e quanto tem. Depois '
              'entram os cartões, as contas fixas e os empréstimos, e o app '
              'mostra como fica cada mês.',
              textAlign: TextAlign.center,
              style: t.bodyLarge),
          const SizedBox(height: 24),
          FilledButton(
              onPressed: () => _ir(FormConta(armazem: widget.armazem)),
              child: const Text('Cadastrar conta')),
        ],
      );

  Widget _linha(String a, String b, {bool forte = false}) {
    final e = TextStyle(
        fontSize: 16, fontWeight: forte ? FontWeight.w800 : FontWeight.w500);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [Expanded(child: Text(a, style: e)), Text(b, style: e)]),
    );
  }

  Widget _titulo(String s, VoidCallback aoCriar) => Row(
        children: [
          Expanded(child: TituloSecao(s)),
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: IconButton(
                tooltip: 'Cadastrar em $s',
                onPressed: aoCriar,
                icon: const Icon(Icons.add_circle_outline)),
          ),
        ],
      );

  Widget _cartao(
      {required IconData icone,
      required String titulo,
      required String nota,
      required String valor,
      required VoidCallback aoTocar}) {
    final cores = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        tileColor: cores.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        leading: Icon(icone),
        title: Text(titulo),
        subtitle: Text(nota),
        trailing: Text(valor, style: Theme.of(context).textTheme.titleMedium),
        onTap: aoTocar,
      ),
    );
  }

  Widget _cartaoCredito(Cartao c, Caixa x) {
    final cores = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final usado = x.limiteUsado(c);
    final m = _mes < c.desde ? c.desde : _mes;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: cores.surfaceContainerLow,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _ir(TelaFatura(
              armazem: widget.armazem, cartao: c, mes: m)),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.credit_card),
                    const SizedBox(width: 12),
                    Expanded(child: Text(c.nome, style: t.titleMedium)),
                    Text(_r(x.totalFatura(c, m)),
                        style: t.titleLarge),
                  ],
                ),
                Text(
                    'Fatura de ${nomeDoMes(m).toLowerCase()}, '
                    'vence dia ${x.cartao(c.id)!.venceEm(m).day}'
                    '${x.totalFatura(c, m) > 0 && x.abertoFatura(c, m) == 0 ? ', paga' : ''}',
                    style: t.bodyMedium),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    minHeight: 10,
                    value: c.limite <= 0
                        ? 0
                        : (usado / c.limite).clamp(0.0, 1.0),
                    color: usado > c.limite * 0.8 ? cores.error : cores.primary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                    'Livre: ${_r(c.limite - usado)} de ${_r(c.limite)}',
                    style: t.bodyMedium),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _movimento(Movimento m, Caixa x) {
    final cores = Theme.of(context).colorScheme;
    final atrasado = !m.feito &&
        DateTime.parse(m.dia)
            .isBefore(DateUtils.dateOnly(DateTime.now()));
    final transf = m.origem == Origem.transferencia;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(transf ? Icons.swap_horiz : iconeCategoria(m.categoria)),
      title: Text('${m.descricao}${m.detalhe.isEmpty ? '' : ' (${m.detalhe})'}'),
      subtitle: Text(
          '${diaCurto(m.dia)}, ${m.feito ? 'feito' : atrasado ? 'atrasado' : 'previsto'}'
          '${f.contas.length > 1 ? ', ${x.conta(m.contaId)?.nome ?? ''}' : ''}',
          style: atrasado ? TextStyle(color: cores.error) : null),
      trailing: Text(
        '${m.valor > 0 ? '+ ' : ''}${_r(m.valor)}',
        style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: m.valor > 0 ? corEntrada(context) : null),
      ),
      onTap: () => acoesMovimento(context, widget.armazem, m),
    );
  }

  Widget _categoria((String, int) g, int maior) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            Icon(iconeCategoria(g.$1)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(g.$1)),
                      Text(_r(g.$2),
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                        minHeight: 8, value: g.$2 / maior),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

/// Fatura de um cartão, com navegação entre os meses.
class TelaFatura extends StatefulWidget {
  final Armazem armazem;
  final Cartao cartao;
  final int mes;
  const TelaFatura(
      {super.key,
      required this.armazem,
      required this.cartao,
      required this.mes});

  @override
  State<TelaFatura> createState() => _TelaFaturaState();
}

class _TelaFaturaState extends State<TelaFatura> {
  late int _mes = widget.mes;

  @override
  Widget build(BuildContext context) {
    final a = widget.armazem;
    final c = widget.cartao;
    return Scaffold(
      appBar: AppBar(
        title: Text(c.nome),
        actions: [
          IconButton(
              tooltip: 'Editar cartão',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => FormCartao(armazem: a, cartao: c)))),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => novoLancamento(context, a, cartaoId: c.id),
        icon: const Icon(Icons.add),
        label: const Text('Compra'),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: a,
          builder: (context, _) {
            final t = Theme.of(context).textTheme;
            final x = Caixa(a.dados.financas, DateTime.now());
            final itens = x.itensFatura(c, _mes);
            final total = x.totalFatura(c, _mes);
            final aberto = x.abertoFatura(c, _mes);
            final antiga = _mes < c.desde;
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
              children: [
                SeletorMes(mes: _mes, aoMudar: (m) => setState(() => _mes = m)),
                const SizedBox(height: 12),
                Text(reais(total),
                    textAlign: TextAlign.center,
                    style: t.displaySmall
                        ?.copyWith(fontWeight: FontWeight.w900)),
                Text(
                    'Fecha ${diaFalado(_k(c.fechaEm(_mes)))}, '
                    'vence ${diaFalado(_k(c.venceEm(_mes)))}',
                    textAlign: TextAlign.center,
                    style: t.bodyLarge),
                const SizedBox(height: 16),
                if (antiga)
                  Text('Anterior ao cadastro do cartão: contada como paga.',
                      textAlign: TextAlign.center, style: t.bodyMedium)
                else if (aberto > 0)
                  FilledButton(
                    onPressed: () => acoesMovimento(
                        context,
                        a,
                        Movimento(
                            dia: _k(c.venceEm(_mes)),
                            descricao: 'Fatura ${c.nome}',
                            valor: -aberto,
                            feito: false,
                            contaId: c.contaId,
                            categoria: 'Cartão',
                            origem: Origem.fatura,
                            mesRef: _mes,
                            cartao: c)),
                    child: Text(aberto == total
                        ? 'Pagar fatura'
                        : 'Pagar o restante: ${reais(aberto)}'),
                  )
                else if (total > 0)
                  Text('Fatura paga',
                      textAlign: TextAlign.center, style: t.titleMedium),
                const TituloSecao('Compras'),
                if (itens.isEmpty)
                  Text('Nenhuma compra nesta fatura.', style: t.bodyLarge),
                for (final i in itens)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(iconeCategoria(i.categoria)),
                    title: Text(i.descricao),
                    subtitle: Text([
                      diaCurto(i.dia),
                      if (i.detalhe.isNotEmpty) 'parcela ${i.detalhe}',
                      if (i.fixa != null) 'todo mês',
                    ].join(', ')),
                    trailing: Text(reais(i.valor),
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700)),
                    onTap: () => i.lancamento != null
                        ? novoLancamento(context, a, lancamento: i.lancamento)
                        : Navigator.of(context).push(MaterialPageRoute<void>(
                            builder: (_) =>
                                FormFixa(armazem: a, fixa: i.fixa))),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  String _k(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

class TelaFixas extends StatelessWidget {
  final Armazem armazem;
  const TelaFixas({super.key, required this.armazem});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Fixas e empréstimos')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => FormFixa(armazem: armazem))),
          icon: const Icon(Icons.add),
          label: const Text('Nova'),
        ),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: armazem,
            builder: (context, _) {
              final f = armazem.dados.financas;
              final x = Caixa(f, DateTime.now());
              final m = x.mesAtual;
              final vivas = f.fixas.where((e) => e.fim == null || e.fim! >= m);
              int soma(bool entrada) => vivas
                  .where((e) => e.entrada == entrada)
                  .fold(0, (a, e) => a + e.valor);
              Widget linha(Fixa e) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(iconeCategoria(e.categoria)),
                    title: Text(e.descricao),
                    subtitle: Text([
                      'Dia ${e.diaDoMes}',
                      x.conta(e.contaId)?.nome ??
                          x.cartao(e.cartaoId)?.nome ??
                          '',
                      if (e.totalParcelas > 0)
                        m < e.inicio
                            ? '${e.totalParcelas - e.jaPagas} parcelas'
                            : 'parcela ${e.detalhe(m)}',
                    ].join(', ')),
                    trailing: Text(reais(e.valor),
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700)),
                    onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) =>
                                FormFixa(armazem: armazem, fixa: e))),
                  );
              final fim = f.fixas.where((e) => e.fim != null && e.fim! < m);
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                children: [
                  Text(
                      'Por mês: entram ${reais(soma(true))} e saem '
                      '${reais(soma(false))}.',
                      style: Theme.of(context).textTheme.bodyLarge),
                  const TituloSecao('Entradas'),
                  for (final e in vivas.where((e) => e.entrada)) linha(e),
                  const TituloSecao('Saídas'),
                  for (final e in vivas
                      .where((e) => !e.entrada && e.totalParcelas == 0))
                    linha(e),
                  const TituloSecao('Empréstimos e financiamentos'),
                  for (final e in vivas
                      .where((e) => !e.entrada && e.totalParcelas > 0))
                    linha(e),
                  if (fim.isNotEmpty) ...[
                    const TituloSecao('Encerradas'),
                    for (final e in fim) linha(e),
                  ],
                ],
              );
            },
          ),
        ),
      );
}
