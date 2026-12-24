import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bee2bix_shop_mobile_app/core/auth/auth_controller.dart';
import 'package:bee2bix_shop_mobile_app/main.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('Landing page shows Bee2Bix branding and navigates to Login on Get Started',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final controller = AuthController();
    await controller.initialize();

    await tester.pumpWidget(Bee2BixShopApp(authController: controller));
    await tester.pumpAndSettle();

    expect(find.text('SMART RETAIL SHOP COMPANION'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
    expect(find.text('Wholesale Catalog'), findsOneWidget);
    expect(find.text('Counter POS'), findsOneWidget);

    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('SHOP OWNER LOGIN'), findsOneWidget);
    expect(find.text('Sign In to Shop Portal'), findsOneWidget);
  });
}
