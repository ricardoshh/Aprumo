import 'package:flutter/material.dart';

import '../armazem.dart';
import '../catalogo.dart';
import '../config.dart';
import '../modelos.dart';
import '../nativo.dart';
import '../recompensas.dart';
import '../widgets/boneco.dart';
import '../widgets/comuns.dart';
import 'dialogos.dart';
import 'trilha.dart';

/// Mudou a rotina? Ajuste aqui e o próximo treino já sai diferente.
class TelaPerfil extends StatelessWidget {
  final Armazem armazem;
  const TelaPerfil({super.key, required this.armazem});

  void _trocar<T>(Set<T> s, T v, bool marcado) {
    marcado ? s.add(v) : s.remove(v);
    armazem.salvar();
  }

  void _aviso(BuildContext context, String texto) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(texto)));

  Future<void> _restaurar(BuildContext context) async {
    final texto = await Nativo.abrirBackup();
    if (texto == null || !context.mounted) return;
    if (!await confirmar(
        context,
        'Restaurar backup?',
        'Os dados do arquivo substituem tudo o que está neste aparelho.',
        'Restaurar')) {
      return;
    }
    String msg;
    try {
      await armazem.importar(texto);
      msg = 'Backup restaurado.';
    } catch (_) {
      msg = 'Este arquivo não é um backup do Aprumo. Nada foi alterado.';
    }
    if (context.mounted) _aviso(context, msg);
  }

  Future<void> _lembrete(BuildContext context, bool ligar) async {
    final p = armazem.perfil!;
    if (ligar && !await Nativo.pedirNotificacao()) {
      if (context.mounted) {
        _aviso(context,
            'Libere as notificações do Aprumo nos ajustes do Android.');
      }
      return;
    }
    p.lembrete = ligar;
    await armazem.salvar();
  }

  Future<void> _hora(BuildContext context) async {
    final p = armazem.perfil!;
    final h = await showTimePicker(
        context: context,
        initialTime:
            TimeOfDay(hour: p.lembreteMin ~/ 60, minute: p.lembreteMin % 60));
    if (h == null) return;
    p.lembreteMin = h.hour * 60 + h.minute;
    await armazem.salvar();
  }

  @override
  Widget build(BuildContext context) {
    final p = armazem.perfil!;
    final t = Theme.of(context).textTheme;
    final cores = Theme.of(context).colorScheme;
    final nasc = p.nascimento;
    final idade = nasc == null
        ? null
        : Idade.entre(DateTime.parse(nasc), DateTime.now());
    final nivel = armazem.motor.nivel;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
              color: cores.surfaceContainerLow,
              borderRadius: BorderRadius.circular(28)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.nome, style: t.headlineMedium),
                        Text('Nível $nivel, ${tituloDoNivel(nivel)}',
                            style: t.titleMedium),
                        const SizedBox(height: 6),
                        Text(
                            '${(p.alturaCm / 100).toStringAsFixed(2).replaceAll('.', ',')} m, '
                            '${numero(armazem.dados.pesos.last.kg)} kg',
                            style: t.bodyLarge),
                      ],
                    ),
                  ),
                  SizedBox(
                      width: 120,
                      child: Boneco('andar', fundo: cores.surfaceContainerLow)),
                ],
              ),
              const SizedBox(height: 12),
              if (idade == null)
                FilledButton.tonal(
                    onPressed: () => pedirNascimento(context, armazem),
                    child: const Text('Informar data de nascimento'))
              else
                InkWell(
                  onTap: () => pedirNascimento(context, armazem),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(idade.texto, style: t.titleLarge),
                      Text('${milhar(idade.totalDias)} dias de vida',
                          style: t.bodyLarge),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton(
                onPressed: () => pedirPeso(context, armazem),
                child: const Text('Registrar peso')),
            OutlinedButton(
                onPressed: () => abrirTeste(context, armazem),
                child: const Text('Refazer o teste')),
            OutlinedButton(
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => TelaTrilha(armazem: armazem))),
                child: const Text('Cores e itens')),
          ],
        ),
        const TituloSecao('Treinos de cada dia'),
        Text('Marque quantos quiser no mesmo dia.', style: t.bodyMedium),
        const SizedBox(height: 12),
        EditorPlano(
          plano: p.plano,
          aoMudar: armazem.salvar,
        ),
        const TituloSecao('Divisão da calistenia'),
        EscolhaUnica<String>(
          opcoes: const {
            'auto': 'Automática',
            'completo': 'Corpo todo',
            'alternado': 'Alternar cima e pernas',
          },
          valor: p.divisao,
          aoMudar: (v) {
            p.divisao = v;
            armazem.salvar();
          },
        ),
        const SizedBox(height: 4),
        Text(
            p.divisao != 'auto'
                ? 'Você escolheu.'
                : armazem.motor.alterna
                    ? 'Com 4 dias ou mais, alterno parte de cima e pernas.'
                    : 'Com até 3 dias, treino o corpo todo em cada um.',
            style: t.bodyMedium),
        const TituloSecao('Séries por exercício'),
        EscolhaUnica<int>(
          opcoes: const {0: 'Automático', 2: '2', 3: '3', 4: '4', 5: '5'},
          valor: p.series,
          aoMudar: (v) {
            p.series = v;
            armazem.salvar();
          },
        ),
        const TituloSecao('Descanso entre séries'),
        EscolhaUnica<int>(
          opcoes: const {
            0: 'Automático',
            30: '30 s',
            45: '45 s',
            60: '60 s',
            90: '90 s',
            120: '2 min',
          },
          valor: p.descanso,
          aoMudar: (v) {
            p.descanso = v;
            armazem.salvar();
          },
        ),
        const TituloSecao('Tempo por treino'),
        EscolhaMinutos(
          valor: p.minutos,
          aoMudar: (m) {
            p.minutos = m;
            armazem.salvar();
          },
        ),
        const TituloSecao('Equipamento'),
        Escolhas<String>(
          opcoes: nomesEquipamento,
          marcados: p.equipamentos,
          aoMudar: (v, m) => _trocar(p.equipamentos, v, m),
        ),
        const TituloSecao('Regiões para poupar sempre'),
        Escolhas<String>(
          opcoes: nomesRegiao,
          marcados: p.restricoes,
          aoMudar: (v, m) => _trocar(p.restricoes, v, m),
        ),
        const TituloSecao('Saúde'),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Só treinos leves'),
          subtitle: const Text(
              'Ligado quando há sinal de alerta de saúde. Desligue só depois '
              'da liberação de um médico.'),
          value: p.alertaMedico,
          onChanged: (v) {
            p.alertaMedico = v;
            armazem.salvar();
          },
        ),
        const TituloSecao('Lembrete diário'),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Avisar todo dia'),
          subtitle: const Text(
              'Mostra o treino, as tarefas e as contas do dia. Não avisa quando '
              'não há nada a fazer.'),
          value: p.lembrete,
          onChanged: (v) => _lembrete(context, v),
        ),
        if (p.lembrete)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.schedule),
            title: Text('Às ${(p.lembreteMin ~/ 60).toString().padLeft(2, '0')}:'
                '${(p.lembreteMin % 60).toString().padLeft(2, '0')}'),
            trailing: const Text('Mudar'),
            onTap: () => _hora(context),
          ),
        const TituloSecao('Água'),
        EscolhaUnica<int>(
          opcoes: {for (final n in const [6, 8, 10, 12, 14]) n: '$n copos'},
          valor: p.metaCopos,
          aoMudar: (v) {
            p.metaCopos = v;
            armazem.salvar();
          },
        ),
        const TituloSecao('Backup'),
        Text(
            'O app grava sozinho um arquivo em Downloads/Aprumo a cada '
            'mudança. Ele continua lá se você desinstalar o app. De vez em '
            'quando, copie para outro lugar: se perder o celular, perde o '
            'arquivo junto. Ele inclui suas finanças, então não compartilhe.',
            style: t.bodyMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton(
              onPressed: () async {
                final onde = await Nativo.backup(armazem.exportar());
                if (context.mounted) {
                  _aviso(
                      context,
                      onde == null
                          ? 'Não consegui gravar o backup.'
                          : 'Gravado em $onde.');
                }
              },
              child: const Text('Gravar agora'),
            ),
            OutlinedButton(
                onPressed: () => _restaurar(context),
                child: const Text('Restaurar de um arquivo')),
          ],
        ),
        _Atualizacoes(armazem: armazem),
      ],
    );
  }
}

