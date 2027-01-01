import 'package:flutter/material.dart';

import '../armazem.dart';
import '../financas.dart';
import '../modelos.dart';
import '../motor.dart';
import '../widgets/comuns.dart';
import 'calendario.dart';
import 'estudos.dart';

class TelaTarefas extends StatefulWidget {
  final Armazem armazem;
  const TelaTarefas({super.key, required this.armazem});

  @override
  State<TelaTarefas> createState() => _TelaTarefasState();
}

class _TelaTarefasState extends State<TelaTarefas> {
  /// 0 = tarefas, 1 = metas, 2 = calendário, 3 = estudos.
  int _parte = 0;
  bool get _metas => _parte == 1;

  @override
  Widget build(BuildContext context) => Scaffold(
        floatingActionButton: _parte >= 2 ? null : FloatingActionButton.extended(
          onPressed: () => _metas
              ? editarMeta(context, widget.armazem)
              : editarTarefa(context, widget.armazem),
          icon: const Icon(Icons.add),
          label: Text(_metas ? 'Nova meta' : 'Nova tarefa'),
        ),
        body: _parte == 3
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                      child: _seletor()),
                  Expanded(child: TelaEstudos(armazem: widget.armazem)),
                ],
              )
            : ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
          children: [
            _seletor(),
            if (_parte == 2)
              Calendario(armazem: widget.armazem)
            else
              ...(_metas ? _listaMetas() : _listaTarefas()),
          ],
        ),
      );

  /// Com letra grande, rola para o lado em vez de cortar.
  Widget _seletor() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SegmentedButton<int>(
          showSelectedIcon: false,
          style: const ButtonStyle(
              padding: WidgetStatePropertyAll(
                  EdgeInsets.symmetric(horizontal: 8))),
          segments: const [
            ButtonSegment(value: 0, label: Text('Tarefas')),
            ButtonSegment(value: 1, label: Text('Metas')),
            ButtonSegment(value: 2, label: Text('Calendário')),
            ButtonSegment(value: 3, label: Text('Estudos')),
          ],
          selected: {_parte},
          onSelectionChanged: (s) => setState(() => _parte = s.first),
        ),
      );

  List<Widget> _listaTarefas() {
    final hoje = DateTime.now();
    final k = chaveDia(hoje);
    final m = widget.armazem.motor;
    final t = Theme.of(context).textTheme;
    final todas = widget.armazem.dados.tarefas;
    final proximas = todas
        .where((x) =>
            x.repete.isEmpty &&
            !x.concluida &&
            x.dia != null &&
            x.dia!.compareTo(k) > 0)
        .toList()
      ..sort((a, b) => a.dia!.compareTo(b.dia!));
    final semDia = todas.where(
        (x) => x.dia == null && !x.concluida && x.repete.isEmpty).toList();
    final repetem = todas.where((x) => x.repete.isNotEmpty).toList();
    final feitas = todas
        .where((x) => x.concluida && !x.feitas.contains(k))
        .toList()
      ..sort((a, b) => b.feitas.last.compareTo(a.feitas.last));
    final doDia = m.tarefasDo(hoje);
    return [
      const SizedBox(height: 12),
      Text('Cada tarefa vale ${Motor.pontosTarefa} pontos, até '
          '${Motor.tarefasPagasPorDia} por dia.', style: t.bodyMedium),
      if (m.atrasadas(hoje).isNotEmpty) ...[
        const TituloSecao('Atrasadas'),
        for (final x in m.atrasadas(hoje))
          LinhaTarefa(armazem: widget.armazem, tarefa: x, mostrarDia: true),
      ],
      const TituloSecao('Hoje'),
      if (doDia.isEmpty) Text('Nada marcado para hoje.', style: t.bodyLarge),
      for (final x in doDia) LinhaTarefa(armazem: widget.armazem, tarefa: x),
      if (proximas.isNotEmpty) ...[
        const TituloSecao('Próximas'),
        for (final x in proximas)
          LinhaTarefa(armazem: widget.armazem, tarefa: x, mostrarDia: true),
      ],
      if (semDia.isNotEmpty) ...[
        const TituloSecao('Algum dia'),
        for (final x in semDia) LinhaTarefa(armazem: widget.armazem, tarefa: x),
      ],
      if (repetem.isNotEmpty) ...[
        const TituloSecao('Que se repetem'),
        for (final x in repetem)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.repeat),
            title: Text(x.titulo),
            subtitle: Text(_repeticao(x)),
            onTap: () => editarTarefa(context, widget.armazem, tarefa: x),
          ),
      ],
      if (feitas.isNotEmpty) ...[
        const TituloSecao('Concluídas'),
        for (final x in feitas.take(20))
          LinhaTarefa(armazem: widget.armazem, tarefa: x),
      ],
    ];
  }

  String _repeticao(Tarefa x) {
    final d = DateTime.parse(x.dia!);
    return switch (x.repete) {
      'semanal' => 'Toda semana: ${nomesDia[d.weekday - 1]}',
      'mensal' => 'Todo mês, dia ${d.day}',
      _ => 'Todo dia',
    };
  }

  List<Widget> _listaMetas() {
    final t = Theme.of(context).textTheme;
    final cores = Theme.of(context).colorScheme;
    final m = widget.armazem.motor;
    final metas = [...widget.armazem.dados.metas]
      ..sort((a, b) => a.mes.compareTo(b.mes));
    final porMes = <String, List<Meta>>{};
    for (final x in metas) {
      porMes.putIfAbsent(x.mes, () => []).add(x);
    }
    return [
      const SizedBox(height: 12),
      Text(
          metas.isEmpty
              ? 'Uma meta é algo maior, com prazo, dividido em tarefas '
                  'pequenas. Crie a primeira.'
              : 'Concluir uma meta vale ${Motor.pontosMeta} pontos.',
          style: t.bodyLarge),
      for (final e in porMes.entries) ...[
        TituloSecao(nomeDoMes(mesDaChave('${e.key}-01'))),
        for (final x in e.value)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: x.concluidaEm != null
                  ? cores.surfaceContainerHighest
                  : cores.surfaceContainerLow,
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) =>
                        TelaMeta(armazem: widget.armazem, meta: x))),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(x.titulo, style: t.titleMedium),
                      const SizedBox(height: 8),
                      _Progresso(m.progressoMeta(x), x.concluidaEm != null),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    ];
  }
}

