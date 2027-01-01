import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../armazem.dart';
import '../modelos.dart';
import '../nativo.dart';
import '../widgets/comuns.dart';
import '../widgets/grafico.dart';

const nomesMedida = ['Cintura', 'Peito', 'Braço', 'Coxa', 'Quadril'];

/// Medidas e fotos: mostram mudança que a balança esconde.
class TelaCorpo extends StatefulWidget {
  final Armazem armazem;
  const TelaCorpo({super.key, required this.armazem});

  @override
  State<TelaCorpo> createState() => _TelaCorpoState();
}

class _TelaCorpoState extends State<TelaCorpo> {
  String _qual = nomesMedida.first;

  Future<void> _medir() async {
    final d = widget.armazem.dados;
    final ultima = d.medidas.isEmpty ? null : d.medidas.last;
    final r = await showModalBottomSheet<Map<String, double>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FormMedidas(ultima: ultima),
    );
    if (r == null || r.isEmpty) return;
    final k = chaveDia(DateTime.now());
    d.medidas.removeWhere((m) => m.dia == k);
    d.medidas.add(Medida(k, r));
    await widget.armazem.salvar();
  }

  Future<void> _foto(ImageSource de) async {
    final msg = ScaffoldMessenger.of(context);
    try {
      final x = await ImagePicker()
          .pickImage(source: de, maxWidth: 1440, imageQuality: 85);
      final pasta = await Nativo.pastaFotos();
      if (x == null || pasta == null) return;
      final agora = DateTime.now();
      final destino = '$pasta/${agora.millisecondsSinceEpoch}.jpg';
      await File(x.path).copy(destino);
      await File(x.path).delete().catchError((_) => File(x.path));
      widget.armazem.dados.fotos.add(Foto(chaveDia(agora), destino));
      await widget.armazem.salvar();
    } catch (_) {
      msg.showSnackBar(
          const SnackBar(content: Text('Não consegui guardar a foto.')));
    }
  }

  Future<void> _apagar(Foto f) async {
    if (!await confirmar(context, 'Apagar esta foto?',
        'Ela será apagada do app e não dá para recuperar.', 'Apagar')) {
      return;
    }
    try {
      await File(f.arquivo).delete();
    } catch (_) {}
    widget.armazem.dados.fotos.remove(f);
    await widget.armazem.salvar();
  }

  Widget _imagem(Foto f) => ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Image.file(
          File(f.arquivo),
          fit: BoxFit.cover,
          cacheWidth: 500,
          errorBuilder: (_, __, ___) => ColoredBox(
            color: Theme.of(context).colorScheme.surfaceContainerHigh,
            child: const Center(child: Icon(Icons.image_not_supported)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final d = widget.armazem.dados;
    final pontos = [
      for (final m in d.medidas)
        if (m.cm[_qual] != null) Ponto(diaCurto(m.dia), m.cm[_qual]!),
    ];
    final fotos = d.fotos;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Medidas', style: t.titleLarge),
        const SizedBox(height: 4),
        Text(
            'Meça uma vez por mês, de manhã. Cintura menor com o mesmo peso é '
            'gordura indo embora.',
            style: t.bodyLarge),
        const SizedBox(height: 12),
        EscolhaUnica<String>(
          opcoes: {for (final n in nomesMedida) n: n},
          valor: _qual,
          aoMudar: (v) => setState(() => _qual = v),
        ),
        const SizedBox(height: 12),
        if (pontos.isEmpty)
          Text('Nenhuma medida de ${_qual.toLowerCase()} ainda.',
              style: t.bodyLarge)
        else if (pontos.length == 1)
          Text('${pontos.first.rotulo}: ${numero(pontos.first.valor)} cm',
              style: t.titleMedium)
        else
          Grafico(pontos: pontos, unidade: 'cm', barras: false),
        const SizedBox(height: 12),
        FilledButton.tonalIcon(
            onPressed: _medir,
            icon: const Icon(Icons.straighten),
            label: const Text('Registrar medidas')),
        const TituloSecao('Fotos'),
        Text(
            'Mesmo lugar, mesma luz, uma vez por mês. As fotos ficam só neste '
            'aparelho: não entram no backup nem na galeria.',
            style: t.bodyLarge),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton.tonalIcon(
                  onPressed: () => _foto(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text('Tirar')),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.tonalIcon(
                  onPressed: () => _foto(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Escolher')),
            ),
          ],
        ),
        if (fotos.length >= 2) ...[
          const SizedBox(height: 20),
          Text('Antes e agora', style: t.titleMedium),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final f in [fotos.first, fotos.last])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Column(
                      children: [
                        AspectRatio(aspectRatio: 0.7, child: _imagem(f)),
                        const SizedBox(height: 4),
                        Text(diaFalado(f.dia)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        if (fotos.isNotEmpty)
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 0.7,
            children: [
              for (final f in fotos.reversed)
                GestureDetector(
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (c) => Dialog(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(child: _imagem(f)),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextButton(
                                  onPressed: () {
                                    Navigator.of(c).pop();
                                    _apagar(f);
                                  },
                                  child: const Text('Apagar')),
                              Text(diaFalado(f.dia)),
                              TextButton(
                                  onPressed: () => Navigator.of(c).pop(),
                                  child: const Text('Fechar')),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  child: _imagem(f),
                ),
            ],
          ),
      ],
    );
  }
}

class _FormMedidas extends StatefulWidget {
  final Medida? ultima;
  const _FormMedidas({this.ultima});

  @override
  State<_FormMedidas> createState() => _FormMedidasState();
}

class _FormMedidasState extends State<_FormMedidas> {
  final _c = {for (final n in nomesMedida) n: TextEditingController()};
  String? _erro;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _salvar() {
    final out = <String, double>{};
    for (final e in _c.entries) {
      if (e.value.text.trim().isEmpty) continue;
      final v = lerNumero(e.value.text);
      if (v == null || v < 10 || v > 250) {
        setState(() => _erro = 'Confira ${e.key.toLowerCase()}, em cm.');
        return;
      }
      out[e.key] = v;
    }
    Navigator.of(context).pop(out);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
              24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Medidas de hoje',
                  style: Theme.of(context).textTheme.headlineSmall),
              const Text('Preencha só o que mediu.'),
              const SizedBox(height: 16),
              for (final n in nomesMedida)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(
                    controller: _c[n],
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: n,
                      suffixText: 'cm',
                      helperText: widget.ultima?.cm[n] == null
                          ? null
                          : 'Última: ${numero(widget.ultima!.cm[n]!)} cm',
                    ),
                  ),
                ),
              if (_erro != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_erro!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                ),
              FilledButton(onPressed: _salvar, child: const Text('Salvar')),
            ],
          ),
        ),
      );
}
