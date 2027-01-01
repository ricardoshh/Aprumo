import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../armazem.dart';
import '../catalogo.dart';
import '../corrida.dart';
import '../modelos.dart';
import '../motor.dart';
import '../nativo.dart';
import '../voz.dart';
import '../widgets/boneco.dart';
import '../widgets/pista.dart';
import 'exercicios.dart';
import 'fim_treino.dart';

enum _Saida { continuar, salvar, descartar }

class TelaTreinoGuiado extends StatefulWidget {
  final Armazem armazem;
  final Treino treino;

  /// Medir com GPS. A permissão já foi dada antes de chegar aqui.
  final bool gps;

  /// Continua de onde parou.
  final Andamento? retomar;
  const TelaTreinoGuiado(
      {super.key,
      required this.armazem,
      required this.treino,
      this.gps = false,
      this.retomar});

  @override
  State<TelaTreinoGuiado> createState() => _TelaTreinoGuiadoState();
}

class _TelaTreinoGuiadoState extends State<TelaTreinoGuiado> {
  late final _fala = Voz(widget.armazem.perfil!);

  /// Contagem antes de começar. Null depois que começou.
  late int? _contagem = widget.armazem.perfil!.contagem;
  DateTime? _comeca;
  Timer? _timer;
  late Treino _treino = widget.treino;
  late final List<int> _feitos =
      widget.retomar?.feitos ?? List.filled(_treino.passos.length, 0);

  late final List<double> _cargas = widget.retomar?.cargas ??
      [
        for (final p in _treino.passos) p.kg,
      ];

  int _i = 0;
  int _reps = 0;
  double _kg = 0;
  EstadoGps? _gps;
  int _ciclos = 0;

  /// Hora em que o passo atual termina (null em passo de repetições).
  DateTime? _fim;

  /// Preenchido enquanto está pausado.
  DateTime? _pausadoEm;
  Duration _tempoPausado = Duration.zero;
  late DateTime _inicio;
  late bool _voz = widget.armazem.perfil!.voz;
  bool _acabou = false;
  int _ultimoAviso = -1;

  /// Segundos somados ao descanso atual.
  int _extra = 0;

  /// Quilômetros desta medição que a voz já avisou, e o aviso na fila.
  int _kmDitos = 0;
  String? _avisoKm;
  DateTime _falouEm = DateTime(2000);

  /// Percurso medido antes de o app fechar.
  late final Percurso _antes =
      widget.retomar?.percurso ?? const Percurso();

  Passo get _p => _treino.passos[_i];

  @override
  void initState() {
    super.initState();
    _inicio = DateTime.now();
    _ligar();
    widget.armazem.emTreino = true;
    _entrar(widget.retomar?.passo ?? 0, _inicio);
    if (_contagem! <= 0) _contagem = 5;
    _falar(widget.gps
        ? 'Procurando o sinal do GPS.'
        : 'Prepare-se. Vamos começar com ${_p.titulo}.');
    if (!widget.gps) _contar();
    _timer =
        Timer.periodic(const Duration(milliseconds: 200), (_) => _tique());
  }

  void _contar() =>
      _comeca = DateTime.now().add(Duration(seconds: _contagem!));

  /// Fase antes do treino: espera o GPS, se for o caso, e faz a contagem.
  void _preparar() {
    final c = _comeca;
    if (c == null) {
      if (_gps?.temSinal ?? false) {
        _falar('Sinal encontrado. Prepare-se.');
        setState(_contar);
      }
      return;
    }
    final r = (c.difference(DateTime.now()).inMilliseconds / 1000).ceil();
    if (r <= 0) {
      _comecar();
    } else if (r != _contagem) {
      setState(() => _contagem = r);
      if (r <= 3) {
        HapticFeedback.mediumImpact();
        _falar('$r');
      }
    }
  }

  void _comecar() {
    if (_contagem == null) return;
    if (widget.gps) Nativo.gpsZerar();
    HapticFeedback.heavyImpact();
    setState(() {
      _contagem = null;
      _inicio = DateTime.now();
      _entrar(widget.retomar?.passo ?? 0, _inicio);
    });
    _falarPasso();
    _guardar();
  }

  int get _segundos =>
      (widget.retomar?.segundos ?? 0) +
      ((_pausadoEm ?? DateTime.now()).difference(_inicio) - _tempoPausado)
          .inSeconds;

  Percurso get _percurso =>
      _gps == null ? _antes : _antes.mais(_gps!.percurso);

