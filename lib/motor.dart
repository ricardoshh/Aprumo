import 'dart:math' as math;

import 'catalogo.dart';
import 'corrida.dart';
import 'modelos.dart';
import 'recompensas.dart';

/// Motor local: monta o treino, aprende com o resultado e dá direções.
/// Não usa internet. O aprendizado é um controle por exercício: compara o
/// planejado com o feito e com o esforço sentido, e corrige a estimativa.
/// Erros repetidos na mesma direção aceleram a correção; erros que alternam
/// de lado a deixam mais cautelosa.
class Motor {
  final Dados d;

  /// Mudança pedida só para hoje.
  final Ajuste? ajuste;
  Motor(this.d, {this.ajuste});

  Perfil get p => d.perfil!;

  // ------------------------------------------------------------ contexto

  double get imc {
    if (d.pesos.isEmpty || d.perfil == null) return 0;
    final m = p.alturaCm / 100;
    return d.pesos.last.kg / (m * m);
  }

  Set<String> restricoes(DateTime hoje) {
    final r = {...p.restricoes, ...p.doresAtivas(hoje)};
    if (imc >= 30 ||
        p.alertaMedico ||
        r.contains('joelho') ||
        r.contains('tornozelo')) {
      r.add('impacto');
    }
    return r;
  }

  bool get modoLeve => p.alertaMedico;

  Ajuste? _ajusteDe(DateTime hoje) =>
      ajuste != null && ajuste!.dia == chaveDia(hoje) ? ajuste : null;

  /// Noite ruim: a pessoa disse, ou dormiu menos de 5 horas.
  bool dormiuMal(DateTime hoje) {
    final x = d.diario[chaveDia(hoje)];
    return x != null && (x.sono == 1 || (x.sonoMin > 0 && x.sonoMin < 300));
  }

  /// Água do dia em ml. São 35 ml por quilo; do peso acima do IMC 25 só um
  /// quarto conta, porque gordura guarda pouca água. Dia de treino soma 500.
  int metaAgua(DateTime dia) {
    if (p.metaAgua > 0) return p.metaAgua;
    final kg = d.pesos.isEmpty ? 70.0 : d.pesos.last.kg;
    final m = p.alturaCm / 100;
    final teto = 25 * m * m;
    final base = kg <= teto ? kg : teto + (kg - teto) * 0.25;
    final treina = !modoLeve &&
        tiposDoDia(dia).any((t) => t != TipoTreino.recuperacao);
    final ml = (base * 35 + (treina ? 500 : 0)).clamp(1500, 4000);
    return (ml / 50).round() * 50;
  }

  /// Motivo mais citado nas noites ruins dos últimos 14 dias.
  String? motivoDoSono(DateTime hoje) {
    final n = <String, int>{};
    for (var i = 0; i < 14; i++) {
      final x = d.diario[chaveDia(maisDias(hoje, -i))];
      if (x == null || x.sono != 1) continue;
      for (final m in x.motivos) {
        n[m] = (n[m] ?? 0) + 1;
      }
    }
    final l = n.entries.where((e) => e.value >= 2).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return l.isEmpty ? null : l.first.key;
  }

  /// -1 = mais leve, 0 = normal, 1 = mais forte.
  int energia(DateTime hoje) =>
      _ajusteDe(hoje)?.energia ?? (dormiuMal(hoje) ? -1 : 0);

  int minutosDe(DateTime hoje) => _ajusteDe(hoje)?.minutos ?? p.minutos;

  /// Três treinos seguidos no limite pedem um treino mais leve.
  bool precisaAliviar(DateTime hoje) {
    final ult = d.sessoes
        .where((s) =>
            s.tipo != TipoTreino.recuperacao &&
            diasEntre(DateTime.parse(s.dia), hoje) <= 7)
        .toList();
    if (ult.length < 3) return false;
    return ult.sublist(ult.length - 3).every((s) => s.esforco >= 9);
  }

  /// Pode ser feito hoje: tem equipamento, não força o que dói e a pessoa
  /// não tirou do plano.
  bool liberado(Exercicio e, DateTime hoje, Set<String> r) =>
      e.precisa.every(p.equipamentos.contains) &&
      e.evita.intersection(r).isEmpty &&
      !p.bloqueados.contains(e.id) &&
      (!modoLeve || e.nivel <= 2);

  List<Exercicio> _filtrar(Familia f, DateTime hoje, bool variante) {
    final r = restricoes(hoje);
    return catalogo
        .where((e) =>
            e.familia == f &&
            !e.carga &&
            e.variante == variante &&
            liberado(e, hoje, r))
        .toList()
      ..sort((a, b) => a.nivel.compareTo(b.nivel));
  }

  /// Caminho de evolução da família, do mais fácil ao mais difícil.
  List<Exercicio> escada(Familia f, DateTime hoje) => _filtrar(f, hoje, false);

  /// Exercícios da família para um treino. O principal volta pelo menos a
  /// cada dois treinos, e as variações de dificuldade parecida se revezam.
  List<Exercicio> rodizio(Familia f, int quantos, int giro, DateTime hoje) {
    final principal = atualDe(f, hoje);
    final ref = principal?.nivel ?? 1;
    final vars = _filtrar(f, hoje, true)
        .where((e) => (e.nivel - ref).abs() <= 2)
        .toList();
    if (principal == null) {
      return [
        for (var i = 0; i < math.min(quantos, vars.length); i++)
          vars[(giro + i) % vars.length],
      ];
    }
    if (vars.isEmpty) return [principal];
    if (quantos == 1) {
      return [giro.isEven ? principal : vars[(giro ~/ 2) % vars.length]];
    }
    return [
      principal,
      for (var i = 0; i < math.min(quantos - 1, vars.length); i++)
        vars[(giro + i) % vars.length],
    ];
  }

  /// Exercício atual da família; se estiver restrito hoje, o mais próximo.
  Exercicio? atualDe(Familia f, DateTime hoje) {
    final l = escada(f, hoje);
    if (l.isEmpty) return null;
    final guardado = exercicio(d.atual[f.name]);
    if (guardado == null) return l.first;
    var melhor = l.first;
    for (final e in l) {
      if (e.nivel <= guardado.nivel) melhor = e;
    }
    return melhor;
  }

  Capacidade cap(String chave, double padrao) =>
      d.capacidades.putIfAbsent(chave, () => Capacidade(padrao));

  // ----------------------------------------------------------- avaliação

