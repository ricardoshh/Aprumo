import 'dart:convert';

import 'package:flutter/services.dart';

import 'avisos_fatura.dart';
import 'config.dart';
import 'estudos.dart';
import 'financas.dart';
import 'modelos.dart';
import 'motor.dart';
import 'semana.dart';
import 'widget_resumo.dart';

/// Situação do GPS durante a corrida.
class EstadoGps {
  final bool ativo;
  final double km;

  /// Erro em metros; negativo = ainda sem sinal.
  final double precisao;

  /// Segundos por quilômetro agora; 0 = parado ou sem dado.
  final double ritmoAtual;
  final Percurso percurso;

  /// O GPS do celular está ligado.
  final bool ligado;
  const EstadoGps(this.ativo, this.km, this.precisao, this.ritmoAtual,
      this.percurso, {this.ligado = true});

  bool get temSinal => precisao >= 0 && precisao <= 30;
}

/// Ponte com o Android. Desligada nos testes e fora do Android.
class Nativo {
  static bool ligado = false;
  static const _canal = MethodChannel('aprumo/nativo');

  static Future<T?> _chamar<T>(String m, [Map<String, dynamic>? a]) async {
    if (!ligado) return null;
    try {
      return await _canal.invokeMethod<T>(m, a);
    } catch (_) {
      return null;
    }
  }

  /// Anota os próximos 14 dias para o lembrete e o widget.
  static Future<void> sincronizar(Motor m) async {
    if (!ligado || m.d.perfil == null) return;
    final hoje = DateTime.now();
    final seq = m.sequencia(hoje);
    const nomes = {
      TipoTreino.calistenia: 'Calistenia',
      TipoTreino.academia: 'Academia',
      TipoTreino.corrida: 'Corrida',
      TipoTreino.recuperacao: 'Mobilidade',
    };
    final caixa = Caixa(m.d.financas, hoje);
    final vencer = caixa.aVencer(14);
    final estudos = Estudos(m.d.estudos, hoje);
    final agenda = <String, dynamic>{};
    for (var i = 0; i < 14; i++) {
      final dia = maisDias(hoje, i);
      final tipos = m.tiposDoDia(dia);
      final feitos = m.feitosEm(dia);
      final faltam = tipos.where((t) => !feitos.contains(t));
      final k = chaveDia(dia);
      agenda[k] = {
        'treino': (faltam.isEmpty ? tipos : faltam)
            .map((t) => nomes[t])
            .join(' e '),
        'feito': tipos.isNotEmpty && faltam.isEmpty,
        'tarefas': m.tarefasDo(dia).where((t) => !t.feitas.contains(k)).length +
            (i == 0 ? m.atrasadas(hoje).length : 0),
        'contas': vencer
            .where((x) => i == 0 ? x.dia.compareTo(k) <= 0 : x.dia == k)
            .length,
        // Destas, as que são fatura de cartão e têm aviso próprio.
        'faturas': vencer
            .where((x) =>
                x.origem == Origem.fatura &&
                (i == 0 ? x.dia.compareTo(k) <= 0 : x.dia == k))
            .length,
        'revisoes': estudos.vencidasEm(dia),
        'prova': estudos.avisoProva(dia),
        'sequencia': i <= 1 ? seq : 0,
        'agua': m.d.diario[k]?.agua ?? 0,
        'meta': m.metaAgua(dia),
      };
    }
    await foco(m.d.estudos);
    final semana = Semana(m, hoje);
    await _chamar<void>('sincronizar', {
      'aguaAviso': m.p.aguaAviso,
      'aguaDe': m.p.aguaDe,
      'aguaAte': m.p.aguaAte,
      'aguaCada': m.p.aguaCada,
      'resumoSemana': m.p.resumoSemana,
      'semanaAte': chaveDia(semana.fim),
      'semanaTexto': semana.frase,
      'agenda': jsonEncode(agenda),
      'avisoFatura': m.p.avisoFatura,
      'avisoFaturaMin': m.p.avisoFaturaMin,
      'faturas': jsonEncode(avisosFatura(m.d.financas, hoje,
              valores: !m.p.trava && !m.d.financas.ocultar)
          .map((k, v) => MapEntry(k, v.toJson()))),
      'dinheiro': jsonEncode(dinheiroWidget(m.p, m.d.financas, hoje)),
      'lembrete': m.p.lembrete,
      'minuto': m.p.lembreteMin,
      'repo': repositorioGitHub,
      'atualizar': m.p.atualizarSozinho,
    });
  }

