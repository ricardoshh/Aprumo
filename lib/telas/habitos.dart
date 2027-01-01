import 'package:flutter/material.dart';

import '../armazem.dart';
import '../modelos.dart';
import '../widgets/comuns.dart';
import '../widgets/grafico.dart';

const _noites = {
  1: (Icons.sentiment_dissatisfied_outlined, 'Mal'),
  2: (Icons.sentiment_neutral_outlined, 'Mais ou menos'),
  3: (Icons.sentiment_satisfied_outlined, 'Bem'),
};
const motivosRuins = [
  'Dormi tarde',
  'Celular na cama',
  'Café ou energético',
  'Cabeça cheia',
  'Calor ou barulho',
  'Acordei várias vezes',
  'Dor',
];
const motivosBons = [
  'Dormi cedo',
  'Sem celular',
  'Treinei no dia',
  'Quarto fresco e escuro',
  'Jantar leve',
];

/// 450 -> "7 h 30"
String horas(int min) => min > 0 && min < 60
    ? '$min min'
    : '${min ~/ 60} h${min % 60 == 0 ? '' : ' ${(min % 60).toString().padLeft(2, '0')}'}';

/// 1850 -> "1,85 L"
String litros(int ml) {
  final t = (ml / 1000).toStringAsFixed(2).replaceAll('.', ',');
  return '${t.replaceFirst(RegExp(r',?0+$'), '')} L';
}

Widget _caixa(BuildContext c, {required Widget child, VoidCallback? aoTocar}) =>
    Material(
      color: Theme.of(c).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: aoTocar,
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    );

void _ir(BuildContext c, Widget w) =>
    Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => w));

// -------------------------------------------------------------------- sono

class CartaoSono extends StatelessWidget {
  final Armazem armazem;
  const CartaoSono({super.key, required this.armazem});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final d = armazem.dados.diario[chaveDia(DateTime.now())];
    if (d == null || d.sono == 0) {
      return _caixa(
        context,
        child: Row(
          children: [
            Expanded(child: Text('Como dormiu?', style: t.titleMedium)),
            for (final e in _noites.entries)
              IconButton.filledTonal(
                tooltip: e.value.$2,
                onPressed: () {
                  armazem.diarioHoje.sono = e.key;
                  armazem.salvar();
                  detalharSono(context, armazem);
                },
                icon: Icon(e.value.$1),
              ),
          ],
        ),
      );
    }
    final leve = armazem.motor.dormiuMal(DateTime.now());
    final resto = [
      if (d.sonoMin > 0) horas(d.sonoMin),
      for (final m in d.motivos) m.toLowerCase(),
    ].join(', ');
    return _caixa(
      context,
      aoTocar: () => _ir(context, TelaSono(armazem: armazem)),
      child: Row(
        children: [
          Icon(_noites[d.sono]!.$1, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    const {
                      1: 'Dormiu mal',
                      2: 'Dormiu mais ou menos',
                      3: 'Dormiu bem',
                    }[d.sono]!,
                    style: t.titleMedium),
                if (resto.isNotEmpty) Text(resto),
                if (leve) const Text('Aliviei o treino de hoje.'),
              ],
            ),
          ),
          TextButton(
              onPressed: () => detalharSono(context, armazem),
              child: const Text('Detalhar')),
        ],
      ),
    );
  }
}

Future<void> detalharSono(BuildContext context, Armazem armazem) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _DetalheSono(armazem: armazem),
    );

class _DetalheSono extends StatefulWidget {
  final Armazem armazem;
  const _DetalheSono({required this.armazem});

  @override
  State<_DetalheSono> createState() => _DetalheSonoState();
}

class _DetalheSonoState extends State<_DetalheSono> {
  late final Diario d = widget.armazem.diarioHoje;
  late int _sono = d.sono;
  late int _min = d.sonoMin;
  late final Set<String> _motivos = {...d.motivos};
  late final _nota = TextEditingController(text: d.nota);

