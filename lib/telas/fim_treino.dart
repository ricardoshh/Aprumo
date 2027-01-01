import 'package:flutter/material.dart';

import '../armazem.dart';
import '../catalogo.dart';
import '../modelos.dart';
import '../motor.dart';
import '../recompensas.dart';
import '../widgets/boneco.dart';
import '../widgets/comuns.dart';
import '../widgets/confete.dart';
import '../widgets/trajeto.dart';
import 'hoje.dart';
import 'trilha.dart';

String nomeEsforco(int e) {
  if (e <= 2) return 'Muito leve';
  if (e <= 4) return 'Leve';
  if (e <= 6) return 'Moderado';
  if (e <= 8) return 'Pesado';
  if (e == 9) return 'Quase no limite';
  return 'No limite';
}

/// Como foi? É daqui que o motor aprende.
class TelaFimTreino extends StatefulWidget {
  final Armazem armazem;
  final Treino treino;
  final List<int> feitos;
  final List<double> cargas;
  final Percurso? percurso;
  final int minutos;
  const TelaFimTreino(
      {super.key,
      required this.armazem,
      required this.treino,
      required this.feitos,
      this.cargas = const [],
      this.percurso,
      required this.minutos});

  @override
  State<TelaFimTreino> createState() => _TelaFimTreinoState();
}

class _TelaFimTreinoState extends State<TelaFimTreino> {
  int _esforco = 7;
  final _dores = <String>{};
  late final _km = TextEditingController(
      text: (widget.percurso?.km ?? 0) < 0.05
          ? ''
          : widget.percurso!.km.toStringAsFixed(2).replaceAll('.', ','));
  String? _erroKm;
  bool _salvando = false;
  Resultado? _res;

  bool get _temKm =>
      widget.treino.chave == 'corrida' || widget.treino.chave == 'caminhada';

  @override
  void dispose() {
    _km.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    var km = 0.0;
    if (_temKm && _km.text.trim().isNotEmpty) {
      final v = lerNumero(_km.text);
      if (v == null || v < 0 || v > 100) {
        setState(() => _erroKm = 'Exemplo: 3,2');
        return;
      }
      km = v;
    }
    setState(() => _salvando = true);
    final n = await widget.armazem.concluir(
      treino: widget.treino,
      feitos: widget.feitos,
      minutos: widget.minutos,
      esforco: _esforco,
      dores: _dores.toList(),
      cargas: widget.cargas,
      percurso: Percurso(
          km: km,
          parciais: widget.percurso?.parciais ?? const [],
          pontos: widget.percurso?.pontos ?? ''),
    );
    await widget.armazem.limparAndamento();
    if (!mounted) return;
    setState(() => _res = n);
  }

