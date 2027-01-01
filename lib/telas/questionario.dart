import 'package:flutter/material.dart';

import '../armazem.dart';
import '../catalogo.dart';
import '../modelos.dart';
import '../widgets/boneco.dart';
import '../widgets/comuns.dart';

/// Perguntas de triagem, no espírito do PAR-Q.
const perguntasSaude = [
  'Um médico já disse que você tem problema no coração ou pressão alta sem controle',
  'Sente dor no peito em repouso ou ao se esforçar',
  'Já desmaiou ou tem tonturas ao fazer exercício',
  'Um médico já pediu para você evitar exercício',
];

/// Primeira abertura: conhece a pessoa antes de sugerir qualquer treino.
class TelaQuestionario extends StatefulWidget {
  final Armazem armazem;
  const TelaQuestionario({super.key, required this.armazem});

  @override
  State<TelaQuestionario> createState() => _TelaQuestionarioState();
}

class _TelaQuestionarioState extends State<TelaQuestionario> {
  static const _total = 5;
  int _passo = 0;
  String? _erro;
  bool _salvando = false;

  final _nome = TextEditingController();
  final _nasc = TextEditingController();
  final _altura = TextEditingController();
  final _peso = TextEditingController();
  final _saude = <int>{};
  final _restricoes = <String>{};
  final _equipamentos = <String>{'rua'};
  final _plano = <int, Set<TipoTreino>>{
    1: {TipoTreino.calistenia},
    2: {TipoTreino.corrida},
    3: {TipoTreino.recuperacao},
    4: {TipoTreino.calistenia},
    5: {TipoTreino.corrida},
    6: {TipoTreino.calistenia},
    7: {},
  };
  bool _feminino = false;
  int _minutos = 45;
  final _teste = ValoresTeste();

  @override
  void dispose() {
    _nome.dispose();
    _nasc.dispose();
    _altura.dispose();
    _peso.dispose();
    super.dispose();
  }

  double? get _alturaCm {
    final v = lerNumero(_altura.text);
    if (v == null) return null;
    return v < 3 ? v * 100 : v; // aceita 1,80 ou 180
  }

  String? _validar() {
    final hoje = DateTime.now();
    switch (_passo) {
      case 0:
        final nasc = lerData(_nasc.text);
        if (_nome.text.trim().isEmpty) return 'Escreva seu nome.';
        if (nasc == null ||
            nasc.year < hoje.year - 100 ||
            nasc.year > hoje.year - 10) {
          return 'Confira a data. Exemplo: 1/7/2001.';
        }
        return null;
      case 1:
        final a = _alturaCm;
        final p = lerNumero(_peso.text);
        if (a == null || a < 120 || a > 230) {
          return 'Confira a altura. Exemplo: 1,80.';
        }
        if (p == null || p < 30 || p > 300) {
          return 'Confira o peso em quilos. Exemplo: 82,5.';
        }
        return null;
      case 3:
        return _plano.values.every((s) => s.isEmpty)
            ? 'Escolha pelo menos um treino.'
            : null;
      default:
        return null;
    }
  }

  Future<void> _avancar() async {
    final erro = _validar();
    if (erro != null) {
      setState(() => _erro = erro);
      return;
    }
    FocusScope.of(context).unfocus();
    if (_passo < _total - 1) {
      setState(() {
        _erro = null;
        _passo++;
      });
      return;
    }
    setState(() => _salvando = true);
    final hoje = DateTime.now();
    await widget.armazem.criarPerfil(
      Perfil(
        nome: _nome.text.trim(),
        nascimento: chaveDia(lerData(_nasc.text)!),
        alturaCm: _alturaCm!,
        equipamentos: _equipamentos,
        restricoes: _restricoes,
        alertaMedico: _saude.isNotEmpty,
        plano: _plano,
        minutos: _minutos,
        feminino: _feminino,
        criadoEm: chaveDia(hoje),
      ),
      lerNumero(_peso.text)!,
      _teste.avaliacao(hoje),
    );
  }

  void _trocar<T>(Set<T> s, T v, bool marcado) =>
      setState(() => marcado ? s.add(v) : s.remove(v));

