// Gera uma imagem de cada tela, com dados de exemplo. Não toca nos seus dados.
// flutter test ferramentas/capturas_test.dart --update-goldens
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aprumo/armazem.dart';
import 'package:aprumo/blocos_hoje.dart';
import 'package:aprumo/estudos.dart';
import 'package:aprumo/financas.dart';
import 'package:aprumo/main.dart';
import 'package:aprumo/modelos.dart';
import 'package:aprumo/telas/ajustar_hoje.dart';
import 'package:aprumo/telas/configuracoes.dart';
import 'package:aprumo/telas/divisao.dart';
import 'package:aprumo/telas/financas.dart';
import 'package:aprumo/telas/financas_formularios.dart';
import 'package:aprumo/telas/financas_planejar.dart';
import 'package:aprumo/telas/habitos.dart';
import 'package:aprumo/telas/meta_corrida.dart';
import 'package:aprumo/telas/parcelas_lote.dart';
import 'package:aprumo/telas/plano_negativo.dart';
import 'package:aprumo/telas/semana.dart';
import 'package:aprumo/telas/simulador.dart';
import 'package:aprumo/telas/treino_guiado.dart';
import 'package:aprumo/telas/trilha.dart';
import 'package:aprumo/widgets/boneco.dart';
import 'package:aprumo/widgets/trajeto.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fontes() async {
  final raiz = Platform.environment['FLUTTER_ROOT'] ?? r'C:\src\flutter';
  final pasta = '$raiz/bin/cache/artifacts/material_fonts';
  Future<ByteData> ler(String n) async =>
      ByteData.sublistView(await File('$pasta/$n').readAsBytes());
  final r = FontLoader('Roboto');
  for (final n in ['Regular', 'Medium', 'Bold', 'Black']) {
    r.addFont(ler('Roboto-$n.ttf'));
  }
  await r.load();
  await (FontLoader('MaterialIcons')..addFont(ler('MaterialIcons-Regular.otf')))
      .load();
}

