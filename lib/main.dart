import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'frame_tune.dart';
import 'super_admin.dart';
import 'entry_tune.dart';
import 'fx_slots.dart';
import 'asset_store.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'active_room.dart';
import 'ads.dart';
import 'config.dart';
import 'dlog.dart';
import 'push.dart';
import 'screens/ban_gate.dart';
import 'widgets/announcement_overlay.dart';
import 'celebrate.dart';
import 'screens/shell_screen.dart';
import 'screens/sign_in_screen.dart';
import 'theme.dart';

SupabaseClient get supa => Supabase.instance.client;
final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();
String get myId => supa.auth.currentUser?.id ?? '';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Crumbs.init();
  Crumbs.add('boot');
  FlutterError.onError = (d) {
    FlutterError.presentError(d);
    dlog('flutter_error', '${d.exceptionAsString()}\n${shortStack(d.stack)}');
  };
  PlatformDispatcher.instance.onError = (e, st) {
    final t = '$e';
    if (t.contains('RealtimeSubscribeException')) {
      Crumbs.add('realtime_error'); // ضجيج متكرر: أثر محلي فقط
    } else {
      dlog('uncaught', '$t\n${shortStack(st)}');
    }
    return true;
  };
  WidgetsBinding.instance.addObserver(_LifeLog());
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarContrastEnforced: false,
  ));
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // نعرض شاشة فوراً ثم نجهّز الخلفية، حتى لا يبقى التطبيق معلّقاً بلا أي إشارة لو تأخر الاتصال.
  runApp(const _Boot());
}

class _LifeLog with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => dlog('lifecycle', state.name);

  @override
  void didHaveMemoryPressure() => dlog('memory_pressure');
}

class _Boot extends StatefulWidget {
  const _Boot();

  @override
  State<_Boot> createState() => _BootState();
}

class _BootState extends State<_Boot> {
  bool _ready = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    setState(() => _error = null);
    try {
      await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey)
          .timeout(const Duration(seconds: 20));
      initPush();
      initAds();
      FrameTune.load();
      SuperAdmins.load();
      EntryTune.load();
      await AssetStore.init();
      FxSlots.load();
      Future.delayed(const Duration(seconds: 6), Crumbs.uploadPrev);
      if (mounted) setState(() => _ready = true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) return const KhaminApp();
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: Colors.white,
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: _error == null
                  ? const Column(mainAxisSize: MainAxisSize.min, children: [
                      CircularProgressIndicator(color: Color(0xFFFF3B7F)),
                      SizedBox(height: 16),
                      Text('جارٍ التشغيل…', style: TextStyle(color: Color(0xFF6B7280))),
                    ])
                  : Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.wifi_off_rounded, color: Color(0xFFB0B7C3), size: 56),
                      const SizedBox(height: 12),
                      const Text('تعذّر الاتصال بالخادم',
                          style: TextStyle(color: Color(0xFF1F2937), fontSize: 18, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      Text(_error!,
                          maxLines: 6,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12)),
                      const SizedBox(height: 16),
                      FilledButton(onPressed: _init, child: const Text('إعادة المحاولة')),
                    ]),
            ),
          ),
        ),
      ),
    );
  }
}

class KhaminApp extends StatelessWidget {
  const KhaminApp({super.key});

  @override
  Widget build(BuildContext context) {
    final base = ThemeData.light(useMaterial3: true);
    return MaterialApp(
      title: 'Hi Arabs',
      navigatorKey: navKey,
      navigatorObservers: [RouteCrumb()],
      scaffoldMessengerKey: messengerKey,
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarDividerColor: Colors.transparent,
            systemNavigationBarIconBrightness: Brightness.dark,
            systemNavigationBarContrastEnforced: false,
          ),
          child: MediaQuery(
            // حجم الخط في إعدادات الهاتف لا يكسر التصميم: نحصره بين 0.9 و1.1
            data: MediaQuery.of(context).copyWith(textScaler: MediaQuery.of(context).textScaler.clamp(minScaleFactor: 0.9, maxScaleFactor: 1.1)),
            child: Stack(fit: StackFit.expand, children: [GradientBg(child: _KeepInset(child: child!)), const AnnouncementOverlay(), const CelebrationOverlay()]),
          ),
        ),
      ),
      theme: base.copyWith(
        scaffoldBackgroundColor: Colors.transparent,
        canvasColor: Colors.white,
        colorScheme: const ColorScheme.light(
          primary: C.violet,
          secondary: C.pink,
          surface: Colors.white,
        ),
        textTheme: GoogleFonts.notoSansArabicTextTheme(base.textTheme).apply(bodyColor: C.ink, displayColor: C.ink),
        dialogTheme: const DialogThemeData(backgroundColor: Colors.white),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          foregroundColor: C.ink,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: C.glass,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
        ),
        pageTransitionsTheme: const PageTransitionsTheme(builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        }),
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: supa.auth.onAuthStateChange,
      builder: (context, snap) {
        final session = snap.data?.session ?? supa.auth.currentSession;
        return session == null ? const SignInScreen() : const BanGate(child: ShellScreen());
      },
    );
  }
}

/// نافذة شفافة لشريط التنقل: نبقي كل شيء في مكانه بإضافة هامش سفلي بمقدار الشريط،
/// ما عدا داخل الغرفة فهي تتعامل مع الهامش بنفسها فتمتد خلفيتها تحت الشريط.
class _KeepInset extends StatelessWidget {
  final Widget child;
  const _KeepInset({required this.child});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ActiveRoom.expanded,
      builder: (ctx, exp, _) {
        if (exp) return child;
        final b = MediaQuery.viewPaddingOf(ctx).bottom;
        return Padding(
          padding: EdgeInsets.only(bottom: b),
          child: MediaQuery.removePadding(context: ctx, removeBottom: true, child: child),
        );
      },
    );
  }
}
