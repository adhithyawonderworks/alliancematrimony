import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:sizer/sizer.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'routes/app_routes.dart';
import 'services/app_localizations.dart';
import 'services/push_notification_service.dart';
import 'services/play_purchase_service.dart';
import 'services/security_service.dart';
import 'services/supabase_service.dart';
import 'presentation/my_profile_screen/widgets/security_settings_widget.dart';
import 'theme/app_theme.dart';
import 'theme/app_theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = Future.wait([
    AppLocalizations().load(),
    AppThemeController.instance.load(),
  ]);

  await Supabase.initialize(
    url: 'https://dsvapacndcszdgmvyaub.supabase.co',
    anonKey:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImRzdmFwYWNuZGNzemRnbXZ5YXViIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODQyMTQ3NDksImV4cCI6MjA5OTc5MDc0OX0.fDpPlp9nmdtgbkdADlx-9pALvZxDIftKlwYkxvSHSxA',
  );
  PlayPurchaseService.instance.initialize();
  await Future.wait([preferences, PushNotificationService.initialize()]);

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  final AppLocalizations _localizations = AppLocalizations();
  final AppThemeController _themeController = AppThemeController.instance;
  Timer? _presenceTimer;
  bool _resumeUnlockPending = false;
  bool _requestingResumeUnlock = false;
  static const _screenChannel = MethodChannel('alliancematrimony/screen_lock');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Android reports real screen-off events, so app switching never locks.
    _screenChannel.setMethodCallHandler((call) async {
      if (call.method == 'screenOff') _resumeUnlockPending = true;
    });
    _localizations.addListener(_onLanguageChanged);
    _themeController.addListener(_onThemeChanged);
    _presenceTimer = Timer.periodic(
      const Duration(minutes: 2),
      (_) => _updatePresence(),
    );
    _updatePresence();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _presenceTimer?.cancel();
    _localizations.removeListener(_onLanguageChanged);
    _themeController.removeListener(_onThemeChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && !Platform.isAndroid) {
      _resumeUnlockPending = !SecurityService.instance.skipNextLock;
      SecurityService.instance.skipNextLock = false;
    }
    if (state == AppLifecycleState.resumed) {
      SecurityService.instance.skipNextLock = false;
      _updatePresence();
      if (_resumeUnlockPending) {
        _resumeUnlockPending = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _requestResumeUnlock();
        });
      }
    }
  }

  Future<void> _requestResumeUnlock() async {
    if (_requestingResumeUnlock || !mounted) return;
    if (Supabase.instance.client.auth.currentSession == null) return;
    final navigatorContext =
        appRouter.routerDelegate.navigatorKey.currentContext;
    if (navigatorContext == null) return;
    _requestingResumeUnlock = true;
    try {
      await requestStartupPasscode(navigatorContext);
    } finally {
      _requestingResumeUnlock = false;
    }
  }

  void _updatePresence() {
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      SupabaseService.instance.updatePresence();
      unawaited(_prepareEmailVerificationReminder());
    }
  }

  Future<void> _prepareEmailVerificationReminder() async {
    try {
      await SupabaseService.instance.ensureEmailVerificationReminder();
    } catch (error) {
      debugPrint('Unable to prepare email verification reminder: $error');
    }
  }

  void _onLanguageChanged() {
    setState(() {});
  }

  void _onThemeChanged() {
    setState(() {});
    // Screens use theme-aware colors in const subtrees, so force a full rebuild.
    void rebuild(Element element) {
      element.markNeedsBuild();
      element.visitChildren(rebuild);
    }

    (context as Element).visitChildren(rebuild);
  }

  @override
  Widget build(BuildContext context) {
    return Sizer(
      builder: (context, orientation, screenType) {
        return MaterialApp.router(
          title: 'Alliance Matrimony',
          locale: _localizations.locale,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: [
            ...AppLocalizations.languageCodeIso.values.map(Locale.new),
            const Locale('en', 'GB'),
          ],
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: _themeController.themeMode,
          // 🚨 CRITICAL: NEVER REMOVE OR MODIFY
          builder: (context, child) {
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: _themeController.themeMode == ThemeMode.light
                  ? SystemUiOverlayStyle.dark
                  : SystemUiOverlayStyle.light,
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(_themeController.textScale),
                ),
                // Key forces every screen to rebuild with the new language.
                child: KeyedSubtree(
                  key: ValueKey(_localizations.currentLanguage),
                  child: child!,
                ),
              ),
            );
          },
          // 🚨 END CRITICAL SECTION
          debugShowCheckedModeBanner: false,
          routerConfig: appRouter,
        );
      },
    );
  }
}
