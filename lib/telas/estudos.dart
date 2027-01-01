import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../armazem.dart';
import '../estudos.dart';
import '../modelos.dart';
import '../nativo.dart';
import '../widgets/comuns.dart';
import '../widgets/grafico.dart';

const _paleta = [
  Color(0xFF2F7F8F),
  Color(0xFFC2452D),
  Color(0xFF6D5A8C),
  Color(0xFF3E7D3A),
  Color(0xFFB5781A),
  Color(0xFF3F5F9E),
  Color(0xFFA33E6B),
  Color(0xFF6B5B53),
];
Color _cor(Materia? m) => _paleta[(m?.cor ?? 0) % _paleta.length];

Widget _bola(Materia? m, [double lado = 20]) => Container(
    width: lado,
    height: lado,
    decoration: BoxDecoration(color: _cor(m), shape: BoxShape.circle));

String _contagem(int dias) => switch (dias) {
      0 => 'É hoje',
      1 => 'Amanhã',
      _ => 'Faltam $dias dias',
    };

String _relogio(Duration x) {
  String dois(int n) => n.toString().padLeft(2, '0');
  return '${x.inHours > 0 ? '${x.inHours}:' : ''}'
      '${dois(x.inMinutes % 60)}:${dois(x.inSeconds % 60)}';
}

void comecarEstudo(BuildContext context, Armazem armazem, [Materia? m]) =>
    showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => _Comecar(armazem: armazem, materia: m));

void abrirEstudos(BuildContext context, Armazem armazem) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => Scaffold(
              appBar: AppBar(title: const Text('Estudos')),
              body: SafeArea(child: TelaEstudos(armazem: armazem)),
            )));

/// Na tela Hoje: o que estudar agora, ou o tempo que está contando.
class CartaoEstudoHoje extends StatefulWidget {
  final Armazem armazem;
  const CartaoEstudoHoje({super.key, required this.armazem});

  @override
  State<CartaoEstudoHoje> createState() => _CartaoEstudoHojeState();
}