  /// Anota onde está. Se o app fechar, dá para continuar daqui.
  void _guardar({bool fim = false}) {
    widget.armazem.guardarAndamento(Andamento(
      dia: widget.retomar?.dia ?? chaveDia(_inicio),
      treino: _treino,
      feitos: _feitos,
      cargas: _cargas,
      passo: _i,
      segundos: _segundos,
      gps: widget.gps,
      percurso: _percurso,
      fim: fim,
    ));
  }

  /// Tela acesa e voz são extras: se falharem, o treino segue.
  Future<void> _ligar() async {
    if (widget.gps) {
      // O serviço de GPS mantém o app vivo com a tela apagada.
      await Nativo.gpsIniciar();
    } else {
      try {
        await WakelockPlus.enable();
      } catch (_) {}
    }
  }

  Future<void> _desligar() async {
    try {
      await WakelockPlus.disable();
    } catch (_) {}
    await _fala.calar();
  }

  Future<void> _falar(String s) async {
    _falouEm = DateTime.now();
    if (_voz) await _fala.falar(s);
  }

  /// Guarda o aviso do quilômetro que acabou de fechar.
  void _notarKm(Percurso g) {
    final n = g.parciais.length;
    if (_contagem != null || n <= _kmDitos) return;
    _kmDitos = n;
    if (!widget.armazem.perfil!.avisoKm) return;
    final antes = _antes.km > 0;
    _avisoKm = falaKm([..._antes.parciais, ...g.parciais],
        total: antes ? _antes.km + g.km : null);
  }

  /// Fala o quilômetro sem cortar o aviso do passo nem ser cortado por ele.
  void _falarKm() {
    final s = _avisoKm;
    if (s == null || _acabou || _pausadoEm != null) return;
    if (DateTime.now().difference(_falouEm).inSeconds < 6) return;
    if (_fim != null && _restante < 9) return;
    _avisoKm = null;
    _falar(s);
  }

  void _falarPasso() {
    final p = _p;
    switch (p.tipo) {
      case TipoPasso.exercicio:
        _falar(p.porTempo
            ? '${p.titulo}, ${p.segundos} segundos'
            : '${p.titulo}, ${p.reps} repetições');
        break;
      case TipoPasso.descanso:
        _falar('Descanse. ${p.detalhe}');
        break;
      case TipoPasso.aquecer:
      case TipoPasso.correr:
      case TipoPasso.caminhar:
        final m = p.segundos ~/ 60;
        final s = p.segundos % 60;
        final tempo = [
          if (m > 0) m == 1 ? '1 minuto' : '$m minutos',
          if (s > 0) '$s segundos',
        ].join(' e ');
        _falar('${p.titulo}, $tempo');
        break;
    }
  }

  @override
  void dispose() {
    widget.armazem.emTreino = false;
    _timer?.cancel();
    if (widget.gps && !_acabou) Nativo.gpsParar();
    _desligar();
    super.dispose();
  }

  void _entrar(int i, DateTime quando) {
    _i = i;
    _ultimoAviso = -1;
    _extra = 0;
    _reps = _p.reps;
    // Repete a carga que a pessoa usou na série anterior do mesmo exercício.
    _kg = _p.kg;
    for (var a = i - 1; a >= 0; a--) {
      if (_treino.passos[a].exercicioId == _p.exercicioId &&
          _p.exercicioId != null) {
        _kg = _cargas[a];
        break;
      }
    }
    _fim = _p.porTempo ? quando.add(Duration(seconds: _p.segundos)) : null;
  }

  int get _restante {
    final fim = _fim;
    if (fim == null) return 0;
    final ms = fim.difference(_pausadoEm ?? DateTime.now()).inMilliseconds;
    return (ms / 1000).ceil().clamp(0, _p.segundos + _extra);
  }

  double get _fracao {
    final fim = _fim;
    if (fim == null) return _reps / (_p.reps == 0 ? 1 : _p.reps);
    final ms = fim.difference(_pausadoEm ?? DateTime.now()).inMilliseconds;
    return 1 - ms / ((_p.segundos + _extra) * 1000);
  }

