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
}
