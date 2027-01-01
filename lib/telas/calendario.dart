import 'package:flutter/material.dart';

import '../armazem.dart';
import '../estudos.dart';
import '../financas.dart';
import '../modelos.dart';
import '../widgets/comuns.dart';
import 'estudos.dart';
import 'financas.dart';
import 'financas_formularios.dart';
import 'tarefas.dart';

/// Mês com treinos, tarefas e dinheiro. Toque no dia para ver e acrescentar.
class Calendario extends StatefulWidget {
  final Armazem armazem;
  const Calendario({super.key, required this.armazem});

  @override
  State<Calendario> createState() => _CalendarioState();
}

class _CalendarioState extends State<Calendario> {
  final DateTime _hoje = DateTime.now();
  late int _mes = mesDe(_hoje);
  late DateTime _dia = DateTime(_hoje.year, _hoje.month, _hoje.day);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final a = widget.armazem;
    final m = a.motor;
    final x = Caixa(a.dados.financas, _hoje);
    final mov = <String, List<Movimento>>{};
    for (final v in x.movimentosAte(_mes)) {
      if (v.mes == _mes) mov.putIfAbsent(v.dia, () => []).add(v);
    }
    final primeiro = inicioDoMes(_mes);
    final dias = DateTime(primeiro.year, primeiro.month + 1, 0).day;
    final vazios = primeiro.weekday - 1;
    final inicio = DateTime.parse(a.perfil!.criadoEm);

