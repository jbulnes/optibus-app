import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:satelite_peru_mibus/app_theme.dart';
import 'package:satelite_peru_mibus/data/services/auth_service.dart';
import 'package:satelite_peru_mibus/data/services/company_service.dart';
import 'package:satelite_peru_mibus/data/services/fleet_service.dart';
import 'package:satelite_peru_mibus/data/services/telemetry_ws_service.dart';
import 'package:satelite_peru_mibus/domain/models/company.dart';

/// Vista exclusiva para SUPERADMIN que lista las empresas (solo lectura)
/// con acciones para simular ingreso (impersonar) y ver detalle de la empresa.
class SuperadminCompaniesScreen extends StatefulWidget {
  static const String routeName = 'superadmin_companies_screen';

  const SuperadminCompaniesScreen({super.key});

  @override
  State<SuperadminCompaniesScreen> createState() => _SuperadminCompaniesScreenState();
}

class _SuperadminCompaniesScreenState extends State<SuperadminCompaniesScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<CompanyService>(context, listen: false).fetchCompanies();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Company> _filterCompanies(List<Company> companies) {
    if (_searchQuery.isEmpty) return companies;
    return companies.where((company) {
      return company.legalName.toLowerCase().contains(_searchQuery) ||
          company.tradeName.toLowerCase().contains(_searchQuery) ||
          company.identityDocumentNumber.toLowerCase().contains(_searchQuery);
    }).toList();
  }

  Future<void> _impersonateCompany(Company company) async {
    final authService = Provider.of<AuthService>(context, listen: false);
    final wsService = Provider.of<TelemetryWsService>(context, listen: false);
    final fleetService = Provider.of<FleetService>(context, listen: false);

    // Reiniciar estado previo de flota y WebSocket antes de entrar a la empresa seleccionada
    await wsService.disconnect();
    fleetService.clearFleet();
    authService.setImpersonatedCompany(company);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Ingresando a ${company.displayName}...'),
        backgroundColor: Colors.green[600],
        duration: const Duration(seconds: 2),
      ),
    );
    context.go('/home');
  }

  Future<void> _handleLogout() async {
    final authService = Provider.of<AuthService>(context, listen: false);
    final wsService = Provider.of<TelemetryWsService>(context, listen: false);
    final fleetService = Provider.of<FleetService>(context, listen: false);
    final companyService = Provider.of<CompanyService>(context, listen: false);

    await wsService.disconnect();
    fleetService.clearFleet();
    companyService.clearCompanies();
    await authService.logout();

    if (mounted) {
      context.go('/login');
    }
  }

  void _showCompanyDetailDialog(Company company, bool isLightMode) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: isLightMode ? Colors.white : const Color(0xFF242526),
        title: Row(
          children: [
            const Icon(Icons.business, color: Color(0xFF4737FF)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                company.displayName,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _detailItem('Razón Social', company.legalName),
              _detailItem('Abreviatura', company.tradeName.isNotEmpty ? company.tradeName : 'N/D'),
              _detailItem(
                'Documento',
                '${company.identityDocumentType}: ${company.identityDocumentNumber}',
              ),
              _detailItem(
                'Unidades',
                '${company.activeVehiclesCount} activas / ${company.inactiveVehiclesCount} inactivas',
              ),
              _detailItem('Correo', company.email.isNotEmpty ? company.email : 'N/D'),
              _detailItem(
                'Teléfono principal',
                company.phonePrimary.isNotEmpty ? company.phonePrimary : 'N/D',
              ),
              if (company.phoneSecondary.isNotEmpty)
                _detailItem('Teléfono secundario', company.phoneSecondary),
              _detailItem('Dirección', company.address.isNotEmpty ? company.address : 'N/D'),
              if (company.legalRepresentativeName.isNotEmpty)
                _detailItem(
                  'Representante Legal',
                  '${company.legalRepresentativeName}'
                      '${company.legalRepresentativeDocument.isNotEmpty ? ' (${company.legalRepresentativeDocument})' : ''}',
                ),
              _detailItem('Módulo de despacho', company.hasDispatch ? 'Habilitado' : 'No habilitado'),
              _detailItem('Retención historial', '${company.historyRetentionDays} días'),
              if (company.alertEmailsClient.isNotEmpty)
                _detailItem('Correos alerta cliente', company.alertEmailsClient.join(', ')),
              if (company.alertEmailsAdmin.isNotEmpty)
                _detailItem('Correos alerta admin', company.alertEmailsAdmin.join(', ')),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cerrar'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext);
              _impersonateCompany(company);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green[600],
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.home, size: 18),
            label: const Text('Simular ingreso'),
          ),
        ],
      ),
    );
  }

  Widget _detailItem(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 14)),
          const Divider(height: 10),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLightMode = MediaQuery.of(context).platformBrightness == Brightness.light;
    final textColor = isLightMode ? Colors.black87 : Colors.white.withOpacity(0.9);
    final subTextColor = isLightMode ? Colors.black54 : Colors.white60;

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: const Color(0xFF4737FF),
        foregroundColor: Colors.white,
        title: const Text('Empresas (Superadmin)'),
        actions: [
          IconButton(
            tooltip: 'Cerrar sesión',
            icon: const Icon(Icons.logout),
            onPressed: _handleLogout,
          ),
        ],
      ),
      backgroundColor: isLightMode ? AppTheme.white : const Color(0xFF18191A),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: isLightMode ? Colors.grey[200] : const Color(0xFF3A3B3C),
                borderRadius: BorderRadius.circular(50),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _searchQuery = value.trim().toLowerCase()),
                style: TextStyle(color: isLightMode ? Colors.black : Colors.white),
                decoration: InputDecoration(
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  prefixIcon: const Icon(Icons.search, color: Colors.grey),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, color: Colors.grey),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  hintText: 'Buscar por razón social, RUC o abreviatura',
                  hintStyle: const TextStyle(fontSize: 13, color: Colors.grey),
                ),
              ),
            ),
          ),
          Expanded(
            child: Consumer<CompanyService>(
              builder: (context, companyService, _) {
                if (companyService.isLoading && companyService.companies.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (companyService.errorMessage != null && companyService.companies.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(companyService.errorMessage!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: companyService.fetchCompanies,
                            child: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final filtered = _filterCompanies(companyService.companies);
                if (filtered.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: companyService.fetchCompanies,
                    child: ListView(
                      children: const [
                        SizedBox(height: 120),
                        Center(child: Text('No se encontraron empresas.')),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: companyService.fetchCompanies,
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final company = filtered[index];
                      return Card(
                        color: isLightMode ? Colors.white : const Color(0xFF242526),
                        elevation: 2,
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          company.legalName,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                            color: textColor,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${company.identityDocumentType}: ${company.identityDocumentNumber}',
                                          style: TextStyle(fontSize: 13, color: subTextColor),
                                        ),
                                      ],
                                    ),
                                  ),
                                  // Acciones: únicamente Simular ingreso (casita) y Ver detalle
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Simular ingreso (Impersonar)',
                                        icon: const Icon(Icons.home, color: Colors.green, size: 24),
                                        onPressed: () => _impersonateCompany(company),
                                      ),
                                      IconButton(
                                        tooltip: 'Ver detalle de empresa',
                                        icon: const Icon(
                                          Icons.visibility,
                                          color: Color(0xFF4737FF),
                                          size: 22,
                                        ),
                                        onPressed: () =>
                                            _showCompanyDetailDialog(company, isLightMode),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const Divider(height: 14),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Row(
                                      children: [
                                        Text(
                                          'Abreviatura: ',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: subTextColor,
                                          ),
                                        ),
                                        Flexible(
                                          child: Text(
                                            company.tradeName.isNotEmpty ? company.tradeName : '-',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold,
                                              color: textColor,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF4737FF).withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.directions_bus,
                                          size: 14,
                                          color: Color(0xFF4737FF),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${company.activeVehiclesCount} unidades',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF4737FF),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
