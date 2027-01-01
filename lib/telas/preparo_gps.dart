import 'package:flutter/material.dart';

import '../nativo.dart';

/// Confere permissão e GPS ligado. Se já está tudo certo, não mostra nada.
/// true = medir, false = seguir sem GPS, null = desistiu.
Future<bool?> prepararGps(BuildContext context) async {
  if (await Nativo.gpsSituacao() == 'ok') return true;
  if (!context.mounted) return null;
  return showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => const _PreparoGps(),
  );
}

class _PreparoGps extends StatefulWidget {
  const _PreparoGps();

  @override
  State<_PreparoGps> createState() => _PreparoGpsState();
}

class _PreparoGpsState extends State<_PreparoGps> with WidgetsBindingObserver {
  String _s = 'permissao';

  /// O Android não mostra mais o pedido: só nos ajustes.
  bool _bloqueada = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _conferir();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Voltou dos ajustes: confere de novo sozinho.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _conferir();
  }

  Future<void> _conferir() async {
    final s = await Nativo.gpsSituacao();
    if (mounted) setState(() => _s = s);
  }

  Future<void> _permitir() async {
    if (_bloqueada) {
      await Nativo.ajustesApp();
      return;
    }
    final ok = await Nativo.gpsPermissao();
    if (!mounted) return;
    setState(() => _bloqueada = !ok);
    await _conferir();
  }

  Widget _item(bool ok, String titulo, String texto, String acao,
      VoidCallback? aoTocar) {
    final cores = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(ok ? Icons.check_circle : Icons.radio_button_unchecked,
          size: 32, color: ok ? cores.primary : cores.outline),
      title: Text(titulo),
      subtitle: ok ? null : Text(texto),
      trailing: ok
          ? null
          : FilledButton.tonal(onPressed: aoTocar, child: Text(acao)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final permitido = _s == 'ok' || _s == 'desligado';
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Antes de correr com GPS',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 12),
            _item(
                permitido,
                'Permissão de localização',
                _bloqueada
                    ? 'Nos ajustes, abra Permissões, Localização e marque a '
                        'localização exata.'
                    : _s == 'aproximada'
                        ? 'Você liberou só a aproximada. Para medir a corrida '
                            'precisa ser a exata.'
                        : 'Escolha "Durante o uso do app" e "Exata".',
                _bloqueada ? 'Ajustes' : 'Permitir',
                _permitir),
            _item(
                _s == 'ok',
                'GPS do celular ligado',
                permitido
                    ? 'Ligue a localização e volte para cá.'
                    : 'Confiro depois da permissão.',
                'Ligar',
                permitido ? Nativo.ajustesGps : null),
            const SizedBox(height: 16),
            FilledButton(
                onPressed:
                    _s == 'ok' ? () => Navigator.of(context).pop(true) : null,
                child: const Text('Continuar')),
            TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Correr sem GPS')),
          ],
        ),
      ),
    );
  }
}