Future<Armazem> _exemplo() async {
  SharedPreferences.setMockInitialValues({});
  final a = await Armazem.abrir();
  final hoje = DateTime.now();
  final inicio = maisDias(hoje, -40);
  await a.criarPerfil(
    Perfil(
      nome: 'Ana',
      nascimento: '1995-03-10',
      alturaCm: 170,
      equipamentos: {'rua', 'barra'},
      restricoes: {},
      alertaMedico: false,
      plano: {
        for (var i = 1; i <= 7; i++)
          i: {TipoTreino.academia, if (i.isOdd) TipoTreino.corrida},
      },
      minutos: 45,
      criadoEm: chaveDia(inicio),
    ),
    70,
    Avaliacao(
        dia: chaveDia(inicio),
        corridaMin: 8,
        flexoes: 12,
        barras: 2,
        agachamentos: 25,
        pranchaSeg: 40),
  );
  final m = a.motor;
  for (var i = 40; i >= 1; i -= 2) {
    final dia = maisDias(hoje, -i);
    for (final tipo in [
      if (i % 4 == 0) TipoTreino.calistenia else TipoTreino.academia,
      if (i % 6 == 0) TipoTreino.corrida,
    ]) {
      final t = m.montar(tipo, dia);
      final corrida = tipo == TipoTreino.corrida;
      m.registrar(
        treino: t,
        feitos: [for (final p in t.passos) p.alvo],
        cargas: [for (final p in t.passos) p.kg == 0 ? 20.0 : p.kg],
        minutos: t.minutos,
        esforco: 7,
        dores: const [],
        percurso: corrida
            ? Percurso(
                km: 3.2 + (40 - i) / 20,
                parciais: [400 - i, 390, 395 - i],
                pontos: '-3.10,-60.02;-3.101,-60.021;-3.103,-60.02;'
                    '-3.104,-60.017;-3.102,-60.015;-3.10,-60.018')
            : const Percurso(),
        agora: dia,
      );
    }
    a.dados.pesos.add(Peso(chaveDia(dia), 70 - (40 - i) / 14));
  }
  for (var i = 1; i <= 12; i++) {
    final s = const [3, 2, 1, 3][i % 4];
    a.dados.diario[chaveDia(maisDias(hoje, -i))] = Diario(
        sono: s,
        sonoMin: const [450, 390, 330, 480][i % 4],
        motivos: [s == 3 ? 'Dormi cedo' : 'Celular na cama'],
        nota: i == 2 ? 'Fiquei vendo vídeo até tarde.' : '',
        goles: [500, 500, 300, if (i.isEven) 750, if (i % 3 == 0) 800]);
  }
  a.dados.diario[chaveDia(hoje)] = Diario(
      sono: 3, sonoMin: 450, motivos: ['Dormi cedo'], goles: [500, 300, 500]);
  for (final i in [30, 1]) {
    a.dados.medidas.add(Medida(
        chaveDia(maisDias(hoje, -i)), {'Cintura': 80 + i / 15, 'Braço': 30}));
  }
  final mes = chaveDia(hoje).substring(0, 7);
  a.dados.metas.addAll([
    Meta(id: 'x', titulo: 'Organizar os estudos', mes: mes),
    Meta(id: 'y', titulo: 'Trocar o notebook', mes: mes),
  ]);
  a.dados.tarefas.addAll([
    Tarefa(id: '1', titulo: 'Comprar caderno', dia: chaveDia(hoje), metaId: 'x',
        feitas: [chaveDia(hoje)]),
    Tarefa(id: '2', titulo: 'Montar cronograma', dia: chaveDia(hoje),
        metaId: 'x'),
    Tarefa(id: '3', titulo: 'Ligar para o dentista',
        dia: chaveDia(maisDias(hoje, -2))),
    Tarefa(id: '4', titulo: 'Ler 10 páginas', dia: chaveDia(hoje),
        repete: 'diaria'),
  ]);
  final n = mesDe(hoje);
  final f = a.dados.financas;
  f.contas.addAll([
    Conta(id: 'c', nome: 'Banco', saldoInicial: 185000),
    Conta(id: 'p', nome: 'Reserva', tipo: 'poupanca', saldoInicial: 120000,
        soma: false),
  ]);
  f.cartoes.add(Cartao(
      id: 'k', nome: 'Cartão azul', limite: 400000, fecha: 3, vence: 10,
      contaId: 'c', desde: n));
  f.fixas.addAll([
    Fixa(id: 's', entrada: true, descricao: 'Salário', valor: 320000,
        diaDoMes: 5, categoria: 'Salário', contaId: 'c', inicio: n),
    Fixa(id: 'a', entrada: false, descricao: 'Aluguel', valor: 110000,
        diaDoMes: 10, categoria: 'Moradia', contaId: 'c', inicio: n),
    Fixa(id: 'e', entrada: false, descricao: 'Empréstimo', valor: 38000,
        diaDoMes: 15, categoria: 'Empréstimos', contaId: 'c', inicio: n,
        totalParcelas: 24, jaPagas: 9, fim: n + 14),
    Fixa(id: 'n', entrada: false, descricao: 'Streaming', valor: 3990,
        diaDoMes: 20, categoria: 'Assinaturas', cartaoId: 'k', inicio: n - 1),
  ]);
  f.lancamentos.addAll([
    Lancamento(id: 'l1', tipo: TipoLancamento.saida, descricao: 'Geladeira',
        valor: 240000, dia: chaveDia(maisDias(hoje, -20)), cartaoId: 'k',
        categoria: 'Moradia', parcelas: 10),
    Lancamento(id: 'l2', tipo: TipoLancamento.saida, descricao: 'Mercado',
        valor: 18750, dia: chaveDia(hoje), contaId: 'c',
        categoria: 'Mercado'),
  ]);
  f.lancamentos.addAll([
    Lancamento(id: 'l3', tipo: TipoLancamento.saida, descricao: 'Almoço',
        valor: 3250, dia: chaveDia(hoje), cartaoId: 'k',
        categoria: 'Comida fora', nota: 'Com o pessoal do trabalho'),
    Lancamento(id: 'l4', tipo: TipoLancamento.saida, descricao: 'Mercado',
        valor: 24000, dia: chaveDia(maisDias(hoje, -33)), contaId: 'c',
        categoria: 'Mercado'),
  ]);
  f.limites.addAll({'Mercado': 20000, 'Moradia': 150000, 'Lazer': 15000});
  f.objetivos.addAll([
    Objetivo(id: 'o1', nome: 'Reserva de emergência', alvo: 600000,
        contaId: 'p', prazo: n + 11),
    Objetivo(id: 'o2', nome: 'Moto', alvo: 1500000, guardado: 90000),
  ]);
  f.categorias.addAll(['Presentes', 'Cursos']);
  a.perfil!
    ..metaKm = 5
    ..aguaAviso = true;
  a.dados.estudos
    ..materias.addAll([
      Materia(id: 'm1', nome: 'Português', cor: 0, metaMin: 180),
      Materia(id: 'm2', nome: 'Redes', cor: 1, metaMin: 240),
      Materia(id: 'm3', nome: 'Matemática', cor: 2, metaMin: 120),
    ])
    ..provas.add(Prova(
        id: 'p1', nome: 'Concurso', dia: chaveDia(maisDias(hoje, 45))))
    ..registros.addAll([
      for (var i = 0; i < 20; i++)
        RegistroEstudo(
            id: 'r$i',
            materiaId: 'm${i % 3 + 1}',
            dia: chaveDia(maisDias(hoje, -i)),
            minutos: 25 + i % 4 * 20),
    ])
    ..assuntos.addAll([
      Assunto(id: 's1', materiaId: 'm1', nome: 'Crase', proxima: chaveDia(hoje)),
      Assunto(
          id: 's2',
          materiaId: 'm2',
          nome: 'Modelo OSI',
          etapa: 1,
          proxima: chaveDia(maisDias(hoje, 5))),
    ]);
  await a.salvar();
  return a;
}

