import 'package:flutter/material.dart';

import '../modelos.dart';

const letrasDia = ['S', 'T', 'Q', 'Q', 'S', 'S', 'D'];
const nomesDia = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];

/// "2027-01-31" -> "31/01"
String diaCurto(String chave) {
  final p = chave.split('-');
  return '${p[2]}/${p[1]}';
}

/// Aceita vírgula ou ponto.
double? lerNumero(String t) => double.tryParse(t.trim().replaceAll(',', '.'));

String numero(double v) => v == v.roundToDouble()
    ? v.round().toString()
    : v.toStringAsFixed(1).replaceAll('.', ',');

/// 9315 -> "9.315"
String milhar(int v) => v.toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}.');

IconData iconeTreino(TipoTreino t) {
  switch (t) {
    case TipoTreino.calistenia:
      return Icons.sports_gymnastics;
    case TipoTreino.academia:
      return Icons.fitness_center;
    case TipoTreino.corrida:
      return Icons.directions_run;
    case TipoTreino.recuperacao:
      return Icons.self_improvement;
  }
}

class TituloSecao extends StatelessWidget {
  final String texto;
  const TituloSecao(this.texto, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 28, bottom: 10),
        child: Text(texto, style: Theme.of(context).textTheme.titleLarge),
      );
}

/// Escolha de vários itens.
class Escolhas<T> extends StatelessWidget {
  final Map<T, String> opcoes;
  final Set<T> marcados;
  final void Function(T valor, bool marcado) aoMudar;
  const Escolhas(
      {super.key,
      required this.opcoes,
      required this.marcados,
      required this.aoMudar});

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final e in opcoes.entries)
            FilterChip(
              label: Text(e.value),
              selected: marcados.contains(e.key),
              onSelected: (v) => aoMudar(e.key, v),
            ),
        ],
      );
}

class EscolhaMinutos extends StatelessWidget {
  final int valor;
  final ValueChanged<int> aoMudar;
  const EscolhaMinutos({super.key, required this.valor, required this.aoMudar});

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        children: [
          for (final m in const [20, 30, 45, 60])
            ChoiceChip(
              label: Text('$m min'),
              selected: valor == m,
              onSelected: (_) => aoMudar(m),
            ),
        ],
      );
}

Future<DateTime?> escolherDia(BuildContext context, DateTime inicial) =>
    showDatePicker(
      context: context,
      initialDate: inicial,
      firstDate: DateTime(2015),
      lastDate: DateTime(2060),
    );

/// "2027-01-31" -> "Hoje", "Amanhã", "Ontem" ou "31/01/2027".
String diaFalado(String chave) {
  final hoje = DateTime.now();
  for (final e in {0: 'Hoje', 1: 'Amanhã', -1: 'Ontem'}.entries) {
    if (chave == chaveDia(maisDias(hoje, e.key))) return e.value;
  }
  final p = chave.split('-');
  return '${p[2]}/${p[1]}/${p[0]}';
}

/// Id curto e único para itens criados no aparelho.
String novoId() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);

Future<bool> confirmar(BuildContext context, String titulo, String texto,
    String acao) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(titulo),
      content: Text(texto),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: const Text('Cancelar')),
        FilledButton(
            onPressed: () => Navigator.of(c).pop(true), child: Text(acao)),
      ],
    ),
  );
  return r ?? false;
}

/// Tabela de dias e treinos. Cada dia aceita mais de um treino.
class EditorPlano extends StatelessWidget {
  final Map<int, Set<TipoTreino>> plano;
  final VoidCallback aoMudar;
  const EditorPlano({super.key, required this.plano, required this.aoMudar});

  static const _nomes = {
    TipoTreino.calistenia: 'Calistenia',
    TipoTreino.academia: 'Academia',
    TipoTreino.corrida: 'Corrida',
    TipoTreino.recuperacao: 'Mobilidade',
  };

