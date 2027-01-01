import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:aprumo/catalogo.dart';
import 'package:aprumo/modelos.dart';
import 'package:aprumo/motor.dart';
import 'package:aprumo/poses.dart';

final dia1 = DateTime(2027, 1, 4); // segunda-feira

Motor criar({
  Set<String> equip = const {'rua', 'barra'},
  Set<String> restr = const {},
  bool alerta = false,
  Map<int, Set<TipoTreino>>? plano,
  int minutos = 45,
  Avaliacao? teste,
}) {
  final d = Dados(
    perfil: Perfil(
      nome: 'Teste',
      nascimento: '1995-03-10',
      alturaCm: 180,
      equipamentos: {...equip},
      restricoes: {...restr},
      alertaMedico: alerta,
      plano: plano ??
          {
            for (var i = 1; i <= 6; i++)
              i: {i.isOdd ? TipoTreino.calistenia : TipoTreino.corrida},
          },
      minutos: minutos,
      criadoEm: chaveDia(dia1),
    ),
    pesos: [Peso(chaveDia(dia1), 85)],
  );
  final m = Motor(d);
  m.aplicarAvaliacao(teste ??
      Avaliacao(
          dia: chaveDia(dia1),
          corridaMin: 5,
          flexoes: 12,
          barras: 2,
          agachamentos: 25,
          pranchaSeg: 40));
  return m;
}

Resultado fazer(Motor m, TipoTreino tipo, DateTime dia,
    {double fracao = 1, int esforco = 7, List<String> dores = const []}) {
  final t = m.montar(tipo, dia);
  return m.registrar(
    treino: t,
    feitos: [for (final p in t.passos) (p.alvo * fracao).round()],
    minutos: t.minutos,
    esforco: esforco,
    dores: dores,
    agora: dia,
  );
}

