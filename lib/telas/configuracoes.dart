import 'package:flutter/material.dart';

import '../armazem.dart';
import '../catalogo.dart';
import '../config.dart';
import '../modelos.dart';
import '../nativo.dart';
import '../voz.dart';
import '../widgets/boneco.dart';
import '../widgets/comuns.dart';
import 'ajustar_hoje.dart';
import 'dialogos.dart';
import 'habitos.dart';
import 'trilha.dart';

/// Tudo o que se ajusta no app, separado por assunto.
class TelaConfiguracoes extends StatelessWidget {
  final Armazem armazem;
  const TelaConfiguracoes({super.key, required this.armazem});

  @override
  Widget build(BuildContext context) => _Pagina(
        armazem: armazem,
        titulo: 'Configurações',
        filhos: (context) {
          final p = armazem.perfil!;
          final treinos = p.plano.values.fold(0, (a, s) => a + s.length);
          String dois(int n) => n.toString().padLeft(2, '0');
          return [
            _Grupo('Você', [
              _Linha(Icons.badge_outlined, 'Dados pessoais', p.nome,
                  TelaDadosPessoais(armazem: armazem)),
              _Linha(
                  Icons.accessibility_new,
                  'Personagem',
                  p.feminino ? 'Feminino' : 'Masculino',
                  TelaPersonagem(armazem: armazem)),
            ]),
            _Grupo('Treino', [
              _Linha(
                  Icons.calendar_month_outlined,
                  'Plano da semana',
                  '$treinos ${treinos == 1 ? 'treino' : 'treinos'}, '
                      '${p.minutos} min cada',
                  TelaPlano(armazem: armazem)),
              _Linha(
                  Icons.fitness_center,
                  'Equipamento e saúde',
                  p.alertaMedico
                      ? 'Só treinos leves'
                      : 'O que você tem e o que poupar',
                  TelaEquipamento(armazem: armazem)),
              _Linha(
                  Icons.record_voice_over_outlined,
                  'Voz e contagem',
                  '${p.voz ? 'Voz ligada' : 'Voz desligada'}, '
                      'começa em ${p.contagem} s',
                  TelaVoz(armazem: armazem)),
              _Linha(
                  Icons.map_outlined,
                  'Mapa da corrida',
                  p.mapaRuas ? 'Com as ruas' : 'Só a linha do percurso',
                  TelaMapa(armazem: armazem)),
            ]),
            _Grupo('Dia a dia', [
              _Linha(
                  Icons.water_drop_outlined,
                  'Água',
                  '${litros(armazem.motor.metaAgua(DateTime.now()))} hoje',
                  TelaAgua(armazem: armazem)),
              _Linha(
                  Icons.notifications_outlined,
                  'Avisos',
                  !p.lembrete &&
                          !p.aguaAviso &&
                          !p.avisoFatura &&
                          !p.resumoSemana
                      ? 'Desligados'
                      : [
                          if (p.lembrete)
                            'Dia às ${dois(p.lembreteMin ~/ 60)}:${dois(p.lembreteMin % 60)}',
                          if (p.aguaAviso) 'Água',
                          if (p.avisoFatura) 'Fatura',
                          if (p.resumoSemana) 'Resumo de domingo',
                        ].join(', '),
                  TelaLembrete(armazem: armazem)),
            ]),
            _Grupo('Aplicativo', [
              _Linha(
                  Icons.widgets_outlined,
                  'Widget',
                  p.widgetValores ? 'Mostra o saldo' : 'Saldo escondido',
                  TelaWidget(armazem: armazem)),
              _Linha(
                  Icons.today_outlined,
                  'Tela Hoje',
                  'O que aparece e em que ordem',
                  TelaAjustarHoje(armazem: armazem)),
              _Linha(
                  Icons.lock_outline,
                  'Segurança e backup',
                  p.trava ? 'Pede senha ao abrir' : 'Abre sem senha',
                  TelaSeguranca(armazem: armazem)),
              _Linha(
                  Icons.system_update_outlined,
                  'Atualizações',
                  p.atualizarSozinho ? 'Automáticas' : 'Manuais',
                  TelaAtualizacoes(armazem: armazem)),
            ]),
          ];
        },
      );
}

