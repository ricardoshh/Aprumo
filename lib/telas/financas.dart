import 'package:flutter/material.dart';

import '../armazem.dart';
import '../divisao.dart';
import '../financas.dart';
import '../widgets/comuns.dart';
import '../widgets/grafico.dart';
import 'divisao.dart';
import 'financas_formularios.dart';
import 'financas_planejar.dart';
import 'negativo.dart';
import 'parcelas_lote.dart';
import 'plano_negativo.dart';
import 'gasto_rapido.dart';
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
  'Objetivos': Icons.savings_outlined,
  'Cobertura': Icons.task_alt,
  'Reembolso': Icons.group_outlined,
  'Outros': Icons.label_outline,
};

/// Usadas pelo próprio app: não se escolhem num lançamento.
const categoriasDoApp = {'Cartão', 'Objetivos', 'Cobertura', 'Reembolso'};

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
  static const _margem = EdgeInsets.fromLTRB(20, 12, 20, 96);

  DadosFinanceiros get f => widget.armazem.dados.financas;
  String _r(int v) => f.ocultar ? r'R$ ••••' : reais(v);

  void _ir(Widget w) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    if (f.contas.isEmpty) return _vazio(t);
    final x = Caixa(f, DateTime.now());
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => gastoRapido(context, widget.armazem, mes: _mes),
          icon: const Icon(Icons.add),
          label: const Text('Lançar'),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 12, 0),
              child: Row(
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
            ),
            const TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [
                Tab(text: 'Resumo'),
                Tab(text: 'Extrato'),
                Tab(text: 'Contas'),
                Tab(text: 'Planejar'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _resumo(x, t),
                  _Extrato(
                      key: ValueKey(_mes),
                      armazem: widget.armazem,
                      mes: _mes,
                      linha: (m) => _movimento(m, x)),
                  _contas(x, t),
                  AbaPlanejar(armazem: widget.armazem, mes: _mes),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _resumo(Caixa x, TextTheme t) {
    final cores = Theme.of(context).colorScheme;
    final r = x.visao(_mes, _mes).single;
    final negativo = x.temNegativo(_mes);
    final atual = _mes == x.mesAtual;
    final passado = _mes < x.mesAtual;
    final gastos = x.gastosPorCategoria(_mes);
    final antes = {for (final (c, v) in x.gastosPorCategoria(_mes - 1)) c: v};
    final total = gastos.fold(0, (a, g) => a + g.$2);
    final totalAntes = antes.values.fold(0, (a, v) => a + v);
    final previsao = x.visao(x.mesAtual, x.mesAtual + 5);
    final aReceber = passado ? 0 : x.aReceberAte(_mes);
    final seguinte = nomesMes[(_mes + 1) % 12].toLowerCase();
    final vencer = atual ? x.aVencer(7) : const <Movimento>[];
    final estouros = [
      for (final (c, v) in gastos)
        if (f.limites[c] != null && v > f.limites[c]!) c,
    ];
    return ListView(
      padding: _margem,
      children: [
        if (negativo)
          EscolhaNegativo(armazem: widget.armazem),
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
                if (atual)
                  Text(r.fim > 0
                      ? 'Dá para gastar até ${_r(x.porDia(r))} por dia até o '
                          'fim do mês.'
                      : 'Sem folga este mês: cada gasto novo aumenta o buraco.'),
                const SizedBox(height: 12),
                _linha('Saldo anterior', _r(r.anterior)),
                _linha('Entradas', '+ ${_r(r.entradas)}'),
                _linha('Saídas', '- ${_r(r.saidas)}'),
                if (r.atrasado != 0)
                  _linha('Atrasado de outros meses', _r(r.atrasado)),
                if (r.coberto > 0)
                  _linha('Você paga o que faltou', '+ ${_r(r.coberto)}'),
                if (atual) ...[
                  const Divider(height: 24),
                  _linha('Você tem agora', _r(x.saldoAtual), forte: true),
                ],
              ],
            ),
          ),
        ),
        if (aReceber > 0)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: ListTile(
              tileColor: cores.surfaceContainerLow,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              leading: const Icon(Icons.group_outlined),
              title: Text('A receber: ${_r(aReceber)}'),
              subtitle: const Text('O que outras pessoas te devem até este '
                  'mês. Não entra na previsão.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _ir(TelaDivisao(armazem: widget.armazem)),
            ),
          ),
        if (!passado && r.fim < 0)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
                'Faltam ${_r(-r.fim)} para fechar o mês. Se você pagar, '
                '$seguinte começa do zero. Se não, começa com ${_r(r.fim)}.',
                style: t.bodyLarge),
          ),
        if (atual && x.resumo(_mes).anterior < 0)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: FilledButton.tonalIcon(
              onPressed: () => cobrirNegativo(context, widget.armazem),
              icon: const Icon(Icons.task_alt),
              label: const Text('Já paguei o negativo do mês passado'),
            ),
          ),
        if (!passado &&
            x
                .resumos(x.mesAtual, x.mesAtual + 5)
                .any((p) => p.fim < 0))
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: OutlinedButton.icon(
              onPressed: () =>
                  _ir(TelaPlanoNegativo(armazem: widget.armazem)),
              icon: const Icon(Icons.trending_up),
              label: const Text('Plano para sair do negativo'),
            ),
          ),
        if (estouros.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: ListTile(
              tileColor: cores.errorContainer,
              textColor: cores.onErrorContainer,
              iconColor: cores.onErrorContainer,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              leading: const Icon(Icons.warning_amber),
              title: Text('Passou do limite: ${estouros.join(', ')}'),
              onTap: () => _ir(TelaCategoria(
                  armazem: widget.armazem,
                  categoria: estouros.first,
                  mes: _mes)),
            ),
          ),
        if (vencer.isNotEmpty) ...[
          const TituloSecao('Vence em até 7 dias'),
          for (final m in vencer) _movimento(m, x),
        ],
        const TituloSecao('Para onde vai o dinheiro'),
        if (gastos.isEmpty)
          Text('Nenhum gasto neste mês.', style: t.bodyLarge)
        else ...[
          Text(
              '${_r(total)} no mês'
              '${totalAntes == 0 ? '' : total >= totalAntes ? ', ${_r(total - totalAntes)} a mais que no anterior' : ', ${_r(totalAntes - total)} a menos que no anterior'}.',
              style: t.bodyLarge),
          Text('No cartão, conta a parcela da fatura que vence neste mês.',
              style: t.bodyMedium),
          const SizedBox(height: 12),
          for (final g in gastos)
            _categoria(g, gastos.first.$2, total, antes[g.$1] ?? 0,
                totalAntes > 0),
        ],
        const TituloSecao('Próximos 6 meses'),
        Text('Quanto deve sobrar no fim de cada mês.', style: t.bodyMedium),
        const SizedBox(height: 8),
        Grafico(
          key: ValueKey(_mes),
          barras: true,
          rotulo: 'Fim de ',
          inicial: (_mes - x.mesAtual).clamp(0, 5),
          pontos: [
            for (final p in previsao) Ponto(mesCurto(p.mes), p.fim / 100),
          ],
          escrever: (v) => _r((v * 100).round()),
        ),
      ],
    );
  }

  Widget _contas(Caixa x, TextTheme t) {
    final dividas = x.dividas();
    final m = x.mesAtual;
    final aReceber = x.pessoas().fold<int>(0, (a, p) => a + p.falta);
    final vivas = f.fixas.where((e) => e.fim == null || e.fim! >= m).length;
    return ListView(
      padding: _margem,
      children: [
        _titulo('Contas', () => _ir(FormConta(armazem: widget.armazem))),
        for (final c in f.contas)
          _cartao(
            icone: iconeConta(c.tipo),
            titulo: c.nome,
            nota: c.soma ? nomesTipoConta[c.tipo]! : 'Fora da soma',
            valor: _r(x.saldoConta(c)),
            aoTocar: () => _ir(FormConta(armazem: widget.armazem, conta: c)),
          ),
        _titulo('Cartões', () => _ir(FormCartao(armazem: widget.armazem))),
        if (f.cartoes.isEmpty)
          Text('Nenhum cartão cadastrado.', style: t.bodyLarge),
        for (final c in f.cartoes) _cartaoCredito(c, x),
        if (f.cartoes.isNotEmpty)
          _cartao(
            icone: Icons.playlist_add,
            titulo: 'Parcelas em andamento',
            nota: 'Cadastrar várias de uma vez',
            valor: '',
            aoTocar: () => _ir(TelaParcelasLote(armazem: widget.armazem)),
          ),
        _titulo('Fixas e empréstimos',
            () => _ir(FormFixa(armazem: widget.armazem))),
        _cartao(
          icone: Icons.event_repeat,
          titulo: 'Contas de todo mês',
          nota: 'Salário, aluguel, assinaturas',
          valor: '$vivas',
          aoTocar: () => _ir(TelaFixas(armazem: widget.armazem)),
        ),
        _cartao(
          icone: Icons.trending_down,
          titulo: 'O que falta pagar',
          nota: 'Empréstimos e compras parceladas',
          valor: _r(dividas.fold(0, (a, d) => a + d.total)),
          aoTocar: () => _ir(TelaDividas(armazem: widget.armazem)),
        ),
        if (aReceber > 0)
          _cartao(
            icone: Icons.group_outlined,
            titulo: 'A receber',
            nota: 'Gastos divididos com outras pessoas',
            valor: _r(aReceber),
            aoTocar: () => _ir(TelaDivisao(armazem: widget.armazem)),
          ),
      ],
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
          '${f.contas.length > 1 ? ', ${x.conta(m.contaId)?.nome ?? ''}' : ''}'
          '${m.lancamento?.dividido ?? false ? ', dividido' : ''}',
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

  Widget _categoria(
      (String, int) g, int maior, int total, int antes, bool comparar) {
    final cores = Theme.of(context).colorScheme;
    final limite = f.limites[g.$1];
    final passou = limite != null && g.$2 > limite;
    final dif = g.$2 - antes;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _ir(TelaCategoria(
          armazem: widget.armazem, categoria: g.$1, mes: _mes)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(iconeCategoria(g.$1)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                          child: Text(
                              '${g.$1}, ${(g.$2 / total * 100).round()}%')),
                      Text(_r(g.$2),
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                        minHeight: 8,
                        color: passou ? cores.error : null,
                        value: (g.$2 / (limite == null || limite == 0 ? maior : limite))
                            .clamp(0.0, 1.0)),
                  ),
                  if (limite != null || (comparar && dif != 0))
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                          [
                            if (limite != null)
                              passou
                                  ? 'Passou ${_r(g.$2 - limite)} do limite'
                                  : 'Restam ${_r(limite - g.$2)} do limite',
                            if (comparar && dif != 0)
                              '${_r(dif.abs())} ${dif > 0 ? 'a mais' : 'a menos'} que no mês anterior',
                          ].join('. '),
                          style: TextStyle(
                              fontSize: 13,
                              color: passou ? cores.error : null)),
                    ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}

/// Um movimento ou compra no extrato.
class _ItemExtrato {
  final String dia;
  final String busca;
  final int valor;
  final bool entrada;
  final bool transferencia;
  final Widget Function() linha;
  const _ItemExtrato(this.dia, this.busca, this.valor, this.entrada,
      this.transferencia, this.linha);
}

/// Tudo do mês, com busca e filtro, inclusive as compras no cartão.
class _Extrato extends StatefulWidget {
  final Armazem armazem;
  final int mes;
  final Widget Function(Movimento) linha;
  const _Extrato(
      {super.key,
      required this.armazem,
      required this.mes,
      required this.linha});

  @override
  State<_Extrato> createState() => _ExtratoState();
}

class _ExtratoState extends State<_Extrato> {
  final _busca = TextEditingController();
  String _filtro = 'tudo';
  bool _todos = false;

  DadosFinanceiros get f => widget.armazem.dados.financas;
  String _r(int v) => f.ocultar ? r'R$ ••••' : reais(v);

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  List<_ItemExtrato> _itens(Caixa x) {
    final ate = _todos ? x.mesAtual : widget.mes;
    bool dentro(String dia) => _todos
        ? mesDaChave(dia) <= ate
        : mesDaChave(dia) == widget.mes;
    final out = <_ItemExtrato>[
      for (final m in x.movimentosAte(ate))
        if (dentro(m.dia))
          _ItemExtrato(
              m.dia,
              '${m.descricao} ${m.categoria} ${m.lancamento?.nota ?? ''} '
                  '${x.conta(m.contaId)?.nome ?? ''}',
              m.valor,
              m.valor > 0,
              m.origem == Origem.transferencia,
              () => widget.linha(m)),
      for (final l in f.lancamentos)
        if (l.cartaoId != null && dentro(l.dia))
          _ItemExtrato(
              l.dia,
              '${l.descricao} ${l.categoria} ${l.nota} '
                  '${x.cartao(l.cartaoId)?.nome ?? ''} cartão',
              l.tipo == TipoLancamento.entrada ? l.valor : -l.restante,
              l.tipo == TipoLancamento.entrada,
              false,
              () => _compra(l, x)),
    ]..sort((a, b) => b.dia.compareTo(a.dia));
    final q = _simples(_busca.text);
    return [
      for (final i in out)
        if ((q.isEmpty || _simples('${i.busca} ${reais(i.valor.abs())}').contains(q)) &&
            switch (_filtro) {
              'entradas' => i.entrada && !i.transferencia,
              'saidas' => !i.entrada && !i.transferencia,
              'transferencias' => i.transferencia,
              _ => true,
            })
          i,
    ];
  }

  /// Minúsculas e sem acento, para a busca achar "cafe" e "Café".
  static String _simples(String s) {
    const de = 'áàâãéêíóôõúüç', para = 'aaaaeeiooouuc';
    return s.trim().toLowerCase().split('').map((c) {
      final i = de.indexOf(c);
      return i < 0 ? c : para[i];
    }).join();
  }

  Widget _compra(Lancamento l, Caixa x) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(iconeCategoria(l.categoria)),
        title: Text(l.descricao),
        subtitle: Text([
          x.cartao(l.cartaoId)?.nome ?? 'Cartão',
          if (l.primeira > 1)
            'parcelas ${l.primeira} a ${l.parcelas}'
          else if (l.parcelas > 1)
            'em ${l.parcelas} vezes',
          if (l.dividido) 'dividida',
        ].join(', ')),
        trailing: Text(
            l.tipo == TipoLancamento.entrada
                ? '+ ${_r(l.valor)}'
                : _r(-l.restante),
            style:
                const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        onTap: () => novoLancamento(context, widget.armazem, lancamento: l),
      );

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cores = Theme.of(context).colorScheme;
    final itens = _itens(Caixa(f, DateTime.now()));
    final linhas = <Object>[];
    var dia = '';
    for (final i in itens.take(400)) {
      if (dia != i.dia) linhas.add(dia = i.dia);
      linhas.add(i);
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
      itemCount: linhas.length + 1,
      itemBuilder: (context, n) {
        if (n == 0) return _cabeca(t, itens);
        final o = linhas[n - 1];
        if (o is String) {
          return Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(diaFalado(o),
                style: t.titleSmall?.copyWith(color: cores.primary)),
          );
        }
        return (o as _ItemExtrato).linha();
      },
    );
  }

  Widget _cabeca(TextTheme t, List<_ItemExtrato> itens) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _busca,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Buscar por nome, categoria ou valor',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _busca.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpar busca',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(_busca.clear)),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final e in const {
                'tudo': 'Tudo',
                'entradas': 'Entradas',
                'saidas': 'Saídas',
                'transferencias': 'Transferências',
              }.entries)
                ChoiceChip(
                    showCheckmark: false,
                    label: Text(e.value),
                    selected: _filtro == e.key,
                    onSelected: (_) => setState(() => _filtro = e.key)),
              FilterChip(
                  label: const Text('Todos os meses'),
                  selected: _todos,
                  onSelected: (v) => setState(() => _todos = v)),
            ],
          ),
          const SizedBox(height: 10),
          Text(
              itens.isEmpty
                  ? 'Nada encontrado.'
                  : '${itens.length} ${itens.length == 1 ? 'movimento' : 'movimentos'}'
                      '${itens.length > 400 ? ', mostrando os 400 mais novos' : ''}',
              style: t.bodyLarge),
        ],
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
  bool _conferindo = false;
  final _banco = TextEditingController();

  @override
  void dispose() {
    _banco.dispose();
    super.dispose();
  }

  Widget _conferencia(TextTheme t, List<ItemFatura> itens, int total) {
    final feitos = widget.armazem.dados.financas.conferidos;
    final ok = itens.where((i) => feitos.contains(i.chave(_mes))).toList();
    final soma = ok.fold<int>(0, (a, i) => a + i.valor);
    final banco = lerReais(_banco.text);
    final dif = banco == null ? null : banco - total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TituloSecao('Conferir com o banco'),
        CampoValor(_banco,
            rotulo: 'Total que o banco mostra',
            aoMudar: (_) => setState(() {})),
        const SizedBox(height: 8),
        if (dif != null)
          Text(
              dif == 0
                  ? 'Bate com o app.'
                  : dif > 0
                      ? 'O banco cobra ${reais(dif)} a mais. Falta lançar algo '
                          'ou há uma cobrança estranha.'
                      : 'O app tem ${reais(-dif)} a mais. Veja se algo foi '
                          'lançado duas vezes ou caiu em outra fatura.',
              style: t.titleMedium),
        Text(
            '${ok.length} de ${itens.length} itens conferidos, '
            '${reais(soma)}. Marque abaixo cada um que aparece na fatura do '
            'banco.',
            style: t.bodyLarge),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.armazem;
    final c = widget.cartao;
    return Scaffold(
      appBar: AppBar(
        title: Text(c.nome),
        actions: [
          IconButton(
              tooltip: _conferindo ? 'Parar de conferir' : 'Conferir com o banco',
              isSelected: _conferindo,
              icon: const Icon(Icons.fact_check_outlined),
              selectedIcon: const Icon(Icons.fact_check),
              onPressed: () => setState(() => _conferindo = !_conferindo)),
          IconButton(
              tooltip: 'Editar cartão',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => FormCartao(armazem: a, cartao: c)))),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => novoLancamento(context, a,
            cartaoId: c.id, dia: _k(c.diaNaFatura(_mes, DateTime.now()))),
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
            final credito = x.credito(c, _mes);
            final antiga = _mes < c.desde;
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
              children: [
                SeletorMes(mes: _mes, aoMudar: (m) => setState(() {
                          _mes = m;
                          _banco.clear();
                        })),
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
                if (credito > 0)
                  Text('Crédito da fatura anterior: ${reais(credito)}',
                      textAlign: TextAlign.center, style: t.titleMedium),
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
                    child: Text(aberto == total - credito && credito == 0
                        ? 'Pagar fatura'
                        : 'Pagar o restante: ${reais(aberto)}'),
                  )
                else if (total > 0)
                  Text('Fatura paga',
                      textAlign: TextAlign.center, style: t.titleMedium),
                if (_conferindo) _conferencia(t, itens, total - credito),
                const TituloSecao('Compras'),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                      onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                              builder: (_) => TelaParcelasLote(
                                  armazem: a, cartaoId: c.id))),
                      icon: const Icon(Icons.playlist_add),
                      label: const Text('Várias parcelas de uma vez')),
                ),
                if (itens.isEmpty)
                  Text('Nenhuma compra nesta fatura.', style: t.bodyLarge),
                for (final i in itens)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: _conferindo
                        ? Checkbox(
                            semanticLabel: 'Conferido: ${i.descricao}',
                            value: a.dados.financas.conferidos
                                .contains(i.chave(_mes)),
                            onChanged: (v) {
                              final s = a.dados.financas.conferidos;
                              v! ? s.add(i.chave(_mes)) : s.remove(i.chave(_mes));
                              a.salvar();
                            })
                        : Icon(iconeCategoria(i.categoria)),
                    title: Text(i.descricao),
                    subtitle: Text([
                      diaCurto(i.dia),
                      if (i.detalhe.isNotEmpty) i.detalhe,
                      if (i.fixa != null) 'todo mês',
                      if (i.deOutros.isNotEmpty)
                        'sua parte ${reais(i.minhaParte)}',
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