  void aplicarAvaliacao(Avaliacao a) {
    // topo: o teste bateu no máximo do que ele mede; não rebaixa quem já
    // evoluiu para um exercício mais difícil.
    void define(Familia f, String id, double valor, {bool topo = false}) {
      final antes = exercicio(d.atual[f.name]);
      if (topo && antes != null && antes.nivel > exercicio(id)!.nivel) return;
      d.atual[f.name] = id;
      d.capacidades[id] = Capacidade(valor);
    }

    final fl = a.flexoes.toDouble();
    if (fl > 25) {
      define(Familia.empurrar, 'flexao_declinada', math.max(8.0, fl * 0.5),
          topo: true);
    } else if (fl >= 5) {
      define(Familia.empurrar, 'flexao', fl);
    } else if (fl >= 1) {
      define(Familia.empurrar, 'flexao_joelhos', 7 + fl);
    } else {
      define(Familia.empurrar, 'flexao_inclinada', 8);
    }

    if (p.equipamentos.contains('barra')) {
      if (a.barras >= 3) {
        define(Familia.puxar, 'barra_fixa', a.barras.toDouble());
      } else if (a.barras >= 1) {
        define(Familia.puxar, 'barra_supinada', a.barras + 1.0);
      } else {
        define(Familia.puxar, 'barra_suspensa', 20, topo: true);
      }
    } else if (p.equipamentos.contains('mochila')) {
      define(Familia.puxar, 'remada_mochila', 12);
    } else {
      define(Familia.puxar, 'superman', 12);
    }

    final ag = a.agachamentos.toDouble();
    if (ag > 40) {
      define(Familia.pernas, 'afundo', math.min(29.0, ag * 0.5), topo: true);
    } else if (ag >= 15) {
      define(Familia.pernas, 'agachamento', ag);
    } else {
      define(Familia.pernas, 'agachamento_cadeira', math.max(8.0, ag));
    }

    if (a.pranchaSeg >= 20) {
      define(Familia.core, 'prancha', math.min(74.0, a.pranchaSeg.toDouble()),
          topo: a.pranchaSeg >= 60);
    } else {
      define(Familia.core, 'inseto_morto', 12);
    }
    d.atual.putIfAbsent(Familia.quadril.name, () => 'ponte');
    d.atual.putIfAbsent(
        Familia.metabolico.name, () => fl >= 5 ? 'escalador' : 'marcha');

    d.capacidades['corrida'] = Capacidade(math.max(1, a.corridaMin).toDouble());
    cap('caminhada', 20);
    cap('cardio', 8);
  }

  // ---------------------------------------------------------- calendário

  /// Treinos previstos para o dia, na ordem de fazer. Vazio = descanso.
  List<TipoTreino> tiposDoDia(DateTime dia) {
    final s = p.plano[dia.weekday] ?? const <TipoTreino>{};
    return TipoTreino.values.where(s.contains).toList();
  }

  bool treinouEm(DateTime dia) {
    final k = chaveDia(dia);
    return d.sessoes.any((s) => s.dia == k);
  }

  Set<TipoTreino> feitosEm(DateTime dia) {
    final k = chaveDia(dia);
    return {
      for (final s in d.sessoes)
        if (s.dia == k) s.tipo,
    };
  }

  DateTime segundaDe(DateTime dia) => maisDias(dia, 1 - dia.weekday);

  /// Treinos previstos na semana. Na primeira, conta só a partir do dia em
  /// que a pessoa começou a usar o app.
  int previstosNaSemana(DateTime dia) {
    final inicio = DateTime.parse(p.criadoEm);
    var n = 0;
    for (var i = 0; i < 7; i++) {
      final x = maisDias(segundaDe(dia), i);
      if (diasEntre(inicio, x) >= 0) n += tiposDoDia(x).length;
    }
    return n;
  }

  /// Treinos da semana com pelo menos metade concluída.
  int feitosNaSemana(DateTime dia) {
    final ini = segundaDe(dia);
    return d.sessoes.where((s) {
      final n = diasEntre(ini, DateTime.parse(s.dia));
      return n >= 0 && n < 7 && s.razao >= 0.5;
    }).length;
  }

  // ------------------------------------------------------------- treinos

  Treino montar(TipoTreino tipo, DateTime hoje) {
    switch (tipo) {
      case TipoTreino.calistenia:
        return _calistenia(hoje);
      case TipoTreino.academia:
        return _academia(hoje);
      case TipoTreino.corrida:
        final dorPerna = p
            .doresAtivas(hoje)
            .any((x) => x == 'joelho' || x == 'tornozelo');
        if (!p.equipamentos.contains('rua')) return _cardioEmCasa(hoje);
        if (modoLeve || dorPerna) return _caminhada(hoje);
        return _corrida(hoje, restricoes(hoje).contains('impacto'));
      case TipoTreino.recuperacao:
        return _recuperacao();
    }
  }

  List<Passo> _aquecer() => [
        for (final a in aquecimento)
          Passo(
              tipo: TipoPasso.aquecer,
              titulo: a[0],
              detalhe: a[1],
              anim: a[2],
              segundos: 40),
      ];

  int metaPorSerie(Exercicio e, DateTime hoje) {
    final c = d.capacidades[e.id]?.valor ?? e.inicio;
    final en = energia(hoje);
    final fracao = modoLeve
        ? 0.5
        : en < 0
            ? 0.55
            : (precisaAliviar(hoje) ? 0.6 : (en > 0 ? 0.8 : 0.72));
    if (e.porTempo) {
      return math.max(10, ((c * fracao) / 5).round() * 5);
    }
    final n = math.max(1, (c * fracao).round());
    // Exercícios contados pelos dois lados precisam de número par.
    const pares = {
      'afundo',
      'bulgaro',
      'ponte_unilateral',
      'inseto_morto',
      'afundo_reverso',
      'subida_degrau',
      'nadador',
      'bicicleta',
      'toque_ombro',
      'ponte_marcha',
    };
    return pares.contains(e.id) && n.isOdd ? n + 1 : n;
  }

  /// Alterna parte de cima e pernas quando há calistenia 4 vezes ou mais por
  /// semana, para cada músculo ter folga. A pessoa pode forçar um dos dois.
  bool get alterna =>
      p.divisao == 'alternado' ||
      (p.divisao == 'auto' && p.vezesNaSemana(TipoTreino.calistenia) >= 4);

