import 'package:latlong2/latlong.dart';
import 'package:satelite_peru_mibus/core/utils/date_formatters.dart';

/// Punto individual del historial de recorrido obtenido de GET /api/v1/telemetry/history/:vehicle_id.
class TelemetryHistoryPoint {
  final double latitude;
  final double longitude;
  final double speedKmh;
  final double headingDegrees;
  final DateTime? lastEventTime;
  final String engineStatus;
  final bool sosAlert;

  const TelemetryHistoryPoint({
    required this.latitude,
    required this.longitude,
    required this.speedKmh,
    required this.headingDegrees,
    this.lastEventTime,
    this.engineStatus = 'ON',
    this.sosAlert = false,
  });

  LatLng get coordinate => LatLng(latitude, longitude);

  factory TelemetryHistoryPoint.fromJson(Map<String, dynamic> json) {
    return TelemetryHistoryPoint(
      latitude: parseDoubleSafe(json['latitude']),
      longitude: parseDoubleSafe(json['longitude']),
      speedKmh: parseDoubleSafe(json['speed_kmh']),
      headingDegrees: parseDoubleSafe(json['heading_degrees']),
      lastEventTime: parseDateTimeSafe(json['last_event_time'] ?? json['timestamp']),
      engineStatus: (json['engine_status'] ?? 'ON').toString(),
      sosAlert: json['sos_alert'] == true,
    );
  }
}