/// Página que se redesenha quando algo é salvo.
class _Pagina extends StatelessWidget {
  final Armazem armazem;
  final String titulo;
  final List<Widget> Function(BuildContext) filhos;
  const _Pagina(
      {required this.armazem, required this.titulo, required this.filhos});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(titulo)),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: armazem,
            builder: (context, _) => ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                children: filhos(context)),
          ),
        ),
      );
}

class _Linha {
  final IconData icone;
  final String titulo;
  final String resumo;
  final Widget tela;
  const _Linha(this.icone, this.titulo, this.resumo, this.tela);
}

class _Grupo extends StatelessWidget {
  final String titulo;
  final List<_Linha> linhas;
  const _Grupo(this.titulo, this.linhas);

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
          child: Text(titulo,
              style: t.titleMedium?.copyWith(color: cores.primary)),
        ),
        Material(
          color: cores.surfaceContainerLow,
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final l in linhas)
                ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  leading: Icon(l.icone, color: cores.primary),
                  title: Text(l.titulo),
                  subtitle: Text(l.resumo),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => l.tela)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class TelaDadosPessoais extends StatelessWidget {
  final Armazem armazem;
  const TelaDadosPessoais({super.key, required this.armazem});

  Future<void> _texto(BuildContext context, String titulo, String valor,
      bool Function(String) guardar) async {
    await showDialog<void>(
        context: context,
        builder: (_) =>
            _DialogoTexto(titulo: titulo, valor: valor, guardar: guardar));
    armazem.salvar();
  }

  @override
  Widget build(BuildContext context) => _Pagina(
        armazem: armazem,
        titulo: 'Dados pessoais',
        filhos: (context) {
          final p = armazem.perfil!;
          final altura =
              (p.alturaCm / 100).toStringAsFixed(2).replaceAll('.', ',');
          Widget linha(IconData i, String a, String b, VoidCallback f) =>
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(i),
                title: Text(a),
                subtitle: Text(b),
                trailing: const Text('Mudar'),
                onTap: f,
              );
          return [
            linha(
                Icons.badge_outlined,
                'Nome',
                p.nome,
                () => _texto(context, 'Nome', p.nome, (s) {
                      if (s.trim().isEmpty) return false;
                      p.nome = s.trim();
                      return true;
                    })),
            linha(
                Icons.cake_outlined,
                'Data de nascimento',
                p.nascimento == null
                    ? 'Não informada'
                    : p.nascimento!.split('-').reversed.join('/'),
                () => pedirNascimento(context, armazem)),
            linha(
                Icons.height,
                'Altura',
                '$altura m',
                () => _texto(context, 'Altura em metros', altura, (s) {
                      final v = lerNumero(s);
                      if (v == null) return false;
                      final cm = v < 3 ? v * 100 : v;
                      if (cm < 120 || cm > 230) return false;
                      p.alturaCm = cm;
                      return true;
                    })),
            linha(
                Icons.monitor_weight_outlined,
                'Peso',
                '${numero(armazem.dados.pesos.last.kg)} kg',
                () => pedirPeso(context, armazem)),
          ];
        },
      );
}

class _DialogoTexto extends StatefulWidget {
  final String titulo;
  final String valor;
  final bool Function(String) guardar;
  const _DialogoTexto(
      {required this.titulo, required this.valor, required this.guardar});

  @override
  State<_DialogoTexto> createState() => _DialogoTextoState();
}

class _DialogoTextoState extends State<_DialogoTexto> {
  late final _c = TextEditingController(text: widget.valor);
  String? _erro;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.titulo),
        content: TextField(
            controller: _c,
            autofocus: true,
            decoration: InputDecoration(errorText: _erro)),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () {
                if (widget.guardar(_c.text)) {
                  Navigator.of(context).pop();
                } else {
                  setState(() => _erro = 'Confira o que escreveu.');
                }
              },
              child: const Text('Salvar')),
        ],
      );
}

class TelaPersonagem extends StatelessWidget {
  final Armazem armazem;
  const TelaPersonagem({super.key, required this.armazem});