  Treino _calistenia(DateTime hoje) {
    final min = minutosDe(hoje);
    final en = energia(hoje);
    final qtd = min <= 15 ? 3 : min <= 20 ? 4 : (min <= 30 ? 5 : 6);
    var series = p.series > 0
        ? p.series
        : (min <= 20 ? 2 : (min <= 30 ? 3 : (min <= 45 ? 4 : 5)));
    final aliviar = precisaAliviar(hoje);
    if (aliviar || modoLeve) series = math.max(2, series - 1);

    final n =
        d.sessoes.where((s) => s.tipo == TipoTreino.calistenia).length;
    // Os primeiros treinos entram com menos séries, para o corpo se adaptar.
    final comeco = p.series == 0 ? (n < 2 ? 2 : (n < 4 ? 1 : 0)) : 0;
    series = (series - comeco + en).clamp(2, 6);
    final String foco;
    final List<Familia> vagas;
    final int giro;
    if (!alterna) {
      foco = 'Corpo todo';
      vagas = Familia.values;
      giro = n;
    } else {
      giro = n ~/ 2;
      if (n.isEven) {
        foco = 'Parte de cima';
        vagas = const [
          Familia.empurrar,
          Familia.puxar,
          Familia.empurrar,
          Familia.puxar,
          Familia.core,
          Familia.metabolico,
        ];
      } else {
        foco = 'Pernas e abdômen';
        vagas = const [
          Familia.pernas,
          Familia.quadril,
          Familia.pernas,
          Familia.core,
          Familia.quadril,
          Familia.metabolico,
        ];
      }
    }
    final usados = <Exercicio>[];
    final vez = <Familia, int>{};
    for (final f in vagas.take(qtd)) {
      if (modoLeve && f == Familia.metabolico) continue;
      final k = vez[f] ?? 0;
      vez[f] = k + 1;
      // Cada família começa o rodízio num ponto, para variar o treino todo.
      final total = vagas.take(qtd).where((x) => x == f).length;
      final l = rodizio(f, total, giro + (alterna ? 0 : f.index), hoje);
      if (k < l.length) usados.add(l[k]);
    }

    final passos = <Passo>[..._aquecer()];
    for (var i = 0; i < usados.length; i++) {
      final e = usados[i];
      final meta = metaPorSerie(e, hoje);
      for (var s = 1; s <= series; s++) {
        passos.add(Passo(
          tipo: TipoPasso.exercicio,
          titulo: e.nome,
          detalhe: 'Série $s de $series',
          segundos: e.porTempo ? meta : 0,
          reps: e.porTempo ? 0 : meta,
          exercicioId: e.id,
          anim: e.anim,
        ));
        final ultimo = i == usados.length - 1 && s == series;
        if (!ultimo) {
          passos.add(Passo(
            tipo: TipoPasso.descanso,
            titulo: 'Descanso',
            detalhe: s < series
                ? 'Depois: ${e.nome}, série ${s + 1}'
                : 'Depois: ${usados[i + 1].nome}',
            anim: s < series ? e.anim : usados[i + 1].anim,
            segundos: p.descanso > 0
                ? p.descanso
                : (modoLeve ? 90 : (e.familia == Familia.core ? 45 : 60)),
          ));
        }
      }
    }
    return Treino(
      tipo: TipoTreino.calistenia,
      titulo: 'Calistenia',
      resumo: '$foco${aliviar || en < 0 ? ', mais leve' : (comeco > 0 ? ', adaptação' : '')}. '
          '${usados.length} exercícios, $series séries',
      leve: en < 0,
      passos: passos,
    );
  }

  Passo _correr(int s, String titulo, String detalhe) => Passo(
      tipo: TipoPasso.correr,
      titulo: titulo,
      detalhe: detalhe,
      anim: 'correr',
      segundos: s);

  Passo _andar(int s, String titulo, String detalhe) => Passo(
      tipo: TipoPasso.caminhar,
      titulo: titulo,
      detalhe: detalhe,
      anim: 'andar',
      segundos: s);

  static const _ritmoLeve = 'Ritmo em que você ainda consegue conversar.';

  /// O treino mais longo da semana, rumo à meta de corrida.
  Treino _longo(DateTime hoje) {
    final en = energia(hoje);
    final rit = this.ritmoMedido(hoje) ?? ritmoPadrao;
    final plano = this.alvoDoLongo(hoje);
    var km = plano * (en < 0 ? 0.7 : precisaAliviar(hoje) ? 0.8 : 1);
    final limite = math.max(8.0, minutosDe(hoje) - 10.0);
    final cortado = km * rit / 60 > limite + 0.5;
    if (cortado) km = limite * 60 / rit;
    final seg = math.max(60, (km * rit / 30 + 1e-6).floor() * 30);
    final meio = [
      _correr(seg, 'Corra sem parar', '${kmCurto(km)}. $_ritmoLeve'),
    ];
    // Longo ainda curto: completa com blocos leves.
    if (seg < 720) {
      final bloco = (seg / 60).round().clamp(2, 8) * 30;
      for (var i = 1; i <= 3; i++) {
        if ((seg + i * (bloco + 120)) / 60 > limite) break;
        meio
          ..add(_andar(120, 'Caminhe', 'Recupere o fôlego andando.'))
          ..add(_correr(bloco, 'Corra leve', 'Só para completar. $_ritmoLeve'));
      }
    }
    return _treinoCorrida(
        '$tituloLongo: ${kmCurto(km)}',
        cortado
            ? 'Cortado para caber nos seus ${minutosDe(hoje)} minutos'
            : km < plano - 0.005
                ? 'Mais curto hoje, para recuperar'
                : this.semanaDaMeta(hoje) % 4 == 0
                    ? 'Semana mais leve, para o corpo absorver'
                    : this.metaAlcancada(hoje)
                        ? 'Para manter os ${kmCurto(p.metaKm)}'
                        : 'Rumo aos ${kmCurto(p.metaKm)}',
        en < 0,
        meio);
  }

  Treino _corrida(DateTime hoje, bool impacto) {
    if (this.longoHoje(hoje)) return _longo(hoje);
    final base = d.capacidades['corrida']?.valor ?? 1.0;
    final en = energia(hoje);
    final r = base * (en < 0 ? 0.7 : precisaAliviar(hoje) ? 0.8 : 1);
    final minutos = minutosDe(hoje);
    final n = d.sessoes.where((s) => s.tipo == TipoTreino.corrida).length % 3;
    final meio = <Passo>[];
    String titulo;
    String resumo;

    if (r < 20) {
      // Blocos em passos de 30 segundos.
      final bloco = ((r * 0.6).clamp(1.0, 12.0) * 2).round() * 30;
      final pausa = (bloco * (impacto ? 1.0 : 0.75)).round().clamp(60, 180);
      final total = (r * 1.6).clamp(8.0, 25.0) * 60;
      var vezes = (total / bloco).ceil().clamp(2, 10);
      while (vezes > 2 && vezes * (bloco + pausa) / 60 + 10 > minutos) {
        vezes--;
      }
      for (var i = 1; i <= vezes; i++) {
        meio.add(_correr(bloco, 'Corra', 'Bloco $i de $vezes. $_ritmoLeve'));
        if (i < vezes) {
          meio.add(_andar(pausa, 'Caminhe', 'Recupere o fôlego andando.'));
        }
      }
      titulo = 'Corrida com caminhada';
      resumo = '$vezes blocos de ${tempoCurto(bloco)} correndo';
    } else {
      final limite = math.max(8.0, minutos - 10.0);
      if (n == 0 && !impacto && en >= 0) {
        final tiros = math.min(8, math.max(4, (limite / 2.5).floor()));
        for (var i = 1; i <= tiros; i++) {
          meio.add(_correr(
              60, 'Tiro forte', 'Tiro $i de $tiros. Forte, sem ser o máximo.'));
          if (i < tiros) {
            meio.add(_andar(90, 'Trote leve ou caminhe', 'Solte os ombros.'));
          }
        }
        titulo = 'Tiros';
        resumo = '$tiros tiros de 1 minuto';
      } else {
        // Com meta, o longo tem dia certo; os outros ficam mais leves.
        final longa = n == 2 && !this.metaNoTreino;
        final min = math.min(limite, r * (longa ? 1.05 : 0.8)).round();
        titulo = longa ? 'Corrida longa' : 'Corrida contínua';
        resumo = '$min minutos sem parar';
        meio.add(_correr(min * 60, titulo, _ritmoLeve));
      }
    }
    return _treinoCorrida(titulo, resumo, en < 0, meio);
  }

