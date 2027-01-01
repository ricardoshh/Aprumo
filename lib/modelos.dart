// Modelos de dados. Tudo vira JSON e fica salvo só no aparelho.

import 'estudos.dart';
import 'financas.dart';

enum TipoTreino { calistenia, academia, corrida, recuperacao }

enum Familia { empurrar, pernas, puxar, core, quadril, metabolico }

String chaveDia(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Soma dias pelo calendário (não por 24 h).
DateTime maisDias(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

int diasEntre(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day)
    .difference(DateTime.utc(a.year, a.month, a.day))
    .inDays;

Map<String, dynamic> _mapa(Object? o) => Map<String, dynamic>.from(o as Map);

class Exercicio {
  final String id;
  final String nome;
  final Familia familia;
  final int nivel;

  /// true = medido em segundos; false = em repetições.
  final bool porTempo;

  /// Capacidade inicial ao chegar neste exercício, e a que libera o próximo.
  final double inicio;
  final double teto;
  final Set<String> precisa;

  /// Regiões do corpo ou condições em que o exercício deve ser evitado.
  final Set<String> evita;
  final List<String> passos;
  final String erroComum;

  /// Variação: entra no rodízio, mas não faz parte da escada de evolução.
  final bool variante;

  /// Exercício de academia, com carga em quilos.
  final bool carga;

  /// Quanto a carga sobe de cada vez.
  final double passoKg;

  /// Animação do boneco, quando o nome é diferente do id.
  final String? animacao;
  String get anim => animacao ?? id;

  const Exercicio({
    required this.id,
    required this.nome,
    required this.familia,
    required this.nivel,
    this.porTempo = false,
    required this.inicio,
    required this.teto,
    this.precisa = const {},
    this.evita = const {},
    required this.passos,
    required this.erroComum,
    this.variante = false,
    this.carga = false,
    this.passoKg = 2.5,
    this.animacao,
  });
}

/// O que o app acredita que você aguenta, e a velocidade com que ele aprende.
class Capacidade {
  double valor;
  double ganho;
  int ultimoSinal;

  Capacidade(this.valor, {this.ganho = 1, this.ultimoSinal = 0});

  Map<String, dynamic> toJson() => {'v': valor, 'g': ganho, 's': ultimoSinal};

  factory Capacidade.fromJson(Map<String, dynamic> j) => Capacidade(
        (j['v'] as num).toDouble(),
        ganho: (j['g'] as num).toDouble(),
        ultimoSinal: (j['s'] as num).toInt(),
      );
}

class Avaliacao {
  final String dia;
  final int corridaMin;
  final int flexoes;
  final int barras;
  final int agachamentos;
  final int pranchaSeg;

  const Avaliacao({
    required this.dia,
    this.corridaMin = 0,
    this.flexoes = 0,
    this.barras = 0,
    this.agachamentos = 0,
    this.pranchaSeg = 0,
  });

  Map<String, dynamic> toJson() => {
        'dia': dia,
        'corrida': corridaMin,
        'flexoes': flexoes,
        'barras': barras,
        'agachamentos': agachamentos,
        'prancha': pranchaSeg,
      };

  factory Avaliacao.fromJson(Map<String, dynamic> j) => Avaliacao(
        dia: j['dia'] as String,
        corridaMin: (j['corrida'] as num).toInt(),
        flexoes: (j['flexoes'] as num).toInt(),
        barras: (j['barras'] as num).toInt(),
        agachamentos: (j['agachamentos'] as num).toInt(),
        pranchaSeg: (j['prancha'] as num).toInt(),
      );
}

class Peso {
  final String dia;
  final double kg;
  const Peso(this.dia, this.kg);

  Map<String, dynamic> toJson() => {'dia': dia, 'kg': kg};

  factory Peso.fromJson(Map<String, dynamic> j) =>
      Peso(j['dia'] as String, (j['kg'] as num).toDouble());
}

/// Lê "1/7/2001", "01-07-2001" ou "01072001". Null se a data não existe.
DateTime? lerData(String texto) {
  var t = texto.trim();
  if (RegExp(r'^\d{8}$').hasMatch(t)) {
    t = '${t.substring(0, 2)}/${t.substring(2, 4)}/${t.substring(4)}';
  }
  final m = RegExp(r'^(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{4})$').firstMatch(t);
  if (m == null) return null;
  final d = int.parse(m.group(1)!);
  final mes = int.parse(m.group(2)!);
  final data = DateTime(int.parse(m.group(3)!), mes, d);
  return data.day == d && data.month == mes ? data : null;
}

/// Tempo de vida em anos, meses e dias completos.
class Idade {
  final int anos;
  final int meses;
  final int dias;
  final int totalDias;
  const Idade(this.anos, this.meses, this.dias, this.totalDias);

  factory Idade.entre(DateTime nasc, DateTime hoje) {
    var meses = (hoje.year - nasc.year) * 12 + hoje.month - nasc.month;
    DateTime marco(int m) {
      // Nasceu dia 31 e o mês só tem 30: conta no último dia do mês.
      final fim = DateTime(nasc.year, nasc.month + m + 1, 0).day;
      return DateTime(
          nasc.year, nasc.month + m, nasc.day > fim ? fim : nasc.day);
    }

    if (diasEntre(marco(meses), hoje) < 0) meses--;
    return Idade(meses ~/ 12, meses % 12, diasEntre(marco(meses), hoje),
        diasEntre(nasc, hoje));
  }

  String get texto {
    String n(int v, String um, String varios) => '$v ${v == 1 ? um : varios}';
    return '${n(anos, 'ano', 'anos')}, ${n(meses, 'mês', 'meses')} e '
        '${n(dias, 'dia', 'dias')}';
  }
}

class Perfil {
  String nome;

  /// "aaaa-mm-dd". Null só em perfis criados antes de existir este campo.
  String? nascimento;
  double alturaCm;
  Set<String> equipamentos;
  Set<String> restricoes;

  /// Marcou algum sinal de alerta no questionário de saúde.
  bool alertaMedico;

  /// Treinos de cada dia: 1 = segunda ... 7 = domingo. Pode ter mais de um.
  Map<int, Set<TipoTreino>> plano;
  int minutos;

  /// 'auto', 'completo' ou 'alternado' (parte de cima num dia, pernas no outro).
  String divisao;

  /// 0 = automático.
  int series;
  int descanso;

  /// Exercícios que a pessoa não quer fazer.
  Set<String> bloqueados;
  String tema;
  String item;
  String criadoEm;

  /// Lembrete diário, em minutos desde a meia-noite.
  bool lembrete;
  int lembreteMin;

  /// Meta de água em ml. 0 = calculada pelo peso, altura e treino do dia.
  int metaAgua;
  bool atualizarSozinho;

  /// Avisos de água: janela do dia e intervalo, em minutos.
  bool aguaAviso;
  int aguaDe;
  int aguaAte;
  int aguaCada;

  /// Aviso de domingo com o resumo da semana.
  bool resumoSemana;

  /// Ruas por trás do percurso. Usa internet, por isso começa desligado.
  bool mapaRuas;

  /// O pedido para mostrar avisos já foi feito.
  bool pediuAviso;

  /// Ordem dos blocos da tela Hoje (vazia = a padrão) e os que a pessoa ligou
  /// ou desligou. Ver blocos_hoje.dart.
  List<String> blocosOrdem;
  Map<String, bool> blocosLigados;

  /// Avisos de quando a fatura fecha e vence, e a hora em minutos.
  bool avisoFatura;
  int avisoFaturaMin;

  /// Mostra o saldo no widget da tela inicial, à vista de quem olhar.
  bool widgetValores;

  /// Voz do treino, a velocidade dela e se abaixa a música ao falar.
  bool voz;
  double ritmoVoz;
  bool baixarMusica;

  /// A voz diz o tempo de cada quilômetro na corrida com GPS.
  bool avisoKm;

  /// Distância que quer correr, em km. 0 = sem meta.
  double metaKm;

  /// Dia em que a meta começou e quantos km corria sem parar nele.
  String metaDesde;
  double metaInicio;

  /// A chegada na meta já foi comemorada.
  bool metaFeita;

  /// Um treino de corrida por semana vira o longo, rumo à meta.
  bool ajustaCorrida;

  /// Segundos de contagem antes de o treino começar.
  int contagem;

  /// Aparência do personagem.
  bool feminino;
  int pele;
  int cabelo;

  /// Pede a digital ou a senha do celular ao abrir.
  bool trava;

  /// Dor relatada depois de um treino: região -> respeitar até este dia.
  Map<String, String> dores;

  Perfil({
    required this.nome,
    required this.nascimento,
    required this.alturaCm,
    required this.equipamentos,
    required this.restricoes,
    required this.alertaMedico,
    required this.plano,
    required this.minutos,
    required this.criadoEm,
    this.divisao = 'auto',
    this.series = 0,
    this.descanso = 0,
    this.tema = 'pista',
    this.item = '',
    this.lembrete = false,
    this.lembreteMin = 420,
    this.metaAgua = 0,
    this.aguaAviso = false,
    this.aguaDe = 480,
    this.aguaAte = 1320,
    this.aguaCada = 120,
    this.resumoSemana = true,
    this.mapaRuas = false,
    this.pediuAviso = false,
    this.avisoFatura = true,
    this.avisoFaturaMin = 540,
    this.widgetValores = false,
    this.voz = true,
    this.ritmoVoz = 0.5,
    this.baixarMusica = true,
    this.contagem = 5,
    this.avisoKm = true,
    this.metaKm = 0,
    this.metaDesde = '',
    this.metaInicio = 0,
    this.metaFeita = false,
    this.ajustaCorrida = true,
    this.feminino = false,
    this.pele = 2,
    this.cabelo = 0,
    this.atualizarSozinho = true,
    this.trava = false,
    List<String>? blocosOrdem,
    Map<String, bool>? blocosLigados,
    Set<String>? bloqueados,
    Map<String, String>? dores,
  })  : blocosOrdem = blocosOrdem ?? [],
        blocosLigados = blocosLigados ?? {},
        bloqueados = bloqueados ?? {},
        dores = dores ?? {};

  Set<String> doresAtivas(DateTime hoje) => {
        for (final e in dores.entries)
          if (e.value.compareTo(chaveDia(hoje)) >= 0) e.key,
      };

  int vezesNaSemana(TipoTreino t) =>
      plano.values.where((s) => s.contains(t)).length;

  Map<String, dynamic> toJson() => {
        'nome': nome,
        'nasc': nascimento,
        'altura': alturaCm,
        'equip': equipamentos.toList(),
        'restr': restricoes.toList(),
        'alerta': alertaMedico,
        'plano': plano.map(
            (k, v) => MapEntry('$k', v.map((e) => e.name).toList())),
        'min': minutos,
        'divisao': divisao,
        'series': series,
        'descanso': descanso,
        'bloq': bloqueados.toList(),
        'tema': tema,
        'item': item,
        'lembrete': lembrete,
        'lembreteMin': lembreteMin,
        'agua': metaAgua,
        'agAv': aguaAviso,
        'agDe': aguaDe,
        'agAte': aguaAte,
        'agCada': aguaCada,
        'resSem': resumoSemana,
        'mapa': mapaRuas,
        'pediu': pediuAviso,
        if (blocosOrdem.isNotEmpty) 'hojeOrdem': blocosOrdem,
        if (blocosLigados.isNotEmpty) 'hojeLiga': blocosLigados,
        'avFat': avisoFatura,
        'avFatMin': avisoFaturaMin,
        'widVal': widgetValores,
        'voz': voz,
        'rvoz': ritmoVoz,
        'bmus': baixarMusica,
        'cont': contagem,
        'avKm': avisoKm,
        'metaKm': metaKm,
        'metaDe': metaDesde,
        'metaIni': metaInicio,
        'metaOk': metaFeita,
        'ajCor': ajustaCorrida,
        'fem': feminino,
        'pele': pele,
        'cabelo': cabelo,
        'atualizar': atualizarSozinho,
        'trava': trava,
        'criado': criadoEm,
        'dores': dores,
      };

  factory Perfil.fromJson(Map<String, dynamic> j) {
    final plano = <int, Set<TipoTreino>>{};
    if (j['plano'] != null) {
      _mapa(j['plano']).forEach((k, v) {
        plano[int.parse(k)] = {
          for (final t in v as List) TipoTreino.values.byName(t as String),
        };
      });
    } else {
      // Primeira versão: só guardava os dias e alternava os treinos.
      final dias = (j['dias'] as List).map((e) => (e as num).toInt()).toList()
        ..sort();
      for (var i = 0; i < dias.length; i++) {
        plano[dias[i]] = {
          i == 6
              ? TipoTreino.recuperacao
              : (i.isEven ? TipoTreino.calistenia : TipoTreino.corrida),
        };
      }
    }
    return Perfil(
      nome: j['nome'] as String,
      nascimento: j['nasc'] as String?,
      alturaCm: (j['altura'] as num).toDouble(),
      equipamentos: Set<String>.from(j['equip'] as List),
      restricoes: Set<String>.from(j['restr'] as List),
      alertaMedico: j['alerta'] as bool,
      plano: plano,
      minutos: (j['min'] as num).toInt(),
      divisao: j['divisao'] as String? ?? 'auto',
      series: (j['series'] as num?)?.toInt() ?? 0,
      descanso: (j['descanso'] as num?)?.toInt() ?? 0,
      bloqueados: Set<String>.from(j['bloq'] as List? ?? const []),
      tema: j['tema'] as String? ?? 'pista',
      item: j['item'] as String? ?? '',
      lembrete: j['lembrete'] as bool? ?? false,
      lembreteMin: (j['lembreteMin'] as num?)?.toInt() ?? 420,
      metaAgua: (j['agua'] as num?)?.toInt() ?? 0,
      aguaAviso: j['agAv'] as bool? ?? false,
      aguaDe: (j['agDe'] as num?)?.toInt() ?? 480,
      aguaAte: (j['agAte'] as num?)?.toInt() ?? 1320,
      aguaCada: (j['agCada'] as num?)?.toInt() ?? 120,
      resumoSemana: j['resSem'] as bool? ?? true,
      mapaRuas: j['mapa'] as bool? ?? false,
      pediuAviso: j['pediu'] as bool? ?? false,
      blocosOrdem: List<String>.from(j['hojeOrdem'] as List? ?? const []),
      blocosLigados:
          Map<String, bool>.from(j['hojeLiga'] as Map? ?? const {}),
      avisoFatura: j['avFat'] as bool? ?? true,
      avisoFaturaMin: (j['avFatMin'] as num?)?.toInt() ?? 540,
      widgetValores: j['widVal'] as bool? ?? false,
      voz: j['voz'] as bool? ?? true,
      ritmoVoz: (j['rvoz'] as num?)?.toDouble() ?? 0.5,
      baixarMusica: j['bmus'] as bool? ?? true,
      contagem: (j['cont'] as num?)?.toInt() ?? 5,
      avisoKm: j['avKm'] as bool? ?? true,
      metaKm: (j['metaKm'] as num?)?.toDouble() ?? 0,
      metaDesde: j['metaDe'] as String? ?? '',
      metaInicio: (j['metaIni'] as num?)?.toDouble() ?? 0,
      metaFeita: j['metaOk'] as bool? ?? false,
      ajustaCorrida: j['ajCor'] as bool? ?? true,
      feminino: j['fem'] as bool? ?? false,
      pele: (j['pele'] as num?)?.toInt() ?? 2,
      cabelo: (j['cabelo'] as num?)?.toInt() ?? 0,
      atualizarSozinho: j['atualizar'] as bool? ?? true,
      trava: j['trava'] as bool? ?? false,
      criadoEm: j['criado'] as String,
      dores: Map<String, String>.from(j['dores'] as Map),
    );
  }
}

enum TipoPasso { aquecer, correr, caminhar, exercicio, descanso }

/// Um passo do treino guiado: tem tempo, ou tem repetições.
class Passo {
  final TipoPasso tipo;
  final String titulo;
  final String detalhe;
  final int segundos;
  final int reps;
  final String? exercicioId;

  /// Carga sugerida. Zero = ainda não sabemos.
  final double kg;

  /// Animação do boneco neste passo.
  final String anim;

  const Passo({
    required this.tipo,
    required this.titulo,
    this.detalhe = '',
    this.segundos = 0,
    this.reps = 0,
    this.exercicioId,
    this.anim = '',
    this.kg = 0,
  });

  bool get porTempo => segundos > 0;
  int get alvo => porTempo ? segundos : reps;

  Map<String, dynamic> toJson() => {
        'tipo': tipo.name,
        't': titulo,
        'd': detalhe,
        's': segundos,
        'r': reps,
        'id': exercicioId,
        'kg': kg,
        'a': anim,
      };
  factory Passo.fromJson(Map<String, dynamic> j) => Passo(
        tipo: TipoPasso.values.byName(j['tipo'] as String),
        titulo: j['t'] as String,
        detalhe: j['d'] as String,
        segundos: (j['s'] as num).toInt(),
        reps: (j['r'] as num).toInt(),
        exercicioId: j['id'] as String?,
        kg: (j['kg'] as num).toDouble(),
        anim: j['a'] as String,
      );
}

class Treino {
  final TipoTreino tipo;
  final String titulo;
  final String resumo;

  /// Capacidade geral treinada (corrida, caminhada, cardio), se houver.
  final String? chave;
  final List<Passo> passos;

  /// Aliviado de propósito: registra, mas não muda as cargas.
  final bool leve;

  const Treino({
    required this.tipo,
    required this.titulo,
    required this.resumo,
    this.chave,
    required this.passos,
    this.leve = false,
  });

  int get minutos {
    var s = 0;
    for (final p in passos) {
      s += p.porTempo ? p.segundos : p.reps * 3 + 8;
    }
    return (s / 60).ceil();
  }

  Map<String, dynamic> toJson() => {
        'tipo': tipo.name,
        't': titulo,
        'r': resumo,
        'c': chave,
        'l': leve,
        'p': passos.map((e) => e.toJson()).toList(),
      };
  factory Treino.fromJson(Map<String, dynamic> j) => Treino(
        tipo: TipoTreino.values.byName(j['tipo'] as String),
        titulo: j['t'] as String,
        resumo: j['r'] as String,
        chave: j['c'] as String?,
        leve: j['l'] as bool,
        passos: [for (final e in j['p'] as List) Passo.fromJson(_mapa(e))],
      );
}

class ItemFeito {
  final String exercicioId;
  final int planejado;
  final int feito;

  /// Melhor série: repetições ou segundos.
  final int melhor;
  final double kg;
  const ItemFeito(this.exercicioId, this.planejado, this.feito,
      {this.melhor = 0, this.kg = 0});

  Map<String, dynamic> toJson() => {
        'id': exercicioId,
        'p': planejado,
        'f': feito,
        'm': melhor,
        'kg': kg,
      };

  factory ItemFeito.fromJson(Map<String, dynamic> j) => ItemFeito(
        j['id'] as String,
        (j['p'] as num).toInt(),
        (j['f'] as num).toInt(),
        melhor: (j['m'] as num?)?.toInt() ?? 0,
        kg: (j['kg'] as num?)?.toDouble() ?? 0,
      );
}

/// O que o GPS mediu numa corrida.
class Percurso {
  final double km;

  /// Segundos de cada quilômetro completo.
  final List<int> parciais;

  /// "lat,lon;lat,lon;..." com um ponto a cada 25 metros.
  final String pontos;
  const Percurso({this.km = 0, this.parciais = const [], this.pontos = ''});

  Percurso mais(Percurso o) => Percurso(
        km: km + o.km,
        parciais: [...parciais, ...o.parciais],
        pontos: [pontos, o.pontos].where((e) => e.isNotEmpty).join(';'),
      );
}

/// Treino que começou e ainda não foi salvo. Fica guardado a cada passo, para
/// continuar se o Android fechar o app.
class Andamento {
  final String dia;
  final Treino treino;
  final List<int> feitos;
  final List<double> cargas;
  final int passo;
  final int segundos;
  final bool gps;
  final Percurso percurso;

  /// Já terminou; falta dizer como foi e salvar.
  final bool fim;
  const Andamento(
      {required this.dia,
      required this.treino,
      required this.feitos,
      required this.cargas,
      required this.passo,
      required this.segundos,
      required this.gps,
      this.percurso = const Percurso(),
      this.fim = false});

  Map<String, dynamic> toJson() => {
        'dia': dia,
        'treino': treino.toJson(),
        'feitos': feitos,
        'cargas': cargas,
        'passo': passo,
        'seg': segundos,
        'gps': gps,
        'km': percurso.km,
        'parc': percurso.parciais,
        'pts': percurso.pontos,
        'fim': fim,
      };
  factory Andamento.fromJson(Map<String, dynamic> j) => Andamento(
        dia: j['dia'] as String,
        treino: Treino.fromJson(_mapa(j['treino'])),
        feitos: [for (final x in j['feitos'] as List) (x as num).toInt()],
        cargas: [for (final x in j['cargas'] as List) (x as num).toDouble()],
        passo: (j['passo'] as num).toInt(),
        segundos: (j['seg'] as num).toInt(),
        gps: j['gps'] as bool,
        percurso: Percurso(
          km: (j['km'] as num).toDouble(),
          parciais: [for (final x in j['parc'] as List) (x as num).toInt()],
          pontos: j['pts'] as String,
        ),
        fim: j['fim'] as bool,
      );
}

class Sessao {
  final String dia;
  final TipoTreino tipo;
  final String titulo;
  final int minutos;
  final int pontos;

  /// 1 (muito leve) a 10 (no limite).
  final int esforco;

  /// Quanto do planejado foi feito: 1 = tudo.
  final double razao;
  final double km;
  final List<String> dores;
  final List<ItemFeito> itens;
  final List<int> parciais;
  final String pontosGps;

  const Sessao({
    required this.dia,
    required this.tipo,
    required this.titulo,
    required this.minutos,
    required this.pontos,
    required this.esforco,
    required this.razao,
    this.km = 0,
    this.dores = const [],
    this.itens = const [],
    this.parciais = const [],
    this.pontosGps = '',
  });

  Map<String, dynamic> toJson() => {
        'dia': dia,
        'tipo': tipo.name,
        'titulo': titulo,
        'min': minutos,
        'pts': pontos,
        'esf': esforco,
        'razao': razao,
        'km': km,
        'dores': dores,
        'itens': itens.map((e) => e.toJson()).toList(),
        if (parciais.isNotEmpty) 'parc': parciais,
        if (pontosGps.isNotEmpty) 'gps': pontosGps,
      };

  factory Sessao.fromJson(Map<String, dynamic> j) => Sessao(
        dia: j['dia'] as String,
        tipo: TipoTreino.values.byName(j['tipo'] as String),
        titulo: j['titulo'] as String,
        minutos: (j['min'] as num).toInt(),
        pontos: (j['pts'] as num).toInt(),
        esforco: (j['esf'] as num).toInt(),
        razao: (j['razao'] as num).toDouble(),
        km: (j['km'] as num).toDouble(),
        dores: List<String>.from(j['dores'] as List),
        itens: (j['itens'] as List)
            .map((e) => ItemFeito.fromJson(_mapa(e)))
            .toList(),
        parciais: [
          for (final x in j['parc'] as List? ?? const []) (x as num).toInt(),
        ],
        pontosGps: j['gps'] as String? ?? '',
      );
}

/// Sono e água de um dia.
class Diario {
  /// 0 = não informado, 1 = ruim, 2 = ok, 3 = bom.
  int sono;

  /// Minutos dormidos; 0 = não informado.
  int sonoMin;

  /// O que atrapalhou ou ajudou a noite.
  List<String> motivos;
  String nota;

  /// Cada vez que bebeu água, em ml.
  List<int> goles;
  Diario(
      {this.sono = 0,
      this.sonoMin = 0,
      List<String>? motivos,
      this.nota = '',
      List<int>? goles})
      : motivos = motivos ?? [],
        goles = goles ?? [];

  int get agua => goles.fold(0, (a, b) => a + b);

  Map<String, dynamic> toJson() => {
        's': sono,
        if (sonoMin > 0) 'sm': sonoMin,
        if (motivos.isNotEmpty) 'mot': motivos,
        if (nota.isNotEmpty) 'nota': nota,
        'ml': goles,
      };
  factory Diario.fromJson(Map<String, dynamic> j) => Diario(
        sono: (j['s'] as num).toInt(),
        sonoMin: (j['sm'] as num?)?.toInt() ?? 0,
        motivos: List<String>.from(j['mot'] as List? ?? const []),
        nota: j['nota'] as String? ?? '',
        // Até a 0.3 a água era em copos; cada um conta 250 ml.
        goles: j['ml'] == null
            ? List.filled((j['c'] as num?)?.toInt() ?? 0, 250, growable: true)
            : [for (final x in j['ml'] as List) (x as num).toInt()],
      );
}

/// Medidas do corpo em centímetros, por nome.
class Medida {
  final String dia;
  final Map<String, double> cm;
  const Medida(this.dia, this.cm);

  Map<String, dynamic> toJson() => {'dia': dia, 'cm': cm};
  factory Medida.fromJson(Map<String, dynamic> j) => Medida(
      j['dia'] as String,
      _mapa(j['cm']).map((k, v) => MapEntry(k, (v as num).toDouble())));
}

class Foto {
  final String dia;
  final String arquivo;
  const Foto(this.dia, this.arquivo);

  Map<String, dynamic> toJson() => {'dia': dia, 'arq': arquivo};
  factory Foto.fromJson(Map<String, dynamic> j) =>
      Foto(j['dia'] as String, j['arq'] as String);
}

class Tarefa {
  final String id;
  String titulo;

  /// "aaaa-mm-dd", ou null para "algum dia".
  String? dia;

  /// '', 'diaria', 'semanal' ou 'mensal'.
  String repete;
  String? metaId;

  /// Dias em que foi concluída.
  List<String> feitas;

  Tarefa({
    required this.id,
    required this.titulo,
    this.dia,
    this.repete = '',
    this.metaId,
    List<String>? feitas,
  }) : feitas = feitas ?? [];

  bool get concluida => repete.isEmpty && feitas.isNotEmpty;

  /// Se aparece na lista do dia [quando] (feita ou não).
  bool caiEm(DateTime quando) {
    final k = chaveDia(quando);
    if (feitas.contains(k)) return true;
    final d = dia;
    if (d == null) return false;
    if (repete.isEmpty) return d == k;
    if (d.compareTo(k) > 0) return false;
    final ini = DateTime.parse(d);
    switch (repete) {
      case 'semanal':
        return ini.weekday == quando.weekday;
      case 'mensal':
        final fim = DateTime(quando.year, quando.month + 1, 0).day;
        return quando.day == (ini.day > fim ? fim : ini.day);
      default:
        return true;
    }
  }

  bool atrasada(DateTime hoje) =>
      repete.isEmpty &&
      feitas.isEmpty &&
      dia != null &&
      dia!.compareTo(chaveDia(hoje)) < 0;

  Map<String, dynamic> toJson() => {
        'id': id,
        't': titulo,
        'dia': dia,
        'rep': repete,
        'meta': metaId,
        'feitas': feitas,
      };

  factory Tarefa.fromJson(Map<String, dynamic> j) => Tarefa(
        id: j['id'] as String,
        titulo: j['t'] as String,
        dia: j['dia'] as String?,
        repete: j['rep'] as String? ?? '',
        metaId: j['meta'] as String?,
        feitas: List<String>.from(j['feitas'] as List),
      );
}

class Meta {
  final String id;
  String titulo;

  /// "aaaa-mm": mês em que quer concluir.
  String mes;
  String? concluidaEm;
  Meta(
      {required this.id,
      required this.titulo,
      required this.mes,
      this.concluidaEm});

  Map<String, dynamic> toJson() =>
      {'id': id, 't': titulo, 'mes': mes, 'fim': concluidaEm};
  factory Meta.fromJson(Map<String, dynamic> j) => Meta(
        id: j['id'] as String,
        titulo: j['t'] as String,
        mes: j['mes'] as String,
        concluidaEm: j['fim'] as String?,
      );
}

/// Tudo o que o app sabe.
class Dados {
  Perfil? perfil;
  List<Peso> pesos;
  List<Avaliacao> avaliacoes;
  List<Sessao> sessoes;
  Map<String, Capacidade> capacidades;

  /// Exercício atual de cada família.
  Map<String, String> atual;
  int pontosExtras;

  /// Semanas (segunda-feira) que já renderam o bônus de semana completa.
  Set<String> semanasPremiadas;

  /// Carga atual de cada exercício de academia, em kg.
  Map<String, double> cargas;
  Map<String, Diario> diario;
  List<Medida> medidas;
  List<Foto> fotos;
  List<Tarefa> tarefas;
  List<Meta> metas;

  /// "id|dia" das tarefas que renderam pontos.
  Set<String> tarefasPagas;
  DadosFinanceiros financas;
  DadosEstudos estudos;

  Dados({
    this.perfil,
    List<Peso>? pesos,
    List<Avaliacao>? avaliacoes,
    List<Sessao>? sessoes,
    Map<String, Capacidade>? capacidades,
    Map<String, String>? atual,
    this.pontosExtras = 0,
    Set<String>? semanasPremiadas,
    Map<String, double>? cargas,
    Map<String, Diario>? diario,
    List<Medida>? medidas,
    List<Foto>? fotos,
    List<Tarefa>? tarefas,
    List<Meta>? metas,
    Set<String>? tarefasPagas,
    DadosFinanceiros? financas,
    DadosEstudos? estudos,
  })  : estudos = estudos ?? DadosEstudos(),
        financas = financas ?? DadosFinanceiros(),
        semanasPremiadas = semanasPremiadas ?? {},
        cargas = cargas ?? {},
        diario = diario ?? {},
        medidas = medidas ?? [],
        fotos = fotos ?? [],
        tarefas = tarefas ?? [],
        metas = metas ?? [],
        tarefasPagas = tarefasPagas ?? {},
        pesos = pesos ?? [],
        avaliacoes = avaliacoes ?? [],
        sessoes = sessoes ?? [],
        capacidades = capacidades ?? {},
        atual = atual ?? {};

  Map<String, dynamic> toJson() => {
        'versao': 3,
        'perfil': perfil?.toJson(),
        'pesos': pesos.map((e) => e.toJson()).toList(),
        'avaliacoes': avaliacoes.map((e) => e.toJson()).toList(),
        'sessoes': sessoes.map((e) => e.toJson()).toList(),
        'capacidades': capacidades.map((k, v) => MapEntry(k, v.toJson())),
        'atual': atual,
        'extras': pontosExtras,
        'semanas': semanasPremiadas.toList(),
        'cargas': cargas,
        'diario': diario.map((k, v) => MapEntry(k, v.toJson())),
        'medidas': medidas.map((e) => e.toJson()).toList(),
        'fotos': fotos.map((e) => e.toJson()).toList(),
        'tarefas': tarefas.map((e) => e.toJson()).toList(),
        'metas': metas.map((e) => e.toJson()).toList(),
        'pagas': tarefasPagas.toList(),
        'fin': financas.toJson(),
        'estudos': estudos.toJson(),
      };

  factory Dados.fromJson(Map<String, dynamic> j) => Dados(
        perfil:
            j['perfil'] == null ? null : Perfil.fromJson(_mapa(j['perfil'])),
        estudos: j['estudos'] == null
            ? null
            : DadosEstudos.fromJson(_mapa(j['estudos'])),
        pesos:
            (j['pesos'] as List).map((e) => Peso.fromJson(_mapa(e))).toList(),
        avaliacoes: (j['avaliacoes'] as List)
            .map((e) => Avaliacao.fromJson(_mapa(e)))
            .toList(),
        sessoes: (j['sessoes'] as List)
            .map((e) => Sessao.fromJson(_mapa(e)))
            .toList(),
        capacidades: _mapa(j['capacidades'])
            .map((k, v) => MapEntry(k, Capacidade.fromJson(_mapa(v)))),
        atual: Map<String, String>.from(j['atual'] as Map),
        pontosExtras: (j['extras'] as num).toInt(),
        semanasPremiadas:
            Set<String>.from(j['semanas'] as List? ?? const []),
        cargas: _mapa(j['cargas'] ?? const {})
            .map((k, v) => MapEntry(k, (v as num).toDouble())),
        diario: _mapa(j['diario'] ?? const {})
            .map((k, v) => MapEntry(k, Diario.fromJson(_mapa(v)))),
        medidas: [
          for (final e in j['medidas'] as List? ?? const [])
            Medida.fromJson(_mapa(e)),
        ],
        fotos: [
          for (final e in j['fotos'] as List? ?? const [])
            Foto.fromJson(_mapa(e)),
        ],
        tarefas: [
          for (final e in j['tarefas'] as List? ?? const [])
            Tarefa.fromJson(_mapa(e)),
        ],
        metas: [
          for (final e in j['metas'] as List? ?? const [])
            Meta.fromJson(_mapa(e)),
        ],
        tarefasPagas: Set<String>.from(j['pagas'] as List? ?? const []),
        financas: j['fin'] == null
            ? null
            : DadosFinanceiros.fromJson(_mapa(j['fin'])),
      );
}