  List<Widget> _conteudo(TextTheme t) {
    switch (_passo) {
      case 0:
        return [
          SizedBox(
              height: 190,
              child: Boneco('correr', visual: Visual(feminino: _feminino))),
          const SizedBox(height: 16),
          Text('Vamos montar seu ponto de partida', style: t.headlineMedium),
          const SizedBox(height: 8),
          Text(
              'São 5 etapas. Tudo fica salvo só neste aparelho, e você pode '
              'mudar depois.',
              style: t.bodyLarge),
          const SizedBox(height: 20),
          Text('Seu personagem', style: t.titleMedium),
          const SizedBox(height: 4),
          EscolhaUnica<bool>(
              opcoes: const {false: 'Masculino', true: 'Feminino'},
              valor: _feminino,
              aoMudar: (v) => setState(() => _feminino = v)),
          const SizedBox(height: 20),
          TextField(
            controller: _nome,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
                labelText: 'Seu nome', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _nasc,
            keyboardType: TextInputType.datetime,
            decoration: const InputDecoration(
                labelText: 'Data de nascimento',
                hintText: 'dia/mês/ano',
                border: OutlineInputBorder()),
          ),
        ];
      case 1:
        return [
          Text('Seu corpo hoje', style: t.headlineMedium),
          const SizedBox(height: 8),
          Text('É a primeira marca do seu histórico.', style: t.bodyLarge),
          const SizedBox(height: 24),
          TextField(
            controller: _altura,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
                labelText: 'Altura',
                hintText: '1,80',
                suffixText: 'm',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _peso,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
                labelText: 'Peso',
                hintText: '82,5',
                suffixText: 'kg',
                border: OutlineInputBorder()),
          ),
        ];
      case 2:
        return [
          Text('Sua saúde', style: t.headlineMedium),
          const SizedBox(height: 8),
          Text('Marque só o que for verdade para você.', style: t.bodyLarge),
          const SizedBox(height: 12),
          for (var i = 0; i < perguntasSaude.length; i++)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(perguntasSaude[i]),
              value: _saude.contains(i),
              onChanged: (v) => _trocar(_saude, i, v ?? false),
            ),
          if (_saude.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                  'Converse com um médico antes de treinar pesado. Até lá, só '
                  'vou sugerir caminhadas e exercícios leves.',
                  style: t.bodyLarge?.copyWith(
                      color: Theme.of(context).colorScheme.error)),
            ),
          const TituloSecao('Alguma região dói ou tem lesão?'),
          Escolhas<String>(
            opcoes: nomesRegiao,
            marcados: _restricoes,
            aoMudar: (v, m) => _trocar(_restricoes, v, m),
          ),
        ];
      case 3:
        return [
          Text('Sua rotina', style: t.headlineMedium),
          const TituloSecao('O que você tem para treinar?'),
          Escolhas<String>(
            opcoes: nomesEquipamento,
            marcados: _equipamentos,
            aoMudar: (v, m) => _trocar(_equipamentos, v, m),
          ),
          const SizedBox(height: 8),
          Text('Se não marcar nada, uso só o peso do corpo em casa.',
              style: t.bodyMedium),
          const TituloSecao('O que fazer em cada dia?'),
          Text('Pode marcar mais de um no mesmo dia.', style: t.bodyMedium),
          const SizedBox(height: 12),
          EditorPlano(plano: _plano, aoMudar: () => setState(() {})),
          const TituloSecao('Quanto tempo por treino?'),
          EscolhaMinutos(
              valor: _minutos,
              aoMudar: (m) => setState(() => _minutos = m)),
        ];
      default:
        return [
          Text('O que você aguenta hoje', style: t.headlineMedium),
          const SizedBox(height: 8),
          Text(
              'Responda pelo que você consegue agora, sem chutar para cima. '
              'Não sabe? Deixe em zero: o app corrige depois de cada treino.',
              style: t.bodyLarge),
          const SizedBox(height: 24),
          FormularioTeste(
              valores: _teste, comBarra: _equipamentos.contains('barra')),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            LinearProgressIndicator(value: (_passo + 1) / _total),
            Expanded(
              child: ListView(
                key: ValueKey(_passo),
                padding: const EdgeInsets.all(24),
                children: _conteudo(t),
              ),
            ),
            if (_erro != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(_erro!,
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 16)),
              ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                children: [
                  if (_passo > 0) ...[
                    OutlinedButton(
                      onPressed: () => setState(() {
                        _erro = null;
                        _passo--;
                      }),
                      child: const Text('Voltar'),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: FilledButton(
                      onPressed: _salvando ? null : _avancar,
                      child: Text(
                          _passo == _total - 1 ? 'Criar meu plano' : 'Avançar'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