  /// Junta o aquecimento e a volta à calma.
  Treino _treinoCorrida(
      String titulo, String resumo, bool leve, List<Passo> meio) {
    return Treino(
      tipo: TipoTreino.corrida,
      titulo: titulo,
      resumo: resumo,
      chave: 'corrida',
      leve: leve,
      passos: [
        const Passo(
            tipo: TipoPasso.aquecer,
            titulo: 'Caminhe rápido',
            detalhe: 'Aquecimento. Vá soltando os braços.',
            anim: 'andar',
            segundos: 300),
        ...meio,
        const Passo(
            tipo: TipoPasso.aquecer,
            titulo: 'Caminhe devagar',
            detalhe: 'Volta à calma. Deixe a respiração baixar.',
            anim: 'andar',
            segundos: 300),
      ],
    );
  }

  Treino _caminhada(DateTime hoje) {
    final c = d.capacidades['caminhada']?.valor ?? 20.0;
    final min = math.min(math.max(10.0, minutosDe(hoje).toDouble()), c).round();
    return Treino(
      tipo: TipoTreino.corrida,
      titulo: 'Caminhada',
      resumo: '$min minutos, sem correr',
      chave: 'caminhada',
      passos: [
        _andar(min * 60, 'Caminhe',
            'Passo firme e confortável. Pare se sentir dor.'),
      ],
    );
  }

  Treino _cardioEmCasa(DateTime hoje) {
    var l = [
      ..._filtrar(Familia.metabolico, hoje, false),
      ..._filtrar(Familia.metabolico, hoje, true),
    ];
    if (l.isEmpty) l = [exercicio('marcha')!];
    final c = d.capacidades['cardio']?.valor ?? 8.0;
    final ciclos = math.max(4, math.min(minutosDe(hoje) - 6.0, c) * (energia(hoje) < 0 ? 0.7 : 1).round());
    final trabalho = modoLeve ? 30 : 40;
    return Treino(
      tipo: TipoTreino.corrida,
      titulo: 'Cardio em casa',
      resumo: '$ciclos blocos de $trabalho segundos',
      chave: 'cardio',
      leve: energia(hoje) < 0,
      passos: [
        ..._aquecer(),
        for (var i = 0; i < ciclos; i++) ...[
          Passo(
            tipo: TipoPasso.correr,
            titulo: l[i % l.length].nome,
            detalhe: 'Bloco ${i + 1} de $ciclos',
            segundos: trabalho,
            exercicioId: l[i % l.length].id,
            anim: l[i % l.length].anim,
          ),
          if (i < ciclos - 1)
            Passo(
              tipo: TipoPasso.descanso,
              titulo: 'Descanso',
              detalhe: 'Depois: ${l[(i + 1) % l.length].nome}',
              anim: l[(i + 1) % l.length].anim,
              segundos: 60 - trabalho,
            ),
        ],
      ],
    );
  }

  Treino _recuperacao() => Treino(
        tipo: TipoTreino.recuperacao,
        titulo: 'Mobilidade',
        resumo: 'Alongamento e recuperação',
        passos: [
          for (final m in mobilidade)
            Passo(
                tipo: TipoPasso.aquecer,
                titulo: m[0],
                detalhe: m[1],
                anim: m[2],
                segundos: 60),
        ],
      );

  // ------------------------------------------------------------ academia

  static const _empurrar = [
    'supino',
    'desenvolvimento',
    'supino_inclinado',
    'triceps_polia',
    'elevacao_lateral',
    'crossover',
  ];
  static const _puxar = [
    'puxada',
    'remada_baixa',
    'rosca',
    'remada_halter',
    'face_pull',
  ];
  static const _pernas = [
    'agachamento_barra',
    'terra_romeno',
    'leg_press',
    'flexora',
    'extensora',
    'panturrilha_pe',
  ];
  static const _corpoA = [
    'leg_press',
    'supino',
    'puxada',
    'terra_romeno',
    'desenvolvimento',
    'rosca',
  ];
  static const _corpoB = [
    'agachamento_barra',
    'remada_baixa',
    'supino_inclinado',
    'flexora',
    'elevacao_lateral',
    'triceps_polia',
  ];

  Treino _academia(DateTime hoje) {
    if (modoLeve) {
      final c = _calistenia(hoje);
      return Treino(
          tipo: TipoTreino.academia,
          titulo: 'Academia, só leve',
          resumo: c.resumo,
          passos: c.passos);
    }
    final min = minutosDe(hoje);
    final en = energia(hoje);
    final aliviar = precisaAliviar(hoje);
    final qtd = min <= 20 ? 3 : (min <= 30 ? 4 : (min <= 45 ? 5 : 6));
    final n = d.sessoes.where((s) => s.tipo == TipoTreino.academia).length;
    var series = p.series > 0 ? p.series : (n < 4 ? 2 : (min >= 60 ? 4 : 3));
    series = (series + en - (aliviar ? 1 : 0)).clamp(2, 6);

    final dividir = p.divisao == 'alternado' ||
        (p.divisao == 'auto' && p.vezesNaSemana(TipoTreino.academia) >= 3);
    final (String foco, List<String> ids) = dividir
        ? const [
            ('Peito, ombro e tríceps', _empurrar),
            ('Costas e bíceps', _puxar),
            ('Pernas', _pernas),
          ][n % 3]
        : (('Corpo todo', n.isEven ? _corpoA : _corpoB));
    final r = restricoes(hoje);
    final usados = [
      for (final id in ids)
        if (liberado(exercicio(id)!, hoje, r)) exercicio(id)!,
    ].take(qtd).toList();

    final passos = <Passo>[
      const Passo(
          tipo: TipoPasso.aquecer,
          titulo: 'Aquecimento',
          detalhe: 'Bike ou esteira leve. Depois, uma série sem carga do '
              'primeiro exercício.',
          anim: 'andar',
          segundos: 300),
    ];
    for (var i = 0; i < usados.length; i++) {
      final e = usados[i];
      final reps = (d.capacidades[e.id]?.valor ?? e.inicio).round();
      var kg = d.cargas[e.id] ?? 0.0;
      if (en < 0 || aliviar) kg = (kg * 0.85 / e.passoKg).floor() * e.passoKg;
      for (var s = 1; s <= series; s++) {
        passos.add(Passo(
          tipo: TipoPasso.exercicio,
          titulo: e.nome,
          detalhe: 'Série $s de $series',
          reps: reps,
          kg: kg,
          exercicioId: e.id,
          anim: e.anim,
        ));
        if (i == usados.length - 1 && s == series) break;
        passos.add(Passo(
          tipo: TipoPasso.descanso,
          titulo: 'Descanso',
          detalhe: s < series
              ? 'Depois: ${e.nome}, série ${s + 1}'
              : 'Depois: ${usados[i + 1].nome}',
          anim: s < series ? e.anim : usados[i + 1].anim,
          segundos: p.descanso > 0 ? p.descanso : 75,
        ));
      }
    }
    return Treino(
      tipo: TipoTreino.academia,
      titulo: 'Academia',
      resumo: '$foco${en < 0 || aliviar ? ', mais leve' : ''}. '
          '${usados.length} exercícios, $series séries',
      leve: en < 0,
      passos: passos,
    );
  }