  Widget _cores(String nome, List<Color> l, int valor, ValueChanged<int> f) =>
      Wrap(
        spacing: 12,
        children: [
          for (var i = 0; i < l.length; i++)
            IconButton(
              tooltip: '$nome ${i + 1}',
              isSelected: i == valor,
              style: IconButton.styleFrom(
                  backgroundColor: l[i],
                  minimumSize: const Size(52, 52),
                  foregroundColor: l[i].computeLuminance() > 0.35
                      ? Colors.black
                      : Colors.white),
              onPressed: () => f(i),
              icon: Icon(i == valor ? Icons.check : null),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) => _Pagina(
        armazem: armazem,
        titulo: 'Personagem',
        filhos: (context) {
          final p = armazem.perfil!;
          final cores = Theme.of(context).colorScheme;
          return [
            Row(
              children: [
                for (final f in const [false, true]) ...[
                  Expanded(
                    child: Material(
                      color: p.feminino == f
                          ? cores.primaryContainer
                          : cores.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(24),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          p.feminino = f;
                          armazem.salvar();
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            children: [
                              Boneco('andar',
                                  fundo: cores.surfaceContainerLow,
                                  visual: Visual(
                                      feminino: f,
                                      pele: p.pele,
                                      cabelo: p.cabelo,
                                      item: p.item)),
                              const SizedBox(height: 8),
                              Text(f ? 'Feminino' : 'Masculino',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: p.feminino == f
                                          ? cores.onPrimaryContainer
                                          : null)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (!f) const SizedBox(width: 12),
                ],
              ],
            ),
            const TituloSecao('Pele'),
            _cores('Pele', Visual.peles, p.pele, (i) {
              p.pele = i;
              armazem.salvar();
            }),
            const TituloSecao('Cabelo'),
            _cores('Cabelo', Visual.cabelos, p.cabelo, (i) {
              p.cabelo = i;
              armazem.salvar();
            }),
            const SizedBox(height: 28),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => TelaTrilha(armazem: armazem))),
              icon: const Icon(Icons.emoji_events_outlined),
              label: const Text('Cores do app e itens que você ganhou'),
            ),
          ];
        },
      );
}

class TelaPlano extends StatelessWidget {
  final Armazem armazem;
  const TelaPlano({super.key, required this.armazem});

  @override
  Widget build(BuildContext context) => _Pagina(
        armazem: armazem,
        titulo: 'Plano da semana',
        filhos: (context) {
          final p = armazem.perfil!;
          final t = Theme.of(context).textTheme;
          return [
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
          ];
        },
      );
}

class TelaEquipamento extends StatelessWidget {
  final Armazem armazem;
  const TelaEquipamento({super.key, required this.armazem});

  void _trocar<T>(Set<T> s, T v, bool marcado) {
    marcado ? s.add(v) : s.remove(v);
    armazem.salvar();
  }

  @override
  Widget build(BuildContext context) => _Pagina(
        armazem: armazem,
        titulo: 'Equipamento e saúde',
        filhos: (context) {
          final p = armazem.perfil!;

          return [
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
          ];
        },
      );
}

class TelaVoz extends StatefulWidget {
  final Armazem armazem;
  const TelaVoz({super.key, required this.armazem});

  @override
  State<TelaVoz> createState() => _TelaVozState();
}

class _TelaVozState extends State<TelaVoz> {
  Voz? _voz;

  @override
  void dispose() {
    _voz?.calar();
    super.dispose();
  }

  Future<void> _testar() async {
    await _voz?.calar();
    _voz = Voz(widget.armazem.perfil!);
    await _voz!.falar('Agachamento, 12 repetições. Vamos lá.');
  }

  @override
  Widget build(BuildContext context) => _Pagina(
        armazem: widget.armazem,
        titulo: 'Voz e contagem',
        filhos: (context) {
          final p = widget.armazem.perfil!;
          final salvar = widget.armazem.salvar;
          return [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Voz durante o treino'),
              subtitle: const Text('Avisa o exercício, o descanso e a hora de '
                  'correr. Usa a voz do Google, se o celular tiver.'),
              value: p.voz,
              onChanged: (v) {
                p.voz = v;
                salvar();
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Abaixar a música quando a voz fala'),
              subtitle: const Text('O Spotify continua tocando e volta ao volume '
                  'normal em seguida. Desligado, a voz fala por cima.'),
              value: p.baixarMusica,
              onChanged: (v) {
                p.baixarMusica = v;
                salvar();
              },
            ),
            const TituloSecao('Velocidade da voz'),
            EscolhaUnica<double>(
              opcoes: {0.4: 'Devagar', 0.5: 'Normal', 0.6: 'Rápida'},
              valor: p.ritmoVoz,
              aoMudar: (v) {
                p.ritmoVoz = v;
                salvar();
              },
            ),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
                onPressed: _testar,
                icon: const Icon(Icons.volume_up),
                label: const Text('Ouvir a voz')),
            const TituloSecao('Contagem antes de começar'),
            EscolhaUnica<int>(
              opcoes: const {5: '5 s', 10: '10 s', 15: '15 s', 30: '30 s'},
              valor: p.contagem,
              aoMudar: (v) {
                p.contagem = v;
                salvar();
              },
            ),
          ];
        },
      );
}

class TelaMapa extends StatelessWidget {
  final Armazem armazem;
  const TelaMapa({super.key, required this.armazem});

