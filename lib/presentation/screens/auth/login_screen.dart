import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';
import 'package:satelite_peru_mibus/app_theme.dart';
import 'package:satelite_peru_mibus/core/config/app_environment.dart';
import 'package:satelite_peru_mibus/data/global/device_info_helper.dart';
import 'package:satelite_peru_mibus/data/services/auth_service.dart';
import 'package:satelite_peru_mibus/presentation/components/buttons/rounded_button.dart';
import 'package:satelite_peru_mibus/presentation/components/inputs/rounded_input_field.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

/// Pantalla de inicio de sesión móvil conectada a POST /api/v1/auth/login (con is_mobile y device_id).
class LoginScreen extends StatefulWidget {
  static const String routeName = 'login_screen';

  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const String _supportPhone = '51942414926';

  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _rememberCredentials = false;
  String _deviceId = 'Cargando...';
  String _activeApiUrl = '';

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUsername = prefs.getString('saved_username') ?? '';
    final savedPassword = prefs.getString('saved_password') ?? '';
    final uniqueId = await getUniqueId();
    final apiUrl = await AppEnvironment.getApiBaseUrl();

    if (!mounted) return;
    setState(() {
      if (savedUsername.isNotEmpty) {
        _usernameController.text = savedUsername;
      }
      if (savedPassword.isNotEmpty) {
        _passwordController.text = savedPassword;
        _rememberCredentials = true;
      }
      _deviceId = uniqueId;
      _activeApiUrl = apiUrl;
    });
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _openWhatsAppSupport(String message) async {
    final whatsappUri = Uri.parse(
      'https://wa.me/$_supportPhone?text=${Uri.encodeComponent(message)}',
    );
    if (await canLaunchUrl(whatsappUri)) {
      await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir WhatsApp.')),
      );
    }
  }

  Future<void> _handleLogin() async {
    // Cerrar el teclado antes de navegar para evitar errores de desmontaje de EditableText/IME
    FocusManager.instance.primaryFocus?.unfocus();

    final username = _usernameController.text.trim();
    final password = _passwordController.text.trim();

    if (username.isEmpty || password.isEmpty) {
      _showMessage('Ingrese usuario y contraseña.');
      return;
    }

    setState(() => _isLoading = true);

    final authService = Provider.of<AuthService>(context, listen: false);
    final result = await authService.signIn(username, password);

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result == true) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('saved_username', username);
      if (_rememberCredentials) {
        await prefs.setString('saved_password', password);
      } else {
        await prefs.remove('saved_password');
      }
      if (!mounted) return;
      if (authService.isSuperAdmin) {
        context.go('/superadmin-companies');
      } else {
        context.go('/home');
      }
    } else {
      final errorMessage = result is String
          ? result
          : 'No se pudo iniciar sesión. Verifique sus credenciales.';
      _showMessage(errorMessage);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _showServerConfigDialog(bool isLightMode) async {
    String draftUrl = _activeApiUrl;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: isLightMode ? Colors.white : const Color(0xFF242526),
        title: const Text('Configurar servidor API'),
        content: TextFormField(
          initialValue: _activeApiUrl,
          onChanged: (value) => draftUrl = value,
          decoration: const InputDecoration(
            labelText: 'URL Base API (ej. http://localhost:8080)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () async {
              final nextUrl = draftUrl.trim();
              if (nextUrl.isNotEmpty) {
                await AppEnvironment.setCustomApiBaseUrl(nextUrl);
                if (mounted) {
                  setState(() => _activeApiUrl = nextUrl);
                }
              }
              if (dialogContext.mounted) {
                Navigator.pop(dialogContext);
              }
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLightMode = MediaQuery.of(context).platformBrightness == Brightness.light;
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: isLightMode ? AppTheme.white : const Color(0xFF18191A),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  tooltip: 'Configurar servidor',
                  icon: Icon(
                    Icons.settings,
                    color: isLightMode ? Colors.black54 : Colors.white70,
                  ),
                  onPressed: () => _showServerConfigDialog(isLightMode),
                ),
              ),
              SizedBox(height: size.height * 0.04),
              Image.asset('assets/icon/sp.png', height: 110),
              const SizedBox(height: 16),
              Text(
                'OptiBus Mobile',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: isLightMode ? Colors.black87 : Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Monitoreo de flota en tiempo real',
                style: TextStyle(
                  fontSize: 14,
                  color: isLightMode ? Colors.black54 : Colors.white70,
                ),
              ),
              const SizedBox(height: 28),
              RoundedInputField(
                controller: _usernameController,
                hintText: 'Usuario',
                icon: Icons.account_circle,
                onChange: (_) {},
              ),
              RoundedInputField(
                isPassword: true,
                controller: _passwordController,
                hintText: 'Contraseña',
                icon: Icons.lock_person_sharp,
                onChange: (_) {},
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Checkbox(
                    value: _rememberCredentials,
                    activeColor: const Color(0xFF6456FF),
                    onChanged: (value) {
                      setState(() => _rememberCredentials = value ?? false);
                    },
                  ),
                  Text(
                    'Recordar contraseña',
                    style: TextStyle(
                      color: isLightMode ? Colors.black87 : Colors.white70,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _isLoading
                  ? const CircularProgressIndicator(color: Color(0xFF6456FF))
                  : RoundedButton(
                      text: 'INGRESAR',
                      color: const Color(0xFF6456FF),
                      press: _handleLogin,
                    ),
              const SizedBox(height: 24),
              // Tarjeta con el ID único del dispositivo para autorización por soporte
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isLightMode ? Colors.grey.shade100 : const Color(0xFF242526),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isLightMode ? Colors.grey.shade300 : Colors.white12,
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Iconsax.mobile_copy, size: 16, color: Color(0xFF6456FF)),
                        const SizedBox(width: 6),
                        Text(
                          'ID de Dispositivo',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: isLightMode ? Colors.black87 : Colors.white,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _deviceId,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: isLightMode ? Colors.black54 : Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: _deviceId));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('ID de dispositivo copiado.')),
                            );
                          },
                          icon: const Icon(Icons.copy, size: 16),
                          label: const Text('Copiar ID'),
                        ),
                        const SizedBox(width: 8),
                        TextButton.icon(
                          onPressed: () => _openWhatsAppSupport(
                            'Hola, solicito autorizar mi dispositivo en OptiBus. Mi Device ID es: $_deviceId',
                          ),
                          icon: const Icon(Iconsax.whatsapp, size: 18, color: Color(0xFF25D366)),
                          label: const Text('Solicitar acceso'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