  /// Progressão dupla: primeiro sobe as repetições de 8 até 12, depois a
  /// carga, e as repetições voltam para 8.
  void _ajustarCarga(Exercicio e, double kg, double razao, int esforco,
      List<String> novidades) {
    if (kg <= 0) return;
    final c = cap(e.id, e.inicio);
    var nova = kg;
    if (razao >= 1 && esforco <= 8) {
      if (c.valor < e.teto) {
        c.valor += 1;
      } else {
        nova = kg + e.passoKg;
        c.valor = 8;
        novidades.add('${e.nome}: próxima vez com ${quilos(nova)}.');
      }
    } else if (razao < 0.75 || esforco >= 10) {
      nova = math.max(e.passoKg, (kg * 0.93 / e.passoKg).floor() * e.passoKg);
      if (nova < kg) {
        novidades.add('${e.nome}: próxima vez com ${quilos(nova)}.');
      }
    }
    d.cargas[e.id] = nova;
  }

  // -------------------------------------------------- troca durante o treino

  /// Exercícios que podem entrar no lugar de [id], do mais parecido ao menos.
  List<Exercicio> alternativas(String id, Treino t, DateTime hoje) {
    final e = exercicio(id);
    if (e == null) return const [];
    final r = restricoes(hoje);
    final usados = {for (final p in t.passos) p.exercicioId};
    return catalogo
        .where((x) =>
            x.familia == e.familia &&
            x.carga == e.carga &&
            !usados.contains(x.id) &&
            liberado(x, hoje, r))
        .toList()
      ..sort((a, b) =>
          (a.nivel - e.nivel).abs().compareTo((b.nivel - e.nivel).abs()));
  }

  /// Troca as séries que faltam, a partir do passo [i]. As já feitas ficam.
  Treino trocar(Treino t, int i, Exercicio novo, DateTime hoje) {
    final velho = exercicio(t.passos[i].exercicioId)!;
    final meta = novo.carga
        ? (d.capacidades[novo.id]?.valor ?? novo.inicio).round()
        : metaPorSerie(novo, hoje);
    return Treino(
      tipo: t.tipo,
      titulo: t.titulo,
      resumo: t.resumo,
      chave: t.chave,
      leve: t.leve,
      passos: [
        for (final (j, p) in t.passos.indexed)
          if (j >= i && p.exercicioId == velho.id)
            Passo(
              tipo: p.tipo,
              titulo: novo.nome,
              detalhe: p.detalhe,
              // No cardio o tempo do bloco é do treino, não do exercício.
              segundos: p.tipo == TipoPasso.correr
                  ? p.segundos
                  : (novo.porTempo ? meta : 0),
              reps: p.tipo == TipoPasso.correr || novo.porTempo ? 0 : meta,
              exercicioId: novo.id,
              kg: novo.carga ? d.cargas[novo.id] ?? 0 : 0,
              anim: novo.anim,
            )
          else if (j >= i &&
              p.tipo == TipoPasso.descanso &&
              p.detalhe.startsWith('Depois: ${velho.nome}'))
            Passo(
              tipo: p.tipo,
              titulo: p.titulo,
              detalhe: p.detalhe.replaceFirst(velho.nome, novo.nome),
              segundos: p.segundos,
              anim: novo.anim,
            )
          else
            p,
      ],
    );
  }

  // ------------------------------------------------------------ recordes

  /// Melhor marca de cada exercício e da corrida, da mais recente à antiga.
  List<Recorde> recordes() {
    final out = <String, Recorde>{};
    void tenta(Recorde r) {
      final a = out[r.id];
      if (a == null || (r.menorMelhor ? r.valor < a.valor : r.valor > a.valor)) {
        out[r.id] = r;
      }
    }

    for (final s in d.sessoes) {
      for (final i in s.itens) {
        final e = exercicio(i.exercicioId);
        final m = marca(i);
        if (e == null || m <= 0) continue;
        tenta(Recorde(e.id, e.nome, m, textoMarca(e, m), s.dia));
      }
      if (s.km >= 0.5) {
        tenta(Recorde('dist', 'Maior distância', s.km,
            '${s.km.toStringAsFixed(2).replaceAll('.', ',')} km', s.dia));
      }
      for (final x in s.parciais) {
        tenta(Recorde('km', 'Quilômetro mais rápido', x.toDouble(),
            '${ritmo(x)} min', s.dia,
            menorMelhor: true));
      }
    }
    return out.values.toList()..sort((a, b) => b.dia.compareTo(a.dia));
  }

  /// Valor que se compara: quilos na academia; repetições ou segundos no resto.
  static double marca(ItemFeito i) =>
      i.kg > 0 ? i.kg : (exercicio(i.exercicioId)?.carga ?? true)
          ? 0
          : i.melhor.toDouble();

  static String textoMarca(Exercicio e, double v) => e.carga
      ? quilos(v)
      : '${v.round()} ${e.porTempo ? 'segundos' : 'repetições'}';

  /// Evolução de um exercício: dia e marca de cada treino.
  List<(String, double)> historico(String id) => [
        for (final s in d.sessoes)
          for (final i in s.itens)
            if (i.exercicioId == id && marca(i) > 0) (s.dia, marca(i)),
      ];

  // ------------------------------------------------------------- tarefas

  List<Tarefa> tarefasDo(DateTime dia) =>
      d.tarefas.where((t) => t.caiEm(dia)).toList();

  List<Tarefa> atrasadas(DateTime hoje) =>
      d.tarefas.where((t) => t.atrasada(hoje)).toList();

  static const pontosTarefa = 10;
  static const pontosMeta = 50;
  static const tarefasPagasPorDia = 5;

