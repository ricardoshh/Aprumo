import 'package:flutter/material.dart';

import 'modelos.dart';

/// Uma parte da tela Hoje.
class BlocoHoje {
  final String id;
  final String nome;
  final String texto;
  final IconData icone;

  /// Aparece para quem nunca mexeu.
  final bool padrao;
  const BlocoHoje(this.id, this.nome, this.texto, this.icone,
      {this.padrao = true});
}

/// Na ordem padrão.
const blocosHoje = [
  BlocoHoje('semana', 'Semana', 'Os treinos de cada dia', Icons.view_week_outlined),
  BlocoHoje('resumo', 'Resumo da semana', 'Só no domingo e na segunda',
      Icons.insights),
  BlocoHoje('treino', 'Treino', 'O que fazer hoje', Icons.fitness_center),
  BlocoHoje('estudos', 'Estudos', 'Para quem tem matérias cadastradas',
      Icons.school_outlined),
  BlocoHoje('contas', 'Contas a pagar', 'O que vence em até 3 dias',
      Icons.receipt_long_outlined),
  BlocoHoje('tarefas', 'Tarefas', 'As de hoje e as atrasadas',
      Icons.checklist_outlined),
  BlocoHoje('lembretes', 'Peso e teste', 'Quando é hora de registrar',
      Icons.monitor_weight_outlined),
  BlocoHoje('sono', 'Sono', 'Como foi a noite', Icons.bedtime_outlined),
  BlocoHoje('agua', 'Água', 'Quanto bebeu e quanto falta',
      Icons.water_drop_outlined),
  BlocoHoje('direcao', 'Sua direção', 'Conselhos do app',
      Icons.explore_outlined),
  BlocoHoje('feito', 'Feito hoje', 'Treinos e tarefas concluídos',
      Icons.check_circle_outline),
  BlocoHoje('extra', 'Treino extra', 'Fazer um a mais', Icons.add_task),
  BlocoHoje('saldo', 'Saldo do mês', 'Quanto deve sobrar no fim',
      Icons.account_balance_wallet_outlined,
      padrao: false),
  BlocoHoje('objetivo', 'Objetivo mais perto', 'O que falta guardar',
      Icons.flag_outlined,
      padrao: false),
];

BlocoHoje? blocoHoje(String id) {
  for (final b in blocosHoje) {
    if (b.id == id) return b;
  }
  return null;
}

/// A ordem salva com o que faltar no lugar padrão. Mantém os blocos que esta
/// versão não conhece, para não perder a posição deles.
List<String> ordemCompleta(List<String> salva) {
  final out = <String>[
    ...{...salva},
  ];
  for (var i = 0; i < blocosHoje.length; i++) {
    final id = blocosHoje[i].id;
    if (out.contains(id)) continue;
    out.insert(i == 0 ? 0 : out.indexOf(blocosHoje[i - 1].id) + 1, id);
  }
  return out;
}

/// Os blocos que esta versão conhece, na ordem da pessoa.
List<BlocoHoje> blocosNaOrdem(Perfil p) => [
      for (final id in ordemCompleta(p.blocosOrdem))
        if (blocoHoje(id) case final b?) b,
    ];

bool blocoLigado(Perfil p, BlocoHoje b) => p.blocosLigados[b.id] ?? b.padrao;

List<String> blocosAtivos(Perfil p) => [
      for (final b in blocosNaOrdem(p))
        if (blocoLigado(p, b)) b.id,
    ];

/// Leva o bloco da posição [de] para a [para]. Os desconhecidos não saem do
/// lugar.
void moverBloco(Perfil p, int de, int para) {
  final ordem = ordemCompleta(p.blocosOrdem);
  final ids = [for (final b in blocosNaOrdem(p)) b.id];
  ids.insert(para, ids.removeAt(de));
  final fila = ids.iterator;
  p.blocosOrdem = [
    for (final id in ordem)
      if (blocoHoje(id) == null) id else (fila..moveNext()).current,
  ];
}

void blocosPadrao(Perfil p) {
  p.blocosOrdem = [];
  p.blocosLigados = {};
}

/// Espaço acima de um bloco. [antes] é o bloco visível anterior, ou null no
/// topo. Blocos com título já trazem o próprio espaço.
double espacoAntes(String? antes, String id) {
  if (antes == null) return 0;
  return switch (id) {
    'semana' || 'treino' || 'sono' => 16,
    // O cartão de treino já deixa espaço embaixo.
    'estudos' => antes == 'treino' ? 0 : 12,
    'resumo' || 'agua' || 'saldo' || 'objetivo' => 12,
    'feito' => 8,
    'extra' => antes == 'feito' ? 0 : 8,
    _ => 0,
  };
}