  /// Marca, ou cancela, o aviso do fim de cada bloco do modo foco.
  static Future<void> foco(DadosEstudos d) {
    final agora = DateTime.now();
    final c = d.cronometro;
    return _chamar<void>('foco', {
      'inicio': c?.inicioBlocos(agora) ?? 0,
      'nome': Estudos(d, agora).materia(c?.materiaId)?.nome ?? '',
    });
  }

  /// Abre o pedido do Android para pôr o widget na tela inicial. False se o
  /// celular não permite.
  static Future<bool> fixarWidget() async =>
      await _chamar<bool>('fixarWidget') ?? false;

  /// Água anotada pelo aviso com o app fechado: [(dia, ml)].
  static Future<List<(String, int)>> aguaPendente() async {
    final t = await _chamar<String>('aguaPendente');
    if (t == null) return const [];
    return [
      for (final x in jsonDecode(t) as List)
        ((x as Map)['dia'] as String, (x['ml'] as num).toInt()),
    ];
  }

  static Future<bool> pedirNotificacao() async =>
      await _chamar<bool>('pedirNotificacao') ?? false;

  /// Devolve onde gravou, ou null se não conseguiu.
  static Future<String?> backup(String texto) =>
      _chamar<String>('backup', {'texto': texto});

  static Future<String?> abrirBackup() => _chamar<String>('abrirBackup');

  static Future<String?> pastaFotos() => _chamar<String>('pastaFotos');

  /// 'ok', 'falhou' ou 'sem' (o celular não tem senha configurada).
  static Future<String> autenticar() async =>
      await _chamar<String>('autenticar') ?? 'falhou';

  /// Esconde o conteúdo na lista de apps recentes (Android 13 em diante).
  static Future<void> esconderRecentes(bool v) =>
      _chamar<void>('esconderRecentes', {'ligado': v});

  /// Null tira a senha do backup.
  static Future<bool> senhaBackup(String? s) async =>
      await _chamar<bool>('senhaBackup', {'senha': s}) ?? false;
  static Future<bool> backupTemSenha() async =>
      await _chamar<bool>('backupTemSenha') ?? false;

  /// Null se a senha está errada.
  static Future<String?> decifrar(String texto, String senha) =>
      _chamar<String>('decifrar', {'texto': texto, 'senha': senha});

  /// O que abriu o app: 'gasto', 'tarefa', 'treino', 'agua', 'semana',
  /// 'financas' ou null.
  static Future<String?> destino() => _chamar<String>('destino');

  static Future<String?> versao() => _chamar<String>('versao');
  static Future<bool> podeInstalar() async =>
      await _chamar<bool>('podeInstalar') ?? false;
  static Future<void> liberarInstalacao() => _chamar<void>('liberarInstalacao');

  /// Versão nova, "" se já está na última, null se não conseguiu consultar.
  static Future<String?> procurarVersao() => _chamar<String>('procurarVersao');
  static Future<String?> atualizar() => _chamar<String>('atualizar');

  static Future<bool> gpsPermissao() async =>
      await _chamar<bool>('gpsPermissao') ?? false;

  /// 'ok', 'permissao', 'aproximada' ou 'desligado'.
  static Future<String> gpsSituacao() async =>
      await _chamar<String>('gpsSituacao') ?? 'permissao';
  static Future<void> gpsZerar() => _chamar<void>('gpsZerar');
  static Future<void> ajustesGps() => _chamar<void>('ajustesGps');
  static Future<void> ajustesApp() => _chamar<void>('ajustesApp');

  /// Abaixa a música de outros apps, sem parar.
  static Future<void> musica(bool baixar) =>
      _chamar<void>('musica', {'baixar': baixar});

  static Future<void> gpsIniciar() => _chamar<void>('gpsIniciar');
  static Future<void> gpsPausar(bool p) =>
      _chamar<void>('gpsPausar', {'pausado': p});
  static Future<EstadoGps?> gpsEstado() => _ler('gpsEstado');
  static Future<EstadoGps?> gpsParar() => _ler('gpsParar');

  static Future<EstadoGps?> _ler(String m) async {
    final r = await _chamar<Map<Object?, Object?>>(m);
    if (r == null) return null;
    final km = (r['metros'] as num).toDouble() / 1000;
    return EstadoGps(
      r['ativo'] as bool,
      km,
      (r['precisao'] as num).toDouble(),
      (r['ritmo'] as num).toDouble(),
      Percurso(
        km: km,
        parciais: [for (final x in r['parciais'] as List) (x as num).toInt()],
        pontos: r['pontos'] as String,
      ),
      ligado: r['ligado'] as bool? ?? true,
    );
  }
}
