import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:aprumo/catalogo.dart';
import 'package:aprumo/foco.dart';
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

  test('trocar exercício muda só as séries que faltam', () {
    final m = criar();
    final t = m.montar(TipoTreino.calistenia, dia1);
    final series = [
      for (final (i, p) in t.passos.indexed)
        if (p.exercicioId == 'flexao') i,
    ];
    expect(series.length >= 2, isTrue);
    final l = m.alternativas('flexao', t, dia1);
    expect(l, isNotEmpty);
    expect(l.every((e) => e.familia == Familia.empurrar && !e.carga), isTrue);
    final n = m.trocar(t, series[1], l.first, dia1);
    expect(n.passos.length, t.passos.length);
    expect(n.passos[series[0]].exercicioId, 'flexao');
    for (final i in series.skip(1)) {
      expect(n.passos[i].exercicioId, l.first.id);
      expect(n.passos[i].alvo > 0, isTrue);
    }
    expect(
        n.passos
            .skip(series[1])
            .any((p) => p.detalhe.contains('Flexão completa')),
        isFalse);
    // Registrar com os dois exercícios não quebra.
    m.registrar(
        treino: n,
        feitos: [for (final p in n.passos) p.alvo],
        minutos: 30,
        esforco: 7,
        dores: const [],
        agora: dia1);
    expect(m.d.sessoes.single.itens.map((e) => e.exercicioId),
        containsAll(['flexao', l.first.id]));
  });

  test('treino em andamento volta igual', () {
    final m = criar();
    final t = m.montar(TipoTreino.academia, dia1);
    final a = Andamento(
        dia: chaveDia(dia1),
        treino: t,
        feitos: [for (final p in t.passos) p.alvo],
        cargas: [for (final p in t.passos) p.kg + 2.5],
        passo: 3,
        segundos: 400,
        gps: true,
        percurso: const Percurso(km: 1.2, parciais: [380], pontos: '1,2;3,4'));
    final texto = jsonEncode(a.toJson());
    final b = Andamento.fromJson(
        Map<String, dynamic>.from(jsonDecode(texto) as Map));
    expect(jsonEncode(b.toJson()), texto);
    final soma = b.percurso
        .mais(const Percurso(km: 0.8, parciais: [390], pontos: '5,6'));
    expect([soma.km, soma.parciais, soma.pontos],
        [2.0, [380, 390], '1,2;3,4;5,6']);
  });

  void pesa(Motor m, double kg) =>
      m.d.pesos.add(Peso(chaveDia(dia1), kg));

  test('meta de água pelo peso, altura e treino', () {
    final domingo = maisDias(dia1, 6);
    final m = criar(); // 1,80 m: o IMC 25 fica em 81 kg
    pesa(m, 70);
    expect(m.metaAgua(domingo), 2450);
    expect(m.metaAgua(dia1), 2950); // dia de treino
    pesa(m, 85); // conta 81 + 4/4 = 82 kg: 2870
    expect(m.metaAgua(domingo), 2850);
    expect(m.metaAgua(dia1), 3350);
    pesa(m, 40);
    expect(m.metaAgua(domingo), 1500); // piso
    m.p.metaAgua = 2000;
    expect(m.metaAgua(dia1), 2000);
    // Com alerta de saúde, dia de treino não aumenta a água.
    expect(criar(alerta: true).metaAgua(dia1), 2850);
  });

  test('copos da versão antiga viram 250 ml cada', () {
    final d = Diario.fromJson({'s': 3, 'c': 5});
    expect([d.sono, d.agua, d.goles.length], [3, 1250, 5]);
    d.goles.add(300); // a lista aceita novos registros
    final v = Diario.fromJson(Map<String, dynamic>.from(
        jsonDecode(jsonEncode(d.toJson())) as Map));
    expect(v.agua, 1550);
  });

  test('dados da versão 0.3 abrem sem os campos novos', () {
    final m = criar();
    fazer(m, TipoTreino.calistenia, dia1);
    final j = jsonDecode(jsonEncode(m.d.toJson())) as Map;
    final p = j['perfil'] as Map;
    for (final k in [
      'agua', 'voz', 'rvoz', 'bmus', 'cont', 'fem', 'pele', 'cabelo', //
      'trava',
    ]) {
      expect(p.containsKey(k), isTrue, reason: k);
      p.remove(k);
    }
    p['copos'] = 10;
    final f = j['fin'] as Map;
    for (final k in ['limites', 'objetivos', 'categorias']) {
      expect(f.containsKey(k), isTrue, reason: k);
      f.remove(k);
    }
    j['diario'] = {
      '2027-01-04': {'s': 1, 'c': 2},
    };
    final d = Dados.fromJson(Map<String, dynamic>.from(j));
    expect(d.sessoes.length, 1);
    expect(d.diario['2027-01-04']!.agua, 500);
    final q = d.perfil!;
    expect([q.metaAgua, q.voz, q.baixarMusica, q.contagem, q.feminino, q.trava],
        [0, true, true, 5, false, false]);
    expect(Motor(d).dormiuMal(dia1), isTrue);
  });

  test('noite curta conta como ruim, mesmo sem dizer', () {
    final m = criar();
    void noite(int sono, int min) =>
        m.d.diario[chaveDia(dia1)] = Diario(sono: sono, sonoMin: min);
    expect(m.dormiuMal(dia1), isFalse);
    noite(3, 270);
    expect(m.dormiuMal(dia1), isTrue);
    expect(m.energia(dia1), -1);
    noite(3, 300);
    expect(m.dormiuMal(dia1), isFalse);
    noite(3, 0);
    expect(m.dormiuMal(dia1), isFalse);
    noite(1, 480);
    expect(m.dormiuMal(dia1), isTrue);
  });

  test('motivo que se repete nas noites ruins vira conselho', () {
    final m = criar();
    void noite(int atras, int sono, String motivo) =>
        m.d.diario[chaveDia(maisDias(dia1, -atras))] =
            Diario(sono: sono, motivos: [motivo]);
    noite(0, 1, 'Celular na cama');
    noite(1, 3, 'Dormi cedo');
    noite(2, 3, 'Dormi cedo');
    expect(m.motivoDoSono(dia1), isNull);
    noite(14, 1, 'Celular na cama'); // fora dos 14 dias
    expect(m.motivoDoSono(dia1), isNull);
    noite(5, 1, 'Celular na cama');
    expect(m.motivoDoSono(dia1), 'Celular na cama');
    expect(m.sugestoes(dia1), contains(dicasSono['Celular na cama']));
  });

  Sessao sessao(DateTime dia, {int minutos = 30, double razao = 1}) => Sessao(
      dia: chaveDia(dia),
      tipo: TipoTreino.calistenia,
      titulo: 'Calistenia',
      minutos: minutos,
      pontos: 0,
      esforco: 7,
      razao: razao,
      km: 0,
      dores: const [],
      itens: const []);

  test('foco: só dá nota com dias suficientes', () {
    final m = criar();
    var f = m.foco(dia1);
    expect(f.nota, isNull);
    expect(f.partes, isEmpty);
    expect(f.titulo, 'Conhecendo você');
    expect(m.motivacao(dia1), contains('primeiro treino'));

    m.d.sessoes.add(sessao(dia1));
    f = m.foco(maisDias(dia1, 1)); // hoje ainda não conta como falta
    expect(f.nota, isNull);
    expect(f.partes.map((x) => x.nome), ['Constância', 'Treino completo']);
    expect(f.partes.first.valor, 1);
  });

  test('foco: nota com os pesos de cada parte', () {
    final m = criar(); // segunda a sábado
    final domingo = maisDias(dia1, 6);
    m.p.metaAgua = 2000;
    for (var i = 0; i < 3; i++) {
      m.d.sessoes.add(sessao(maisDias(dia1, i), razao: 0.8));
    }
    // (3/6 * 50 + 0,8 * 20) / 70
    expect(m.foco(domingo).nota, 59);
    for (var i = 0; i < 3; i++) {
      m.d.diario[chaveDia(maisDias(dia1, i))] =
          Diario(sono: i + 1, goles: [1000]);
    }
    // 25 + 16 + meia nota de sono (7,5) + meia de água (7,5)
    final f = m.foco(domingo);
    expect(f.nota, 56);
    expect(f.partes.length, 4);
    expect(f.titulo, 'Pegando o ritmo');
  });

  test('minutos por semana, de segunda a domingo', () {
    final m = criar();
    m.d.sessoes.addAll([
      sessao(DateTime(2026, 12, 20), minutos: 99), // antes do período
      sessao(DateTime(2027, 1, 3), minutos: 40), // domingo
      sessao(dia1, minutos: 30),
      sessao(DateTime(2027, 1, 10), minutos: 5), // domingo seguinte
    ]);
    expect(m.minutosPorSemana(DateTime(2027, 1, 10), 2), [
      (DateTime(2026, 12, 28), 40),
      (dia1, 35),
    ]);
  });

  test('avisos: valores de partida em dados antigos, e salvos depois', () {
    final m = criar();
    final j = m.p.toJson();
    const novos = ['agAv', 'agDe', 'agAte', 'agCada', 'resSem', 'pediu'];
    for (final k in novos) {
      expect(j.containsKey(k), isTrue, reason: k);
      j.remove(k);
    }
    List<Object> ler(Perfil p) => [
          p.aguaAviso, p.aguaDe, p.aguaAte, p.aguaCada, p.resumoSemana, //
          p.pediuAviso,
        ];
    Perfil volta(Map<String, dynamic> x) => Perfil.fromJson(
        Map<String, dynamic>.from(jsonDecode(jsonEncode(x)) as Map));
    final p = volta(j);
    expect(ler(p), [false, 480, 1320, 120, true, false]);
    p
      ..aguaAviso = true
      ..aguaDe = 360
      ..aguaAte = 1380
      ..aguaCada = 90
      ..resumoSemana = false
      ..pediuAviso = true;
    expect(ler(volta(p.toJson())), [true, 360, 1380, 90, false, true]);
  });
}
