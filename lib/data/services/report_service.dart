import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:satelite_peru_mibus/core/config/app_environment.dart';
import 'package:satelite_peru_mibus/core/utils/date_formatters.dart';
import 'package:satelite_peru_mibus/data/services/auth_service.dart';
import 'package:satelite_peru_mibus/domain/models/mileage_lap_report.dart';
import 'package:satelite_peru_mibus/domain/models/telemetry_history_point.dart';

/// Servicio encargado de consultar el historial de recorridos y los reportes operativos en mi-api-go.
class ReportService with ChangeNotifier {
  bool _isLoadingHistory = false;
  bool get isLoadingHistory => _isLoadingHistory;

  bool _isLoadingReport = false;
  bool get isLoadingReport => _isLoadingReport;

  List<TelemetryHistoryPoint> _historyPoints = [];
  List<TelemetryHistoryPoint> get historyPoints => _historyPoints;

  /// Consulta la traza histórica desde GET /api/v1/telemetry/history/:vehicle_id.
  Future<List<TelemetryHistoryPoint>> fetchVehicleHistory({
    required int vehicleId,
    required DateTime startTime,
    required DateTime endTime,
  }) async {
    _isLoadingHistory = true;
    _historyPoints = [];
    notifyListeners();

    try {
      final token = await AuthService.getToken();
      if (token == null || token.isEmpty) return [];

      final baseUrl = await AppEnvironment.getApiBaseUrl();
      final uri = Uri.parse('$baseUrl/telemetry/history/$vehicleId').replace(
        queryParameters: {
          'start_time': _formatRfc3339Local(startTime),
          'end_time': _formatRfc3339Local(endTime),
        },
      );

      final response = await http.get(
        uri,
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final rawList = decoded is Map && decoded['data'] is List
            ? decoded['data'] as List
            : (decoded is List ? decoded : []);

        _historyPoints = rawList
            .whereType<Map>()
            .map((item) => TelemetryHistoryPoint.fromJson(Map<String, dynamic>.from(item)))
            .where((p) => p.latitude != 0 && p.longitude != 0)
            .toList();

        return _historyPoints;
      }

      debugPrint('[ReportService] Error HTTP en historial: ${response.statusCode}');
      return [];
    } catch (e) {
      debugPrint('[ReportService] Excepción obteniendo historial: $e');
      return [];
    } finally {
      _isLoadingHistory = false;
      notifyListeners();
    }
  }

  /// Obtiene el reporte de kilometraje y vueltas combinando en paralelo
  /// GET /api/v1/reports/mileage y GET /api/v1/reports/daily-laps.
  Future<MileageLapReport?> fetchMileageAndLapsReport({
    required int vehicleId,
    required String licensePlate,
    required String internalCode,
    required ReportPeriodType periodType,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    _isLoadingReport = true;
    notifyListeners();

    try {
      final token = await AuthService.getToken();
      if (token == null || token.isEmpty) return null;

      final baseUrl = await AppEnvironment.getApiBaseUrl();
      final startStr = DateFormat('yyyy-MM-dd').format(startDate);
      final endStr = DateFormat('yyyy-MM-dd').format(endDate);

      final headers = {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      };

      final mileageUri = Uri.parse('$baseUrl/reports/mileage').replace(
        queryParameters: {
          'vehicle_id': vehicleId.toString(),
          'start_date': startStr,
          'end_date': endStr,
        },
      );

      final lapsUri = Uri.parse('$baseUrl/reports/daily-laps').replace(
        queryParameters: {
          'vehicle_id': vehicleId.toString(),
          'start_date': startStr,
          'end_date': endStr,
        },
      );

      final responses = await Future.wait([
        http.get(mileageUri, headers: headers),
        http.get(lapsUri, headers: headers),
      ]);

      double totalKm = 0.0;
      double totalLaps = 0.0;
      bool hasAnyData = false;

      if (responses[0].statusCode == 200) {
        final decoded = jsonDecode(responses[0].body) as Map<String, dynamic>;
        final data = decoded['data'] as Map<String, dynamic>?;
        final rows = (data?['rows'] as List?) ?? [];
        if (rows.isNotEmpty && rows.first is Map) {
          totalKm = parseDoubleSafe((rows.first as Map)['total_km']);
          hasAnyData = true;
        } else if (data?['totals'] is Map) {
          totalKm = parseDoubleSafe((data!['totals'] as Map)['total_km']);
        }
      }

      if (responses[1].statusCode == 200) {
        final decoded = jsonDecode(responses[1].body) as Map<String, dynamic>;
        final data = decoded['data'] as Map<String, dynamic>?;
        final rows = (data?['rows'] as List?) ?? [];
        if (rows.isNotEmpty && rows.first is Map) {
          totalLaps = parseDoubleSafe((rows.first as Map)['total_laps']);
          hasAnyData = true;
        } else if (data?['totals'] is Map) {
          totalLaps = parseDoubleSafe((data!['totals'] as Map)['total_laps']);
        }
      }

      if (!hasAnyData && totalKm == 0 && totalLaps == 0) {
        return null;
      }

      return MileageLapReport(
        vehicleId: vehicleId,
        licensePlate: licensePlate,
        internalCode: internalCode,
        startDate: startStr,
        endDate: endStr,
        totalKm: totalKm,
        totalLaps: totalLaps,
        periodType: periodType,
      );
    } catch (e) {
      debugPrint('[ReportService] Error generando reporte: $e');
      return null;
    } finally {
      _isLoadingReport = false;
      notifyListeners();
    }
  }

  /// Formatea un DateTime local en RFC3339 con offset explícito (ej. 2026-11-30T19:26:42-05:00)
  /// igual que mi-frontend-vue, evitando desfases de zona horaria con Go.
  String _formatRfc3339Local(DateTime dateTime) {
    final local = dateTime.toLocal();
    final offset = local.timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    final absOffset = offset.abs();
    final hours = absOffset.inHours.toString().padLeft(2, '0');
    final minutes = (absOffset.inMinutes % 60).toString().padLeft(2, '0');
    final body = DateFormat("yyyy-MM-dd'T'HH:mm:ss").format(local);
    return '$body$sign$hours:$minutes';
  }
}
