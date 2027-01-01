import 'financas.dart';
import 'modelos.dart';

/// Um aviso pronto: junta todos os cartões do mesmo dia.
class AvisoFatura {
  final String titulo;
  final String texto;
  const AvisoFatura(this.titulo, this.texto);

  Map<String, dynamic> toJson() => {'t': titulo, 'x': texto};
}

/// Avisos dos próximos [dias] dias, por "aaaa-mm-dd", contando hoje.
/// Com [valores] falso, não mostra quanto é.
Map<String, AvisoFatura> avisosFatura(DadosFinanceiros f, DateTime hoje,
    {int dias = 35, bool valores = true}) {
  final x = Caixa(f, hoje);
  final de = chaveDia(hoje);
  final ate = chaveDia(maisDias(hoje, dias));
  final porDia = <String, List<(String, String)>>{};
  void junta(DateTime dia, String titulo, String texto) {
    final k = chaveDia(dia);
    if (k.compareTo(de) < 0 || k.compareTo(ate) > 0) return;
    porDia
        .putIfAbsent(k, () => [])
        .add((titulo, valores ? texto : 'Toque para ver.'));
  }

  for (final c in f.cartoes) {
    final fim = mesDe(maisDias(hoje, dias)) + 2;
    for (var m = mesDe(hoje) - 1; m <= fim; m++) {
      final falta = x.abertoFatura(c, m);
      if (falta == 0) continue;
      final fecha = c.fechaEm(m);
      final vence = c.venceEm(m);
      final v = reais(falta);
      junta(maisDias(fecha, -1), '${c.nome} fecha amanhã', 'Com $v até agora.');
      final antes = maisDias(vence, -3);
      // Fecha quase no vencimento: o valor ainda nem está pronto.
      if (!antes.isBefore(fecha)) {
        junta(antes, '${c.nome} vence em 3 dias', 'Faltam $v.');
      }
      junta(vence, '${c.nome} vence hoje', 'Faltam $v.');
      junta(maisDias(vence, 1), '${c.nome} venceu ontem',
          'Ainda faltam $v. Já pagou? Marque no app.');
    }
  }
  return porDia.map((k, l) => MapEntry(
      k,
      l.length == 1
          ? AvisoFatura(l.first.$1, l.first.$2)
          : AvisoFatura(
              '${l.length} avisos de cartão',
              valores
                  ? l.map((e) => '${e.$1}. ${e.$2}').join('\n')
                  : '${l.map((e) => e.$1).join('. ')}.')));
}
