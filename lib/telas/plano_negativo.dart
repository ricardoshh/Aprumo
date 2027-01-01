import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../armazem.dart';
import '../financas.dart';
import '../plano_negativo.dart';
import '../widgets/comuns.dart';
import '../widgets/grafico.dart';
import 'financas.dart';

/// Quanto falta, de onde tirar e quando volta ao azul.
class TelaPlanoNegativo extends StatefulWidget {
  final Armazem armazem;
  const TelaPlanoNegativo({super.key, required this.armazem});

  @override
  State<TelaPlanoNegativo> createState() => _TelaPlanoNegativoState();
}

class _TelaPlanoNegativoState extends State<TelaPlanoNegativo> {
  DadosFinanceiros get f => widget.armazem.dados.financas;
  bool _diaADia = true;
  int _prazo = 6;
  late PlanoNegativo _p;
  Map<String, int> _cortes = {};
  final _canceladas = <String>{};

  String _r(int v) => f.ocultar ? r'R$ ••••' : reais(v);

  @override
  void initState() {
    super.initState();
    _calcular();
    _sugerir();
    widget.armazem.addListener(_mudou);
  }

  @override
  void dispose() {
    widget.armazem.removeListener(_mudou);
    super.dispose();
  }

  void _mudou() {
    if (mounted) setState(_calcular);
  }

  void _calcular() =>
      _p = PlanoNegativo(Caixa(f, DateTime.now()), diaADia: _diaADia);

  void _sugerir() => _cortes = _p.sugerir(_p.porMes(_prazo));

  String _mes(int m) => nomeDoMes(m).toLowerCase();

  Future<void> _usarLimites() async {
    final novos = _p.limites(_cortes);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true,
        title: const Text('Usar como limites?'),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('O app avisa quando você passar destes valores por '
                'mês. Os limites das outras categorias não mudam.'),
            const SizedBox(height: 12),
            for (final e in novos.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('${e.key}: ${_r(e.value)}'
                    '${f.limites[e.key] == null ? '' : ' (hoje ${_r(f.limites[e.key]!)})'}'),
              ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(c).pop(false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.of(c).pop(true),
              child: const Text('Usar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    f.limites.addAll(novos);
    widget.armazem.salvar();
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Limites salvos em Planejar.')));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final negativo = _p.primeiroNegativo;
    return Scaffold(
      appBar: AppBar(title: const Text('Sair do negativo')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            _situacao(t, negativo),
            if (_p.gastoMedio > 0)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Contar o gasto do dia a dia'),
                subtitle: Text(
                    'A previsão só conhece o que está cadastrado. Aqui somo '
                    '${_r(_p.gastoMedio)} por mês, ${_p.mesesDaMedia.length > 1 ? 'sua média' : 'o que gastou num mês'}, '
                    'menos o que já está lançado.'),
                value: _diaADia,
                onChanged: (v) => setState(() {
                  _diaADia = v;
                  _calcular();
                  _sugerir();
                }),
              ),
            if (negativo != null) ..._plano(t),
            const SizedBox(height: 24),
            Text('É uma estimativa, não orientação profissional.',
                style: t.bodyMedium),
          ],
        ),
      ),
    );
  }