/// Um quadro de mapa inventado: quarteirões, uma avenida e um rio.
Future<Uint8List> _quadroFalso() async {
  final g = ui.PictureRecorder();
  final c = Canvas(g);
  c.drawColor(const Color(0xFFF2EFE9), BlendMode.src);
  final rua = Paint()
    ..color = Colors.white
    ..strokeWidth = 12;
  for (var i = 32.0; i < 256; i += 64) {
    c.drawLine(Offset(i, 0), Offset(i, 256), rua);
    c.drawLine(Offset(0, i), Offset(256, i), rua);
  }
  c.drawLine(const Offset(0, 128), const Offset(256, 128),
      Paint()
        ..color = const Color(0xFFF7D28B)
        ..strokeWidth = 18);
  c.drawRect(const Rect.fromLTWH(170, 170, 40, 40),
      Paint()..color = const Color(0xFFB9DDB0));
  final i = await g.endRecording().toImage(256, 256);
  return (await i.toByteData(format: ui.ImageByteFormat.png))!
      .buffer
      .asUint8List();
}

void main() {
  setUpAll(_fontes);
  late Armazem a;
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    a = await _exemplo();
  });

  Future<void> abrir(WidgetTester t, {double altura = 1700}) async {
    t.view.devicePixelRatio = 1.5;
    t.view.physicalSize = Size(412 * 1.5, altura * 1.5);
    addTearDown(t.view.reset);
    await t.pumpWidget(MeuApp(armazem: a));
    await t.pumpAndSettle();
  }

  Future<void> foto(WidgetTester t, String n) => expectLater(
      find.byType(MaterialApp), matchesGoldenFile('../capturas/$n.png'));

  Future<void> aba(WidgetTester t, String n) async {
    await t.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text(n)));
    await t.pumpAndSettle();
  }

  Future<void> guia(WidgetTester t, String n) async {
    await t.tap(
        find.descendant(of: find.byType(TabBar), matching: find.text(n)));
    await t.pumpAndSettle();
  }

  Future<void> ir(WidgetTester t, Widget w) async {
    t.state<NavigatorState>(find.byType(Navigator).first).push(
        MaterialPageRoute<void>(builder: (_) => w));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('hoje', (t) async {
    await abrir(t, altura: 2100);
    await foto(t, '01_hoje');
  });
  testWidgets('treino', (t) async {
    await abrir(t, altura: 1500);
    await aba(t, 'Treino');
    await foto(t, '02_evolucao');
    for (final (i, n) in ['Recordes', 'Corpo', 'Exercícios'].indexed) {
      await t.tap(find.descendant(
          of: find.byType(TabBar), matching: find.text(n)));
      await t.pumpAndSettle();
      await foto(t, '0${i + 3}_${n.toLowerCase().replaceAll('í', 'i')}');
    }
  });
  testWidgets('tarefas', (t) async {
    await abrir(t, altura: 1100);
    await aba(t, 'Tarefas');
    await foto(t, '06_tarefas');
    await t.tap(find.text('Metas'));
    await t.pumpAndSettle();
    await foto(t, '07_metas');
    await t.tap(find.text('Calendário'));
    await t.pumpAndSettle();
    await foto(t, '07b_calendario');
    await t.tap(find.text('Estudos'));
    await t.pumpAndSettle();
    await foto(t, '28_estudos');
  });
  testWidgets('finanças', (t) async {
    await abrir(t, altura: 2300);
    await aba(t, 'Finanças');
    await foto(t, '08_financas');
    await t.tap(find.text('Lançar'));
    await t.pumpAndSettle();
    await foto(t, '08b_gasto_rapido');
    await t.tapAt(const Offset(200, 60));
    await t.pumpAndSettle();
    for (final (n, f) in [
      ('Extrato', '08c_extrato'),
      ('Contas', '08d_contas'),
      ('Planejar', '08e_planejar'),
    ]) {
      await guia(t, n);
      await foto(t, f);
    }
    await guia(t, 'Resumo');
    await t.tap(find.byTooltip('Próximo mês'));
    await t.pumpAndSettle();
    await foto(t, '09_financas_mes_seguinte');
  });
  testWidgets('mês negativo', (t) async {
    final f = a.dados.financas;
    f.contas.first.saldoInicial = -30000;
    f.fixas.firstWhere((x) => x.entrada).valor = 150000;
    await abrir(t, altura: 1150);
    await aba(t, 'Finanças');
    await t.tap(find.byTooltip('Próximo mês'));
    await t.pumpAndSettle();
    await foto(t, '34_negativo_acumula');
    await t.tap(find.text('Se pagar'));
    await t.pumpAndSettle();
    await foto(t, '34b_negativo_paga');
    await t.tap(find.byTooltip('Mês anterior'));
    await t.pumpAndSettle();
    await foto(t, '34c_negativo_mes_atual');
  });
  /// Preenche as linhas que existem na tela de parcelas em lote.
  Future<void> lote(WidgetTester t, List<List<String>> linhas) async {
    const rotulos = ['Nome da compra', 'Valor de cada parcela', 'Está na', 'Total'];
    for (final (i, l) in linhas.indexed) {
      if (i > 0) {
        await t.ensureVisible(find.text('Mais uma compra'));
        await t.pumpAndSettle();
        await t.tap(find.text('Mais uma compra'));
        await t.pumpAndSettle();
      }
      for (final (j, r) in rotulos.indexed) {
        await t.enterText(find.widgetWithText(TextField, r).at(i), l[j]);
      }
      await t.pumpAndSettle();
    }
  }

  Future<void> simular(WidgetTester t, String valor) async {
    await t.enterText(find.byType(TextField).first, valor);
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Simular'));
    await t.pumpAndSettle();
    await t.tap(find.text('Simular'));
    await t.pumpAndSettle();
  }

  void apertar() {
    final f = a.dados.financas;
    f.contas.first.saldoInicial = -30000;
    f.fixas.firstWhere((x) => x.entrada).valor = 150000;
  }

  Lancamento dividido() => Lancamento(
      id: 'd0',
      tipo: TipoLancamento.saida,
      descricao: 'Churrasco de sábado',
      valor: 24000,
      dia: chaveDia(DateTime.now()),
      cartaoId: 'k',
      categoria: 'Lazer',
      parcelas: 2,
      divisao: 'igual',
      partes: {'Bruno': 0, 'Carla': 0});

  /// Bruno deve 4 parcelas e já pagou uma parte; Carla deve um jantar.
  void dividir() {
    final hoje = chaveDia(DateTime.now());
    a.dados.financas.lancamentos.addAll([
      Lancamento(
          id: 'd1',
          tipo: TipoLancamento.saida,
          descricao: 'Tênis do Bruno',
          valor: 40000,
          dia: hoje,
          cartaoId: 'k',
          categoria: 'Roupas',
          parcelas: 4,
          divisao: 'toda',
          partes: {'Bruno': 0}),
      Lancamento(
          id: 'd2',
          tipo: TipoLancamento.saida,
          descricao: 'Jantar',
          valor: 9000,
          dia: hoje,
          contaId: 'c',
          categoria: 'Comida fora',
          divisao: 'igual',
          partes: {'Carla': 0}),
      Lancamento(
          id: 'd3',
          tipo: TipoLancamento.entrada,
          descricao: 'Bruno pagou',
          valor: 3000,
          dia: hoje,
          contaId: 'c',
          categoria: 'Reembolso',
          pessoa: 'Bruno'),
    ]);
  }

  testWidgets('divisão de gastos', (t) async {
    await abrir(t, altura: 1550);
    await ir(t, FormLancamento(armazem: a, rascunho: dividido()));
    await foto(t, '40_dividir_gasto');
    dividir();
    await abrir(t, altura: 1100);
    await ir(t, TelaDivisao(armazem: a));
    await foto(t, '41_divisao');
  });
  testWidgets('hoje do seu jeito e widget', (t) async {
    await abrir(t, altura: 1450);
    await ir(t, TelaAjustarHoje(armazem: a));
    await foto(t, '42_ajustar_hoje');
    await ir(t, TelaWidget(armazem: a));
    await foto(t, '44_widget_config');
    // Dinheiro e água no alto, sem conselhos nem treino extra.
    a.perfil!
      ..blocosOrdem = ['saldo', 'objetivo', 'agua', 'treino', 'tarefas']
      ..blocosLigados = {
        'saldo': true,
        'objetivo': true,
        for (final x in ['semana', 'direcao', 'extra', 'feito', 'sono'])
          x: false,
      };
    t.state<NavigatorState>(find.byType(Navigator).first)
        .popUntil((r) => r.isFirst);
    await a.salvar();
    await t.pumpAndSettle();
    await foto(t, '43_hoje_personalizada');
  });
  testWidgets('parcelas em lote, simulador e avisos', (t) async {
    await abrir(t, altura: 1300);
    await ir(t, TelaParcelasLote(armazem: a, cartaoId: 'k'));
    await lote(t, [
      ['Tênis', '27', '3', '12'],
      ['Celular', '149,90', '5', '10'],
      ['Curso', '89', '1', '6'],
    ]);
    await foto(t, '35_parcelas_lote');
    await abrir(t, altura: 1700);
    await ir(t, TelaSimulador(armazem: a));
    await simular(t, '6000');
    expect(find.textContaining('Fica negativo em'), findsOneWidget);
    await foto(t, '36_simulador');
    a.perfil!
      ..lembrete = true
      ..aguaAviso = true
      ..avisoFatura = true;
    await ir(t, TelaLembrete(armazem: a));
    await foto(t, '38_avisos');
  });
  testWidgets('plano para sair do negativo', (t) async {
    await abrir(t, altura: 2000);
    await ir(t, TelaPlanoNegativo(armazem: a));
    expect(find.text('Nenhum mês negativo à vista'), findsOneWidget);
    await foto(t, '37b_plano_sem_negativo');
  });
  testWidgets('plano com mês negativo', (t) async {
    apertar();
    await abrir(t, altura: 2400);
    await ir(t, TelaPlanoNegativo(armazem: a));
    expect(find.textContaining('Fica negativo em'), findsOneWidget);
    await foto(t, '37_plano_negativo');
  });
  testWidgets('telas de finanças', (t) async {
    await abrir(t, altura: 1200);
    final c = a.dados.financas.cartoes.first;
    await ir(t, TelaFatura(armazem: a, cartao: c, mes: c.desde + 1));
    await foto(t, '10_fatura');
    await ir(t, FormLancamento(armazem: a, cartaoId: 'k'));
    await foto(t, '11_lancar');
    await t.enterText(find.byType(TextField).first, '27');
    await t.ensureVisible(find.byType(DropdownMenu<int>));
    await t.tap(find.byType(DropdownMenu<int>));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Em 12 vezes').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Em 12 vezes').last);
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('De cada parcela'));
    await t.tap(find.text('De cada parcela'));
    await t.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      await t.ensureVisible(find.byTooltip('Próxima parcela'));
      await t.tap(find.byTooltip('Próxima parcela'));
      await t.pumpAndSettle();
    }
    await foto(t, '11b_parcelas');
    await ir(t, FormFixa(armazem: a, fixa: a.dados.financas.fixas[2]));
    await foto(t, '12_emprestimo');
    await ir(t, TelaFixas(armazem: a));
    await foto(t, '13_fixas');
    await ir(t, FormCartao(armazem: a));
    await foto(t, '14_cartao');
    await ir(t, TelaAno(armazem: a));
    await foto(t, '14b_ano');
    await ir(t, TelaDividas(armazem: a));
    await foto(t, '14c_dividas');
    await ir(
        t,
        TelaCategoria(
            armazem: a, categoria: 'Mercado', mes: mesDe(DateTime.now())));
    await foto(t, '14d_categoria');
  });
  testWidgets('treino guiado e trilha', (t) async {
    await abrir(t, altura: 1000);
    await ir(t, TelaTrilha(armazem: a));
    await foto(t, '15_trilha');
    await ir(
        t,
        TelaTreinoGuiado(
            armazem: a,
            treino: a.motor.montar(TipoTreino.academia, DateTime.now())));
    await foto(t, '16a_contagem');
    await t.tap(find.text('Começar agora'));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Pular'));
    await t.pump(const Duration(milliseconds: 300));
    await foto(t, '16_guiado');
    await t.tap(find.text('Série feita'));
    await t.pump(const Duration(milliseconds: 300));
    await foto(t, '16b_descanso');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1)); // a voz termina
  });
  testWidgets('sono, água e configurações', (t) async {
    await abrir(t, altura: 1300);
    for (final (w, f) in [
      (TelaConfiguracoes(armazem: a) as Widget, '17b_configuracoes'),
      (TelaPersonagem(armazem: a), '17c_personagem'),
      (TelaPlano(armazem: a), '17d_plano'),
      (TelaVoz(armazem: a), '17e_voz'),
      (TelaSono(armazem: a), '20_sono'),
      (TelaAgua(armazem: a), '21_agua'),
    ]) {
      await ir(t, w);
      await foto(t, f);
    }
  });
  testWidgets('semana, avisos, objetivos e conferência', (t) async {
    await abrir(t, altura: 1300);
    final c = a.dados.financas.cartoes.first;
    for (final (w, f) in [
      (TelaSemana(armazem: a) as Widget, '23_semana'),
      (TelaLembrete(armazem: a), '24_avisos'),
      (TelaCategorias(armazem: a), '26_categorias'),
      (TelaMetaCorrida(armazem: a), '29_meta_corrida'),
    ]) {
      await ir(t, w);
      await foto(t, f);
    }
    await ir(t, TelaFatura(armazem: a, cartao: c, mes: c.desde + 1));
    await t.tap(find.byTooltip('Conferir com o banco'));
    await t.pumpAndSettle();
    await t.tap(find.byType(Checkbox).first);
    await t.enterText(find.byType(TextField), '300');
    await t.pumpAndSettle();
    await foto(t, '27_conferir');
  });
  testWidgets('guardar no objetivo', (t) async {
    await abrir(t, altura: 1300);
    await aba(t, 'Finanças');
    await guia(t, 'Planejar');
    final botao = find.text('Guardar ou retirar').last;
    await t.ensureVisible(botao);
    await t.pumpAndSettle();
    await t.tap(botao);
    await t.pumpAndSettle();
    await foto(t, '25_guardar');
  });
  testWidgets('questionário', (t) async {
    SharedPreferences.setMockInitialValues({});
    a = await Armazem.abrir();
    await abrir(t, altura: 900);
    await foto(t, '00_questionario');
  });
  testWidgets('bonecos', (t) async {
    t.view.devicePixelRatio = 1.5;
    t.view.physicalSize = const Size(1000 * 1.5, 640 * 1.5);
    addTearDown(t.view.reset);
    const anims = [
      'agachamento', 'flexao', 'correr', 'barra', 'prancha', 'supino', //
      'desenvolvimento', 'ponte', 'afundo', 'remada', 'polichinelo', 'puxada',
    ];
    for (final b in Brightness.values) {
      await t.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: criarTema(b, 'pista'),
        home: Scaffold(
          body: Wrap(
            children: [
              for (final (i, x) in anims.indexed)
                for (final f in [false, true])
                  Padding(
                    padding: const EdgeInsets.all(6),
                    child: SizedBox(
                        width: 150,
                        child: Boneco(x,
                            parado: true,
                            visual: Visual(
                                feminino: f, pele: i % 5, cabelo: i % 5))),
                  ),
            ],
          ),
        ),
      ));
      await t.pumpAndSettle();
      await foto(
          t, b == Brightness.light ? '22_bonecos' : '22b_bonecos_escuro');
    }
  });
  testWidgets('corrida e mapa', (t) async {
    await abrir(t, altura: 1050);
    final s = a.dados.sessoes.lastWhere((s) => s.pontosGps.contains(';'));
    await ir(t, TelaCorrida(sessao: s, armazem: a));
    await foto(t, '30_corrida');

    final png = (await t.runAsync(_quadroFalso))!;
    await ir(
        t,
        Scaffold(
          appBar: AppBar(title: const Text('Corrida com ruas')),
          body: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              TrajetoNoMapa(s.pontosGps,
                  parciais: s.parciais, buscar: (_) async => png),
              const SizedBox(height: 10),
              const LegendaTrajeto(porRitmo: true, noMapa: true),
            ],
          ),
        ));
    // Decodificar imagem é trabalho de verdade, fora do relógio do teste.
    for (var i = 0; i < 20; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)));
      await t.pump();
    }
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await foto(t, '30b_corrida_ruas');
  });
  testWidgets('estudos no hoje e no calendário', (t) async {
    final hoje = DateTime.now();
    final e = a.dados.estudos;
    e.provas.add(Prova(
        id: 'p2',
        nome: 'Simulado de redes',
        dia: chaveDia(hoje),
        materiaId: 'm2'));
    await abrir(t, altura: 2200);
    await foto(t, '31_hoje_estudos');
    await aba(t, 'Tarefas');
    await t.tap(find.text('Calendário'));
    await t.pumpAndSettle();
    await foto(t, '32_calendario_estudos');
  });
  testWidgets('meta de corrida no meio do plano', (t) async {
    a.perfil!
      ..metaInicio = 1.2
      ..metaDesde = chaveDia(maisDias(DateTime.now(), -35));
    await abrir(t, altura: 1500);
    await ir(t, TelaMetaCorrida(armazem: a));
    await foto(t, '33_meta_semana');
  });
  // Aqui e não em test/, porque só aqui a letra tem a largura de verdade.
  testWidgets('letra grande em tela estreita não estoura', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 3000);
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final erros = <String>[];
    var onde = 'Hoje';
    final antes = FlutterError.onError;
    FlutterError.onError = (d) {
      final lugar = RegExp(r'[\w/]+\.dart:\d+:\d+').firstMatch('$d')?[0];
      erros.add('$onde: ${d.exceptionAsString().split('\n').first} $lugar');
    };
    try {
      await t.pumpWidget(MeuApp(armazem: a));
      await t.pumpAndSettle();
      for (final n in ['Treino', 'Tarefas', 'Finanças', 'Perfil']) {
        onde = n;
        await aba(t, n);
        final abas = switch (n) {
          'Treino' => ['Recordes', 'Corpo', 'Exercícios'],
          'Finanças' => ['Extrato', 'Contas', 'Planejar'],
          _ => const <String>[],
        };
        for (final x in abas) {
          onde = '$n, $x';
          final f =
              find.descendant(of: find.byType(TabBar), matching: find.text(x));
          await t.ensureVisible(f);
          await t.pumpAndSettle();
          await guia(t, x);
        }
        if (n == 'Tarefas') {
          for (final x in ['Metas', 'Calendário', 'Estudos']) {
            onde = '$n, $x';
            await t.ensureVisible(find.text(x).first);
            await t.pumpAndSettle();
            await t.tap(find.text(x).first);
            await t.pumpAndSettle();
          }
        }
      }
      final f = a.dados.financas;
      final c = f.cartoes.first;
      final corrida =
          a.dados.sessoes.lastWhere((s) => s.pontosGps.contains(';'));
      for (final w in <Widget>[
        TelaConfiguracoes(armazem: a),
        TelaDadosPessoais(armazem: a),
        TelaPersonagem(armazem: a),
        TelaPlano(armazem: a),
        TelaEquipamento(armazem: a),
        TelaVoz(armazem: a),
        TelaMapa(armazem: a),
        TelaLembrete(armazem: a),
        TelaWidget(armazem: a),
        TelaAjustarHoje(armazem: a),
        TelaDivisao(armazem: a),
        TelaSeguranca(armazem: a),
        TelaAtualizacoes(armazem: a),
        TelaSono(armazem: a),
        TelaAgua(armazem: a),
        TelaSemana(armazem: a),
        TelaTrilha(armazem: a),
        TelaMetaCorrida(armazem: a),
        TelaCorrida(sessao: corrida, armazem: a),
        TelaFatura(armazem: a, cartao: c, mes: c.desde),
        TelaFixas(armazem: a),
        TelaAno(armazem: a),
        TelaDividas(armazem: a),
        TelaCategorias(armazem: a),
        TelaCategoria(
            armazem: a, categoria: 'Mercado', mes: mesDe(DateTime.now())),
        FormLancamento(armazem: a, cartaoId: 'k'),
        FormFixa(armazem: a),
        FormCartao(armazem: a),
        FormConta(armazem: a),
        FormObjetivo(armazem: a),
        TelaParcelasLote(armazem: a),
        TelaSimulador(armazem: a),
        TelaPlanoNegativo(armazem: a),
      ]) {
        onde = '${w.runtimeType}';
        final nav = t.state<NavigatorState>(find.byType(Navigator).first);
        await ir(t, w);
        nav.pop();
        await t.pump();
        await t.pump(const Duration(seconds: 1));
      }
      // As mesmas telas com conteúdo, que é quando o texto cresce.
      onde = 'Parcelas em lote preenchida';
      await ir(t, TelaParcelasLote(armazem: a, cartaoId: 'k'));
      await lote(t, [
        ['Geladeira da cozinha nova', '1.249,90', '13', '12'],
        ['Tênis', '27', '3', '12'],
      ]);
      await t.tap(find.text('Salvar todas'));
      await t.pumpAndSettle();
      onde = 'Simulador com resultado';
      await ir(t, TelaSimulador(armazem: a));
      await simular(t, '12000');
      dividir();
      onde = 'Divisão com pessoas';
      await ir(t, TelaDivisao(armazem: a));
      for (final x in ['O que falta (4)', 'Já te pagou ${reais(3000)}']) {
        await t.ensureVisible(find.text(x));
        await t.pumpAndSettle();
        await t.tap(find.text(x));
        await t.pumpAndSettle();
      }
      onde = 'Lançamento dividido';
      await ir(t, FormLancamento(armazem: a, rascunho: dividido()));
      onde = 'Hoje com todos os blocos';
      t.state<NavigatorState>(find.byType(Navigator).first)
          .popUntil((r) => r.isFirst);
      await t.pumpAndSettle();
      a.perfil!.blocosLigados = {for (final b in blocosHoje) b.id: true};
      await aba(t, 'Hoje');
      onde = 'Plano com mês negativo';
      apertar();
      await ir(t, TelaPlanoNegativo(armazem: a));
    } finally {
      FlutterError.onError = antes;
    }
    expect(erros, isEmpty, reason: erros.join('\n'));
  });
  testWidgets('perfil e escuro', (t) async {
    await abrir(t, altura: 2600);
    await aba(t, 'Perfil');
    await foto(t, '17_perfil');
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    await t.pumpAndSettle();
    await aba(t, 'Finanças');
    await foto(t, '18_escuro_financas');
    await aba(t, 'Hoje');
    await foto(t, '19_escuro_hoje');
  });
}
