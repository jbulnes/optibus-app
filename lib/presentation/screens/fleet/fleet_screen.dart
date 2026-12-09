import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:satelite_peru_mibus/app_theme.dart';
import 'package:satelite_peru_mibus/core/utils/date_formatters.dart';
import 'package:satelite_peru_mibus/data/services/auth_service.dart';
import 'package:satelite_peru_mibus/data/services/fleet_service.dart';
import 'package:satelite_peru_mibus/data/services/telemetry_ws_service.dart';
import 'package:satelite_peru_mibus/domain/models/vehicle.dart';

/// Pantalla principal con el listado de la flota en tiempo real alimentado por REST + WebSocket.
class FleetScreen extends StatefulWidget {
  const FleetScreen({super.key});

  @override
  State<FleetScreen> createState() => _FleetScreenState();
}

class _FleetScreenState extends State<FleetScreen> with WidgetsBindingObserver {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  String _searchQuery = '';
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrapFleet());
  }

  Future<void> _bootstrapFleet() async {
    if (_initialized || !mounted) return;
    _initialized = true;

    final authService = Provider.of<AuthService>(context, listen: false);
    final fleetService = Provider.of<FleetService>(context, listen: false);
    final wsService = Provider.of<TelemetryWsService>(context, listen: false);
    final activeCompanyId = authService.activeCompanyId;

    fleetService.attachWebSocket(wsService);
    await fleetService.loadFleet(companyId: activeCompanyId);
    await wsService.connect(companyId: activeCompanyId);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    final authService = Provider.of<AuthService>(context, listen: false);
    final fleetService = Provider.of<FleetService>(context, listen: false);
    final wsService = Provider.of<TelemetryWsService>(context, listen: false);
    final activeCompanyId = authService.activeCompanyId;

    // Al volver de segundo plano, reconectar WebSocket y refrescar snapshot
    if (state == AppLifecycleState.resumed) {
      if (!wsService.isConnected) {
        wsService.connect(companyId: activeCompanyId);
      }
      fleetService.loadFleet(companyId: activeCompanyId);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    setState(() => _searchQuery = query.trim().toLowerCase());
  }

  void _clearSearch() {
    _searchController.clear();
    _onSearchChanged('');
  }

  List<Vehicle> _filterVehicles(List<Vehicle> vehicles) {
    if (_searchQuery.isEmpty) return vehicles;
    final normalizedQuery = _searchQuery.replaceAll('-', '');
    return vehicles.where((vehicle) {
      final plate = vehicle.licensePlate.replaceAll('-', '').toLowerCase();
      final code = vehicle.internalCode.toLowerCase();
      return plate.contains(normalizedQuery) || code.contains(normalizedQuery);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isLightMode = MediaQuery.of(context).platformBrightness == Brightness.light;
    final wsConnected = context.watch<TelemetryWsService>().isConnected;
    final authService = context.watch<AuthService>();
    final activeCompanyId = authService.activeCompanyId;

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: const Color(0xFF4737FF),
        foregroundColor: Colors.white,
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Vehículos'),
            if (authService.isSuperAdmin && authService.activeCompanyName.isNotEmpty)
              Text(
                authService.activeCompanyName,
                style: const TextStyle(fontSize: 11, color: Colors.white70),
              ),
          ],
        ),
        actions: [
          if (authService.isSuperAdmin)
            IconButton(
              tooltip: 'Cambiar empresa',
              icon: const Icon(Icons.business),
              onPressed: () => context.go('/superadmin-companies'),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Tooltip(
              message: wsConnected ? 'Tiempo real conectado' : 'Reconectando WebSocket...',
              child: Icon(
                Icons.circle,
                size: 12,
                color: wsConnected ? Colors.greenAccent : Colors.orangeAccent,
              ),
            ),
          ),
        ],
      ),
      backgroundColor: isLightMode ? AppTheme.white : const Color(0xFF18191A),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: isLightMode ? Colors.grey[200] : const Color(0xFF3A3B3C),
                borderRadius: BorderRadius.circular(50),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                style: TextStyle(color: isLightMode ? Colors.black : Colors.white),
                decoration: InputDecoration(
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  prefixIcon: _searchQuery.isEmpty
                      ? Icon(
                          Icons.search,
                          color: isLightMode ? Colors.grey : const Color(0xFFAEB1B6),
                        )
                      : null,
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: _clearSearch,
                          color: isLightMode ? Colors.grey : const Color(0xFFAEB1B6),
                        )
                      : null,
                  border: InputBorder.none,
                  hintStyle: TextStyle(
                    fontSize: 14,
                    color: isLightMode ? Colors.grey : const Color(0xFFAEB1B6),
                  ),
                  hintText: 'Buscar placa o padrón',
                ),
              ),
            ),
          ),
          Expanded(
            child: Consumer<FleetService>(
              builder: (context, fleetService, _) {
                if (fleetService.isLoading && fleetService.vehicles.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }

                final filtered = _filterVehicles(fleetService.vehicles);
                if (filtered.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: () => fleetService.loadFleet(companyId: activeCompanyId),
                    child: ListView(
                      children: const [
                        SizedBox(height: 120),
                        Center(child: Text('No se encontraron vehículos disponibles')),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () => fleetService.loadFleet(companyId: activeCompanyId),
                  child: ListView.builder(
                    controller: _scrollController,
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final vehicle = filtered[index];
                      return _VehicleCard(
                        vehicle: vehicle,
                        isLightMode: isLightMode,
                        onOpenMap: () {
                          fleetService.selectVehicle(vehicle);
                          fleetService.refreshSelectedVehicle(companyId: activeCompanyId);
                          context.push('/vehicle-map', extra: vehicle.id);
                        },
                        onOpenHistory: () {
                          context.push(
                            '/vehicle-history',
                            extra: {
                              'vehicleId': vehicle.id,
                              'internalCode': vehicle.internalCode,
                              'licensePlate': vehicle.licensePlate,
                              'latitude': vehicle.latitude,
                              'longitude': vehicle.longitude,
                            },
                          );
                        },
                        onOpenReport: () {
                          context.push(
                            '/vehicle-report',
                            extra: {
                              'vehicleId': vehicle.id,
                              'licensePlate': vehicle.licensePlate,
                              'internalCode': vehicle.internalCode,
                            },
                          );
                        },
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _VehicleCard extends StatelessWidget {
  final Vehicle vehicle;
  final bool isLightMode;
  final VoidCallback onOpenMap;
  final VoidCallback onOpenHistory;
  final VoidCallback onOpenReport;

  const _VehicleCard({
    required this.vehicle,
    required this.isLightMode,
    required this.onOpenMap,
    required this.onOpenHistory,
    required this.onOpenReport,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = isLightMode ? Colors.black87 : Colors.white.withOpacity(0.85);
    final engineTimestamp = vehicle.isEngineOn ? vehicle.engineOnAt : vehicle.engineOffAt;
    final speedDisplay = vehicle.isEngineOn ? vehicle.speedKmh.toStringAsFixed(0) : '0';
    final isMoving = vehicle.isEngineOn && vehicle.speedKmh > 0;
    final directionColor = vehicle.directionLabel == 'TERMINAL'
        ? Colors.amber.shade700
        : vehicle.directionLabel == 'BAJADA'
            ? Colors.redAccent
            : Colors.blueAccent;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(10),
      decoration: ShapeDecoration(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        color: isLightMode ? AppTheme.white : const Color(0xFF242526),
        shadows: [
          BoxShadow(
            color: isLightMode ? Colors.grey.withOpacity(0.35) : Colors.black.withOpacity(0.25),
            spreadRadius: 1,
            blurRadius: 5,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ExpansionTile(
        collapsedIconColor: Colors.purple,
        iconColor: Colors.orange,
        tilePadding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        collapsedShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  vehicle.internalCode.isNotEmpty ? 'PD${vehicle.internalCode}' : '',
                  style: TextStyle(fontWeight: FontWeight.bold, color: textColor),
                ),
                const Spacer(),
                if (vehicle.sosAlert)
                  Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'SOS',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                Text(
                  vehicle.licensePlate.isNotEmpty ? vehicle.licensePlate : 'Sin placa',
                  style: TextStyle(fontWeight: FontWeight.bold, color: textColor),
                ),
                const Spacer(),
                Row(
                  children: [
                    Icon(
                      Icons.power_settings_new,
                      size: 18,
                      color: vehicle.isEngineOn ? Colors.green[400] : Colors.red,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      formatElapsedTimestamp(engineTimestamp ?? vehicle.lastEventTime),
                      style: TextStyle(fontSize: 13, color: textColor),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Column(
                  children: [
                    Image.asset('assets/app/busList.png', width: 38, height: 38),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        color: isMoving ? Colors.green : Colors.red,
                      ),
                      child: Text(
                        '$speedDisplay km/h',
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                _MileageColumn(
                  label: 'Hoy',
                  value: '${vehicle.dailyMileageKm.toStringAsFixed(1)} km',
                  color: textColor,
                ),
                const Spacer(),
                _MileageColumn(
                  label: 'Ayer',
                  value: '${vehicle.yesterdayMileageKm.toStringAsFixed(1)} km',
                  color: textColor,
                ),
                const Spacer(),
                _MileageColumn(
                  label: 'Sem',
                  value: '${vehicle.weeklyMileageKm.toStringAsFixed(1)} km',
                  color: textColor,
                ),
                const Spacer(),
                _MileageColumn(
                  label: 'Mes',
                  value: '${vehicle.monthlyMileageKm.toStringAsFixed(0)} km',
                  color: textColor,
                ),
              ],
            ),
            if (vehicle.brandModelColorLabel.isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    Icons.directions_bus_outlined,
                    size: 14,
                    color: textColor.withOpacity(0.75),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      vehicle.brandModelColorLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: textColor.withOpacity(0.78),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Text('Sentido: ', style: TextStyle(fontWeight: FontWeight.bold, color: textColor)),
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(color: directionColor, shape: BoxShape.circle),
                  child: Icon(
                    vehicle.directionLabel == 'TERMINAL'
                        ? Icons.flag
                        : vehicle.directionLabel == 'BAJADA'
                            ? Icons.arrow_downward
                            : Icons.arrow_upward,
                    size: 13,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  vehicle.directionLabel,
                  style: TextStyle(fontSize: 13, color: directionColor, fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.map_rounded, size: 15, color: textColor),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    vehicle.address.isNotEmpty ? vehicle.address : 'Dirección no disponible',
                    style: TextStyle(fontSize: 13, color: textColor),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ),
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _ActionChipButton(
                  icon: Icons.location_pin,
                  label: 'Ver en mapa',
                  isLightMode: isLightMode,
                  onPressed: onOpenMap,
                ),
                _ActionChipButton(
                  icon: Icons.history,
                  label: 'Historial',
                  isLightMode: isLightMode,
                  onPressed: onOpenHistory,
                ),
                _ActionChipButton(
                  icon: Icons.analytics_outlined,
                  label: 'Reporte',
                  isLightMode: isLightMode,
                  onPressed: onOpenReport,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MileageColumn extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MileageColumn({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: color)),
        Text(value, style: TextStyle(fontSize: 13, color: color)),
      ],
    );
  }
}

class _ActionChipButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isLightMode;
  final VoidCallback onPressed;

  const _ActionChipButton({
    required this.icon,
    required this.label,
    required this.isLightMode,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            iconColor: Colors.orange,
            backgroundColor: isLightMode ? null : Colors.white.withOpacity(0.12),
          ),
          child: Icon(icon),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: isLightMode ? Colors.black87 : Colors.white70,
          ),
        ),
      ],
    );
  }
}
