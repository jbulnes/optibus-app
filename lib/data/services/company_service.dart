import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:satelite_peru_mibus/core/config/app_environment.dart';
import 'package:satelite_peru_mibus/data/services/auth_service.dart';
import 'package:satelite_peru_mibus/domain/models/company.dart';

/// Servicio de solo lectura para listar empresas activas en la vista exclusiva de SUPERADMIN.
class CompanyService with ChangeNotifier {
  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  List<Company> _companies = [];
  List<Company> get companies => _companies;

  /// Consulta GET /api/v1/companies?include_deleted=false sin X-Company-ID para listar todas las empresas.
  Future<void> fetchCompanies() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final token = await AuthService.getToken();
      if (token == null || token.isEmpty) {
        _companies = [];
        return;
      }

      final baseUrl = await AppEnvironment.getApiBaseUrl();
      final uri = Uri.parse('$baseUrl/companies').replace(
        queryParameters: {'include_deleted': 'false'},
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

        _companies = rawList
            .whereType<Map>()
            .map((item) => Company.fromJson(Map<String, dynamic>.from(item)))
            .toList()
          ..sort((a, b) => a.legalName.toLowerCase().compareTo(b.legalName.toLowerCase()));
      } else {
        _errorMessage = 'No se pudo cargar el listado de empresas (${response.statusCode}).';
      }
    } catch (e) {
      debugPrint('[CompanyService] Error cargando empresas: $e');
      _errorMessage = 'Error de conexión al obtener las empresas.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Limpia la lista de empresas en memoria al cerrar sesión.
  void clearCompanies() {
    _companies = [];
    _errorMessage = null;
    notifyListeners();
  }
}
