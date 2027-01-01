import 'package:flutter/material.dart';

import '../armazem.dart';
import '../nativo.dart';

/// Cobre o app até a pessoa se identificar. Trava ao abrir e depois de um
/// minuto fora, nunca no meio de um treino.
class Porteiro extends StatefulWidget {
  final Armazem armazem;
  final Widget child;
  const Porteiro({super.key, required this.armazem, required this.child});

  @override
  State<Porteiro> createState() => _PorteiroState();
}

class _PorteiroState extends State<Porteiro> with WidgetsBindingObserver {
  static const tolerancia = Duration(seconds: 60);
  DateTime? _saiu;
  bool _pedindo = false;

  Armazem get a => widget.armazem;
  bool get _protegido => a.perfil?.trava ?? false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_protegido) {
      Nativo.esconderRecentes(true);
      WidgetsBinding.instance.addPostFrameCallback((_) => _pedir());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused) {
      _saiu ??= DateTime.now();
    } else if (s == AppLifecycleState.resumed) {
      final saiu = _saiu;
      _saiu = null;
      if (!_protegido || a.emTreino) return;
      if (saiu != null && DateTime.now().difference(saiu) > tolerancia) {
        a.travado.value = true;
        _pedir();
      }
    }
  }

  Future<void> _pedir() async {
    if (_pedindo || !a.travado.value) return;
    _pedindo = true;
    final r = await Nativo.autenticar();
    _pedindo = false;
    // Sem senha no celular não há o que conferir: trancar deixaria a pessoa
    // fora dos próprios dados.
    if (r == 'ok' || r == 'sem') a.travado.value = false;
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: a.travado,
        child: widget.child,
        builder: (context, travado, filho) => Stack(
          fit: StackFit.expand,
          children: [
            Offstage(offstage: travado, child: filho),
            if (travado)
              Positioned.fill(
                child: Scaffold(
                  body: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.lock_outline,
                            size: 64,
                            color: Theme.of(context).colorScheme.primary),
                        const SizedBox(height: 16),
                        Text('Aprumo bloqueado',
                            style: Theme.of(context).textTheme.headlineMedium),
                        const SizedBox(height: 24),
                        FilledButton(
                            onPressed: _pedir,
                            child: const Text('Desbloquear')),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}
