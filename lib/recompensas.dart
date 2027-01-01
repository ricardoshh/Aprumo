import 'package:flutter/material.dart' show Color;

/// O que cada nível libera. Cor muda o app; item veste o boneco.
class Premio {
  final int nivel;
  final String id;
  final String nome;
  final bool ehCor;
  const Premio(this.nivel, this.id, this.nome, {this.ehCor = false});
}

const premios_ = <Premio>[
  Premio(2, 'faixa', 'Faixa de atleta'),
  Premio(3, 'oceano', 'Cor Oceano', ehCor: true),
  Premio(4, 'bone', 'Boné'),
  Premio(5, 'floresta', 'Cor Floresta', ehCor: true),
  Premio(6, 'violeta', 'Cor Violeta', ehCor: true),
  Premio(7, 'capa', 'Capa de herói'),
  Premio(8, 'aurora', 'Cor Aurora', ehCor: true),
  Premio(10, 'coroa', 'Coroa de lenda'),
];

const titulosNivel = [
  'Iniciante',
  'Em movimento',
  'Constante',
  'Firme',
  'Forte',
  'Resistente',
  'Atleta',
  'Incansável',
  'Elite',
  'Lenda',
];

String tituloDoNivel(int n) =>
    titulosNivel[(n - 1).clamp(0, titulosNivel.length - 1)];

/// Dourado da logo: destaque sobre a cor do tema.
const corDestaque = Color(0xFFFFC145);

const coresTema = <String, Color>{
  'pista': Color(0xFFC2452D),
  'oceano': Color(0xFF00658F),
  'floresta': Color(0xFF2E6B3A),
  'violeta': Color(0xFF6B4BB8),
  'aurora': Color(0xFFB4286E),
};

Premio? proximoPremio(int nivel) {
  for (final p in premios_) {
    if (p.nivel > nivel) return p;
  }
  return null;
}

bool premioLiberado(String id, int nivel) =>
    id.isEmpty ||
    id == 'pista' ||
    premios_.any((p) => p.id == id && p.nivel <= nivel);
