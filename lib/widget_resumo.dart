import 'financas.dart';
import 'modelos.dart';

/// Dinheiro do widget de resumo, já escrito. Os números só saem do app se a
/// pessoa pediu e nada no app os esconde.
Map<String, String> dinheiroWidget(
    Perfil p, DadosFinanceiros f, DateTime hoje) {
  final dia = chaveDia(hoje);
  if (f.contas.isEmpty) return {'dia': dia, 'estado': 'vazio'};
  final x = Caixa(f, hoje);
  final nomeFim = 'Fim de ${nomesMes[x.mesAtual % 12].toLowerCase()}';
  if (!p.widgetValores || p.trava || f.ocultar) {
    return {'dia': dia, 'estado': 'oculto', 'nomeFim': nomeFim};
  }
  return {
    'dia': dia,
    'estado': 'valores',
    'saldo': reais(x.saldoAtual),
    'nomeFim': nomeFim,
    'fim': reais(x.visao(x.mesAtual, x.mesAtual).single.fim),
  };
}
