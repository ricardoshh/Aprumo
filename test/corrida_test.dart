import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:aprumo/corrida.dart';
import 'package:aprumo/modelos.dart';
import 'package:aprumo/motor.dart';

final hoje = DateTime(2027, 1, 15);

Motor criar(
        {double folego = 15, Set<String> restr = const {}, bool alerta = false}) =>
    Motor(Dados(
      perfil: Perfil(
        nome: 'Teste',
        nascimento: '1995-03-10',
        alturaCm: 180,
        equipamentos: {'rua'},
        restricoes: {...restr},
        alertaMedico: alerta,
        plano: {2: {TipoTreino.corrida}},
        minutos: 45,
        criadoEm: '2027-01-01',
      ),
      pesos: [const Peso('2027-01-01', 75)],
    ))
      ..d.capacidades['corrida'] = Capacidade(folego);

Sessao corrida(String dia, double km, List<int> parciais) => Sessao(
    dia: dia,
    tipo: TipoTreino.corrida,
    titulo: 'Corrida contínua',
    minutos: 30,
    pontos: 10,
    esforco: 6,
    razao: 1,
    km: km,
    dores: const [],
    itens: const [],
    parciais: parciais);

void main() {
  test('fala do quilômetro', () {
    expect(tempoFalado(370), '6 minutos e 10 segundos');
    expect(tempoFalado(61), '1 minuto e 1 segundo');
    expect(tempoFalado(360), '6 minutos');
    expect(falaKm([370]), '1 quilômetro. Feito em 6 minutos e 10 segundos.');
    expect(
        falaKm([370, 350]),
        '2 quilômetros. O último em 5 minutos e 50 segundos. '
        '20 segundos mais rápido que o anterior.');
    expect(falaKm([350, 420]), endsWith('1 minuto e 10 segundos mais lento que o anterior.'));
    expect(falaKm([360, 361]), endsWith('Mesmo ritmo do anterior.'));
    expect(falaKm([360, 380], total: 2.46),
        startsWith('2,5 quilômetros no total. O último em 6 minutos e 20 segundos.'));
  });

  test('marcas de quilômetro no percurso', () {
    // 0,001 grau de latitude = 111,19 m; 30 trechos = 3336 m.
    final p = [for (var i = 0; i <= 30; i++) (-3.0 + i * 0.001, -60.0)];
    expect(metrosEntre(p[0], p[1]), closeTo(111.19, 0.05));
    // Completa 1000 m no trecho 9 (1000,8), 2000 no 18 e 3000 no 27.
    expect(marcasKm(p), [9, 18, 27]);
    expect(marcasKm(lerPontos('')), isEmpty);
    expect(lerPontos('-3.1,-60.0;x;-3.2,-60.1').length, 2);
  });

  test('quanto corre hoje: fôlego pelo ritmo', () {
    final m = criar(); // 15 min a 7:30 = 2 km
    expect(m.ritmoMedido(hoje), isNull);
    expect(m.kmHoje(hoje), closeTo(2, 1e-9));
    m.d.sessoes.addAll([
      corrida('2026-11-01', 3, [900, 900]), // mais de 6 semanas: não conta
      corrida('2027-01-10', 3.2, [360, 300, 420]),
    ]);
    expect(m.ritmoMedido(hoje), 360);
    expect(m.kmHoje(hoje), closeTo(2.5, 1e-9)); // 900 s / 360
    expect(m.maiorCorrida!.km, 3.2);
  });

  test('previsão sobe 10% ou 250 m e alivia na quarta semana', () {
    final l = criar().previsao(hoje, 3); // começa em 2 km
    // 2,25  2,50  2,75  leve 2,0625  3,0
    expect(l.length, 5);
    expect([for (final s in l) s.leve], [false, false, false, true, false]);
    for (final (i, v) in [2.25, 2.5, 2.75, 2.0625, 3.0].indexed) {
      expect(l[i].km, closeTo(v, 1e-9));
    }
    // De 5 km em diante vale 10%: 5,5 e não 5,25.
    expect(criar(folego: 37.5).previsao(hoje, 10).first.km, closeTo(5.5, 1e-9));
    expect(criar(folego: 40).previsao(hoje, 5), isEmpty);
  });

  test('região a poupar vai na metade e sinal de alerta não prevê', () {
    final l = criar(restr: {'joelho'}).previsao(hoje, 3);
    expect(l.first.km, closeTo(2.125, 1e-9));
    expect(l.length, greaterThan(5));
    expect(criar(alerta: true).previsao(hoje, 3), isEmpty);
  });

  test('meta e aviso sobrevivem ao JSON e faltam sem erro', () {
    final p = criar().p
      ..metaKm = 5
      ..avisoKm = false;
    final j = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;
    final v = Perfil.fromJson(j);
    expect([v.metaKm, v.avisoKm], [5, false]);
    final antigo = Perfil.fromJson(j
      ..remove('metaKm')
      ..remove('avKm'));
    expect([antigo.metaKm, antigo.avisoKm], [0, true]);
  });

  final terca = DateTime(2027, 1, 12); // único dia de corrida do plano

  Resultado correr(Motor m, DateTime dia, {int esforco = 6, double parte = 1}) {
    final t = m.montar(TipoTreino.corrida, dia);
    return m.registrar(
        treino: t,
        feitos: [for (final s in t.passos) (s.alvo * parte).round()],
        minutos: t.minutos,
        esforco: esforco,
        dores: const [],
        agora: dia);
  }

  List<int> segundos(Treino t) => [for (final s in t.passos) s.segundos];

  test('sem meta, ou com o ajuste desligado, a corrida é a de sempre', () {
    // 15 min: blocos de 9 min com 3 de caminhada, 2 cabem em 45 min.
    final t = criar().montar(TipoTreino.corrida, terca);
    expect(t.titulo, 'Corrida com caminhada');
    expect(segundos(t), [300, 540, 180, 540, 300]);
    for (final f in [3.0, 15.0, 30.0]) {
      for (var feitas = 0; feitas < 3; feitas++) {
        Motor novo() => criar(folego: f)
          ..d.sessoes.addAll([
            for (var i = 0; i < feitas; i++) corrida('2027-01-0${i + 5}', 0, []),
          ]);
        final sem = novo();
        final desligado = novo()
          ..p.metaKm = 10
          ..p.ajustaCorrida = false;
        expect(
            jsonEncode(desligado.montar(TipoTreino.corrida, terca).toJson()),
            jsonEncode(sem.montar(TipoTreino.corrida, terca).toJson()));
        correr(sem, terca);
        correr(desligado, terca);
        expect(desligado.d.capacidades['corrida']!.valor,
            sem.d.capacidades['corrida']!.valor);
      }
    }
    // 30 min com 2 corridas feitas: a longa, 30 x 1,05 = 31,5 -> 32.
    final longa = criar(folego: 30)
      ..d.sessoes.addAll([
        corrida('2027-01-05', 0, []),
        corrida('2027-01-06', 0, []),
      ]);
    expect(longa.montar(TipoTreino.corrida, terca).titulo, 'Corrida longa');
  });

  test('o longo fica na última corrida da semana', () {
    final m = criar()
      ..p.metaKm = 5
      ..p.metaDesde = '2027-01-11';
    m.p.plano[6] = {TipoTreino.corrida};
    expect(m.montar(TipoTreino.corrida, terca).titulo, 'Corrida com caminhada');
    final t = m.montar(TipoTreino.corrida, DateTime(2027, 1, 16));
    // 2 km + 250 m; 2,25 x 450 = 1012 s, em passos de 30 s para baixo.
    expect(t.titulo, 'Longo da semana: 2,25 km');
    expect(t.resumo, 'Rumo aos 5 km');
    expect(segundos(t), [300, 990, 300]);
  });

  test('longo feito vira o novo ponto de partida, sem repetir na semana', () {
    final m = criar()
      ..p.metaKm = 5
      ..p.metaDesde = '2027-01-11';
    correr(m, terca);
    expect(m.d.capacidades['corrida']!.valor, closeTo(16.5, 1e-9));
    expect(m.longoFeito(hoje)!.titulo, 'Longo da semana: 2,25 km');
    expect(m.longoHoje(hoje), isFalse);
    // Semana seguinte: 16,5 min = 2,2 km, mais 250 m.
    final outra = DateTime(2027, 1, 19);
    expect(m.semanaDaMeta(outra), 2);
    expect(m.alvoDoLongo(outra), closeTo(2.45, 1e-9));
  });

  test('longo no limite do esforço não acelera o plano', () {
    final m = criar()..p.metaKm = 5;
    correr(m, terca, esforco: 10);
    expect(m.d.capacidades['corrida']!.valor, lessThan(15));
    expect(m.p.metaDesde, '2027-01-12');
  });

  test('quarta semana alivia', () {
    final m = criar()
      ..p.metaKm = 5
      ..p.metaDesde = '2026-12-23';
    expect(m.semanaDaMeta(terca), 4);
    expect(m.alvoDoLongo(terca), closeTo(1.5, 1e-9));
    expect(m.montar(TipoTreino.corrida, terca).resumo, startsWith('Semana mais leve'));
  });

  test('depois de uma pausa recua, e a volta não salta', () {
    final m = criar()
      ..p.metaKm = 5
      ..p.metaDesde = '2027-01-11'
      ..d.sessoes.add(corrida('2026-12-15', 0, []));
    // 28 dias: 3 semanas perdidas, 24% a menos. 2 km viram 1,52.
    expect(m.fatorPausa(terca), closeTo(0.76, 1e-9));
    expect(m.alvoDoLongo(terca), closeTo(1.77, 1e-9));
    correr(m, terca);
    final outra = DateTime(2027, 1, 19);
    expect(m.kmHoje(outra), lessThanOrEqualTo(1.78));
    expect(m.alvoDoLongo(outra), lessThanOrEqualTo(2.03));
  });

  test('longo respeita noite ruim, tempo, dor e sinal de alerta', () {
    Motor comMeta({double folego = 15, bool alerta = false}) =>
        criar(folego: folego, alerta: alerta)
          ..p.metaKm = 10
          ..p.metaDesde = '2027-01-11';
    final cansado = comMeta()..d.diario['2027-01-12'] = Diario(sono: 1);
    final c = cansado.montar(TipoTreino.corrida, terca);
    expect(c.leve, isTrue);
    expect(c.passos[1].segundos, 690); // 2,25 x 0,7 x 450 = 708
    expect(c.resumo, 'Mais curto hoje, para recuperar');
    // 45 min de treino deixam 35 correndo: 4,67 km a 7:30.
    final curto = comMeta(folego: 40).montar(TipoTreino.corrida, terca);
    expect(curto.titulo, 'Longo da semana: 4,67 km');
    expect(curto.resumo, 'Cortado para caber nos seus 45 minutos');
    expect(curto.passos[1].segundos, 2100);
    final dor = comMeta()..p.dores['joelho'] = '2027-01-15';
    expect(dor.montar(TipoTreino.corrida, terca).titulo, 'Caminhada');
    expect(comMeta(alerta: true).montar(TipoTreino.corrida, terca).titulo,
        'Caminhada');
  });

  test('iniciante sobe no máximo 30% e completa com blocos', () {
    final m = criar(folego: 5)
      ..p.metaKm = 3
      ..p.metaDesde = '2027-01-11';
    // 5 min = 0,667 km; mais 30% = 0,867 km = 390 s.
    final t = m.montar(TipoTreino.corrida, terca);
    expect(t.passos[1].segundos, inInclusiveRange(360, 390));
    expect(t.passos.where((s) => s.tipo == TipoPasso.correr).length, 4);
  });

  test('meta alcançada comemora uma vez e mantém', () {
    final m = criar(folego: 21)
      ..p.metaKm = 3
      ..p.metaDesde = '2027-01-11';
    // 2,8 km hoje; o longo é a meta: 3 km = 1350 s = 22,5 min.
    final r = correr(m, terca);
    expect(r.novidades.any((s) => s.startsWith('Meta alcançada!')), isTrue);
    expect(m.p.metaFeita, isTrue);
    final outra = DateTime(2027, 1, 19);
    expect(m.alvoDoLongo(outra), 3);
    final r2 = correr(m, outra);
    expect(r2.novidades.any((s) => s.startsWith('Meta alcançada!')), isFalse);
    expect([proximaMeta(3), proximaMeta(7), proximaMeta(42.2)], [5, 10, null]);
  });
}
