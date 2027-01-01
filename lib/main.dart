import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'armazem.dart';
import 'recompensas.dart';
import 'nativo.dart';
import 'telas/financas.dart';
import 'telas/gasto_rapido.dart';
import 'telas/habitos.dart';
import 'telas/hoje.dart';
import 'telas/semana.dart';
import 'telas/perfil.dart';
import 'telas/questionario.dart';
import 'telas/tarefas.dart';
import 'telas/trava.dart';
import 'telas/treino.dart';
import 'widgets/boneco.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Nativo.ligado =
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  final armazem = await Armazem.abrir();
  armazem.sincronizar();
  runApp(MeuApp(armazem: armazem));
}

ThemeData criarTema(Brightness b, String cor) {
  final cores = ColorScheme.fromSeed(
      seedColor: coresTema[cor] ?? coresTema['pista']!,
      brightness: b,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity);
  final base = ThemeData(useMaterial3: true, colorScheme: cores);
  final t = base.textTheme;
  return base.copyWith(
    textTheme: t.copyWith(
      headlineMedium: t.headlineMedium
          ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
      headlineSmall: t.headlineSmall
          ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.3),
      titleLarge: t.titleLarge?.copyWith(fontWeight: FontWeight.w700),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 56),
        textStyle:
            t.labelLarge?.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size(64, 56)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: cores.surfaceContainerHighest,
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
    ),
  );
}

class MeuApp extends StatelessWidget {
  final Armazem armazem;
  const MeuApp({super.key, required this.armazem});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: armazem,
      builder: (context, _) {
        final cor = armazem.perfil?.tema ?? 'pista';
        return MaterialApp(
          title: 'Aprumo',
          debugShowCheckedModeBanner: false,
          locale: const Locale('pt', 'BR'),
          supportedLocales: const [Locale('pt', 'BR')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: criarTema(Brightness.light, cor),
          darkTheme: criarTema(Brightness.dark, cor),
          builder: (context, filho) => Vestuario(
              visual: visualDe(armazem.perfil),
              child: Porteiro(
                  armazem: armazem, child: filho ?? const SizedBox())),
          home: armazem.perfil == null
              ? TelaQuestionario(armazem: armazem)
              : Casca(armazem: armazem),
        );
      },
    );
  }
}

/// Navegação principal.
class Casca extends StatefulWidget {
  final Armazem armazem;
  const Casca({super.key, required this.armazem});

  @override
  State<Casca> createState() => _CascaState();
}

class _CascaState extends State<Casca> with WidgetsBindingObserver {
  int _aba = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.armazem.travado.addListener(_atalho);
    WidgetsBinding.instance.addPostFrameCallback((_) => _atalho());
  }

  /// Abre direto onde o atalho ou o widget pediu, depois de desbloquear.
  Future<void> _atalho() async {
    if (widget.armazem.travado.value) return;
    await widget.armazem.receberAgua();
    await _pedirAviso();
    final d = await Nativo.destino();
    if (d == null || !mounted || widget.armazem.emTreino) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    setState(() => _aba = d == 'gasto' || d == 'financas' ? 3 : d == 'tarefa' ? 2 : 0);
    if (d == 'agua' || d == 'semana') {
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => d == 'agua'
              ? TelaAgua(armazem: widget.armazem)
              : TelaSemana(armazem: widget.armazem)));
      return;
    }
    if (d == 'gasto' && widget.armazem.dados.financas.contas.isNotEmpty) {
      gastoRapido(context, widget.armazem);
    } else if (d == 'tarefa') {
      editarTarefa(context, widget.armazem);
    }
  }

  /// O resumo de domingo já vem ligado e precisa da permissão. Pede uma vez.
  Future<void> _pedirAviso() async {
    final p = widget.armazem.perfil;
    if (!Nativo.ligado || p == null || p.pediuAviso) return;
    p.pediuAviso = true;
    await widget.armazem.salvar();
    await Nativo.pedirNotificacao();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.armazem.travado.removeListener(_atalho);
    super.dispose();
  }

  // Ao reabrir no dia seguinte, o treino de hoje precisa mudar.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() {});
      widget.armazem.sincronizar();
      _atalho();
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.armazem;
    final tela = switch (_aba) {
      0 => TelaHoje(armazem: a),
      1 => TelaTreino(armazem: a),
      2 => TelaTarefas(armazem: a),
      3 => TelaFinancas(armazem: a),
      _ => TelaPerfil(armazem: a),
    };
    return Scaffold(
      body: SafeArea(bottom: false, child: tela),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _aba,
        onDestinationSelected: (i) => setState(() => _aba = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.today_outlined),
              selectedIcon: Icon(Icons.today),
              label: 'Hoje'),
          NavigationDestination(
              icon: Icon(Icons.fitness_center_outlined),
              selectedIcon: Icon(Icons.fitness_center),
              label: 'Treino'),
          NavigationDestination(
              icon: Icon(Icons.checklist_outlined),
              selectedIcon: Icon(Icons.checklist),
              label: 'Tarefas'),
          NavigationDestination(
              icon: Icon(Icons.account_balance_wallet_outlined),
              selectedIcon: Icon(Icons.account_balance_wallet),
              label: 'Finanças'),
          NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Perfil'),
        ],
      ),
    );
  }
}
