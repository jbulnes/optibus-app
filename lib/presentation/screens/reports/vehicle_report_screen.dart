import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:satelite_peru_mibus/app_theme.dart';
import 'package:satelite_peru_mibus/domain/models/mileage_lap_report.dart';
import 'package:satelite_peru_mibus/presentation/components/app_bar/CustomAppBar.dart';
import 'package:satelite_peru_mibus/presentation/screens/reports/report_period_view.dart';

/// Pantalla contenedora de reportes por Día, Semana y Mes para un vehículo.
class VehicleReportScreen extends StatefulWidget {
  const VehicleReportScreen({super.key});

  @override
  State<VehicleReportScreen> createState() => _VehicleReportScreenState();
}

class _VehicleReportScreenState extends State<VehicleReportScreen> {
  int _selectedTabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final extra = (GoRouterState.of(context).extra as Map<String, dynamic>?) ?? {};
    final vehicleId = (extra['vehicleId'] as int?) ?? 0;
    final licensePlate = (extra['licensePlate'] as String?) ?? '';
    final internalCode = (extra['internalCode'] as String?) ?? '';
    final vehicleLabel = [internalCode.trim(), licensePlate.trim()]
        .where((s) => s.isNotEmpty)
        .join(' / ');
    final isLightMode = MediaQuery.of(context).platformBrightness == Brightness.light;

    final tabs = [
      ReportPeriodView(
        vehicleId: vehicleId,
        licensePlate: licensePlate,
        internalCode: internalCode,
        periodType: ReportPeriodType.day,
      ),
      ReportPeriodView(
        vehicleId: vehicleId,
        licensePlate: licensePlate,
        internalCode: internalCode,
        periodType: ReportPeriodType.week,
      ),
      ReportPeriodView(
        vehicleId: vehicleId,
        licensePlate: licensePlate,
        internalCode: internalCode,
        periodType: ReportPeriodType.month,
      ),
    ];

    return Scaffold(
      appBar: CustomAppBar(title: 'Reporte $vehicleLabel'),
      backgroundColor: isLightMode ? AppTheme.white : const Color(0xFF18191A),
      body: IndexedStack(index: _selectedTabIndex, children: tabs),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedTabIndex,
        selectedItemColor: const Color(0xFF6456FF),
        onTap: (index) => setState(() => _selectedTabIndex = index),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.today), label: 'Día'),
          BottomNavigationBarItem(icon: Icon(Icons.date_range), label: 'Semanal'),
          BottomNavigationBarItem(icon: Icon(Icons.calendar_month), label: 'Mensual'),
        ],
      ),
    );
  }
}
