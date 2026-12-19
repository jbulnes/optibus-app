import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:jwt_decoder/jwt_decoder.dart';
import 'package:satelite_peru_mibus/core/config/app_environment.dart';
import 'package:satelite_peru_mibus/data/global/device_info_helper.dart';
import 'package:satelite_peru_mibus/domain/models/auth_user.dart';
import 'package:satelite_peru_mibus/domain/models/company.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Estados posibles de la sesión de autenticación.
enum AuthStatus { checking, authenticated, unauthenticated }

/// Servicio encargado de la autenticación JWT contra mi-api-go (POST /api/v1/auth/login).
class AuthService with ChangeNotifier {
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();
  static const String _tokenKey = 'jwt_token';

  AuthUser? currentUser;
  AuthStatus authStatus = AuthStatus.checking;

  bool _isAuthenticating = false;
  bool get isAuthenticating => _isAuthenticating;

  String? _email;
  String? get email => currentUser?.email.isNotEmpty == true ? currentUser!.email : _email;

  int? _companyId;
  int? get companyId => currentUser?.companyId ?? _companyId;

  String? _role;
  String? get role => currentUser?.role ?? _role;

  /// Empresa seleccionada por el SUPERADMIN al simular ingreso (impersonación).
  Company? _impersonatedCompany;
  Company? get impersonatedCompany => _impersonatedCompany;

  /// Indica si el usuario autenticado posee perfil SUPERADMIN.
  bool get isSuperAdmin => (role ?? '').trim().toUpperCase() == 'SUPERADMIN';

  /// Indica si el usuario autenticado posee perfil SOCIO.
  bool get isSocio => (role ?? '').trim().toUpperCase() == 'SOCIO';

  /// ID de empresa efectivo: prioriza la empresa impersonada por SUPERADMIN.
  int? get activeCompanyId => _impersonatedCompany?.id ?? companyId;

  /// Nombre visible de la empresa activa (impersonada o asignada al usuario).
  String get activeCompanyName {
    if (_impersonatedCompany != null) return _impersonatedCompany!.displayName;
    return currentUser?.companyName ?? '';
  }

  /// Establece o limpia la empresa que el SUPERADMIN está simulando.
  void setImpersonatedCompany(Company? company) {
    _impersonatedCompany = company;
    notifyListeners();
  }

  /// Construye headers HTTP autenticados incluyendo X-Company-ID cuando aplica.
  static Future<Map<String, String>> buildAuthHeaders({int? companyId}) async {
    final token = await getToken();
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
    if (companyId != null && companyId > 0) {
      headers['X-Company-ID'] = companyId.toString();
    }
    return headers;
  }

  void _setAuthenticating(bool value) {
    _isAuthenticating = value;
    notifyListeners();
  }

  /// Obtiene el token JWT persistido en almacenamiento seguro.
  static Future<String?> getToken() async {
    return _secureStorage.read(key: _tokenKey);
  }

  /// Elimina el token JWT del almacenamiento seguro.
  static Future<void> deleteToken() async {
    await _secureStorage.delete(key: _tokenKey);
  }

  /// Inicia sesión contra POST /api/v1/auth/login enviando is_mobile=true y device_id.
  /// Retorna `true` si el login fue exitoso, o un mensaje de error legible si falló.
  Future<dynamic> signIn(String username, String password) async {
    _setAuthenticating(true);
    try {
      final deviceId = await getUniqueId();
      final baseUrl = await AppEnvironment.getApiBaseUrl();
      final uri = Uri.parse('$baseUrl/auth/login');

      final payload = {
        'username': username.trim(),
        'password': password,
        'is_mobile': true,
        'device_id': deviceId,
      };

      final response = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode(payload),
      );

      _setAuthenticating(false);

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 200 && decoded['success'] == true) {
        final data = decoded['data'] as Map<String, dynamic>?;
        final token = data?['token']?.toString() ?? '';
        if (token.isEmpty || data == null) {
          return 'El servidor no devolvió un token de sesión válido.';
        }

        currentUser = AuthUser.fromLoginData(data);
        _email = currentUser!.email;
        _companyId = currentUser!.companyId;
        _role = currentUser!.role;
        authStatus = AuthStatus.authenticated;

        await _secureStorage.write(key: _tokenKey, value: token);
        await _persistUserMetadata(
          email: currentUser!.email,
          companyId: currentUser!.companyId,
          userId: currentUser!.id,
          role: currentUser!.role,
        );

        notifyListeners();
        return true;
      }

      // Extraer mensaje de error estructurado de mi-api-go (ej. DEVICE_NOT_AUTHORIZED)
      final errorObj = decoded['error'];
      if (errorObj is Map<String, dynamic> && errorObj['message'] != null) {
        return errorObj['message'].toString();
      }
      return decoded['message']?.toString() ?? 'Credenciales incorrectas.';
    } catch (e) {
      _setAuthenticating(false);
      debugPrint('[AuthService] Error en signIn: $e');
      return 'No se pudo conectar con el servidor. Verifique su conexión.';
    }
  }

  /// Verifica si existe un JWT vigente y lo valida contra GET /api/v1/auth/verify-session.
  Future<bool> isLoggedIn() async {
    try {
      final token = await getToken();
      if (token == null || token.isEmpty) {
        authStatus = AuthStatus.unauthenticated;
        notifyListeners();
        return false;
      }

      if (JwtDecoder.isExpired(token)) {
        await logout(notifyBackend: false);
        return false;
      }

      // Recuperar metadatos locales para hidratar el estado inmediatamente
      final prefs = await SharedPreferences.getInstance();
      _email = prefs.getString('user_email');
      _companyId = prefs.getInt('user_company_id');
      _role = prefs.getString('user_role');

      // Verificar vigencia real contra mi-api-go (token no revocado)
      final baseUrl = await AppEnvironment.getApiBaseUrl();
      final uri = Uri.parse('$baseUrl/auth/verify-session');
      final response = await http.get(
        uri,
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        authStatus = AuthStatus.authenticated;
        notifyListeners();
        return true;
      }

      await logout(notifyBackend: false);
      return false;
    } catch (e) {
      debugPrint('[AuthService] Error validando sesión: $e');
      // Si no hay red momentáneamente pero el JWT local no ha expirado, permitir acceso
      final token = await getToken();
      if (token != null && token.isNotEmpty && !JwtDecoder.isExpired(token)) {
        authStatus = AuthStatus.authenticated;
        notifyListeners();
        return true;
      }
      await logout(notifyBackend: false);
      return false;
    }
  }

  /// Cierra la sesión localmente y revoca el token en POST /api/v1/auth/logout.
  Future<void> logout({bool notifyBackend = true}) async {
    try {
      if (notifyBackend) {
        final token = await getToken();
        if (token != null && token.isNotEmpty) {
          final baseUrl = await AppEnvironment.getApiBaseUrl();
          await http.post(
            Uri.parse('$baseUrl/auth/logout'),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          );
        }
      }
    } catch (e) {
      debugPrint('[AuthService] Error en logout remoto: $e');
    } finally {
      await deleteToken();
      currentUser = null;
      _impersonatedCompany = null;
      _email = null;
      _companyId = null;
      _role = null;
      authStatus = AuthStatus.unauthenticated;
      notifyListeners();
    }
  }

  Future<void> _persistUserMetadata({
    required String email,
    required int companyId,
    required int userId,
    required String role,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_email', email);
    await prefs.setInt('user_company_id', companyId);
    await prefs.setInt('user_id', userId);
    await prefs.setString('user_role', role);
  }
}
