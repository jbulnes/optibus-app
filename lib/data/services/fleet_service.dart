import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:satelite_peru_mibus/core/config/app_environment.dart';
import 'package:satelite_peru_mibus/core/utils/date_formatters.dart';
import 'package:satelite_peru_mibus/data/services/auth_service.dart';
import 'package:satelite_peru_mibus/data/services/telemetry_ws_service.dart';
import 'package:satelite_peru_mibus/domain/models/vehicle.dart';

/// Servicio de estado de la flota en tiempo real.
/// Combina GET /api/v1/vehicles, GET /api/v1/telemetry/latest y actualizaciones vivas por WebSocket.
class FleetService with ChangeNotifier {
  static const int _maxTrailPoints = 10;
  static const double _minTrailDistanceMeters = 2.0;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  final Map<int, Vehicle> _vehiclesById = {};
  List<Vehicle> _sortedVehicles = [];
  List<Vehicle> get vehicles => _sortedVehicles;

  int? _selectedVehicleId;
  Vehicle? get selectedVehicle =>
      _selectedVehicleId != null ? _vehiclesById[_selectedVehicleId] : null;

  /// Rastro reciente en memoria del vehículo seleccionado para dibujar la polilínea en vivo.
  final List<Vehicle> _recentTrail = [];
  List<Vehicle> get recentTrail => List.unmodifiable(_recentTrail);

  StreamSubscription<List<Map<String, dynamic>>>? _snapshotSub;
  StreamSubscription<Map<String, dynamic>>? _deltaSub;

  /// Vincula este servicio al stream del TelemetryWsService (singleton).
  void attachWebSocket(TelemetryWsService wsService) {
    _snapshotSub?.cancel();
    _deltaSub?.cancel();

    _snapshotSub = wsService.snapshotStream.listen(_applySnapshot);
    _deltaSub = wsService.deltaStream.listen(_applyDelta);
  }

  /// Selecciona un vehículo para seguimiento individual en el mapa.
  void selectVehicle(Vehicle vehicle) {
    _selectedVehicleId = vehicle.id;
    _recentTrail.clear();
    if (vehicle.latitude != 0 && vehicle.longitude != 0) {
      _recentTrail.add(vehicle);
    }
    notifyListeners();
  }

  /// Limpia el rastro en vivo del vehículo seleccionado.
  void clearRecentTrail() {
    _recentTrail.clear();
    notifyListeners();
  }

  /// Limpia todo el estado en memoria al cerrar sesión.
  void clearFleet() {
    _vehiclesById.clear();
    _sortedVehicles = [];
    _selectedVehicleId = null;
    _recentTrail.clear();
    notifyListeners();
  }

