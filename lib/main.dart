import 'package:device_preview/device_preview.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/config/app_config.dart';
import 'core/di/app_scope.dart';
import 'helpers/app_colors.dart';
import 'screens/splash/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  final config = AppConfig.fromEnvironment();
  if (kDebugMode) {
    debugPrint('[AppConfig] API_BASE_URL=${config.apiBaseUrl}');
    debugPrint(
      '[AppConfig] SUPABASE=${config.hasSupabaseConfig ? '${config.supabaseUrl} (configured)' : 'not configured (guest mode)'}',
    );
  }
  if (config.hasSupabaseConfig) {
    await Supabase.initialize(
      url: config.supabaseUrl,
      publishableKey: config.supabaseAnonKey,
    );
  }

  final dependencies = AppDependencies.createDefault(config: config);
  AppDependencies.setInstance(dependencies);

  runApp(
    DevicePreview(
      enabled: !kReleaseMode && config.enableDevicePreview,
      defaultDevice: Devices.ios.iPhone16ProMax,
      builder: (context) => EcormmerceApp(dependencies: dependencies),
    ),
  );
}

class EcormmerceApp extends StatelessWidget {
  final AppDependencies? dependencies;

  const EcormmerceApp({super.key, this.dependencies});

  @override
  Widget build(BuildContext context) {
    final resolvedDeps = dependencies ?? AppDependencies.instance;
    return AppScope(
      dependencies: resolvedDeps,
      child: MaterialApp(
        title: 'MA Studio E-Commerce',
        debugShowCheckedModeBanner: false,
        locale: DevicePreview.locale(context),
        builder: DevicePreview.appBuilder,
        theme: ThemeData(
          scaffoldBackgroundColor: AppColors.background,
          primaryColor: AppColors.black,
          colorScheme: const ColorScheme.light(
            primary: AppColors.black,
            secondary: AppColors.darkGrey,
            surface: AppColors.white,
            error: AppColors.alertRed,
          ),
          appBarTheme: const AppBarTheme(
            backgroundColor: AppColors.background,
            elevation: 0,
            iconTheme: IconThemeData(color: AppColors.black),
            titleTextStyle: TextStyle(
              color: AppColors.black,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          chipTheme: const ChipThemeData(checkmarkColor: AppColors.white),
          textTheme: GoogleFonts.interTextTheme(Theme.of(context).textTheme),
        ),
        home: const SplashScreen(),
      ),
    );
  }
}