class _Progresso extends StatelessWidget {
  final (int, int) p;
  final bool fim;
  const _Progresso(this.p, this.fim);

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                  minHeight: 10,
                  value: fim ? 1 : (p.$2 == 0 ? 0 : p.$1 / p.$2)),
            ),
          ),
          const SizedBox(width: 12),
          Text(fim
              ? 'Concluída'
              : p.$2 == 0
                  ? 'Sem tarefas'
                  : '${p.$1} de ${p.$2}'),
        ],
      );
}

class LinhaTarefa extends StatelessWidget {
  final Armazem armazem;
  final Tarefa tarefa;
  final bool mostrarDia;
  const LinhaTarefa(
      {super.key,
      required this.armazem,
      required this.tarefa,
      this.mostrarDia = false});

  @override
  Widget build(BuildContext context) {
    final hoje = DateTime.now();
    final feita =
        tarefa.concluida || tarefa.feitas.contains(chaveDia(hoje));
    final meta = armazem.dados.metas
        .where((m) => m.id == tarefa.metaId)
        .map((m) => m.titulo)
        .firstOrNull;
    final nota = [
      if (mostrarDia && tarefa.dia != null) diaFalado(tarefa.dia!),
      if (meta != null) meta,
    ].join(', ');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Checkbox(
        value: feita,
        onChanged: (_) {
          armazem.motor.alternarTarefa(tarefa, hoje);
          armazem.salvar();
        },
      ),
      title: Text(tarefa.titulo,
          style: feita
              ? const TextStyle(decoration: TextDecoration.lineThrough)
              : null),
      subtitle: nota.isEmpty ? null : Text(nota),
      onTap: () => editarTarefa(context, armazem, tarefa: tarefa),
    );
  }
}

Future<void> editarTarefa(BuildContext context, Armazem armazem,
        {Tarefa? tarefa, String? metaId, String? dia}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) =>
          _FormTarefa(
              armazem: armazem, tarefa: tarefa, metaId: metaId, dia: dia),
    );

class _FormTarefa extends StatefulWidget {
  final Armazem armazem;
  final Tarefa? tarefa;
  final String? metaId;
  final String? dia;
  const _FormTarefa(
      {required this.armazem, this.tarefa, this.metaId, this.dia});

  @override
  State<_FormTarefa> createState() => _FormTarefaState();
}

