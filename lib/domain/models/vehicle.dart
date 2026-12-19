import 'package:satelite_peru_mibus/core/utils/date_formatters.dart';

/// Modelo unificado de vehículo y su último estado telemétrico en tiempo real.
/// Combina los metadatos de GET /api/v1/vehicles con el estado de /api/v1/telemetry/latest y WebSocket.
class Vehicle {
  final int id;
  final int companyId;
  final int? routeId;
  final String routeName;
  final String licensePlate;
  final String internalCode;
  final String imei;
  final String simNumber;
  final String brand;
  final String model;
  final String color;
  final double fuelEfficiencyKm;
  final String driverName;
  final String driverPhotoUrl;

  // Campos de telemetría en vivo actualizados por REST y WebSocket
  final double latitude;
  final double longitude;
  final double speedKmh;
  final double headingDegrees;
  final String engineStatus; // 'ON' | 'OFF'
  final DateTime? engineOnAt;
  final DateTime? engineOffAt;
  final String directionSense; // 'OUTBOUND' | 'INBOUND' | ''
  final String operationalStatus; // 'ON_ROUTE' | 'IN_TERMINAL' | etc.
  final String currentGeofenceName;
  final String lastGeofenceName;
  final DateTime? lastGeofenceTime;
  final double dailyMileageKm;
  final double yesterdayMileageKm;
  final double weeklyMileageKm;
  final double monthlyMileageKm;
  final double odometerKm;
  final bool sosAlert;
  final bool doorsOpen;
  final String address;
  final DateTime? lastEventTime;
  final DateTime? lastEventHearbeat;
  final DateTime? updatedAt;

  const Vehicle({
    required this.id,
    required this.companyId,
    this.routeId,
    this.routeName = '',
    required this.licensePlate,
    required this.internalCode,
    this.imei = '',
    this.simNumber = '',
    this.brand = '',
    this.model = '',
    this.color = '',
    this.fuelEfficiencyKm = 0.0,
    this.driverName = '',
    this.driverPhotoUrl = '',
    this.latitude = 0.0,
    this.longitude = 0.0,
    this.speedKmh = 0.0,
    this.headingDegrees = 0.0,
    this.engineStatus = 'OFF',
    this.engineOnAt,
    this.engineOffAt,
    this.directionSense = '',
    this.operationalStatus = 'ON_ROUTE',
    this.currentGeofenceName = '',
    this.lastGeofenceName = '',
    this.lastGeofenceTime,
    this.dailyMileageKm = 0.0,
    this.yesterdayMileageKm = 0.0,
    this.weeklyMileageKm = 0.0,
    this.monthlyMileageKm = 0.0,
    this.odometerKm = 0.0,
    this.sosAlert = false,
    this.doorsOpen = false,
    this.address = '',
    this.lastEventTime,
    this.lastEventHearbeat,
    this.updatedAt,
  });

  /// Indica si el motor (ACC) se encuentra encendido.
  bool get isEngineOn => engineStatus.toUpperCase() == 'ON';

  /// Marca temporal más reciente entre posición GPS y heartbeat (mismo criterio que /tracking/by-vehicle).
  DateTime? get latestSignalTime {
    if (lastEventTime == null) return lastEventHearbeat;
    if (lastEventHearbeat == null) return lastEventTime;
    return lastEventHearbeat!.isAfter(lastEventTime!) ? lastEventHearbeat : lastEventTime;
  }

  /// Indica si la telemetría está activa en tiempo real (<= 12 min motor ON, <= 60 min motor OFF).
  bool get isGpsLive {
    final ts = latestSignalTime;
    if (ts == null) return false;
    final diffMin = DateTime.now().difference(ts.toLocal()).inMinutes;
    final maxMin = isEngineOn ? 12 : 60;
    return diffMin <= maxMin;
  }

  /// Etiqueta combinada de Marca / Modelo / Color sin separadores vacíos.
  String get brandModelColorLabel {
    return [brand.trim(), model.trim(), color.trim()]
        .where((part) => part.isNotEmpty)
        .join(' / ');
  }