class _Atualizacoes extends StatefulWidget {
  final Armazem armazem;
  const _Atualizacoes({required this.armazem});

  @override
  State<_Atualizacoes> createState() => _AtualizacoesState();
}

class _AtualizacoesState extends State<_Atualizacoes> {
  String _versao = '';
  String _situacao = '';
  bool _ocupado = false;
  String? _nova;

  @override
  void initState() {
    super.initState();
    Nativo.versao().then((v) {
      if (mounted) setState(() => _versao = v ?? '');
    });
  }

  Future<void> _procurar() async {
    setState(() {
      _ocupado = true;
      _situacao = 'Procurando...';
    });
    final v = await Nativo.procurarVersao();
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      _nova = v == null || v.isEmpty ? null : v;
      _situacao = v == null
          ? 'Não consegui consultar. Confira a internet.'
          : v.isEmpty
              ? 'Você já tem a versão mais nova.'
              : 'A versão $v está disponível.';
    });
  }

  Future<void> _instalar() async {
    if (!await Nativo.podeInstalar()) {
      setState(() => _situacao =
          'Libere o Aprumo para instalar apps, volte aqui e toque de novo.');
      await Nativo.liberarInstalacao();
      return;
    }
    setState(() {
      _ocupado = true;
      _situacao = 'Baixando...';
    });
    final v = await Nativo.atualizar();
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      _situacao = v == null
          ? 'O download falhou. Tente de novo.'
          : 'Instalando. O app fecha e volta atualizado.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.armazem.perfil!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TituloSecao('Versão'),
        Text(_versao.isEmpty ? 'Aprumo' : 'Aprumo $_versao',
            style: Theme.of(context).textTheme.titleMedium),
        if (repositorioGitHub.isEmpty)
          const Text('A busca por versões novas liga quando o projeto for '
              'publicado.')
        else ...[
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Atualizar sozinho'),
            subtitle: const Text('Procura no GitHub uma vez por dia, no Wi-Fi. '
                'É a única coisa que o app faz pela internet.'),
            value: p.atualizarSozinho,
            onChanged: (v) {
              p.atualizarSozinho = v;
              widget.armazem.salvar();
            },
          ),
          if (_situacao.isNotEmpty) Text(_situacao),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _ocupado ? null : (_nova == null ? _procurar : _instalar),
            child: Text(_nova == null ? 'Procurar agora' : 'Atualizar'),
          ),
        ],
      ],
    );
  }
}