  /// Marca ou desmarca. Até 5 tarefas por dia rendem pontos.
  void alternarTarefa(Tarefa t, DateTime hoje) {
    final k = chaveDia(hoje);
    if (t.concluida || t.feitas.contains(k)) {
      final dia = t.feitas.contains(k) ? k : t.feitas.last;
      t.feitas.remove(dia);
      if (d.tarefasPagas.remove('${t.id}|$dia')) {
        d.pontosExtras -= pontosTarefa;
      }
      return;
    }
    t.feitas.add(k);
    final hojePagas = d.tarefasPagas.where((x) => x.endsWith('|$k')).length;
    if (hojePagas < tarefasPagasPorDia && d.tarefasPagas.add('${t.id}|$k')) {
      d.pontosExtras += pontosTarefa;
    }
  }

  /// Tarefas feitas e total de uma meta.
  (int, int) progressoMeta(Meta m) {
    final l = d.tarefas.where((t) => t.metaId == m.id);
    return (l.where((t) => t.feitas.isNotEmpty).length, l.length);
  }

  void alternarMeta(Meta m, DateTime hoje) {
    if (m.concluidaEm != null) {
      m.concluidaEm = null;
      d.pontosExtras -= pontosMeta;
    } else {
      m.concluidaEm = chaveDia(hoje);
      d.pontosExtras += pontosMeta;
    }
  }

  // --------------------------------------------------------- aprendizado

  /// Corrige a estimativa. Devolve a mudança aplicada (0.05 = +5%).
  double ajustar(Capacidade c, double razao, int esforco,
      {double maxSobe = 0.08}) {
    final alvo = modoLeve ? 4 : 8;
    final raz = razao.clamp(0.0, 1.3);
    var erro = 0.6 * (raz - 1) + 0.025 * (alvo - esforco);
    if (raz >= 1) {
      erro += 0.02; // cumpriu: progressão mínima
    } else if (raz < 0.95 && erro > 0) {
      erro = 0; // não cumpriu: nunca sobe
    }
    final sinal = erro.abs() < 0.006 ? 0 : (erro > 0 ? 1 : -1);
    if (sinal != 0) {
      if (c.ultimoSinal == sinal) {
        c.ganho *= 1.2;
      } else if (c.ultimoSinal == -sinal) {
        c.ganho *= 0.6;
      }
      c.ganho = c.ganho.clamp(0.5, 2.0);
      c.ultimoSinal = sinal;
    }
    final delta = (erro * c.ganho).clamp(-0.12, maxSobe);
    c.valor = math.max(1.0, c.valor * (1 + delta));
    return delta;
  }

  /// Registra o treino, aprende com ele e devolve as novidades em texto.
  /// [feitos] tem um número por passo: segundos ou repetições.
  Resultado registrar({
    required Treino treino,
    required List<int> feitos,
    required int minutos,
    required int esforco,
    required List<String> dores,
    List<double> cargas = const [],
    Percurso percurso = const Percurso(),
    required DateTime agora,
  }) {
    final novidades = <String>[];
    final nivelAntes = nivel;
    final conquistasAntes = {
      for (final c in conquistas(agora))
        if (c.obtida) c.nome,
    };

    final plan = <String, int>{};
    final feito = <String, int>{};
    final melhor = <String, int>{};
    final kgs = <String, double>{};
    final recordesAntes = {for (final r in recordes()) r.id: r.valor};
    var passosContados = 0;
    var somaRazao = 0.0;
    var fundoPlan = 0;
    var fundoFeito = 0;

    for (var i = 0; i < treino.passos.length; i++) {
      final s = treino.passos[i];
      if (s.tipo == TipoPasso.descanso || s.alvo <= 0) continue;
      final f = i < feitos.length ? feitos[i] : 0;
      if (s.tipo == TipoPasso.exercicio) {
        final id = s.exercicioId!;
        plan[id] = (plan[id] ?? 0) + s.alvo;
        feito[id] = (feito[id] ?? 0) + f;
        // Melhor série: com carga, a de mais quilos; sem carga, a mais longa.
        final kg = i < cargas.length ? cargas[i] : 0.0;
        final kgAntes = kgs[id] ?? 0;
        if (f > 0 &&
            (kg > kgAntes || (kg == kgAntes && f > (melhor[id] ?? 0)))) {
          kgs[id] = kg;
          melhor[id] = f;
        }
      }
      final bool conta;
      if (treino.tipo == TipoTreino.recuperacao) {
        conta = true;
      } else if (treino.chave == null) {
        conta = s.tipo == TipoPasso.exercicio;
      } else if (treino.chave == 'caminhada') {
        conta = s.tipo == TipoPasso.caminhar;
      } else {
        conta = s.tipo == TipoPasso.correr;
      }
      if (conta) {
        fundoPlan += s.alvo;
        fundoFeito += f;
        passosContados++;
        somaRazao += math.min(1.0, f / s.alvo);
      }
    }
    final razao = passosContados == 0 ? 0.0 : somaRazao / passosContados;

    // Exercícios: aprende, e avança ou recua na escada.
    final doresAntes = p.doresAtivas(agora);
    final razoes = <Exercicio, double>{};
    for (final id in treino.leve ? const <String>[] : plan.keys) {
      final e = exercicio(id)!;
      final raz = feito[id]! / plan[id]!;
      if (e.carga) {
        _ajustarCarga(e, kgs[id] ?? 0, raz, esforco, novidades);
        continue;
      }
      final delta = ajustar(cap(id, e.inicio), raz, esforco);
      if (!e.variante) {
        razoes[e] = raz;
        continue;
      }
      // A variação também treina o exercício principal, com metade do efeito.
      final principal = atualDe(e.familia, agora);
      if (principal != null && !plan.containsKey(principal.id)) {
        final c = cap(principal.id, principal.inicio);
        c.valor = math.max(1.0, c.valor * (1 + delta / 2));
        razoes[principal] = 1;
      }
    }
    for (final MapEntry(key: e, value: raz) in razoes.entries) {
      // Substituto por causa de dor: não mexe no exercício principal.
      final guardado = exercicio(d.atual[e.familia.name]);
      if (guardado != null &&
          guardado.id != e.id &&
          guardado.evita.intersection(doresAntes).isNotEmpty) {
        continue;
      }
      d.atual[e.familia.name] = e.id;
      final l = escada(e.familia, agora);
      final i = l.indexWhere((x) => x.id == e.id);
      if (cap(e.id, e.inicio).valor >= e.teto && i >= 0 && i + 1 < l.length) {
        final prox = l[i + 1];
        d.atual[e.familia.name] = prox.id;
        d.capacidades[prox.id] = Capacidade(prox.inicio);
        novidades.add('Você avançou: ${e.nome} agora vira ${prox.nome}.');
      } else if (raz < 0.5 && esforco >= 9 && i > 0) {
        final ant = l[i - 1];
        d.atual[e.familia.name] = ant.id;
        d.capacidades[ant.id] = Capacidade(ant.teto * 0.6);
        novidades.add('${e.nome} ainda está pesado. Próxima vez: ${ant.nome}.');
      }
    }

    // Corrida, caminhada ou cardio.
    final chave = treino.chave;
    if (chave != null && fundoPlan > 0 && !treino.leve) {
      final c = cap(chave, 1);
      final naMeta = chave == 'corrida' && this.metaNoTreino;
      // Voltou de uma pausa: recomeça do fôlego que sobrou.
      if (naMeta) c.valor = math.max(1.0, c.valor * this.fatorPausa(agora));
      final antes = c.valor;
      ajustar(c, fundoFeito / fundoPlan, esforco, maxSobe: 0.06);
      if (naMeta && esforco < 9) {
        // O que correu de fato sem parar vale mais que a estimativa.
        for (var i = 0; i < treino.passos.length && i < feitos.length; i++) {
          final s = treino.passos[i];
          if (s.tipo == TipoPasso.correr && feitos[i] >= s.alvo) {
            c.valor = math.max(c.valor, feitos[i] / 60);
          }
        }
      }
      if (c.valor > antes * 1.005) {
        novidades.add('O próximo treino de fôlego vem um pouco mais forte.');
      } else if (c.valor < antes * 0.995) {
        novidades.add('O próximo treino de fôlego vem mais leve.');
      }
    }

    // Dor relatada: respeita a região por 7 dias.
    for (final r in dores) {
      p.dores[r] = chaveDia(maisDias(agora, 7));
    }
    if (dores.isNotEmpty) {
      novidades.add(
          'Por 7 dias vou evitar o que força: ${listaRegioes(dores)}.');
    }

    // Pontos: treino previsto vale cheio, mesmo sendo o segundo do dia. Treino
    // extra num dia que já teve treino vale metade, para não premiar excesso.
    var pts = ((40 + 2 * math.min(minutos, 90)) * razao).round();
    final previsto = tiposDoDia(agora).contains(treino.tipo) &&
        !feitosEm(agora).contains(treino.tipo);
    if (previsto) {
      if (razao >= 0.5) pts += 20;
    } else if (treinouEm(agora)) {
      pts = pts ~/ 2;
    }

    d.sessoes.add(Sessao(
      dia: chaveDia(agora),
      tipo: treino.tipo,
      titulo: treino.titulo,
      minutos: minutos,
      pontos: pts,
      esforco: esforco,
      razao: razao,
      km: percurso.km,
      parciais: percurso.parciais,
      pontosGps: percurso.pontos,
      dores: dores,
      itens: [
        for (final id in plan.keys)
          ItemFeito(id, plan[id]!, feito[id]!,
              melhor: melhor[id] ?? 0, kg: kgs[id] ?? 0),
      ],
    ));

    if (this.temMetaCorrida && treino.chave == 'corrida') {
      if (p.metaDesde.isEmpty) {
        p
          ..metaDesde = chaveDia(agora)
          ..metaInicio = this.kmHoje(agora);
      }
      if (!p.metaFeita && this.metaAlcancada(agora)) {
        p.metaFeita = true;
        novidades.add('Meta alcançada! Você já tem fôlego para '
            '${kmCurto(p.metaKm)} sem parar. Escolha a próxima em Treino, '
            'Evolução, Meta de corrida.');
      }
    }

    final semana = chaveDia(segundaDe(agora));
    var bonus = 0;
    final previstos = previstosNaSemana(agora);
    if (previstos > 0 &&
        feitosNaSemana(agora) >= previstos &&
        d.semanasPremiadas.add(semana)) {
      bonus = bonusSemana;
      d.pontosExtras += bonus;
    }
    return Resultado(
      pontos: pts,
      bonus: bonus,
      nivelAntes: nivelAntes,
      nivelDepois: nivel,
      conquistas: [
        for (final c in conquistas(agora))
          if (c.obtida && !conquistasAntes.contains(c.nome)) c.nome,
      ],
      novidades: novidades,
      recordes: [
        for (final r in recordes())
          if (recordesAntes.containsKey(r.id) &&
              (r.menorMelhor
                  ? r.valor < recordesAntes[r.id]!
                  : r.valor > recordesAntes[r.id]!))
            '${r.nome}: ${r.texto}',
      ],
    );
  }

