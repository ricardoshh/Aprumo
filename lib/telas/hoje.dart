import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../armazem.dart';
import '../blocos_hoje.dart';
import '../financas.dart';
import '../modelos.dart';
import '../motor.dart';
import '../nativo.dart';
import '../recompensas.dart';
import '../widgets/boneco.dart';
import '../widgets/comuns.dart';
import 'ajustar_hoje.dart';
import 'dialogos.dart';
import 'estudos.dart';
import 'fim_treino.dart';
import 'financas.dart';
import 'financas_formularios.dart';
import 'financas_planejar.dart';
import 'habitos.dart';
import 'preparo_gps.dart';
import 'semana.dart';
import 'tarefas.dart';
import 'treino_guiado.dart';
import 'trilha.dart';

class TelaHoje extends StatelessWidget {
  final Armazem armazem;
  const TelaHoje({super.key, required this.armazem});

  Future<void> _abrir(BuildContext context, Treino t) async {
    final nav = Navigator.of(context);
    if (armazem.andamento != null) {
      if (!await confirmar(
          context,
          'Começar outro treino?',
          'O treino interrompido será descartado.',
          'Começar')) {
        return;
      }
      await armazem.limparAndamento();
      if (!context.mounted) return;
    }
    var gps = false;
    if (Nativo.ligado && (t.chave == 'corrida' || t.chave == 'caminhada')) {
      final r = await showModalBottomSheet<bool>(
        context: context,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Onde vai ser?', style: Theme.of(c).textTheme.headlineSmall),
                const SizedBox(height: 16),
                FilledButton.icon(
                    onPressed: () => Navigator.of(c).pop(true),
                    icon: const Icon(Icons.gps_fixed),
                    label: const Text('Na rua, com GPS')),
                const SizedBox(height: 8),
                FilledButton.tonalIcon(
                    onPressed: () => Navigator.of(c).pop(false),
                    icon: const Icon(Icons.directions_run),
                    label: const Text('Na esteira, sem GPS')),
                const SizedBox(height: 8),
                const Text('Com GPS, pode apagar a tela: a voz continua '
                    'avisando. O percurso fica só no seu aparelho.'),
              ],
            ),
          ),
        ),
      );
      if (r == null) return;
      if (r) {
        if (!context.mounted) return;
        final ok = await prepararGps(context);
        if (ok == null) return;
        gps = ok;
      }
    }
    nav.push(MaterialPageRoute<void>(
        builder: (_) =>
            TelaTreinoGuiado(armazem: armazem, treino: t, gps: gps)));
  }

  String _saudacao(int h) =>
      h < 12 ? 'Bom dia' : (h < 18 ? 'Boa tarde' : 'Boa noite');

  @override
  Widget build(BuildContext context) {
    final hoje = DateTime.now();
    final m = armazem.motor;
    final t = Theme.of(context).textTheme;
    final cores = Theme.of(context).colorScheme;
    final previstos = m.tiposDoDia(hoje);
    final feitos = m.feitosEm(hoje);
    final faltam = previstos.where((x) => !feitos.contains(x)).toList();
    final sugestoes = m.sugestoes(hoje);
    final k = chaveDia(hoje);
    final todas = [...m.atrasadas(hoje), ...m.tarefasDo(hoje)];
    final pendentes = todas.where((x) => !x.feitas.contains(k)).toList();
    final prontas = todas.where((x) => x.feitas.contains(k)).toList();
    final vencer = Caixa(armazem.dados.financas, hoje).aVencer(3);
    final parado = armazem.andamento;
    final treinosFeitos = previstos.where(feitos.contains).toList();
    final f = armazem.dados.financas;
    final ativos = blocosAtivos(armazem.perfil!);
    final estudando = armazem.dados.estudos.cronometro != null;

    // O que não pode ser escondido: aparece no lugar do bloco, ou no topo.
    final interrompido = [
      if (parado != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: _Interrompido(
            andamento: parado,
            aoContinuar: () => _continuar(context, parado),
            aoDescartar: () async {
              if (await confirmar(context, 'Descartar o treino?',
                  'O que você já fez nele será perdido.', 'Descartar')) {
                await armazem.limparAndamento();
              }
            },
          ),
        ),
    ];
    List<Widget> conteudo(String id) => switch (id) {
          'semana' => [_Semana(motor: m, hoje: hoje)],
          'resumo' => [
            if (hoje.weekday == 7 || hoje.weekday == 1)
              ListTile(
                  tileColor: cores.surfaceContainerLow,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20)),
                  leading: Icon(Icons.insights, color: cores.primary),
                  title: const Text('Veja como foi sua semana'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => TelaSemana(armazem: armazem))),
                ),
          ],
          'treino' => [
            ...interrompido,
            for (final tipo in faltam)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: CartaoTreino(
                  treino: m.montar(tipo, hoje),
                  destaque: parado == null && tipo == faltam.first,
                  aoAjustar: () => _ajustar(context),
                  aoComecar: (x) => _abrir(context, x),
                ),
              ),
            if (previstos.isEmpty)
              const _Aviso(
                anim: 'respiracao',
                titulo: 'Hoje é descanso',
                texto: 'O músculo cresce na recuperação.',
              )
            else if (faltam.isEmpty)
              const _Aviso(
                anim: 'polichinelo',
                titulo: 'Treino do dia feito',
                texto: 'Agora é comer bem e dormir.',
              ),
          ],
          'estudos' => [
            if (armazem.dados.estudos.materias.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: CartaoEstudoHoje(armazem: armazem),
              ),
          ],
          'contas' => [
            if (vencer.isNotEmpty) ...[
              const TituloSecao('Contas a pagar'),
              for (final x in vencer)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.receipt_long_outlined),
                  title: Text(x.descricao),
                  subtitle: Text(x.dia.compareTo(k) < 0
                      ? 'Atrasada desde ${diaCurto(x.dia)}'
                      : 'Vence ${diaFalado(x.dia).toLowerCase()}'),
                  trailing: Text(armazem.dados.financas.ocultar
                      ? '••••'
                      : reais(-x.valor)),
                  onTap: () => acoesMovimento(context, armazem, x),
                ),
            ],
          ],
          'tarefas' => [
            Row(
              children: [
                const Expanded(child: TituloSecao('Tarefas')),
                Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: IconButton(
                      tooltip: 'Nova tarefa',
                      onPressed: () => editarTarefa(context, armazem),
                      icon: const Icon(Icons.add_circle_outline)),
                ),
              ],
            ),
            if (pendentes.isEmpty)
              Text(prontas.isEmpty ? 'Nada marcado para hoje.' : 'Tudo resolvido.',
                  style: t.bodyLarge),
            for (final x in pendentes)
              LinhaTarefa(
                  armazem: armazem, tarefa: x, mostrarDia: x.atrasada(hoje)),
          ],
          'lembretes' => [
            if (m.pesagemPendente(hoje))
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.monitor_weight_outlined),
                title: const Text('Registrar o peso da semana'),
                trailing: const Text('+10'),
                onTap: () => pedirPeso(context, armazem),
              ),
            if (m.avaliacaoPendente(hoje))
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.speed),
                title: const Text('Refazer o teste do mês'),
                trailing: const Text('+50'),
                onTap: () => abrirTeste(context, armazem),
              ),
          ],
          'sono' => [CartaoSono(armazem: armazem)],
          'agua' => [CartaoAgua(armazem: armazem)],
          'direcao' => [
            if (sugestoes.isNotEmpty) ...[
              const TituloSecao('Sua direção'),
              _direcao(sugestoes.first, t, cores),
              if (sugestoes.length > 1)
                _Dobra(
                  titulo: 'Ver mais ${sugestoes.length - 1}',
                  filhos: [
                    for (final s in sugestoes.skip(1)) _direcao(s, t, cores),
                  ],
                ),
            ],
          ],
          'feito' => [
            if (treinosFeitos.isNotEmpty || prontas.isNotEmpty)
              _Dobra(
                titulo: 'Feito hoje: ${treinosFeitos.length + prontas.length}',
                filhos: [
                  for (final tipo in treinosFeitos)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.check_circle, color: cores.primary),
                      title: Text(nomesTreino[tipo]!),
                    ),
                  for (final x in prontas) LinhaTarefa(armazem: armazem, tarefa: x),
                ],
              ),
          ],
          'extra' => [
            _Dobra(
              titulo: 'Fazer um treino extra',
              filhos: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (final tipo in TipoTreino.values)
                        if (!faltam.contains(tipo))
                          ActionChip(
                            avatar: Icon(iconeTreino(tipo), size: 18),
                            label: Text(nomesTreino[tipo]!),
                            onPressed: () => _previa(context, m.montar(tipo, hoje)),
                          ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          'saldo' => [if (f.contas.isNotEmpty) _saldo(context, f, hoje)],
          'objetivo' => _objetivo(context, f, hoje),
          _ => const [],
        };

    final corpo = <Widget>[
      if (!ativos.contains('treino')) ...interrompido,
      if (!ativos.contains('estudos') && estudando)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: CartaoEstudoHoje(armazem: armazem),
        ),
    ];
    String? antes;
    for (final id in ativos) {
      final l = conteudo(id);
      if (l.isEmpty) continue;
      final e = espacoAntes(antes, id);
      if (e > 0) corpo.add(SizedBox(height: e));
      corpo.addAll(l);
      antes = id;
    }
    void ajustarTela() => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => TelaAjustarHoje(armazem: armazem)));

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                  '${_saudacao(hoje.hour)}, '
                  '${armazem.perfil!.nome.split(' ').first}',
                  style: t.headlineMedium),
            ),
            _PilulaNivel(
              motor: m,
              aoTocar: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => TelaTrilha(armazem: armazem))),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ...corpo,
        if (corpo.isEmpty) ...[
          const SizedBox(height: 24),
          Text('Nada para mostrar aqui',
              textAlign: TextAlign.center, style: t.titleLarge),
          const SizedBox(height: 8),
          Text('Escolha o que quer ver quando abrir o app.',
              textAlign: TextAlign.center, style: t.bodyLarge),
          const SizedBox(height: 16),
          FilledButton(
              onPressed: ajustarTela, child: const Text('Montar a tela Hoje')),
        ] else
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Center(
              child: TextButton.icon(
                  onPressed: ajustarTela,
                  icon: const Icon(Icons.tune, size: 18),
                  label: const Text('Ajustar esta tela')),
            ),
          ),
      ],
    );
  }

  Widget _cartao(BuildContext context, IconData icone, String titulo,
          String texto, VoidCallback aoTocar) =>
      ListTile(
        tileColor: Theme.of(context).colorScheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        leading: Icon(icone, color: Theme.of(context).colorScheme.primary),
        title: Text(titulo),
        subtitle: Text(texto),
        trailing: const Icon(Icons.chevron_right),
        onTap: aoTocar,
      );

  Widget _saldo(BuildContext context, DadosFinanceiros f, DateTime hoje) {
    final x = Caixa(f, hoje);
    final r = x.visao(x.mesAtual, x.mesAtual).single;
    String v(int n) => f.ocultar ? r'R$ ••••' : reais(n);
    return _cartao(
      context,
      Icons.account_balance_wallet_outlined,
      'Fim do mês: ${v(r.fim)}',
      'Você tem agora ${v(x.saldoAtual)}',
      () => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Finanças')),
          body: ListenableBuilder(
            listenable: armazem,
            builder: (_, __) => TelaFinancas(armazem: armazem),
          ),
        ),
      )),
    );
  }

  /// O objetivo com a maior parte já guardada, entre os que faltam.
  List<Widget> _objetivo(
      BuildContext context, DadosFinanceiros f, DateTime hoje) {
    final x = Caixa(f, hoje);
    final l = [
      for (final o in f.objetivos)
        if (x.guardado(o) < o.alvo) (o, x.guardado(o)),
    ]..sort((a, b) => (b.$2 / b.$1.alvo).compareTo(a.$2 / a.$1.alvo));
    if (l.isEmpty) return const [];
    final (o, tem) = l.first;
    final parte = '${(tem / o.alvo * 100).floor()}%';
    return [
      _cartao(
        context,
        Icons.flag_outlined,
        '${o.nome}: $parte',
        f.ocultar
            ? r'Falta R$ ••••'
            : 'Falta ${reais(o.alvo - tem)} de ${reais(o.alvo)}',
        () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => FormObjetivo(armazem: armazem, objetivo: o))),
      ),
    ];
  }

  Widget _direcao(String s, TextTheme t, ColorScheme cores) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.explore_outlined, size: 22, color: cores.primary),
            const SizedBox(width: 12),
            Expanded(child: Text(s, style: t.bodyLarge)),
          ],
        ),
      );

  Future<void> _continuar(BuildContext context, Andamento x) async {
    final nav = Navigator.of(context);
    if (x.fim) {
      nav.push(MaterialPageRoute<void>(
          builder: (_) => TelaFimTreino(
              armazem: armazem,
              treino: x.treino,
              feitos: x.feitos,
              cargas: x.cargas,
              percurso: x.percurso,
              minutos: (x.segundos / 60).ceil().clamp(1, 600))));
      return;
    }
    final gps = x.gps ? await prepararGps(context) : false;
    if (gps == null) return;
    nav.push(MaterialPageRoute<void>(
        builder: (_) => TelaTreinoGuiado(
            armazem: armazem, treino: x.treino, gps: gps, retomar: x)));
  }

  void _ajustar(BuildContext context) {
    final m = armazem.motor;
    final hoje = DateTime.now();
    var min = m.minutosDe(hoje);
    var en = m.energia(hoje);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, mudar) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Ajustar só hoje',
                    style: Theme.of(c).textTheme.headlineSmall),
                const SizedBox(height: 16),
                Text('Quanto tempo você tem?',
                    style: Theme.of(c).textTheme.titleMedium),
                EscolhaUnica<int>(
                  opcoes: {
                    for (final x in {15, 20, 30, 45, 60, min}.toList()..sort())
                      x: '$x min',
                  },
                  valor: min,
                  aoMudar: (v) => mudar(() => min = v),
                ),
                const SizedBox(height: 16),
                Text('Como está se sentindo?',
                    style: Theme.of(c).textTheme.titleMedium),
                EscolhaUnica<int>(
                  opcoes: const {
                    -1: 'Cansado, mais leve',
                    0: 'Normal',
                    1: 'Forte, mais pesado',
                  },
                  valor: en,
                  aoMudar: (v) => mudar(() => en = v),
                ),
                const SizedBox(height: 8),
                const Text('Treino mais leve conta para a sequência e não '
                    'baixa suas cargas.'),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () {
                    armazem.ajustarHoje(Ajuste(chaveDia(hoje), min, en));
                    Navigator.of(c).pop();
                  },
                  child: const Text('Aplicar'),
                ),
                if (armazem.ajuste != null)
                  TextButton(
                    onPressed: () {
                      armazem.ajustarHoje(null);
                      Navigator.of(c).pop();
                    },
                    child: const Text('Voltar ao treino original'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _previa(BuildContext context, Treino treino) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: CartaoTreino(
            treino: treino,
            destaque: true,
            aberto: true,
            aoComecar: (x) {
              Navigator.of(c).pop();
              _abrir(context, x);
            },
          ),
        ),
      ),
    );
  }
}

