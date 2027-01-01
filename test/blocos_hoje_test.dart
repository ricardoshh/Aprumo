import 'dart:convert';

import 'package:aprumo/armazem.dart';
import 'package:aprumo/blocos_hoje.dart';
import 'package:aprumo/estudos.dart';
import 'package:aprumo/main.dart';
import 'package:aprumo/modelos.dart';
import 'package:aprumo/telas/ajustar_hoje.dart';
import 'package:aprumo/telas/estudos.dart';
import 'package:aprumo/telas/habitos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Perfil perfil() => Perfil(
      nome: 'Ana',
      nascimento: '1995-03-10',
      alturaCm: 170,
      equipamentos: {'rua'},
      restricoes: {},
      alertaMedico: false,
      plano: {
        for (var i = 1; i <= 7; i++) i: {TipoTreino.calistenia},
      },
      minutos: 30,
      criadoEm: chaveDia(DateTime.now()),
    );

const padrao = [
  'semana', 'resumo', 'treino', 'estudos', 'contas', 'tarefas', //
  'lembretes', 'sono', 'agua', 'direcao', 'feito', 'extra',
];

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
  });

  test('sem mexer, a ordem e os espaços são os de antes', () {
    final p = perfil();
    expect(blocosAtivos(p), padrao);
    String? antes;
    final espacos = <double>[];
    for (final id in padrao) {
      espacos.add(espacoAntes(antes, id));
      antes = id;
    }
    expect(espacos, [0, 12, 16, 0, 0, 0, 0, 16, 12, 0, 8, 0]);
    // Sem nada feito, o espaço fica antes do treino extra.
    expect(espacoAntes('direcao', 'extra'), 8);
    expect(p.toJson().keys.where((k) => k.startsWith('hoje')), isEmpty);
  });

  test('mover, desligar e ligar sobrevivem ao arquivo', () {
    final p = perfil();
    moverBloco(p, 8, 0); // água para o topo
    p.blocosLigados
      ..['direcao'] = false
      ..['saldo'] = true;
    final v = Perfil.fromJson(
        jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>);
    expect(blocosAtivos(v), [
      'agua', 'semana', 'resumo', 'treino', 'estudos', 'contas', 'tarefas', //
      'lembretes', 'sono', 'feito', 'extra', 'saldo',
    ]);
    moverBloco(v, 0, 8);
    expect(blocosAtivos(v).sublist(0, 9), padrao.sublist(0, 9));
    blocosPadrao(v);
    expect(blocosAtivos(v), padrao);
  });

  test('bloco desconhecido é ignorado, mas guarda o lugar', () {
    final p = perfil()
      ..blocosOrdem = ['agua', 'holograma', 'treino', 'semana']
      ..blocosLigados = {'holograma': true};
    expect(blocosAtivos(p), isNot(contains('holograma')));
    final antes = ordemCompleta(p.blocosOrdem);
    expect(antes.indexOf('holograma'), antes.indexOf('agua') + 6,
        reason: 'os cinco que vêm depois da água entram logo depois dela');
    final i = antes.indexOf('holograma');
    moverBloco(p, 0, 5);
    expect(p.blocosOrdem[i], 'holograma');
    expect(p.blocosOrdem.toSet().length, p.blocosOrdem.length);
    expect(p.blocosOrdem.length, blocosHoje.length + 1);
  });

  test('bloco que faltava entra depois do vizinho padrão', () {
    final salva = [
      for (final b in blocosHoje.reversed)
        if (b.id != 'contas' && b.id != 'semana') b.id,
    ];
    final o = ordemCompleta(salva);
    expect(o.first, 'semana');
    expect(o.indexOf('contas'), o.indexOf('estudos') + 1);
    // Repetido no arquivo não duplica.
    expect(ordemCompleta(['sono', 'sono']).where((x) => x == 'sono').length, 1);
  });

  Future<Armazem> pronto(WidgetTester t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    final a = await Armazem.abrir();
    await a.criarPerfil(
        perfil(), 70, Avaliacao(dia: chaveDia(DateTime.now()), flexoes: 10));
    return a;
  }

  testWidgets('tela vazia convida, e o cronômetro aparece sempre', (t) async {
    final a = await pronto(t);
    for (final b in blocosHoje) {
      a.perfil!.blocosLigados[b.id] = false;
    }
    await t.pumpWidget(MeuApp(armazem: a));
    await t.pumpAndSettle();
    expect(find.text('Nada para mostrar aqui'), findsOneWidget);
    expect(find.byType(CartaoAgua), findsNothing);

    a.dados.estudos.materias.add(Materia(id: 'm', nome: 'Redes'));
    a.dados.estudos.cronometro =
        Cronometro.iniciar('m', DateTime.now());
    await a.salvar();
    await t.pump();
    expect(find.byType(CartaoEstudoHoje), findsOneWidget);
    expect(find.text('Nada para mostrar aqui'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('desligar e descer pela tela de ajuste', (t) async {
    final a = await pronto(t);
    await t.pumpWidget(MaterialApp(home: TelaAjustarHoje(armazem: a)));
    await t.pumpAndSettle();
    await t.tap(find.byType(Switch).first);
    await t.pumpAndSettle();
    expect(a.perfil!.blocosLigados, {'semana': false});
    await t.tap(find.byTooltip('Descer Semana'));
    await t.pumpAndSettle();
    expect(a.perfil!.blocosOrdem.take(2), ['resumo', 'semana']);
    final volta = find.text('Voltar ao padrão');
    await t.scrollUntilVisible(volta, 300,
        scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(volta);
    await t.pumpAndSettle();
    await t.tap(volta);
    await t.pumpAndSettle();
    expect(blocosAtivos(a.perfil!), padrao);
    expect(t.takeException(), isNull);
  });
}
