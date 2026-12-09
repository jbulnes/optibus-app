import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:satelite_peru_mibus/data/services/auth_service.dart';
import 'package:satelite_peru_mibus/data/services/report_service.dart';
import 'package:satelite_peru_mibus/domain/models/telemetry_history_point.dart';
import 'package:satelite_peru_mibus/presentation/components/app_bar/CustomAppBar.dart';
import 'package:satelite_peru_mibus/presentation/components/dialogs/custom_dialogs.dart';

/// Pantalla de reproducción animada del historial GPS conectado a GET /api/v1/telemetry/history/:vehicle_id.
class VehicleHistoryScreen extends StatefulWidget {
  const VehicleHistoryScreen({super.key});

  @override
  State<VehicleHistoryScreen> createState() => _VehicleHistoryScreenState();
}

class _VehicleHistoryScreenState extends State<VehicleHistoryScreen>
    with SingleTickerProviderStateMixin {
  static const List<double> _speedOptions = [1.0, 2.0, 5.0];
  static const List<String> _speedLabels = ['1x', '2x', '5x'];
  static const List<String> _rangeLabels = [
    '30 min',
    '1 hora',
    '2 horas',
    '7 horas',
    'Hoy',
    'Ayer',
  ];

  late final MapController _mapController;
  late final AnimationController _animationController;
  late final Animation<double> _animation;

  List<TelemetryHistoryPoint> _points = [];
  LatLng _currentPosition = const LatLng(-12.0464, -77.0428);
  int _currentIndex = 0;
  int _selectedRangeIndex = -1;
  double _playbackSpeed = 1.0;
  bool _isPaused = true;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    );
    _animation = Tween<double>(begin: 0.0, end: 1.0).animate(_animationController);

    _animationController.addListener(() {
      if (_points.length < 2 || _currentIndex >= _points.length - 1) return;
      final start = _points[_currentIndex].coordinate;
      final end = _points[_currentIndex + 1].coordinate;
      final t = _animation.value;
      setState(() {
        _currentPosition = LatLng(
          start.latitude + (end.latitude - start.latitude) * t,
          start.longitude + (end.longitude - start.longitude) * t,
        );
      });
      _mapController.move(_currentPosition, _mapController.camera.zoom);
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _stepPlayback() {
    if (_isPaused || _currentIndex >= _points.length - 1) return;
    final millis = max(100, (1000 / _playbackSpeed).round());
    _animationController.duration = Duration(milliseconds: millis);
    _animationController.forward(from: 0.0).then((_) {
      if (!mounted) return;
      if (!_isPaused && _currentIndex < _points.length - 1) {
        setState(() => _currentIndex++);
        _stepPlayback();
      } else {
        setState(() => _isPaused = true);
      }
    });
  }

  void _togglePlayPause() {
    if (_points.length < 2) return;
    if (_isPaused) {
      if (_currentIndex >= _points.length - 1) {
        _currentIndex = 0;
      }
      setState(() => _isPaused = false);
      _stepPlayback();
    } else {
      _animationController.stop();
      setState(() => _isPaused = true);
    }
  }

  void _setPlaybackSpeed(double speed) {
    setState(() => _playbackSpeed = speed);
    if (!_isPaused) {
      _animationController.stop();
      _stepPlayback();
    }
  }

  Future<void> _loadRange(int rangeIndex, int vehicleId) async {
    _animationController.stop();
    setState(() {
      _selectedRangeIndex = rangeIndex;
      _points = [];
      _currentIndex = 0;
      _isPaused = true;
    });

    final now = DateTime.now();
    late DateTime startTime;
    DateTime endTime = now;

    switch (rangeIndex) {
      case 0:
        startTime = now.subtract(const Duration(minutes: 30));
        break;
      case 1:
        startTime = now.subtract(const Duration(hours: 1));
        break;
      case 2:
        startTime = now.subtract(const Duration(hours: 2));
        break;
      case 3:
        startTime = now.subtract(const Duration(hours: 7));
        break;
      case 4:
        startTime = DateTime(now.year, now.month, now.day);
        break;
      case 5:
        final yesterday = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 1));
        startTime = yesterday;
        endTime = DateTime(yesterday.year, yesterday.month, yesterday.day, 23, 59, 59);
        break;
      default:
        startTime = now.subtract(const Duration(minutes: 30));
    }

    final authService = Provider.of<AuthService>(context, listen: false);
    final reportService = Provider.of<ReportService>(context, listen: false);
    final loaded = await reportService.fetchVehicleHistory(
      vehicleId: vehicleId,
      startTime: startTime,
      endTime: endTime,
      companyId: authService.activeCompanyId,
    );

    if (!mounted) return;
    if (loaded.isEmpty) {
      CustomDialogs.show(
        context,
        type: DialogType.info,
        title: 'Sin información',
        message: 'No hay recorrido registrado para el rango seleccionado.',
      );
      return;
    }

    setState(() {
      _points = loaded;
      _currentIndex = 0;
      _currentPosition = loaded.first.coordinate;
      _isPaused = true;
    });
    _mapController.move(_currentPosition, 15.0);
  }

  @override
  Widget build(BuildContext context) {
    final extra = (GoRouterState.of(context).extra as Map<String, dynamic>?) ?? {};
    final vehicleId = (extra['vehicleId'] as int?) ?? 0;
    final internalCode = (extra['internalCode'] as String?) ?? '';
    final licensePlate = (extra['licensePlate'] as String?) ?? '';
    final vehicleLabel = [internalCode.trim(), licensePlate.trim()]
        .where((s) => s.isNotEmpty)
        .join(' / ');
    final isLoading = context.watch<ReportService>().isLoadingHistory;

    final routeCoordinates = _points.map((p) => p.coordinate).toList();
    final activePoint = _points.isNotEmpty ? _points[_currentIndex] : null;

    return Scaffold(
      appBar: CustomAppBar(title: 'Historial $vehicleLabel'),
      body: Column(
        children: [
          // Selector rápido de rangos temporales
          SizedBox(
            height: 50,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              itemCount: _rangeLabels.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final isSelected = _selectedRangeIndex == index;
                return ChoiceChip(
                  label: Text(_rangeLabels[index]),
                  selected: isSelected,
                  selectedColor: const Color(0xFF4737FF),
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : null,
                    fontWeight: FontWeight.w600,
                  ),
                  onSelected: (_) => _loadRange(index, vehicleId),
                );
              },
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _currentPosition,
                    initialZoom: 13.0,
                    minZoom: 3,
                    maxZoom: 20,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.hernanpormachi.sateliperperumibus',
                    ),
                    if (routeCoordinates.length > 1)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: routeCoordinates,
                            strokeWidth: 4.0,
                            color: Colors.purple,
                          ),
                        ],
                      ),
                    if (routeCoordinates.isNotEmpty)
                      MarkerLayer(
                        markers: [
                          _endpointMarker(routeCoordinates.first, 'A', Colors.red),
                          _endpointMarker(routeCoordinates.last, 'B', Colors.blue),
                        ],
                      ),
                    if (activePoint != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 72),
                        child: MarkerLayer(
                          markers: [
                            Marker(
                              width: 140,
                              height: 48,
                              point: _currentPosition,
                              child: Card(
                                color: activePoint.speedKmh > 0 ? Colors.green[600] : Colors.red[400],
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      activePoint.lastEventTime != null
                                          ? DateFormat('HH:mm:ss').format(activePoint.lastEventTime!)
                                          : '--:--:--',
                                      style: const TextStyle(color: Colors.white, fontSize: 12),
                                    ),
                                    Text(
                                      '${activePoint.speedKmh.toStringAsFixed(0)} km/h',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (activePoint != null)
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _currentPosition,
                            width: 40,
                            height: 40,
                            child: Transform.rotate(
                              angle: activePoint.headingDegrees * (pi / 180.0),
                              child: Icon(
                                Icons.navigation,
                                size: 34,
                                color: Colors.green[600],
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                if (isLoading)
                  const Center(child: CircularProgressIndicator()),
                Positioned(
                  top: 10,
                  right: 10,
                  child: Column(
                    children: [
                      _mapButton(
                        icon: Icons.zoom_in,
                        onPressed: () => _mapController.move(
                          _mapController.camera.center,
                          _mapController.camera.zoom + 1,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _mapButton(
                        icon: Icons.zoom_out,
                        onPressed: () => _mapController.move(
                          _mapController.camera.center,
                          _mapController.camera.zoom - 1,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _mapButton(
                        icon: Icons.my_location,
                        onPressed: () => _mapController.move(
                          _currentPosition,
                          _mapController.camera.zoom,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _mapButton(
                        icon: Icons.home_filled,
                        onPressed: () => context.pop(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Controles de reproducción inferior
          if (_points.isNotEmpty)
            Container(
              color: const Color(0xFF1F2024),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Slider(
                    value: _currentIndex.toDouble(),
                    min: 0,
                    max: max(1, _points.length - 1).toDouble(),
                    activeColor: const Color(0xFF6456FF),
                    onChanged: (value) {
                      _animationController.stop();
                      final idx = value.round().clamp(0, _points.length - 1);
                      setState(() {
                        _isPaused = true;
                        _currentIndex = idx;
                        _currentPosition = _points[idx].coordinate;
                      });
                      _mapController.move(_currentPosition, _mapController.camera.zoom);
                    },
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      ElevatedButton.icon(
                        onPressed: _togglePlayPause,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF6456FF),
                          foregroundColor: Colors.white,
                        ),
                        icon: Icon(_isPaused ? Icons.play_arrow : Icons.pause),
                        label: Text(_isPaused ? 'Reproducir' : 'Pausar'),
                      ),
                      Row(
                        children: List.generate(_speedOptions.length, (i) {
                          final selected = _playbackSpeed == _speedOptions[i];
                          return Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: ChoiceChip(
                              label: Text(_speedLabels[i]),
                              selected: selected,
                              onSelected: (_) => _setPlaybackSpeed(_speedOptions[i]),
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Marker _endpointMarker(LatLng point, String label, Color color) {
    return Marker(
      width: 36,
      height: 36,
      point: point,
      child: CircleAvatar(
        backgroundColor: color.withOpacity(0.85),
        child: Text(
          label,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _mapButton({required IconData icon, required VoidCallback onPressed}) {
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: const BoxDecoration(color: Color(0xFF4737FF), shape: BoxShape.circle),
        child: IconButton(icon: Icon(icon, color: Colors.white), onPressed: onPressed),
      ),
    );
  }
}
