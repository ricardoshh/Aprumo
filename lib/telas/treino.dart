import 'package:flutter/material.dart';

import '../armazem.dart';
import 'corpo.dart';
import 'evolucao.dart';
import 'exercicios.dart';
import 'recordes.dart';

class TelaTreino extends StatelessWidget {
  final Armazem armazem;
  const TelaTreino({super.key, required this.armazem});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 4,
        child: Column(
          children: [
            const TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [
                Tab(text: 'Evolução'),
                Tab(text: 'Recordes'),
                Tab(text: 'Corpo'),
                Tab(text: 'Exercícios'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  TelaEvolucao(armazem: armazem),
                  TelaRecordes(armazem: armazem),
                  TelaCorpo(armazem: armazem),
                  TelaExercicios(armazem: armazem),
                ],
              ),
            ),
          ],
        ),
      );
}
