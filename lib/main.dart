import 'package:flutter/material.dart';

import 'core/auth/auth_controller.dart';
import 'core/theme/bee2bix_theme.dart';
import 'screens/auth/login_screen.dart';
import 'screens/landing/landing_screen.dart';
import 'screens/shell/shop_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Bee2BixShopApp());
}

class Bee2BixShopApp extends StatefulWidget {
  const Bee2BixShopApp({super.key, this.authController});

  final AuthController? authController;

  @override
  State<Bee2BixShopApp> createState() => _Bee2BixShopAppState();
}

class _Bee2BixShopAppState extends State<Bee2BixShopApp> {
  late final AuthController _authController;
  bool _ownsController = false;
  bool _showLogin = false;

  @override
  void initState() {
    super.initState();
    if (widget.authController != null) {
      _authController = widget.authController!;
    } else {
      _authController = AuthController();
      _ownsController = true;
      _authController.initialize();
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _authController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bee2Bix Shop',
      debugShowCheckedModeBanner: false,
      theme: Bee2BixTheme.lightTheme,
      home: AnimatedBuilder(
        animation: _authController,
        builder: (context, _) {
          if (_authController.isInitializing) {
            return Scaffold(
              backgroundColor: BeeColors.white,
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      'assets/images/bee2bix-logo.png',
                      height: 52,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(height: 18),
                    const SizedBox(
                      width: 26,
                      height: 26,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: BeeColors.navy,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          if (_authController.isAuthenticated) {
            return ShopShell(authController: _authController);
          }

          if (_showLogin) {
            return LoginScreen(
              authController: _authController,
              onBackToLanding: () => setState(() => _showLogin = false),
            );
          }

          return LandingScreen(
            onGetStarted: () => setState(() => _showLogin = true),
          );
        },
      ),
    );
  }
}
