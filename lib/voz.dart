import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';

import 'modelos.dart';
import 'nativo.dart';

/// Voz do treino. Usa a do Google quando existe no celular e fala por cima da
/// música, que só abaixa o volume. Se algo falhar, o treino segue sem voz.
class Voz {
  final Perfil perfil;
  final _tts = FlutterTts();
  late final Future<void> _pronta = _preparar();
  int _vez = 0;
  Voz(this.perfil);

  Future<void> _preparar() async {
    try {
      const google = 'com.google.android.tts';
      final l = await _tts.getEngines;
      if (l is List && l.contains(google)) await _tts.setEngine(google);
    } catch (_) {}
    try {
      await _tts.setLanguage('pt-BR');
      await _tts.setSpeechRate(perfil.ritmoVoz);
      await _tts.awaitSpeakCompletion(true);
    } catch (_) {}
  }

  Future<void> falar(String s) async {
    final vez = ++_vez;
    try {
      await _pronta;
      if (vez != _vez) return;
      await _tts.stop();
      if (perfil.baixarMusica) await Nativo.musica(true);
      await _tts.speak(s).timeout(const Duration(seconds: 15));
    } catch (_) {}
    // Espera um pouco: se outra fala vier em seguida, a música não oscila.
    if (vez != _vez) return;
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (vez == _vez) await Nativo.musica(false);
  }

  Future<void> calar() async {
    _vez++;
    try {
      await _tts.stop();
    } catch (_) {}
    await Nativo.musica(false);
  }
}