  void _trocar(int dia, TipoTreino t) {
    final s = plano.putIfAbsent(dia, () => <TipoTreino>{});
    if (!s.remove(t)) s.add(t);
    aoMudar();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      children: [
        Row(
          children: [
            const SizedBox(width: 48),
            for (final n in _nomes.values)
              Expanded(
                child: Text(n,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.labelMedium),
              ),
          ],
        ),
        for (var d = 1; d <= 7; d++)
          Row(
            children: [
              SizedBox(
                  width: 48, child: Text(nomesDia[d - 1], style: t.titleMedium)),
              for (final tipo in TipoTreino.values)
                Expanded(
                  child: Center(
                    child: IconButton.filled(
                      tooltip: '${nomesDia[d - 1]}: ${_nomes[tipo]}',
                      isSelected: plano[d]?.contains(tipo) ?? false,
                      onPressed: () => _trocar(d, tipo),
                      icon: Icon(iconeTreino(tipo)),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// Escolha de uma opção só.
class EscolhaUnica<T> extends StatelessWidget {
  final Map<T, String> opcoes;
  final T valor;
  final ValueChanged<T> aoMudar;
  const EscolhaUnica(
      {super.key,
      required this.opcoes,
      required this.valor,
      required this.aoMudar});

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final e in opcoes.entries)
            ChoiceChip(
              label: Text(e.value),
              selected: e.key == valor,
              onSelected: (_) => aoMudar(e.key),
            ),
        ],
      );
}

/// Valores do teste físico enquanto a pessoa preenche.
class ValoresTeste {
  int corrida = 0;
  int flexoes = 0;
  int barras = 0;
  int agachamentos = 0;
  int prancha = 0;

  ValoresTeste();

  ValoresTeste.de(Avaliacao a)
      : corrida = a.corridaMin,
        flexoes = a.flexoes,
        barras = a.barras,
        agachamentos = a.agachamentos,
        prancha = a.pranchaSeg;

  Avaliacao avaliacao(DateTime hoje) => Avaliacao(
        dia: chaveDia(hoje),
        corridaMin: corrida,
        flexoes: flexoes,
        barras: barras,
        agachamentos: agachamentos,
        pranchaSeg: prancha,
      );
}

class FormularioTeste extends StatefulWidget {
  final ValoresTeste valores;
  final bool comBarra;
  const FormularioTeste(
      {super.key, required this.valores, required this.comBarra});

  @override
  State<FormularioTeste> createState() => _FormularioTesteState();
}

class _FormularioTesteState extends State<FormularioTeste> {
  Widget _linha(String titulo, String dica, String unidade, int valor, int max,
      int passo, ValueChanged<int> aoMudar) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(titulo, style: t.titleMedium)),
              Text('${valor >= max ? '$max ou mais' : valor} $unidade',
                  style: t.titleMedium),
            ],
          ),
          Text(dica, style: t.bodyMedium),
          Slider(
            value: valor.clamp(0, max).toDouble(),
            max: max.toDouble(),
            divisions: max ~/ passo,
            label: '$valor',
            onChanged: (v) => setState(() => aoMudar(v.round())),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.valores;
    return Column(
      children: [
        _linha('Corrida sem parar', 'Em ritmo leve, sem caminhar.', 'min',
            v.corrida, 60, 1, (x) => v.corrida = x),
        _linha('Flexões completas', 'Seguidas, peito perto do chão.', '',
            v.flexoes, 60, 1, (x) => v.flexoes = x),
        if (widget.comBarra)
          _linha('Barras', 'Seguidas, queixo passando da barra.', '', v.barras,
              30, 1, (x) => v.barras = x),
        _linha('Agachamentos', 'Seguidos, sem peso.', '', v.agachamentos, 80, 1,
            (x) => v.agachamentos = x),
        _linha('Prancha', 'Tempo segurando com o corpo reto.', 's', v.prancha,
            180, 5, (x) => v.prancha = x),
      ],
    );
  }
}