  void _tique() {
    if (widget.gps && ++_ciclos % 5 == 0) {
      if (_ciclos % 150 == 0 && !_acabou && _contagem == null) _guardar();
      Nativo.gpsEstado().then((e) {
        if (!mounted || e == null) return;
        setState(() => _gps = e);
        _notarKm(e.percurso);
        _falarKm();
      });
    }
    if (_contagem != null) {
      _preparar();
      return;
    }
    if (_acabou || _pausadoEm != null || _fim == null) return;
    final agora = DateTime.now();
    var mudou = false;
    // Se o sistema congelou o app por um tempo, anda os passos que passaram.
    while (_fim != null && !agora.isBefore(_fim!)) {
      _feitos[_i] = _p.segundos;
      if (_i == _treino.passos.length - 1) {
        _terminar();
        return;
      }
      _entrar(_i + 1, _fim!);
      mudou = true;
    }
    if (mudou) {
      _guardar();
      HapticFeedback.heavyImpact();
      _falarPasso();
    } else if (_fim != null) {
      final r = _restante;
      if (r <= 3 && r > 0 && r != _ultimoAviso) {
        _ultimoAviso = r;
        HapticFeedback.mediumImpact();
      }
    }
    setState(() {});
  }

  /// Passa adiante. [feito] é o que conta do passo atual.
  void _proximo(int feito) {
    _feitos[_i] = feito;
    _cargas[_i] = _kg;
    _retomar();
    if (_i == _treino.passos.length - 1) {
      _terminar();
      return;
    }
    setState(() => _entrar(_i + 1, DateTime.now()));
    _guardar();
    HapticFeedback.mediumImpact();
    _falarPasso();
  }

  /// Último passo que não é descanso, para refazer.
  int? get _anterior {
    for (var a = _i - 1; a >= 0; a--) {
      if (_treino.passos[a].tipo != TipoPasso.descanso) return a;
    }
    return null;
  }

  void _voltar() {
    final a = _anterior;
    if (a == null) return;
    _retomar();
    final reps = _feitos[a];
    setState(() {
      _entrar(a, DateTime.now());
      if (!_p.porTempo && reps > 0) _reps = reps;
      _kg = _cargas[a];
      _feitos[a] = 0;
    });
    _guardar();
  }

  void _maisDescanso() => setState(() {
        _extra += 30;
        _ultimoAviso = -1;
        _fim = _fim?.add(const Duration(seconds: 30));
      });

  Future<void> _trocarExercicio() async {
    final hoje = DateTime.now();
    final m = widget.armazem.motor;
    final l = m.alternativas(_p.exercicioId!, _treino, hoje);
    final ja = _pausadoEm != null;
    _pausar();
    final novo = await showModalBottomSheet<Exercicio>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * 0.7),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            children: [
              Text('Trocar ${_p.titulo.toLowerCase()}',
                  style: Theme.of(c).textTheme.headlineSmall),
              Text(l.isEmpty
                  ? 'Não há outro parecido liberado para você.'
                  : 'Vale só para as séries que faltam hoje.'),
              const SizedBox(height: 12),
              for (final x in l)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: SizedBox(
                      width: 60,
                      child: Boneco(x.anim,
                          parado: true,
                          item: '',
                          fundo: Theme.of(c)
                              .colorScheme
                              .surfaceContainerLow)),
                  title: Text(x.nome),
                  onTap: () => Navigator.of(c).pop(x),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (!ja) _retomar();
    if (novo == null) return;
    setState(() {
      _treino = m.trocar(_treino, _i, novo, hoje);
      for (var a = _i; a < _treino.passos.length; a++) {
        _cargas[a] = _treino.passos[a].kg;
      }
      _entrar(_i, DateTime.now());
    });
    _guardar();
    _falarPasso();
  }

  void _pausar() {
    if (_pausadoEm != null) return;
    setState(() => _pausadoEm = DateTime.now());
    if (widget.gps) Nativo.gpsPausar(true);
  }

  void _retomar() {
    final desde = _pausadoEm;
    if (desde == null) return;
    final parado = DateTime.now().difference(desde);
    if (widget.gps) Nativo.gpsPausar(false);
    setState(() {
      _tempoPausado += parado;
      _fim = _fim?.add(parado);
      _pausadoEm = null;
    });
  }