  static String _parseNullableText(dynamic raw) {
    if (raw == null) return '';
    if (raw is Map) {
      if (raw['Valid'] == false) return '';
      return (raw['String'] ?? '').toString().trim();
    }
    return raw.toString().trim();
  }

  /// Calcula de forma segura los galones consumidos hoy evitando división por cero.
  double get estimatedGallonsToday {
    if (fuelEfficiencyKm <= 0) return 0.0;
    return dailyMileageKm / fuelEfficiencyKm;
  }

  /// Etiqueta amigable del sentido para mostrar en la interfaz de usuario.
  String get directionLabel {
    if (operationalStatus == 'IN_TERMINAL') return 'TERMINAL';
    switch (directionSense.toUpperCase()) {
      case 'OUTBOUND':
      case 'IDA':
        return 'SUBIDA';
      case 'INBOUND':
      case 'VUELTA':
        return 'BAJADA';
      default:
        return 'EN RUTA';
    }
  }

  /// Crea una instancia inicial a partir del catálogo GET /api/v1/vehicles.
  factory Vehicle.fromCatalogJson(Map<String, dynamic> json) {
    return Vehicle(
      id: parseIntSafe(json['id']),
      companyId: parseIntSafe(json['company_id']),
      routeId: json['route_id'] != null ? parseIntSafe(json['route_id']) : null,
      routeName: (json['route_name'] ?? '').toString(),
      licensePlate: (json['license_plate'] ?? '').toString(),
      internalCode: (json['internal_code'] ?? '').toString(),
      imei: (json['imei'] ?? '').toString(),
      simNumber: (json['sim_number'] ?? '').toString(),
      brand: _parseNullableText(json['brand']),
      model: _parseNullableText(json['model']),
      color: _parseNullableText(json['color']),
      fuelEfficiencyKm: parseDoubleSafe(json['fuel_efficiency_km']),
    );
  }

  /// Crea una instancia mínima desde una trama telemétrica si el catálogo aún no la contiene.
  factory Vehicle.fromTelemetryJson(Map<String, dynamic> json) {
    return Vehicle(
      id: parseIntSafe(json['vehicle_id']),
      companyId: parseIntSafe(json['company_id']),
      routeId: json['route_id'] != null ? parseIntSafe(json['route_id']) : null,
      routeName: (json['route_name'] ?? '').toString(),
      licensePlate: (json['license_plate'] ?? '').toString(),
      internalCode: (json['internal_code'] ?? '').toString(),
      imei: (json['imei'] ?? '').toString(),
      driverName: (json['driver_name'] ?? '').toString(),
      latitude: parseDoubleSafe(json['latitude']),
      longitude: parseDoubleSafe(json['longitude']),
      speedKmh: parseDoubleSafe(json['speed_kmh']),
      headingDegrees: parseDoubleSafe(json['heading_degrees']),
      engineStatus: (json['engine_status'] ?? 'OFF').toString(),
      engineOnAt: parseDateTimeSafe(json['engine_on_at']),
      engineOffAt: parseDateTimeSafe(json['engine_off_at']),
      directionSense: (json['direction_sense'] ?? '').toString(),
      operationalStatus: (json['operational_status'] ?? 'ON_ROUTE').toString(),
      currentGeofenceName: (json['current_geofence_name'] ?? '').toString(),
      lastGeofenceName: (json['last_geofence_name'] ?? '').toString(),
      lastGeofenceTime: parseDateTimeSafe(json['last_geofence_time']),
      dailyMileageKm: parseDoubleSafe(json['daily_mileage_km']),
      yesterdayMileageKm: parseDoubleSafe(json['yesterday_mileage_km']),
      weeklyMileageKm: parseDoubleSafe(json['weekly_mileage_km']),
      monthlyMileageKm: parseDoubleSafe(json['monthly_mileage_km']),
      odometerKm: parseDoubleSafe(json['odometer_km']),
      sosAlert: json['sos_alert'] == true,
      doorsOpen: json['doors_open'] == true,
      address: (json['address'] ?? '').toString(),
      lastEventTime: parseDateTimeSafe(json['last_event_time']),
      lastEventHearbeat: parseDateTimeSafe(json['last_event_hearbeat']),
      updatedAt: parseDateTimeSafe(json['updated_at']),
    );
  }

