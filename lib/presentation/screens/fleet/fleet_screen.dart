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
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrapFleet());
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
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
    _clockTimer?.cancel();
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
    const primaryAccent = Color(0xFF4737FF);
    final cardBg = isLightMode ? Colors.white : const Color(0xFF242526);
    final borderColor = isLightMode ? const Color(0xFFE5E7EB) : Colors.white12;
    final titleColor = isLightMode ? const Color(0xFF0F172A) : Colors.white;
    final subtitleColor = isLightMode ? const Color(0xFF64748B) : Colors.white60;
    final bodyColor = isLightMode ? const Color(0xFF1E293B) : Colors.white.withOpacity(0.88);
    final dividerColor = isLightMode ? const Color(0xFFE2E8F0) : Colors.white12;
    final mileageBoxBg = isLightMode ? const Color(0xFFF3F4F8) : const Color(0xFF1C1E24);

    final isEngineOn = vehicle.isEngineOn;
    final speedDisplay = vehicle.speedKmh.toStringAsFixed(0);
    final isMoving = vehicle.speedKmh > 0;

    final signalTime = vehicle.latestSignalTime;
    final gpsLive = vehicle.isGpsLive;
    final gpsLabel = signalTime != null
        ? 'GPS · ${formatRelativeGpsTime(signalTime)}'
        : 'GPS · Sin señal';
    final gpsColor = gpsLive
        ? const Color(0xFF16A34A)
        : (signalTime != null ? const Color(0xFFD97706) : const Color(0xFFDC2626));

    final enginePillBg = isEngineOn
        ? (isLightMode ? const Color(0xFFDCFCE7) : const Color(0xFF14532D))
        : (isLightMode ? const Color(0xFFE5E7EB) : const Color(0xFF334155));
    final enginePillFg = isEngineOn
        ? (isLightMode ? const Color(0xFF15803D) : const Color(0xFF86EFAC))
        : (isLightMode ? const Color(0xFF334155) : Colors.white70);

    final bool isTerminal = vehicle.directionLabel == 'TERMINAL';
    final bool isBajada = vehicle.directionLabel == 'BAJADA';
    final String badgeText = vehicle.currentGeofenceName.isNotEmpty
        ? vehicle.currentGeofenceName
        : (isTerminal
            ? 'Terminal'
            : (isBajada
                ? 'Vuelta'
                : (vehicle.directionLabel == 'SUBIDA' ? 'Ida' : 'En Ruta')));

    final Color badgeIconColor = isTerminal
        ? const Color(0xFFD97706)
        : isBajada
            ? const Color(0xFFDC2626)
            : primaryAccent;
    final Color badgeBg = isTerminal
        ? (isLightMode ? const Color(0xFFFEF3C7) : const Color(0xFF451A03))
        : isBajada
            ? (isLightMode ? const Color(0xFFFEE2E2) : const Color(0xFF450A0A))
            : (isLightMode ? const Color(0xFFEEF0FF) : const Color(0xFF1E1B4B));
    final Color badgeFg = isTerminal
        ? (isLightMode ? const Color(0xFF92400E) : const Color(0xFFFCD34D))
        : isBajada
            ? (isLightMode ? const Color(0xFF991B1B) : const Color(0xFFFCA5A5))
            : (isLightMode ? const Color(0xFF3730A3) : const Color(0xFFA5B4FC));

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: 1),
        boxShadow: [
          BoxShadow(
            color: isLightMode
                ? Colors.black.withOpacity(0.06)
                : Colors.black.withOpacity(0.30),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Cabecera: Ícono bus + Placa/Padrón + Estado motor
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: isLightMode
                            ? const Color(0xFFEEF0FF)
                            : const Color(0xFF2B2E4A),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.directions_bus_rounded,
                        color: primaryAccent,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            vehicle.licensePlate.isNotEmpty
                                ? vehicle.licensePlate
                                : 'Sin placa',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: titleColor,
                              letterSpacing: 0.2,
                            ),
                          ),
                          if (vehicle.internalCode.isNotEmpty)
                            Text(
                              'PD${vehicle.internalCode}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: subtitleColor,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (vehicle.sosAlert)
                      Container(
                        margin: const EdgeInsets.only(right: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDC2626),
                          borderRadius: BorderRadius.circular(20),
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
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: enginePillBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.power_settings_new,
                            size: 15,
                            color: enginePillFg,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            isEngineOn ? 'Motor encendido' : 'Motor apagado',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: enginePillFg,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // 2. Velocidad | Estado GPS relativo
                Row(
                  children: [
                    Icon(
                      Icons.speed,
                      size: 18,
                      color: isMoving ? const Color(0xFF16A34A) : subtitleColor,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$speedDisplay km/h',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: isMoving ? const Color(0xFF16A34A) : bodyColor,
                      ),
                    ),
                    Container(
                      height: 14,
                      width: 1,
                      margin: const EdgeInsets.symmetric(horizontal: 12),
                      color: dividerColor,
                    ),
                    Icon(Icons.sensors, size: 18, color: gpsColor),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        gpsLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: bodyColor,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                // 3. Encendido: HH:mm | Apagado: HH:mm
                Row(
                  children: [
                    const Icon(
                      Icons.power_settings_new,
                      size: 18,
                      color: Color(0xFF16A34A),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: RichText(
                        overflow: TextOverflow.ellipsis,
                        text: TextSpan(
                          style: TextStyle(fontSize: 13, color: bodyColor),
                          children: [
                            const TextSpan(
                              text: 'Encendido: ',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            TextSpan(
                              text: formatHourMinute(vehicle.engineOnAt),
                              style: const TextStyle(fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Container(
                      height: 14,
                      width: 1,
                      margin: const EdgeInsets.symmetric(horizontal: 12),
                      color: dividerColor,
                    ),
                    Icon(
                      Icons.power_settings_new,
                      size: 18,
                      color: subtitleColor,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: RichText(
                        overflow: TextOverflow.ellipsis,
                        text: TextSpan(
                          style: TextStyle(fontSize: 13, color: bodyColor),
                          children: [
                            const TextSpan(
                              text: 'Apagado: ',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            TextSpan(
                              text: formatHourMinute(vehicle.engineOffAt),
                              style: const TextStyle(fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 9),

                // 4. Sentido / Terminal / Geozona actual
                Row(
                  children: [
                    Icon(
                      isTerminal
                          ? Icons.outlined_flag
                          : isBajada
                              ? Icons.arrow_downward_rounded
                              : Icons.arrow_upward_rounded,
                      size: 18,
                      color: badgeIconColor,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: badgeBg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          badgeText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: badgeFg,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                // 4.5. Último control (última geozona registrada + hora/fecha)
                if (vehicle.lastGeofenceName.isNotEmpty ||
                    vehicle.currentGeofenceName.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: mileageBoxBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: dividerColor, width: 0.8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.history, size: 16, color: subtitleColor),
                        const SizedBox(width: 6),
                        Expanded(
                          child: RichText(
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            text: TextSpan(
                              style: TextStyle(fontSize: 12.5, color: bodyColor),
                              children: [
                                TextSpan(
                                  text: 'Último control: ',
                                  style: TextStyle(
                                    color: subtitleColor,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                TextSpan(
                                  text: vehicle.lastGeofenceName.isNotEmpty
                                      ? vehicle.lastGeofenceName
                                      : vehicle.currentGeofenceName,
                                  style: TextStyle(
                                    color: titleColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (vehicle.lastGeofenceTime != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isLightMode
                                  ? const Color(0xFFEEF0FF)
                                  : const Color(0xFF2B2E4A),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.schedule,
                                  size: 13,
                                  color: primaryAccent,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  formatLastControlTime(vehicle.lastGeofenceTime),
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: primaryAccent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 8),

                // 5. Dirección
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(
                        Icons.location_on,
                        size: 18,
                        color: primaryAccent,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        vehicle.address.isNotEmpty
                            ? vehicle.address
                            : 'Dirección no disponible',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: bodyColor,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // 6. Bloque de Kilometraje (km)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  decoration: BoxDecoration(
                    color: mileageBoxBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kilometraje (km)',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: subtitleColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      IntrinsicHeight(
                        child: Row(
                          children: [
                            Expanded(
                              child: _MileageCell(
                                label: 'Hoy',
                                value: vehicle.dailyMileageKm.toStringAsFixed(1),
                                labelColor: subtitleColor,
                                valueColor: titleColor,
                              ),
                            ),
                            VerticalDivider(width: 1, thickness: 1, color: dividerColor),
                            Expanded(
                              child: _MileageCell(
                                label: 'Ayer',
                                value: vehicle.yesterdayMileageKm.toStringAsFixed(1),
                                labelColor: subtitleColor,
                                valueColor: titleColor,
                              ),
                            ),
                            VerticalDivider(width: 1, thickness: 1, color: dividerColor),
                            Expanded(
                              child: _MileageCell(
                                label: 'Semana',
                                value: vehicle.weeklyMileageKm.toStringAsFixed(1),
                                labelColor: subtitleColor,
                                valueColor: titleColor,
                              ),
                            ),
                            VerticalDivider(width: 1, thickness: 1, color: dividerColor),
                            Expanded(
                              child: _MileageCell(
                                label: 'Mes',
                                value: vehicle.monthlyMileageKm.toStringAsFixed(1),
                                labelColor: subtitleColor,
                                valueColor: titleColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 7. Barra inferior de acciones directas (Mapa | Historial | Reporte)
          Divider(height: 1, thickness: 1, color: dividerColor),
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _CardFooterAction(
                    icon: Icons.location_on_outlined,
                    label: 'Mapa',
                    accentColor: primaryAccent,
                    textColor: titleColor,
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(16),
                    ),
                    onTap: onOpenMap,
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  indent: 10,
                  endIndent: 10,
                  color: dividerColor,
                ),
                Expanded(
                  child: _CardFooterAction(
                    icon: Icons.history,
                    label: 'Historial',
                    accentColor: primaryAccent,
                    textColor: titleColor,
                    onTap: onOpenHistory,
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  indent: 10,
                  endIndent: 10,
                  color: dividerColor,
                ),
                Expanded(
                  child: _CardFooterAction(
                    icon: Icons.assessment_outlined,
                    label: 'Reporte',
                    accentColor: primaryAccent,
                    textColor: titleColor,
                    borderRadius: const BorderRadius.only(
                      bottomRight: Radius.circular(16),
                    ),
                    onTap: onOpenReport,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MileageCell extends StatelessWidget {
  final String label;
  final String value;
  final Color labelColor;
  final Color valueColor;

  const _MileageCell({
    required this.label,
    required this.value,
    required this.labelColor,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: labelColor,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}

class _CardFooterAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color accentColor;
  final Color textColor;
  final BorderRadius? borderRadius;
  final VoidCallback onTap;

  const _CardFooterAction({
    required this.icon,
    required this.label,
    required this.accentColor,
    required this.textColor,
    this.borderRadius,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: borderRadius,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 19, color: accentColor),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