  @override
  Widget build(BuildContext context) => _Pagina(
        armazem: armazem,
        titulo: 'Mapa da corrida',
        filhos: (context) => [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Mostrar as ruas'),
            subtitle: const Text('Precisa de internet. O OpenStreetMap fica '
                'sabendo a região da corrida, mas não recebe o seu percurso. '
                'O mapa fica guardado no celular por 14 dias.'),
            value: armazem.perfil!.mapaRuas,
            onChanged: (v) {
              armazem.perfil!.mapaRuas = v;
              armazem.salvar();
            },
          ),
        ],
      );
}

/// Widget da tela inicial: como colocar e o que ele mostra.
class TelaWidget extends StatelessWidget {
  final Armazem armazem;
  const TelaWidget({super.key, required this.armazem});

  @override
  Widget build(BuildContext context) => _Pagina(
        armazem: armazem,
        titulo: 'Widget',
        filhos: (context) {
          final p = armazem.perfil!;
          final t = Theme.of(context).textTheme;
          final oculto = p.trava || armazem.dados.financas.ocultar;
          return [
            Text(
                'Mostra o treino de hoje, a água e o saldo na tela inicial do '
                'celular. O botão +300 anota a água sem abrir o app.',
                style: t.bodyLarge),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () async {
                final msg = ScaffoldMessenger.of(context);
                if (await Nativo.fixarWidget()) return;
                msg.showSnackBar(const SnackBar(
                    content: Text('Este celular não deixa colocar por aqui. '
                        'Siga os passos abaixo.')));
              },
              icon: const Icon(Icons.add_to_home_screen),
              label: const Text('Colocar na tela inicial'),
            ),
            const SizedBox(height: 16),
            Text(
                'Ou segure um espaço vazio da tela inicial, toque em Widgets, '
                'procure Aprumo e arraste o Resumo do dia. Para mudar o '
                'tamanho, segure o widget e puxe as bordas.',
                style: t.bodyMedium),
            const TituloSecao('Dinheiro'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Mostrar valores'),
              subtitle: const Text('Saldo de agora e previsão do fim do mês. '
                  'Quem olhar a tela do seu celular vai ver.'),
              value: p.widgetValores,
              onChanged: (v) {
                p.widgetValores = v;
                armazem.salvar();
              },
            ),
            if (p.widgetValores && oculto)
              Text(
                  p.trava
                      ? 'Os valores continuam escondidos porque o app pede '
                          'senha ao abrir.'
                      : 'Os valores continuam escondidos porque você os '
                          'ocultou em Finanças.',
                  style: t.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.error)),
          ];
        },
      );
}

class TelaLembrete extends StatelessWidget {
  final Armazem armazem;
  const TelaLembrete({super.key, required this.armazem});

