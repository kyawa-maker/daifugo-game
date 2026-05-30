import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'engine/game_provider.dart';
import 'screens/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  runApp(const DaifugoApp());
}

class DaifugoApp extends StatelessWidget {
  const DaifugoApp({super.key});

  @override
  Widget build(BuildContext context) {
    final base = ThemeData.dark(useMaterial3: true);
    return ChangeNotifierProvider(
      // init() loads persisted nickname and game history from SharedPreferences
      create: (_) => GameProvider()..init(),
      child: MaterialApp(
        title: '大富豪',
        debugShowCheckedModeBanner: false,
        theme: base.copyWith(
          scaffoldBackgroundColor: const Color(0xFF08080F),
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFFD4AF37),
            brightness: Brightness.dark,
          ).copyWith(
            surface: const Color(0xFF0F0F1C),
          ),
          textTheme: GoogleFonts.cinzelTextTheme(base.textTheme)
              .apply(bodyColor: Colors.white, displayColor: Colors.white),
          inputDecorationTheme: const InputDecorationTheme(
            labelStyle: TextStyle(color: Color(0xFFD4AF37)),
          ),
        ),
        home: const HomeScreen(),
      ),
    );
  }
}
