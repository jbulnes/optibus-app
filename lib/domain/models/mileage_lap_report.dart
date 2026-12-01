/// Tipos de período soportados para el reporte de kilometraje y vueltas.
enum ReportPeriodType { day, week, month }

/// Resultado consolidado del reporte combinando /api/v1/reports/mileage y /api/v1/reports/daily-laps.
class MileageLapReport {
  final int vehicleId;
  final String licensePlate;
  final String internalCode;
  final String startDate;
  final String endDate;
  final double totalKm;
  final double totalLaps;
  final ReportPeriodType periodType;

  const MileageLapReport({
    required this.vehicleId,
    required this.licensePlate,
    required this.internalCode,
    required this.startDate,
    required this.endDate,
    required this.totalKm,
    required this.totalLaps,
    required this.periodType,
  });
}