  Widget _situacao(TextTheme t, int? negativo) {
    final cores = Theme.of(context).colorScheme;
    final (mes, valor) = _p.pior;
    final ruim = negativo != null;
    final cor = ruim ? cores.onErrorContainer : cores.onPrimaryContainer;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: ruim ? cores.errorContainer : cores.primaryContainer,
          borderRadius: BorderRadius.circular(28)),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: cor, fontSize: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
                ruim
                    ? 'Fica negativo em ${_mes(negativo)}'
                    : 'Nenhum mês negativo à vista',
                style: t.titleLarge?.copyWith(color: cor)),
            const SizedBox(height: 8),
            Text(ruim
                ? 'No pior momento dos próximos 12 meses, em ${_mes(mes)}, '
                    'faltam'
                : 'A menor folga dos próximos 12 meses é em ${_mes(mes)}:'),
            FittedBox(
              child: Text(_r(valor.abs()),
                  style: TextStyle(
                      color: cor,
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1)),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _plano(TextTheme t) {
    final precisa = _p.porMes(_prazo);
    final saldos = _p.projecao(cortes: _cortes, canceladas: _canceladas);
    final volta = _p.voltaAoAzul(saldos);
    final assinaturas = _p.assinaturas;
    final tirado = _cortes.values.fold<int>(0, (a, v) => a + v) +
        assinaturas
            .where((a) => _canceladas.contains(a.id))
            .fold<int>(0, (a, x) => a + x.valor);
    final falta = precisa - tirado;
    final medias = _p.cortaveis;
    return [
      const TituloSecao('Voltar ao azul em'),
      SegmentedButton<int>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: 3, label: Text('3 meses')),
          ButtonSegment(value: 6, label: Text('6 meses')),
          ButtonSegment(value: 12, label: Text('12 meses')),
        ],
        selected: {_prazo},
        onSelectionChanged: (s) => setState(() {
          _prazo = s.first;
          _sugerir();
        }),
      ),
      const SizedBox(height: 12),
      Text(
          precisa == 0
              ? 'Pela previsão, em $_prazo meses o saldo já não está negativo, '
                  'mesmo sem cortes.'
              : 'Precisa sobrar ${_r(precisa)} a mais por mês, a partir do mês '
                  'que vem.',
          style: t.titleMedium),
      const TituloSecao('De onde tirar'),
      if (medias.isEmpty)
        Text(
            'Ainda não há gastos do dia a dia lançados que dê para cortar. '
            'Lance seus gastos por um mês e volte aqui.',
            style: t.bodyLarge)
      else
        Text(
            'Moradia, contas da casa, saúde, educação, empréstimos, parcelas e '
            'contas fixas ficam de fora. Ajuste o corte de cada uma.',
            style: t.bodyLarge),
      const SizedBox(height: 8),
      for (final e in medias.entries) _corte(t, e.key, e.value),
      if (assinaturas.isNotEmpty) ...[
        const TituloSecao('Dá para cancelar?'),
        for (final a in assinaturas)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(a.descricao),
            subtitle: Text('${_r(a.valor)} por mês'),
            value: _canceladas.contains(a.id),
            onChanged: (v) => setState(() =>
                v! ? _canceladas.add(a.id) : _canceladas.remove(a.id)),
          ),
        const Text('Marcar aqui só faz a conta. O cancelamento é com a '
            'empresa; depois, encerre em Contas de todo mês.'),
      ],
      const TituloSecao('Com esse plano'),
      Text(
          volta == null
              ? 'Ainda não sai do negativo nos próximos 2 anos.'
              : volta == _p.inicio
                  ? 'Você não chega a ficar negativo.'
                  : 'Você sai do negativo em ${_mes(volta)}.',
          style: t.titleLarge),
      const SizedBox(height: 4),
      Text('Corta ${_r(tirado)} por mês.', style: t.bodyLarge),
      const SizedBox(height: 12),
      Grafico(
        barras: true,
        rotulo: 'Fim de ',
        inicial: math.min(_prazo, 12),
        pontos: [
          for (var i = 0; i <= 12; i++)
            Ponto(mesCurto(_p.inicio + i), saldos[i] / 100),
        ],
        escrever: (v) => _r((v * 100).round()),
      ),
      const SizedBox(height: 16),
      if (_cortes.values.any((v) => v > 0))
        FilledButton(
            onPressed: _usarLimites, child: const Text('Usar como limites')),
      if (falta > 0) ..._opcoes(t, falta),
      const TituloSecao('O que pagar primeiro'),
      Text(
          'Fatura do cartão e cheque especial: costumam ter os juros mais '
          'altos. O app não calcula esses juros, então a falta real pode ser '
          'maior. Veja a taxa com o banco.',
          style: t.bodyLarge),
    ];
  }

  Widget _corte(TextTheme t, String categoria, int media) {
    final v = math.min(_cortes[categoria] ?? 0, media);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(iconeCategoria(categoria)),
              const SizedBox(width: 12),
              Expanded(child: Text(categoria, style: t.titleMedium)),
              const SizedBox(width: 8),
              Flexible(
                child: Text(v == 0 ? 'Sem corte' : 'Cortar ${_r(v)}',
                    textAlign: TextAlign.end, style: t.titleMedium),
              ),
            ],
          ),
          Slider(
            value: v.toDouble(),
            max: media.toDouble(),
            semanticFormatterCallback: (x) =>
                'Cortar ${_r(x.round())} de $categoria',
            // De 5 em 5 reais.
            onChanged: (x) => setState(() => _cortes[categoria] =
                math.min((x / 500).round() * 500, media)),
          ),
          Text('Gasta ${_r(media)}, ficaria em ${_r(media - v)}'),
        ],
      ),
    );
  }

  List<Widget> _opcoes(TextTheme t, int falta) {
    final d = _p.x.dividas();
    Widget item(IconData i, String titulo, String texto) => ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(i),
          title: Text(titulo),
          subtitle: Text(texto),
        );
    return [
      const TituloSecao('Só cortar não basta'),
      Text('Ainda faltam ${_r(falta)} por mês para voltar em $_prazo meses.',
          style: t.bodyLarge),
      item(Icons.trending_up, 'Renda extra',
          'Vender algo parado ou pegar um serviço cobre parte da falta.'),
      if (d.any((x) => x.fixa != null))
        item(Icons.account_balance_outlined, 'Renegociar o empréstimo',
            'Peça parcela menor e compare o total: prazo maior costuma sair mais caro.'),
      if (d.any((x) => x.lancamento != null))
        item(Icons.fast_forward_outlined, 'Antecipar parcelas',
            'Só vale com desconto e se sobrar dinheiro no mês.'),
      item(Icons.event_available_outlined, 'Prazo maior',
          'Em 12 meses, a parte de cada mês costuma ser menor.'),
    ];
  }
}