  /// Combina una trama telemétrica entrante (REST /latest o WebSocket DELTA/SNAPSHOT)
  /// preservando los metadatos del vehículo (placa, padrón, SIM, rendimiento km/galón).
  Vehicle mergeTelemetryJson(Map<String, dynamic> json) {
    final nextDailyKm = json.containsKey('daily_mileage_km') && json['daily_mileage_km'] != null
        ? parseDoubleSafe(json['daily_mileage_km'])
        : dailyMileageKm;

    // El kilometraje semanal (lunes hasta ayer) y mensual (1° hasta ayer) solo se actualizan si vienen explícitos
    final nextWeeklyKm = json.containsKey('weekly_mileage_km') && json['weekly_mileage_km'] != null
        ? parseDoubleSafe(json['weekly_mileage_km'])
        : weeklyMileageKm;

    final nextMonthlyKm = json.containsKey('monthly_mileage_km') && json['monthly_mileage_km'] != null
        ? parseDoubleSafe(json['monthly_mileage_km'])
        : monthlyMileageKm;

    final incomingAddress = (json['address'] ?? '').toString().trim();

    return copyWith(
      routeId: json['route_id'] != null ? parseIntSafe(json['route_id']) : routeId,
      routeName: (json['route_name'] ?? '').toString().isNotEmpty
          ? json['route_name'].toString()
          : routeName,
      licensePlate: (json['license_plate'] ?? '').toString().isNotEmpty
          ? json['license_plate'].toString()
          : licensePlate,
      internalCode: (json['internal_code'] ?? '').toString().isNotEmpty
          ? json['internal_code'].toString()
          : internalCode,
      imei: (json['imei'] ?? '').toString().isNotEmpty
          ? json['imei'].toString()
          : imei,
      driverName: (json['driver_name'] ?? '').toString().isNotEmpty
          ? json['driver_name'].toString()
          : driverName,
      latitude: json['latitude'] != null ? parseDoubleSafe(json['latitude']) : latitude,
      longitude: json['longitude'] != null ? parseDoubleSafe(json['longitude']) : longitude,
      speedKmh: json['speed_kmh'] != null ? parseDoubleSafe(json['speed_kmh']) : speedKmh,
      headingDegrees: json['heading_degrees'] != null
          ? parseDoubleSafe(json['heading_degrees'])
          : headingDegrees,
      engineStatus: (json['engine_status'] ?? '').toString().isNotEmpty
          ? json['engine_status'].toString()
          : engineStatus,
      engineOnAt: parseDateTimeSafe(json['engine_on_at']) ?? engineOnAt,
      engineOffAt: parseDateTimeSafe(json['engine_off_at']) ?? engineOffAt,
      directionSense: json.containsKey('direction_sense')
          ? (json['direction_sense'] ?? '').toString()
          : directionSense,
      operationalStatus: (json['operational_status'] ?? '').toString().isNotEmpty
          ? json['operational_status'].toString()
          : operationalStatus,
      currentGeofenceName: json.containsKey('current_geofence_name')
          ? (json['current_geofence_name'] ?? '').toString()
          : currentGeofenceName,
      lastGeofenceName: (json['last_geofence_name'] ?? '').toString().isNotEmpty
          ? json['last_geofence_name'].toString()
          : lastGeofenceName,
      lastGeofenceTime: parseDateTimeSafe(json['last_geofence_time']) ?? lastGeofenceTime,
      dailyMileageKm: nextDailyKm,
      yesterdayMileageKm: json.containsKey('yesterday_mileage_km') && json['yesterday_mileage_km'] != null
          ? parseDoubleSafe(json['yesterday_mileage_km'])
          : yesterdayMileageKm,
      weeklyMileageKm: nextWeeklyKm,
      monthlyMileageKm: nextMonthlyKm,
      odometerKm: json['odometer_km'] != null ? parseDoubleSafe(json['odometer_km']) : odometerKm,
      sosAlert: json.containsKey('sos_alert') ? (json['sos_alert'] == true) : sosAlert,
      doorsOpen: json.containsKey('doors_open') ? (json['doors_open'] == true) : doorsOpen,
      address: incomingAddress.isNotEmpty ? incomingAddress : address,
      lastEventTime: parseDateTimeSafe(json['last_event_time']) ?? lastEventTime,
      lastEventHearbeat: parseDateTimeSafe(json['last_event_hearbeat']) ?? lastEventHearbeat,
      updatedAt: parseDateTimeSafe(json['updated_at']) ?? updatedAt,
    );
  }

