import 'dart:convert';

import 'package:satelite_peru_mibus/core/utils/date_formatters.dart';

/// Modelo de empresa devuelto por GET /api/v1/companies para la vista de SUPERADMIN.
class Company {
  final int id;
  final String type;
  final String legalName;
  final String tradeName;
  final String identityDocumentType;
  final String identityDocumentNumber;
  final String email;
  final String emailPay;
  final String payContactName;
  final String phonePrimary;
  final String phoneSecondary;
  final String address;
  final String legalRepresentativeName;
  final String legalRepresentativeDocument;
  final bool hasDispatch;
  final int historyRetentionDays;
  final List<String> alertEmailsClient;
  final List<String> alertEmailsAdmin;
  final int activeVehiclesCount;
  final int inactiveVehiclesCount;
  final String contractStartDate;
  final String contractEndDate;

  const Company({
    required this.id,
    this.type = 'PUBLIC_TRANSPORT',
    required this.legalName,
    this.tradeName = '',
    this.identityDocumentType = 'RUC',
    this.identityDocumentNumber = '',
    this.email = '',
    this.emailPay = '',
    this.payContactName = '',
    this.phonePrimary = '',
    this.phoneSecondary = '',
    this.address = '',
    this.legalRepresentativeName = '',
    this.legalRepresentativeDocument = '',
    this.hasDispatch = false,
    this.historyRetentionDays = 180,
    this.alertEmailsClient = const [],
    this.alertEmailsAdmin = const [],
    this.activeVehiclesCount = 0,
    this.inactiveVehiclesCount = 0,
    this.contractStartDate = '',
    this.contractEndDate = '',
  });

  int get totalVehiclesCount => activeVehiclesCount + inactiveVehiclesCount;

  String get displayName => tradeName.isNotEmpty ? tradeName : legalName;

  factory Company.fromJson(Map<String, dynamic> json) {
    return Company(
      id: parseIntSafe(json['id']),
      type: (json['type'] ?? 'PUBLIC_TRANSPORT').toString(),
      legalName: (json['legal_name'] ?? '').toString(),
      tradeName: (json['trade_name'] ?? '').toString(),
      identityDocumentType: (json['identity_document_type'] ?? 'RUC').toString(),
      identityDocumentNumber: (json['identity_document_number'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      emailPay: (json['email_pay'] ?? '').toString(),
      payContactName: (json['pay_contact_name'] ?? '').toString(),
      phonePrimary: (json['phone_primary'] ?? '').toString(),
      phoneSecondary: (json['phone_secondary'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      legalRepresentativeName: (json['legal_representative_name'] ?? '').toString(),
      legalRepresentativeDocument: (json['legal_representative_document'] ?? '').toString(),
      hasDispatch: json['has_dispatch'] == true,
      historyRetentionDays: parseIntSafe(json['history_retention_days'], 180),
      alertEmailsClient: _parseEmailList(json['alert_emails_client']),
      alertEmailsAdmin: _parseEmailList(json['alert_emails_admin']),
      activeVehiclesCount: parseIntSafe(json['active_vehicles_count']),
      inactiveVehiclesCount: parseIntSafe(json['inactive_vehicles_count']),
      contractStartDate: (json['contract_start_date'] ?? '').toString(),
      contractEndDate: (json['contract_end_date'] ?? '').toString(),
    );
  }

  static List<String> _parseEmailList(dynamic raw) {
    if (raw is List) {
      return raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
    }
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
        }
      } catch (_) {}
    }
    return [];
  }
}