class _CartaoEstudoHojeState extends State<CartaoEstudoHoje> {
  Timer? _timer;
  DadosEstudos get d => widget.armazem.dados.estudos;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (d.cronometro?.rodando ?? false) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final agora = DateTime.now();
    final x = Estudos(d, agora);
    final c = d.cronometro;
    final s = x.sugestao;
    final m = c == null ? s?.materia : x.materia(c.materiaId);
    final revisar = x.paraRevisar.length;
    final provas = x.proximasProvas;
    final prova = provas.isNotEmpty && x.diasPara(provas.first) <= 14
        ? provas.first
        : null;
    final linhas = [
      if (c != null)
        !c.rodando
            ? 'Pausado'
            : c.pausas && c.fase(agora).$1
                ? 'Descanso'
                : 'Estudando agora'
      else if (s?.revisao != null && m != null)
        m.nome
      else if (s == null)
        'Metas da semana batidas.',
      if (revisar > 0)
        revisar == 1 ? '1 revisão no dia' : '$revisar revisões no dia',
      if (prova != null)
        '${prova.nome}: ${_contagem(x.diasPara(prova)).toLowerCase()}',
    ];
    return Material(
      color: cores.surfaceContainerLow,
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => abrirEstudos(context, widget.armazem),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.school_outlined, size: 28, color: cores.primary),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        c != null
                            ? m?.nome ?? 'Estudo'
                            : s?.revisao != null
                                ? 'Revisar ${s!.revisao!.nome}'
                                : m != null
                                    ? 'Estudar ${m.nome}'
                                    : 'Estudos',
                        style: t.titleMedium),
                    for (final l in linhas) Text(l),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (c != null)
                Text(
                    _relogio(c.pausas ? c.fase(agora).$2 : c.estudado(agora)),
                    style: t.headlineSmall?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()]))
              else
                IconButton.filled(
                    tooltip: 'Começar a estudar',
                    onPressed: () => comecarEstudo(context, widget.armazem, m),
                    icon: const Icon(Icons.play_arrow)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Matérias, tempo de estudo, provas e revisões. Fica dentro da aba Tarefas.
class TelaEstudos extends StatelessWidget {
  final Armazem armazem;
  const TelaEstudos({super.key, required this.armazem});

  DadosEstudos get d => armazem.dados.estudos;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: armazem, builder: (context, _) => _corpo(context));

  Widget _corpo(BuildContext context) {
    final t = Theme.of(context).textTheme;
    if (d.materias.isEmpty) return _vazio(context, t);
    final x = Estudos(d, DateTime.now());
    final revisar = x.paraRevisar;
    final provas = x.proximasProvas;
    final passadas = d.provas.where((p) => x.diasPara(p) < 0).toList()
      ..sort((a, b) => b.dia.compareTo(a.dia));
    final semanas = x.semanas(8);
    final seq = x.sequencia;
    final futuras = d.assuntos
        .where((a) => !revisar.contains(a))
        .toList()
      ..sort((a, b) => (a.proxima ?? '9').compareTo(b.proxima ?? '9'));
    final registros = [...d.registros]
      ..sort((a, b) => b.dia.compareTo(a.dia));

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        if (d.cronometro != null)
          _CartaoCronometro(armazem: armazem)
        else
          _hoje(context, t, x),
        const SizedBox(height: 12),
        Text(
            '${duracao(x.minutosSemana(x.segunda))} nesta semana'
            '${seq > 0 ? ', $seq ${seq == 1 ? 'dia seguido' : 'dias seguidos'}' : ''}.',
            style: t.titleMedium),
        if (revisar.isNotEmpty) ...[
          const TituloSecao('Revisar agora'),
          for (final a in revisar) _revisao(context, x, a),
        ],
        _titulo('Matérias', 'Nova matéria', () => _materia(context)),
        for (final m in d.materias) _linhaMateria(context, t, x, m),
        _titulo('Provas', 'Nova prova', () => _prova(context)),
        if (provas.isEmpty && passadas.isEmpty)
          Text('Marque a data da prova para ver quantos dias faltam.',
              style: t.bodyLarge),
        for (final p in [...provas, ...passadas.take(3)])
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_note_outlined),
            title: Text(p.nome),
            subtitle: Text([
              diaFalado(p.dia),
              x.materia(p.materiaId)?.nome ?? 'Todas as matérias',
            ].join(', ')),
            trailing: Text(
                x.diasPara(p) < 0 ? 'Já passou' : _contagem(x.diasPara(p)),
                style: t.titleSmall),
            onTap: () => _prova(context, p),
          ),
        _titulo('Assuntos', 'Novo assunto', () => _assunto(context)),
        Text(
            'Anote o que estudou. O app traz de volta em 1, 7, 15 e 30 dias, '
            'para não esquecer.',
            style: t.bodyMedium),
        for (final a in futuras)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: _bola(x.materia(a.materiaId)),
            title: Text(a.nome),
            subtitle: Text(a.proxima == null
                ? 'Fixado: lembrou nas 4 revisões'
                : 'Revisar: ${diaFalado(a.proxima!).toLowerCase()}'),
            onTap: () => _assunto(context, a),
          ),
        const TituloSecao('Últimas 8 semanas'),
        if (d.registros.isEmpty)
          Text('Aparece depois do primeiro estudo.', style: t.bodyLarge)
        else ...[
          Grafico(
            barras: true,
            rotulo: 'Semana de ',
            pontos: [
              for (final (ini, v) in semanas)
                Ponto(diaCurto(chaveDia(ini)), v.toDouble()),
            ],
            escrever: (v) => duracao(v.round()),
          ),
          const TituloSecao('Registros'),
          for (final r in registros.take(10))
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: _bola(x.materia(r.materiaId)),
              title: Text(x.materia(r.materiaId)?.nome ?? ''),
              subtitle: Text(diaFalado(r.dia)),
              trailing: Text(duracao(r.minutos), style: t.titleSmall),
              onTap: () => _registro(context, r),
            ),
        ],
      ],
    );
  }

  Widget _vazio(BuildContext context, TextTheme t) => ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 32),
          Icon(Icons.school_outlined,
              size: 72, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 20),
          Text('O que você está estudando?',
              textAlign: TextAlign.center, style: t.headlineMedium),
          const SizedBox(height: 8),
          Text(
              'Cadastre as matérias da faculdade ou do concurso. O app conta '
              'o tempo, lembra das revisões e mostra quanto falta para a '
              'prova.',
              textAlign: TextAlign.center,
              style: t.bodyLarge),
          const SizedBox(height: 24),
          FilledButton(
              onPressed: () => _materia(context),
              child: const Text('Cadastrar matéria')),
        ],
      );

  Widget _titulo(String s, String dica, VoidCallback aoCriar) => Row(
        children: [
          Expanded(child: TituloSecao(s)),
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: IconButton(
                tooltip: dica,
                onPressed: aoCriar,
                icon: const Icon(Icons.add_circle_outline)),
          ),
        ],
      );

  Widget _hoje(BuildContext context, TextTheme t, Estudos x) {
    final cores = Theme.of(context).colorScheme;
    final s = x.sugestao;
    final m = s?.materia;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: cores.primaryContainer,
          borderRadius: BorderRadius.circular(28)),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: cores.onPrimaryContainer, fontSize: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Estude agora'),
            Text(
                s?.revisao?.nome ?? m?.nome ?? 'Metas da semana batidas',
                style: t.headlineSmall
                    ?.copyWith(color: cores.onPrimaryContainer)),
            if (s?.revisao != null && m != null) Text(m.nome),
            Text(s?.motivo ?? 'Escolha o que quiser adiantar.'),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => _comecar(context, m),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Começar a estudar'),
            ),
            TextButton(
              style: TextButton.styleFrom(
                  foregroundColor: cores.onPrimaryContainer),
              onPressed: () => _registro(context),
              child: const Text('Já estudei, só anotar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _revisao(BuildContext context, Estudos x, Assunto a) {
    final cores = Theme.of(context).colorScheme;
    void marcar(void Function(DateTime) f) {
      f(DateTime.now());
      armazem.salvar();
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: cores.surfaceContainerLow,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _bola(x.materia(a.materiaId)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(a.nome,
                        style: Theme.of(context).textTheme.titleMedium),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text('${x.materia(a.materiaId)?.nome ?? ''}. Tente lembrar '
                  'antes de olhar o material.'),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonal(
                      onPressed: () => marcar(a.lembrei),
                      child: const Text('Lembrei')),
                  OutlinedButton(
                      onPressed: () => marcar(a.esqueci),
                      child: const Text('Esqueci')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _linhaMateria(
      BuildContext context, TextTheme t, Estudos x, Materia m) {
    final feito = x.minutosSemana(x.segunda, m.id);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _materia(context, m),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            _bola(m),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(m.nome, style: t.titleMedium),
                  if (m.metaMin > 0) ...[
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                          minHeight: 8,
                          value: (feito / m.metaMin).clamp(0.0, 1.0)),
                    ),
                  ],
                  const SizedBox(height: 2),
                  Text(m.metaMin > 0
                      ? '${duracao(feito)} de ${duracao(m.metaMin)} na semana'
                      : '${duracao(feito)} na semana'),
                ],
              ),
            ),
            if (d.cronometro == null)
              IconButton(
                  tooltip: 'Estudar ${m.nome}',
                  onPressed: () => _comecar(context, m),
                  icon: const Icon(Icons.play_circle_outline)),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ formulários

  Future<void> _folha(BuildContext context, Widget w) =>
      showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (_) => w);

  void _comecar(BuildContext context, Materia? m) =>
      comecarEstudo(context, armazem, m);
  void _materia(BuildContext context, [Materia? m]) =>
      _folha(context, _FormMateria(armazem: armazem, materia: m));
  void _prova(BuildContext context, [Prova? p]) =>
      _folha(context, _FormProva(armazem: armazem, prova: p));
  void _assunto(BuildContext context, [Assunto? a]) =>
      _folha(context, _FormAssunto(armazem: armazem, assunto: a));
  void _registro(BuildContext context, [RegistroEstudo? r]) =>
      _folha(context, _FormRegistro(armazem: armazem, registro: r));
}

