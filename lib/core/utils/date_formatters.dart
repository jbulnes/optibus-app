import 'package:intl/intl.dart';

/// Formatea una marca de tiempo a hora local (HH:mm Hr) o días/horas transcurridas.
String formatElapsedTimestamp(DateTime? timestamp) {
  if (timestamp == null) return '--:--';
  final localTime = timestamp.toLocal();
  final now = DateTime.now();
  final difference = now.difference(localTime);

  if (difference.inDays >= 1) {
    final days = difference.inDays;
    final hours = difference.inHours % 24;
    return '$days D / $hours Hr';
  }
  return '${DateFormat('HH:mm').format(localTime)} Hr';
}

/// Formatea un DateTime a 'HH:mm' en hora local (o '--:--' si es nulo).
String formatHourMinute(DateTime? timestamp) {
  if (timestamp == null) return '--:--';
  return DateFormat('HH:mm').format(timestamp.toLocal());
}

/// Formatea la hora de encendido/apagado del motor en hora local:
/// - Si es de hoy: 'HH:mm'
/// - Si es de ayer o anterior: 'HH:mm dd/MM/yyyy'
String formatEngineTime(DateTime? timestamp) {
  if (timestamp == null) return '--:--';
  final local = timestamp.toLocal();
  final now = DateTime.now();
  final isToday = local.year == now.year &&
      local.month == now.month &&
      local.day == now.day;
  if (isToday) {
    return DateFormat('HH:mm').format(local);
  }
  return DateFormat('HH:mm dd/MM/yyyy').format(local);
}

/// Formatea el tiempo relativo transcurrido desde la última señal GPS/Heartbeat.
String formatRelativeGpsTime(DateTime? timestamp) {
  if (timestamp == null) return 'Sin señal';
  final diff = DateTime.now().difference(timestamp.toLocal());
  if (diff.isNegative || diff.inSeconds < 60) {
    return 'Ahora';
  }
  if (diff.inMinutes < 60) {
    return 'Hace ${diff.inMinutes} min';
  }
  if (diff.inHours < 24) {
    return 'Hace ${diff.inHours} h';
  }
  return 'Hace ${diff.inDays} d';
}

/// Formatea la fecha/hora de la última geozona (Último control):
/// - Si es hoy: solo horas y minutos ('HH:mm').
/// - Si es de ayer hacia atrás: fecha ('dd/MM/yyyy').
String formatLastControlTime(DateTime? timestamp) {
  if (timestamp == null) return '';
  final local = timestamp.toLocal();
  final now = DateTime.now();
  final isToday = local.year == now.year &&
      local.month == now.month &&
      local.day == now.day;
  if (isToday) {
    return DateFormat('HH:mm').format(local);
  }
  return DateFormat('dd/MM/yyyy').format(local);
}

const List<String> _spanishMonthsShort = [
  'Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun',
  'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic',
];

/// Formatea un timestamp como '18 Dic · 23:06 Hr' en hora local.
String formatDayMonthHour(DateTime? timestamp) {
  if (timestamp == null) return '--:--';
  final local = timestamp.toLocal();
  final month = _spanishMonthsShort[local.month - 1];
  final hhmm = DateFormat('HH:mm').format(local);
  return '${local.day} $month · $hhmm Hr';
}

/// Parsea de forma segura un timestamp ISO/RFC3339 o SQL a DateTime local.
DateTime? parseDateTimeSafe(dynamic raw) {
  if (raw == null) return null;
  if (raw is DateTime) return raw.toLocal();
  final text = raw.toString().trim();
  if (text.isEmpty) return null;
  return DateTime.tryParse(text)?.toLocal();
}

/// Convierte de forma segura un valor dinámico (num o String) a double.
double parseDoubleSafe(dynamic raw, [double fallback = 0.0]) {
  if (raw == null) return fallback;
  if (raw is num) return raw.toDouble();
  return double.tryParse(raw.toString()) ?? fallback;
}

/// Convierte de forma segura un valor dinámico (num o String) a int.
int parseIntSafe(dynamic raw, [int fallback = 0]) {
  if (raw == null) return fallback;
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  return int.tryParse(raw.toString()) ?? fallback;
}
