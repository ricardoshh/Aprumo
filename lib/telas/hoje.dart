import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../armazem.dart';
import '../financas.dart';
import '../modelos.dart';
import '../motor.dart';
import '../nativo.dart';
import '../recompensas.dart';
import '../widgets/boneco.dart';
import '../widgets/comuns.dart';
import 'dialogos.dart';
import 'financas_formularios.dart';
import 'tarefas.dart';
import 'treino_guiado.dart';
import 'trilha.dart';

class TelaHoje extends StatelessWidget {
  final Armazem armazem;
  const TelaHoje({super.key, required this.armazem});

  Future<void> _abrir(BuildContext context, Treino t) async {
    final nav = Navigator.of(context);
    final msg = ScaffoldMessenger.of(context);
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
      gps = r && await Nativo.gpsPermissao();
      if (r && !gps) {
        msg.showSnackBar(const SnackBar(
            content: Text('Sem permissão de localização, sigo sem GPS.')));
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
    final tarefas = [...m.atrasadas(hoje), ...m.tarefasDo(hoje)];
    final vencer = Caixa(armazem.dados.financas, hoje).aVencer(3);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      children: [
        Text('${_saudacao(hoje.hour)}, ${armazem.perfil!.nome}',
            style: t.headlineMedium),
        const SizedBox(height: 16),
        CartaoNivel(
          motor: m,
          aoTocar: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => TelaTrilha(armazem: armazem))),
        ),
        const SizedBox(height: 24),
        _Semana(motor: m, hoje: hoje),
        const SizedBox(height: 16),
        _CartaoDiario(armazem: armazem),
        const SizedBox(height: 16),
        for (final tipo in previstos.where(feitos.contains))
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _Concluido(treino: m.montar(tipo, hoje)),
          ),
        for (final tipo in faltam)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: CartaoTreino(
              treino: m.montar(tipo, hoje),
              destaque: tipo == faltam.first,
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
            titulo: 'Tudo feito por hoje',
            texto: 'Agora é comer bem e dormir.',
          ),
        const SizedBox(height: 12),
        Text('Treino extra', style: t.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final tipo in TipoTreino.values)
              if (!faltam.contains(tipo))
                ActionChip(
                  avatar: Icon(iconeTreino(tipo), size: 18),
                  label: Text(m.montar(tipo, hoje).titulo),
                  onPressed: () => _previa(context, m.montar(tipo, hoje)),
                ),
          ],
        ),
        if (vencer.isNotEmpty) ...[
          const TituloSecao('Contas a pagar'),
          for (final x in vencer)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.receipt_long_outlined),
              title: Text(x.descricao),
              subtitle: Text(x.dia.compareTo(chaveDia(hoje)) < 0
                  ? 'Atrasada desde ${diaCurto(x.dia)}'
                  : 'Vence ${diaFalado(x.dia).toLowerCase()}'),
              trailing: Text(armazem.dados.financas.ocultar
                  ? '••••'
                  : reais(-x.valor)),
              onTap: () => acoesMovimento(context, armazem, x),
            ),
        ],
        Row(
          children: [
            const Expanded(child: TituloSecao('Tarefas de hoje')),
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: IconButton(
                  tooltip: 'Nova tarefa',
                  onPressed: () => editarTarefa(context, armazem),
                  icon: const Icon(Icons.add_circle_outline)),
            ),
          ],
        ),
        if (tarefas.isEmpty) Text('Nada marcado.', style: t.bodyLarge),
        for (final x in tarefas)
          LinhaTarefa(
              armazem: armazem, tarefa: x, mostrarDia: x.atrasada(hoje)),
        if (m.pesagemPendente(hoje) || m.avaliacaoPendente(hoje)) ...[
          const TituloSecao('Atualize seus números'),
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
        if (sugestoes.isNotEmpty) ...[
          const TituloSecao('Sua direção'),
          for (final s in sugestoes)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.explore_outlined, size: 22, color: cores.primary),
                  const SizedBox(width: 12),
                  Expanded(child: Text(s, style: t.bodyLarge)),
                ],
              ),
            ),
        ],
      ],
    );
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

/// Sono e água em dois toques.
class _CartaoDiario extends StatelessWidget {
  final Armazem armazem;
  const _CartaoDiario({required this.armazem});

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final d = armazem.dados.diario[chaveDia(DateTime.now())];
    final copos = d?.copos ?? 0;
    final meta = armazem.perfil!.metaCopos;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: cores.surfaceContainerLow,
          borderRadius: BorderRadius.circular(28)),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text('Como dormiu?', style: t.titleMedium)),
              for (final e in const {
                1: (Icons.sentiment_dissatisfied_outlined, 'Mal'),
                2: (Icons.sentiment_neutral_outlined, 'Mais ou menos'),
                3: (Icons.sentiment_satisfied_outlined, 'Bem'),
              }.entries)
                IconButton.filled(
                  tooltip: e.value.$2,
                  isSelected: d?.sono == e.key,
                  onPressed: () {
                    final h = armazem.diarioHoje;
                    h.sono = h.sono == e.key ? 0 : e.key;
                    armazem.salvar();
                  },
                  icon: Icon(e.value.$1),
                ),
            ],
          ),
          if (d?.sono == 1)
            Align(
              alignment: Alignment.centerLeft,
              child: Text('Aliviei o treino de hoje.', style: t.bodyMedium),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Água: $copos de $meta copos', style: t.titleMedium),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                          minHeight: 10,
                          value: (copos / meta).clamp(0.0, 1.0)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              IconButton(
                tooltip: 'Tirar um copo',
                onPressed: copos > 0
                    ? () {
                        armazem.diarioHoje.copos--;
                        armazem.salvar();
                      }
                    : null,
                icon: const Icon(Icons.remove),
              ),
              IconButton.filled(
                tooltip: 'Mais um copo',
                onPressed: () {
                  armazem.diarioHoje.copos++;
                  armazem.salvar();
                },
                icon: const Icon(Icons.water_drop_outlined),
              ),
            ],
          ),
        ],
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

class _Concluido extends StatelessWidget {
  final Treino treino;
  const _Concluido({required this.treino});

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return ListTile(
      tileColor: cores.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      leading: Icon(Icons.check_circle, color: cores.primary),
      title: Text(treino.titulo),
      subtitle: const Text('Feito hoje'),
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

class CartaoTreino extends StatelessWidget {
  final Treino treino;
  final bool destaque;
  final void Function(Treino) aoComecar;
  final VoidCallback? aoAjustar;
  const CartaoTreino(
      {super.key,
      required this.treino,
      required this.destaque,
      required this.aoComecar,
      this.aoAjustar});

  @override
  Widget build(BuildContext context) {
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
          if (series.isNotEmpty) const SizedBox(height: 12),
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
