import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:satelite_peru_mibus/core/config/app_environment.dart';
import 'package:satelite_peru_mibus/data/services/auth_service.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/status.dart' as ws_status;

/// Servicio WebSocket en tiempo real conectado a GET /api/v1/ws/telemetry de mi-api-go.
/// Replica el comportamiento de telemetryWsStore.ts (SNAPSHOT, DELTA, ALERT y reconexión con backoff).
class TelemetryWsService with ChangeNotifier {
  static const int _maxReconnectDelaySeconds = 10;

  IOWebSocketChannel? _channel;
  StreamSubscription<dynamic>? _channelSubscription;
  Timer? _reconnectTimer;

  bool _isConnected = false;
  bool _isConnecting = false;
  bool _manualDisconnect = false;
  int _reconnectAttempts = 0;
  int? _lastCompanyId;
  String? _connectionError;

  bool get isConnected => _isConnected;
  bool get isConnecting => _isConnecting;
  String? get connectionError => _connectionError;

  final StreamController<List<Map<String, dynamic>>> _snapshotController =
      StreamController<List<Map<String, dynamic>>>.broadcast();
  final StreamController<Map<String, dynamic>> _deltaController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _alertController =
      StreamController<Map<String, dynamic>>.broadcast();

  /// Stream emitido al recibir un frame SNAPSHOT inicial masivo.
  Stream<List<Map<String, dynamic>>> get snapshotStream => _snapshotController.stream;

  /// Stream emitido en cada actualización incremental DELTA de un vehículo.
  Stream<Map<String, dynamic>> get deltaStream => _deltaController.stream;

  /// Stream emitido al recibir una alerta operativa en tiempo real (ALERT).
  Stream<Map<String, dynamic>> get alertStream => _alertController.stream;

  /// Abre la conexión WebSocket autenticada con el JWT de la sesión activa.
  Future<void> connect({int? companyId}) async {
    final targetCompanyId = companyId ?? _lastCompanyId;
    final companyChanged = targetCompanyId != _lastCompanyId;

    if ((_isConnected || _isConnecting) && !companyChanged) return;
    if (_isConnected || _isConnecting) {
      // Si cambió la empresa activa (ej. SUPERADMIN impersonando otra empresa), reconectar con el nuevo company_id
      await disconnect();
    }

    _lastCompanyId = targetCompanyId;

    final token = await AuthService.getToken();
    if (token == null || token.isEmpty) {
      _connectionError = 'Sesión no disponible para conectar WebSocket.';
      notifyListeners();
      return;
    }

    _manualDisconnect = false;
    _isConnecting = true;
    _connectionError = null;
    notifyListeners();

    try {
      final wsBase = await AppEnvironment.getWsBaseUrl();
      final queryParams = <String, String>{'token': token};
      if (targetCompanyId != null && targetCompanyId > 0) {
        queryParams['company_id'] = targetCompanyId.toString();
      }

      final uri = Uri.parse('$wsBase/ws/telemetry').replace(queryParameters: queryParams);
      debugPrint('[TelemetryWsService] Conectando a $wsBase/ws/telemetry (company_id=$targetCompanyId)');

      _channel = IOWebSocketChannel.connect(
        uri,
        pingInterval: const Duration(seconds: 20),
      );

      await _channel!.ready;

      _isConnected = true;
      _isConnecting = false;
      _reconnectAttempts = 0;
      _connectionError = null;
      debugPrint('[TelemetryWsService] 🟢 Conectado exitosamente (company_id=$targetCompanyId)');
      notifyListeners();

      _channelSubscription = _channel!.stream.listen(
        _handleRawFrame,
        onError: (Object error) {
          debugPrint('[TelemetryWsService] Error en stream WS: $error');
          _handleDisconnect(error.toString());
        },
        onDone: () {
          debugPrint('[TelemetryWsService] Conexión WS cerrada por el servidor.');
          _handleDisconnect(null);
        },
        cancelOnError: true,
      );
    } catch (e) {
      debugPrint('[TelemetryWsService] Fallo al conectar WS: $e');
      _handleDisconnect(e.toString());
    }
  }

  /// Procesa mensajes de texto entrantes (soporta múltiples frames JSON separados por salto de línea).
  void _handleRawFrame(dynamic rawData) {
    if (rawData is! String || rawData.isEmpty) return;

    final lines = rawData.split('\n');
    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;

      try {
        final decoded = jsonDecode(trimmed) as Map<String, dynamic>;
        final type = (decoded['type'] ?? '').toString().toUpperCase();
        final data = decoded['data'];

        if (type == 'SNAPSHOT' && data is List) {
          final items = data
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          if (kDebugMode) {
            debugPrint('[TelemetryWsService] 📦 SNAPSHOT recibido: ${items.length} vehículos');
          }
          _snapshotController.add(items);
        } else if (type == 'DELTA' && data is Map) {
          _deltaController.add(Map<String, dynamic>.from(data));
        } else if (type == 'ALERT' && data is Map) {
          _alertController.add(Map<String, dynamic>.from(data));
        }
      } catch (e) {
        debugPrint('[TelemetryWsService] Error deserializando frame WS: $e');
      }
    }
  }

  void _handleDisconnect(String? errorMessage) {
    _isConnected = false;
    _isConnecting = false;
    if (errorMessage != null) {
      _connectionError = errorMessage;
    }
    _channelSubscription?.cancel();
    _channelSubscription = null;
    _channel = null;
    notifyListeners();

    if (!_manualDisconnect) {
      _scheduleReconnect();
    }
  }

  /// Programa reconexión automática con backoff exponencial (1s -> 2s -> 4s -> 8s -> 10s).
  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    final delaySeconds = min(pow(2, _reconnectAttempts).toInt(), _maxReconnectDelaySeconds);
    _reconnectAttempts++;

    _reconnectTimer = Timer(Duration(seconds: delaySeconds), () async {
      if (_manualDisconnect) return;
      final connectivity = await Connectivity().checkConnectivity();
      final hasNetwork = !connectivity.contains(ConnectivityResult.none);
      if (hasNetwork) {
        await connect(companyId: _lastCompanyId);
      } else {
        _scheduleReconnect();
      }
    });
  }

  /// Cierra de forma limpia la conexión WebSocket y detiene cualquier reconexión pendiente.
  Future<void> disconnect() async {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    await _channelSubscription?.cancel();
    _channelSubscription = null;
    await _channel?.sink.close(ws_status.normalClosure);
    _channel = null;
    _isConnected = false;
    _isConnecting = false;
    _reconnectAttempts = 0;
    notifyListeners();
  }

  @override
  void dispose() {
    disconnect();
    _snapshotController.close();
    _deltaController.close();
    _alertController.close();
    super.dispose();
  }
}
