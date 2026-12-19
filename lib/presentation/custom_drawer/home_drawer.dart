import 'dart:io';

import 'package:flutter_platform_widgets/flutter_platform_widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:satelite_peru_mibus/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:satelite_peru_mibus/data/services/auth_service.dart';
import 'package:satelite_peru_mibus/data/services/fleet_service.dart';
import 'package:satelite_peru_mibus/data/services/telemetry_ws_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:pdfx/pdfx.dart';

class HomeDrawer extends StatefulWidget {
  const HomeDrawer(
      {Key? key,
      this.screenIndex,
      this.iconAnimationController,
      this.callBackIndex})
      : super(key: key);

  final AnimationController? iconAnimationController;
  final DrawerIndex? screenIndex;
  final Function(DrawerIndex)? callBackIndex;

  @override
  _HomeDrawerState createState() => _HomeDrawerState();
}

class _HomeDrawerState extends State<HomeDrawer> {
  List<DrawerList>? drawerList;
  @override
  void initState() {
    setDrawerListArray();
    super.initState();
  }

  void setDrawerListArray() {
    drawerList = <DrawerList>[
      DrawerList(
        index: DrawerIndex.HOME,
        labelName: 'Inicio',
        icon: Icon(Icons.home),
      ),
      DrawerList(
        index: DrawerIndex.Instructions,
        labelName: 'Instrucciones',
        icon: Icon(Icons.info_outline_rounded, color: Colors.deepPurple),
      ),
      DrawerList(
        index: DrawerIndex.WhatsApp,
        labelName: 'Soporte WhatsApp',
        icon: const Icon(
                  Iconsax.whatsapp,
                  color: Color(0xFF25D366),
                  size: 20,
                ),
      ),
      // DrawerList(
      //   index: DrawerIndex.Help,
      //   labelName: 'Historial',
      //   // isAssetsImage: true,
      //   // imageName: 'assets/images/supportIcon.png',
      //   icon: Icon(Icons.history),
      // ),
      // DrawerList(
      //   index: DrawerIndex.FeedBack,
      //   labelName: 'Reporte Avanzado',
      //   icon: Icon(Icons.file_copy),
      // ),
      // DrawerList(
      //   index: DrawerIndex.Invite,
      //   labelName: 'Invite Friend',
      //   icon: Icon(Icons.group),
      // ),
      // DrawerList(
      //   index: DrawerIndex.Share,
      //   labelName: 'Rate the app',
      //   icon: Icon(Icons.share),
      // ),
      // DrawerList(
      //   index: DrawerIndex.About,
      //   labelName: 'About Us',
      //   icon: Icon(Icons.info),
      // ),
    ];
  }

  File? _image;
  final ImagePicker _picker = ImagePicker();

