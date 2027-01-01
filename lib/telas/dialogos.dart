import 'package:flutter/material.dart';

import '../armazem.dart';
import '../modelos.dart';
import '../widgets/comuns.dart';

Future<void> pedirPeso(BuildContext context, Armazem armazem) async {
  final kg = await showDialog<double>(
    context: context,
    builder: (_) => const _DialogoPeso(),
  );
  if (kg != null) await armazem.pesar(kg);
}

Future<void> pedirNascimento(BuildContext context, Armazem armazem) async {
  final atual = armazem.perfil!.nascimento;
  final c = TextEditingController(
      text: atual == null
          ? ''
          : atual.split('-').reversed.join('/'));
  String? erro;
  final data = await showDialog<DateTime>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, mudar) => AlertDialog(
        title: const Text('Data de nascimento'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.datetime,
          decoration:
              InputDecoration(hintText: 'dia/mês/ano', errorText: erro),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              final d = lerData(c.text);
              final ano = DateTime.now().year;
              if (d == null || d.year < ano - 100 || d.year > ano - 10) {
                mudar(() => erro = 'Exemplo: 1/7/2001');
              } else {
                Navigator.of(ctx).pop(d);
              }
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    ),
  );
  if (data == null) return;
  armazem.perfil!.nascimento = chaveDia(data);
  await armazem.salvar();
}

class _DialogoPeso extends StatefulWidget {
  const _DialogoPeso();

  @override
  State<_DialogoPeso> createState() => _DialogoPesoState();
}

class _DialogoPesoState extends State<_DialogoPeso> {
  final _c = TextEditingController();
  String? _erro;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _salvar() {
    final v = lerNumero(_c.text);
    if (v == null || v < 30 || v > 300) {
      setState(() => _erro = 'Exemplo: 82,5');
      return;
    }
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Peso de hoje'),
        content: TextField(
          controller: _c,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(suffixText: 'kg', errorText: _erro),
          onSubmitted: (_) => _salvar(),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar')),
          FilledButton(onPressed: _salvar, child: const Text('Salvar')),
        ],
      );
}

void abrirTeste(BuildContext context, Armazem armazem) {
  Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => TelaTeste(armazem: armazem)));
}

class TelaTeste extends StatefulWidget {
  final Armazem armazem;
  const TelaTeste({super.key, required this.armazem});

  @override
  State<TelaTeste> createState() => _TelaTesteState();
}

class _TelaTesteState extends State<TelaTeste> {
  late final ValoresTeste _v = widget.armazem.dados.avaliacoes.isEmpty
      ? ValoresTeste()
      : ValoresTeste.de(widget.armazem.dados.avaliacoes.last);

  @override
  Widget build(BuildContext context) {
    final a = widget.armazem;
    return Scaffold(
      appBar: AppBar(title: const Text('Refazer o teste')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
                'Aqueça 5 minutos. Faça cada item até onde conseguir com boa '
                'forma e descanse bem entre eles. O plano se ajusta ao '
                'resultado.',
                style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 24),
            FormularioTeste(
                valores: _v,
                comBarra: a.perfil!.equipamentos.contains('barra')),
            FilledButton(
              onPressed: () async {
                final nav = Navigator.of(context);
                await a.reavaliar(_v.avaliacao(DateTime.now()));
                nav.pop();
              },
              child: const Text('Salvar resultado'),
            ),
          ],
        ),
      ),
    );
  }
}