/// Nível sempre à vista, com o que falta para a próxima recompensa.
class CartaoNivel extends StatelessWidget {
  final Motor motor;
  final VoidCallback? aoTocar;
  const CartaoNivel({super.key, required this.motor, this.aoTocar});

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final cor = cores.onTertiaryContainer;
    final premio = proximoPremio(motor.nivel);
    final falta = Motor.pontosDoNivel(motor.nivel + 1) - motor.pontos;
    return Material(
      color: cores.tertiaryContainer,
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: aoTocar,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              SeloNivel(motor.nivel, tamanho: 60, aceso: true),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tituloDoNivel(motor.nivel),
                        style: t.titleLarge?.copyWith(color: cor)),
                    const SizedBox(height: 8),
                    BarraNivel(motor.progressoNivel),
                    const SizedBox(height: 8),
                    Text('Faltam $falta pontos para o nível ${motor.nivel + 1}',
                        style: t.bodyMedium?.copyWith(color: cor)),
                    if (premio != null)
                      Text(
                          'Próximo prêmio: ${premio.nome}, '
                          'nível ${premio.nivel}',
                          style: t.bodyMedium?.copyWith(color: cor)),
                  ],
                ),
              ),
              if (aoTocar != null) Icon(Icons.chevron_right, color: cor),
            ],
          ),
        ),
      ),
    );
  }
}