class _FormTarefaState extends State<_FormTarefa> {
  late final _titulo = TextEditingController(text: widget.tarefa?.titulo);
  late String? _dia = widget.tarefa != null
      ? widget.tarefa!.dia
      : widget.dia ??
          (widget.metaId == null ? chaveDia(DateTime.now()) : null);
  late String _repete = widget.tarefa?.repete ?? '';
  late String? _meta = widget.tarefa?.metaId ?? widget.metaId;
  String? _erro;

  @override
  void dispose() {
    _titulo.dispose();
    super.dispose();
  }

  void _salvar() {
    final s = _titulo.text.trim();
    if (s.isEmpty) {
      setState(() => _erro = 'Escreva o que precisa fazer.');
      return;
    }
    final d = widget.armazem.dados;
    final t = widget.tarefa ?? Tarefa(id: novoId(), titulo: s);
    t
      ..titulo = s
      ..repete = _repete
      ..dia = _dia ?? (_repete.isEmpty ? null : chaveDia(DateTime.now()))
      ..metaId = _meta;
    if (widget.tarefa == null) d.tarefas.add(t);
    widget.armazem.salvar();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final hoje = DateTime.now();
    final metas = widget.armazem.dados.metas
        .where((m) => m.concluidaEm == null || m.id == _meta);
    final k = {
      'hoje': chaveDia(hoje),
      'amanha': chaveDia(maisDias(hoje, 1)),
    };
    final outro = _dia != null && !k.containsValue(_dia);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _titulo,
              autofocus: widget.tarefa == null,
              textCapitalization: TextCapitalization.sentences,
              decoration:
                  InputDecoration(labelText: 'Tarefa', errorText: _erro),
              onSubmitted: (_) => _salvar(),
            ),
            const SizedBox(height: 20),
            Text('Quando', style: t.titleMedium),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                    label: const Text('Hoje'),
                    selected: _dia == k['hoje'],
                    onSelected: (_) => setState(() => _dia = k['hoje'])),
                ChoiceChip(
                    label: const Text('Amanhã'),
                    selected: _dia == k['amanha'],
                    onSelected: (_) => setState(() => _dia = k['amanha'])),
                ChoiceChip(
                  label: Text(outro ? diaFalado(_dia!) : 'Escolher dia'),
                  selected: outro,
                  onSelected: (_) async {
                    final d = await escolherDia(context,
                        _dia == null ? hoje : DateTime.parse(_dia!));
                    if (d != null) setState(() => _dia = chaveDia(d));
                  },
                ),
                if (_repete.isEmpty)
                  ChoiceChip(
                      label: const Text('Algum dia'),
                      selected: _dia == null,
                      onSelected: (_) => setState(() => _dia = null)),
              ],
            ),
            const SizedBox(height: 16),
            Text('Repete', style: t.titleMedium),
            EscolhaUnica<String>(
              opcoes: const {
                '': 'Não',
                'diaria': 'Todo dia',
                'semanal': 'Toda semana',
                'mensal': 'Todo mês',
              },
              valor: _repete,
              aoMudar: (v) => setState(() => _repete = v),
            ),
            if (metas.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('Faz parte de uma meta?', style: t.titleMedium),
              EscolhaUnica<String?>(
                opcoes: {null: 'Não', for (final m in metas) m.id: m.titulo},
                valor: _meta,
                aoMudar: (v) => setState(() => _meta = v),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(onPressed: _salvar, child: const Text('Salvar')),
            if (widget.tarefa != null)
              TextButton(
                onPressed: () {
                  widget.armazem.dados.tarefas.remove(widget.tarefa);
                  widget.armazem.salvar();
                  Navigator.of(context).pop();
                },
                child: const Text('Apagar tarefa'),
              ),
          ],
        ),
      ),
    );
  }
}

Future<void> editarMeta(BuildContext context, Armazem armazem, {Meta? meta}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FormMeta(armazem: armazem, meta: meta),
    );

class _FormMeta extends StatefulWidget {
  final Armazem armazem;
  final Meta? meta;
  const _FormMeta({required this.armazem, this.meta});

  @override
  State<_FormMeta> createState() => _FormMetaState();
}

class _FormMetaState extends State<_FormMeta> {
  late final _titulo = TextEditingController(text: widget.meta?.titulo);
  final _tarefas = TextEditingController();
  late int _mes = widget.meta == null
      ? mesDe(DateTime.now())
      : mesDaChave('${widget.meta!.mes}-01');
  String? _erro;

  @override
  void dispose() {
    _titulo.dispose();
    _tarefas.dispose();
    super.dispose();
  }

