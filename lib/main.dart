import 'package:device_preview/device_preview.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/config/app_config.dart';
import 'core/di/app_scope.dart';
import 'helpers/app_colors.dart';
import 'helpers/app_dimensions.dart';
import 'helpers/app_typography.dart';
import 'helpers/atelier_theme.dart';
import 'screens/splash/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppTypography.loadFonts();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  final config = await AppConfig.fromEnvironmentAsync();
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

  final enablePreview = !kReleaseMode && config.enableDevicePreview;
  runApp(
    enablePreview
        ? DevicePreview(
            enabled: true,
            defaultDevice: Devices.ios.iPhone16ProMax,
            builder: (context) => EcormmerceApp(
              dependencies: dependencies,
              useDevicePreview: true,
            ),
          )
        : EcormmerceApp(dependencies: dependencies, useDevicePreview: false),
  );
}

class EcormmerceApp extends StatelessWidget {
  final AppDependencies? dependencies;
  final bool useDevicePreview;

  const EcormmerceApp({
    super.key,
    this.dependencies,
    this.useDevicePreview = false,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedDeps = dependencies ?? AppDependencies.instance;
    return AppScope(
      dependencies: resolvedDeps,
      child: MaterialApp(
        title: 'MA Atelier',
        debugShowCheckedModeBanner: false,
        locale: useDevicePreview ? DevicePreview.locale(context) : null,
        builder: useDevicePreview ? DevicePreview.appBuilder : null,
        theme: ThemeData(
          scaffoldBackgroundColor: AppColors.background,
          primaryColor: AppColors.black,
          colorScheme: const ColorScheme.light(
            primary: AppColors.black,
            secondary: AppColors.darkGrey,
            surface: AppColors.white,
            error: AppColors.alertRed,
            outlineVariant: AppColors.border,
          ),
          appBarTheme: const AppBarTheme(
            backgroundColor: AppColors.background,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            iconTheme: IconThemeData(color: AppColors.black),
            titleTextStyle: TextStyle(
              color: AppColors.black,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          dividerTheme: const DividerThemeData(
            color: AppColors.border,
            thickness: 1,
            space: 1,
          ),
          dialogTheme: const DialogThemeData(
            backgroundColor: AppColors.white,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(AppRadius.sheet)),
            ),
          ),
          extensions: const [AtelierThemeTokens()],
          chipTheme: const ChipThemeData(checkmarkColor: AppColors.white),
          textTheme: GoogleFonts.interTextTheme(Theme.of(context).textTheme),
        ),
        home: const SplashScreen(),
      ),
    );
  }
}