void main() {
  test('catálogo: níveis em ordem, ids únicos, início abaixo do teto', () {
    expect(catalogo.map((e) => e.id).toSet().length, catalogo.length);
    for (final f in Familia.values) {
      final n = catalogo
          .where((e) => e.familia == f && !e.variante && !e.carga)
          .map((e) => e.nivel)
          .toList();
      for (var i = 1; i < n.length; i++) {
        expect(n[i] > n[i - 1], isTrue, reason: '$f');
      }
    }
    for (final e in catalogo) {
      expect(e.inicio < e.teto, isTrue, reason: e.id);
      expect(e.passos.length, 3, reason: e.id);
      expect(posesBrutas.containsKey(e.anim), isTrue, reason: e.anim);
    }
  });

  test('alterna calistenia e corrida, e domingo descansa', () {
    final m = criar();
    expect(m.tiposDoDia(dia1), [TipoTreino.calistenia]);
    expect(m.tiposDoDia(maisDias(dia1, 1)), [TipoTreino.corrida]);
    expect(m.tiposDoDia(maisDias(dia1, 6)), isEmpty);
  });

  test('todo treino cabe perto do tempo escolhido', () {
    for (final min in [20, 30, 45, 60]) {
      for (final c in [0, 3, 12, 25, 60]) {
        final m = criar(
            minutos: min,
            teste: Avaliacao(
                dia: chaveDia(dia1),
                corridaMin: c,
                flexoes: 15,
                agachamentos: 30,
                pranchaSeg: 40));
        for (final tipo in TipoTreino.values) {
          final t = m.montar(tipo, dia1);
          expect(t.passos, isNotEmpty);
          expect(t.minutos <= min + 12, isTrue,
              reason: '$tipo $min min, corrida $c: ${t.minutos}');
        }
      }
    }
  });

  test('cumprir sobe a carga, falhar desce', () {
    final m = criar();
    final antes = m.d.capacidades['flexao']!.valor;
    fazer(m, TipoTreino.calistenia, dia1, esforco: 7);
    final depois = m.d.capacidades['flexao']!.valor;
    expect(depois > antes, isTrue);
    fazer(m, TipoTreino.calistenia, maisDias(dia1, 2),
        fracao: 0.6, esforco: 9);
    expect(m.d.capacidades['flexao']!.valor < depois, isTrue);
  });

  test('corrida nunca sobe mais de 6% por treino', () {
    final m = criar();
    var antes = m.d.capacidades['corrida']!.valor;
    for (var i = 0; i < 30; i++) {
      fazer(m, TipoTreino.corrida, maisDias(dia1, i * 2), esforco: 5);
      final agora = m.d.capacidades['corrida']!.valor;
      expect(agora <= antes * 1.0601, isTrue);
      antes = agora;
    }
    expect(antes > 15, isTrue, reason: 'progrediu só até $antes');
  });

  test('constância avança na escada de exercícios', () {
    final m = criar();
    final novidades = <String>[];
    for (var i = 0; i < 40; i++) {
      novidades.addAll(
          fazer(m, TipoTreino.calistenia, maisDias(dia1, i * 2), esforco: 7)
              .novidades);
    }
    expect(novidades.any((n) => n.startsWith('Você avançou')), isTrue);
    expect(exercicio(m.d.atual['empurrar'])!.nivel > 4, isTrue);
  });

  test('dor no joelho tira corrida e impacto por 7 dias, e depois volta', () {
    final m = criar();
    fazer(m, TipoTreino.corrida, dia1, dores: ['joelho']);
    final durante = maisDias(dia1, 3);
    expect(m.montar(TipoTreino.corrida, durante).chave, 'caminhada');
    expect(m.atualDe(Familia.pernas, durante)!.id, 'agachamento_cadeira');
    fazer(m, TipoTreino.calistenia, durante);
    final depois = maisDias(dia1, 9);
    expect(m.montar(TipoTreino.corrida, depois).chave, 'corrida');
    expect(m.atualDe(Familia.pernas, depois)!.id, 'agachamento');
  });

  test('alerta de saúde só libera treino leve', () {
    final m = criar(alerta: true);
    expect(m.montar(TipoTreino.corrida, dia1).chave, 'caminhada');
    final t = m.montar(TipoTreino.calistenia, dia1);
    for (final p in t.passos.where((p) => p.exercicioId != null)) {
      expect(exercicio(p.exercicioId)!.nivel <= 2, isTrue);
    }
  });

  test('todas as restrições juntas ainda geram treino', () {
    final m = criar(equip: {}, restr: nomesRegiao.keys.toSet());
    for (final tipo in TipoTreino.values) {
      expect(m.montar(tipo, dia1).passos, isNotEmpty);
    }
  });

  test('três treinos no limite aliviam o próximo', () {
    final m = criar();
    for (var i = 0; i < 3; i++) {
      fazer(m, TipoTreino.calistenia, maisDias(dia1, i * 2), esforco: 10);
    }
    expect(m.precisaAliviar(maisDias(dia1, 5)), isTrue);
  });

  test('sequência ignora descanso e quebra com falta', () {
    final m = criar();
    for (var i = 0; i < 6; i++) {
      fazer(m, m.tiposDoDia(maisDias(dia1, i)).first, maisDias(dia1, i));
    }
    expect(m.sequencia(maisDias(dia1, 7)), 6); // segunda, ainda não treinou
    expect(m.sequencia(maisDias(dia1, 8)), 0); // faltou na segunda
  });

  test('segundo treino no mesmo dia vale metade', () {
    final m = criar();
    fazer(m, TipoTreino.recuperacao, dia1);
    fazer(m, TipoTreino.recuperacao, dia1);
    expect(m.d.sessoes[1].pontos * 2 <= m.d.sessoes[0].pontos, isTrue);
  });

  test('refazer o teste não rebaixa quem já evoluiu', () {
    final m = criar();
    m.d.atual['empurrar'] = 'flexao_diamante';
    m.aplicarAvaliacao(
        Avaliacao(dia: chaveDia(dia1), flexoes: 40, agachamentos: 20));
    expect(m.d.atual['empurrar'], 'flexao_diamante');
  });

  test('salvar e abrir preserva tudo', () {
    final m = criar();
    fazer(m, TipoTreino.calistenia, dia1, dores: ['ombro']);
    final texto = jsonEncode(m.d.toJson());
    final volta = Dados.fromJson(
        Map<String, dynamic>.from(jsonDecode(texto) as Map));
    expect(jsonEncode(volta.toJson()), texto);
  });

  test('calistenia e corrida no mesmo dia valem cheio as duas', () {
    final m = criar(plano: {
      1: {TipoTreino.corrida, TipoTreino.calistenia},
    });
    expect(m.tiposDoDia(dia1), [TipoTreino.calistenia, TipoTreino.corrida]);
    final a = fazer(m, TipoTreino.calistenia, dia1);
    final b = fazer(m, TipoTreino.corrida, dia1);
    expect(a.bonus, 0);
    expect(b.pontos > 60, isTrue);
    expect(b.bonus, Motor.bonusSemana); // semana completa
    expect(fazer(m, TipoTreino.corrida, dia1).bonus, 0);
  });

  test('os exercícios variam de um treino para o outro', () {
    final m = criar();
    final vistos = <String>{};
    Set<String>? antes;
    for (var i = 0; i < 6; i++) {
      final t = m.montar(TipoTreino.calistenia, maisDias(dia1, i * 2));
      final ids = {
        for (final p in t.passos)
          if (p.tipo == TipoPasso.exercicio) p.exercicioId!,
      };
      expect(ids.length >= 5, isTrue);
      if (antes != null) expect(ids.difference(antes), isNotEmpty);
      antes = ids;
      vistos.addAll(ids);
      fazer(m, TipoTreino.calistenia, maisDias(dia1, i * 2), esforco: 9);
    }
    expect(vistos.length >= 12, isTrue, reason: '$vistos');
  });

  test('com 4 dias ou mais alterna parte de cima e pernas', () {
    final m = criar(plano: {
      for (var i = 1; i <= 5; i++) i: {TipoTreino.calistenia},
    });
    Set<Familia> familias(DateTime dia) => {
          for (final p in m.montar(TipoTreino.calistenia, dia).passos)
            if (p.tipo == TipoPasso.exercicio)
              exercicio(p.exercicioId)!.familia,
        };
    expect(familias(dia1).contains(Familia.pernas), isFalse);
    fazer(m, TipoTreino.calistenia, dia1);
    final b = familias(maisDias(dia1, 1));
    expect(b.contains(Familia.pernas), isTrue);
    expect(b.contains(Familia.empurrar), isFalse);
  });

  test('exercício tirado do plano não aparece', () {
    final m = criar();
    m.p.bloqueados.addAll(['flexao', 'agachamento']);
    for (var i = 0; i < 8; i++) {
      final dia = maisDias(dia1, i * 2);
      for (final p in m.montar(TipoTreino.calistenia, dia).passos) {
        expect(m.p.bloqueados.contains(p.exercicioId), isFalse);
      }
      fazer(m, TipoTreino.calistenia, dia);
    }
  });

  test('séries e descanso escolhidos são respeitados', () {
    final m = criar();
    m.p
      ..series = 5
      ..descanso = 30;
    final t = m.montar(TipoTreino.calistenia, dia1);
    expect(t.resumo.contains('5 séries'), isTrue);
    expect(
        t.passos
            .where((p) => p.tipo == TipoPasso.descanso)
            .every((p) => p.segundos == 30),
        isTrue);
  });

  test('toda animação usada nos treinos existe', () {
    final m = criar();
    for (final tipo in TipoTreino.values) {
      for (final p in m.montar(tipo, dia1).passos) {
        expect(posesBrutas.containsKey(p.anim), isTrue, reason: p.titulo);
      }
    }
  });

  test('data de nascimento e idade', () {
    expect(lerData('1/7/2001'), DateTime(2001, 7, 1));
    expect(lerData('01072001'), DateTime(2001, 7, 1));
    expect(lerData('31/2/2001'), isNull);
    expect(lerData('2001'), isNull);
    final a = Idade.entre(DateTime(2001, 7, 1), DateTime(2027, 1, 1));
    expect([a.anos, a.meses, a.dias], [25, 6, 0]);
    final b = Idade.entre(DateTime(2000, 1, 31), DateTime(2027, 3, 1));
    expect([b.anos, b.meses, b.dias], [27, 1, 1]);
    final c = Idade.entre(DateTime(2001, 7, 20), DateTime(2027, 1, 1));
    expect([c.anos, c.meses, c.dias], [25, 5, 12]);
  });

  test('perfil da primeira versão abre com o plano convertido', () {
    final j = criar().d.toJson();
    final p = Map<String, dynamic>.from(j['perfil'] as Map)
      ..remove('plano')
      ..remove('nasc')
      ..remove('tema')
      ..remove('bloq');
    p['dias'] = [1, 2, 4];
    p['ano'] = 1995;
    j['perfil'] = p;
    j.remove('semanas');
    final d = Dados.fromJson(j);
    expect(d.perfil!.plano[1], {TipoTreino.calistenia});
    expect(d.perfil!.plano[2], {TipoTreino.corrida});
    expect(d.perfil!.plano[4], {TipoTreino.calistenia});
    expect(d.perfil!.nascimento, isNull);
  });

  test('subir de nível entrega o prêmio', () {
    final m = criar();
    m.d.pontosExtras = 249;
    final r = fazer(m, TipoTreino.calistenia, dia1);
    expect(r.subiu, isTrue);
    expect(r.premios.single.id, 'faixa');
  });

  test('academia: divide por grupos, sobe repetições e depois carga', () {
    final m = criar(plano: {
      1: {TipoTreino.academia},
      3: {TipoTreino.academia},
      5: {TipoTreino.academia},
    });
    final focos = <String>{};
    for (var i = 0; i < 12; i++) {
      final dia = maisDias(dia1, i * 2);
      final t = m.montar(TipoTreino.academia, dia);
      focos.add(t.resumo.split('.').first);
      m.registrar(
        treino: t,
        feitos: [for (final p in t.passos) p.alvo],
        cargas: [for (final p in t.passos) p.kg == 0 ? 20.0 : p.kg],
        minutos: 45,
        esforco: 8,
        dores: const [],
        agora: dia,
      );
    }
    expect(focos, {'Peito, ombro e tríceps', 'Costas e bíceps', 'Pernas'});
    // 10, 11, 12 repetições e então +2,5 kg com 8.
    expect(m.d.cargas['supino'], 22.5);
    expect(m.d.capacidades['supino']!.valor, 9);
    expect(m.recordes().firstWhere((r) => r.id == 'supino').valor, 22.5);
  });

  test('dia leve: menos carga, sem mexer no que foi aprendido', () {
    final m = criar();
    m.d.diario[chaveDia(dia1)] = Diario(sono: 1);
    final leve = m.montar(TipoTreino.calistenia, dia1);
    final normal = m.montar(TipoTreino.calistenia, maisDias(dia1, 2));
    expect(leve.leve, isTrue);
    int total(Treino t) => t.passos
        .where((p) => p.tipo == TipoPasso.exercicio && !p.porTempo)
        .fold(0, (a, p) => a + p.reps);
    expect(total(leve) <= total(normal), isTrue);
    final antes = m.d.capacidades['flexao']!.valor;
    fazer(m, TipoTreino.calistenia, dia1, esforco: 3);
    expect(m.d.capacidades['flexao']!.valor, antes);
  });

  test('ajuste de 15 minutos encurta todos os treinos', () {
    final d = criar().d;
    final m = Motor(d, ajuste: Ajuste(chaveDia(dia1), 15, 0));
    for (final t in [TipoTreino.calistenia, TipoTreino.academia]) {
      expect(m.montar(t, dia1).minutos <= 20, isTrue,
          reason: '$t ${m.montar(t, dia1).minutos}');
    }
    expect(m.minutosDe(maisDias(dia1, 1)), 45);
  });

  test('recorde só aparece quando supera marca anterior', () {
    final m = criar();
    expect(fazer(m, TipoTreino.calistenia, dia1).recordes, isEmpty);
    fazer(m, TipoTreino.calistenia, maisDias(dia1, 2)); // dia das variações
    final r = fazer(m, TipoTreino.calistenia, maisDias(dia1, 4), fracao: 2);
    expect(r.recordes, isNotEmpty);
  });

  test('tarefas: repetição, atraso, pontos com limite e desfazer', () {
    final m = criar();
    Tarefa nova(String id, String? dia, [String rep = '']) {
      final t = Tarefa(id: id, titulo: id, dia: dia, repete: rep);
      m.d.tarefas.add(t);
      return t;
    }

    final k = chaveDia(dia1);
    final semanal = nova('s', k, 'semanal');
    expect(semanal.caiEm(maisDias(dia1, 7)), isTrue);
    expect(semanal.caiEm(maisDias(dia1, 8)), isFalse);
    final mensal = nova('m', '2027-01-31', 'mensal');
    expect(mensal.caiEm(DateTime(2027, 2, 28)), isTrue);
    expect(nova('a', '2027-01-02').atrasada(dia1), isTrue);
    final l = [for (var i = 0; i < 7; i++) nova('t$i', k)];
    for (final t in l) {
      m.alternarTarefa(t, dia1);
    }
    expect(m.d.pontosExtras, 50); // limite de 5 por dia
    m.alternarTarefa(l.first, dia1);
    expect(m.d.pontosExtras, 40);
    expect(l.first.concluida, isFalse);
  });
}