    final k = chaveDia(_dia);
    final futuroOuHoje = diasEntre(_hoje, _dia) >= 0;
    final treinos = futuroOuHoje || diasEntre(inicio, _dia) >= 0
        ? m.tiposDoDia(_dia)
        : const <TipoTreino>[];
    final feitos = a.dados.sessoes.where((s) => s.dia == k).toList();
    final tarefas = m.tarefasDo(_dia);
    final doDia = mov[k] ?? const <Movimento>[];
    final estudos = Estudos(a.dados.estudos, _hoje);
    final provas = estudos.provasEm(_dia);
    final revisoes = estudos.revisoesEm(_dia);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        SeletorMes(
            mes: _mes,
            aoMudar: (v) => setState(() {
                  _mes = v;
                  _dia = v == mesDe(_hoje)
                      ? DateTime(_hoje.year, _hoje.month, _hoje.day)
                      : inicioDoMes(v);
                })),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final l in letrasDia)
              Expanded(
                  child: Text(l, textAlign: TextAlign.center, style: t.labelLarge)),
          ],
        ),
        const SizedBox(height: 4),
        for (var s = 0; s * 7 < vazios + dias; s++)
          Row(
            children: [
              for (var d = 0; d < 7; d++)
                Expanded(
                  child: s * 7 + d < vazios || s * 7 + d - vazios >= dias
                      ? const SizedBox(height: 56)
                      : _celula(maisDias(primeiro, s * 7 + d - vazios), mov),
                ),
            ],
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            for (final (i, n) in [
              (Icons.fitness_center, 'Treino'),
              (Icons.check_box_outlined, 'Tarefa'),
              (Icons.payments_outlined, 'Dinheiro'),
              if (a.dados.estudos.materias.isNotEmpty) ...[
                (Icons.event_note_outlined, 'Prova'),
                (Icons.school_outlined, 'Revisão'),
              ],
            ])
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [Icon(i, size: 14), const SizedBox(width: 4), Text(n)],
              ),
          ],
        ),
        Row(
          children: [
            Expanded(child: TituloSecao(diaFalado(k))),
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: IconButton(
                tooltip: 'Nova tarefa neste dia',
                icon: const Icon(Icons.add_circle_outline),
                onPressed: () => editarTarefa(context, a, dia: k),
              ),
            ),
          ],
        ),
        if (treinos.isEmpty &&
            feitos.isEmpty &&
            tarefas.isEmpty &&
            doDia.isEmpty &&
            provas.isEmpty &&
            revisoes.isEmpty)
          Text('Nada neste dia.', style: t.bodyLarge),
        for (final p in provas)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_note_outlined),
            title: Text(p.nome),
            subtitle: Text([
              'Prova',
              if (estudos.materia(p.materiaId) case final m?) m.nome,
            ].join(', ')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => abrirEstudos(context, a),
          ),
        for (final r in revisoes)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.school_outlined),
            title: Text('Revisar ${r.nome}'),
            subtitle: Text(estudos.materia(r.materiaId)?.nome ?? 'Revisão'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => abrirEstudos(context, a),
          ),
        for (final s in feitos)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(iconeTreino(s.tipo)),
            title: Text(s.titulo),
            subtitle: Text('Feito, ${s.minutos} min'),
          ),
        for (final tipo in treinos)
          if (!feitos.any((s) => s.tipo == tipo))
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(iconeTreino(tipo)),
              title: Text(nomesTreino[tipo]!),
              subtitle: Text(futuroOuHoje ? 'Previsto' : 'Não foi feito'),
            ),
        for (final x in tarefas)
          if (k == chaveDia(_hoje))
            LinhaTarefa(armazem: a, tarefa: x)
          else
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(x.feitas.contains(k)
                  ? Icons.check_box
                  : Icons.check_box_outline_blank),
              title: Text(x.titulo),
              onTap: () => editarTarefa(context, a, tarefa: x),
            ),
        for (final v in doDia)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(iconeCategoria(v.categoria)),
            title: Text(v.descricao),
            subtitle: Text(v.feito ? 'Feito' : 'Previsto'),
            trailing: Text(
                a.dados.financas.ocultar ? '••••' : reais(v.valor),
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: v.valor > 0 ? corEntrada(context) : null)),
            onTap: () => acoesMovimento(context, a, v),
          ),
      ],
    );
  }

  Widget _celula(DateTime dia, Map<String, List<Movimento>> mov) {
    final cores = Theme.of(context).colorScheme;
    final a = widget.armazem;
    final m = a.motor;
    final k = chaveDia(dia);
    final ehHoje = k == chaveDia(_hoje);
    final sel = k == chaveDia(_dia);
    final passado = diasEntre(dia, _hoje) > 0;
    final treinou = m.treinouEm(dia);
    final treino = treinou || (!passado && m.tiposDoDia(dia).isNotEmpty);
    final tarefa = m.tarefasDo(dia).isNotEmpty;
    final dinheiro = mov[k]?.isNotEmpty ?? false;
    final estudos = Estudos(a.dados.estudos, _hoje);
    final prova = estudos.provasEm(dia).isNotEmpty;
    final revisao = estudos.revisoesEm(dia).isNotEmpty;
    final cor = sel ? cores.onPrimary : cores.onSurface;
    final icones = [
      if (treino) treinou ? Icons.check_circle : Icons.fitness_center,
      if (prova) Icons.event_note_outlined,
      if (tarefa) Icons.check_box_outlined,
      if (dinheiro) Icons.payments_outlined,
      if (revisao) Icons.school_outlined,
    ];
    // Cabem três por dia; passando disso, o último vira um "mais".
    final visiveis =
        icones.length <= 3 ? icones : [...icones.take(2), Icons.add];
    return Semantics(
      button: true,
      selected: sel,
      label: [
        '${dia.day}',
        if (treino) treinou ? 'treino feito' : 'treino previsto',
        if (tarefa) 'tarefa',
        if (dinheiro) 'dinheiro',
        if (prova) 'prova',
        if (revisao) 'revisão',
      ].join(', '),
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Material(
            color: sel
                ? cores.primary
                : treinou
                    ? cores.surfaceContainerHighest
                    : Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: ehHoje
                  ? BorderSide(color: cores.primary, width: 2)
                  : BorderSide.none,
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => setState(() => _dia = dia),
              child: SizedBox(
                height: 52,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('${dia.day}',
                        style: TextStyle(
                            fontSize: 16,
                            color: cor,
                            fontWeight:
                                ehHoje ? FontWeight.w900 : FontWeight.w500)),
                    SizedBox(
                      height: 14,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (final i in visiveis)
                            Icon(i, size: 12, color: cor),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
