import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'modelos.dart';
import 'motor.dart';
import 'nativo.dart';

/// Guarda tudo no aparelho e avisa as telas quando algo muda.
class Armazem extends ChangeNotifier {
  static const _chave = 'dados_v1';
  static const _chaveAndamento = 'treino_andamento';
  final SharedPreferences _prefs;
  Dados dados;

  Armazem._(this._prefs, this.dados);

  /// Mudança do treino só para hoje. Some ao fechar o app.
  Ajuste? ajuste;

  /// Onde ficou o último backup automático.
  String? localBackup;
  Timer? _espera;

  /// Treino interrompido, se houver.
  Andamento? andamento;

  /// Durante o treino o app não trava, mesmo com a tela apagada.
  bool emTreino = false;
  late final ValueNotifier<bool> travado =
      ValueNotifier(dados.perfil?.trava ?? false);

  Motor get motor => Motor(dados, ajuste: ajuste);
  Perfil? get perfil => dados.perfil;

  static Future<Armazem> abrir() async {
    final prefs = await SharedPreferences.getInstance();
    final texto = prefs.getString(_chave);
    var dados = Dados();
    if (texto != null) {
      try {
        dados = _ler(texto);
      } catch (_) {
        // Não apaga o que não conseguiu ler: guarda uma cópia.
        await prefs.setString('${_chave}_ilegivel', texto);
      }
    }
    final a = Armazem._(prefs, dados);
    final parado = prefs.getString(_chaveAndamento);
    if (parado != null) {
      try {
        a.andamento = Andamento.fromJson(
            Map<String, dynamic>.from(jsonDecode(parado) as Map));
      } catch (_) {
        await prefs.remove(_chaveAndamento);
      }
    }
    return a;
  }

  static Dados _ler(String texto) =>
      Dados.fromJson(Map<String, dynamic>.from(jsonDecode(texto) as Map));

  Future<void> salvar() async {
    notifyListeners();
    await _prefs.setString(_chave, jsonEncode(dados.toJson()));
    sincronizar();
  }

  /// Atualiza lembrete, widget e o arquivo de backup, sem repetir a cada toque.
  void sincronizar() {
    if (!Nativo.ligado || dados.perfil == null) return;
    _espera?.cancel();
    _espera = Timer(const Duration(seconds: 2), () async {
      await Nativo.sincronizar(motor);
      localBackup = await Nativo.backup(exportar());
    });
  }

  Future<void> guardarAndamento(Andamento a) async {
    andamento = a;
    await _prefs.setString(_chaveAndamento, jsonEncode(a.toJson()));
  }

  Future<void> limparAndamento() async {
    andamento = null;
    notifyListeners();
    await _prefs.remove(_chaveAndamento);
  }

  /// Traz a água anotada pelo aviso, com o app fechado.
  Future<void> receberAgua() async {
    if (dados.perfil == null) return;
    final l = await Nativo.aguaPendente();
    if (l.isEmpty) return;
    for (final (dia, ml) in l) {
      dados.diario.putIfAbsent(dia, Diario.new).goles.add(ml);
    }
    await salvar();
  }

  void ajustarHoje(Ajuste? a) {
    ajuste = a;
    notifyListeners();
  }

  Diario get diarioHoje =>
      dados.diario.putIfAbsent(chaveDia(DateTime.now()), Diario.new);

  String exportar() => jsonEncode(dados.toJson());

  /// Lança erro se o texto não for um backup válido; nesse caso nada muda.
  Future<void> importar(String texto) async {
    final novo = _ler(texto);
    if (novo.perfil == null) throw const FormatException('sem perfil');
    dados = novo;
    await salvar();
  }

  Future<void> criarPerfil(Perfil p, double peso, Avaliacao a) async {
    dados.perfil = p;
    dados.pesos.add(Peso(chaveDia(DateTime.now()), peso));
    dados.avaliacoes.add(a);
    motor.aplicarAvaliacao(a);
    await salvar();
  }

  /// Uma pesagem por dia; vale 10 pontos no máximo uma vez por semana.
  Future<void> pesar(double kg) async {
    final hoje = DateTime.now();
    if (motor.pesagemPendente(hoje)) dados.pontosExtras += 10;
    final k = chaveDia(hoje);
    dados.pesos.removeWhere((e) => e.dia == k);
    dados.pesos.add(Peso(k, kg));
    await salvar();
  }

  /// Refazer o teste vale 50 pontos no máximo a cada 28 dias.
  Future<void> reavaliar(Avaliacao a) async {
    if (motor.avaliacaoPendente(DateTime.now())) dados.pontosExtras += 50;
    dados.avaliacoes.removeWhere((e) => e.dia == a.dia);
    dados.avaliacoes.add(a);
    motor.aplicarAvaliacao(a);
    await salvar();
  }

  Future<Resultado> concluir({
    required Treino treino,
    required List<int> feitos,
    required int minutos,
    required int esforco,
    required List<String> dores,
    List<double> cargas = const [],
    Percurso percurso = const Percurso(),
  }) async {
    final n = motor.registrar(
      treino: treino,
      feitos: feitos,
      minutos: minutos,
      esforco: esforco,
      dores: dores,
      cargas: cargas,
      percurso: percurso,
      agora: DateTime.now(),
    );
    await salvar();
    return n;
  }
}
