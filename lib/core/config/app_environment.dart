import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Configuración centralizada de entorno para la aplicación móvil OptiBus.
/// Mantiene el mismo formato de .env que mi-frontend-vue (sin /api/v1),
/// agregando /api/v1 automáticamente y traduciendo localhost -> 10.0.2.2 en emuladores Android.
class AppEnvironment {
  static const String _savedApiUrlKey = 'API_BASE_URL_OVERRIDE';
  static const String _apiVersionSuffix = '/api/v1';

  static bool? _cachedIsAndroidEmulator;

  /// URL raíz del backend REST definida en .env (ej. http://localhost:8080).
  static String get rawApiHost {
    final raw = dotenv.env['API_BASE_URL'] ?? 'http://localhost:8080';
    return _stripTrailingSlash(raw.trim());
  }

  /// URL raíz del backend WebSocket definida en .env (ej. ws://localhost:8080).
  static String get rawWsHost {
    final raw = dotenv.env['WS_BASE_URL'] ?? _deriveWsUrl(rawApiHost);
    return _stripTrailingSlash(raw.trim());
  }

  /// Resuelve la URL base REST lista para consumir endpoints (incluye /api/v1).
  static Future<String> getApiBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_savedApiUrlKey);
    final baseHost = (saved != null && saved.trim().isNotEmpty)
        ? _stripTrailingSlash(saved.trim())
        : rawApiHost;

    final resolvedHost = await _resolveEmulatorHost(baseHost);
    return _ensureApiV1(resolvedHost);
  }

  /// Resuelve la URL base WebSocket lista para conectar a /ws/telemetry (incluye /api/v1).
  static Future<String> getWsBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_savedApiUrlKey);
    final baseHost = (saved != null && saved.trim().isNotEmpty)
        ? _deriveWsUrl(_stripTrailingSlash(saved.trim()))
        : rawWsHost;

    final resolvedHost = await _resolveEmulatorHost(baseHost);
    return _ensureApiV1(resolvedHost);
  }

  /// Guarda una URL REST personalizada desde el selector del login.
  static Future<void> setCustomApiBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_savedApiUrlKey, _stripTrailingSlash(url.trim()));
  }

  /// Traduce localhost/127.0.0.1 a 10.0.2.2 únicamente cuando corre en un emulador Android.
  static Future<String> _resolveEmulatorHost(String url) async {
    if (kIsWeb || !Platform.isAndroid) return url;
    final isEmulator = await _isAndroidEmulator();
    if (!isEmulator) return url;

    return url
        .replaceFirst('://localhost', '://10.0.2.2')
        .replaceFirst('://127.0.0.1', '://10.0.2.2');
  }

  static Future<bool> _isAndroidEmulator() async {
    if (_cachedIsAndroidEmulator != null) return _cachedIsAndroidEmulator!;
    try {
      final androidInfo = await DeviceInfoPlugin().androidInfo;
      _cachedIsAndroidEmulator = !androidInfo.isPhysicalDevice;
    } catch (_) {
      _cachedIsAndroidEmulator = false;
    }
    return _cachedIsAndroidEmulator!;
  }

  static String _ensureApiV1(String url) {
    final clean = _stripTrailingSlash(url);
    if (clean.endsWith(_apiVersionSuffix)) return clean;
    return '$clean$_apiVersionSuffix';
  }

  static String _stripTrailingSlash(String value) {
    return value.endsWith('/') ? value.substring(0, value.length - 1) : value;
  }

  static String _deriveWsUrl(String httpUrl) {
    if (httpUrl.startsWith('https://')) {
      return httpUrl.replaceFirst('https://', 'wss://');
    }
    if (httpUrl.startsWith('http://')) {
      return httpUrl.replaceFirst('http://', 'ws://');
    }
    return httpUrl;
  }
}
