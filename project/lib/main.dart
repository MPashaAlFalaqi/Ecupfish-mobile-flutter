import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'api_service.dart';
import 'core.dart';
import 'responsive.dart';
import 'splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ApiService.detectBestBaseUrl();
  await SystemChrome.setPreferredOrientations(
      [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
  runApp(const ECupFishApp());
}

class ECupFishApp extends StatelessWidget {
  const ECupFishApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'eCupFish',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        // menyesuaikan semua ukuran layar Android (lihat responsive.dart)
        builder: (context, child) =>
            ResponsiveFrame(child: child ?? const SizedBox()),
        home: const LaunchSplashScreen(),
      );
}
