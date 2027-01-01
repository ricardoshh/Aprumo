import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aprumo/armazem.dart';
import 'package:aprumo/estudos.dart';
import 'package:aprumo/financas.dart';
import 'package:aprumo/main.dart';
import 'package:aprumo/modelos.dart';
import 'package:aprumo/telas/ajustar_hoje.dart';
import 'package:aprumo/telas/configuracoes.dart';
import 'package:aprumo/telas/divisao.dart';
import 'package:aprumo/telas/financas.dart';
import 'package:aprumo/telas/financas_planejar.dart';
import 'package:aprumo/telas/meta_corrida.dart';
import 'package:aprumo/telas/parcelas_lote.dart';
import 'package:aprumo/telas/plano_negativo.dart';
import 'package:aprumo/telas/semana.dart';
import 'package:aprumo/telas/simulador.dart';
import 'package:aprumo/telas/financas_formularios.dart';
import 'package:aprumo/widgets/boneco.dart';
import 'package:aprumo/widgets/trajeto.dart';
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
      'Mapa da corrida',
      'Água',
      'Avisos',
      'Widget',
      'Tela Hoje',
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

  Future<void> ir(WidgetTester t, Armazem a, Widget w) async {
    await t.pumpWidget(MeuApp(armazem: a));
    await t.pumpAndSettle();
    t.state<NavigatorState>(find.byType(Navigator).first)
        .push(MaterialPageRoute<void>(builder: (_) => w));
    await t.pumpAndSettle();
  }

  testWidgets('guardar para um objetivo tira da conta', (t) async {
    final a = await pronto(t);
    final f = a.dados.financas;
    f.contas.add(Conta(id: 'c', nome: 'Banco', saldoInicial: 100000));
    final o = Objetivo(id: 'o', nome: 'Moto', alvo: 500000);
    f.objetivos.add(o);
    await t.pumpWidget(MeuApp(armazem: a));
    await t.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Finanças')));
    await t.pumpAndSettle();
    final planejar = find.descendant(
        of: find.byType(TabBar), matching: find.text('Planejar'));
    await t.ensureVisible(planejar);
    await t.pumpAndSettle();
    await t.tap(planejar);
    await t.pumpAndSettle();
    final botao = find.text('Guardar ou retirar');
    await t.ensureVisible(botao);
    await t.pumpAndSettle();
    await t.tap(botao);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '300');
    await t.ensureVisible(find.text('Salvar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    final x = Caixa(f, DateTime.now());
    expect([x.saldoConta(f.contas.first), x.guardado(o)], [70000, 30000]);

    // Retirar mais do que tem é recusado.
    await t.tap(botao);
    await t.pumpAndSettle();
    await t.tap(find.text('Retirar'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '400');
    await t.ensureVisible(find.text('Salvar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    expect(find.textContaining('Só tem'), findsOneWidget);
    expect(x.guardado(o), 30000);
  });

  testWidgets('categorias: renomear e apagar', (t) async {
    final a = await pronto(t);
    final f = a.dados.financas..categorias.add('Motoca');
    f.contas.add(Conta(id: 'c', nome: 'Banco'));
    f.lancamentos.add(Lancamento(
        id: 'l',
        tipo: TipoLancamento.saida,
        descricao: 'Óleo',
        valor: 5000,
        dia: chaveDia(DateTime.now()),
        contaId: 'c',
        categoria: 'Motoca'));
    await ir(t, a, TelaCategorias(armazem: a));
    expect(find.text('Em 1 lançamento'), findsOneWidget);
    await t.tap(find.byTooltip('Renomear Motoca'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'mercado'); // já existe
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    expect(find.text('Essa categoria já existe.'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Moto');
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    expect([f.categorias.single, f.lancamentos.single.categoria],
        ['Moto', 'Moto']);
    await t.tap(find.byTooltip('Apagar Moto'));
    await t.pumpAndSettle();
    await t.tap(find.text('Apagar'));
    await t.pumpAndSettle();
    expect(f.categorias, isEmpty);
    expect(f.lancamentos.single.categoria, 'Outros');
  });

  testWidgets('conferir a fatura mostra a diferença para o banco', (t) async {
    final a = await pronto(t);
    final f = a.dados.financas;
    final hoje = DateTime.now();
    f.contas.add(Conta(id: 'c', nome: 'Banco'));
    final k = Cartao(
        id: 'k',
        nome: 'Azul',
        limite: 100000,
        fecha: 3,
        vence: 10,
        contaId: 'c',
        desde: mesDe(hoje));
    f.cartoes.add(k);
    f.lancamentos.add(Lancamento(
        id: 'l',
        tipo: TipoLancamento.saida,
        descricao: 'Tênis',
        valor: 20000,
        dia: chaveDia(hoje),
        cartaoId: 'k'));
    await ir(
        t, a, TelaFatura(armazem: a, cartao: k, mes: k.faturaDe(hoje)));
    expect(find.byType(Checkbox), findsNothing);
    await t.tap(find.byTooltip('Conferir com o banco'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '250');
    await t.pumpAndSettle();
    expect(find.textContaining(r'O banco cobra R$ 50,00 a mais'), findsOneWidget);
    await t.enterText(find.byType(TextField), '180');
    await t.pumpAndSettle();
    expect(find.textContaining(r'O app tem R$ 20,00 a mais'), findsOneWidget);
    await t.enterText(find.byType(TextField), '200');
    await t.pumpAndSettle();
    expect(find.text('Bate com o app.'), findsOneWidget);
    await t.ensureVisible(find.byType(Checkbox));
    await t.pumpAndSettle();
    await t.tap(find.byType(Checkbox));
    await t.pumpAndSettle();
    expect(f.conferidos.length, 1);
    expect(find.textContaining('1 de 1 itens conferidos'), findsOneWidget);
  });

  testWidgets('resumo da semana abre com e sem dados', (t) async {
    final a = await pronto(t);
    await ir(t, a, TelaSemana(armazem: a));
    await t.tap(find.byTooltip('Semana anterior'));
    await t.pumpAndSettle();
    expect(find.text('Nada registrado nesta semana.'), findsOneWidget);
    a.dados.diario[chaveDia(maisDias(DateTime.now(), -7))] =
        Diario(sono: 3, sonoMin: 480, goles: [2000]);
    await a.salvar();
    // Na segunda a tela já abre uma semana atrás.
    if (DateTime.now().weekday == 1) {
      await t.tap(find.byTooltip('Próxima semana'));
    }
    await t.pumpAndSettle();
    expect(find.text('Foco da semana seguinte'), findsOneWidget);
    expect(find.text('8 h'), findsOneWidget);
    expect(find.text('2 L'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('avisos de água: sem permissão não liga; ligados, ajustam',
      (t) async {
    final a = await pronto(t);
    await ir(t, a, TelaLembrete(armazem: a));
    await ate(t, find.text('Lembrar de beber água'));
    await t.tap(find.text('Lembrar de beber água'));
    await t.pumpAndSettle();
    // Nos testes o Android não existe, então a permissão vem negada.
    expect(a.perfil!.aguaAviso, isFalse);
    expect(find.textContaining('Libere as notificações'), findsOneWidget);
    expect(find.text('3 h'), findsNothing);

    a.perfil!.aguaAviso = true;
    await a.salvar();
    await t.pumpAndSettle();
    await ate(t, find.text('Acorda às 08:00'));
    expect(find.text('Acorda às 08:00'), findsOneWidget);
    await ate(t, find.text('3 h'));
    await t.pumpAndSettle();
    await t.tap(find.text('3 h'));
    await t.pumpAndSettle();
    expect(a.perfil!.aguaCada, 180);
  });

  testWidgets('estudos só aparecem no Hoje com matéria', (t) async {
    final a = await pronto(t);
    await t.pumpWidget(MeuApp(armazem: a));
    await t.pumpAndSettle();
    await ate(t, find.text('Como dormiu?'));
    expect(find.byTooltip('Começar a estudar'), findsNothing);
    a.dados.estudos.materias.add(Materia(id: 'm', nome: 'Redes'));
    a.dados.estudos.assuntos.add(Assunto(
        id: 's',
        materiaId: 'm',
        nome: 'Modelo OSI',
        proxima: chaveDia(DateTime.now())));
    await a.salvar();
    await t.pumpAndSettle();
    await t.ensureVisible(find.byTooltip('Começar a estudar'));
    await t.pumpAndSettle();
    expect(find.text('Revisar Modelo OSI'), findsOneWidget);
    expect(find.text('1 revisão no dia'), findsOneWidget);
    await t.tap(find.text('Revisar Modelo OSI'));
    await t.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Estudos'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('calendário mostra prova e revisão no dia certo', (t) async {
    final a = await pronto(t);
    final hoje = DateTime.now();
    // O primeiro dia do mês que vem já abre selecionado.
    final dia = chaveDia(DateTime(hoje.year, hoje.month + 1, 1));
    a.dados.estudos
      ..materias.add(Materia(id: 'm', nome: 'Redes'))
      ..provas.add(Prova(id: 'p', nome: 'Concurso', dia: dia))
      ..assuntos.add(Assunto(
          id: 's', materiaId: 'm', nome: 'Modelo OSI', proxima: dia));
    await t.pumpWidget(MeuApp(armazem: a));
    await t.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Tarefas')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Calendário'));
    await t.pumpAndSettle();
    await t.tap(find.text('Calendário'));
    await t.pumpAndSettle();
    expect(find.text('Concurso'), findsNothing);
    expect(find.text('Revisar Modelo OSI'), findsNothing);
    await t.ensureVisible(find.byTooltip('Próximo mês'));
    await t.tap(find.byTooltip('Próximo mês'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Revisar Modelo OSI'), 150,
        scrollable: find
            .byWidgetPredicate((w) =>
                w is Scrollable && w.axisDirection == AxisDirection.down)
            .first);
    await t.pumpAndSettle();
    expect(find.text('Concurso'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('meta de corrida marca a semana atual', (t) async {
    final a = await pronto(t);
    a.perfil!
      ..metaKm = 5
      ..metaInicio = 0.1
      ..metaDesde = chaveDia(maisDias(DateTime.now(), -14));
    await ir(t, a, TelaMetaCorrida(armazem: a));
    await ate(t, find.text('Semana 3\nagora'));
    expect(find.text('Semana 2'), findsNothing);
    await ate(t, find.text('Ajustar meus treinos'));
    final antes = a.perfil!.ajustaCorrida;
    await t.tap(find.text('Ajustar meus treinos'));
    await t.pumpAndSettle();
    expect(a.perfil!.ajustaCorrida, !antes);
    expect(t.takeException(), isNull);
  });

  Sessao corrida(String pontos) => Sessao(
      dia: chaveDia(DateTime.now()),
      tipo: TipoTreino.corrida,
      titulo: 'Corrida',
      minutos: 20,
      pontos: 0,
      esforco: 6,
      razao: 1,
      km: 2.5,
      pontosGps: pontos);

  testWidgets('corrida sem GPS abre sem mapa', (t) async {
    final a = await pronto(t);
    await ir(t, a, TelaCorrida(sessao: corrida(''), armazem: a));
    expect(find.textContaining('Sem percurso'), findsOneWidget);
    expect(find.byType(Trajeto), findsNothing);
    expect(find.text('Mostrar as ruas'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('as ruas só ligam depois da explicação', (t) async {
    final a = await pronto(t);
    await ir(
        t,
        a,
        TelaCorrida(
            sessao: corrida('-3.10,-60.02;-3.101,-60.021;-3.103,-60.02'),
            armazem: a));
    expect(find.byType(Trajeto), findsOneWidget);
    expect(a.perfil!.mapaRuas, isFalse);
    await t.tap(find.text('Mostrar as ruas'));
    await t.pumpAndSettle();
    expect(find.textContaining('OpenStreetMap'), findsOneWidget);
    await t.tap(find.text('Cancelar'));
    await t.pumpAndSettle();
    expect(a.perfil!.mapaRuas, isFalse);
    expect(find.byType(TrajetoNoMapa), findsNothing);

    await t.tap(find.text('Mostrar as ruas'));
    await t.pumpAndSettle();
    await t.tap(find.text('Mostrar'));
    // Sem pumpAndSettle: a barra de carga anima enquanto espera a rede, que
    // nos testes não existe.
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(a.perfil!.mapaRuas, isTrue);
    expect(find.byType(TrajetoNoMapa), findsOneWidget);
    expect(find.text('© OpenStreetMap'), findsOneWidget);
    await t.tap(find.text('Esconder as ruas'));
    await t.pumpAndSettle();
    expect(a.perfil!.mapaRuas, isFalse);
    expect(find.byType(Trajeto), findsOneWidget);
    expect(t.takeException(), isNull);
    // Encerra a espera de qualquer pedido que tenha ficado na fila.
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 25));
  });

  testWidgets('parcela de 27 em 12 vezes vira compra de 324', (t) async {
    final a = await pronto(t);
    final f = a.dados.financas;
    f.contas.add(Conta(id: 'c', nome: 'Banco'));
    f.cartoes.add(Cartao(
        id: 'k',
        nome: 'Roxo',
        limite: 500000,
        fecha: 3,
        vence: 10,
        contaId: 'c',
        desde: mesDe(DateTime.now())));
    await ir(t, a, FormLancamento(armazem: a, cartaoId: 'k'));
    Future<void> tocar(Finder x) async {
      if (x.evaluate().isEmpty) {
        await t.scrollUntilVisible(x, 200,
            scrollable: find
                .descendant(
                    of: find.byType(ListView).last,
                    matching: find.byType(Scrollable))
                .first);
      }
      await t.ensureVisible(x);
      await t.pumpAndSettle();
      await t.tap(x);
      await t.pumpAndSettle();
    }

    await t.enterText(find.byType(TextField).first, '27');
    await tocar(find.byType(DropdownMenu<int>));
    final doze = find.text('Em 12 vezes').last;
    await tocar(doze);
    expect(find.text('12 x ${reais(225)} = ${reais(2700)}'), findsOneWidget);
    await tocar(find.text('De cada parcela'));
    expect(find.text('12 x ${reais(2700)} = ${reais(32400)}'), findsOneWidget);
    await tocar(find.byTooltip('Próxima parcela'));
    await tocar(find.text('Salvar'));
    final l = f.lancamentos.single;
    expect([l.valor, l.parcelas, l.parcela(0), l.parcela(11)],
        [32400, 12, 2700, 2700]);
    final x = Caixa(f, DateTime.now());
    final item =
        x.itensFatura(f.cartoes.first, x.faturaAberta(f.cartoes.first)).single;
    expect([item.valor, item.detalhe], [2700, 'parcela 2 de 12']);
    expect(
        x.itensFatura(f.cartoes.first, x.faturaAberta(f.cartoes.first) - 1),
        isEmpty);
  });

  testWidgets('com outro mês aberto, o lançamento já nasce nele', (t) async {
    final a = await pronto(t);
    final f = a.dados.financas;
    f.contas.add(Conta(id: 'c', nome: 'Banco'));
    final k = Cartao(
        id: 'k', nome: 'Roxo', limite: 500000, fecha: 3, vence: 10,
        contaId: 'c', desde: mesDe(DateTime.now()) - 6);
    f.cartoes.add(k);
    final m = mesDe(DateTime.now()) - 2;
    await t.pumpWidget(MeuApp(armazem: a));
    await t.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Finanças')));
    await t.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      await t.tap(find.byTooltip('Mês anterior'));
      await t.pumpAndSettle();
    }
    await t.tap(find.text('Lançar'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, '10');
    await t.ensureVisible(find.text('Salvar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    expect(mesDaChave(f.lancamentos.single.dia), m);

    await ir(t, a, TelaFatura(armazem: a, cartao: k, mes: m));
    await t.tap(find.text('Compra'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, '20');
    await t.scrollUntilVisible(find.text('Salvar'), 300,
        scrollable: find
            .descendant(
                of: find.byType(ListView).last,
                matching: find.byType(Scrollable))
            .first);
    await t.ensureVisible(find.text('Salvar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    final x = Caixa(f, DateTime.now());
    expect(x.itensFatura(k, m).single.valor, 2000);
  });

  testWidgets('negativo do mês passado: duas visões e registrar', (t) async {
    final a = await pronto(t);
    final f = a.dados.financas;
    f.contas.add(Conta(id: 'c', nome: 'Banco', saldoInicial: -20000));
    await t.pumpWidget(MeuApp(armazem: a));
    await t.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Finanças')));
    await t.pumpAndSettle();
    expect(find.text('O que faltou acumula para o mês seguinte.'),
        findsOneWidget);
    await t.tap(find.text('Se pagar'));
    await t.pumpAndSettle();
    expect(f.sePagar, isTrue);
    expect(find.text('Você paga o que faltou'), findsOneWidget);
    final b = find.text('Já paguei o negativo do mês passado');
    await t.ensureVisible(b);
    await t.pumpAndSettle();
    await t.tap(b);
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Salvar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    expect(Caixa(f, DateTime.now()).saldoAtual, 0);
    expect(find.text('Se pagar'), findsNothing);
  });

  testWidgets('finanças levam ao lote, ao simulador e ao plano', (t) async {
    final a = await pronto(t);
    final f = a.dados.financas;
    f.contas.add(Conta(id: 'c', nome: 'Banco', saldoInicial: -20000));
    final k = Cartao(
        id: 'k', nome: 'Roxo', limite: 500000, fecha: 3, vence: 10,
        contaId: 'c', desde: mesDe(DateTime.now()));
    f.cartoes.add(k);
    await t.pumpWidget(MeuApp(armazem: a));
    await t.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Finanças')));
    await t.pumpAndSettle();
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);

    Future<void> abre(String texto, Type tela) async {
      // A primeira rolagem da tela é a das guias; aqui é a da lista.
      await t.scrollUntilVisible(find.text(texto), 150,
          scrollable: find
              .descendant(
                  of: find.byType(ListView), matching: find.byType(Scrollable))
              .first);
      await t.ensureVisible(find.text(texto));
      await t.pumpAndSettle();
      await t.tap(find.text(texto));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: texto);
      expect(find.byType(tela), findsOneWidget, reason: texto);
      nav.pop();
      await t.pumpAndSettle();
    }

    Future<void> guia(String n) async {
      final x = find.descendant(of: find.byType(TabBar), matching: find.text(n));
      await t.ensureVisible(x);
      await t.pumpAndSettle();
      await t.tap(x);
      await t.pumpAndSettle();
    }

    await abre('Plano para sair do negativo', TelaPlanoNegativo);
    await guia('Contas');
    await abre('Parcelas em andamento', TelaParcelasLote);
    await guia('Planejar');
    await abre('Sair do negativo', TelaPlanoNegativo);
    await abre('Simular compra', TelaSimulador);

    // Da fatura, o cartão já vem escolhido.
    f.cartoes.insert(
        0,
        Cartao(
            id: 'z', nome: 'Azul', limite: 1000, fecha: 3, vence: 10,
            contaId: 'c', desde: k.desde));
    await ir(t, a, TelaFatura(armazem: a, cartao: k, mes: k.desde));
    await ate(t, find.text('Várias parcelas de uma vez'));
    await t.tap(find.text('Várias parcelas de uma vez'));
    await t.pumpAndSettle();
    final chip = t.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Roxo'));
    expect(chip.selected, isTrue);
  });

  testWidgets('sem mês negativo o resumo não oferece o plano', (t) async {
    final a = await pronto(t);
    a.dados.financas.contas
        .add(Conta(id: 'c', nome: 'Banco', saldoInicial: 20000));
    await t.pumpWidget(MeuApp(armazem: a));
    await t.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Finanças')));
    await t.pumpAndSettle();
    expect(find.text('Plano para sair do negativo', skipOffstage: false),
        findsNothing);
  });

  testWidgets('aviso de fatura: vem ligado, desliga e pede permissão',
      (t) async {
    final a = await pronto(t);
    await ir(t, a, TelaLembrete(armazem: a));
    await ate(t, find.text('Avisar da fatura'));
    expect(find.text('Às 09:00'), findsOneWidget);
    await t.tap(find.text('Avisar da fatura'));
    await t.pumpAndSettle();
    expect(a.perfil!.avisoFatura, isFalse);
    expect(find.text('Às 09:00'), findsNothing);
    // Nos testes o Android não existe, então religar é negado.
    await t.tap(find.text('Avisar da fatura'));
    await t.pumpAndSettle();
    expect(a.perfil!.avisoFatura, isFalse);
    expect(find.textContaining('Libere as notificações'), findsOneWidget);
  });

  // Rola a lista da tela de cima, e não a das guias ou a de um campo.
  Future<void> naLista(WidgetTester t, Finder f) async {
    await t.scrollUntilVisible(f, 150,
        scrollable: find
            .descendant(
                of: find.byType(ListView).last,
                matching: find.byType(Scrollable))
            .first);
    await t.ensureVisible(f);
    await t.pumpAndSettle();
  }

  testWidgets('dividir um gasto, ver quem deve e receber', (t) async {
    final a = await pronto(t);
    final f = a.dados.financas;
    f.contas.add(Conta(id: 'c', nome: 'Banco', saldoInicial: 100000));
    await ir(t, a, FormLancamento(armazem: a));
    await t.enterText(find.byType(TextField).first, '60');
    await naLista(t, find.text('Tem parte de outra pessoa'));
    await t.tap(find.text('Tem parte de outra pessoa'));
    await t.pumpAndSettle();

    // Sem dizer de quem é, não salva.
    await naLista(t, find.text('Salvar'));
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    expect(f.lancamentos, isEmpty);

    await naLista(t, find.text('Nova pessoa'));
    await t.tap(find.text('Nova pessoa'));
    await t.pumpAndSettle();
    await t.enterText(
        find.descendant(
            of: find.byType(AlertDialog), matching: find.byType(TextField)),
        'Bia');
    await t.tap(find.text('Adicionar'));
    await t.pumpAndSettle();
    expect(find.text('Bia: ${reais(3000)}. Você: ${reais(3000)}'),
        findsOneWidget);
    await naLista(t, find.text('Salvar'));
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    expect(f.lancamentos.single.deOutros, {'Bia': 3000});

    // Pelo Resumo de Finanças.
    await t.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Finanças')));
    await t.pumpAndSettle();
    await naLista(t, find.text('A receber: ${reais(3000)}'));
    await t.tap(find.text('A receber: ${reais(3000)}'));
    await t.pumpAndSettle();
    expect(find.byType(TelaDivisao), findsOneWidget);
    await naLista(t, find.text('Me pagou'));
    await t.tap(find.text('Me pagou'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Salvar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    expect(find.text('Tudo pago.'), findsOneWidget);
    expect(Caixa(f, DateTime.now()).saldoAtual, 97000);
  });

  testWidgets('divisão de gastos abre pela aba Planejar, mesmo vazia',
      (t) async {
    final a = await pronto(t);
    a.dados.financas.contas.add(Conta(id: 'c', nome: 'Banco'));
    await t.pumpWidget(MeuApp(armazem: a));
    await t.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Finanças')));
    await t.pumpAndSettle();
    expect(find.textContaining('A receber'), findsNothing);
    final guia = find.descendant(
        of: find.byType(TabBar), matching: find.text('Planejar'));
    await t.ensureVisible(guia);
    await t.pumpAndSettle();
    await t.tap(guia);
    await t.pumpAndSettle();
    await naLista(t, find.text('Divisão de gastos'));
    await t.tap(find.text('Divisão de gastos'));
    await t.pumpAndSettle();
    expect(find.byType(TelaDivisao), findsOneWidget);
    expect(find.textContaining('Tem parte de outra pessoa'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a tela Hoje abre o próprio ajuste e obedece a ele', (t) async {
    final a = await pronto(t);
    await t.pumpWidget(MeuApp(armazem: a));
    expect(find.text('Esta semana'), findsOneWidget);
    await naLista(t, find.text('Ajustar esta tela'));
    await t.tap(find.text('Ajustar esta tela'));
    await t.pumpAndSettle();
    expect(find.byType(TelaAjustarHoje), findsOneWidget);
    await t.tap(find.byType(Switch).first); // Semana, a primeira da lista.
    await t.pumpAndSettle();
    expect(a.perfil!.blocosLigados, {'semana': false});
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await t.pumpAndSettle();
    expect(find.text('Esta semana', skipOffstage: false), findsNothing);
  });

  testWidgets('widget: sem Android, explica como colocar', (t) async {
    final a = await pronto(t);
    await ir(t, a, TelaWidget(armazem: a));
    await naLista(t, find.text('Colocar na tela inicial'));
    await t.tap(find.text('Colocar na tela inicial'));
    await t.pumpAndSettle();
    expect(find.textContaining('Siga os passos abaixo'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
