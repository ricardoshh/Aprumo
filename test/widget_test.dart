import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aprumo/armazem.dart';
import 'package:aprumo/financas.dart';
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

/// Espera a tela abrir, confere a contagem e começa.
Future<void> passarContagem(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 500));
  expect(find.text('Prepare-se'), findsOneWidget);
  expect(find.text('Pausar'), findsNothing);
  await t.tap(find.text('Começar agora'));
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
  expect(find.text('Prepare-se'), findsNothing);
}

/// Tira a tela e deixa a voz terminar, para não sobrar relógio ligado.
Future<void> fechar(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 1));
}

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
    await passarContagem(t);
    expect(find.text('Pausar'), findsOneWidget);
    await t.tap(find.text('Pular'));
    await t.pump();
    expect(t.takeException(), isNull);
    expect(find.byType(Boneco), findsWidgets);
    // Encerra a tela para parar o relógio.
    await fechar(t);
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

  testWidgets('gasto rápido salva em três toques e desfaz', (t) async {
    final a = await pronto(t);
    a.dados.financas.contas.add(Conta(id: 'c', nome: 'Banco'));
    await t.pumpWidget(MeuApp(armazem: a));
    await t.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Finanças')));
    await t.pumpAndSettle();
    await t.tap(find.text('Lançar'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, '45,90');
    await t.ensureVisible(find.text('Salvar'));
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    expect(a.dados.financas.lancamentos.single.valor, 4590);
    await t.tap(find.text('Desfazer'));
    await t.pumpAndSettle();
    expect(a.dados.financas.lancamentos, isEmpty);
  });

  testWidgets('treino fechado no meio pode ser retomado', (t) async {
    var a = await pronto(t);
    await t.pumpWidget(MeuApp(armazem: a));
    await t.scrollUntilVisible(find.text('Começar'), 200,
        scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Começar'));
    await passarContagem(t);
    for (var i = 0; i < 5; i++) {
      await t.tap(find.text('Pular'));
      await t.pump(const Duration(milliseconds: 300));
    }
    await t.tap(find.text('Série feita'));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byTooltip('Voltar um passo'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Série feita'), findsOneWidget);
    final passo = a.andamento!.passo;
    await fechar(t); // o Android fechou o app

    a = await Armazem.abrir();
    expect(a.andamento!.passo, passo);
    await t.pumpWidget(MeuApp(armazem: a));
    await t.pumpAndSettle();
    expect(find.text('Treino interrompido'), findsOneWidget);
    await t.tap(find.text('Continuar'));
    await passarContagem(t);
    expect(find.text('Série feita'), findsOneWidget);
    await fechar(t);
  });

  testWidgets('com a trava ligada nada aparece antes de desbloquear',
      (t) async {
    final a = await pronto(t);
    a.perfil!.trava = true;
    await t.pumpWidget(MeuApp(armazem: a));
    await t.pumpAndSettle();
    expect(find.text('Aprumo bloqueado'), findsOneWidget);
    expect(find.textContaining('Ana'), findsNothing);
    a.travado.value = false;
    await t.pumpAndSettle();
    expect(find.textContaining('Ana'), findsOneWidget);
  });

  Future<void> ate(WidgetTester t, Finder f) async {
    await t.scrollUntilVisible(f, 150,
        scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(f);
    await t.pumpAndSettle();
  }

  testWidgets('sair na contagem não deixa treino interrompido', (t) async {
    final a = await pronto(t);
    await t.pumpWidget(MeuApp(armazem: a));
    await ate(t, find.text('Começar'));
    await t.tap(find.text('Começar'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.byTooltip('Voltar'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Começar'), findsOneWidget);
    expect(a.andamento, isNull);
    await fechar(t);
  });

  testWidgets('água em ml: soma e desfaz', (t) async {
    final a = await pronto(t);
    await t.pumpWidget(MeuApp(armazem: a));
    await ate(t, find.text('+300'));
    await t.tap(find.text('+300'));
    await t.pumpAndSettle();
    expect(a.diarioHoje.agua, 300);
    expect(find.textContaining('300 de '), findsOneWidget);
    await t.tap(find.byTooltip('Desfazer o último'));
    await t.pumpAndSettle();
    expect(a.diarioHoje.agua, 0);
  });

  testWidgets('marcar o sono pergunta os detalhes e guarda', (t) async {
    final a = await pronto(t);
    await t.pumpWidget(MeuApp(armazem: a));
    await ate(t, find.byTooltip('Bem'));
    await t.tap(find.byTooltip('Bem'));
    await t.pumpAndSettle();
    expect(find.text('Sua noite'), findsOneWidget);
    await t.tap(find.byTooltip('Mais 30 minutos'));
    await t.pumpAndSettle();
    expect(find.text('7 h'), findsOneWidget);
    await t.tap(find.text('Sem celular'));
    await t.enterText(find.byType(TextField), 'acordei bem');
    await t.ensureVisible(find.text('Salvar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    final d = a.diarioHoje;
    expect([d.sono, d.sonoMin, d.nota], [3, 420, 'acordei bem']);
    expect(d.motivos, ['Sem celular']);
    expect(find.text('Dormiu bem'), findsOneWidget);
  });

  testWidgets('Perfil abre Configurações e todas as páginas dela', (t) async {
    final a = await pronto(t);
    await t.pumpWidget(MeuApp(armazem: a));
    await t.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Perfil')));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Configurações'));
    await t.pumpAndSettle();
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    for (final n in [
      'Dados pessoais',
      'Personagem',
      'Plano da semana',
      'Equipamento e saúde',
      'Voz e contagem',
      'Água',
      'Lembrete diário',
      'Segurança e backup',
      'Atualizações',
    ]) {
      await ate(t, find.text(n));
      await t.tap(find.text(n));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: n);
      expect(find.widgetWithText(AppBar, n), findsOneWidget, reason: n);
      if (n == 'Personagem') {
        expect(a.perfil!.feminino, isFalse);
        await t.tap(find.text('Feminino'));
        await t.pumpAndSettle();
        expect(a.perfil!.feminino, isTrue);
      }
      nav.pop();
      await t.pumpAndSettle();
    }
  });

  testWidgets('boneco cabe num espaço largo e baixo', (t) async {
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 360,
            child: ListView(children: const [
              SizedBox(height: 190, child: Boneco('correr')),
              SizedBox(
                  height: 190,
                  child: Boneco('agachamento', visual: Visual(feminino: true))),
            ]),
          ),
        ),
      ),
    ));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(t.getSize(find.byType(Boneco).first).height, 190);
  });
}