  Future<void> _sairSemSalvar() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Sair sem salvar?'),
        content: const Text('Este treino não vai contar no histórico.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(c).pop(true),
              child: const Text('Sair')),
          FilledButton(
              onPressed: () => Navigator.of(c).pop(false),
              child: const Text('Ficar')),
        ],
      ),
    );
    if (ok != true) return;
    await widget.armazem.limparAndamento();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return PopScope(
      canPop: _res != null,
      onPopInvokedWithResult: (saiu, _) {
        if (!saiu && !_salvando) _sairSemSalvar();
      },
      child: Scaffold(
        body: SafeArea(
          child: Stack(
            children: [
              ListView(
                key: ValueKey(_res == null),
                padding: const EdgeInsets.all(24),
                children: _res == null ? _perguntas(t) : _resultado(t, _res!),
              ),
              if (_res?.subiu ?? false) const Positioned.fill(child: Confete()),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _perguntas(TextTheme t) => [
        Text('Como foi?', style: t.headlineMedium),
        const SizedBox(height: 4),
        Text('${widget.treino.titulo}, ${widget.minutos} min',
            style: t.bodyLarge),
        const TituloSecao('Esforço'),
        Text('$_esforco de 10. ${nomeEsforco(_esforco)}', style: t.titleMedium),
        Slider(
          value: _esforco.toDouble(),
          min: 1,
          max: 10,
          divisions: 9,
          label: '$_esforco',
          onChanged: (v) => setState(() => _esforco = v.round()),
        ),
        if (_temKm) ...[
          const TituloSecao('Distância'),
          TextField(
            controller: _km,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
                labelText: 'Quilômetros, se souber',
                suffixText: 'km',
                errorText: _erroKm,
                border: const OutlineInputBorder()),
          ),
        ],
        if ((widget.percurso?.pontos ?? '').contains(';')) ...[
          const SizedBox(height: 16),
          Trajeto(widget.percurso!.pontos),
        ],
        const TituloSecao('Sentiu dor em alguma articulação?'),
        Escolhas<String>(
          opcoes: nomesRegiao,
          marcados: _dores,
          aoMudar: (v, m) =>
              setState(() => m ? _dores.add(v) : _dores.remove(v)),
        ),
        const SizedBox(height: 8),
        Text(
            'Músculo cansado não conta. Se teve dor no peito, desmaio ou falta '
            'de ar que não passa, procure atendimento agora: SAMU 192.',
            style: t.bodyMedium),
        const SizedBox(height: 28),
        FilledButton(
          onPressed: _salvando ? null : _salvar,
          child: const Text('Salvar treino'),
        ),
      ];

  List<Widget> _resultado(TextTheme t, Resultado r) {
    final cores = Theme.of(context).colorScheme;
    final dia = DateTime.now();
    final m = widget.armazem.motor;
    final feitos = m.feitosEm(dia);
    final proximo = m.tiposDoDia(dia).where((x) => !feitos.contains(x));
    return [
      const SizedBox(height: 190, child: Center(child: Boneco('polichinelo'))),
      const SizedBox(height: 12),
      Text(r.subiu ? 'Nível ${r.nivelDepois}!' : 'Treino concluído',
          textAlign: TextAlign.center, style: t.headlineMedium),
      Text('+${r.pontos} pontos',
          textAlign: TextAlign.center,
          style: t.headlineSmall?.copyWith(color: cores.primary)),
      if (r.bonus > 0)
        Text('+${r.bonus} de bônus: semana completa!',
            textAlign: TextAlign.center, style: t.titleMedium),
      const SizedBox(height: 20),
      CartaoNivel(motor: m),
      for (final p in r.premios)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: cores.primaryContainer,
                borderRadius: BorderRadius.circular(28)),
            child: Row(
              children: [
                AmostraPremio(p, fundo: cores.primaryContainer),
                const SizedBox(width: 14),
                Expanded(
                    child: Text('Você ganhou: ${p.nome}',
                        style: t.titleMedium
                            ?.copyWith(color: cores.onPrimaryContainer))),
                TextButton(
                    style: TextButton.styleFrom(
                        foregroundColor: cores.onPrimaryContainer),
                    onPressed: () => _usar(p),
                    child: const Text('Usar')),
              ],
            ),
          ),
        ),
      const SizedBox(height: 12),
      for (final x in r.recordes)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.star_rounded, color: cores.primary),
          title: Text('Novo recorde! $x', style: t.titleMedium),
        ),
      for (final c in r.conquistas)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.emoji_events, color: cores.primary),
          title: Text('Conquista: $c', style: t.bodyLarge),
        ),
      for (final n in r.novidades)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.trending_up),
          title: Text(n, style: t.bodyLarge),
        ),
      const SizedBox(height: 20),
      FilledButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(proximo.isEmpty
            ? 'Voltar ao início'
            : 'Ver o próximo treino de hoje'),
      ),
    ];
  }

  void _usar(Premio p) {
    final perfil = widget.armazem.perfil!;
    p.ehCor ? perfil.tema = p.id : perfil.item = p.id;
    widget.armazem.salvar();
  }
}
