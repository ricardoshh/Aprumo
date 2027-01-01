import 'package:flutter_test/flutter_test.dart';
import 'package:aprumo/estudos.dart';
import 'package:aprumo/financas.dart';
import 'package:aprumo/modelos.dart';
import 'package:aprumo/motor.dart';
import 'package:aprumo/semana.dart';

final sexta = DateTime(2027, 1, 15); // a semana vai de 11 a 17

Motor criar({Map<int, Set<TipoTreino>>? plano}) => Motor(Dados(
      perfil: Perfil(
        nome: 'Ana',
        nascimento: '1995-03-10',
        alturaCm: 180,
        equipamentos: {'rua'},
        restricoes: {},
        alertaMedico: false,
        plano: plano ??
            {
              for (final i in [1, 3, 5]) i: {TipoTreino.corrida},
            },
        minutos: 30,
        criadoEm: '2026-12-28',
      )..metaAgua = 2000,
      pesos: [const Peso('2026-12-28', 80)],
    ));

Sessao treino(String dia, int min, {double km = 0}) => Sessao(
    dia: dia,
    tipo: TipoTreino.corrida,
    titulo: 'Corrida',
    minutos: min,
    pontos: 0,
    esforco: 6,
    razao: 1,
    km: km);

Lancamento gasto(String dia, int valor,
        {TipoLancamento tipo = TipoLancamento.saida,
        String? cartao,
        int parcelas = 1,
        String? objetivo}) =>
    Lancamento(
        id: '$dia$valor',
        tipo: tipo,
        descricao: 'X',
        valor: valor,
        dia: dia,
        contaId: cartao == null ? 'c' : null,
        cartaoId: cartao,
        parcelas: parcelas,
        objetivoId: objetivo);

