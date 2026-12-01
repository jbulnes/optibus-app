import 'package:satelite_peru_mibus/core/utils/date_formatters.dart';

/// Representa la sesión del usuario autenticado contra mi-api-go.
class AuthUser {
  final int id;
  final String firstName;
  final String lastName;
  final String username;
  final String email;
  final String role;
  final int companyId;
  final String companyName;
  final String photoUrl;
  final List<int> accessibleRouteIds;
  final List<String> allowedMapProviders;
  final List<String> allowedDeviceIds;
  final String token;

  const AuthUser({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.username,
    required this.email,
    required this.role,
    required this.companyId,
    required this.companyName,
    required this.photoUrl,
    required this.accessibleRouteIds,
    required this.allowedMapProviders,
    required this.allowedDeviceIds,
    required this.token,
  });

  String get fullName => '$firstName $lastName'.trim();

  factory AuthUser.fromLoginData(Map<String, dynamic> data) {
    final userMap = (data['user'] as Map<String, dynamic>?) ?? {};
    final routesRaw = (userMap['accessible_route_ids'] as List<dynamic>?) ?? [];
    final mapsRaw = (userMap['allowed_map_providers'] as List<dynamic>?) ?? [];
    final devicesRaw = (userMap['allowed_device_ids'] as List<dynamic>?) ?? [];

    return AuthUser(
      id: parseIntSafe(userMap['id']),
      firstName: (userMap['first_name'] ?? '').toString(),
      lastName: (userMap['last_name'] ?? '').toString(),
      username: (userMap['username'] ?? '').toString(),
      email: (userMap['email'] ?? '').toString(),
      role: (userMap['role'] ?? '').toString().toUpperCase(),
      companyId: parseIntSafe(userMap['company_id']),
      companyName: (data['companyName'] ?? data['companyAbbreviation'] ?? '').toString(),
      photoUrl: (userMap['photo_url'] ?? '').toString(),
      accessibleRouteIds: routesRaw.map((e) => parseIntSafe(e)).toList(),
      allowedMapProviders: mapsRaw.map((e) => e.toString()).toList(),
      allowedDeviceIds: devicesRaw.map((e) => e.toString()).toList(),
      token: (data['token'] ?? '').toString(),
    );
  }
}