class _CartaoCronometro extends StatefulWidget {
  final Armazem armazem;
  const _CartaoCronometro({required this.armazem});

  @override
  State<_CartaoCronometro> createState() => _CartaoCronometroState();
}

class _CartaoCronometroState extends State<_CartaoCronometro> {
  Timer? _timer;
  bool? _descansava;

  DadosEstudos get d => widget.armazem.dados.estudos;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final c = d.cronometro;
      if (c == null || !c.rodando) return;
      if (c.pausas) {
        final (descanso, _) = c.fase(DateTime.now());
        if (_descansava != null && _descansava != descanso) {
          HapticFeedback.heavyImpact();
        }
        _descansava = descanso;
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _terminar() async {
    final agora = DateTime.now();
    final c = d.cronometro!..pausar(agora);
    final min = c.estudado(agora).inMinutes;
    Nativo.foco(d);
    await widget.armazem.salvar();
    if (!mounted) return;
    if (min == 0) {
      if (await confirmar(context, 'Descartar?',
          'Deu menos de 1 minuto de estudo.', 'Descartar')) {
        d.cronometro = null;
        widget.armazem.salvar();
      }
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FormRegistro(
          armazem: widget.armazem,
          materiaId: c.materiaId,
          minutos: min,
          dia: c.dia,
          doCronometro: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = d.cronometro;
    if (c == null) return const SizedBox();
    final cores = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final agora = DateTime.now();
    final (descanso, falta) = c.fase(agora);
    final m = Estudos(d, agora).materia(c.materiaId);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: cores.primaryContainer,
          borderRadius: BorderRadius.circular(28)),
      child: DefaultTextStyle.merge(
        textAlign: TextAlign.center,
        style: TextStyle(color: cores.onPrimaryContainer, fontSize: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(m?.nome ?? 'Estudo',
                style: t.titleLarge?.copyWith(color: cores.onPrimaryContainer)),
            FittedBox(
              child: Text(_relogio(c.pausas ? falta : c.estudado(agora)),
                  style: TextStyle(
                      fontSize: 60,
                      fontWeight: FontWeight.w900,
                      color: cores.onPrimaryContainer,
                      fontFeatures: const [FontFeature.tabularFigures()])),
            ),
            Text(!c.rodando
                ? 'Pausado'
                : c.pausas
                    ? (descanso
                        ? 'Descanse. ${duracao(c.estudado(agora).inMinutes)} estudados.'
                        : 'Foco. ${duracao(c.estudado(agora).inMinutes)} estudados.')
                    : 'Pode fechar o app: o tempo continua contando.'),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                        foregroundColor: cores.onPrimaryContainer),
                    onPressed: () {
                      c.rodando
                          ? c.pausar(DateTime.now())
                          : c.continuar(DateTime.now());
                      Nativo.foco(d);
                      widget.armazem.salvar();
                    },
                    child: Text(c.rodando ? 'Pausar' : 'Continuar'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                      onPressed: _terminar, child: const Text('Terminar')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Corpo comum das folhas de cadastro.
class _Folha extends StatelessWidget {
  final String titulo;
  final List<Widget> filhos;
  const _Folha(this.titulo, this.filhos);

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
              24, 0, 24, 16 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(titulo, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 16),
              ...filhos,
            ],
          ),
        ),
      );
}

class _EscolhaMateria extends StatelessWidget {
  final DadosEstudos d;
  final String? valor;
  final bool todas;
  final ValueChanged<String?> aoMudar;
  const _EscolhaMateria(
      {required this.d,
      required this.valor,
      required this.aoMudar,
      this.todas = false});

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          if (todas)
            ChoiceChip(
                label: const Text('Todas'),
                selected: valor == null,
                onSelected: (_) => aoMudar(null)),
          for (final m in d.materias)
            ChoiceChip(
                avatar: _bola(m, 16),
                showCheckmark: false,
                label: Text(m.nome),
                selected: valor == m.id,
                onSelected: (_) => aoMudar(m.id)),
        ],
      );
}

