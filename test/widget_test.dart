import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aprumo/armazem.dart';
import 'package:aprumo/main.dart';
import 'package:aprumo/modelos.dart';
import 'package:aprumo/widgets/boneco.dart';
import 'package:shared_preferences/shared_preferences.dart';

Perfil perfil() => Perfil(
      nome: 'Ana',
      nascimento: '1995-03-10',
      alturaCm: 170,
      equipamentos: {'rua'},
      restricoes: {},
      alertaMedico: false,
      plano: {
        for (var i = 1; i <= 7; i++)
          i: {TipoTreino.calistenia, TipoTreino.corrida},
      },
      minutos: 30,
      criadoEm: chaveDia(DateTime.now()),
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // Sem isso o boneco anima para sempre e pumpAndSettle não termina.
    TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
  });

  testWidgets('primeira abertura passa pelo questionário até o plano',
      (t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    final a = await Armazem.abrir();
    await t.pumpWidget(MeuApp(armazem: a));

    await t.tap(find.text('Avançar'));
    await t.pump();
    expect(find.text('Escreva seu nome.'), findsOneWidget);

    await t.enterText(find.byType(TextField).at(0), 'Ana');
    await t.enterText(find.byType(TextField).at(1), '1/7/2001');
    await t.tap(find.text('Avançar'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(0), '1,70');
    await t.enterText(find.byType(TextField).at(1), '70,5');
    for (var i = 0; i < 3; i++) {
      await t.tap(find.text('Avançar'));
      await t.pumpAndSettle();
    }
    await t.tap(find.text('Criar meu plano'));
    await t.pumpAndSettle();
    expect(find.textContaining('Ana'), findsOneWidget);
    expect(a.perfil!.alturaCm, 170);
    expect(a.dados.pesos.single.kg, 70.5);
  });

  testWidgets('todas as abas abrem e o treino guiado começa', (t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    final a = await Armazem.abrir();
    await a.criarPerfil(
        perfil(), 70, Avaliacao(dia: chaveDia(DateTime.now()), flexoes: 10));
    await t.pumpWidget(MeuApp(armazem: a));
    for (final aba in ['Treino', 'Tarefas', 'Finanças', 'Perfil', 'Hoje']) {
      await t.tap(find.descendant(
          of: find.byType(NavigationBar), matching: find.text(aba)));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }
    await t.scrollUntilVisible(find.text('Começar'), 200,
        scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.text('Começar'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Pausar'), findsOneWidget);
    await t.tap(find.text('Pular'));
    await t.pump();
    expect(t.takeException(), isNull);
    expect(find.byType(Boneco), findsWidgets);
    // Encerra a tela para parar o relógio.
    await t.pumpWidget(const SizedBox());
  });
}
