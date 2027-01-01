import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../armazem.dart';
import '../catalogo.dart';
import '../modelos.dart';
import '../motor.dart';
import '../nativo.dart';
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
  const TelaTreinoGuiado(
      {super.key,
      required this.armazem,
      required this.treino,
      this.gps = false});

  @override
  State<TelaTreinoGuiado> createState() => _TelaTreinoGuiadoState();
}

class _TelaTreinoGuiadoState extends State<TelaTreinoGuiado> {
  final _tts = FlutterTts();
  Timer? _timer;
  late final List<int> _feitos = List.filled(widget.treino.passos.length, 0);

  late final List<double> _cargas = [
    for (final p in widget.treino.passos) p.kg,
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
  late final DateTime _inicio;
  bool _voz = true;
  bool _acabou = false;
  int _ultimoAviso = -1;

  Passo get _p => widget.treino.passos[_i];

  @override
  void initState() {
    super.initState();
    _inicio = DateTime.now();
    _ligar();
    _entrar(0, _inicio);
    _falarPasso();
    _timer =
        Timer.periodic(const Duration(milliseconds: 200), (_) => _tique());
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
    try {
      await _tts.setLanguage('pt-BR');
      await _tts.setSpeechRate(0.5);
    } catch (_) {}
  }

  Future<void> _desligar() async {
    try {
      await WakelockPlus.disable();
    } catch (_) {}
    try {
      await _tts.stop();
    } catch (_) {}
  }

  Future<void> _falar(String s) async {
    if (!_voz) return;
    try {
      await _tts.stop();
      await _tts.speak(s);
    } catch (_) {}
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
    _timer?.cancel();
    if (widget.gps && !_acabou) Nativo.gpsParar();
    _desligar();
    super.dispose();
  }

  void _entrar(int i, DateTime quando) {
    _i = i;
    _ultimoAviso = -1;
    _reps = _p.reps;
    // Repete a carga que a pessoa usou na série anterior do mesmo exercício.
    _kg = _p.kg;
    for (var a = i - 1; a >= 0; a--) {
      if (widget.treino.passos[a].exercicioId == _p.exercicioId &&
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
    return (ms / 1000).ceil().clamp(0, _p.segundos);
  }

  double get _fracao {
    final fim = _fim;
    if (fim == null) return _reps / (_p.reps == 0 ? 1 : _p.reps);
    final ms = fim.difference(_pausadoEm ?? DateTime.now()).inMilliseconds;
    return 1 - ms / (_p.segundos * 1000);
  }

  void _tique() {
    if (widget.gps && ++_ciclos % 5 == 0) {
      Nativo.gpsEstado().then((e) {
        if (mounted && e != null) setState(() => _gps = e);
      });
    }
    if (_acabou || _pausadoEm != null || _fim == null) return;
    final agora = DateTime.now();
    var mudou = false;
    // Se o sistema congelou o app por um tempo, anda os passos que passaram.
    while (_fim != null && !agora.isBefore(_fim!)) {
      _feitos[_i] = _p.segundos;
      if (_i == widget.treino.passos.length - 1) {
        _terminar();
        return;
      }
      _entrar(_i + 1, _fim!);
      mudou = true;
    }
    if (mudou) {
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
    if (_i == widget.treino.passos.length - 1) {
      _terminar();
      return;
    }
    setState(() => _entrar(_i + 1, DateTime.now()));
    HapticFeedback.mediumImpact();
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
    final seg =
        (DateTime.now().difference(_inicio) - _tempoPausado).inSeconds;
    _falar('Treino concluído. Muito bem.');
    final gps = widget.gps ? await Nativo.gpsParar() : null;
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
      builder: (_) => TelaFimTreino(
        armazem: widget.armazem,
        treino: widget.treino,
        feitos: _feitos,
        cargas: _cargas,
        percurso: gps?.percurso ?? _gps?.percurso,
        minutos: (seg / 60).ceil().clamp(1, 600),
      ),
    ));
  }

  Future<void> _sair() async {
    if (_acabou) return;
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
      Navigator.of(context).pop();
    } else if (r == _Saida.salvar) {
      if (_p.porTempo) _feitos[_i] = _p.segundos - _restante;
      _retomar();
      _terminar();
    } else if (!jaEstava) {
      _retomar();
    }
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
    final n = widget.treino.passos.length;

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
          title: Text(widget.treino.titulo),
          actions: [
            IconButton(
              tooltip: _voz ? 'Desligar a voz' : 'Ligar a voz',
              icon: Icon(_voz ? Icons.volume_up : Icons.volume_off),
              onPressed: () => setState(() => _voz = !_voz),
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
                    if (widget.gps) _PainelGps(_gps),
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
                child: p.porTempo
                    ? Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () =>
                                  _proximo(p.segundos - _restante),
                              child: Text(p.tipo == TipoPasso.descanso
                                  ? 'Já descansei'
                                  : 'Pular'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              onPressed: pausado ? _retomar : _pausar,
                              child: Text(pausado ? 'Continuar' : 'Pausar'),
                            ),
                          ),
                        ],
                      )
                    : Row(
                        children: [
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
  const _PainelGps(this.g);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final e = g;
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
        n(e.km.toStringAsFixed(2).replaceAll('.', ','), 'km'),
        n(e.ritmoAtual > 0 && e.ritmoAtual < 1800 ? ritmo(e.ritmoAtual) : '-',
            'min por km'),
      ],
    );
  }
}