class BarraNivel extends StatelessWidget {
  final double valor;
  const BarraNivel(this.valor, {super.key});

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: valor),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: LinearProgressIndicator(
          value: v,
          minHeight: 14,
          color: cores.tertiary,
          backgroundColor: cores.surface,
        ),
      ),
    );
  }
}

/// Medalha com o número do nível.
class SeloNivel extends StatelessWidget {
  final int nivel;
  final double tamanho;
  final bool aceso;
  const SeloNivel(this.nivel,
      {super.key, required this.tamanho, required this.aceso});

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Container(
      width: tamanho,
      height: tamanho,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: aceso ? cores.tertiary : cores.surfaceContainerHighest,
        shape: const StarBorder(
            points: 8, innerRadiusRatio: 0.86, pointRounding: 0.5),
      ),
      child: Text('$nivel',
          style: TextStyle(
              fontSize: tamanho * 0.38,
              fontWeight: FontWeight.w900,
              color: aceso ? cores.onTertiary : cores.onSurfaceVariant)),
    );
  }
}

/// Nível em poucas letras, no canto. O cartão completo fica na trilha.
class _PilulaNivel extends StatelessWidget {
  final Motor motor;
  final VoidCallback aoTocar;
  const _PilulaNivel({required this.motor, required this.aoTocar});

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: 'Nível ${motor.nivel}, ver recompensas',
      child: InkWell(
        onTap: aoTocar,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 56,
          height: 56,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: motor.progressoNivel,
                  strokeWidth: 5,
                  strokeCap: StrokeCap.round,
                  color: cores.tertiary,
                  backgroundColor: cores.surfaceContainerHighest,
                ),
              ),
              ExcludeSemantics(
                  child: SeloNivel(motor.nivel, tamanho: 40, aceso: true)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Conteúdo recolhido, para a tela mostrar primeiro o que falta fazer.
class _Dobra extends StatelessWidget {
  final String titulo;
  final List<Widget> filhos;
  const _Dobra({required this.titulo, required this.filhos});

  @override
  Widget build(BuildContext context) => ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        shape: const Border(),
        title: Text(titulo, style: Theme.of(context).textTheme.titleMedium),
        children: filhos,
      );
}