  static const bonusSemana = 100;

  // -------------------------------------------------------------- pontos

  int get pontos =>
      d.pontosExtras + d.sessoes.fold<int>(0, (a, s) => a + s.pontos);

  /// Pontos para alcançar cada nível: 0, 250, 750, 1500, 2500...
  static int pontosDoNivel(int n) => 125 * n * (n - 1);

  int get nivel {
    final t = pontos;
    var n = 1;
    while (t >= pontosDoNivel(n + 1)) {
      n++;
    }
    return n;
  }

  double get progressoNivel {
    final a = pontosDoNivel(nivel);
    final b = pontosDoNivel(nivel + 1);
    return (pontos - a) / (b - a);
  }

  /// Dias de treino seguidos sem falhar um dia previsto. Descanso não quebra.
  int sequencia(DateTime hoje) {
    final feitos = <String, int>{};
    for (final s in d.sessoes) {
      feitos[s.dia] = 1;
    }
    final inicio = DateTime.parse(p.criadoEm);
    var n = 0;
    for (var i = 0; i <= diasEntre(inicio, hoje); i++) {
      final dia = maisDias(hoje, -i);
      if (feitos.containsKey(chaveDia(dia))) {
        n++;
      } else if (i > 0 && tiposDoDia(dia).isNotEmpty) {
        break;
      }
    }
    return n;
  }

  double get kmTotal => d.sessoes.fold<double>(0, (a, s) => a + s.km);

  List<Conquista> conquistas(DateTime hoje) {
    final n = d.sessoes.where((s) => s.razao >= 0.5).length;
    final seq = d.perfil == null ? 0 : sequencia(hoje);
    final km = kmTotal.floor();
    final corrida = (d.capacidades['corrida']?.valor ?? 0).floor();
    return [
      Conquista('Primeiro passo', 'Conclua 1 treino', n, 1),
      Conquista('Pegando o ritmo', 'Conclua 10 treinos', n, 10),
      Conquista('Virou hábito', 'Conclua 30 treinos', n, 30),
      Conquista('Cem treinos', 'Conclua 100 treinos', n, 100),
      Conquista('Sem falhar', 'Sequência de 7 dias de treino', seq, 7),
      Conquista('Firme', 'Sequência de 20 dias de treino', seq, 20),
      Conquista('10 km somados', 'Registre 10 km no total', km, 10),
      Conquista('100 km somados', 'Registre 100 km no total', km, 100),
      Conquista('Mão na massa', 'Conclua 10 tarefas', d.tarefasPagas.length, 10),
      Conquista(
          'Resolvido', 'Conclua 50 tarefas', d.tarefasPagas.length, 50),
      Conquista('Palavra cumprida', 'Conclua 3 metas',
          d.metas.where((m) => m.concluidaEm != null).length, 3),
      Conquista('Fôlego de 20', 'Chegue a 20 minutos estimados de corrida',
          corrida, 20),
    ];
  }

  // ------------------------------------------------------------ direções