void main() {
  Motor cheia() {
    final m = criar();
    m.d.sessoes.addAll([
      treino('2027-01-04', 20),
      treino('2027-01-11', 30, km: 3),
      treino('2027-01-13', 40, km: 4.5),
    ]);
    m.d.diario.addAll({
      '2027-01-11': Diario(sono: 3, sonoMin: 450, goles: [1000, 1000]),
      '2027-01-12': Diario(sono: 2, sonoMin: 420, goles: [500]),
      '2027-01-10': Diario(sono: 1, sonoMin: 300, goles: [2500]),
    });
    m.d.tarefas.add(Tarefa(
        id: 't',
        titulo: 'Ler',
        dia: '2027-01-01',
        repete: 'diaria',
        feitas: ['2027-01-10', '2027-01-11', '2027-01-12']));
    m.d.financas.lancamentos.addAll([
      gasto('2027-01-10', 9000), // domingo: semana anterior
      gasto('2027-01-12', 5000),
      gasto('2027-01-14', 30000, cartao: 'k', parcelas: 3),
      gasto('2027-01-13', 10000, objetivo: 'o'),
      gasto('2027-01-12', 80000, tipo: TipoLancamento.entrada),
      gasto('2027-01-16', 7777), // ainda não chegou
    ]);
    m.d.financas.fixas.addAll([
      Fixa(
          id: 'a',
          entrada: false,
          descricao: 'Luz',
          valor: 6000,
          diaDoMes: 10,
          contaId: 'c',
          inicio: mesDe(sexta),
          pagos: {mesDe(sexta): const Pagamento('2027-01-12', 7000, 'c')}),
      Fixa(
          id: 's',
          entrada: true,
          descricao: 'Salário',
          valor: 300000,
          diaDoMes: 12,
          contaId: 'c',
          inicio: mesDe(sexta),
          pagos: {mesDe(sexta): const Pagamento('2027-01-12', 300000, 'c')}),
    ]);
    return m;
  }

  test('conta a semana em curso só até hoje', () {
    final s = Semana(cheia(), sexta);
    expect([chaveDia(s.ini), chaveDia(s.fim), s.emCurso],
        ['2027-01-11', '2027-01-17', true]);
    expect([s.sessoes.length, s.minutos, s.km], [2, 70, 7.5]);
    // Segunda e quarta; a sexta de hoje ainda não conta como falta.
    expect([s.diasFeitos, s.diasPrevistos], [2, 2]);
    expect([s.sono, s.agua, s.diasMetaAgua], [435, 1250, 1]);
    expect(s.tarefas, 2);
    expect(s.minutosPorDia, [30, 0, 40, 0, 0, 0, 0]);
    expect(s.vazia, isFalse);
  });

  test('treinar hoje passa a contar', () {
    final m = cheia()..d.sessoes.add(treino('2027-01-15', 25));
    final s = Semana(m, sexta);
    expect([s.diasFeitos, s.diasPrevistos], [3, 3]);
  });

  test('gasto pela data da compra, sem objetivo nem entrada', () {
    final s = Semana(cheia(), sexta);
    expect(s.gasto, 5000 + 30000 + 7000);
    expect(s.anterior.gasto, 9000);
  });

  test('estudo da semana, sem domingo passado nem dias futuros', () {
    final m = criar();
    m.d.estudos.registros.addAll([
      for (final (dia, min) in [
        ('2027-01-10', 30),
        ('2027-01-11', 50),
        ('2027-01-15', 45),
        ('2027-01-16', 99),
      ])
        RegistroEstudo(id: dia, materiaId: 'm', dia: dia, minutos: min),
    ]);
    final s = Semana(m, sexta);
    expect([s.estudo, s.anterior.estudo], [95, 30]);
    expect(s.vazia, isFalse);
    expect(s.frase, contains('estudou 1 h 35'));
  });

  test('semana anterior', () {
    final a = Semana(cheia(), sexta).anterior;
    expect([chaveDia(a.ini), a.emCurso], ['2027-01-04', false]);
    expect([a.minutos, a.diasFeitos, a.diasPrevistos], [20, 1, 3]);
    expect([a.sono, a.agua, a.diasMetaAgua, a.tarefas], [300, 2500, 1, 1]);
  });

  test('frase do aviso', () {
    final m = cheia();
    expect(Semana(m, sexta).frase,
        r'Treinou em 2 de 2 dias, dormiu 7 h 15 em média, gastou R$ 420,00');
    m.d.financas.ocultar = true;
    expect(Semana(m, sexta).frase,
        'Treinou em 2 de 2 dias, dormiu 7 h 15 em média');
    expect(Semana(criar(), sexta).vazia, isTrue);
    expect(Semana(criar(), sexta).frase, '');
    final livre = criar(plano: {})..d.sessoes.add(treino('2027-01-12', 30));
    expect(Semana(livre, sexta).frase, '1 treino');
  });

  group('foco da próxima semana', () {
    Motor bem() => criar()
      ..d.sessoes.addAll([treino('2027-01-11', 30), treino('2027-01-13', 30)]);
    String foco(Motor m) => Semana(m, sexta).proximoFoco;

    test('treino vem primeiro', () {
      final m = criar()
        ..d.diario['2027-01-11'] = Diario(sono: 1, sonoMin: 300);
      expect(foco(m), startsWith('Treino: faltaram 2 dias'));
    });
    test('sono curto', () {
      final m = bem()
        ..d.diario['2027-01-11'] =
            Diario(sono: 1, sonoMin: 390, goles: [100]);
      expect(foco(m), startsWith('Sono: sua média foi 6 h 30'));
    });
    test('água abaixo da meta', () {
      final m = bem()
        ..d.diario.addAll({
          '2027-01-11': Diario(sono: 3, sonoMin: 480, goles: [2000]),
          '2027-01-12': Diario(goles: [500]),
          '2027-01-13': Diario(goles: [500]),
        });
      expect(foco(m), startsWith('Água: bateu a meta em 1 de 3 dias'));
    });
    test('gasto bem maior que o da semana anterior', () {
      final m = bem()
        ..d.financas.lancamentos.addAll(
            [gasto('2027-01-05', 10000), gasto('2027-01-12', 14000)]);
      expect(foco(m), startsWith(r'Dinheiro: gastou R$ 40,00 a mais'));
      m.d.financas.ocultar = true;
      expect(foco(m), startsWith('Dinheiro: gastou mais que'));
      m.d.financas.lancamentos.last.valor = 13000; // 30% não passa de 30%
      expect(foco(m), startsWith('Mantenha'));
    });
    test('sem nada anotado e semana boa', () {
      expect(foco(criar(plano: {})), startsWith('Registre'));
      expect(foco(bem()), startsWith('Mantenha'));
    });
  });
}