  void _salvar() {
    final s = _titulo.text.trim();
    if (s.isEmpty) {
      setState(() => _erro = 'Escreva a meta.');
      return;
    }
    final d = widget.armazem.dados;
    final mes = chaveDia(inicioDoMes(_mes)).substring(0, 7);
    final m = widget.meta ?? Meta(id: novoId(), titulo: s, mes: mes);
    m
      ..titulo = s
      ..mes = mes;
    if (widget.meta == null) d.metas.add(m);
    var i = 0;
    for (final l in _tarefas.text.split('\n')) {
      if (l.trim().isEmpty) continue;
      d.tarefas.add(Tarefa(
          id: '${novoId()}_${i++}', titulo: l.trim(), metaId: m.id));
    }
    widget.armazem.salvar();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
              24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _titulo,
                autofocus: widget.meta == null,
                textCapitalization: TextCapitalization.sentences,
                decoration:
                    InputDecoration(labelText: 'Meta', errorText: _erro),
              ),
              const SizedBox(height: 12),
              SeletorMes(
                  mes: _mes, aoMudar: (m) => setState(() => _mes = m)),
              const SizedBox(height: 12),
              TextField(
                controller: _tarefas,
                minLines: 3,
                maxLines: 8,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                    labelText: 'Tarefas, uma por linha',
                    alignLabelWithHint: true),
              ),
              const SizedBox(height: 20),
              FilledButton(onPressed: _salvar, child: const Text('Salvar')),
            ],
          ),
        ),
      );
}

/// "< Janeiro de 2027 >"
class SeletorMes extends StatelessWidget {
  final int mes;
  final ValueChanged<int> aoMudar;
  const SeletorMes({super.key, required this.mes, required this.aoMudar});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          IconButton(
              tooltip: 'Mês anterior',
              onPressed: () => aoMudar(mes - 1),
              icon: const Icon(Icons.chevron_left)),
          Expanded(
              child: Text(nomeDoMes(mes),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge)),
          IconButton(
              tooltip: 'Próximo mês',
              onPressed: () => aoMudar(mes + 1),
              icon: const Icon(Icons.chevron_right)),
        ],
      );
}

class TelaMeta extends StatelessWidget {
  final Armazem armazem;
  final Meta meta;
  const TelaMeta({super.key, required this.armazem, required this.meta});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Meta'),
          actions: [
            IconButton(
                tooltip: 'Editar',
                onPressed: () => editarMeta(context, armazem, meta: meta),
                icon: const Icon(Icons.edit_outlined)),
            IconButton(
              tooltip: 'Apagar',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                final nav = Navigator.of(context);
                if (!await confirmar(context, 'Apagar a meta?',
                    'As tarefas dela também serão apagadas.', 'Apagar')) {
                  return;
                }
                armazem.dados.metas.remove(meta);
                armazem.dados.tarefas.removeWhere((t) => t.metaId == meta.id);
                await armazem.salvar();
                nav.pop();
              },
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => editarTarefa(context, armazem, metaId: meta.id),
          icon: const Icon(Icons.add),
          label: const Text('Tarefa'),
        ),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: armazem,
            builder: (context, _) {
              final m = armazem.motor;
              final t = Theme.of(context).textTheme;
              final p = m.progressoMeta(meta);
              final fim = meta.concluidaEm != null;
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                children: [
                  Text(meta.titulo, style: t.headlineMedium),
                  Text('Até ${nomeDoMes(mesDaChave('${meta.mes}-01')).toLowerCase()}',
                      style: t.bodyLarge),
                  const SizedBox(height: 16),
                  _Progresso(p, fim),
                  const SizedBox(height: 16),
                  for (final x in armazem.dados.tarefas
                      .where((x) => x.metaId == meta.id))
                    LinhaTarefa(armazem: armazem, tarefa: x, mostrarDia: true),
                  const SizedBox(height: 16),
                  if (fim)
                    OutlinedButton(
                        onPressed: () {
                          m.alternarMeta(meta, DateTime.now());
                          armazem.salvar();
                        },
                        child: const Text('Reabrir meta'))
                  else
                    FilledButton(
                      onPressed: p.$2 > 0 && p.$1 == p.$2
                          ? () {
                              m.alternarMeta(meta, DateTime.now());
                              armazem.salvar();
                            }
                          : null,
                      child: const Text('Concluir meta'),
                    ),
                  if (!fim && p.$1 < p.$2)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text('Libera quando todas as tarefas estiverem '
                          'feitas.'),
                    ),
                ],
              );
            },
          ),
        ),
      );
}
