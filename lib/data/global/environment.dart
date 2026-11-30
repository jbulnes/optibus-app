import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Environment {
  static const String apiUrlPrefKey = "API_URL_PREF";

  static String get defaultApiUrl {
    final raw = (dotenv.env['API_BASE_URL'] ?? 'https://optibus.pe/').trim();
    if (raw.isEmpty) return 'https://optibus.pe/';
    return raw.endsWith('/') ? raw : '$raw/';
  }

  /// Obtiene la URL desde las preferencias almacenadas, o usa la definida en .env.
  static Future<String> get apiUrl async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(apiUrlPrefKey) ?? defaultApiUrl;
  }

  static String get mqttHost {
    final raw = (dotenv.env['MQTT_HOST'] ?? 'satelitem2m.pe').trim();
    return raw.isEmpty ? 'satelitem2m.pe' : raw;
  }

  static int get mqttPort {
    return int.tryParse((dotenv.env['MQTT_PORT'] ?? '1883').trim()) ?? 1883;
  }

  static String get mqttUser {
    return (dotenv.env['MQTT_USER'] ?? '').trim();
  }

  static String get mqttPassword {
    return (dotenv.env['MQTT_PASSWORD'] ?? '').trim();
  }

  static String get API_KEY_MAP {
    return (dotenv.env['GOOGLE_MAPS_API_KEY'] ?? '').trim();
  }

  static String get nominatimReverseUrl {
    final raw = (dotenv.env['NOMINATIM_REVERSE_URL'] ??
            'http://ironmaps.com/nominatim/reverse.php')
        .trim();
    return raw.isEmpty ? 'http://ironmaps.com/nominatim/reverse.php' : raw;
  }

  static String get embedBaseUrl {
    final raw = (dotenv.env['EMBED_BASE_URL'] ?? 'https://mibus.pe/').trim();
    if (raw.isEmpty) return 'https://mibus.pe/';
    return raw.endsWith('/') ? raw : '$raw/';
  }
}
