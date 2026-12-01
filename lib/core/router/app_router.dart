import 'package:go_router/go_router.dart';
import 'package:satelite_peru_mibus/presentation/screens/auth/loading_screen.dart';
import 'package:satelite_peru_mibus/presentation/screens/auth/login_screen.dart';
import 'package:satelite_peru_mibus/presentation/screens/history/vehicle_history_screen.dart';
import 'package:satelite_peru_mibus/presentation/screens/home/navigation_home_screen.dart';
import 'package:satelite_peru_mibus/presentation/screens/map/vehicle_map_screen.dart';
import 'package:satelite_peru_mibus/presentation/screens/reports/vehicle_report_screen.dart';
import 'package:satelite_peru_mibus/presentation/screens/superadmin/superadmin_companies_screen.dart';

/// Enrutador principal de OptiBus Mobile con rutas estandarizadas en inglés.
final GoRouter appRouter = GoRouter(
  initialLocation: '/loading',
  routes: [
    GoRoute(
      path: '/loading',
      name: LoadingScreen.routeName,
      builder: (_, __) => const LoadingScreen(),
    ),
    GoRoute(
      path: '/login',
      name: LoginScreen.routeName,
      builder: (_, __) => const LoginScreen(),
    ),
    GoRoute(
      path: '/superadmin-companies',
      name: SuperadminCompaniesScreen.routeName,
      builder: (_, __) => const SuperadminCompaniesScreen(),
    ),
    GoRoute(
      path: '/home',
      name: NavigationHomeScreen.nameScreen,
      builder: (_, __) => NavigationHomeScreen(),
    ),
    GoRoute(
      path: '/vehicle-map',
      builder: (_, __) => const VehicleMapScreen(),
    ),
    GoRoute(
      path: '/vehicle-history',
      builder: (_, __) => const VehicleHistoryScreen(),
    ),
    GoRoute(
      path: '/vehicle-report',
      builder: (_, __) => const VehicleReportScreen(),
    ),
  ],
);
