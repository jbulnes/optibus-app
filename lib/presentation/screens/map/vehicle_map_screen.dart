import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:satelite_peru_mibus/core/utils/date_formatters.dart';
import 'package:satelite_peru_mibus/data/services/auth_service.dart';
import 'package:satelite_peru_mibus/data/services/fleet_service.dart';
import 'package:satelite_peru_mibus/domain/models/vehicle.dart';
import 'package:satelite_peru_mibus/presentation/components/markers/marker_bus.dart';

/// Mapa de monitoreo en tiempo real para un vehículo individual alimentado por WebSocket.
class VehicleMapScreen extends StatefulWidget {
  const VehicleMapScreen({super.key});

  @override
  State<VehicleMapScreen> createState() => _VehicleMapScreenState();
}

class _VehicleMapScreenState extends State<VehicleMapScreen> with TickerProviderStateMixin {
  static const LatLng _defaultCenter = LatLng(-12.0464, -77.0428);

  final DraggableScrollableController _sheetController = DraggableScrollableController();
  late final MapController _mapController;
  late final AnimationController _pulseController;

  bool _isFollowingVehicle = true;
  bool _isDarkMap = false;
  bool _isSheetOpen = false;
  int _selectedTrailIndex = -1;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _mapController.dispose();
    _sheetController.dispose();
    super.dispose();
  }

  void _onMapPositionChanged(MapPosition position, bool hasGesture) {
    if (hasGesture && _isFollowingVehicle) {
      setState(() => _isFollowingVehicle = false);
    }
  }

  void _zoomIn() {
    _mapController.move(_mapController.camera.center, _mapController.camera.zoom + 1);
  }

  void _zoomOut() {
    _mapController.move(_mapController.camera.center, _mapController.camera.zoom - 1);
  }

  @override
  Widget build(BuildContext context) {
    final fleetService = context.watch<FleetService>();
    final vehicle = fleetService.selectedVehicle;
    final trail = fleetService.recentTrail;

    if (vehicle == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Mapa en vivo')),
        body: const Center(child: Text('No se seleccionó ningún vehículo.')),
      );
    }

    final currentPoint = (vehicle.latitude != 0 && vehicle.longitude != 0)
        ? LatLng(vehicle.latitude, vehicle.longitude)
        : _defaultCenter;

    final polylinePoints = [
      ...trail.map((item) => LatLng(item.latitude, item.longitude)),
      currentPoint,
    ];

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isFollowingVehicle && mounted) {
        _mapController.move(
          currentPoint,
          _mapController.camera.zoom,
          offset: const Offset(0, -80),
        );
      }
    });

    final inspectedVehicle = (_selectedTrailIndex >= 0 && _selectedTrailIndex < trail.length)
        ? trail[_selectedTrailIndex]
        : vehicle;

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: const Color(0xFF4737FF),
        foregroundColor: Colors.white,
        title: Text(
          [vehicle.internalCode.trim(), vehicle.licensePlate.trim()]
              .where((s) => s.isNotEmpty)
              .join(' / '),
        ),
        actions: [
          IconButton(
            tooltip: 'Alternar modo oscuro del mapa',
            onPressed: () => setState(() => _isDarkMap = !_isDarkMap),
            icon: Icon(_isDarkMap ? Icons.wb_sunny : Icons.brightness_2),
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              onPositionChanged: _onMapPositionChanged,
              initialZoom: 17.0,
              minZoom: 4,
              maxZoom: 20,
              initialCenter: currentPoint,
            ),
            children: [
              _wrapDarkFilter(
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.hernanpormachi.sateliperperumibus',
                ),
              ),
              if (polylinePoints.length > 1)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: polylinePoints,
                      strokeWidth: 4.0,
                      color: Colors.purple,
                    ),
                  ],
                ),
              if (trail.length > 1)
                MarkerLayer(
                  markers: List.generate(trail.length - 1, (idx) {
                    final point = LatLng(trail[idx].latitude, trail[idx].longitude);
                    final isSelected = _selectedTrailIndex == idx;
                    return Marker(
                      point: point,
                      width: isSelected ? 48 : 30,
                      height: isSelected ? 48 : 30,
                      child: GestureDetector(
                        onTap: () {
                          _sheetController.animateTo(
                            0.55,
                            duration: const Duration(milliseconds: 350),
                            curve: Curves.easeOut,
                          );
                          setState(() {
                            _selectedTrailIndex = idx;
                            _isSheetOpen = true;
                          });
                        },
                        child: Icon(
                          Icons.location_on_rounded,
                          color: isSelected ? Colors.red : Colors.green[600],
                          size: isSelected ? 44 : 28,
                        ),
                      ),
                    );
                  }),
                ),
              // Etiqueta flotante de velocidad
              Padding(
                padding: const EdgeInsets.only(bottom: 60),
                child: MarkerLayer(
                  markers: [
                    Marker(
                      rotate: true,
                      width: 115,
                      height: 30,
                      point: currentPoint,
                      child: Card(
                        color: vehicle.isEngineOn ? Colors.green[600] : Colors.red[400],
                        child: Center(
                          child: Text(
                            '${vehicle.speedKmh.toStringAsFixed(0)} km/h',
                            style: const TextStyle(color: Colors.white, fontSize: 13),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Marcador animado del vehículo
              MarkerLayer(
                markers: [
                  Marker(
                    rotate: true,
                    width: 60,
                    height: 60,
                    point: currentPoint,
                    child: GestureDetector(
                      onTap: () {
                        final target = _isSheetOpen ? 0.0 : 0.65;
                        _sheetController.animateTo(
                          target,
                          duration: const Duration(milliseconds: 350),
                          curve: Curves.easeOut,
                        );
                        setState(() {
                          _selectedTrailIndex = -1;
                          _isSheetOpen = !_isSheetOpen;
                        });
                      },
                      child: MarkerBus(_pulseController),
                    ),
                  ),
                ],
              ),
            ],
          ),
          _buildFloatingControls(),
          _buildTelemetrySheet(inspectedVehicle),
        ],
      ),
    );
  }

  Widget _buildFloatingControls() {
    return Positioned(
      right: 10,
      top: 10,
      child: Column(
        children: [
          _roundButton(icon: Icons.zoom_in, onPressed: _zoomIn),
          const SizedBox(height: 10),
          _roundButton(icon: Icons.zoom_out, onPressed: _zoomOut),
          const SizedBox(height: 10),
          _roundButton(
            icon: _isFollowingVehicle ? Icons.gps_fixed : Icons.my_location,
            onPressed: () => setState(() => _isFollowingVehicle = true),
          ),
          const SizedBox(height: 10),
          _roundButton(icon: Icons.home_filled, onPressed: () => context.pop()),
        ],
      ),
    );
  }

  Widget _buildTelemetrySheet(Vehicle vehicle) {
    return DraggableScrollableSheet(
      initialChildSize: 0.0,
      minChildSize: 0.0,
      maxChildSize: 0.9,
      controller: _sheetController,
      builder: (context, scrollController) {
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: const BoxDecoration(
            color: Colors.black87,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: ListView(
            controller: scrollController,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.white54,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Detalles de Telemetría',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF4737FF),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    onPressed: () {
                      _sheetController.animateTo(
                        0.0,
                        duration: const Duration(milliseconds: 350),
                        curve: Curves.easeOut,
                      );
                      setState(() => _isSheetOpen = false);
                    },
                    child: const Text(
                      'Cerrar',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _detailRow(
                'Velocidad',
                '${vehicle.speedKmh.toStringAsFixed(0)} km/h',
                valueColor: vehicle.isEngineOn ? Colors.greenAccent : Colors.redAccent,
              ),
              _detailRow(
                'Padrón / Placa',
                '${vehicle.internalCode} / ${vehicle.licensePlate}',
                valueColor: Colors.lightBlueAccent,
              ),
              _detailRow('Sentido', vehicle.directionLabel, valueColor: Colors.amberAccent),
              if (vehicle.currentGeofenceName.isNotEmpty)
                _detailRow('Geocerca actual', vehicle.currentGeofenceName),
              if (vehicle.sosAlert)
                _detailRow('Alerta SOS', 'ACTIVA', valueColor: Colors.redAccent),
              _detailRow(
                'Dirección',
                vehicle.address.isNotEmpty ? vehicle.address : 'No disponible',
                valueColor: Colors.orangeAccent,
              ),
              _detailRow(
                'Km Hoy / Ayer / Sem / Mes',
                '${vehicle.dailyMileageKm.toStringAsFixed(1)} / '
                    '${vehicle.yesterdayMileageKm.toStringAsFixed(1)} / '
                    '${vehicle.weeklyMileageKm.toStringAsFixed(1)} / '
                    '${vehicle.monthlyMileageKm.toStringAsFixed(0)} km',
                valueColor: Colors.yellowAccent,
              ),
              _detailRow(
                'Galones estimados hoy',
                vehicle.fuelEfficiencyKm > 0
                    ? '${vehicle.estimatedGallonsToday.toStringAsFixed(2)} gal'
                    : 'N/D',
              ),
              if (!context.watch<AuthService>().isSocio) ...[
                _detailRow('IMEI', vehicle.imei.isNotEmpty ? vehicle.imei : 'N/D'),
                _detailRow('SIM', vehicle.simNumber.isNotEmpty ? vehicle.simNumber : 'N/D'),
              ],
              _detailRow('Actualizado', formatDayMonthHour(vehicle.lastEventTime)),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  Widget _detailRow(String label, String value, {Color valueColor = Colors.white}) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 14, color: Colors.white70)),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  value,
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: valueColor),
                ),
              ),
            ],
          ),
        ),
        const Divider(color: Colors.white24, height: 1),
      ],
    );
  }

  Widget _wrapDarkFilter(Widget child) {
    if (!_isDarkMap) return child;
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix(<double>[
        -0.2126, -0.7152, -0.0722, 0, 255,
        -0.2126, -0.7152, -0.0722, 0, 255,
        -0.2126, -0.7152, -0.0722, 0, 255,
        0, 0, 0, 1, 0,
      ]),
      child: child,
    );
  }

  Widget _roundButton({required IconData icon, required VoidCallback onPressed}) {
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: const BoxDecoration(
          color: Color(0xFF4737FF),
          shape: BoxShape.circle,
        ),
        child: IconButton(
          icon: Icon(icon, color: Colors.white),
          onPressed: onPressed,
        ),
      ),
    );
  }
}