  void _aviso(BuildContext context, String texto) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(texto)));

  Future<void> _ligar(
      BuildContext context, bool ligar, VoidCallback mudar) async {
    if (ligar && !await Nativo.pedirNotificacao()) {
      if (context.mounted) {
        _aviso(context,
            'Libere as notificações do Aprumo nos ajustes do Android.');
      }
      return;
    }
    mudar();
    await armazem.salvar();
  }

  Future<void> _janela(BuildContext context, bool inicio) async {
    final p = armazem.perfil!;
    final v = inicio ? p.aguaDe : p.aguaAte;
    final h = await showTimePicker(
        context: context,
        helpText: inicio ? 'Que horas você acorda?' : 'Que horas você dorme?',
        initialTime: TimeOfDay(hour: v ~/ 60, minute: v % 60));
    if (h == null) return;
    final m = h.hour * 60 + h.minute;
    if (inicio ? m >= p.aguaAte - 60 : m <= p.aguaDe + 60) {
      if (context.mounted) {
        _aviso(context, 'O horário de dormir precisa ser depois do de acordar.');
      }
      return;
    }
    inicio ? p.aguaDe = m : p.aguaAte = m;
    await armazem.salvar();
  }

  static String _hm(int m) => '${(m ~/ 60).toString().padLeft(2, '0')}:'
      '${(m % 60).toString().padLeft(2, '0')}';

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
  Widget build(BuildContext context) => _Pagina(
        armazem: armazem,
        titulo: 'Avisos',
        filhos: (context) {
          final p = armazem.perfil!;

          return [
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
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Lembrar de beber água'),
          subtitle: const Text('Dá para anotar 200, 300 ou 500 ml no próprio '
              'aviso. Para quando você bate a meta.'),
          value: p.aguaAviso,
          onChanged: (v) => _ligar(context, v, () => p.aguaAviso = v),
        ),
        if (p.aguaAviso) ...[
          EscolhaUnica<int>(
            opcoes: const {
              60: 'A cada 1 h',
              90: '1 h 30',
              120: '2 h',
              180: '3 h',
            },
            valor: p.aguaCada,
            aoMudar: (v) {
              p.aguaCada = v;
              armazem.salvar();
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.wb_sunny_outlined),
            title: Text('Acorda às ${_hm(p.aguaDe)}'),
            trailing: const Text('Mudar'),
            onTap: () => _janela(context, true),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.bedtime_outlined),
            title: Text('Dorme às ${_hm(p.aguaAte)}'),
            trailing: const Text('Mudar'),
            onTap: () => _janela(context, false),
          ),
        ],
        const TituloSecao('Cartão'),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Avisar da fatura'),
          subtitle: const Text('Um dia antes de fechar, 3 dias antes de vencer, '
              'no dia, e no dia seguinte se não foi paga. Com a trava do app '
              'ligada, o aviso não mostra valores.'),
          value: p.avisoFatura,
          onChanged: (v) => _ligar(context, v, () => p.avisoFatura = v),
        ),
        if (p.avisoFatura)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.schedule),
            title: Text('Às ${_hm(p.avisoFaturaMin)}'),
            trailing: const Text('Mudar'),
            onTap: () async {
              final h = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay(
                      hour: p.avisoFaturaMin ~/ 60,
                      minute: p.avisoFaturaMin % 60));
              if (h == null) return;
              p.avisoFaturaMin = h.hour * 60 + h.minute;
              await armazem.salvar();
            },
          ),
        const TituloSecao('Semana'),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Resumo de domingo'),
          subtitle: const Text('Às 18:30, com treino, sono e gastos da semana.'),
          value: p.resumoSemana,
          onChanged: (v) => _ligar(context, v, () => p.resumoSemana = v),
        ),
          ];
        },
      );
}

class TelaSeguranca extends StatelessWidget {
  final Armazem armazem;
  const TelaSeguranca({super.key, required this.armazem});

  void _aviso(BuildContext context, String texto) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(texto)));

  Future<void> _restaurar(BuildContext context) async {
    final texto = await Nativo.abrirBackup();
    if (texto == null || !context.mounted) return;
    var conteudo = texto;
    if (texto.startsWith('{"aprumo":"cifrado"') ||
        texto.contains('"aprumo":"cifrado"')) {
      final senha = await showDialog<String>(
          context: context, builder: (_) => const _DialogoSenha(nova: false));
      if (senha == null) return;
      final aberto = await Nativo.decifrar(texto, senha);
      if (!context.mounted) return;
      if (aberto == null) {
        _aviso(context, 'Senha errada. Nada foi alterado.');
        return;
      }
      conteudo = aberto;
    }
    if (!await confirmar(
        context,
        'Restaurar backup?',
        'Os dados do arquivo substituem tudo o que está neste aparelho.',
        'Restaurar')) {
      return;
    }
    String msg;
    try {
      await armazem.importar(conteudo);
      msg = 'Backup restaurado.';
    } catch (_) {
      msg = 'Este arquivo não é um backup do Aprumo. Nada foi alterado.';
    }
    if (context.mounted) _aviso(context, msg);
  }

  Future<void> _trava(BuildContext context, bool ligar) async {
    final r = await Nativo.autenticar();
    if (!context.mounted) return;
    if (ligar && r == 'sem') {
      _aviso(context,
          'Primeiro configure uma senha ou digital nos ajustes do celular.');
      return;
    }
    if (r == 'falhou') return;
    armazem.perfil!.trava = ligar;
    await Nativo.esconderRecentes(ligar);
    await armazem.salvar();
  }

  @override
  Widget build(BuildContext context) => _Pagina(
        armazem: armazem,
        titulo: 'Segurança e backup',
        filhos: (context) {
          final p = armazem.perfil!;
          final t = Theme.of(context).textTheme;
          return [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Pedir senha ao abrir'),
          subtitle: const Text('Usa a digital, o rosto ou a senha do próprio '
              'celular. Não trava durante o treino.'),
          value: p.trava,
          onChanged: (v) => _trava(context, v),
        ),
        const TituloSecao('Backup'),
        Text(
            'O app grava sozinho um arquivo em Downloads/Aprumo a cada '
            'mudança. Ele continua lá se você desinstalar o app. De vez em '
            'quando, copie para outro lugar: se perder o celular, perde o '
            'arquivo junto.',
            style: t.bodyMedium),
        _SenhaBackup(armazem: armazem),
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
          ];
        },
      );
}

