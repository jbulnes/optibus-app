import 'package:flutter/material.dart';
import 'package:satelite_peru_mibus/app_theme.dart';
import 'package:satelite_peru_mibus/presentation/custom_drawer/drawer_user_controller.dart';
import 'package:satelite_peru_mibus/presentation/custom_drawer/home_drawer.dart';
import 'package:satelite_peru_mibus/presentation/screens/fleet/fleet_screen.dart';

/// Contenedor principal con menú lateral deslizable (Drawer) y pantalla de flota en vivo.
class NavigationHomeScreen extends StatefulWidget {
  static const String nameScreen = 'home_screen';

  const NavigationHomeScreen({super.key});

  @override
  State<NavigationHomeScreen> createState() => _NavigationHomeScreenState();
}

class _NavigationHomeScreenState extends State<NavigationHomeScreen> {
  Widget _screenView = const FleetScreen();
  DrawerIndex _drawerIndex = DrawerIndex.HOME;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppTheme.white,
      child: SafeArea(
        top: false,
        bottom: false,
        child: Scaffold(
          backgroundColor: AppTheme.nearlyWhite,
          body: DrawerUserController(
            screenIndex: _drawerIndex,
            drawerWidth: MediaQuery.of(context).size.width * 0.75,
            onDrawerCall: _changeIndex,
            screenView: _screenView,
          ),
        ),
      ),
    );
  }

  void _changeIndex(DrawerIndex nextIndex) {
    if (_drawerIndex == nextIndex) return;
    setState(() {
      _drawerIndex = nextIndex;
      if (_drawerIndex == DrawerIndex.HOME) {
        _screenView = const FleetScreen();
      }
    });
  }
}