  @override
  void dispose() {
    _nota.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final lista = _sono == 3 ? motivosBons : motivosRuins;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            24, 0, 24, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Sua noite', style: t.headlineSmall),
            const SizedBox(height: 12),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                for (final e in _noites.entries)
                  ButtonSegment(
                      value: e.key,
                      icon: Icon(e.value.$1),
                      tooltip: e.value.$2),
              ],
              selected: {_sono},
              onSelectionChanged: (s) => setState(() {
                _sono = s.first;
                _motivos.clear();
              }),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                    child: Text('Quantas horas?', style: t.titleMedium)),
                IconButton.outlined(
                    tooltip: 'Menos 30 minutos',
                    onPressed:
                        _min > 0 ? () => setState(() => _min -= 30) : null,
                    icon: const Icon(Icons.remove)),
                SizedBox(
                  width: 92,
                  child: Text(_min == 0 ? '-' : horas(_min),
                      textAlign: TextAlign.center, style: t.titleLarge),
                ),
                IconButton.outlined(
                    tooltip: 'Mais 30 minutos',
                    onPressed: _min < 840
                        ? () => setState(
                            () => _min = _min == 0 ? 420 : _min + 30)
                        : null,
                    icon: const Icon(Icons.add)),
              ],
            ),
            const SizedBox(height: 16),
            Text(_sono == 3 ? 'O que ajudou?' : 'O que atrapalhou?',
                style: t.titleMedium),
            const SizedBox(height: 8),
            Escolhas<String>(
              opcoes: {for (final m in lista) m: m},
              marcados: _motivos,
              aoMudar: (v, m) =>
                  setState(() => m ? _motivos.add(v) : _motivos.remove(v)),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _nota,
              maxLines: 3,
              minLines: 1,
              textCapitalization: TextCapitalization.sentences,
              decoration:
                  const InputDecoration(labelText: 'Quer anotar algo?'),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () {
                d
                  ..sono = _sono
                  ..sonoMin = _min
                  ..motivos = _motivos.toList()
                  ..nota = _nota.text.trim();
                widget.armazem.salvar();
                Navigator.of(context).pop();
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dias do diário, do mais antigo ao mais novo.
List<(DateTime, Diario?)> _ultimos(Armazem a, int n) {
  final hoje = DateTime.now();
  return [
    for (var i = n - 1; i >= 0; i--)
      (maisDias(hoje, -i), a.dados.diario[chaveDia(maisDias(hoje, -i))]),
  ];
}

class TelaSono extends StatelessWidget {
  final Armazem armazem;
  const TelaSono({super.key, required this.armazem});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Sono')),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: armazem,
            builder: (context, _) {
              final t = Theme.of(context).textTheme;
              final l = _ultimos(armazem, 30);
              final com = l.where((e) => (e.$2?.sono ?? 0) > 0).toList();
              final minutos = [
                for (final e in com)
                  if (e.$2!.sonoMin > 0) e.$2!.sonoMin,
              ];
              final media = minutos.isEmpty
                  ? 0
                  : minutos.reduce((a, b) => a + b) ~/ minutos.length;
              final motivos = <String, int>{};
              for (final e in com) {
                for (final m in e.$2!.motivos) {
                  motivos[m] = (motivos[m] ?? 0) + 1;
                }
              }
              final ordem = motivos.entries.toList()
                ..sort((a, b) => b.value.compareTo(a.value));
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  CartaoSono(armazem: armazem),
                  const TituloSecao('Últimas 2 semanas'),
                  if (minutos.isEmpty)
                    Text('Informe as horas dormidas para ver o gráfico.',
                        style: t.bodyLarge)
                  else ...[
                    Grafico(
                      barras: true,
                      pontos: [
                        for (final e in l.skip(16))
                          Ponto(diaCurto(chaveDia(e.$1)),
                              (e.$2?.sonoMin ?? 0) / 60),
                      ],
                      escrever: (v) =>
                          v == 0 ? 'sem registro' : horas((v * 60).round()),
                    ),
                    const SizedBox(height: 12),
                    Text(
                        'Média de ${horas(media)} nos últimos 30 dias. '
                        '${media < 420 ? 'Adultos precisam de pelo menos 7 horas.' : 'Dentro do recomendado para adultos, que é de 7 horas ou mais.'}',
                        style: t.bodyLarge),
                  ],
                  if (ordem.isNotEmpty) ...[
                    const TituloSecao('O que mais aparece'),
                    for (final e in ordem.take(5))
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(motivosBons.contains(e.key)
                            ? Icons.thumb_up_outlined
                            : Icons.thumb_down_outlined),
                        title: Text(e.key),
                        trailing: Text(
                            '${e.value} ${e.value == 1 ? 'noite' : 'noites'}'),
                      ),
                  ],
                  const TituloSecao('Noites'),
                  if (com.isEmpty)
                    Text('Nada registrado ainda.', style: t.bodyLarge),
                  for (final e in com.reversed)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(_noites[e.$2!.sono]!.$1),
                      title: Text([
                        diaFalado(chaveDia(e.$1)),
                        if (e.$2!.sonoMin > 0) horas(e.$2!.sonoMin),
                      ].join(', ')),
                      subtitle: e.$2!.nota.isEmpty && e.$2!.motivos.isEmpty
                          ? null
                          : Text([
                              if (e.$2!.motivos.isNotEmpty)
                                e.$2!.motivos.join(', '),
                              if (e.$2!.nota.isNotEmpty) e.$2!.nota,
                            ].join('. ')),
                    ),
                ],
              );
            },
          ),
        ),
      );
}