Widget _linhaDia(
        BuildContext context, String dia, ValueChanged<String> aoMudar) =>
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.event),
      title: Text(diaFalado(dia)),
      trailing: const Text('Mudar'),
      onTap: () async {
        final n = await escolherDia(context, DateTime.parse(dia));
        if (n != null) aoMudar(chaveDia(n));
      },
    );

Widget _passos(
        BuildContext context, String rotulo, String valor, int atual, int passo,
        ValueChanged<int> aoMudar) =>
    Row(
      children: [
        Expanded(
            child:
                Text(rotulo, style: Theme.of(context).textTheme.titleMedium)),
        IconButton.outlined(
            tooltip: 'Menos tempo',
            onPressed: atual > 0
                ? () => aoMudar((atual - passo).clamp(0, 6000))
                : null,
            icon: const Icon(Icons.remove)),
        SizedBox(
          width: 92,
          child: Text(valor,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium),
        ),
        IconButton.outlined(
            tooltip: 'Mais tempo',
            onPressed: () => aoMudar(atual + passo),
            icon: const Icon(Icons.add)),
      ],
    );

class _Comecar extends StatefulWidget {
  final Armazem armazem;
  final Materia? materia;
  const _Comecar({required this.armazem, this.materia});

  @override
  State<_Comecar> createState() => _ComecarState();
}

