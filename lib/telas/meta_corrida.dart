import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../armazem.dart';
import '../corrida.dart';
import '../modelos.dart';
import '../motor.dart';
import '../widgets/comuns.dart';
import '../widgets/grafico.dart';
import '../widgets/trajeto.dart';

/// 4.25 -> "4,25 km"
String _km(double v) => '${v.toStringAsFixed(2).replaceAll('.', ',')} km';

/// Meta de distância: onde está, quanto falta e o caminho até lá.
class TelaMetaCorrida extends StatelessWidget {
  final Armazem armazem;
  const TelaMetaCorrida({super.key, required this.armazem});

  void _definir(double km) {
    armazem.perfil!.metaKm = km;
    armazem.salvar();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Meta de corrida')),
        body: SafeArea(
          child: ListenableBuilder(
              listenable: armazem, builder: (c, _) => _corpo(c)),
        ),
      );

  Widget _corpo(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = armazem.perfil!;
    final m = armazem.motor;
    final hoje = DateTime.now();
    final meta = p.metaKm;
    final pronta = const [3.0, 5.0, 10.0].contains(meta);
    final corridas = m.corridas;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        Text('Quantos quilômetros quer correr sem parar?',
            style: t.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final v in const [3.0, 5.0, 10.0])
              ChoiceChip(
                  label: Text('${v.round()} km'),
                  selected: meta == v,
                  onSelected: (_) => _definir(v)),
            ChoiceChip(
                label: Text(meta > 0 && !pronta ? '${numero(meta)} km' : 'Outra'),
                selected: meta > 0 && !pronta,
                onSelected: (_) async {
                  final v = await showDialog<double>(
                      context: context,
                      builder: (_) => _DialogoKm(atual: meta));
                  if (v != null) _definir(v);
                }),
            if (meta > 0)
              ActionChip(
                  label: const Text('Tirar meta'),
                  onPressed: () => _definir(0)),
          ],
        ),
        const SizedBox(height: 16),
        if (meta > 0) ..._caminho(context, m, hoje, meta),
        if (corridas.length >= 2) ...[
          const TituloSecao('Distância de cada corrida'),
          Grafico(
            key: ValueKey(corridas.length),
            barras: true,
            pontos: [
              for (final s in corridas.skip(math.max(0, corridas.length - 12)))
                Ponto(diaCurto(s.dia), s.km),
            ],
            escrever: _km,
          ),
        ],
        const TituloSecao('Voz na corrida'),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Avisar a cada quilômetro'),
          subtitle: const Text('Com GPS, diz o tempo do quilômetro e se foi '
              'mais rápido ou mais lento que o anterior.'),
          value: p.avisoKm,
          onChanged: (v) {
            p.avisoKm = v;
            armazem.salvar();
          },
        ),
      ],
    );
  }

  List<Widget> _caminho(
      BuildContext context, Motor m, DateTime hoje, double meta) {
    final t = Theme.of(context).textTheme;
    final cores = Theme.of(context).colorScheme;
    final maior = m.maiorCorrida;
    final fez = maior != null && maior.km >= meta;
    if (m.modoLeve) {
      return [
        Text(
            'Você marcou um sinal de alerta de saúde, então os treinos são só '
            'de caminhada. O caminho até ${numero(meta)} km aparece depois da '
            'liberação de um médico.',
            style: t.bodyLarge),
      ];
    }
    final atual = m.kmHoje(hoje);
    final l = m.previsao(hoje, meta);
    final medido = m.ritmoMedido(hoje);
    final vezes = m.p.vezesNaSemana(TipoTreino.corrida);
    final restr = m.restricoes(hoje).contains('impacto');
    return [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
            color: cores.primaryContainer,
            borderRadius: BorderRadius.circular(28)),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: cores.onPrimaryContainer, fontSize: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  l.isEmpty
                      ? 'Você já tem fôlego para ${numero(meta)} km'
                      : 'Faltam cerca de ${l.length} '
                          '${l.length == 1 ? 'semana' : 'semanas'}',
                  style: t.headlineSmall
                      ?.copyWith(color: cores.onPrimaryContainer)),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                    minHeight: 12,
                    value: (atual / meta).clamp(0.0, 1.0),
                    color: cores.onPrimaryContainer,
                    backgroundColor: cores.onPrimaryContainer.withAlpha(45)),
              ),
              const SizedBox(height: 8),
              Text('Hoje você corre perto de ${_km(atual)} sem parar.'),
              if (maior != null)
                Text(fez
                    ? 'Meta registrada: ${_km(maior.km)} em '
                        '${diaFalado(maior.dia).toLowerCase()}.'
                    : 'Maior distância registrada: ${_km(maior.km)}, somando '
                        'a caminhada.'),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      if (vezes < 2)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
              'Seu plano tem ${vezes == 0 ? 'nenhuma corrida' : 'só 1 corrida'} '
              'por semana. Para evoluir assim, ponha pelo menos 2 em '
              'Configurações, Plano da semana.',
              style: t.titleMedium),
        ),
      Text(
          'É uma estimativa. Usa o fôlego dos seus treinos e '
          '${medido == null ? 'um ritmo de ${ritmo(ritmoPadrao)} min por km, até você correr com GPS' : 'seu ritmo no GPS, ${ritmo(medido)} min por km'}. '
          'Sobe aos poucos e alivia a cada 4 semanas'
          '${restr ? '. Por causa da região a poupar, vai na metade da velocidade' : ''}. '
          'Dor não é meta: se doer, pare.',
          style: t.bodyMedium),
      if (l.isNotEmpty) ...[
        const TituloSecao('Semana a semana'),
        Text('A corrida mais longa de cada semana.', style: t.bodyMedium),
        const SizedBox(height: 8),
        for (final s in l.take(16))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                SizedBox(
                    width: 104,
                    child: Text('Semana ${s.numero}'
                        '${s.leve ? '\nmais leve' : ''}')),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: LinearProgressIndicator(
                        minHeight: 10,
                        color: s.leve ? cores.tertiary : null,
                        value: (s.km / meta).clamp(0.0, 1.0)),
                  ),
                ),
                SizedBox(
                    width: 76,
                    child: Text(_km(s.km),
                        textAlign: TextAlign.end, style: t.titleSmall)),
              ],
            ),
          ),
        if (l.length > 16)
          Text('E mais ${l.length - 16} semanas até ${numero(meta)} km. Uma '
              'meta menor primeiro anima mais.'),
      ],
    ];
  }
}