// -------------------------------------------------------------------- água

void _beber(Armazem a, int ml) {
  a.diarioHoje.goles.add(ml);
  a.salvar();
}

/// Pede um valor em ml. Devolve null se cancelar.
Future<int?> pedirMl(BuildContext context, String titulo,
        {String texto = '', int min = 10, int max = 3000}) =>
    showDialog<int>(
        context: context,
        builder: (_) =>
            _DialogoMl(titulo: titulo, texto: texto, min: min, max: max));

class _DialogoMl extends StatefulWidget {
  final String titulo;
  final String texto;
  final int min;
  final int max;
  const _DialogoMl(
      {required this.titulo,
      required this.texto,
      required this.min,
      required this.max});

  @override
  State<_DialogoMl> createState() => _DialogoMlState();
}

class _DialogoMlState extends State<_DialogoMl> {
  late final _c = TextEditingController(text: widget.texto);
  String? _erro;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _ok() {
    final v = int.tryParse(_c.text.trim().replaceAll('.', ''));
    if (v == null || v < widget.min || v > widget.max) {
      setState(() => _erro =
          'De ${milhar(widget.min)} a ${milhar(widget.max)} ml.');
      return;
    }
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.titulo),
        content: TextField(
          controller: _c,
          autofocus: true,
          keyboardType: TextInputType.number,
          onSubmitted: (_) => _ok(),
          decoration: InputDecoration(suffixText: 'ml', errorText: _erro),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar')),
          FilledButton(onPressed: _ok, child: const Text('Salvar')),
        ],
      );
}

