import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:satelite_peru_mibus/core/router/app_router.dart';
import 'package:satelite_peru_mibus/data/services/auth_service.dart';
import 'package:satelite_peru_mibus/data/services/company_service.dart';
import 'package:satelite_peru_mibus/data/services/fleet_service.dart';
import 'package:satelite_peru_mibus/data/services/report_service.dart';
import 'package:satelite_peru_mibus/data/services/telemetry_ws_service.dart';

/// Punto de entrada principal de OptiBus Mobile conectado a mi-api-go (REST + WebSocket).
Future<void> main() async {
  final widgetsBinding = WidgetsFlutterBinding.ensureInitialized();

  // Cargar variables de entorno (.env)
  await dotenv.load(fileName: '.env');

  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);
  FlutterNativeSplash.remove();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProvider(create: (_) => CompanyService()),
        ChangeNotifierProvider(create: (_) => TelemetryWsService()),
        ChangeNotifierProvider(create: (_) => FleetService()),
        ChangeNotifierProvider(create: (_) => ReportService()),
      ],
      child: const OptiBusApp(),
    ),
  );
}

class OptiBusApp extends StatelessWidget {
  const OptiBusApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: GoogleFonts.ubuntu().fontFamily,
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSwatch().copyWith(
          secondary: Colors.orange,
          surface: Colors.white,
        ),
      ),
      darkTheme: ThemeData(
        fontFamily: GoogleFonts.ubuntu().fontFamily,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF18191A),
        colorScheme: ColorScheme.fromSwatch(brightness: Brightness.dark).copyWith(
          secondary: Colors.orange,
          surface: const Color(0xFF18191A),
        ),
        textTheme: const TextTheme(
          bodyLarge: TextStyle(color: Colors.white),
          bodyMedium: TextStyle(color: Colors.white70),
          bodySmall: TextStyle(color: Colors.white60),
        ),
      ),
      themeMode: ThemeMode.system,
      builder: (BuildContext context, Widget? child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.0),
          ),
          child: child!,
        );
      },
      localizationsDelegates: const [
        GlobalWidgetsLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('es', 'ES'),
      ],
      routerConfig: appRouter,
    );
  }
}