class _DialogoKm extends StatefulWidget {
  final double atual;
  const _DialogoKm({required this.atual});

  @override
  State<_DialogoKm> createState() => _DialogoKmState();
}

class _DialogoKmState extends State<_DialogoKm> {
  late final _c = TextEditingController(
      text: widget.atual > 0 ? numero(widget.atual) : '');
  String? _erro;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _ok() {
    final v = lerNumero(_c.text);
    if (v == null || v < 1 || v > 42.2) {
      setState(() => _erro = 'De 1 a 42 km.');
      return;
    }
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Sua meta'),
        content: TextField(
            controller: _c,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onSubmitted: (_) => _ok(),
            decoration: InputDecoration(suffixText: 'km', errorText: _erro)),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar')),
          FilledButton(onPressed: _ok, child: const Text('Salvar')),
        ],
      );
}

/// Uma corrida feita: percurso, números e cada quilômetro.
class TelaCorrida extends StatelessWidget {
  final Sessao sessao;
  const TelaCorrida({super.key, required this.sessao});

  @override
  Widget build(BuildContext context) {
    final s = sessao;
    final t = Theme.of(context).textTheme;
    final parc = s.parciais;
    final rapido = parc.isEmpty ? 0 : parc.reduce(math.min);
    final pts = lerPontos(s.pontosGps);
    final porRitmo = parc.toSet().length > 1 &&
        marcasKm(pts).length == parc.length;
    Widget n(String valor, String nome) => Expanded(
          child: Column(
            children: [
              FittedBox(
                child: Text(valor,
                    style: t.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w900)),
              ),
              Text(nome, textAlign: TextAlign.center),
            ],
          ),
        );
    return Scaffold(
      appBar: AppBar(title: Text('${s.titulo}, ${diaCurto(s.dia)}')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            if (pts.length >= 2) ...[
              Trajeto(s.pontosGps, parciais: parc, altura: 340),
              const SizedBox(height: 10),
              LegendaTrajeto(porRitmo: porRitmo),
              const SizedBox(height: 16),
            ] else ...[
              Text('Sem percurso: esta corrida foi feita sem GPS.',
                  style: t.bodyLarge),
              const SizedBox(height: 16),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                n(s.km.toStringAsFixed(2).replaceAll('.', ','), 'km'),
                n('${s.minutos}', 'minutos'),
                n(s.km > 0 ? ritmo(s.minutos * 60 / s.km) : '-', 'min por km'),
              ],
            ),
            const SizedBox(height: 8),
            const Text('O ritmo médio inclui o aquecimento e as caminhadas.'),
            if (parc.isNotEmpty) ...[
              const TituloSecao('Cada quilômetro'),
              const Text('Barra maior, quilômetro mais rápido.'),
              const SizedBox(height: 12),
              for (final (i, x) in parc.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      SizedBox(width: 60, child: Text('${i + 1}º km')),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(5),
                          child: LinearProgressIndicator(
                              minHeight: 12, value: x == 0 ? 0 : rapido / x),
                        ),
                      ),
                      SizedBox(
                          width: 64,
                          child: Text(ritmo(x),
                              textAlign: TextAlign.end,
                              style: t.titleMedium)),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