class _ComecarState extends State<_Comecar> {
  DadosEstudos get d => widget.armazem.dados.estudos;
  late String _mat = widget.materia?.id ?? d.materias.first.id;
  bool _pausas = false;

  @override
  Widget build(BuildContext context) => _Folha('Começar a estudar', [
        _EscolhaMateria(
            d: d, valor: _mat, aoMudar: (v) => setState(() => _mat = v!)),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Modo foco 25/5'),
          subtitle: const Text('25 minutos de estudo e 5 de descanso, '
              'repetindo, com aviso mesmo de app fechado. O descanso não '
              'conta.'),
          value: _pausas,
          onChanged: (v) => setState(() => _pausas = v),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () {
            d.cronometro =
                Cronometro.iniciar(_mat, DateTime.now(), pausas: _pausas);
            Nativo.foco(d);
            widget.armazem.salvar();
            Navigator.of(context).pop();
            if (_pausas) Nativo.pedirNotificacao();
          },
          child: const Text('Iniciar'),
        ),
      ]);
}

class _FormMateria extends StatefulWidget {
  final Armazem armazem;
  final Materia? materia;
  const _FormMateria({required this.armazem, this.materia});

  @override
  State<_FormMateria> createState() => _FormMateriaState();
}

class _FormMateriaState extends State<_FormMateria> {
  DadosEstudos get d => widget.armazem.dados.estudos;
  Materia? get m => widget.materia;
  late final _nome = TextEditingController(text: m?.nome);
  late int _corI = m?.cor ?? d.materias.length % _paleta.length;
  late int _meta = m?.metaMin ?? 180;
  String? _erro;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  void _salvar() {
    final n = _nome.text.trim();
    if (n.isEmpty) {
      setState(() => _erro = 'Dê um nome à matéria.');
      return;
    }
    final x = m ?? Materia(id: novoId(), nome: n);
    x
      ..nome = n
      ..cor = _corI
      ..metaMin = _meta;
    if (m == null) d.materias.add(x);
    widget.armazem.salvar();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) =>
      _Folha(m == null ? 'Nova matéria' : 'Matéria', [
        TextField(
            controller: _nome,
            autofocus: m == null,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: 'Nome', errorText: _erro)),
        const SizedBox(height: 16),
        _passos(context, 'Meta por semana',
            _meta == 0 ? 'Sem meta' : duracao(_meta), _meta, 30,
            (v) => setState(() => _meta = v)),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          children: [
            for (var i = 0; i < _paleta.length; i++)
              IconButton(
                tooltip: 'Cor ${i + 1}',
                style: IconButton.styleFrom(
                    backgroundColor: _paleta[i],
                    foregroundColor: Colors.white),
                onPressed: () => setState(() => _corI = i),
                icon: Icon(i == _corI ? Icons.check : null),
              ),
          ],
        ),
        const SizedBox(height: 20),
        FilledButton(onPressed: _salvar, child: const Text('Salvar')),
        if (m != null)
          TextButton(
            onPressed: () async {
              final nav = Navigator.of(context);
              if (!await confirmar(
                  context,
                  'Apagar ${m!.nome}?',
                  'O tempo e os assuntos dela também somem.',
                  'Apagar')) {
                return;
              }
              d.apagarMateria(m!.id);
              widget.armazem.salvar();
              nav.pop();
            },
            child: const Text('Apagar matéria'),
          ),
      ]);
}