  Future<void> _terminar() async {
    if (_acabou) return;
    _acabou = true;
    _timer?.cancel();
    final seg = _segundos;
    _guardar(fim: true);
    _falar('Treino concluído. Muito bem.');
    final gps = widget.gps ? await Nativo.gpsParar() : null;
    if (gps != null) {
      _gps = gps;
      _guardar(fim: true);
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
      builder: (_) => TelaFimTreino(
        armazem: widget.armazem,
        treino: _treino,
        feitos: _feitos,
        cargas: _cargas,
        percurso: _percurso,
        minutos: (seg / 60).ceil().clamp(1, 600),
      ),
    ));
  }

  Future<void> _sair() async {
    if (_acabou) return;
    if (_contagem != null) {
      Navigator.of(context).pop();
      return;
    }
    final jaEstava = _pausadoEm != null;
    _pausar();
    final r = await showDialog<_Saida>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Encerrar o treino?'),
        content: const Text('Você pode salvar o que já fez.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(c).pop(_Saida.descartar),
              child: const Text('Descartar')),
          TextButton(
              onPressed: () => Navigator.of(c).pop(_Saida.salvar),
              child: const Text('Salvar e encerrar')),
          FilledButton(
              onPressed: () => Navigator.of(c).pop(_Saida.continuar),
              child: const Text('Continuar')),
        ],
      ),
    );
    if (!mounted) return;
    if (r == _Saida.descartar) {
      _acabou = true;
      _timer?.cancel();
      if (widget.gps) Nativo.gpsParar();
      widget.armazem.limparAndamento();
      Navigator.of(context).pop();
    } else if (r == _Saida.salvar) {
      if (_p.porTempo) _feitos[_i] = _p.segundos - _restante;
      _retomar();
      _terminar();
    } else if (!jaEstava) {
      _retomar();
    }
  }

  Widget _telaContagem(TextTheme t, ColorScheme cores) {
    final esperando = _comeca == null;
    final desligado = !(_gps?.ligado ?? true);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
            tooltip: 'Voltar',
            icon: const Icon(Icons.close),
            onPressed: _sair),
        title: Text(_treino.titulo),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(esperando ? 'Procurando o GPS' : 'Prepare-se',
                  textAlign: TextAlign.center,
                  style: t.headlineMedium
                      ?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                  desligado
                      ? 'O GPS do celular está desligado.'
                      : esperando
                          ? 'Fique a céu aberto. Costuma levar até 1 minuto.'
                          : 'Primeiro: ${_p.titulo}',
                  textAlign: TextAlign.center,
                  style: t.bodyLarge),
              Expanded(
                child: Center(
                  child: esperando
                      ? Icon(desligado ? Icons.location_off : Icons.gps_not_fixed,
                          size: 96, color: cores.primary)
                      : Text('$_contagem',
                          style: TextStyle(
                              fontSize: 180,
                              height: 1,
                              fontWeight: FontWeight.w900,
                              color: cores.primary)),
                ),
              ),
              Expanded(
                child: Boneco(_p.anim.isEmpty ? 'marcha' : _p.anim,
                    fundo: cores.surface),
              ),
              const SizedBox(height: 16),
              if (desligado) ...[
                FilledButton(
                    onPressed: Nativo.ajustesGps,
                    child: const Text('Ligar o GPS')),
                const SizedBox(height: 8),
              ],
              OutlinedButton(
                  onPressed: _comecar,
                  child: Text(esperando
                      ? 'Começar sem esperar o sinal'
                      : 'Começar agora')),
            ],
          ),
        ),
      ),
    );
  }

  Color _cor(ColorScheme c) {
    switch (_p.tipo) {
      case TipoPasso.correr:
      case TipoPasso.exercicio:
        return c.primary;
      case TipoPasso.aquecer:
      case TipoPasso.caminhar:
        return c.tertiary;
      case TipoPasso.descanso:
        return c.outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final p = _p;
    final pausado = _pausadoEm != null;
    final e = exercicio(p.exercicioId);
    final n = _treino.passos.length;
    if (_contagem != null) return _telaContagem(t, cores);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (saiu, _) {
        if (!saiu) _sair();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
              tooltip: 'Encerrar',
              icon: const Icon(Icons.close),
              onPressed: _sair),
          title: Text(_treino.titulo),
          actions: [
            if (p.tipo == TipoPasso.descanso)
              IconButton(
                tooltip: pausado ? 'Continuar' : 'Pausar',
                icon: Icon(pausado ? Icons.play_arrow : Icons.pause),
                onPressed: pausado ? _retomar : _pausar,
              ),
            if (p.exercicioId != null)
              IconButton(
                tooltip: 'Trocar exercício',
                icon: const Icon(Icons.swap_horiz),
                onPressed: _trocarExercicio,
              ),
            IconButton(
              tooltip: _voz ? 'Desligar a voz' : 'Ligar a voz',
              icon: Icon(_voz ? Icons.volume_up : Icons.volume_off),
              onPressed: () {
                setState(() => _voz = !_voz);
                if (!_voz) _fala.calar();
              },
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(4),
            child: LinearProgressIndicator(value: _i / n),
          ),
          centerTitle: true,
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text(p.titulo,
                        textAlign: TextAlign.center,
                        style: t.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(p.detalhe,
                        textAlign: TextAlign.center, style: t.bodyLarge),
                    const SizedBox(height: 16),
                    Pista(
                      progresso: _fracao,
                      cor: _cor(cores),
                      child: Boneco(
                        p.anim.isEmpty ? 'marcha' : p.anim,
                        // Durante o descanso, mostra parado o que vem a seguir.
                        parado: p.tipo == TipoPasso.descanso || pausado,
                        fundo: cores.surfaceContainerLow,
                      ),
                    ),
                    Text(
                      p.porTempo ? relogio(_restante) : '$_reps',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 68,
                        height: 1.15,
                        fontWeight: FontWeight.w900,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (widget.gps) _PainelGps(_gps, _antes.km),
                    if (!p.porTempo) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton.outlined(
                            tooltip: 'Menos uma',
                            iconSize: 30,
                            onPressed: _reps > 0
                                ? () => setState(() => _reps--)
                                : null,
                            icon: const Icon(Icons.remove),
                          ),
                          Flexible(
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              child: Text('repetições feitas',
                                  textAlign: TextAlign.center,
                                  style: t.bodyLarge),
                            ),
                          ),
                          IconButton.outlined(
                            tooltip: 'Mais uma',
                            iconSize: 30,
                            onPressed: () => setState(() => _reps++),
                            icon: const Icon(Icons.add),
                          ),
                        ],
                      ),
                    ],
                    if (e != null && e.carga) ...[
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton.outlined(
                            tooltip: 'Menos carga',
                            iconSize: 30,
                            onPressed: _kg > 0
                                ? () => setState(() => _kg =
                                    (_kg - e.passoKg).clamp(0.0, 500.0))
                                : null,
                            icon: const Icon(Icons.remove),
                          ),
                          SizedBox(
                            width: 130,
                            child: Text(quilos(_kg),
                                textAlign: TextAlign.center,
                                style: t.headlineSmall),
                          ),
                          IconButton.outlined(
                            tooltip: 'Mais carga',
                            iconSize: 30,
                            onPressed: () =>
                                setState(() => _kg = _kg + e.passoKg),
                            icon: const Icon(Icons.add),
                          ),
                        ],
                      ),
                      if (p.kg == 0)
                        Text(
                            'Primeira vez: comece leve e escolha uma carga em '
                            'que ainda sobrariam 2 repetições.',
                            textAlign: TextAlign.center,
                            style: t.bodyLarge),
                    ],
                    if (e != null) ...[
                      const SizedBox(height: 24),
                      ComoFazer(exercicio: e),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: Row(
                  children: [
                    IconButton.outlined(
                      tooltip: 'Voltar um passo',
                      iconSize: 28,
                      onPressed: _anterior == null ? null : _voltar,
                      icon: const Icon(Icons.undo),
                    ),
                    const SizedBox(width: 8),
                    if (p.tipo == TipoPasso.descanso) ...[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _maisDescanso,
                          child: const Text('+30 s'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: () => _proximo(0),
                          child: const Text('Já descansei'),
                        ),
                      ),
                    ] else if (p.porTempo) ...[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _proximo(p.segundos - _restante),
                          child: const Text('Pular'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton(
                          onPressed: pausado ? _retomar : _pausar,
                          child: Text(pausado ? 'Continuar' : 'Pausar'),
                        ),
                      ),
                    ] else
                      Expanded(
                        child: FilledButton(
                          onPressed: () => _proximo(_reps),
                          child: const Text('Série feita'),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Distância e ritmo ao vivo.
class _PainelGps extends StatelessWidget {
  final EstadoGps? g;
  final double antes;
  const _PainelGps(this.g, this.antes);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final e = g;
    if (e != null && !e.ligado) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: FilledButton.tonalIcon(
            onPressed: Nativo.ajustesGps,
            icon: const Icon(Icons.location_off),
            label: const Text('O GPS foi desligado. Ligar')),
      );
    }
    if (e == null || !e.temSinal) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Text('Procurando sinal de GPS. Fique a céu aberto.',
            textAlign: TextAlign.center, style: t.bodyLarge),
      );
    }
    Widget n(String valor, String nome) => Expanded(
          child: Column(
            children: [
              Text(valor,
                  style: t.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800)),
              Text(nome, style: t.bodyMedium),
            ],
          ),
        );
    return Row(
      children: [
        n((antes + e.km).toStringAsFixed(2).replaceAll('.', ','), 'km'),
        n(e.ritmoAtual > 0 && e.ritmoAtual < 1800 ? ritmo(e.ritmoAtual) : '-',
            'min por km'),
      ],
    );
  }
}