class TelaAtualizacoes extends StatelessWidget {
  final Armazem armazem;
  const TelaAtualizacoes({super.key, required this.armazem});

  @override
  Widget build(BuildContext context) => _Pagina(
        armazem: armazem,
        titulo: 'Atualizações',
        filhos: (_) => [_Atualizacoes(armazem: armazem)],
      );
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
                'Fora isso, o app só usa a internet para as ruas do mapa, se '
                'você ligar.'),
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

class _SenhaBackup extends StatefulWidget {
  final Armazem armazem;
  const _SenhaBackup({required this.armazem});

  @override
  State<_SenhaBackup> createState() => _SenhaBackupState();
}

class _SenhaBackupState extends State<_SenhaBackup> {
  bool _tem = false;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    Nativo.backupTemSenha().then((v) {
      if (mounted) setState(() => _tem = v);
    });
  }

  Future<void> _mudar(bool ligar) async {
    String? senha;
    if (ligar) {
      senha = await showDialog<String>(
          context: context, builder: (_) => const _DialogoSenha(nova: true));
      if (senha == null) return;
    } else if (!await confirmar(
        context,
        'Tirar a senha do backup?',
        'O arquivo em Downloads volta a poder ser lido por quem o abrir.',
        'Tirar')) {
      return;
    }
    setState(() => _ocupado = true);
    final ok = await Nativo.senhaBackup(senha);
    if (ok) await Nativo.backup(widget.armazem.exportar());
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      if (ok) _tem = ligar;
    });
  }

  @override
  Widget build(BuildContext context) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Proteger o backup com senha'),
        subtitle: Text(_tem
            ? 'O arquivo só abre com a sua senha.'
            : 'Sem senha, quem abrir o arquivo vê suas finanças.'),
        value: _tem,
        onChanged: _ocupado ? null : _mudar,
      );
}

class _DialogoSenha extends StatefulWidget {
  final bool nova;
  const _DialogoSenha({required this.nova});

  @override
  State<_DialogoSenha> createState() => _DialogoSenhaState();
}

class _DialogoSenhaState extends State<_DialogoSenha> {
  final _a = TextEditingController();
  final _b = TextEditingController();
  String? _erro;

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  void _ok() {
    if (widget.nova && _a.text.length < 8) {
      setState(() => _erro = 'Use pelo menos 8 caracteres.');
    } else if (widget.nova && _a.text != _b.text) {
      setState(() => _erro = 'As duas não são iguais.');
    } else {
      Navigator.of(context).pop(_a.text);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.nova ? 'Senha do backup' : 'Este backup tem senha'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.nova)
              const Text('Anote em lugar seguro. Se esquecer, ninguém consegue '
                  'abrir o arquivo.'),
            const SizedBox(height: 12),
            TextField(
                controller: _a,
                obscureText: true,
                autofocus: true,
                decoration: InputDecoration(
                    labelText: 'Senha', errorText: _erro)),
            if (widget.nova) ...[
              const SizedBox(height: 12),
              TextField(
                  controller: _b,
                  obscureText: true,
                  decoration:
                      const InputDecoration(labelText: 'Repita a senha')),
            ],
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar')),
          FilledButton(onPressed: _ok, child: const Text('Continuar')),
        ],
      );
}
