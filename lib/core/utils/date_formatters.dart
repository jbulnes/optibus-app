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
