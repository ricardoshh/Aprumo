import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aprumo/armazem.dart';
import 'package:aprumo/estudos.dart';
import 'package:aprumo/modelos.dart';
import 'package:aprumo/telas/estudos.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Sexta-feira; a semana começa em 11/01.
final hoje = DateTime(2027, 1, 15);

RegistroEstudo reg(String mat, String dia, int min) =>
    RegistroEstudo(id: '$mat$dia', materiaId: mat, dia: dia, minutos: min);

DadosEstudos base() => DadosEstudos(materias: [
      Materia(id: 'p', nome: 'Português', metaMin: 180),
      Materia(id: 'r', nome: 'Redes', metaMin: 300),
    ], registros: [
      reg('p', '2027-01-10', 50), // domingo: semana anterior
      reg('p', '2027-01-11', 60),
      reg('r', '2027-01-13', 90),
      reg('r', '2027-01-14', 30),
    ]);

void main() {
  test('minutos da semana por matéria e nas últimas semanas', () {
    final x = Estudos(base(), hoje);
    expect(x.minutosSemana(x.segunda), 180);
    expect(x.minutosSemana(x.segunda, 'p'), 60);
    expect(x.minutosSemana(x.segunda, 'r'), 120);
    final s = x.semanas(3);
    expect([for (final e in s) e.$2], [0, 50, 180]);
    expect(s.last.$1, DateTime(2027, 1, 11));
  });

  test('sequência: hoje sem estudo não quebra, ontem sem estudo quebra', () {
    final d = base();
    expect(Estudos(d, hoje).sequencia, 2); // 13 e 14
    d.registros.add(reg('p', '2027-01-15', 10));
    expect(Estudos(d, hoje).sequencia, 3);
    expect(Estudos(d, DateTime(2027, 1, 17)).sequencia, 0);
  });

  test('revisão em 1, 7, 15 e 30 dias; esquecer recomeça', () {
    final a = Assunto.novo('a', 'p', 'Crase', DateTime(2027, 1, 1));
    expect(a.proxima, '2027-01-02');
    a.lembrei(DateTime(2027, 1, 2));
    expect(a.proxima, '2027-01-09');
    a.lembrei(DateTime(2027, 1, 9));
    expect(a.proxima, '2027-01-24');
    a.esqueci(DateTime(2027, 1, 24));
    expect((a.etapa, a.proxima), (0, '2027-01-25'));
    a.lembrei(DateTime(2027, 1, 25)); // 1/2
    a.lembrei(DateTime(2027, 2, 1)); // 16/2
    a.lembrei(DateTime(2027, 2, 16));
    expect(a.proxima, '2027-03-18');
    a.lembrei(DateTime(2027, 3, 18));
    expect(a.proxima, isNull);
  });

  test('sugestão: revisão vencida, depois meta, com peso para a prova', () {
    final d = base();
    // Português falta 120, Redes falta 180.
    expect(Estudos(d, hoje).sugestao!.materia!.id, 'r');
    // Prova de Português em 20 dias: 120 x 2 = 240.
    d.provas.add(
        Prova(id: 'x', nome: 'Final', dia: '2027-02-04', materiaId: 'p'));
    final s = Estudos(d, hoje).sugestao!;
    expect(s.materia!.id, 'p');
    expect(s.motivo, 'Faltam 2 h para a meta da semana. Prova em 20 dias.');
    d.assuntos.addAll([
      Assunto(id: '1', materiaId: 'r', nome: 'TCP', proxima: '2027-01-15'),
      Assunto(id: '2', materiaId: 'r', nome: 'DNS', proxima: '2027-01-12'),
      Assunto(id: '3', materiaId: 'r', nome: 'NAT', proxima: '2027-01-16'),
    ]);
    final x = Estudos(d, hoje);
    expect([for (final a in x.paraRevisar) a.nome], ['DNS', 'TCP']);
    expect(x.sugestao!.revisao!.nome, 'DNS');
  });

  test('prova na semana entra mesmo com a meta batida', () {
    final d = DadosEstudos(
        materias: [Materia(id: 'p', nome: 'Português', metaMin: 30)],
        registros: [reg('p', '2027-01-12', 45)]);
    expect(Estudos(d, hoje).sugestao, isNull);
    d.provas.add(Prova(id: 'x', nome: 'Final', dia: '2027-01-15'));
    final x = Estudos(d, hoje);
    expect(x.prioridade(d.materias.first), 90);
    expect(x.sugestao!.motivo, 'A prova é hoje.');
    expect(Estudos(d, DateTime(2027, 1, 16)).proximasProvas, isEmpty);
  });

  test('cronômetro conta com o app fechado e desconta pausas', () {
    final ini = DateTime(2027, 1, 15, 23, 30);
    var c = Cronometro.iniciar('p', ini);
    c.pausar(ini.add(const Duration(minutes: 20)));
    final volta = ini.add(const Duration(minutes: 50));
    c.continuar(volta);
    c = Cronometro.fromJson(
        jsonDecode(jsonEncode(c.toJson())) as Map<String, dynamic>);
    expect(c.estudado(volta.add(const Duration(minutes: 15))).inMinutes, 35);
    expect(c.dia, '2027-01-15');
  });

  test('foco 25/5: descanso não conta como estudo', () {
    final ini = DateTime(2027, 1, 15, 9);
    final c = Cronometro.iniciar('p', ini, pausas: true);
    DateTime em(int m) => ini.add(Duration(minutes: m));
    expect(c.fase(em(10)), (false, const Duration(minutes: 15)));
    expect(c.fase(em(27)), (true, const Duration(minutes: 3)));
    expect(c.estudado(em(27)).inMinutes, 25);
    expect(c.estudado(em(70)).inMinutes, 60); // 25 + 25 + 10
  });

  test('guarda tudo no JSON, e dados antigos abrem sem estudos', () {
    final d = Dados(estudos: base());
    d.estudos.provas.add(Prova(id: 'x', nome: 'Final', dia: '2027-02-04'));
    d.estudos.assuntos.add(Assunto.novo('a', 'p', 'Crase', hoje));
    d.estudos.cronometro = Cronometro.iniciar('r', hoje);
    final j = jsonDecode(jsonEncode(d.toJson())) as Map<String, dynamic>;
    final v = Dados.fromJson(j).estudos;
    expect(jsonEncode(v.toJson()), jsonEncode(d.estudos.toJson()));
    j.remove('estudos');
    expect(Dados.fromJson(j).estudos.materias, isEmpty);
  });

  test('apagar matéria leva tempo e assuntos, e solta a prova', () {
    final d = base();
    d.provas.add(
        Prova(id: 'x', nome: 'Final', dia: '2027-02-04', materiaId: 'p'));
    d.assuntos.add(Assunto.novo('a', 'p', 'Crase', hoje));
    d.apagarMateria('p');
    expect(d.materias.single.id, 'r');
    expect(d.registros.length, 2);
    expect(d.assuntos, isEmpty);
    expect(d.provas.single.materiaId, isNull);
  });

  test('calendário e aviso: provas e revisões nos dias certos', () {
    final d = base();
    d.provas.add(Prova(id: 'x', nome: 'Final', dia: '2027-01-17'));
    d.assuntos.addAll([
      Assunto(id: '1', materiaId: 'r', nome: 'DNS', proxima: '2027-01-12'),
      Assunto(id: '2', materiaId: 'r', nome: 'NAT', proxima: '2027-01-16'),
      Assunto(id: '3', materiaId: 'r', nome: 'ARP', proxima: null),
    ]);
    final x = Estudos(d, hoje);
    List<String> em(int dia) =>
        [for (final a in x.revisoesEm(DateTime(2027, 1, dia))) a.nome];
    expect([em(12), em(15), em(16), em(17)], [<String>[], ['DNS'], ['NAT'], <String>[]]);
    expect(x.provasEm(DateTime(2027, 1, 17)).single.nome, 'Final');
    expect([for (final n in [15, 16, 20]) x.vencidasEm(DateTime(2027, 1, n))],
        [1, 2, 2]);
    expect([for (final n in [15, 16, 17, 18]) x.avisoProva(DateTime(2027, 1, n))],
        ['', 'prova amanhã', 'prova hoje', '']);
  });

  test('início dos blocos desconta a pausa, e só vale no modo foco', () {
    final ini = DateTime(2027, 1, 15, 9);
    DateTime em(int m) => ini.add(Duration(minutes: m));
    final c = Cronometro.iniciar('p', ini, pausas: true);
    expect(c.inicioBlocos(em(10)), ini.millisecondsSinceEpoch);
    c.pausar(em(10));
    expect(c.inicioBlocos(em(12)), 0);
    c.continuar(em(40)); // parou 30 minutos
    expect(c.inicioBlocos(em(45)), em(30).millisecondsSinceEpoch);
    expect(Cronometro.iniciar('p', ini).inicioBlocos(em(5)), 0);
  });

  testWidgets('cartão da tela Hoje: sugere, e com cronômetro mostra o tempo',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    final a = await Armazem.abrir();
    final agora = DateTime.now();
    a.dados.estudos
      ..materias.add(Materia(id: 'r', nome: 'Redes', metaMin: 300))
      ..provas.addAll([
        Prova(id: 'x', nome: 'Final', dia: chaveDia(maisDias(agora, 3))),
      ]);
    Future<void> abrir() => t.pumpWidget(MaterialApp(
        key: UniqueKey(),
        home: Scaffold(body: CartaoEstudoHoje(armazem: a))));
    await abrir();
    expect(find.text('Estudar Redes'), findsOneWidget);
    expect(find.text('Final: faltam 3 dias'), findsOneWidget);
    await t.tap(find.byTooltip('Começar a estudar'));
    await t.pumpAndSettle();
    expect(find.text('Iniciar'), findsOneWidget);

    a.dados.estudos.cronometro = Cronometro(
        materiaId: 'r', dia: chaveDia(agora), acumulado: 754000, desde: null);
    await abrir();
    expect(find.text('12:34'), findsOneWidget);
    expect(find.text('Pausado'), findsOneWidget);
    expect(find.byTooltip('Começar a estudar'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('cadastra matéria, inicia e pausa o cronômetro', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    final a = await Armazem.abrir();
    await t.pumpWidget(
        MaterialApp(home: Scaffold(body: TelaEstudos(armazem: a))));
    await t.tap(find.text('Cadastrar matéria'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Redes');
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    expect(a.dados.estudos.materias.single.metaMin, 180);
    await t.tap(find.text('Começar a estudar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Iniciar'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(a.dados.estudos.cronometro!.rodando, isTrue);
    await t.tap(find.text('Pausar'));
    await t.pump();
    expect(a.dados.estudos.cronometro!.rodando, isFalse);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