class CartaoAgua extends StatelessWidget {
  final Armazem armazem;
  const CartaoAgua({super.key, required this.armazem});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final hoje = DateTime.now();
    final d = armazem.dados.diario[chaveDia(hoje)];
    final ml = d?.agua ?? 0;
    final meta = armazem.motor.metaAgua(hoje);
    return _caixa(
      context,
      aoTocar: () => _ir(context, TelaAgua(armazem: armazem)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.water_drop_outlined, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Text('${milhar(ml)} de ${milhar(meta)} ml',
                    style: t.titleMedium),
              ),
              IconButton(
                tooltip: 'Desfazer o último',
                onPressed: ml > 0
                    ? () {
                        d!.goles.removeLast();
                        armazem.salvar();
                      }
                    : null,
                icon: const Icon(Icons.undo),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
                minHeight: 12, value: (ml / meta).clamp(0.0, 1.0)),
          ),
          const SizedBox(height: 6),
          Text(ml >= meta
              ? 'Meta de água batida.'
              : 'Faltam ${milhar(meta - ml)} ml.'),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final v in const [200, 300, 500]) ...[
                Expanded(
                  child: FilledButton.tonal(
                    style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        padding: EdgeInsets.zero),
                    onPressed: () => _beber(armazem, v),
                    child: Text('+$v'),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      padding: EdgeInsets.zero),
                  onPressed: () async {
                    final v = await pedirMl(context, 'Quanto bebeu?');
                    if (v != null) _beber(armazem, v);
                  },
                  child: const Text('Outro'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class TelaAgua extends StatelessWidget {
  final Armazem armazem;
  const TelaAgua({super.key, required this.armazem});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Água')),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: armazem,
            builder: (context, _) {
              final t = Theme.of(context).textTheme;
              final m = armazem.motor;
              final l = _ultimos(armazem, 14);
              final com = l.where((e) => (e.$2?.agua ?? 0) > 0).toList();
              final bateu =
                  com.where((e) => e.$2!.agua >= m.metaAgua(e.$1)).length;
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  CartaoAgua(armazem: armazem),
                  const TituloSecao('Últimas 2 semanas'),
                  if (com.isEmpty)
                    Text('Aparece depois do primeiro registro.',
                        style: t.bodyLarge)
                  else ...[
                    Grafico(
                      barras: true,
                      pontos: [
                        for (final e in l)
                          Ponto(diaCurto(chaveDia(e.$1)),
                              (e.$2?.agua ?? 0).toDouble()),
                      ],
                      escrever: (v) =>
                          v == 0 ? 'sem registro' : litros(v.round()),
                    ),
                    const SizedBox(height: 12),
                    Text(
                        'Bateu a meta em $bateu de ${com.length} '
                        '${com.length == 1 ? 'dia registrado' : 'dias registrados'}.',
                        style: t.bodyLarge),
                  ],
                  MetaAgua(armazem: armazem),
                ],
              );
            },
          ),
        ),
      );
}

/// De onde vem a meta, e como trocar.
class MetaAgua extends StatelessWidget {
  final Armazem armazem;
  const MetaAgua({super.key, required this.armazem});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = armazem.perfil!;
    final hoje = DateTime.now();
    final auto = p.metaAgua == 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const TituloSecao('Sua meta'),
        Text('${litros(armazem.motor.metaAgua(hoje))} hoje',
            style: t.headlineSmall),
        const SizedBox(height: 4),
        Text(
            auto
                ? 'Calculada com seu peso e sua altura: 35 ml por quilo, e o '
                    'peso acima do esperado para a altura conta menos, porque '
                    'gordura guarda pouca água. Em dia de treino soma 500 ml.'
                : 'Você escolheu esta meta.',
            style: t.bodyLarge),
        const SizedBox(height: 8),
        Text(
            'É uma estimativa. No calor ou suando muito, beba mais. Com '
            'problema no coração ou nos rins, siga o seu médico.',
            style: t.bodyMedium),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton(
              onPressed: () async {
                final v = await pedirMl(context, 'Meta por dia',
                    texto: '${armazem.motor.metaAgua(hoje)}',
                    min: 500,
                    max: 6000);
                if (v == null) return;
                p.metaAgua = v;
                armazem.salvar();
              },
              child: const Text('Definir outra meta'),
            ),
            if (!auto)
              OutlinedButton(
                onPressed: () {
                  p.metaAgua = 0;
                  armazem.salvar();
                },
                child: const Text('Voltar ao cálculo'),
              ),
          ],
        ),
      ],
    );
  }
}