class _Interrompido extends StatelessWidget {
  final Andamento andamento;
  final VoidCallback aoContinuar;
  final VoidCallback aoDescartar;
  const _Interrompido(
      {required this.andamento,
      required this.aoContinuar,
      required this.aoDescartar});

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final x = andamento;
    final cor = cores.onPrimaryContainer;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: cores.primaryContainer,
          borderRadius: BorderRadius.circular(28)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(x.fim ? 'Falta salvar seu treino' : 'Treino interrompido',
              style: t.headlineSmall?.copyWith(color: cor)),
          Text(
              '${x.treino.titulo}, ${diaFalado(x.dia).toLowerCase()}. '
              '${x.fim ? 'Diga como foi para contar no histórico.' : 'Parou em ${x.treino.passos[x.passo].titulo.toLowerCase()}.'}',
              style: t.bodyLarge?.copyWith(color: cor)),
          const SizedBox(height: 16),
          FilledButton(
              onPressed: aoContinuar,
              child: Text(x.fim ? 'Salvar treino' : 'Continuar')),
          TextButton(
              style: TextButton.styleFrom(foregroundColor: cor),
              onPressed: aoDescartar,
              child: const Text('Descartar')),
        ],
      ),
    );
  }
}

class _Aviso extends StatelessWidget {
  final String anim;
  final String titulo;
  final String texto;
  const _Aviso({required this.anim, required this.titulo, required this.texto});

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: cores.secondaryContainer,
          borderRadius: BorderRadius.circular(28)),
      child: Row(
        children: [
          SizedBox(
              width: 110,
              child: Boneco(anim,
                  fundo: cores.secondaryContainer,
                  corpo: cores.onSecondaryContainer)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo,
                    style: t.titleLarge
                        ?.copyWith(color: cores.onSecondaryContainer)),
                const SizedBox(height: 4),
                Text(texto,
                    style: t.bodyLarge
                        ?.copyWith(color: cores.onSecondaryContainer)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Semana extends StatelessWidget {
  final Motor motor;
  final DateTime hoje;
  const _Semana({required this.motor, required this.hoje});

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final segunda = motor.segundaDe(hoje);
    final previstos = motor.previstosNaSemana(hoje);
    final feitos = motor.feitosNaSemana(hoje);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('Esta semana', style: t.titleLarge)),
            Text('${math.min(feitos, previstos)} de $previstos treinos',
                style: t.bodyLarge),
          ],
        ),
        Text(
            feitos >= previstos && previstos > 0
                ? 'Semana completa! Bônus de ${Motor.bonusSemana} pontos.'
                : 'Complete todos e ganhe +${Motor.bonusSemana} pontos.',
            style: t.bodyMedium),
        const SizedBox(height: 12),
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(child: _dia(maisDias(segunda, i), i, cores, t)),
          ],
        ),
      ],
    );
  }

  Widget _dia(DateTime dia, int i, ColorScheme cores, TextTheme t) {
    final tipos = motor.tiposDoDia(dia);
    final feito = motor.treinouEm(dia);
    final ehHoje = chaveDia(dia) == chaveDia(hoje);
    final frente = feito ? cores.onPrimary : cores.onSurface;
    return Semantics(
      label: '${nomesDia[i]}: ${feito ? 'feito' : tipos.isEmpty ? 'descanso' : tipos.map((e) => e.name).join(' e ')}',
      child: ExcludeSemantics(
        child: Container(
          height: 84,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: feito ? cores.primary : cores.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(18),
            border: ehHoje ? Border.all(color: cores.primary, width: 2.5) : null,
          ),
          child: Column(
            children: [
              Text(letrasDia[i],
                  style: t.labelLarge?.copyWith(
                      color: frente,
                      fontWeight: ehHoje ? FontWeight.w900 : FontWeight.w500)),
              const Spacer(),
              if (feito)
                Icon(Icons.check_rounded, size: 22, color: frente)
              else
                for (final x in tipos.take(2))
                  Icon(iconeTreino(x), size: 17, color: frente),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}

class CartaoTreino extends StatefulWidget {
  final Treino treino;
  final bool destaque;
  final void Function(Treino) aoComecar;
  final VoidCallback? aoAjustar;

  /// Já mostra a lista de exercícios.
  final bool aberto;
  const CartaoTreino(
      {super.key,
      required this.treino,
      required this.destaque,
      required this.aoComecar,
      this.aoAjustar,
      this.aberto = false});

  @override
  State<CartaoTreino> createState() => _CartaoTreinoState();
}

class _CartaoTreinoState extends State<CartaoTreino> {
  late bool _aberto = widget.aberto;

  @override
  Widget build(BuildContext context) {
    final treino = widget.treino;
    final destaque = widget.destaque;
    final aoComecar = widget.aoComecar;
    final aoAjustar = widget.aoAjustar;
    final cores = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final fundo = destaque ? cores.primaryContainer : cores.surfaceContainerHigh;
    final cor = destaque ? cores.onPrimaryContainer : cores.onSurface;
    final principal = treino.passos.firstWhere(
        (p) => p.tipo == TipoPasso.exercicio || p.tipo == TipoPasso.correr,
        orElse: () => treino.passos.first);

    // Uma linha por exercício.
    final series = <String, int>{};
    final exemplo = <String, Passo>{};
    for (final p in treino.passos) {
      if (p.tipo != TipoPasso.exercicio) continue;
      series[p.titulo] = (series[p.titulo] ?? 0) + 1;
      exemplo[p.titulo] = p;
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: fundo, borderRadius: BorderRadius.circular(28)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(treino.titulo,
                        style: t.headlineSmall?.copyWith(color: cor)),
                    const SizedBox(height: 4),
                    Text(treino.resumo,
                        style: t.bodyLarge?.copyWith(color: cor)),
                    Text('Cerca de ${treino.minutos} min',
                        style: t.bodyLarge?.copyWith(
                            color: cor, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              SizedBox(
                  width: 128,
                  child: Boneco(principal.anim,
                      fundo: fundo,
                      corpo: cor,
                      cor: destaque ? corDestaque : cores.primary)),
            ],
          ),
          if (series.isNotEmpty && !widget.aberto)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                    foregroundColor: cor, padding: EdgeInsets.zero),
                onPressed: () => setState(() => _aberto = !_aberto),
                icon: Icon(_aberto ? Icons.expand_less : Icons.expand_more),
                label: Text(_aberto ? 'Recolher' : 'Ver exercícios'),
              ),
            )
          else
            const SizedBox(height: 12),
          if (_aberto)
            for (final e in exemplo.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  SizedBox(
                      width: 46,
                      child: Boneco(e.value.anim,
                          parado: true,
                          item: '',
                          fundo: fundo,
                          corpo: cor,
                          cor: destaque ? corDestaque : cores.primary)),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Text(e.key,
                          style: t.bodyLarge?.copyWith(color: cor))),
                  Text(
                      '${series[e.key]} x ${e.value.alvo}'
                      '${e.value.porTempo ? ' s' : ''}'
                      '${e.value.kg > 0 ? ', ${quilos(e.value.kg)}' : ''}',
                      style: t.bodyLarge?.copyWith(
                          color: cor, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          const SizedBox(height: 16),
          destaque
              ? FilledButton.icon(
                  onPressed: () => aoComecar(treino),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Começar'),
                )
              : FilledButton.tonalIcon(
                  onPressed: () => aoComecar(treino),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text('Começar ${treino.titulo.toLowerCase()}'),
                ),
          if (aoAjustar != null)
            TextButton(
                onPressed: aoAjustar,
                style: TextButton.styleFrom(foregroundColor: cor),
                child: const Text('Pouco tempo ou cansado? Ajustar')),
        ],
      ),
    );
  }
}