  Future<void> _showBottomSheet(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      builder: (BuildContext bc) {
        return SafeArea(
          child: Wrap(
            children: <Widget>[
              ListTile(
                leading: Icon(Icons.photo_camera),
                title: Text('Abrir Cámara'),
                onTap: () {
                  _pickImage(ImageSource.camera);
                  Navigator.of(context).pop();
                },
              ),
              ListTile(
                leading: Icon(Icons.photo_library),
                title: Text('Abrir Galería'),
                onTap: () {
                  _pickImage(ImageSource.gallery);
                  Navigator.of(context).pop();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> navigationtoScreen(DrawerIndex indexScreen) async {
    if (indexScreen == DrawerIndex.WhatsApp) {
      // Configuración de WhatsApp
      const String phoneNumber = "51942414926"; // Con código de país
      const String message = "Necesito ayuda con el app de Optibus";
      final Uri whatsappUri = Uri.parse(
        "https://wa.me/$phoneNumber?text=${Uri.encodeComponent(message)}"
      );
      if (await canLaunchUrl(whatsappUri)) {
        await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);
      } else {
        print("No se pudo abrir WhatsApp");
      }
    } else if (indexScreen == DrawerIndex.Instructions) {
      // Navegar a la pantalla de instrucciones
      Navigator.of(context).push(
        MaterialPageRoute(builder: (context) => InstructionsScreen()),
      );
    } else {
      widget.callBackIndex!(indexScreen);
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    final pickedFile = await _picker.pickImage(source: source);

    if (pickedFile != null) {
      setState(() {
        _image = File(pickedFile.path);
      });

      // Aquí puedes guardar la imagen en el almacenamiento local
      // usando paquetes como path_provider si es necesario.
    }
  }

  Future<void> _logoutInApp() async {
    final wsService = Provider.of<TelemetryWsService>(context, listen: false);
    final fleetService = Provider.of<FleetService>(context, listen: false);
    final authService = Provider.of<AuthService>(context, listen: false);

    await wsService.disconnect();
    fleetService.clearFleet();
    await authService.logout();
    _deleteUserPassword();

    if (mounted) {
      context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<AuthService>(context, listen: true);
    final email = authService.email;

    var brightness = MediaQuery.of(context).platformBrightness;
    bool isLightMode = brightness == Brightness.light;

    return Scaffold(
      backgroundColor: isLightMode == true ? AppTheme.white : Color(0xff18191A),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.start,
        children: <Widget>[
          Container(
            decoration: BoxDecoration(
              image: DecorationImage(
                image: AssetImage('assets/app/costa_verde.jpg'),
                // image: NetworkImage(
                //   'https://blog.sebastiano.dev/content/images/2019/07/1_l3wujEgEKOecwVzf_dqVrQ.jpeg',
                // ),
                fit: BoxFit.cover,
              ),
            ),
            width: double.infinity,
            padding: const EdgeInsets.only(top: 100.0),
            child: Container(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.start,
                children: <Widget>[
                  AnimatedBuilder(
                    animation: widget.iconAnimationController!,
                    builder: (BuildContext context, Widget? child) {
                      return ScaleTransition(
                        scale: AlwaysStoppedAnimation<double>(1.0 -
                            (widget.iconAnimationController!.value) * 0.2),
                        child: RotationTransition(
                          turns: AlwaysStoppedAnimation<double>(
                              Tween<double>(begin: 0.0, end: 24.0)
                                      .animate(
                                        CurvedAnimation(
                                            parent:
                                                widget.iconAnimationController!,
                                            curve: Curves.fastOutSlowIn),
                                      )
                                      .value /
                                  360),
                          child: GestureDetector(
                            onTap: () {
                              _showBottomSheet(context);
                            },
                            child: Container(
                              height: 120,
                              width: 120,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: <BoxShadow>[
                                  BoxShadow(
                                      color: Colors.grey.withOpacity(0.6),
                                      offset: const Offset(2.0, 4.0),
                                      blurRadius: 8),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: const BorderRadius.all(
                                    Radius.circular(60.0)),
                                child: _image == null
                                    ? Image.asset(
                                        // 'assets/images/userImage.png',
                                        'assets/images/supportIcon.png',
                                      ) // Imagen por defecto
                                    : Image.file(_image!,
                                        fit: BoxFit
                                            .cover), // Imagen seleccionada
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 8, left: 4),
                    child: Text(
                      '${email ?? ''}',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: isLightMode ? AppTheme.white : AppTheme.white,
                        fontSize: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 1),
          Divider(
            height: 1,
            color: AppTheme.grey.withOpacity(0.6),
          ),
          Expanded(
            child: ListView.builder(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.all(0.0),
              itemCount: drawerList?.length,
              itemBuilder: (BuildContext context, int index) {
                return inkwell(drawerList![index], isLightMode);
              },
            ),
          ),
          Divider(
            height: 1,
            color: AppTheme.grey.withOpacity(0.6),
          ),
          Column(
            children: <Widget>[
              ListTile(
                title: Text(
                  'Salir',
                  style: TextStyle(
                    fontFamily: AppTheme.fontName,
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                    color:
                        isLightMode == true ? AppTheme.darkText : Colors.white,
                  ),
                  textAlign: TextAlign.left,
                ),
                trailing: const Icon(
                  Icons.power_settings_new,
                  color: Colors.red,
                ),
                onTap: () {
                  _showLogoutConfirmationDialog(context);
                },
              ),
              SizedBox(
                height: MediaQuery.of(context).padding.bottom,
              )
            ],
          ),
        ],
      ),
    );
  }

  void _showLogoutConfirmationDialog(BuildContext context) {
    if (widget.iconAnimationController != null) {
      final isLightMode =
          MediaQuery.of(context).platformBrightness == Brightness.light;
      showDialog<void>(
        context: context,
        builder: (BuildContext dialogContext) {
          return AlertDialog(
            backgroundColor: isLightMode ? Colors.white : const Color(0xFF242526),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDC2626).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.power_settings_new,
                    color: Color(0xFFDC2626),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'Confirmación',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: isLightMode ? const Color(0xFF0F172A) : Colors.white,
                  ),
                ),
              ],
            ),
            content: Text(
              '¿Realmente desea cerrar sesión?',
              style: TextStyle(
                fontSize: 14.5,
                color: isLightMode ? const Color(0xFF334155) : Colors.white70,
              ),
            ),
            actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            actions: <Widget>[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: isLightMode
                            ? const Color(0xFF334155)
                            : Colors.white,
                        side: BorderSide(
                          color: isLightMode
                              ? const Color(0xFFCBD5E1)
                              : Colors.white24,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () {
                        dialogContext.pop();
                      },
                      child: const Text(
                        'Cancelar',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFDC2626),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () {
                        dialogContext.pop();
                        _logoutInApp();
                      },
                      child: const Text(
                        'Cerrar sesión',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      );
    }
  }

  void _deleteUserPassword() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove('passwordTemp');
  }

  Widget inkwell(DrawerList listData, isLightMode) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        splashColor: Colors.grey.withOpacity(0.1),
        highlightColor: Colors.transparent,
        onTap: () {
          navigationtoScreen(listData.index!);
        },
        child: Stack(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.only(top: 8.0, bottom: 8.0),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 6.0,
                    height: 46.0,
                    decoration: BoxDecoration(
                      color: widget.screenIndex == listData.index
                          ? Colors.blue
                          : Colors.transparent,
                      borderRadius: new BorderRadius.only(
                        topLeft: Radius.circular(0),
                        topRight: Radius.circular(16),
                        bottomLeft: Radius.circular(0),
                        bottomRight: Radius.circular(16),
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.all(4.0),
                  ),
                  listData.isAssetsImage
                      ? Container(
                          width: 24,
                          height: 24,
                          child: Image.asset(
                            listData.imageName,
                            color: widget.screenIndex == listData.index
                                ? Colors.blue
                                : isLightMode
                                    ? AppTheme.nearlyBlack
                                    : Colors.white,
                          ),
                        )
                      : Icon(listData.icon?.icon,
                          color: widget.screenIndex == listData.index
                              ? Colors.blue
                              : isLightMode
                                  ? AppTheme.nearlyBlack
                                  : AppTheme.grey),
                  const Padding(
                    padding: EdgeInsets.all(4.0),
                  ),
                  Text(
                    listData.labelName,
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 16,
                      color: isLightMode ? Colors.black : Colors.white,
                    ),
                    textAlign: TextAlign.left,
                  ),
                ],
              ),
            ),
            widget.screenIndex == listData.index
                ? AnimatedBuilder(
                    animation: widget.iconAnimationController!,
                    builder: (BuildContext context, Widget? child) {
                      return Transform(
                        transform: Matrix4.translationValues(
                          (MediaQuery.of(context).size.width * 0.75 - 64) *
                              (1.0 -
                                  widget.iconAnimationController!.value -
                                  1.0),
                          0.0,
                          0.0,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.only(top: 8, bottom: 8),
                          child: Container(
                            width:
                                MediaQuery.of(context).size.width * 0.75 - 64,
                            height: 46,
                            decoration: BoxDecoration(
                              color: Colors.blue.withOpacity(0.2),
                              borderRadius: new BorderRadius.only(
                                topLeft: Radius.circular(0),
                                topRight: Radius.circular(28),
                                bottomLeft: Radius.circular(0),
                                bottomRight: Radius.circular(28),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  )
                : const SizedBox()
          ],
        ),
      ),
    );
  }

}

enum DrawerIndex {
  HOME,
  FeedBack,
  Help,
  Share,
  About,
  Invite,
  Testing,
  WhatsApp,
  Instructions,
}



class InstructionsScreen extends StatefulWidget {
  @override
  State<InstructionsScreen> createState() => _InstructionsScreenState();
}

class _InstructionsScreenState extends State<InstructionsScreen> {
  final String youtubeUrl = "https://www.youtube.com/watch?v=ic4reTGJ9wM";
  final Color mainBlue = const Color(0Xff4737FF);

  // Ya no necesitamos inicializar controladores aquí para el PDF 
  // ya que lo hacemos dinámicamente en el diálogo para evitar errores.

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Centro de Ayuda", style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: mainBlue,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Header con bienvenida
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
              decoration: BoxDecoration(
                color: mainBlue,
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(30),
                  bottomRight: Radius.circular(30),
                ),
              ),
              child: Column(
                children: const [
                  Icon(Icons.auto_stories, size: 60, color: Colors.white),
                  SizedBox(height: 16),
                  Text(
                    "¡Bienvenido!",
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  SizedBox(height: 8),
                  Text(
                    "Aquí encontrarás todo lo necesario para dominar la plataforma.",
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, color: Colors.white70),
                  ),
                ],
              ),
            ),
            
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Recursos disponibles",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  
                  // Opción 1: Manual PDF
                  _buildOptionCard(
                    context: context,
                    title: "Manual de Usuario",
                    subtitle: "Lee detalladamente las funciones y configuraciones en formato PDF.",
                    icon: Icons.picture_as_pdf,
                    iconColor: Colors.redAccent,
                    onTap: () => _showPdfDialog(context),
                  ),
                  
                  const SizedBox(height: 16),
                  
                  // Opción 2: Video Tutorial
                  _buildOptionCard(
                    context: context,
                    title: "Video Tutorial",
                    subtitle: "Aprende visualmente con un video de cómo usar la plataforma paso a paso.",
                    icon: Icons.play_circle_fill,
                    iconColor: mainBlue,
                    onTap: () => _showYoutubeDialog(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Widget auxiliar para crear tarjetas de opciones modernas
  Widget _buildOptionCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 30),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }

  void _showPdfDialog(BuildContext context) {
    // Creamos el controlador JUSTO ANTES de mostrar el diálogo
    final PdfControllerPinch tempPdfController = PdfControllerPinch(
      document: PdfDocument.openAsset('assets/pdfs/manual_usuario.pdf'),
    );

    showDialog(
      context: context,
      builder: (context) => Dialog(
        insetPadding: EdgeInsets.all(10),
        child: Container(
          width: double.infinity,
          height: MediaQuery.of(context).size.height * 0.85,
          child: Column(
            children: [
              AppBar(
                title: Text("Manual de Usuario"),
                backgroundColor: mainBlue,
                foregroundColor: Colors.white,
                actions: [
                  IconButton(
                    icon: Icon(Icons.close), 
                    onPressed: () {
                      // Cerramos el controlador al cerrar el diálogo
                      tempPdfController.dispose();
                      Navigator.pop(context);
                    }
                  )
                ],
              ),
              Expanded(
                child: PdfViewPinch(
                  controller: tempPdfController,
                ),
              ),
            ],
          ),
        ),
      ),
    ).then((_) {
      // Esto asegura que si el usuario toca fuera del diálogo para cerrar,
      // el controlador también se libere.
      tempPdfController.dispose();
    });
  }

  void _showYoutubeDialog(BuildContext context) {
    final Uri? parsedUri = Uri.tryParse(youtubeUrl);
    final String videoId = parsedUri?.queryParameters['v'] ??
        (parsedUri?.pathSegments.isNotEmpty == true
            ? parsedUri!.pathSegments.last
            : youtubeUrl);

    final String embedHtml = '''
<!DOCTYPE html>
<html>
  <head>
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <style>
      html, body { margin: 0; padding: 0; width: 100%; height: 100%; background: #000; overflow: hidden; }
      iframe { width: 100%; height: 100%; border: 0; }
    </style>
  </head>
  <body>
    <iframe
      src="https://www.youtube-nocookie.com/embed/$videoId?playsinline=1&rel=0&modestbranding=1"
      title="Video Tutorial"
      referrerpolicy="strict-origin-when-cross-origin"
      allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; fullscreen"
      allowfullscreen>
    </iframe>
  </body>
</html>
''';

    final WebViewController webController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..loadHtmlString(embedHtml, baseUrl: 'https://www.youtube-nocookie.com');

    showDialog(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(10),
        child: Container(
          width: double.infinity,
          color: Colors.black,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppBar(
                title: const Text("Video Tutorial"),
                backgroundColor: mainBlue,
                foregroundColor: Colors.white,
                actions: [
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  )
                ],
              ),
              AspectRatio(
                aspectRatio: 16 / 9,
                child: WebViewWidget(controller: webController),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DrawerList {
  DrawerList({
    this.isAssetsImage = false,
    this.labelName = '',
    this.icon,
    this.index,
    this.imageName = '',
  });

  String labelName;
  Icon? icon;
  bool isAssetsImage;
  String imageName;
  DrawerIndex? index;
}
