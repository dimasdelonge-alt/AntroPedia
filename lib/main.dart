import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'core/who_growth_data.dart';
import 'data/antro_repository.dart';
import 'ui/home_shell.dart';
import 'ui/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);
  await WhoGrowthData.instance.ensureLoaded();

  final repo = AntroRepository();
  await repo.init();

  runApp(
    ChangeNotifierProvider.value(
      value: repo,
      child: const AntroPediaApp(),
    ),
  );
}

class AntroPediaApp extends StatelessWidget {
  const AntroPediaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF0F766E),
      secondary: const Color(0xFF4F46E5),
    );

    return MaterialApp(
      title: 'AntroPedia — Status Gizi & Antropometri Pediatrik',
      debugShowCheckedModeBanner: false,
      locale: const Locale('id', 'ID'),
      supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
      ),
      home: Consumer<AntroRepository>(
        builder: (context, repo, _) {
          return repo.isLoggedIn ? const HomeShell() : const LoginScreen();
        },
      ),
    );
  }
}