  Vehicle copyWith({
    int? id,
    int? companyId,
    int? routeId,
    String? routeName,
    String? licensePlate,
    String? internalCode,
    String? imei,
    String? simNumber,
    String? brand,
    String? model,
    String? color,
    double? fuelEfficiencyKm,
    String? driverName,
    String? driverPhotoUrl,
    double? latitude,
    double? longitude,
    double? speedKmh,
    double? headingDegrees,
    String? engineStatus,
    DateTime? engineOnAt,
    DateTime? engineOffAt,
    String? directionSense,
    String? operationalStatus,
    String? currentGeofenceName,
    String? lastGeofenceName,
    DateTime? lastGeofenceTime,
    double? dailyMileageKm,
    double? yesterdayMileageKm,
    double? weeklyMileageKm,
    double? monthlyMileageKm,
    double? odometerKm,
    bool? sosAlert,
    bool? doorsOpen,
    String? address,
    DateTime? lastEventTime,
    DateTime? lastEventHearbeat,
    DateTime? updatedAt,
  }) {
    return Vehicle(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      routeId: routeId ?? this.routeId,
      routeName: routeName ?? this.routeName,
      licensePlate: licensePlate ?? this.licensePlate,
      internalCode: internalCode ?? this.internalCode,
      imei: imei ?? this.imei,
      simNumber: simNumber ?? this.simNumber,
      brand: brand ?? this.brand,
      model: model ?? this.model,
      color: color ?? this.color,
      fuelEfficiencyKm: fuelEfficiencyKm ?? this.fuelEfficiencyKm,
      driverName: driverName ?? this.driverName,
      driverPhotoUrl: driverPhotoUrl ?? this.driverPhotoUrl,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      speedKmh: speedKmh ?? this.speedKmh,
      headingDegrees: headingDegrees ?? this.headingDegrees,
      engineStatus: engineStatus ?? this.engineStatus,
      engineOnAt: engineOnAt ?? this.engineOnAt,
      engineOffAt: engineOffAt ?? this.engineOffAt,
      directionSense: directionSense ?? this.directionSense,
      operationalStatus: operationalStatus ?? this.operationalStatus,
      currentGeofenceName: currentGeofenceName ?? this.currentGeofenceName,
      lastGeofenceName: lastGeofenceName ?? this.lastGeofenceName,
      lastGeofenceTime: lastGeofenceTime ?? this.lastGeofenceTime,
      dailyMileageKm: dailyMileageKm ?? this.dailyMileageKm,
      yesterdayMileageKm: yesterdayMileageKm ?? this.yesterdayMileageKm,
      weeklyMileageKm: weeklyMileageKm ?? this.weeklyMileageKm,
      monthlyMileageKm: monthlyMileageKm ?? this.monthlyMileageKm,
      odometerKm: odometerKm ?? this.odometerKm,
      sosAlert: sosAlert ?? this.sosAlert,
      doorsOpen: doorsOpen ?? this.doorsOpen,
      address: address ?? this.address,
      lastEventTime: lastEventTime ?? this.lastEventTime,
      lastEventHearbeat: lastEventHearbeat ?? this.lastEventHearbeat,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