  bool pesagemPendente(DateTime hoje) =>
      d.pesos.isEmpty ||
      diasEntre(DateTime.parse(d.pesos.last.dia), hoje) >= 7;

  bool avaliacaoPendente(DateTime hoje) =>
      d.avaliacoes.isEmpty ||
      diasEntre(DateTime.parse(d.avaliacoes.last.dia), hoje) >= 28;

  /// Sugestões tiradas do histórico, da mais importante para a menos.
  List<String> sugestoes(DateTime hoje) {
    final out = <String>[];
    if (modoLeve) {
      out.add('Você marcou um sinal de alerta de saúde. Os treinos ficam leves '
          'até um médico liberar. Depois, atualize em Configurações.');
    }
    final dor = p.doresAtivas(hoje);
    if (dor.isNotEmpty) {
      out.add('Poupando: ${listaRegioes(dor)}. Se a dor for forte ou passar '
          'de uma semana, procure um médico ou fisioterapeuta.');
    }
    if (precisaAliviar(hoje)) {
      out.add('Seus últimos 3 treinos foram no limite. Reduzi a carga do '
          'próximo para o corpo recuperar.');
    }

    final pesados = p.plano.values
        .where((s) =>
            s.any((t) => t != TipoTreino.recuperacao))
        .length;
    if (pesados == 7) {
      out.add('Seu plano não tem nenhum dia leve. Deixe pelo menos um dia só '
          'com mobilidade ou descanso: é quando o corpo evolui.');
    }

    var noites = 0;
    for (var i = 0; i < 7; i++) {
      if (dormiuMal(maisDias(hoje, -i))) noites++;
    }
    if (noites >= 3) {
      out.add('Você dormiu mal em $noites das últimas 7 noites. Priorize o '
          'sono: sem ele, treinar mais não traz resultado.');
    }
    final motivo = dicasSono[motivoDoSono(hoje)];
    if (motivo != null) out.add(motivo);

    var faltas = 0;
    var previstos = 0;
    final inicio = DateTime.parse(p.criadoEm);
    for (var i = 1; i <= 14; i++) {
      final dia = maisDias(hoje, -i);
      if (diasEntre(inicio, dia) < 0) break;
      if (tiposDoDia(dia).isEmpty) continue;
      previstos++;
      if (!treinouEm(dia)) faltas++;
    }
    if (previstos >= 4 && faltas / previstos >= 0.5) {
      out.add('Você faltou em $faltas dos últimos $previstos dias de treino. '
          'Tente menos dias ou treinos mais curtos em Configurações: '
          'constância vale mais que volume.');
    }

    final n = d.sessoes.length;
    if (!modoLeve &&
        n >= 4 &&
        d.sessoes
            .sublist(n - 4)
            .every((s) => s.esforco <= 5 && s.razao >= 0.95)) {
      out.add('Os últimos treinos foram fáceis para você. Refaça o teste no '
          'perfil para o nível subir mais rápido.');
    }

    // Meta: o exercício mais perto de evoluir.
    Exercicio? perto;
    Exercicio? seguinte;
    var melhor = 0.0;
    for (final f in Familia.values) {
      final e = atualDe(f, hoje);
      if (e == null) continue;
      final l = escada(f, hoje);
      final i = l.indexWhere((x) => x.id == e.id);
      if (i + 1 >= l.length) continue;
      final q = (d.capacidades[e.id]?.valor ?? e.inicio) / e.teto;
      if (q > melhor && q < 1) {
        melhor = q;
        perto = e;
        seguinte = l[i + 1];
      }
    }
    if (perto != null && seguinte != null) {
      out.add('Próxima meta: ${perto.teto.round()} '
          '${perto.porTempo ? 'segundos' : 'repetições'} de '
          '${perto.nome.toLowerCase()} para liberar '
          '${seguinte.nome.toLowerCase()}. '
          'Hoje estimo ${(melhor * perto.teto).floor()}.');
    }
    return out;
  }
}

/// O que um treino rendeu.
class Resultado {
  final int pontos;
  final int bonus;
  final int nivelAntes;
  final int nivelDepois;
  final List<String> conquistas;
  final List<String> novidades;
  final List<String> recordes;
  const Resultado({
    required this.pontos,
    required this.bonus,
    required this.nivelAntes,
    required this.nivelDepois,
    required this.conquistas,
    required this.novidades,
    this.recordes = const [],
  });

  bool get subiu => nivelDepois > nivelAntes;

  List<Premio> get premios => [
        for (final x in premios_)
          if (x.nivel > nivelAntes && x.nivel <= nivelDepois) x,
      ];
}

/// Mudança do treino só para um dia.
class Ajuste {
  final String dia;
  final int minutos;
  final int energia;
  const Ajuste(this.dia, this.minutos, this.energia);
}

class Recorde {
  final String id;
  final String nome;
  final double valor;
  final String texto;
  final String dia;

  /// No quilômetro mais rápido, menos é melhor.
  final bool menorMelhor;
  const Recorde(this.id, this.nome, this.valor, this.texto, this.dia,
      {this.menorMelhor = false});
}

/// 325 -> "5:25"
String ritmo(num segundos) {
  final s = segundos.round();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

String quilos(double v) => v == v.roundToDouble()
    ? '${v.round()} kg'
    : '${v.toStringAsFixed(1).replaceAll('.', ',')} kg';

class Conquista {
  final String nome;
  final String como;
  final int tem;
  final int precisa;
  const Conquista(this.nome, this.como, this.tem, this.precisa);
  bool get obtida => tem >= precisa;
}

String listaRegioes(Iterable<String> ids) =>
    ids.map((e) => (nomesRegiao[e] ?? e).toLowerCase()).join(', ');

String tempoCurto(int s) {
  if (s < 60) return '$s s';
  final m = s ~/ 60;
  final r = s % 60;
  return r == 0 ? '$m min' : '$m min $r s';
}

String relogio(int s) =>
    '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

/// Conselho para cada motivo de noite ruim que se repete.
const dicasSono = {
  'Dormi tarde': 'Você vem dormindo tarde. Marque uma hora fixa para deitar e '
      'adiante 15 minutos por noite.',
  'Celular na cama': 'O celular na cama tem atrapalhado seu sono. Deixe '
      'carregando longe da cama.',
  'Café ou energético': 'Café ou energético tem atrapalhado seu sono. Evite '
      'nas 8 horas antes de deitar.',
  'Cabeça cheia': 'Você deita com a cabeça cheia. Anote as pendências em '
      'Tarefas antes de dormir.',
  'Calor ou barulho': 'Calor ou barulho tem atrapalhado seu sono. Ventilador '
      'ajuda nos dois.',
  'Acordei várias vezes': 'Você acorda várias vezes à noite. Beba menos '
      'líquido nas 2 horas antes de deitar. Se continuar, fale com um médico.',
  'Dor': 'Dor tem atrapalhado seu sono. Se passar de uma semana, procure um '
      'médico.',
};