class _FormProva extends StatefulWidget {
  final Armazem armazem;
  final Prova? prova;
  const _FormProva({required this.armazem, this.prova});

  @override
  State<_FormProva> createState() => _FormProvaState();
}

class _FormProvaState extends State<_FormProva> {
  DadosEstudos get d => widget.armazem.dados.estudos;
  Prova? get p => widget.prova;
  late final _nome = TextEditingController(text: p?.nome);
  late String _dia = p?.dia ?? chaveDia(maisDias(DateTime.now(), 30));
  late String? _mat = p?.materiaId;
  String? _erro;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  void _salvar() {
    final n = _nome.text.trim();
    if (n.isEmpty) {
      setState(() => _erro = 'Dê um nome à prova.');
      return;
    }
    final x = p ?? Prova(id: novoId(), nome: n, dia: _dia);
    x
      ..nome = n
      ..dia = _dia
      ..materiaId = _mat;
    if (p == null) d.provas.add(x);
    widget.armazem.salvar();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) =>
      _Folha(p == null ? 'Nova prova' : 'Prova', [
        TextField(
            controller: _nome,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
                labelText: 'Nome',
                hintText: 'Concurso, prova final',
                errorText: _erro)),
        const SizedBox(height: 8),
        _linhaDia(context, _dia, (v) => setState(() => _dia = v)),
        Text('O que cai', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        _EscolhaMateria(
            d: d,
            valor: _mat,
            todas: true,
            aoMudar: (v) => setState(() => _mat = v)),
        const SizedBox(height: 20),
        FilledButton(onPressed: _salvar, child: const Text('Salvar')),
        if (p != null)
          TextButton(
            onPressed: () {
              d.provas.remove(p);
              widget.armazem.salvar();
              Navigator.of(context).pop();
            },
            child: const Text('Apagar prova'),
          ),
      ]);
}

class _FormAssunto extends StatefulWidget {
  final Armazem armazem;
  final Assunto? assunto;
  const _FormAssunto({required this.armazem, this.assunto});

  @override
  State<_FormAssunto> createState() => _FormAssuntoState();
}