  /// Carga en paralelo el catálogo de vehículos y su último estado telemétrico (con dirección y km Hoy/Ayer/Mes).
  Future<void> loadFleet() async {
    _isLoading = true;
    notifyListeners();

    try {
      final token = await AuthService.getToken();
      if (token == null || token.isEmpty) {
        clearFleet();
        return;
      }

      final baseUrl = await AppEnvironment.getApiBaseUrl();
      final headers = {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      };

      final responses = await Future.wait([
        http.get(Uri.parse('$baseUrl/vehicles'), headers: headers),
        http.get(Uri.parse('$baseUrl/telemetry/latest'), headers: headers),
      ]);

      final vehiclesResp = responses[0];
      final latestResp = responses[1];

      final nextMap = <int, Vehicle>{};

      // 1. Hidratar metadatos del catálogo de vehículos (placa, padrón, SIM, rendimiento km/galón)
      if (vehiclesResp.statusCode == 200) {
        final decoded = jsonDecode(vehiclesResp.body);
        final list = decoded is List
            ? decoded
            : (decoded is Map && decoded['data'] is List ? decoded['data'] as List : []);
        for (final item in list) {
          if (item is Map<String, dynamic>) {
            final v = Vehicle.fromCatalogJson(item);
            if (v.id > 0) {
              nextMap[v.id] = v;
            }
          }
        }
      }

      // 2. Superponer estado telemétrico más reciente (coordenadas, dirección en RAM, Hoy/Ayer/Mes)
      if (latestResp.statusCode == 200) {
        final decoded = jsonDecode(latestResp.body);
        final list = decoded is List
            ? decoded
            : (decoded is Map && decoded['data'] is List ? decoded['data'] as List : []);
        for (final raw in list) {
          if (raw is Map<String, dynamic>) {
            final vId = parseIntSafe(raw['vehicle_id']);
            if (vId <= 0) continue;
            final existing = nextMap[vId];
            nextMap[vId] = existing != null
                ? existing.mergeTelemetryJson(raw)
                : Vehicle.fromTelemetryJson(raw);
          }
        }
      }

      _vehiclesById
        ..clear()
        ..addAll(nextMap);
      _rebuildSortedList();
    } catch (e) {
      debugPrint('[FleetService] Error cargando flota: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Actualiza el detalle del vehículo seleccionado consultando GET /api/v1/telemetry/latest/:id.
  Future<void> refreshSelectedVehicle() async {
    final vehicleId = _selectedVehicleId;
    if (vehicleId == null) return;

    try {
      final token = await AuthService.getToken();
      if (token == null || token.isEmpty) return;

      final baseUrl = await AppEnvironment.getApiBaseUrl();
      final response = await http.get(
        Uri.parse('$baseUrl/telemetry/latest/$vehicleId'),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final data = decoded['data'];
        if (data is Map<String, dynamic>) {
          _applyDelta(data);
        }
      }
    } catch (e) {
      debugPrint('[FleetService] Error refrescando vehículo $vehicleId: $e');
    }
  }

  void _applySnapshot(List<Map<String, dynamic>> items) {
    if (items.isEmpty) return;

    for (final raw in items) {
      final vId = parseIntSafe(raw['vehicle_id']);
      if (vId <= 0) continue;
      final existing = _vehiclesById[vId];
      if (existing != null) {
        _vehiclesById[vId] = existing.mergeTelemetryJson(raw);
      } else {
        _vehiclesById[vId] = Vehicle.fromTelemetryJson(raw);
      }
    }
    _rebuildSortedList();
    notifyListeners();
  }

  void _applyDelta(Map<String, dynamic> raw) {
    final vId = parseIntSafe(raw['vehicle_id']);
    if (vId <= 0) return;

    final existing = _vehiclesById[vId];
    final updated = existing != null
        ? existing.mergeTelemetryJson(raw)
        : Vehicle.fromTelemetryJson(raw);

    _vehiclesById[vId] = updated;
    _rebuildSortedList();

    // Si el vehículo actualizado es el seleccionado en el mapa, registrar en su rastro si se movió > 2 m
    if (_selectedVehicleId == vId && updated.latitude != 0 && updated.longitude != 0) {
      if (_recentTrail.isEmpty) {
        _recentTrail.add(updated);
      } else {
        final last = _recentTrail.last;
        final distance = _calculateDistanceMeters(
          last.latitude,
          last.longitude,
          updated.latitude,
          updated.longitude,
        );
        if (distance > _minTrailDistanceMeters) {
          if (_recentTrail.length >= _maxTrailPoints) {
            _recentTrail.removeAt(0);
          }
          _recentTrail.add(updated);
        }
      }
    }

    notifyListeners();
  }

  void _rebuildSortedList() {
    _sortedVehicles = _vehiclesById.values.toList()
      ..sort((a, b) => a.licensePlate.compareTo(b.licensePlate));
  }

  /// Calcula la distancia en metros entre dos coordenadas usando la fórmula de Haversine.
  double _calculateDistanceMeters(double lat1, double lon1, double lat2, double lon2) {
    const earthRadiusMeters = 6371000.0;
    final dLat = (lat2 - lat1) * (pi / 180.0);
    final dLon = (lon2 - lon1) * (pi / 180.0);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1 * (pi / 180.0)) *
            cos(lat2 * (pi / 180.0)) *
            sin(dLon / 2) *
            sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadiusMeters * c;
  }

  @override
  void dispose() {
    _snapshotSub?.cancel();
    _deltaSub?.cancel();
    super.dispose();
  }
}