class _FormAssuntoState extends State<_FormAssunto> {
  DadosEstudos get d => widget.armazem.dados.estudos;
  Assunto? get a => widget.assunto;
  late final _nome = TextEditingController(text: a?.nome);
  late String _mat = a?.materiaId ?? d.materias.first.id;
  String _dia = chaveDia(DateTime.now());
  String? _erro;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  void _salvar() {
    final n = _nome.text.trim();
    if (n.isEmpty) {
      setState(() => _erro = 'Escreva o que estudou.');
      return;
    }
    if (a == null) {
      d.assuntos.add(Assunto.novo(novoId(), _mat, n, DateTime.parse(_dia)));
    } else {
      a!
        ..nome = n
        ..materiaId = _mat;
    }
    widget.armazem.salvar();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) =>
      _Folha(a == null ? 'Novo assunto' : 'Assunto', [
        TextField(
            controller: _nome,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
                labelText: 'O que estudou',
                hintText: 'Crase, redes TCP/IP',
                errorText: _erro)),
        const SizedBox(height: 12),
        _EscolhaMateria(
            d: d, valor: _mat, aoMudar: (v) => setState(() => _mat = v!)),
        if (a == null)
          _linhaDia(context, _dia, (v) => setState(() => _dia = v)),
        const SizedBox(height: 16),
        FilledButton(onPressed: _salvar, child: const Text('Salvar')),
        if (a != null) ...[
          TextButton(
            onPressed: () {
              a!.esqueci(DateTime.now());
              widget.armazem.salvar();
              Navigator.of(context).pop();
            },
            child: const Text('Recomeçar as revisões'),
          ),
          TextButton(
            onPressed: () {
              d.assuntos.remove(a);
              widget.armazem.salvar();
              Navigator.of(context).pop();
            },
            child: const Text('Apagar assunto'),
          ),
        ],
      ]);
}

class _FormRegistro extends StatefulWidget {
  final Armazem armazem;
  final RegistroEstudo? registro;
  final String? materiaId;
  final int? minutos;
  final String? dia;

  /// Ao salvar, encerra o cronômetro.
  final bool doCronometro;
  const _FormRegistro(
      {required this.armazem,
      this.registro,
      this.materiaId,
      this.minutos,
      this.dia,
      this.doCronometro = false});

  @override
  State<_FormRegistro> createState() => _FormRegistroState();
}

class _FormRegistroState extends State<_FormRegistro> {
  DadosEstudos get d => widget.armazem.dados.estudos;
  RegistroEstudo? get r => widget.registro;
  late String _mat =
      r?.materiaId ?? widget.materiaId ?? d.materias.first.id;
  late int _min = r?.minutos ?? widget.minutos ?? 30;
  late String _dia = r?.dia ?? widget.dia ?? chaveDia(DateTime.now());
  final _assunto = TextEditingController();

  @override
  void dispose() {
    _assunto.dispose();
    super.dispose();
  }

  void _salvar() {
    final x = r ??
        RegistroEstudo(
            id: novoId(), materiaId: _mat, dia: _dia, minutos: _min);
    x
      ..materiaId = _mat
      ..dia = _dia
      ..minutos = _min;
    if (r == null) d.registros.add(x);
    final a = _assunto.text.trim();
    if (a.isNotEmpty) {
      d.assuntos.add(
          Assunto.novo('${novoId()}a', _mat, a, DateTime.parse(_dia)));
    }
    if (widget.doCronometro) d.cronometro = null;
    widget.armazem.salvar();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) =>
      _Folha(widget.doCronometro ? 'Muito bem' : 'Tempo de estudo', [
        _passos(context, 'Quanto tempo?', duracao(_min), _min, 5,
            (v) => setState(() => _min = v)),
        if (widget.doCronometro && _min > 240)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('Passou de 4 horas. Se esqueceu ligado, corrija aqui.'),
          ),
        const SizedBox(height: 12),
        _EscolhaMateria(
            d: d, valor: _mat, aoMudar: (v) => setState(() => _mat = v!)),
        _linhaDia(context, _dia, (v) => setState(() => _dia = v)),
        if (r == null)
          TextField(
              controller: _assunto,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                  labelText: 'O que estudou, se quiser revisar depois')),
        const SizedBox(height: 16),
        FilledButton(
            onPressed: _min > 0 ? _salvar : null, child: const Text('Salvar')),
        if (r != null || widget.doCronometro)
          TextButton(
            onPressed: () {
              if (r != null) d.registros.remove(r);
              if (widget.doCronometro) d.cronometro = null;
              widget.armazem.salvar();
              Navigator.of(context).pop();
            },
            child: Text(r != null ? 'Apagar registro' : 'Descartar'),
          ),
      ]);
}
